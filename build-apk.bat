@echo off
REM Compila l'APK della calcolatrice e lo copia in dist\Calcolatrice.apk

set ROOT=%~dp0
set PATH=C:\Users\Utente\flutter\bin;%PATH%
set ANDROID_HOME=C:\Users\Utente\Documents\CURSOR\SITO\app-calcolo-rai\.android-sdk
set ANDROID_SDK_ROOT=%ANDROID_HOME%
set JAVA_HOME=C:\Program Files\Microsoft\jdk-17.0.20.8-hotspot

echo Compilo l'APK...
cd /d "%ROOT%"
call flutter build apk --release
if errorlevel 1 goto :err

if not exist "%ROOT%dist" mkdir "%ROOT%dist"
copy /Y "%ROOT%build\app\outputs\flutter-apk\app-release.apk" "%ROOT%dist\Calcolatrice.apk"
echo.
echo OK! APK pronto qui:
echo %ROOT%dist\Calcolatrice.apk
goto :eof

:err
echo.
echo ERRORE durante la compilazione.
exit /b 1
