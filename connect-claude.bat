@echo off
setlocal
cd /d "%~dp0backend"
set "PY=python"
where py >nul 2>nul && set "PY=py -3"
%PY% -c "import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)"
if errorlevel 1 goto nopython
if not exist ".venv\Scripts\python.exe" (
  echo First run: creating a Python environment...
  %PY% -m venv .venv
  if errorlevel 1 goto nopython
)
echo Checking packages...
".venv\Scripts\python.exe" -m pip install --disable-pip-version-check -q -r requirements.txt
if errorlevel 1 goto failed
echo.
".venv\Scripts\python.exe" scripts\set_key.py
echo.
pause
exit /b 0
:nopython
echo.
echo Python 3.11 or newer is needed. Install it from https://www.python.org/downloads/
echo and tick "Add python.exe to PATH" during installation. Then run this file again.
pause
exit /b 1
:failed
echo.
echo Installing packages failed. Check your internet connection and run this file again.
pause
exit /b 1
