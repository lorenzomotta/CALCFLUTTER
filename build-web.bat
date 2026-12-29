@echo off
REM Compila la webapp e la copia in dist\web

set ROOT=%~dp0
set PATH=C:\Users\Utente\flutter\bin;%PATH%

echo Compilo la webapp...
cd /d "%ROOT%"
call flutter build web --release
if errorlevel 1 goto :err

if exist "%ROOT%dist\web" rmdir /S /Q "%ROOT%dist\web"
mkdir "%ROOT%dist\web"
xcopy /E /I /Y "%ROOT%build\web\*" "%ROOT%dist\web\" >nul
echo.
echo OK! Webapp pronta in:
echo %ROOT%dist\web
echo Per aprirla fai doppio clic su avvia-webapp.bat
goto :eof

:err
echo.
echo ERRORE durante la compilazione della webapp.
exit /b 1
