@echo off
rem The map tool's own start, called by harta.bat once the code is up to date: Python's libraries, then the tool (a
rem small server in this window, its page in the browser). Its maps: the folder "harta" beside the project-odyssey one.
for %%I in ("%~dp0..\..") do set "CODE=%%~fI"
for %%I in ("%CODE%\..") do set "DATA=%%~fI\harta"
where py >nul 2>nul && (set PY=py) || (set PY=python)
%PY% --version >nul 2>nul || goto nopython
echo.
echo  Checking the libraries...
%PY% -m pip install --quiet --disable-pip-version-check numpy pillow tifffile pyarrow
echo.
echo  Opening the map tool...
%PY% "%CODE%\tools\harta\harta.py" --data "%DATA%"
goto :eof

:nopython
echo.
echo  Python is not installed: install it from https://www.python.org and tick "Add python.exe to PATH".
pause
