@echo off
setlocal
set "FLUTTER_SDK=C:\FlutterSDK\flutter"
cd /d "%~dp0"
call "%FLUTTER_SDK%\bin\flutter.bat" run -d emulator-5554 %*
exit /b %ERRORLEVEL%
