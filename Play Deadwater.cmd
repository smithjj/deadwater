@echo off
setlocal
cd /d "%~dp0"
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot.exe"
if not exist ".godot\imported\harbor-v3.png-*.ctex" (
    start "" /wait "%GODOT%" --headless --path . --import
    if errorlevel 1 goto :failed
)
start "" "%GODOT%" --path .
if errorlevel 1 goto :failed
exit /b 0
:failed
echo Could not launch Deadwater. Open project.godot with Godot 4.7.2.
pause
exit /b 1
