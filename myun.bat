@echo off
title MYUN ULTIMATE FORTRESS SHIELD - v9.0 [DEFENSIVE HYBRID WINDOWS + WSL]
setlocal enabledelayedexpansion

set "SCRIPT_DIR=%~dp0"
set "BACKUP_DIR=%SCRIPT_DIR%myun-backups"
set "IS_ADMIN=0"

:: --- Check Administrator Privileges ---
net session >nul 2>&1
if %errorlevel% equ 0 (
    set "IS_ADMIN=1"
) else (
    echo [!] UWAGA: Uruchom jako Administrator dla pelnej ochrony systemu.
    echo [!] WARNING: Run as Administrator for full system protection.
)

:: --- WSL Detection & Integration ---
set "HAS_WSL=0"
where wsl.exe >nul 2>&1
if %errorlevel% equ 0 (
    wsl.exe --status >nul 2>&1
    if !errorlevel! equ 0 (
        set "HAS_WSL=1"
        echo [+] WSL detected. Hybrid Windows + Linux defense ready.
    ) else (
        echo [i] WSL installed but not ready. Operating in native Windows mode.
    )
) else (
    echo [i] WSL not detected. Operating in native Windows mode.
)

:: --- Language Selection ---
echo ============================================================
echo     MYUN ULTIMATE FORTRESS SHIELD - v9.0 [DEFENSIVE MAX]
echo ============================================================
echo Choose Language / Wybierz Jezyk:
echo 1) ENGLISH
echo 2) POLSKI
set "lang_choice="
set /p lang_choice="Selection (1-2) [2]: "
set "lang_choice=!lang_choice:"=!"

set "lang=PL"
if "!lang_choice!"=="1" set "lang=EN"

echo ============================================================
if "!lang!"=="PL" (
    echo   MYUN v9.0 - MAKSYMALNA OBRONA LOKALNA WINDOWS + WSL
    echo   Tryb: DEFENSYWNY (bez hack-back, bez ataku zwrotnego)
    echo   Uprawnienia Admin: !IS_ADMIN! ^| WSL: !HAS_WSL!
) else (
    echo   MYUN v9.0 - MAXIMUM LOCAL DEFENSE WINDOWS + WSL
    echo   Mode: DEFENSIVE ONLY (no hack-back, no offensive strikes)
    echo   Admin Privileges: !IS_ADMIN! ^| WSL: !HAS_WSL!
)
echo ============================================================

:menu
echo.
echo ============================================================
if "!lang!"=="PL" (
    echo          MYUN v9.0 - MENU OBRONY DEFENSYWNEJ
    echo ============================================================
    echo  1^) Pelny Audyt Bezpieczenstwa Windows
    echo  2^) Wzmocnij Microsoft Defender MAX ^(RTP/PUA/ASR/CFA^)
    echo  3^) Zapora MAX + Anti-Scan + Blokada Groznych Portow
    echo  4^) Siec, ARP, Polaczenia i Proby Brute-Force ^(4625^)
    echo  5^) Matryca Utwardzania Systemu ^(SMB/LSASS/WDigest/LLMNR^)
    echo  6^) Menedzer Banow IP/CIDR ^(Ban/Unban/Auto-Ban 4625^)
    echo  7^) Zrzut Dowodowy Incident Forensics ^(+ SHA-256^)
    echo  8^) Skan Defender ^(Quick/Full^) i Aktualizacja Sygnatur
    echo  9^) Awaryjna Izolacja Zdalna ^(RDP/SMB/WinRM OFF^)
    echo 10^) Cofnij Reguly i Izolacje MYUN ^(Rollback^)
    echo 11^) Uruchom Panel GUI PowerShell ^(myun gui.ps1^)
    if "!HAS_WSL!"=="1" echo 12^) Menu Hybrydowe WSL ^(myun.sh^)
    echo  0^) Wyjscie
) else (
    echo           MYUN v9.0 - DEFENSIVE SECURITY MENU
    echo ============================================================
    echo  1^) Full Windows Security Audit
    echo  2^) Harden Microsoft Defender MAX ^(RTP/PUA/ASR/CFA^)
    echo  3^) Firewall MAX + Anti-Scan + High-Risk Port Blocks
    echo  4^) Network, ARP, Connections ^& Brute-Force Check ^(4625^)
    echo  5^) OS ^& Kernel Hardening Matrix ^(SMB/LSASS/WDigest/LLMNR^)
    echo  6^) IP/CIDR Ban Manager ^(Ban/Unban/Auto-Ban 4625^)
    echo  7^) Collect Incident Forensics Snapshot ^(+ SHA-256^)
    echo  8^) Defender Scan ^(Quick/Full^) ^& Signature Update
    echo  9^) Emergency Remote Isolation ^(RDP/SMB/WinRM OFF^)
    echo 10^) Rollback / Remove MYUN Firewall Rules
    echo 11^) Launch PowerShell GUI ^(myun gui.ps1^)
    if "!HAS_WSL!"=="1" echo 12^) WSL Hybrid Security Menu ^(myun.sh^)
    echo  0^) Exit
)
echo ============================================================
set "choice="
set /p choice="Select / Wybierz (0-12): "
set "choice=!choice:"=!"

