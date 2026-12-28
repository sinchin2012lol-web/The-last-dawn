@echo off
chcp 65001 >nul
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo.
  echo Node.js не найден. Установите LTS-версию с https://nodejs.org и запустите снова.
  echo Либо скачайте готовый BLOXTOPIA.exe — ему Node.js не нужен.
  echo.
  pause
  exit /b 1
)
if not exist node_modules (
  echo Устанавливаю зависимости...
  call npm install
  if errorlevel 1 (
    pause
    exit /b 1
  )
)
start "" /b cmd /c "timeout /t 2 >nul & start "" http://localhost:3000"
node server/index.js
pause
