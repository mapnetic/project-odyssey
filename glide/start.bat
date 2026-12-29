@echo off
chcp 65001 >nul
rem The glider probe, glide.bat's second half: gets Godot the first time (the game's own, in godot-engine beside the
rem project-odyssey folder) and opens the probe. It can also be double-clicked as it is.
setlocal
set "HERE=%~dp0"
set "VER=4.7.2-stable"
set "ENGINE=%HERE%..\..\godot-engine"
set "EXE=%ENGINE%\Godot_v%VER%_win64.exe"
set "URL=https://github.com/godotengine/godot/releases/download/%VER%/Godot_v%VER%_win64.exe.zip"
if exist "%EXE%" goto run

echo.
echo  First start: getting Godot %VER% (about 85 MB, once)...
if not exist "%ENGINE%" mkdir "%ENGINE%"
set "ZIP=%ENGINE%\godot.zip"
curl.exe -L --fail -o "%ZIP%" "%URL%"
if errorlevel 1 powershell -NoProfile -Command "$ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol='Tls12'; Invoke-WebRequest -Uri '%URL%' -OutFile '%ZIP%'"
if not exist "%ZIP%" goto nodownload
tar.exe -xf "%ZIP%" -C "%ENGINE%"
if not exist "%EXE%" powershell -NoProfile -Command "Expand-Archive -Path '%ZIP%' -DestinationPath '%ENGINE%' -Force"
del "%ZIP%" >nul 2>nul
if not exist "%EXE%" goto nodownload

:run
if not exist "%HERE%project.godot" goto nogame
echo  Opening the glider probe...
start "" "%EXE%" --path "%HERE%."
timeout /t 3 >nul
goto :eof

:nogame
echo.
echo  There is no probe in %HERE% (project.godot is missing): start glide.bat again later.
pause
goto :eof

:nodownload
echo.
echo  Godot could not be downloaded. Check the internet and start again; or download
echo    %URL%
echo  yourself, and put the Godot_v%VER%_win64.exe from it into
echo    %ENGINE%
pause