if "!choice!"=="1" goto opt_audit
if "!choice!"=="2" goto opt_defender
if "!choice!"=="3" goto opt_firewall
if "!choice!"=="4" goto opt_network
if "!choice!"=="5" goto opt_matrix
if "!choice!"=="6" goto opt_ban_menu
if "!choice!"=="7" goto opt_forensics
if "!choice!"=="8" goto opt_scan
if "!choice!"=="9" goto opt_isolate
if "!choice!"=="10" goto opt_rollback
if "!choice!"=="11" goto opt_gui
if "!choice!"=="12" if "!HAS_WSL!"=="1" goto opt_wsl
if "!choice!"=="0" goto opt_exit
echo [!] Nieprawidlowy wybor / Invalid option.
goto menu

:require_admin
if "!IS_ADMIN!"=="1" exit /b 0
echo [BLOCKED] Wymagane uprawnienia Administratora / Administrator privileges required.
exit /b 1

:opt_audit
echo.
echo [+] Running comprehensive read-only Windows security audit...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& { Write-Output '=== OS ==='; Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber,LastBootUpTime | Format-List; Write-Output '=== DEFENDER ==='; try { Get-MpComputerStatus | Select-Object AntivirusEnabled,RealTimeProtectionEnabled,BehaviorMonitorEnabled,IoavProtectionEnabled,OnAccessProtectionEnabled,IsTamperProtected,AntivirusSignatureAge | Format-List } catch { Write-Output 'Defender status unavailable' }; try { Get-MpPreference | Select-Object PUAProtection,MAPSReporting,SubmitSamplesConsent,EnableNetworkProtection,EnableControlledFolderAccess | Format-List } catch {}; Write-Output '=== FIREWALL ==='; Get-NetFirewallProfile | Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction,LogBlocked,LogFileName | Format-Table -AutoSize; Write-Output '=== SMB ==='; try { Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSMB2Protocol,RequireSecuritySignature,EncryptData | Format-List } catch {}; Write-Output '=== LSASS / WDIGEST / LLMNR / AUTORUN ==='; $lsa = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -EA SilentlyContinue; Write-Output ('RunAsPPL=' + $lsa.RunAsPPL); $wd = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest' -EA SilentlyContinue; Write-Output ('WDigest.UseLogonCredential=' + $wd.UseLogonCredential); $ll = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' -EA SilentlyContinue; Write-Output ('LLMNR.EnableMulticast=' + $ll.EnableMulticast); $rdp = Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -EA SilentlyContinue; Write-Output ('RDP.UserAuthentication=' + $rdp.UserAuthentication); Write-Output '=== SUSPICIOUS LISTENERS ==='; Get-NetTCPConnection -State Listen -EA SilentlyContinue | Where-Object { $_.LocalPort -in 21,23,135,139,445,3389,4444,1337,5900,5985,5986,6666,12345,31337 } | Select-Object LocalAddress,LocalPort,OwningProcess | Sort-Object LocalPort | Format-Table -AutoSize; Write-Output '=== NEW SERVICES (24h, ID 7045) ==='; @(Get-WinEvent -FilterHashtable @{LogName='System';Id=7045;StartTime=(Get-Date).AddHours(-24)} -MaxEvents 20 -EA SilentlyContinue).Count; Write-Output '=== FAILED LOGONS (24h, ID 4625) ==='; try { @(Get-WinEvent -FilterHashtable @{LogName='Security';Id=4625;StartTime=(Get-Date).AddHours(-24)} -MaxEvents 200 -EA Stop).Count } catch { Write-Output 'Security log requires Administrator' } }"
goto menu

