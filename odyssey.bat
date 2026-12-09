@echo off
chcp 65001 >nul
title Project Odyssey
rem Project Odyssey in its own folder: put this file in a new, empty folder (e.g. Documents\odyssey) and double-click
rem it. The first time it gets the game from GitHub; every time it updates it to the latest version and starts it
rem (the game's own start.bat, which gets Godot the first time and opens the game in its window). It follows the main
rem branch; to try another version, start it with that version's name, e.g.
rem   odyssey.bat prototype   (the next normal start goes back to main).
cd /d "%~dp0"
set "CODE=%~dp0project-odyssey"
set "BRANCH=%~1"
if "%BRANCH%"=="" set "BRANCH=main"

where git >nul 2>nul || goto nogit

if exist "%CODE%\.git" goto update
echo.
echo  First start: getting the game from GitHub into %CODE% ...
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
echo  No answer from GitHub: the game opens as it already is (an older version).
timeout /t 15
goto start

:nobranch
echo  The version %BRANCH% could not be set up (see above): the game opens as it already is (an older version).
pause
goto start

:start
git -C "%CODE%" log -1 --format="  Version %%h of %%cd" --date=format:"%%d %%b %%Y, %%H:%%M"
if exist "%CODE%\start.bat" goto game
if not exist "%CODE%\game\index.html" goto nogame
echo  Opening the game in the browser...
start "" "%CODE%\game\index.html"
timeout /t 3 >nul
goto :eof

:game
set "ODYSSEY_HANDOFF=1"
call "%CODE%\start.bat"
goto :eof

:nogame
echo.
echo  There is no game in %CODE% yet (game\index.html is missing): start odyssey.bat again later.
goto end

:nogit
echo.
echo  Git is not installed: install it from https://git-scm.com and start odyssey.bat again.
goto end

:noclone
echo.
echo  The game could not be downloaded from GitHub: check the internet and the GitHub sign-in, then try again.
goto end

:end
pause
