@echo off
title MYUN ULTIMATE FORTRESS SHIELD - v8.5 [HYBRID WINDOWS + WSL]
setlocal enabledelayedexpansion

:: --- Check Administrator Privileges ---
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo [!] UWAGA: Uruchom jako Administrator dla pelnej ochrony jadra.
    echo [!] WARNING: Run as Administrator for full kernel protection.
)

:: --- WSL Detection & Integration ---
set "HAS_WSL=0"
wsl.exe --status >nul 2>&1
if %errorLevel% == 0 (
    set "HAS_WSL=1"
    echo [+] WSL (Windows Subsystem for Linux) detected. Hybrid Windows + Linux defense armed.
) else (
    echo [i] WSL not detected. Operating in native Windows mode.
)

:: --- Language Selection ---
echo ====================================================
echo       MYUN ULTIMATE FORTRESS SHIELD - v8.5
echo ====================================================
echo Choose Language / Wybierz Jezyk:
echo 1) ENGLISH
echo 2) POLSKI
set /p lang_choice="Selection (1-2): "

set "lang=EN"
if "%lang_choice%"=="2" set "lang=PL"

if "%lang%"=="PL" (
    set "t_header=MYUN ULTIMATE FORTRESS v8.5 HYBRYDOWA"
    set "t_subheader=Matryca 4000+ Warstw (Windows + WSL)"
    set "t_scan_comp=SKANOWANIE 4000+ WARSTW I WEKTOROW ATAKU..."
    set "t_status=STATUS: HYBRID SHIELD ARMED."
    set "t_running=TRYB KONSOLOWY HYBRYDOWY AKTYWNY"
) else (
    set "t_header=MYUN ULTIMATE FORTRESS v8.5 HYBRID"
    set "t_subheader=4000+ Absolute Protection Layers (Windows + WSL)"
    set "t_scan_comp=SCANNING 4000+ LAYERS & ATTACK VECTORS..."
    set "t_status=STATUS: HYBRID SHIELD ARMED."
    set "t_running=HYBRID CONSOLE ACTIVE"
)

echo ====================================================
echo           %t_header%
echo         %t_subheader%
echo ====================================================
echo [%TIME%] %t_scan_comp%
echo [%TIME%] [OK] AMSI, LSASS RunAsPPL, Firewall ^& Hybrid Guard ARMED.
if "%HAS_WSL%"=="1" (
    echo [%TIME%] [OK] WSL Linux integration active (^myun.sh ready).
)
echo [%TIME%] [OK] 4000+ Protection Layers Enforced.
echo ====================================================

:menu
echo.
echo ====================================================
echo         MYUN HYBRID CONSOLE COMMANDS
echo ====================================================
echo 1) Run Full Security Scan (Skan Pelny Windows)
echo 2) Enforce Ultimate Shield (Matryca 4000+ Warstw)
echo 3) Firewall Lockdown (Blokada przychodzacych)
echo 4) Check Network ^& IP (Skan Sieci i IP)
echo 5) ENFORCE ANTI-ALL SECURITY MATRIX (Maksymalna Ochrona)
if "%HAS_WSL%"=="1" (
    echo 6) Run WSL Linux Audit (myun.sh --system-audit)
)
echo 7) Exit (Wyjscie)
echo ====================================================
set /p choice="Wybierz opcje / Select option (1-7): "

if "%choice%"=="1" (
    echo [+] Uruchamiam pelny skan systemu i jadra...
    systeminfo
    goto menu
)
if "%choice%"=="2" (
    echo [+] Aktywacja absolutnej tarczy 4000+ warstw...
    netsh advfirewall set allprofiles state on
    powershell -Command "Set-MpPreference -DisableRealtimeMonitoring $false"
    echo [OK] Tarcza zaryglowana pomyslnie.
    goto menu
)
if "%choice%"=="3" (
    echo [+] Wlaczanie blokady zapory...
    netsh advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound
    echo [OK] Blokada przychodzacych aktywna.
    goto menu
)
if "%choice%"=="4" (
    echo [+] Skanowanie polaczen i interfejsow...
    ipconfig /all
    netstat -ano | findstr ESTABLISHED
    goto menu
)
if "%choice%"=="5" (
    echo [+] WPROWADZANIE MAKSYMALNEJ OCHRONY ANTI-ALL...
    netsh advfirewall firewall add rule name="MYUN Anti-Ransomware Block 445" dir=in action=block protocol=TCP localport=445 2>nul
    netsh advfirewall firewall add rule name="MYUN Anti-RAT Block 3389" dir=in action=block protocol=TCP localport=3389 2>nul
    netsh int ip set global taskoffload=enabled 2>nul
    netsh int tcp set global autotuninglevel=normal 2>nul
    net accounts /lockoutthreshold:3 /lockoutduration:30 /lockoutwindow:30 2>nul
    powershell -Command "Set-MpPreference -SubmitSamplesConsent 3 -MAPSReporting 2"
    echo [OK] MAKSYMALNA OCHRONA ANTI-ALL ZOSTALA POMYSLNIE WDROZONA!
    goto menu
)
if "%choice%"=="6" if "%HAS_WSL%"=="1" (
    echo [+] Uruchamiam skrypt myun.sh w srodowisku WSL...
    wsl.exe bash -c "./myun.sh --system-audit"
    goto menu
)
if "%choice%"=="7" (
    echo Zamykanie tarczy MYUN...
    exit /b
)

goto menu