:opt_defender
call :require_admin || goto menu
set "cf="
set /p cf="Wlaczyc Defender MAX (RTP/PUA/Cloud/BlockAtFirstSight/NetworkProtection + ASR/CFA)? Wpisz YES: "
set "cf=!cf:"=!"
if /I not "!cf!"=="YES" (
    echo [i] Anulowano / Cancelled.
    goto menu
)
echo [+] Updating Defender signatures...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { Update-MpSignature -ErrorAction Stop; Write-Output '[OK] Signatures updated.' } catch { Write-Output ('[WARN] ' + $_.Exception.Message) }"
echo [+] Applying Defender maximum defensive preferences...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { Set-MpPreference -DisableRealtimeMonitoring $false -DisableBehaviorMonitoring $false -DisableIOAVProtection $false -DisableScriptScanning $false -DisableArchiveScanning $false -DisableEmailScanning $false -DisableRemovableDriveScanning $false -PUAProtection Enabled -MAPSReporting Advanced -SubmitSamplesConsent SendSafeSamples -DisableBlockAtFirstSeen $false -CloudBlockLevel High -CloudExtendedTimeout 50 -EnableNetworkProtection Enabled -ErrorAction Stop; Write-Output '[OK] Core Defender MAX protections enabled.' } catch { Write-Output ('[WARN] Core Defender: ' + $_.Exception.Message) }"
set "cfa="
set /p cfa="Wlaczyc Controlled Folder Access (ochrona przed ransomware, tryb Enabled)? [y/N]: "
set "cfa=!cfa:"=!"
if /I "!cfa!"=="Y" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { Set-MpPreference -EnableControlledFolderAccess Enabled -ErrorAction Stop; Write-Output '[OK] Controlled Folder Access ENABLED.' } catch { Write-Output ('[WARN] CFA: ' + $_.Exception.Message) }"
) else (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { Set-MpPreference -EnableControlledFolderAccess AuditMode -ErrorAction Stop; Write-Output '[OK] Controlled Folder Access set to AuditMode.' } catch { Write-Output ('[WARN] CFA: ' + $_.Exception.Message) }"
)
set "asr="
set /p asr="Wlaczyc reguly ASR w trybie BLOCK (Office/LSASS/PS/Skrypty)? [y/N]: "
set "asr=!asr:"=!"
if /I "!asr!"=="Y" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$ids = @('BE9BA2D9-53EA-4CDC-84E5-9B1EEEE46550','D4F940AB-401B-4EFC-AADC-AD5F3C50688A','3B576869-A4EC-4529-8536-B80A7769E899','75668C1F-73B5-4CF0-BB93-3ECF5CB7CC84','9E6C4E1F-7D60-472F-BA1A-A39EF669E4B2','5BEB7EFE-FD9A-4556-801D-275E5FFC04CC','D3E037E1-3EB8-44C8-A917-57927947596D','B2B3F03D-6A65-4F7B-A9C7-1C7EF74A9BA4'); $acts = @($ids | ForEach-Object { 'Enabled' }); try { Set-MpPreference -AttackSurfaceReductionRules_Ids $ids -AttackSurfaceReductionRules_Actions $acts -ErrorAction Stop; Write-Output '[OK] Core ASR rules set to Enabled (Block).' } catch { Write-Output ('[WARN] ASR: ' + $_.Exception.Message) }"
)
goto menu

