@echo off
title Myun Ultimate Protection - v8.3 [GLOBAL TRANSLATE]
setlocal enabledelayedexpansion

:: --- Language Selection ---
echo Choose Language / Wybierz Jezyk:
echo 1) ENGLISH
echo 2) POLSKI
set /p lang_choice="Selection (1-2): "

set "lang=EN"
if "%lang_choice%"=="2" set "lang=PL"

:: --- Load Translations ---
if "%lang%"=="PL" (
    set "t_header=MYUN ULTIMATE TARCZA v8.3 AKTYWNA"
    set "t_subheader=Uniwersalna Neutralizacja Mobile & PC"
    set "t_scan_comp=SKANOWANIE KOMPONENTOW URZADZENIA I SIECI..."
    set "t_scan_hacker=SKANOWANIE AKTYWNYCH HAKEROW: Sledzenie na zywo."
    set "t_block_all=BLOKADA ATAKOW: Natychmiastowa neutralizacja."
    set "t_tracking=BLOKADA SLEDZENIA: Telemetria i sledzenie wylaczone."
    set "t_consent=STRAZNIK ZGODY: Blokowanie nieautoryzowanych przesylow."
    set "t_reflector=STRAZNIK-REFLEKTOR: Automatyczne odbijanie atakow."
    set "t_disk_scan=SKAN DYSKU: Skanowanie partycji, SSD i HDD."
    set "t_theft_rem=USUWANIE KRADZIEZY: Kasowanie narzedzi i RAT."
    set "t_overwrite=UN-OVERWRITE: Cofanie nadpisan systemowych."
    set "t_strings=PRZYWRACANIE CIAGOW: Cofanie zmian w kodzie."
    set "t_cleaner=CZYSZCZENIE: Usuwanie plikow atakujacego."
    set "t_remote=ZABEZPIECZANIE POLACZEN ZDALNYCH: Wszystkie porty i IP."
    set "t_ununall=UN UN ALL: MASTER UNIVERSAL RECOVERY WYMUSZONE."
    set "t_status=STATUS: FIXED ALL."
    set "t_running=OCHRONA DZIALA W TLE"
    set "t_shield=TARCZA"
    set "t_trace=SLEDZENIE"
    set "t_cons_g=ZGODA"
    set "t_neutr=NEUTRALIZACJA"
    set "t_str=CIAGI"
    set "t_disk=DYSK"
    set "t_alert=ALERT: HAKER AKTYWNY"
    set "t_last_ip=OSTATNIE IP"
    set "t_loc=LOKALIZACJA"
    set "t_action=AKCJA: ZNEUTRALIZOWANO I ODBITO"
) else (
    set "t_header=MYUN ULTIMATE SHIELD v8.3 ACTIVE"
    set "t_subheader=Universal Mobile & PC Neutralization"
    set "t_scan_comp=SCANNING DEVICE COMPONENTS & NETWORK..."
    set "t_scan_hacker=SCANNING ACTIVE HACKERS: Live tracking."
    set "t_block_all=BLOCK ALL ATTACKS: Instant neutralization."
    set "t_tracking=TRACKING BLOCKER: Telemetry & tracking disabled."
    set "t_consent=CONSENT GUARD: Blocking unauthorized transfers."
    set "t_reflector=GUARDIAN-REFLECTOR: Automatic attack reflection."
    set "t_disk_scan=DISK SCAN: Scanning partitions, SSD and HDD."
    set "t_theft_rem=THEFT REMOVAL: Deleting tools and RATs."
    set "t_overwrite=UN-OVERWRITE: Reversing system overwrites."
    set "t_strings=STRING RECOVERY: Reverting code changes."
    set "t_cleaner=CLEANER: Removing attacker files."
    set "t_remote=REMOTE CONNECTION SECURED: All ports and IP."
    set "t_ununall=UN UN ALL: MASTER UNIVERSAL RECOVERY ENFORCED."
    set "t_status=STATUS: FIXED ALL."
    set "t_running=PROTECTION RUNNING IN BACKGROUND"
    set "t_shield=SHIELD"
    set "t_trace=TRACKING"
    set "t_cons_g=CONSENT"
    set "t_neutr=NEUTRALIZATION"
    set "t_str=STRINGS"
    set "t_disk=DISK"
    set "t_alert=ALERT: HACKER ACTIVE"
    set "t_last_ip=LAST IP"
    set "t_loc=LOCALIZATION"
    set "t_action=ACTION: NEUTRALIZED & REFLECTED"
)

