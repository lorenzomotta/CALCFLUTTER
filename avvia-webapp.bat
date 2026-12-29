@echo off
REM Avvia la webapp. iPad e PC devono essere sulla stessa rete Wi-Fi.

set ROOT=%~dp0
cd /d "%ROOT%"

if not exist "%ROOT%dist\web\index.html" (
  echo La webapp non e' ancora compilata. La preparo adesso...
  call "%ROOT%build-web.bat"
  if errorlevel 1 exit /b 1
)

echo.
echo Webapp avviata.
echo Su questo PC apri: http://127.0.0.1:8080
echo.
echo Sull'iPad, collegato alla stessa Wi-Fi, apri uno di questi indirizzi:
ipconfig | findstr /i "IPv4"
echo e aggiungi :8080 alla fine, per esempio http://192.168.1.48:8080
echo.
echo Lascia aperta questa finestra mentre usi la webapp.
echo Per chiuderla premi Ctrl+C.
echo.

cd /d "%ROOT%dist\web"
python -m http.server 8080 --bind 0.0.0.0