:opt_firewall
call :require_admin || goto menu
set "cf="
set /p cf="Wlaczyc zapore MAX (wszystkie profile BlockInbound + logi + blokada portow wysokiego ryzyka)? Wpisz YES: "
set "cf=!cf:"=!"
if /I not "!cf!"=="YES" (
    echo [i] Anulowano / Cancelled.
    goto menu
)
echo [+] Enabling firewall on all profiles with BlockInbound and drop logging...
netsh advfirewall set allprofiles state on
netsh advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound
netsh advfirewall set allprofiles logging droppedconnections enable
netsh advfirewall set allprofiles logging maxfilesize 32767
echo [+] Applying idempotent inbound blocks for high-risk TCP/UDP ports...
for %%P in (21 23 135 139 445 3389 5985 5986 4444 1337 31337 6666 12345) do (
    netsh advfirewall firewall delete rule name="MYUN-BLOCK-TCP-%%P" >nul 2>&1
    netsh advfirewall firewall add rule name="MYUN-BLOCK-TCP-%%P" dir=in action=block protocol=TCP localport=%%P profile=any >nul
)
for %%P in (137 138 1900 5355) do (
    netsh advfirewall firewall delete rule name="MYUN-BLOCK-UDP-%%P" >nul 2>&1
    netsh advfirewall firewall add rule name="MYUN-BLOCK-UDP-%%P" dir=in action=block protocol=UDP localport=%%P profile=any >nul
)
echo [OK] Firewall MAX rules applied (no duplicates).
goto menu

:opt_network
echo.
echo [+] Network interfaces, ARP table, active listeners and established connections:
ipconfig /all
echo.
echo [ARP / Neighbor Cache]
arp -a
echo.
echo [Listening & Established TCP/UDP]
netstat -ano | findstr /R "LISTENING ESTABLISHED"
echo.
echo [Failed Logon Summary - Last 24h, Event ID 4625]
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { $ev = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4625;StartTime=(Get-Date).AddHours(-24)} -MaxEvents 500 -ErrorAction Stop; $ev | ForEach-Object { $x = [xml]$_.ToXml(); ($x.Event.EventData.Data | Where-Object Name -eq 'IpAddress').'#text' } | Where-Object { $_ -and $_ -ne '-' } | Group-Object | Sort-Object Count -Descending | Select-Object Count,Name | Format-Table -AutoSize } catch { Write-Output 'Requires Administrator (or no 4625 events).' }"
goto menu

