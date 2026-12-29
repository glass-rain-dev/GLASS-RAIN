# CPU load of the running game, the way it heats the laptop: starts cpuprof.gd
# windowed (vsync on unless -NoVsync, optional -MaxFps cap), waits -Warm seconds
# for the map and the garrison, then reads the process's total CPU time across
# -Window seconds and prints how many cores it kept busy on average.
#   powershell -File tools/probes/cpuload.ps1 -Lvl 0 -Stg 10 [-Off bots] [-MaxFps 60] [-NoVsync]
param(
    [int]$Lvl = 0,
    [int]$Stg = 10,
    [string]$Off = "",
    [int]$MaxFps = 0,
    [switch]$NoVsync,
    [int]$Warm = 22,
    [int]$Window = 15
)
$godot = "$env:USERPROFILE\Downloads\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64.exe"   # (not _console.exe: that is a wrapper that launches this one)
$env:LVL = "$Lvl"; $env:STG = "$Stg"; $env:OFF = $Off; $env:WARM = "14"; $env:SECS = "$($Warm + $Window + 5)"
$env:QUIET_SIZE = "1280x720"      # (started from quiet/, as tools/quiet.sh does: no focus, off the screen, no sound)
$gargs = @("--upwards", "--audio-driver", "Dummy", "--script", "res://tools/probes/cpuprof.gd")
$env:CAP = "$MaxFps"     # (cpuprof.gd sets Engine.max_fps from it: 0 uncapped)
if ($NoVsync) { $gargs += "--disable-vsync" }
$p = Start-Process -FilePath $godot -ArgumentList $gargs -WorkingDirectory (Join-Path $PSScriptRoot "quiet") -PassThru
Start-Sleep -Seconds $Warm
$p.Refresh(); $c0 = $p.TotalProcessorTime.TotalSeconds; $w0 = Get-Date
Start-Sleep -Seconds $Window
if ($p.HasExited) { "CPULOAD: the game exited early (code {0})" -f $p.ExitCode; exit }
$p.Refresh(); $c1 = $p.TotalProcessorTime.TotalSeconds; $w1 = Get-Date
$cores = ($c1 - $c0) / ($w1 - $w0).TotalSeconds
try { Stop-Process -Id $p.Id -Force } catch {}
"CPULOAD L{0} stg{1} off=[{2}] cap={3} vsync={4}: {5:N2} cores busy" -f $Lvl, $Stg, $Off, $MaxFps, (-not $NoVsync), $cores
