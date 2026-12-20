@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Marvel United - Live-Test
set "ROOT=%LOCALAPPDATA%\MarvelUnited-Live"
set "GAME=%ROOT%\Projekt"
set "GIT="
echo Marvel United  ^|  Godot 4.8  ^|  codex/live-test
echo.
if exist "%GAME%" goto existing
for /f "delims=" %%A in ('dir /ad /b /o-n "%LOCALAPPDATA%\GitHubDesktop\app-*" 2^>nul') do (
  if not defined GIT if exist "%LOCALAPPDATA%\GitHubDesktop\%%A\resources\app\git\cmd\git.exe" set "GIT=%LOCALAPPDATA%\GitHubDesktop\%%A\resources\app\git\cmd\git.exe"
)
if not defined GIT if exist "%ProgramFiles%\Git\cmd\git.exe" set "GIT=%ProgramFiles%\Git\cmd\git.exe"
if not defined GIT if exist "%LOCALAPPDATA%\Programs\Git\cmd\git.exe" set "GIT=%LOCALAPPDATA%\Programs\Git\cmd\git.exe"
if not defined GIT (
  echo Git nicht gefunden. Bitte GitHub Desktop oder Git fuer Windows installieren.
  goto fail
)
echo Erstinstallation in "%GAME%"
echo Es wird nur eine neue Testkopie heruntergeladen. Das kann einige Minuten dauern.
if not exist "%ROOT%" mkdir "%ROOT%"
if not exist "%ROOT%" goto fail
mkdir "%GAME%" || goto fail
set "GIT_TERMINAL_PROMPT=0"
"%GIT%" clone -c core.autocrlf=false --depth 1 --single-branch --branch codex/live-test --no-tags https://github.com/Shxn15/marvelunited.git "%GAME%" || goto fail
if not exist "%GAME%\addons\mu_studio\plugin.cfg" goto fail
> "%GAME%\.git\mu-live-v1" echo codex/live-test
:existing
if not exist "%GAME%\.git\mu-live-v1" goto fail
if not exist "%GAME%\project.godot" goto fail
echo Fertig. In Godot 4.8 einmal "Importieren" waehlen.
echo Im Dateidialog diesen Pfad einfuegen:
echo "%GAME%\project.godot"
echo Unten in Godot steht "MU Studio". Mit F5 spielst du.
if "%MU_TEST_INSTALL%"=="1" exit /b 0
start "" explorer.exe /select,"%GAME%\project.godot"
pause
exit /b 0
:fail
if "%MU_TEST_INSTALL%"=="1" exit /b 1
echo Einrichtung angehalten. Vorhandene Dateien bleiben erhalten.
echo Bei einem abgebrochenen Download den Ordner "%GAME%" erst pruefen und umbenennen.
pause
exit /b 1