:opt_matrix
call :require_admin || goto menu
echo [!] This applies OS/Kernel hardening: SMBv1 OFF, SMB Signing ON, LSASS RunAsPPL=1,
echo [!] WDigest OFF, LLMNR OFF, AutoRun OFF, PS ScriptBlock Logging ON, RDP NLA ON, Lockout 5/30/30.
set "cf="
set /p cf="Aby kontynuowac, wpisz YES: "
set "cf=!cf:"=!"
if /I not "!cf!"=="YES" (
    echo [i] Anulowano / Cancelled.
    goto menu
)
if not exist "%BACKUP_DIR%" mkdir "%BACKUP_DIR%" >nul 2>&1
for /f %%T in ('powershell.exe -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%T"
echo [+] Backing up affected registry keys to "%BACKUP_DIR%\reg-backup-!TS!"...
mkdir "%BACKUP_DIR%\reg-backup-!TS!" >nul 2>&1
reg export "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" "%BACKUP_DIR%\reg-backup-!TS!\Lsa.reg" /y >nul 2>&1
reg export "HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest" "%BACKUP_DIR%\reg-backup-!TS!\WDigest.reg" /y >nul 2>&1
reg export "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" "%BACKUP_DIR%\reg-backup-!TS!\DNSClient.reg" /y >nul 2>&1
reg export "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" "%BACKUP_DIR%\reg-backup-!TS!\Explorer.reg" /y >nul 2>&1

echo [+] Hardening SMB, LSASS, WDigest, LLMNR, AutoRun, PowerShell, RDP NLA & Lockout...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { Set-SmbServerConfiguration -EnableSMB1Protocol $false -RequireSecuritySignature $true -Force -ErrorAction Stop; Write-Output '[OK] SMBv1 disabled & SMB signing required.' } catch { Write-Output ('[WARN] SMB: ' + $_.Exception.Message) }"
reg add "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" /v RunAsPPL /t REG_DWORD /d 1 /f >nul
reg add "HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest" /v UseLogonCredential /t REG_DWORD /d 0 /f >nul
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" /v EnableMulticast /t REG_DWORD /d 0 /f >nul
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v NoDriveTypeAutoRun /t REG_DWORD /d 255 /f >nul
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging" /v EnableScriptBlockLogging /t REG_DWORD /d 1 /f >nul
reg add "HKLM\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp" /v UserAuthentication /t REG_DWORD /d 1 /f >nul
net accounts /lockoutthreshold:5 /lockoutduration:30 /lockoutwindow:30 >nul 2>&1
netsh int ipv4 set global sourceroutingbehavior=drop >nul 2>&1
netsh int ipv6 set global sourceroutingbehavior=drop >nul 2>&1
netsh int tcp set global timestamps=disabled >nul 2>&1
netsh int tcp set global ecncapability=default >nul 2>&1
echo [OK] OS/Kernel hardening matrix applied. Reboot recommended for LSASS RunAsPPL.
goto menu

:opt_ban_menu
echo.
echo --- MYUN LOCAL IP / CIDR BAN MANAGER ---
echo  1^) Ban IP / CIDR ^(Inbound + Outbound^)
echo  2^) Unban IP / CIDR
echo  3^) List Active MYUN-BAN Rules
echo  4^) Auto-Ban Brute-Force IPs ^(Event ID 4625^)
echo  0^) Back
set "bc="
set /p bc="Choice (0-4): "
set "bc=!bc:"=!"
if "!bc!"=="0" goto menu
if "!bc!"=="3" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -DisplayName 'MYUN-BAN-*' -EA SilentlyContinue | Select-Object DisplayName,Direction,Action,Enabled | Format-Table -AutoSize"
    goto opt_ban_menu
)
if "!bc!"=="1" (
    call :require_admin || goto opt_ban_menu
    set "bip="
    set /p bip="IP or CIDR to ban locally: "
    set "bip=!bip:"=!"
    set "MYUN_TARGET=!bip!"
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$t = $env:MYUN_TARGET; if (-not $t) { exit 2 }; $isCidr = $t -match '/'; $ok = $false; if ($isCidr) { $p = $t -split '/'; $ipObj = $null; $pre = 0; if ($p.Count -eq 2 -and [Net.IPAddress]::TryParse($p[0], [ref]$ipObj) -and [int]::TryParse($p[1], [ref]$pre)) { if (($ipObj.AddressFamily -eq 'InterNetwork' -and $pre -ge 8 -and $pre -le 32) -or ($ipObj.AddressFamily -eq 'InterNetworkV6' -and $pre -ge 16 -and $pre -le 128)) { $ok = $true }; if ([Net.IPAddress]::IsLoopback($ipObj)) { Write-Output '[REFUSED] Loopback subnet.'; exit 2 } } } else { $ipObj = $null; if ([Net.IPAddress]::TryParse($t, [ref]$ipObj)) { if ([Net.IPAddress]::IsLoopback($ipObj) -or $t -in '0.0.0.0','::') { Write-Output '[REFUSED] Loopback/unspecified IP.'; exit 2 }; $ok = $true } }; if (-not $ok) { Write-Output ('[ERROR] Invalid IP/CIDR: ' + $t); exit 2 }; $safe = ($t -replace '[^0-9A-Za-z._-]','_'); Get-NetFirewallRule -DisplayName ('MYUN-BAN-IN-' + $safe),('MYUN-BAN-OUT-' + $safe) -EA SilentlyContinue | Remove-NetFirewallRule; New-NetFirewallRule -DisplayName ('MYUN-BAN-IN-' + $safe) -Direction Inbound -RemoteAddress $t -Action Block -Profile Any -EA Stop | Out-Null; New-NetFirewallRule -DisplayName ('MYUN-BAN-OUT-' + $safe) -Direction Outbound -RemoteAddress $t -Action Block -Profile Any -EA Stop | Out-Null; Write-Output ('[OK] Locally banned (in+out): ' + $t)"
    set "MYUN_TARGET="
    goto opt_ban_menu
)
if "!bc!"=="2" (
    call :require_admin || goto opt_ban_menu
    set "bip="
    set /p bip="IP or CIDR to unban: "
    set "bip=!bip:"=!"
    set "MYUN_TARGET=!bip!"
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$t = $env:MYUN_TARGET; $safe = ($t -replace '[^0-9A-Za-z._-]','_'); $r = Get-NetFirewallRule -DisplayName ('MYUN-BAN-IN-' + $safe),('MYUN-BAN-OUT-' + $safe) -EA SilentlyContinue; if ($r) { $r | Remove-NetFirewallRule; Write-Output ('[OK] Unbanned: ' + $t) } else { Write-Output '[INFO] No matching MYUN ban rule found.' }"
    set "MYUN_TARGET="
    goto opt_ban_menu
)
if "!bc!"=="4" (
    call :require_admin || goto opt_ban_menu
    set "thr="
    set /p thr="Failure threshold in last 24h [5]: "
    if "!thr!"=="" set "thr=5"
    set "thr=!thr:"=!"
    set "MYUN_THR=!thr!"
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$thr = 0; if (-not [int]::TryParse($env:MYUN_THR, [ref]$thr) -or $thr -lt 1) { Write-Output '[ERROR] Invalid threshold.'; exit 2 }; $ev = @(Get-WinEvent -FilterHashtable @{LogName='Security';Id=4625;StartTime=(Get-Date).AddHours(-24)} -MaxEvents 1000 -EA SilentlyContinue); if (-not $ev) { Write-Output '[INFO] No Event 4625 entries found.'; exit 0 }; $groups = $ev | ForEach-Object { $x=[xml]$_.ToXml(); ($x.Event.EventData.Data | Where-Object Name -eq 'IpAddress').'#text' } | Where-Object { $_ -and $_ -notin '-','::1','127.0.0.1' } | Group-Object | Where-Object { $_.Count -ge $thr } | Sort-Object Count -Descending; if (-not $groups) { Write-Output ('[OK] No public/remote IPs >= ' + $thr + ' failures.'); exit 0 }; $groups | Select-Object Count,Name | Format-Table -AutoSize; $ans = Read-Host 'Type APPLY to ban these non-private IPs locally'; if ($ans -ne 'APPLY') { Write-Output '[i] Dry-run only.'; exit 0 }; foreach ($g in $groups) { $ipObj=$null; if (-not [Net.IPAddress]::TryParse($g.Name,[ref]$ipObj)) { continue }; $b=$ipObj.GetAddressBytes(); if ([Net.IPAddress]::IsLoopback($ipObj) -or ($ipObj.AddressFamily -eq 'InterNetwork' -and ($b[0] -in 0,10,127 -or ($b[0] -eq 192 -and $b[1] -eq 168) -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 169 -and $b[1] -eq 254))) -or ($ipObj.AddressFamily -eq 'InterNetworkV6' -and ($ipObj.IsIPv6LinkLocal -or $ipObj.IsIPv6SiteLocal -or (($b[0] -band 0xFE) -eq 0xFC)))) { Write-Output ('[SKIP-PRIVATE] ' + $g.Name); continue }; $safe=($g.Name -replace '[^0-9A-Za-z._-]','_'); Get-NetFirewallRule -DisplayName ('MYUN-BAN-IN-'+$safe),('MYUN-BAN-OUT-'+$safe) -EA SilentlyContinue | Remove-NetFirewallRule; New-NetFirewallRule -DisplayName ('MYUN-BAN-IN-'+$safe) -Direction Inbound -RemoteAddress $g.Name -Action Block -Profile Any | Out-Null; New-NetFirewallRule -DisplayName ('MYUN-BAN-OUT-'+$safe) -Direction Outbound -RemoteAddress $g.Name -Action Block -Profile Any | Out-Null; Write-Output ('[BANNED] ' + $g.Name + ' (' + $g.Count + ' failures)') }"
    set "MYUN_THR="
    goto opt_ban_menu
)
goto opt_ban_menu

