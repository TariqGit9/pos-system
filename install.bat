@echo off
title Quantivo POS - One-click installer
echo.
echo  Quantivo POS - one-click installer
echo  ----------------------------------
echo  Installs WampServer, Composer, Git, wkhtmltopdf (PDFs), Node.js
echo  and sets up the app at http://localhost/pos-system
echo.
echo  Windows will ask for administrator permission. Click "Yes".
echo.
pause

set "SCRIPT=%~dp0installation-helper.ps1"
if not exist "%SCRIPT%" (
    echo Downloading installation-helper.ps1 ...
    set "SCRIPT=%TEMP%\installation-helper.ps1"
    powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; Invoke-WebRequest 'https://raw.githubusercontent.com/TariqGit9/pos-system/main/installation-helper.ps1' -OutFile '%TEMP%\installation-helper.ps1' -UseBasicParsing"
)
if not exist "%SCRIPT%" (
    echo Could not get installation-helper.ps1. See INSTALLATION.md for manual steps.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" %*
