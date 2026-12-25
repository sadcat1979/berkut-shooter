@echo off
REM Builds the WebGL and Windows releases.
REM Requires Godot 4.8 export templates in %APPDATA%\Godot\export_templates\4.8.stable
setlocal

set PROJECT=%~dp0..
set GODOT=%~dp0..\..\tools\godot\Godot_v4.8-stable_win64_console.exe
if not exist "%GODOT%" set GODOT=godot

if not exist "%PROJECT%\build\web" mkdir "%PROJECT%\build\web"
if not exist "%PROJECT%\build\windows" mkdir "%PROJECT%\build\windows"

echo.
echo === Exporting Web (WebGL 2, single-threaded) ===
"%GODOT%" --headless --path "%PROJECT%" --export-release Web "%PROJECT%\build\web\index.html"
if errorlevel 1 goto :err

echo.
echo === Exporting Windows x86_64 ===
"%GODOT%" --headless --path "%PROJECT%" --export-release Windows "%PROJECT%\build\windows\BerkutStarFrontier.exe"
if errorlevel 1 goto :err

echo.
echo Done. Builds are in build\web and build\windows.
exit /b 0

:err
echo Export failed.
exit /b 1