:opt_forensics
echo.
echo [+] Collecting read-only incident forensics snapshot...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$ts = Get-Date -Format 'yyyyMMdd-HHmmss'; $out = Join-Path $env:SCRIPT_DIR ('myun-forensics-' + $ts + '.txt'); $sb = New-Object System.Text.StringBuilder; [void]$sb.AppendLine('=== MYUN FORENSICS SNAPSHOT ' + (Get-Date -Format o) + ' ==='); [void]$sb.AppendLine('--- PROCESSES ---'); [void]$sb.AppendLine((Get-Process | Select-Object Id,Name,Path,StartTime | Format-Table -AutoSize | Out-String -Width 220)); [void]$sb.AppendLine('--- TCP CONNECTIONS ---'); [void]$sb.AppendLine((Get-NetTCPConnection -EA SilentlyContinue | Select-Object LocalAddress,LocalPort,RemoteAddress,RemotePort,State,OwningProcess | Format-Table -AutoSize | Out-String -Width 220)); [void]$sb.AppendLine('--- ARP NEIGHBORS ---'); [void]$sb.AppendLine((Get-NetNeighbor -EA SilentlyContinue | Where-Object State -ne 'Unreachable' | Select-Object IPAddress,LinkLayerAddress,State,InterfaceAlias | Format-Table -AutoSize | Out-String -Width 220)); [void]$sb.AppendLine('--- DNS CACHE ---'); [void]$sb.AppendLine((Get-DnsClientCache -EA SilentlyContinue | Select-Object Entry,Data,Type | Format-Table -AutoSize | Out-String -Width 220)); [void]$sb.AppendLine('--- AUTORUNS (HKLM/HKCU Run) ---'); foreach ($p in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run') { [void]$sb.AppendLine($p); [void]$sb.AppendLine((Get-ItemProperty $p -EA SilentlyContinue | Out-String -Width 220)) }; [void]$sb.AppendLine('--- DEFENDER THREATS ---'); [void]$sb.AppendLine((Get-MpThreatDetection -EA SilentlyContinue | Out-String -Width 220)); [void]$sb.AppendLine('--- NEW SERVICES (24h, 7045) ---'); [void]$sb.AppendLine((Get-WinEvent -FilterHashtable @{LogName='System';Id=7045;StartTime=(Get-Date).AddHours(-24)} -MaxEvents 30 -EA SilentlyContinue | Select-Object TimeCreated,Message | Format-List | Out-String -Width 220)); [IO.File]::WriteAllText($out, $sb.ToString(), [Text.UTF8Encoding]::new($true)); $h = (Get-FileHash $out -Algorithm SHA256).Hash; [IO.File]::WriteAllText($out + '.sha256', ($h + '  ' + [IO.Path]::GetFileName($out))); Write-Output ('[OK] Saved: ' + $out); Write-Output ('[OK] SHA-256: ' + $h)"
goto menu

:opt_scan
echo.
echo  1^) Update Defender Signatures
echo  2^) Quick Scan
echo  3^) Full Scan
echo  0^) Back
set "sc="
set /p sc="Choice (0-3): "
set "sc=!sc:"=!"
if "!sc!"=="1" powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Update-MpSignature"
if "!sc!"=="2" powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-MpScan -ScanType QuickScan"
if "!sc!"=="3" powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-MpScan -ScanType FullScan"
goto menu

