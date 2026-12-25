@echo off
rem Builds AjdabiyaPlay.apk for Android phones, in this folder.
rem Needs Flutter and the Android SDK (it comes with Android Studio).
rem With an address in app\live_server.txt the copy is tied to that server.
rem Without one it is for trying: it looks for the server on the same Wi-Fi.
setlocal
cd /d "%~dp0app"
where flutter >nul 2>nul
if errorlevel 1 goto noflutter

echo Building the app. The first time takes several minutes...
call flutter pub get
if errorlevel 1 goto failed
set "SERVER=%~1"
if "%SERVER%"=="" for /f "usebackq eol=# tokens=*" %%a in ("live_server.txt") do set "SERVER=%%a"
if "%SERVER%"=="" goto trial

call flutter build apk --release --target-platform android-arm,android-arm64 "--dart-define=API_URL=%SERVER%"
if errorlevel 1 goto failed
copy /y "build\app\outputs\flutter-apk\app-release.apk" "..\AjdabiyaPlay.apk" >nul
if errorlevel 1 goto failed
goto done

:trial
call flutter build apk --release --android-project-arg=trial=true --target-platform android-arm,android-arm64
if errorlevel 1 goto failed
copy /y "build\app\outputs\flutter-apk\app-release.apk" "..\AjdabiyaPlay.apk" >nul
if errorlevel 1 goto failed

:done
echo.
echo Ready: AjdabiyaPlay.apk in the project folder. Send it to the phone and open it there.
pause
exit /b 0

:noflutter
echo.
echo Flutter was not found. Install it first: https://docs.flutter.dev/get-started/install
pause
exit /b 1

:failed
echo.
echo The app was not built. The lines above say why.
echo If they say "No Android SDK found": install Android Studio, open it once,
echo then run: flutter doctor --android-licenses
pause
exit /b 1
