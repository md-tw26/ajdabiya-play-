@echo off
rem Starts the AjdabiyaPlay server on this computer.
rem The first time it prepares everything by itself (needs the internet).
setlocal
cd /d "%~dp0backend"
set PYTHONUTF8=1

if exist ".venv\Scripts\python.exe" goto packages
echo.
echo Preparing the server for the first time. This takes a few minutes...
where py >nul 2>nul
if not errorlevel 1 (py -3 -m venv .venv) else (python -m venv .venv)
if not exist ".venv\Scripts\python.exe" goto nopython

:packages
".venv\Scripts\python.exe" -c "import sys; sys.exit(sys.version_info < (3, 11))"
if errorlevel 1 goto oldpython
fc /b requirements-dev.txt ".venv\installed-dev.txt" >nul 2>nul
if errorlevel 1 goto install
fc /b requirements.txt ".venv\installed.txt" >nul 2>nul
if errorlevel 1 goto install
goto run

:install
echo Installing the packages...
".venv\Scripts\python.exe" -m pip install --disable-pip-version-check --quiet -r requirements-dev.txt
if errorlevel 1 goto failed
copy /y requirements-dev.txt ".venv\installed-dev.txt" >nul
copy /y requirements.txt ".venv\installed.txt" >nul

:run
if not exist ".env" copy ".env.example" ".env" >nul
echo Starting the server...
".venv\Scripts\python.exe" manage.py dev %*
if errorlevel 1 goto stopped
exit /b 0

:oldpython
rmdir /s /q ".venv"
:nopython
echo.
echo Python 3.11 or newer was not found.
echo Install it from https://www.python.org/downloads/ and tick "Add python.exe to PATH",
echo then run this file again.
pause
exit /b 1

:failed
echo.
echo The packages were not installed. Check the internet and run this file again.
pause
exit /b 1

:stopped
echo.
echo The server stopped. The lines above say why.
pause
exit /b 1
