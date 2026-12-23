@echo off
cd /d "%~dp0"
if not exist .venv py -3.11 -m venv .venv
call .venv\Scripts\activate
if not exist .installed pip install -r requirements.txt && echo ready>.installed
if "%BAEBOO_MASTER_KEY%"=="" (
  echo Please set BAEBOO_MASTER_KEY and BAEBOO_ADMIN_PASSWORD first.
  echo See README_TH.md
  pause
  exit /b 1
)
uvicorn app:app --host 127.0.0.1 --port 8000
