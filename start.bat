@echo off
chcp 65001 >nul
rem Project Odyssey: starts the game. odyssey.bat calls this after it has brought this folder up to date; it can also
rem be double-clicked as it is.
rem The game runs in Godot. The first time, Godot itself is downloaded (one file of about 85 MB, nothing to install)
rem into the folder godot-engine beside this folder; then the game opens in its own window.
rem Double-clicked where odyssey.bat set the game up (this folder is project-odyssey and odyssey.bat is beside it),
rem it goes through odyssey.bat first, so the game opened is always the latest version: odyssey.bat brings this
rem folder up to date and comes back here (ODYSSEY_HANDOFF marks that it has).
if defined ODYSSEY_HANDOFF goto ready
set "ODYSSEY_HANDOFF=1"
for %%I in ("%~dp0.") do if /i not "%%~nxI"=="project-odyssey" goto ready
if not exist "%~dp0..\odyssey.bat" goto ready
"%~dp0..\odyssey.bat"
:ready
set "ODYSSEY_HANDOFF="
rem The map tool's harta.bat (and the probes' drive.bat and glide.bat) is put beside odyssey.bat (where the game was set up), and kept up to date there.
for %%I in ("%~dp0.") do if /i not "%%~nxI"=="project-odyssey" goto launcher_done
if not exist "%~dp0..\odyssey.bat" goto launcher_done
if not exist "%~dp0harta.bat" goto launcher_done
fc /b "%~dp0harta.bat" "%~dp0..\harta.bat" >nul 2>nul || copy /y "%~dp0harta.bat" "%~dp0..\harta.bat" >nul
if not exist "%~dp0drive.bat" goto launcher_done
fc /b "%~dp0drive.bat" "%~dp0..\drive.bat" >nul 2>nul || copy /y "%~dp0drive.bat" "%~dp0..\drive.bat" >nul
if not exist "%~dp0glide.bat" goto launcher_done
fc /b "%~dp0glide.bat" "%~dp0..\glide.bat" >nul 2>nul || copy /y "%~dp0glide.bat" "%~dp0..\glide.bat" >nul
:launcher_done
setlocal
set "HERE=%~dp0"
set "VER=4.7.2-stable"
set "ENGINE=%HERE%..\godot-engine"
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
if not exist "%HERE%godot\project.godot" goto nogame
echo  Opening the game...
start "" "%EXE%" --path "%HERE%godot"
timeout /t 3 >nul
goto :eof

:nogame
echo.
echo  There is no game in %HERE%godot (project.godot is missing): start odyssey.bat again later.
pause
goto :eof

:nodownload
echo.
echo  Godot could not be downloaded. Check the internet and start again; or download
echo    %URL%
echo  yourself, and put the Godot_v%VER%_win64.exe from it into
echo    %ENGINE%
pause