:opt_isolate
call :require_admin || goto menu
echo [!] EMERGENCY ISOLATION: Blocks all inbound traffic and disables RDP, File Sharing, Remote Assistance, WinRM, RemoteRegistry.
set "cf="
set /p cf="Wpisz dokladnie ISOLATE aby potwierdzic: "
set "cf=!cf:"=!"
if not "!cf!"=="ISOLATE" (
    echo [i] Anulowano / Cancelled.
    goto menu
)
netsh advfirewall set allprofiles state on
netsh advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Disable-NetFirewallRule -DisplayGroup 'Remote Desktop','File and Printer Sharing','Remote Assistance','Windows Remote Management' -EA SilentlyContinue; Stop-Service RemoteRegistry -Force -EA SilentlyContinue; Set-Service RemoteRegistry -StartupType Disabled -EA SilentlyContinue; Write-Output '[OK] Emergency remote isolation active.'"
echo [i] Rollback: Option 10 (re-enable rules manually if needed).
goto menu

:opt_rollback
call :require_admin || goto menu
set "cf="
set /p cf="Usunac wszystkie reguly zapory MYUN-BLOCK-* oraz MYUN-BAN-*? Wpisz YES: "
set "cf=!cf:"=!"
if /I not "!cf!"=="YES" (
    echo [i] Anulowano / Cancelled.
    goto menu
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$rules = Get-NetFirewallRule -EA SilentlyContinue | Where-Object { $_.DisplayName -like 'MYUN-BLOCK-*' -or $_.DisplayName -like 'MYUN-BAN-*' -or $_.DisplayName -like 'MYUN Block Inbound*' }; if ($rules) { $rules | Remove-NetFirewallRule; Write-Output ('[OK] Removed ' + @($rules).Count + ' MYUN firewall rule(s).') } else { Write-Output '[INFO] No MYUN firewall rules found.' }"
goto menu

:opt_gui
echo [+] Launching PowerShell GUI: "%SCRIPT_DIR%myun gui.ps1"
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%SCRIPT_DIR%myun gui.ps1"
goto menu

:opt_wsl
echo.
echo --- WSL HYBRID MENU (myun.sh) ---
echo  1^) --defense-status
echo  2^) --system-audit
echo  3^) --intrusion-check
echo  4^) --auto-ban (dry-run)
echo  5^) --process-audit
echo  6^) --dns-audit
echo  7^) --forensics
echo  8^) --bans
echo  9^) --menu (full interactive TUI)
echo  0^) Back
set "wc="
set /p wc="Choice (0-9): "
set "wc=!wc:"=!"
pushd "%SCRIPT_DIR%" >nul 2>&1
if "!wc!"=="1" wsl.exe bash "./myun.sh" --defense-status
if "!wc!"=="2" wsl.exe bash "./myun.sh" --system-audit
if "!wc!"=="3" wsl.exe bash "./myun.sh" --intrusion-check
if "!wc!"=="4" wsl.exe bash "./myun.sh" --auto-ban
if "!wc!"=="5" wsl.exe bash "./myun.sh" --process-audit
if "!wc!"=="6" wsl.exe bash "./myun.sh" --dns-audit
if "!wc!"=="7" wsl.exe bash "./myun.sh" --forensics
if "!wc!"=="8" wsl.exe bash "./myun.sh" --bans
if "!wc!"=="9" wsl.exe bash "./myun.sh" --menu
popd >nul 2>&1
if "!wc!"=="0" goto menu
goto opt_wsl

:opt_exit
echo Zamykanie tarczy MYUN... / Closing MYUN Shield...
exit /b 0
