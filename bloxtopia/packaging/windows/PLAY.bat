@echo off
title BLOXTOPIA
cd /d "%~dp0"
if exist "BLOXTOPIA.exe" goto run
echo.
echo   Рядом с этим файлом нет BLOXTOPIA.exe.
echo   Распакуй архив ЦЕЛИКОМ (все файлы в одну папку) и запусти ИГРАТЬ.bat снова.
echo.
pause
exit /b 1

:run
echo.
echo   Запускаю BLOXTOPIA...
echo   Через пару секунд откроется окно игры. Это окно можно свернуть, но не закрывай.
echo.
start "" "BLOXTOPIA.exe"
exit /b 0
