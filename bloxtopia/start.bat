@echo off
title BLOXTOPIA (запуск из исходников)
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 goto nonode
if exist node_modules goto run
echo.
echo   Первый запуск: устанавливаю зависимости, это займёт около минуты...
echo.
call npm install
if errorlevel 1 goto npmfail

:run
echo.
echo   Запускаю BLOXTOPIA...
echo.
node server/index.js
pause
exit /b 0

:nonode
echo.
echo   ЭТО ПАПКА С ИСХОДНИКАМИ, для неё нужен Node.js (https://nodejs.org).
echo.
echo   Тебе это не нужно: скачай готовое приложение BLOXTOPIA-Windows.exe -
echo   ему Node.js не нужен, запускается двойным кликом.
echo.
echo   Сейчас открою страницу загрузки...
echo.
start "" "https://github.com/sinchin2012lol-web/The-last-dawn/releases/latest"
pause
exit /b 1

:npmfail
echo.
echo   Не удалось установить зависимости.
echo   Скачай готовое приложение BLOXTOPIA-Windows.exe - ему Node.js не нужен.
echo.
start "" "https://github.com/sinchin2012lol-web/The-last-dawn/releases/latest"
pause
exit /b 1
