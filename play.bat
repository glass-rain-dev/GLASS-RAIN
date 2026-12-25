@echo off
REM Launch GLASS RAIN directly - no editor, no console window.
REM Double-click this file, or right-click > Send to > Desktop for a shortcut.
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64.exe"
if not exist "%GODOT%" (
  echo [!] Godot not found at:
  echo     %GODOT%
  echo     Edit the GODOT line in this file to point at your Godot .exe
  pause
  exit /b 1
)
if not exist "%~dp0project.godot" (
  echo [!] project.godot not found next to this script.
  pause
  exit /b 1
)
REM NOTE: the trailing dot on "%~dp0." is required. %~dp0 ends in a backslash,
REM and "...fps\" makes the quote escape, so Godot swallows the rest of the
REM command line as part of the path and aborts instantly.
start "" "%GODOT%" --path "%~dp0."
