@echo off
chcp 65001 >nul
title Odyssey drive probe
rem The drive probe (a car on a village of the map at 0.05 m a pixel): put this file beside odyssey.bat (they share the
rem game's code, the project-odyssey folder, and Godot) and double-click it. Every time it updates the code to the
rem latest version and opens the probe in its window (drive\start.bat). Another version: drive.bat <its name>
cd /d "%~dp0"
set "CODE=%~dp0project-odyssey"
set "BRANCH=%~1"
if "%BRANCH%"=="" set "BRANCH=main"

where git >nul 2>nul || goto nogit

if exist "%CODE%\.git" goto update
echo.
echo  First start: getting the game's code from GitHub into %CODE% ...
git clone --branch %BRANCH% https://github.com/mapnetic/project-odyssey "%CODE%"
if errorlevel 1 goto noclone
goto start

:update
echo.
echo  Getting the latest version from GitHub (%BRANCH%)...
git -C "%CODE%" fetch --quiet origin
if errorlevel 1 goto offline
git -C "%CODE%" checkout --quiet --force -B %BRANCH% origin/%BRANCH%
if errorlevel 1 goto nobranch
goto start

:offline
echo  No answer from GitHub: the probe opens as it already is (an older version).
timeout /t 15
goto start

:nobranch
echo  The version %BRANCH% could not be set up (see above): the probe opens as it already is (an older version).
pause
goto start

:start
git -C "%CODE%" log -1 --format="  Version %%h of %%cd" --date=format:"%%d %%b %%Y, %%H:%%M"
if not exist "%CODE%\drive\start.bat" goto nogame
call "%CODE%\drive\start.bat"
goto :eof

:nogame
echo.
echo  The drive probe is not in %CODE% yet: start drive.bat again with the internet on.
goto end

:nogit
echo.
echo  Git is not installed: install it from https://git-scm.com and start drive.bat again.
goto end

:noclone
echo.
echo  The code could not be downloaded from GitHub: check the internet and the GitHub sign-in, then try again.
goto end

:end
pause