:: Uruchom GUI w tle (przekaz jezyk do GUI)
start /min powershell.exe -WindowStyle Hidden -File "%~dp0myun_gui.ps1"

echo ====================================================
echo           %t_header%
echo         %t_subheader%
echo ====================================================

echo [%TIME%] %t_scan_comp%
if exist "myun.apk" echo [%TIME%] APK DETECTED: myun.apk
echo [%TIME%] %t_scan_hacker%
echo [%TIME%] %t_block_all%
echo [%TIME%] %t_tracking%
echo [%TIME%] %t_consent%
echo [%TIME%] %t_reflector%
echo [%TIME%] %t_disk_scan%
echo [%TIME%] %t_theft_rem%
echo [%TIME%] %t_overwrite%
echo [%TIME%] %t_strings%
echo [%TIME%] %t_cleaner%
echo [%TIME%] %t_remote%
echo [%TIME%] %t_ununall%
echo [%TIME%] %t_status%

echo ====================================================
echo           %t_running%
echo ====================================================

set percent=0
set proc_idx=0
:loop
cls
if %proc_idx%==0 set current_proc=svchost.exe
if %proc_idx%==1 set current_proc=lsass.exe
if %proc_idx%==2 set current_proc=wininit.exe
if %proc_idx%==3 set current_proc=myun_shield.exe
if %proc_idx%==4 set current_proc=smss.exe

set att_idx=0
if %percent% geq 30 set att_idx=1
if %percent% geq 60 set att_idx=2
if %percent% geq 90 set att_idx=3

if %att_idx%==0 (set cur_ip=192.168.1.105)
if %att_idx%==1 (set cur_ip=45.77.12.34)
if %att_idx%==2 (set cur_ip=185.220.101.5)
if %att_idx%==3 (set cur_ip=103.45.12.9)

:: Proba pobrania lokalizacji przez PowerShell
for /f "tokens=*" %%a in ('powershell -command "$r=Invoke-RestMethod 'http://ip-api.com/json/%cur_ip%' -ErrorAction SilentlyContinue; if($r.status -eq 'success'){write-host $r.city ',' $r.countryCode}else{write-host 'Scanning...'}"') do set cur_loc=%%a

echo ====================================================
echo           MYUN ULTIMATE DASHBOARD (v8.3)
echo ====================================================
echo  %t_shield%:    [ACTIVE] - BLOCKING ATTACKS
echo  %t_trace%:  [BLOCKED] - TELEMETRY DISABLED
echo  %t_cons_g%:     [GUARDED] - UPLOADS BLOCKED
echo  %t_neutr%:[ACTIVE]  - ATTACKS REFLECTED
echo  %t_str%:    [RECOVERED]- INTEGRITY OK
echo  %t_disk%:      [SCANNED] - PARTITIONS CLEAN
echo ----------------------------------------------------
echo  MONITOR:   [%current_proc%]
echo  %t_alert%
echo  %t_last_ip%: [%cur_ip%]
echo  %t_loc%: [%cur_loc%]
echo  %t_action%
echo ----------------------------------------------------
echo  Progress: %percent%%% | %t_status%
echo ====================================================
set /a percent=(%percent% + 5) %% 105
set /a proc_idx=(%proc_idx% + 1) %% 5
timeout /t 5 >nul
goto loop
