# Writes an .ico into a Windows .exe's own icon resources (the group the
# window class and Explorer read first, and the images it names), replacing
# what was there, so the exe itself carries the icon: the taskbar shows it
# however the exe was pinned. Used for GLASS RAIN.exe (a copy of the Godot
# binary in the project folder) with glass_rain.ico:
#   powershell -File tools/set_exe_icon.ps1 -Exe "GLASS RAIN.exe" -Ico glass_rain.ico
param([Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$Ico)
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$Ico = (Resolve-Path -LiteralPath $Ico).Path
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
public static class IconPatch {
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern IntPtr LoadLibraryEx(string f, IntPtr h, uint flags);
    [DllImport("kernel32", SetLastError=true)] static extern bool FreeLibrary(IntPtr h);
    delegate bool EnumNameProc(IntPtr h, IntPtr type, IntPtr name, IntPtr lp);
    delegate bool EnumLangProc(IntPtr h, IntPtr type, IntPtr name, ushort lang, IntPtr lp);
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool EnumResourceNames(IntPtr h, IntPtr type, EnumNameProc cb, IntPtr lp);
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool EnumResourceLanguages(IntPtr h, IntPtr type, IntPtr name, EnumLangProc cb, IntPtr lp);
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern IntPtr FindResourceEx(IntPtr h, IntPtr type, IntPtr name, ushort lang);
    [DllImport("kernel32", SetLastError=true)] static extern IntPtr LoadResource(IntPtr h, IntPtr r);
    [DllImport("kernel32", SetLastError=true)] static extern IntPtr LockResource(IntPtr r);
    [DllImport("kernel32", SetLastError=true)] static extern uint SizeofResource(IntPtr h, IntPtr r);
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern IntPtr BeginUpdateResource(string f, bool del);
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool UpdateResource(IntPtr h, IntPtr type, IntPtr name, ushort lang, byte[] data, uint size);
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool UpdateResourceW(IntPtr h, IntPtr type, string name, ushort lang, byte[] data, uint size);
    [DllImport("kernel32", SetLastError=true)] static extern bool EndUpdateResource(IntPtr h, bool discard);
    const int RT_ICON = 3, RT_GROUP_ICON = 14;

    public static string Patch(string exe, string ico) {
        // the first icon group (what Explorer and LoadIcon read), its language, and the images it names
        IntPtr lib = LoadLibraryEx(exe, IntPtr.Zero, 0x2);
        if (lib == IntPtr.Zero) throw new Exception("cannot read " + exe);
        object groupName = null; ushort lang = 0; var oldIds = new List<ushort>();
        EnumResourceNames(lib, (IntPtr)RT_GROUP_ICON, (h, t, n, l) => {
            groupName = ((long)n >> 16) == 0 ? (object)(ushort)(long)n : Marshal.PtrToStringUni(n);
            return false;
        }, IntPtr.Zero);
        if (groupName == null) { FreeLibrary(lib); throw new Exception("no icon group in " + exe); }
        IntPtr gname = groupName is ushort ? (IntPtr)(ushort)groupName : Marshal.StringToHGlobalUni((string)groupName);
        EnumResourceLanguages(lib, (IntPtr)RT_GROUP_ICON, gname, (h, t, n, lg, l) => { lang = lg; return false; }, IntPtr.Zero);
        IntPtr res = FindResourceEx(lib, (IntPtr)RT_GROUP_ICON, gname, lang);
        byte[] grp = new byte[SizeofResource(lib, res)];
        Marshal.Copy(LockResource(LoadResource(lib, res)), grp, 0, grp.Length);
        int count = BitConverter.ToUInt16(grp, 4);
        for (int i = 0; i < count; i++) oldIds.Add(BitConverter.ToUInt16(grp, 6 + i * 14 + 12));
        FreeLibrary(lib);
        // the new images, from the .ico
        byte[] f = File.ReadAllBytes(ico);
        int nImg = BitConverter.ToUInt16(f, 4);
        var g = new MemoryStream(); var w = new BinaryWriter(g);
        w.Write((ushort)0); w.Write((ushort)1); w.Write((ushort)nImg);
        IntPtr up = BeginUpdateResource(exe, false);
        if (up == IntPtr.Zero) throw new Exception("cannot write " + exe);
        foreach (ushort id in oldIds) UpdateResource(up, (IntPtr)RT_ICON, (IntPtr)id, lang, null, 0);
        for (int i = 0; i < nImg; i++) {
            int e = 6 + i * 16;
            int size = BitConverter.ToInt32(f, e + 8), off = BitConverter.ToInt32(f, e + 12);
            byte[] img = new byte[size]; Array.Copy(f, off, img, 0, size);
            ushort id = (ushort)(i + 1);
            if (!UpdateResource(up, (IntPtr)RT_ICON, (IntPtr)id, lang, img, (uint)size)) throw new Exception("icon image " + i);
            w.Write(f, e, 12); w.Write(id);
        }
        byte[] gb = g.ToArray();
        bool ok = groupName is ushort
            ? UpdateResource(up, (IntPtr)RT_GROUP_ICON, (IntPtr)(ushort)groupName, lang, gb, (uint)gb.Length)
            : UpdateResourceW(up, (IntPtr)RT_GROUP_ICON, (string)groupName, lang, gb, (uint)gb.Length);
        if (!ok) throw new Exception("icon group");
        if (!EndUpdateResource(up, false)) throw new Exception("commit failed: " + Marshal.GetLastWin32Error());
        return string.Format("group {0} (lang {1}): {2} old images out, {3} in", groupName, lang, oldIds.Count, nImg);
    }
}
"@
[IconPatch]::Patch($Exe, $Ico)
