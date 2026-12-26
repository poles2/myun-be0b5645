<#
.SYNOPSIS
    MYUN Ultimate Fortress v9.0 - Defensive Windows Security Dashboard
.DESCRIPTION
    Purely defensive auditing, hardening, integrity monitoring, forensics and local IP/CIDR banning
    for Windows (with optional read-only WSL integration to myun.sh). No offensive/hack-back features.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version 2
$ErrorActionPreference = 'Continue'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[void][System.Windows.Forms.Application]::EnableVisualStyles()

$script:BaseDir = Join-Path $env:LOCALAPPDATA 'MYUN'
$script:CanaryDir = Join-Path $script:BaseDir 'Canary'
$script:CanaryManifest = Join-Path $script:BaseDir 'canary-baseline.csv'
$script:BaselineFile = Join-Path $script:BaseDir 'integrity-baseline.csv'
$script:AllowlistFile = Join-Path $script:BaseDir 'allowlist.txt'
$script:BansFile = Join-Path $script:BaseDir 'bans.json'
$script:BackupDir = Join-Path $script:BaseDir 'Backups'
$script:LogFile = Join-Path $PSScriptRoot ("myun-security-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

New-Item -ItemType Directory -Path $script:BaseDir -Force -ErrorAction SilentlyContinue | Out-Null

function Add-LogEntry {
    param([System.Windows.Forms.TextBox]$Target, [string]$Message, [string]$Level = 'INFO')
    if (-not $Target) { return }
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = '[{0}] [{1}] {2}' -f $timestamp, $Level, $Message
    $Target.AppendText($line + "`r`n")
    $Target.SelectionStart = $Target.Text.Length
    $Target.ScrollToCaret()
    try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 } catch {}
}

function Confirm-SecurityAction {
    param([string]$Title, [string]$Message)
    $result = [System.Windows.Forms.MessageBox]::Show(
        $Message,
        $Title,
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )
    return $result -eq [System.Windows.Forms.DialogResult]::Yes
}

function Require-Administrator {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not $script:IsAdmin) {
        Add-LogEntry $Target 'Administrator privileges are required for this action.' 'BLOCKED'
        [System.Windows.Forms.MessageBox]::Show(
            'Run MYUN as Administrator for this action.',
            'Administrator Required',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
        return $false
    }
    return $true
}

function Get-SafeProp {
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    $prop = $Object.PSObject.Properties[$Name]
    if ($prop) { return $prop.Value }
    return $null
}

function Test-PrivateOrLinkLocalIp {
    param([System.Net.IPAddress]$IpObj)
    if ($null -eq $IpObj) { return $false }
    if ([System.Net.IPAddress]::IsLoopback($IpObj)) { return $true }
    $bytes = $IpObj.GetAddressBytes()
    if ($IpObj.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) {
        if ($bytes[0] -eq 10) { return $true }
        if ($bytes[0] -eq 192 -and $bytes[1] -eq 168) { return $true }
        if ($bytes[0] -eq 172 -and $bytes[1] -ge 16 -and $bytes[1] -le 31) { return $true }
        if ($bytes[0] -eq 169 -and $bytes[1] -eq 254) { return $true }
        if ($bytes[0] -eq 0) { return $true }
    } elseif ($IpObj.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6) {
        if ($IpObj.IsIPv6LinkLocal -or $IpObj.IsIPv6SiteLocal) { return $true }
        if (($bytes[0] -band 0xFE) -eq 0xFC) { return $true } # ULA fc00::/7
    }
    return $false
}

function Test-ValidIpOrCidr {
    param([string]$InputValue)
    $result = [PSCustomObject]@{ Valid = $false; IsCidr = $false; IsLoopback = $false; IsPrivate = $false; Error = '' }
    if ([string]::IsNullOrWhiteSpace($InputValue)) {
        $result.Error = 'Empty IP or CIDR.'
        return $result
    }
    $trimmed = $InputValue.Trim()
    $ipObj = $null
    if ($trimmed.Contains('/')) {
        $parts = $trimmed.Split('/')
        if ($parts.Length -ne 2) {
            $result.Error = 'Invalid CIDR syntax.'
            return $result
        }
        $prefix = 0
        if (-not [System.Net.IPAddress]::TryParse($parts[0], [ref]$ipObj) -or -not [int]::TryParse($parts[1], [ref]$prefix)) {
            $result.Error = 'Invalid CIDR address or prefix.'
            return $result
        }
        if ($ipObj.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork -and ($prefix -lt 8 -or $prefix -gt 32)) {
            $result.Error = 'IPv4 CIDR prefix must be between /8 and /32.'
            return $result
        }
        if ($ipObj.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6 -and ($prefix -lt 16 -or $prefix -gt 128)) {
            $result.Error = 'IPv6 CIDR prefix must be between /16 and /128.'
            return $result
        }
        $result.IsCidr = $true
    } else {
        if (-not [System.Net.IPAddress]::TryParse($trimmed, [ref]$ipObj)) {
            $result.Error = 'Invalid IPv4/IPv6 address.'
            return $result
        }
    }
    $result.IsLoopback = ([System.Net.IPAddress]::IsLoopback($ipObj) -or $ipObj.ToString() -in @('0.0.0.0', '::'))
    $result.IsPrivate = Test-PrivateOrLinkLocalIp -IpObj $ipObj
    $result.Valid = $true
    return $result
}

function Get-AllowlistEntries {
    if (-not (Test-Path -LiteralPath $script:AllowlistFile)) { return @() }
    return @(Get-Content -LiteralPath $script:AllowlistFile -ErrorAction SilentlyContinue | Where-Object { $_ -and -not $_.TrimStart().StartsWith('#') } | ForEach-Object { $_.Trim() })
}

function Get-BanRecords {
    if (-not (Test-Path -LiteralPath $script:BansFile)) { return @() }
    try {
        $raw = Get-Content -LiteralPath $script:BansFile -Raw -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($raw)) { return @() }
        $parsed = ConvertFrom-Json -InputObject $raw
        return @($parsed)
    } catch {
        return @()
    }
}

function Save-BanRecords {
    param([array]$Records)
    $json = ConvertTo-Json -InputObject @($Records) -Depth 4
    Set-Content -LiteralPath $script:BansFile -Value $json -Encoding UTF8
}

function Get-SafeRuleSuffix {
    param([string]$Target)
    return ($Target -replace '[^0-9A-Za-z._-]', '_')
}

function Get-DefenderStatus {
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        $pref = Get-MpPreference -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            RealTimeProtection = Get-SafeProp $mp 'RealTimeProtectionEnabled'
            BehaviorMonitor    = Get-SafeProp $mp 'BehaviorMonitorEnabled'
            AntivirusEnabled   = Get-SafeProp $mp 'AntivirusEnabled'
            SignatureAge       = Get-SafeProp $mp 'AntivirusSignatureAge'
            TamperProtection   = Get-SafeProp $mp 'IsTamperProtected'
            NetworkProtection  = Get-SafeProp $pref 'EnableNetworkProtection'
            CFA                = Get-SafeProp $pref 'EnableControlledFolderAccess'
            PUA                = Get-SafeProp $pref 'PUAProtection'
        }
    } catch {
        [PSCustomObject]@{
            RealTimeProtection = $null; BehaviorMonitor = $null; AntivirusEnabled = $null
            SignatureAge = $null; TamperProtection = $null; NetworkProtection = $null
            CFA = $null; PUA = $null
        }
    }
}

function Test-SuspiciousListeners {
    param([System.Windows.Forms.TextBox]$Target)
    Add-LogEntry $Target 'Checking local TCP listeners for risky / known RAT ports.'
    $ports = @(21, 23, 135, 139, 445, 3389, 4444, 1337, 5900, 5985, 5986, 6666, 12345, 31337)
    $listeners = @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -in $ports })
    if ($listeners.Count -gt 0) {
        foreach ($l in $listeners) {
            $procName = 'unknown'
            try { $procName = (Get-Process -Id $l.OwningProcess -ErrorAction Stop).ProcessName } catch {}
            Add-LogEntry $Target ('Listener: {0}:{1} (PID {2}, {3})' -f $l.LocalAddress, $l.LocalPort, $l.OwningProcess, $procName) 'WARNING'
        }
    } else {
        Add-LogEntry $Target 'No risky/RAT TCP listeners detected.' 'OK'
    }
}

function Initialize-CanaryTraps {
    param([System.Windows.Forms.TextBox]$Target)
    New-Item -ItemType Directory -Path $script:CanaryDir -Force -ErrorAction SilentlyContinue | Out-Null
    $names = @('integrity-canary.dat', 'notes-backup.txt', 'ledger-sample.csv', 'config-marker.json')
    $rows = @()
    foreach ($name in $names) {
        $path = Join-Path $script:CanaryDir $name
        $content = 'MYUN defensive canary ({0}); created={1}; token={2}' -f $name, (Get-Date).ToString('o'), [guid]::NewGuid().ToString('N')
        [IO.File]::WriteAllText($path, $content, [Text.UTF8Encoding]::new($false))
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        $rows += [PSCustomObject]@{ Path = $path; Hash = $hash }
    }
    $rows | Export-Csv -LiteralPath $script:CanaryManifest -NoTypeInformation -Encoding UTF8
    Add-LogEntry $Target ('Initialized {0} SHA-256 ransomware canary files in {1}' -f $rows.Count, $script:CanaryDir) 'OK'
}

function Test-CanaryFileTraps {
    param([System.Windows.Forms.TextBox]$Target)
    Add-LogEntry $Target 'Verifying ransomware canary SHA-256 checksums...'
    if (-not (Test-Path -LiteralPath $script:CanaryManifest)) {
        Initialize-CanaryTraps -Target $Target
        return
    }
    $entries = @(Import-Csv -LiteralPath $script:CanaryManifest -ErrorAction SilentlyContinue)
    if ($entries.Count -eq 0) {
        Initialize-CanaryTraps -Target $Target
        return
    }
    $tampered = 0
    foreach ($entry in $entries) {
        if (-not (Test-Path -LiteralPath $entry.Path)) {
            Add-LogEntry $Target ('CANARY MISSING: {0}' -f $entry.Path) 'ALERT'
            $tampered++
            continue
        }
        $current = (Get-FileHash -LiteralPath $entry.Path -Algorithm SHA256).Hash
        if ($current -ne $entry.Hash) {
            Add-LogEntry $Target ('CANARY TAMPERED (hash mismatch!): {0}' -f $entry.Path) 'ALERT'
            $tampered++
        }
    }
    if ($tampered -eq 0) {
        Add-LogEntry $Target ('All {0} canary files intact (SHA-256 verified).' -f $entries.Count) 'OK'
    } else {
        Add-LogEntry $Target ('ALERT: {0} canary file(s) altered or deleted! Check for ransomware/unauthorized writes.' -f $tampered) 'ALERT'
    }
}

function Invoke-FullDefensiveAudit {
    param([System.Windows.Forms.TextBox]$Target)
    Add-LogEntry $Target '============================================================'
    Add-LogEntry $Target 'START: Full Defensive Security Audit (read-only)'
    Add-LogEntry $Target '============================================================'

    $d = Get-DefenderStatus
    Add-LogEntry $Target ('Defender: AV={0}, RTP={1}, Behavior={2}, Tamper={3}, PUA={4}, NetProt={5}, CFA={6}, SigAge={7}d' -f $d.AntivirusEnabled, $d.RealTimeProtection, $d.BehaviorMonitor, $d.TamperProtection, $d.PUA, $d.NetworkProtection, $d.CFA, $d.SignatureAge)

    try {
        Get-NetFirewallProfile -ErrorAction Stop | ForEach-Object {
            Add-LogEntry $Target ('Firewall [{0}]: Enabled={1}, In={2}, Out={3}, LogBlocked={4}' -f $_.Name, $_.Enabled, $_.DefaultInboundAction, $_.DefaultOutboundAction, $_.LogBlocked)
        }
    } catch {
        Add-LogEntry $Target ('Firewall audit unavailable: {0}' -f $_.Exception.Message) 'WARNING'
    }

    $smb = Get-SmbServerConfiguration -ErrorAction SilentlyContinue
    if ($smb) {
        $smbLvl = if ($smb.EnableSMB1Protocol) { 'WARNING' } else { 'OK' }
        Add-LogEntry $Target ('SMB: EnableSMB1={0}, RequireSigning={1}, EncryptData={2}' -f $smb.EnableSMB1Protocol, $smb.RequireSecuritySignature, $smb.EncryptData) $smbLvl
    }

    $checks = @(
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'RunAsPPL'; Label = 'LSASS RunAsPPL'; Expected = 1 },
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest'; Name = 'UseLogonCredential'; Label = 'WDigest UseLogonCredential'; Expected = 0 },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Label = 'LLMNR EnableMulticast'; Expected = 0 },
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'NoDriveTypeAutoRun'; Label = 'AutoRun Policy'; Expected = 255 },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'; Name = 'EnableScriptBlockLogging'; Label = 'PS ScriptBlock Logging'; Expected = 1 },
        @{ Path = 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'; Name = 'UserAuthentication'; Label = 'RDP NLA'; Expected = 1 }
    )
    foreach ($c in $checks) {
        $val = $null
        try {
            $item = Get-ItemProperty -LiteralPath $c.Path -Name $c.Name -ErrorAction Stop
            $val = Get-SafeProp $item $c.Name
        } catch {}
        if ($val -eq $c.Expected) {
            Add-LogEntry $Target ('{0}: {1} (hardened)' -f $c.Label, $val) 'OK'
        } else {
            Add-LogEntry $Target ('{0}: {1} (recommended: {2})' -f $c.Label, $(if ($null -eq $val) { 'unset' } else { $val }), $c.Expected) 'WARNING'
        }
    }

    $myunRules = @(Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'MYUN-*' })
    Add-LogEntry $Target ('Active MYUN firewall rules: {0}' -f $myunRules.Count)

    Test-SuspiciousListeners -Target $Target
    Test-CanaryFileTraps -Target $Target

    try {
        $svcCount = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7045; StartTime = (Get-Date).AddHours(-24) } -MaxEvents 50 -ErrorAction SilentlyContinue).Count
        Add-LogEntry $Target ('New system services (last 24h, ID 7045): {0}' -f $svcCount)
    } catch {}

    if ($script:IsAdmin) {
        try {
            $failCount = @(Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = (Get-Date).AddHours(-24) } -MaxEvents 500 -ErrorAction Stop).Count
            $lvl = if ($failCount -gt 10) { 'WARNING' } else { 'INFO' }
            Add-LogEntry $Target ('Failed logon events (last 24h, ID 4625): {0}' -f $failCount) $lvl
        } catch {
            Add-LogEntry $Target 'Security Event 4625 check returned no events or unavailable.' 'INFO'
        }
    } else {
        Add-LogEntry $Target 'Run as Administrator to inspect Security Event 4625 failed logons.' 'INFO'
    }

    Add-LogEntry $Target '============================================================'
    Add-LogEntry $Target 'FINISH: Defensive audit complete.' 'OK'
    Add-LogEntry $Target '============================================================'
}

function Invoke-DefenderHardening {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'Defender MAX' 'Enable Real-Time, Behavior, IOAV, ScriptScan, PUA, Cloud High, BlockAtFirstSight and Network Protection?')) { return }

    try {
        Set-MpPreference -DisableRealtimeMonitoring $false -DisableBehaviorMonitoring $false -DisableIOAVProtection $false -DisableScriptScanning $false -DisableArchiveScanning $false -DisableEmailScanning $false -DisableRemovableDriveScanning $false -PUAProtection Enabled -MAPSReporting Advanced -SubmitSamplesConsent SendSafeSamples -DisableBlockAtFirstSeen $false -CloudBlockLevel High -CloudExtendedTimeout 50 -EnableNetworkProtection Enabled -ErrorAction Stop
        Add-LogEntry $Target 'Defender MAX core protections enabled.' 'OK'
    } catch {
        Add-LogEntry $Target ('Defender hardening partial/warning: {0}' -f $_.Exception.Message) 'WARNING'
    }

    if (Confirm-SecurityAction 'Controlled Folder Access' 'Enable Controlled Folder Access (ransomware write guard)? Click No for AuditMode.') {
        try {
            Set-MpPreference -EnableControlledFolderAccess Enabled -ErrorAction Stop
            Add-LogEntry $Target 'Controlled Folder Access: ENABLED.' 'OK'
        } catch {
            Add-LogEntry $Target ('CFA error: {0}' -f $_.Exception.Message) 'WARNING'
        }
    } else {
        try {
            Set-MpPreference -EnableControlledFolderAccess AuditMode -ErrorAction Stop
            Add-LogEntry $Target 'Controlled Folder Access: AuditMode.' 'INFO'
        } catch {}
    }

    if (Confirm-SecurityAction 'ASR Rules' 'Enable core Attack Surface Reduction (ASR) rules in BLOCK mode (LSASS/Office/Scripts/USB)?') {
        $ids = @(
            'BE9BA2D9-53EA-4CDC-84E5-9B1EEEE46550',
            'D4F940AB-401B-4EFC-AADC-AD5F3C50688A',
            '3B576869-A4EC-4529-8536-B80A7769E899',
            '75668C1F-73B5-4CF0-BB93-3ECF5CB7CC84',
            '9E6C4E1F-7D60-472F-BA1A-A39EF669E4B2',
            '5BEB7EFE-FD9A-4556-801D-275E5FFC04CC',
            'D3E037E1-3EB8-44C8-A917-57927947596D',
            'B2B3F03D-6A65-4F7B-A9C7-1C7EF74A9BA4'
        )
        $actions = @($ids | ForEach-Object { 'Enabled' })
        try {
            Set-MpPreference -AttackSurfaceReductionRules_Ids $ids -AttackSurfaceReductionRules_Actions $actions -ErrorAction Stop
            Add-LogEntry $Target 'Core ASR rules enabled (Block mode).' 'OK'
        } catch {
            Add-LogEntry $Target ('ASR warning: {0}' -f $_.Exception.Message) 'WARNING'
        }
    }
}

function Set-IdempotentBlockPort {
    param([string]$Name, [string]$Protocol, [int]$Port)
    Get-NetFirewallRule -DisplayName $Name -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
    New-NetFirewallRule -DisplayName $Name -Direction Inbound -Protocol $Protocol -LocalPort $Port -Action Block -Profile Any -ErrorAction Stop | Out-Null
}

function Invoke-FirewallHardening {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'Firewall MAX' 'Enable all firewall profiles (BlockInbound + drop logging) and block risky inbound ports (21,23,135,137-139,445,1900,3389,5355,5985-5986,RAT ports)?')) { return }

    try {
        Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -DefaultOutboundAction Allow -LogBlocked True -LogMaxSizeKilobytes 32767 -ErrorAction Stop
        foreach ($p in @(21, 23, 135, 139, 445, 3389, 5985, 5986, 4444, 1337, 31337, 6666, 12345)) {
            Set-IdempotentBlockPort -Name ('MYUN-BLOCK-TCP-{0}' -f $p) -Protocol 'TCP' -Port $p
        }
        foreach ($p in @(137, 138, 1900, 5355)) {
            Set-IdempotentBlockPort -Name ('MYUN-BLOCK-UDP-{0}' -f $p) -Protocol 'UDP' -Port $p
        }
        Add-LogEntry $Target 'Firewall MAX enabled (BlockInbound, drop logging 32MB, idempotent risky-port blocks).' 'OK'
    } catch {
        Add-LogEntry $Target ('Firewall hardening failed: {0}' -f $_.Exception.Message) 'ERROR'
    }
}

function Invoke-RegistryKernelHardening {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'OS & Kernel Hardening' 'Backup registry keys and apply: SMBv1 OFF, SMB Signing ON, LSASS RunAsPPL=1, WDigest OFF, LLMNR OFF, AutoRun OFF, PS ScriptBlock Logging ON, RDP NLA ON, Lockout 5/30/30?')) { return }

    $bdir = Join-Path $script:BackupDir ('reg-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    New-Item -ItemType Directory -Path $bdir -Force -ErrorAction SilentlyContinue | Out-Null
    & reg.exe export 'HKLM\SYSTEM\CurrentControlSet\Control\Lsa' (Join-Path $bdir 'Lsa.reg') /y | Out-Null
    & reg.exe export 'HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest' (Join-Path $bdir 'WDigest.reg') /y | Out-Null
    & reg.exe export 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' (Join-Path $bdir 'DNSClient.reg') /y | Out-Null
    Add-LogEntry $Target ('Registry backup saved to: {0}' -f $bdir) 'INFO'

    try {
        Set-SmbServerConfiguration -EnableSMB1Protocol $false -RequireSecuritySignature $true -Force -ErrorAction Stop
        Add-LogEntry $Target 'SMBv1 disabled; SMB signing required.' 'OK'
    } catch {
        Add-LogEntry $Target ('SMB warning: {0}' -f $_.Exception.Message) 'WARNING'
    }

    $regWrites = @(
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'RunAsPPL'; Value = 1 },
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest'; Name = 'UseLogonCredential'; Value = 0 },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Value = 0 },
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'NoDriveTypeAutoRun'; Value = 255 },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'; Name = 'EnableScriptBlockLogging'; Value = 1 },
        @{ Path = 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'; Name = 'UserAuthentication'; Value = 1 }
    )
    foreach ($rw in $regWrites) {
        try {
            if (-not (Test-Path -LiteralPath $rw.Path)) {
                New-Item -Path $rw.Path -Force -ErrorAction Stop | Out-Null
            }
            Set-ItemProperty -LiteralPath $rw.Path -Name $rw.Name -Value $rw.Value -Type DWord -ErrorAction Stop
            Add-LogEntry $Target ('Set {0} = {1}' -f $rw.Name, $rw.Value) 'OK'
        } catch {
            Add-LogEntry $Target ('Registry write failed for {0}: {1}' -f $rw.Name, $_.Exception.Message) 'WARNING'
        }
    }

    & net.exe accounts /lockoutthreshold:5 /lockoutduration:30 /lockoutwindow:30 | Out-Null
    & netsh.exe int ipv4 set global sourceroutingbehavior=drop | Out-Null
    & netsh.exe int ipv6 set global sourceroutingbehavior=drop | Out-Null
    & netsh.exe int tcp set global timestamps=disabled | Out-Null
    Add-LogEntry $Target 'Account lockout (5/30/30) and source-routing drop applied. Reboot recommended for RunAsPPL.' 'OK'
}

function Invoke-AbsoluteRemoteLockdown {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'Emergency Remote Lockdown' 'Block all inbound traffic and disable Remote Desktop, File Sharing, Remote Assistance, WinRM and RemoteRegistry?')) { return }

    try {
        Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -ErrorAction Stop
        Disable-NetFirewallRule -DisplayGroup 'Remote Desktop','File and Printer Sharing','Remote Assistance','Windows Remote Management' -ErrorAction SilentlyContinue
        Stop-Service RemoteRegistry -Force -ErrorAction SilentlyContinue
        Set-Service RemoteRegistry -StartupType Disabled -ErrorAction SilentlyContinue
        Add-LogEntry $Target 'Emergency remote lockdown active (inbound blocked, remote services/rules disabled).' 'OK'
    } catch {
        Add-LogEntry $Target ('Remote lockdown failed: {0}' -f $_.Exception.Message) 'ERROR'
    }
}

function Invoke-BlockInboundSmb {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'Block Inbound SMB & Shares' 'Disable File and Printer Sharing and block inbound SMB/NetBIOS ports (445, 139 TCP, 137-138 UDP)?')) { return }

    try {
        Disable-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction SilentlyContinue
        Set-IdempotentBlockPort -Name 'MYUN-BLOCK-TCP-445' -Protocol 'TCP' -Port 445
        Set-IdempotentBlockPort -Name 'MYUN-BLOCK-TCP-139' -Protocol 'TCP' -Port 139
        Set-IdempotentBlockPort -Name 'MYUN-BLOCK-UDP-137' -Protocol 'UDP' -Port 137
        Set-IdempotentBlockPort -Name 'MYUN-BLOCK-UDP-138' -Protocol 'UDP' -Port 138
        Add-LogEntry $Target 'Inbound SMB/NetBIOS blocked idempotently and File Sharing rules disabled.' 'OK'
    } catch {
        Add-LogEntry $Target ('SMB block failed: {0}' -f $_.Exception.Message) 'ERROR'
    }
}

function Invoke-RollbackMyunRules {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'Rollback MYUN Rules' 'Remove all MYUN-BLOCK-* and MYUN-BAN-* firewall rules and clear ban history?')) { return }

    $rules = @(Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'MYUN-BLOCK-*' -or $_.DisplayName -like 'MYUN-BAN-*' -or $_.DisplayName -like 'MYUN Block Inbound*' })
    if ($rules.Count -gt 0) {
        $rules | Remove-NetFirewallRule -ErrorAction SilentlyContinue
        Add-LogEntry $Target ('Removed {0} MYUN firewall rule(s).' -f $rules.Count) 'OK'
    } else {
        Add-LogEntry $Target 'No MYUN firewall rules found.' 'INFO'
    }
    if (Test-Path -LiteralPath $script:BansFile) {
        Remove-Item -LiteralPath $script:BansFile -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-DefenderScan {
    param([System.Windows.Forms.TextBox]$Target, [string]$ScanType = 'QuickScan')
    if (-not (Confirm-SecurityAction 'Microsoft Defender' ('Start Microsoft Defender {0}?' -f $ScanType))) { return }
    try {
        Start-MpScan -ScanType $ScanType -ErrorAction Stop
        Add-LogEntry $Target ('Microsoft Defender {0} started.' -f $ScanType) 'OK'
    } catch {
        Add-LogEntry $Target ('Defender scan unavailable: {0}' -f $_.Exception.Message) 'WARNING'
    }
}

function Invoke-UpdateSignatures {
    param([System.Windows.Forms.TextBox]$Target)
    try {
        Update-MpSignature -ErrorAction Stop
        Add-LogEntry $Target 'Microsoft Defender signatures updated.' 'OK'
    } catch {
        Add-LogEntry $Target ('Signature update failed: {0}' -f $_.Exception.Message) 'WARNING'
    }
}

function Invoke-ForensicsSnapshot {
    param([System.Windows.Forms.TextBox]$Target)
    $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
    $out = Join-Path $PSScriptRoot ('myun-forensics-{0}.txt' -f $ts)
    Add-LogEntry $Target 'Collecting read-only incident forensics snapshot...'
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine(('=== MYUN INCIDENT FORENSICS SNAPSHOT ({0}) ===' -f (Get-Date).ToString('o')))
    [void]$sb.AppendLine(('Host: {0} | User: {1} | Admin: {2}' -f $env:COMPUTERNAME, $env:USERNAME, $script:IsAdmin))
    [void]$sb.AppendLine("`n--- [Running Processes] ---")
    [void]$sb.AppendLine((Get-Process | Select-Object Id,ProcessName,Path,StartTime | Format-Table -AutoSize | Out-String -Width 220))
    [void]$sb.AppendLine("`n--- [TCP Connections] ---")
    [void]$sb.AppendLine((Get-NetTCPConnection -ErrorAction SilentlyContinue | Select-Object LocalAddress,LocalPort,RemoteAddress,RemotePort,State,OwningProcess | Format-Table -AutoSize | Out-String -Width 220))
    [void]$sb.AppendLine("`n--- [ARP Neighbors] ---")
    [void]$sb.AppendLine((Get-NetNeighbor -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Unreachable' } | Select-Object IPAddress,LinkLayerAddress,State,InterfaceAlias | Format-Table -AutoSize | Out-String -Width 220))
    [void]$sb.AppendLine("`n--- [DNS Cache] ---")
    [void]$sb.AppendLine((Get-DnsClientCache -ErrorAction SilentlyContinue | Select-Object Entry,Data,Type | Format-Table -AutoSize | Out-String -Width 220))
    [void]$sb.AppendLine("`n--- [Autorun Registry Keys] ---")
    foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce')) {
        [void]$sb.AppendLine($rk)
        [void]$sb.AppendLine((Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue | Out-String -Width 220))
    }
    [void]$sb.AppendLine("`n--- [Defender Threat Detections] ---")
    [void]$sb.AppendLine((Get-MpThreatDetection -ErrorAction SilentlyContinue | Out-String -Width 220))
    [void]$sb.AppendLine("`n--- [New Services (24h, ID 7045)] ---")
    [void]$sb.AppendLine((Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7045; StartTime = (Get-Date).AddHours(-24) } -MaxEvents 40 -ErrorAction SilentlyContinue | Select-Object TimeCreated,Message | Format-List | Out-String -Width 220))
    [IO.File]::WriteAllText($out, $sb.ToString(), [Text.UTF8Encoding]::new($true))
    $hash = (Get-FileHash -LiteralPath $out -Algorithm SHA256).Hash
    [IO.File]::WriteAllText($out + '.sha256', ($hash + '  ' + [IO.Path]::GetFileName($out)), [Text.UTF8Encoding]::new($false))
    Add-LogEntry $Target ('Forensics snapshot saved: {0}' -f $out) 'OK'
    Add-LogEntry $Target ('SHA-256: {0}' -f $hash) 'OK'
}

function Invoke-StartupAudit {
    param([System.Windows.Forms.TextBox]$Target)
    Add-LogEntry $Target '--- STARTUP & PERSISTENCE AUDIT (read-only) ---'
    foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce')) {
        $props = Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue
        if ($props) {
            foreach ($p in $props.PSObject.Properties) {
                if ($p.Name -in @('PSPath','PSParentPath','PSChildName','PSDrive','PSProvider')) { continue }
                Add-LogEntry $Target ('[{0}] {1} = {2}' -f $rk, $p.Name, $p.Value)
            }
        }
    }
    try {
        $tasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Disabled' -and $_.TaskPath -notlike '\Microsoft\*' })
        Add-LogEntry $Target ('Enabled non-Microsoft scheduled tasks: {0}' -f $tasks.Count)
        foreach ($t in ($tasks | Select-Object -First 20)) {
            Add-LogEntry $Target ('Task: {0}{1}' -f $t.TaskPath, $t.TaskName)
        }
    } catch {}
    Add-LogEntry $Target 'Startup audit complete.' 'OK'
}

function Invoke-CreateIntegrityBaseline {
    param([System.Windows.Forms.TextBox]$Target)
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = 'Select folder to hash for SHA-256 integrity/overwrite monitoring'
    $dialog.SelectedPath = $PSScriptRoot
    if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
    $folder = $dialog.SelectedPath
    Add-LogEntry $Target ('Creating SHA-256 integrity baseline for: {0}' -f $folder)
    $files = @(Get-ChildItem -LiteralPath $folder -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 5000)
    $rows = foreach ($f in $files) {
        try {
            $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
            [PSCustomObject]@{ Path = $f.FullName; Hash = $h; Length = $f.Length }
        } catch {}
    }
    @($rows) | Export-Csv -LiteralPath $script:BaselineFile -NoTypeInformation -Encoding UTF8
    Add-LogEntry $Target ('Baseline saved: {0} ({1} files)' -f $script:BaselineFile, @($rows).Count) 'OK'
}

function Invoke-VerifyIntegrityBaseline {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Test-Path -LiteralPath $script:BaselineFile)) {
        Add-LogEntry $Target 'No baseline found. Create one first.' 'WARNING'
        return
    }
    $entries = @(Import-Csv -LiteralPath $script:BaselineFile -ErrorAction SilentlyContinue)
    $modified = 0; $missing = 0
    foreach ($e in $entries) {
        if (-not (Test-Path -LiteralPath $e.Path)) {
            Add-LogEntry $Target ('MISSING: {0}' -f $e.Path) 'ALERT'
            $missing++
            continue
        }
        try {
            $h = (Get-FileHash -LiteralPath $e.Path -Algorithm SHA256 -ErrorAction Stop).Hash
            if ($h -ne $e.Hash) {
                Add-LogEntry $Target ('MODIFIED/OVERWRITTEN: {0}' -f $e.Path) 'ALERT'
                $modified++
            }
        } catch {
            Add-LogEntry $Target ('UNREADABLE: {0}' -f $e.Path) 'WARNING'
        }
    }
    $lvl = if (($modified + $missing) -gt 0) { 'ALERT' } else { 'OK' }
    Add-LogEntry $Target ('Baseline check done: total={0}, modified={1}, missing={2}' -f $entries.Count, $modified, $missing) $lvl
}

function Add-LocalBanRule {
    param(
        [System.Windows.Forms.TextBox]$TargetLog,
        [string]$RawTarget,
        [string]$DurationLabel,
        [string]$Reason,
        [bool]$Bidirectional = $true
    )
    if (-not (Require-Administrator -Target $TargetLog)) { return }
    $check = Test-ValidIpOrCidr -InputValue $RawTarget
    if (-not $check.Valid) {
        Add-LogEntry $TargetLog ('Invalid IP/CIDR: {0}' -f $check.Error) 'ERROR'
        return
    }
    $target = $RawTarget.Trim()
    if ($check.IsLoopback) {
        Add-LogEntry $TargetLog ('REFUSED: Cannot ban loopback/unspecified target: {0}' -f $target) 'BLOCKED'
        return
    }
    if ((Get-AllowlistEntries) -contains $target) {
        Add-LogEntry $TargetLog ('REFUSED: Target is on allowlist: {0}' -f $target) 'BLOCKED'
        return
    }
    if ($check.IsPrivate) {
        if (-not (Confirm-SecurityAction 'Private IP Ban' ('{0} is a private/link-local address. Banning it may disconnect LAN/WSL/router. Continue?' -f $target))) {
            return
        }
    }

    $safe = Get-SafeRuleSuffix -Target $target
    $inName = 'MYUN-BAN-IN-' + $safe
    $outName = 'MYUN-BAN-OUT-' + $safe
    try {
        Get-NetFirewallRule -DisplayName $inName, $outName -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
        New-NetFirewallRule -DisplayName $inName -Direction Inbound -RemoteAddress $target -Action Block -Profile Any -ErrorAction Stop | Out-Null
        if ($Bidirectional) {
            New-NetFirewallRule -DisplayName $outName -Direction Outbound -RemoteAddress $target -Action Block -Profile Any -ErrorAction Stop | Out-Null
        }
        $now = Get-Date
        $expiresAt = switch ($DurationLabel) {
            '1h'  { $now.AddHours(1).ToString('o') }
            '24h' { $now.AddHours(24).ToString('o') }
            '7d'  { $now.AddDays(7).ToString('o') }
            default { 'permanent' }
        }
        $records = @(Get-BanRecords | Where-Object { $_.Target -ne $target })
        $records += [PSCustomObject]@{
            Target    = $target
            AddedAt   = $now.ToString('o')
            ExpiresAt = $expiresAt
            Reason    = if ([string]::IsNullOrWhiteSpace($Reason)) { 'manual' } else { $Reason.Trim() }
            OutBlock  = $Bidirectional
        }
        Save-BanRecords -Records $records
        Add-LogEntry $TargetLog ('Locally banned {0} (duration={1}, outBlock={2}, reason={3})' -f $target, $DurationLabel, $Bidirectional, $Reason) 'OK'
    } catch {
        Add-LogEntry $TargetLog ('Ban failed for {0}: {1}' -f $target, $_.Exception.Message) 'ERROR'
    }
}

function Remove-LocalBanRule {
    param([System.Windows.Forms.TextBox]$TargetLog, [string]$RawTarget)
    if (-not (Require-Administrator -Target $TargetLog)) { return }
    $target = $RawTarget.Trim()
    if ([string]::IsNullOrWhiteSpace($target)) {
        Add-LogEntry $TargetLog 'Enter an IP or CIDR to unban.' 'WARNING'
        return
    }
    $safe = Get-SafeRuleSuffix -Target $target
    $rules = @(Get-NetFirewallRule -DisplayName ('MYUN-BAN-IN-' + $safe), ('MYUN-BAN-OUT-' + $safe) -ErrorAction SilentlyContinue)
    if ($rules.Count -gt 0) {
        $rules | Remove-NetFirewallRule -ErrorAction SilentlyContinue
    }
    $remaining = @(Get-BanRecords | Where-Object { $_.Target -ne $target })
    Save-BanRecords -Records $remaining
    Add-LogEntry $TargetLog ('Unbanned {0} (removed {1} firewall rule(s)).' -f $target, $rules.Count) 'OK'
}

function Invoke-AddAllowlist {
    param([System.Windows.Forms.TextBox]$TargetLog, [string]$RawTarget)
    $check = Test-ValidIpOrCidr -InputValue $RawTarget
    if (-not $check.Valid) {
        Add-LogEntry $TargetLog ('Invalid allowlist IP/CIDR: {0}' -f $check.Error) 'ERROR'
        return
    }
    $target = $RawTarget.Trim()
    $existing = Get-AllowlistEntries
    if ($existing -notcontains $target) {
        Add-Content -LiteralPath $script:AllowlistFile -Value $target -Encoding UTF8
    }
    Add-LogEntry $TargetLog ('Allowlisted (protected from bans): {0}' -f $target) 'OK'
}

function Show-ActiveBans {
    param([System.Windows.Forms.TextBox]$TargetLog)
    $records = @(Get-BanRecords)
    $rules = @(Get-NetFirewallRule -DisplayName 'MYUN-BAN-*' -ErrorAction SilentlyContinue)
    Add-LogEntry $TargetLog ('--- ACTIVE BANS (db={0}, firewall rules={1}) ---' -f $records.Count, $rules.Count)
    foreach ($r in $records) {
        Add-LogEntry $TargetLog ('Ban: {0} | expires={1} | out={2} | reason={3}' -f $r.Target, $r.ExpiresAt, $r.OutBlock, $r.Reason)
    }
}

function Invoke-PruneExpiredBans {
    param([System.Windows.Forms.TextBox]$TargetLog)
    if (-not (Require-Administrator -Target $TargetLog)) { return }
    $now = Get-Date
    $kept = @()
    $pruned = 0
    foreach ($r in (Get-BanRecords)) {
        if ($r.ExpiresAt -ne 'permanent') {
            $exp = [datetime]::MinValue
            if ([datetime]::TryParse($r.ExpiresAt, [ref]$exp) -and $exp -le $now) {
                $safe = Get-SafeRuleSuffix -Target $r.Target
                Get-NetFirewallRule -DisplayName ('MYUN-BAN-IN-' + $safe), ('MYUN-BAN-OUT-' + $safe) -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
                Add-LogEntry $TargetLog ('Pruned expired ban: {0}' -f $r.Target) 'OK'
                $pruned++
                continue
            }
        }
        $kept += $r
    }
    Save-BanRecords -Records $kept
    Add-LogEntry $TargetLog ('Prune complete: removed {0} expired ban(s).' -f $pruned) 'INFO'
}

function Invoke-AutoBanBruteForce {
    param([System.Windows.Forms.TextBox]$TargetLog, [int]$Threshold = 5)
    if (-not (Require-Administrator -Target $TargetLog)) { return }
    Add-LogEntry $TargetLog ('Scanning Security Event ID 4625 (last 24h, threshold>={0})...' -f $Threshold)
    $events = @()
    try {
        $events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = (Get-Date).AddHours(-24) } -MaxEvents 1000 -ErrorAction Stop)
    } catch {
        Add-LogEntry $TargetLog 'No Event 4625 entries found or inaccessible.' 'INFO'
        return
    }
    $allow = Get-AllowlistEntries
    $candidates = @($events | ForEach-Object {
        $xml = [xml]$_.ToXml()
        ($xml.Event.EventData.Data | Where-Object { $_.Name -eq 'IpAddress' }).'#text'
    } | Where-Object { $_ -and $_ -ne '-' } | Group-Object | Where-Object { $_.Count -ge $Threshold } | Sort-Object Count -Descending)

    $actionable = @()
    foreach ($c in $candidates) {
        $chk = Test-ValidIpOrCidr -InputValue $c.Name
        if (-not $chk.Valid -or $chk.IsLoopback -or $chk.IsPrivate -or ($allow -contains $c.Name)) {
            Add-LogEntry $TargetLog ('[SKIP] {0} ({1} failures - safe/private/allowlisted)' -f $c.Name, $c.Count) 'INFO'
            continue
        }
        Add-LogEntry $TargetLog ('[CANDIDATE] {0} ({1} failed logons)' -f $c.Name, $c.Count) 'WARNING'
        $actionable += $c
    }
    if ($actionable.Count -eq 0) {
        Add-LogEntry $TargetLog 'No public brute-force candidates exceeded threshold.' 'OK'
        return
    }
    $summary = ($actionable | ForEach-Object { '{0} ({1})' -f $_.Name, $_.Count }) -join ', '
    if (Confirm-SecurityAction 'Auto-Ban Candidates' (('Ban these {0} public IP(s) locally for 24h (inbound+outbound)?' -f $actionable.Count) + "`r`n" + $summary)) {
        foreach ($c in $actionable) {
            Add-LocalBanRule -TargetLog $TargetLog -RawTarget $c.Name -DurationLabel '24h' -Reason ('auto-ban:4625=' + $c.Count) -Bidirectional $true
        }
    }
}

function Show-EstablishedConnections {
    param([System.Windows.Forms.TextBox]$TargetLog)
    Add-LogEntry $TargetLog '--- ESTABLISHED REMOTE CONNECTIONS (read-only) ---'
    $conns = @(Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue | Where-Object { $_.RemoteAddress -notin @('127.0.0.1', '::1') })
    if ($conns.Count -eq 0) {
        Add-LogEntry $TargetLog 'No external/remote established TCP connections.' 'INFO'
        return
    }
    foreach ($c in ($conns | Sort-Object RemoteAddress)) {
        $procName = 'unknown'
        try { $procName = (Get-Process -Id $c.OwningProcess -ErrorAction Stop).ProcessName } catch {}
        Add-LogEntry $TargetLog ('{0}:{1} -> {2}:{3} (PID {4}, {5})' -f $c.LocalAddress, $c.LocalPort, $c.RemoteAddress, $c.RemotePort, $c.OwningProcess, $procName)
    }
}

function Invoke-WslSyncAudit {
    param([System.Windows.Forms.TextBox]$TargetLog)
    $shPath = Join-Path $PSScriptRoot 'myun.sh'
    if (-not (Test-Path -LiteralPath $shPath)) {
        Add-LogEntry $TargetLog 'myun.sh not found beside GUI script.' 'WARNING'
        return
    }
    Add-LogEntry $TargetLog 'Running WSL myun.sh --defense-status (read-only)...'
    try {
        Push-Location $PSScriptRoot
        $out = & wsl.exe bash './myun.sh' --defense-status 2>&1
        foreach ($line in @($out)) { Add-LogEntry $TargetLog ([string]$line) }
    } catch {
        Add-LogEntry $TargetLog ('WSL audit unavailable: {0}' -f $_.Exception.Message) 'WARNING'
    } finally {
        Pop-Location -ErrorAction SilentlyContinue
    }
}

function Export-SecurityLog {
    param([System.Windows.Forms.TextBox]$Target)
    $dialog = New-Object System.Windows.Forms.SaveFileDialog
    $dialog.Filter = 'Text log (*.txt)|*.txt|All files (*.*)|*.*'
    $dialog.FileName = 'myun-security-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt'
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        Set-Content -LiteralPath $dialog.FileName -Value $Target.Text -Encoding UTF8
        Add-LogEntry $Target ('Log exported: {0}' -f $dialog.FileName) 'OK'
    }
}

# --- Build Form ---
$form = New-Object System.Windows.Forms.Form
$form.Text = 'MYUN MASTER FORTRESS v9.0 - Defensive Shield'
$form.Size = New-Object System.Drawing.Size(820, 860)
$form.MinimumSize = New-Object System.Drawing.Size(760, 680)
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.Color]::FromArgb(4, 10, 7)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Text = 'MYUN ULTIMATE FORTRESS v9.0 [DEFENSIVE MAX]'
$titleLabel.ForeColor = [System.Drawing.Color]::FromArgb(0, 255, 128)
$titleLabel.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
$titleLabel.Location = New-Object System.Drawing.Point(18, 12)
$titleLabel.AutoSize = $true
$form.Controls.Add($titleLabel)

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Location = New-Object System.Drawing.Point(18, 42)
$statusLabel.Size = New-Object System.Drawing.Size(770, 22)
$statusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue
$statusLabel.Font = New-Object System.Drawing.Font('Consolas', 9, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($statusLabel)

function Update-StatusLabel {
    $d = Get-DefenderStatus
    $priv = if ($script:IsAdmin) { 'Admin' } else { 'Standard' }
    $defText = if ($d.RealTimeProtection -eq $true) { 'Defender ON' } elseif ($d.RealTimeProtection -eq $false) { 'Defender OFF' } else { 'Defender: ?' }
    $banCount = @(Get-BanRecords).Count
    $statusLabel.Text = '{0} | {1} | Bans: {2} | Log: {3}' -f $priv, $defText, $banCount, [IO.Path]::GetFileName($script:LogFile)
}

$tabControl = New-Object System.Windows.Forms.TabControl
$tabControl.Location = New-Object System.Drawing.Point(18, 72)
$tabControl.Size = New-Object System.Drawing.Size(770, 232)
$tabControl.Anchor = 'Top,Left,Right'
$form.Controls.Add($tabControl)

$opsTab = New-Object System.Windows.Forms.TabPage 'Operations'
$opsTab.BackColor = [System.Drawing.Color]::FromArgb(8, 18, 12)
$tabControl.Controls.Add($opsTab)

$hardTab = New-Object System.Windows.Forms.TabPage 'Hardening'
$hardTab.BackColor = [System.Drawing.Color]::FromArgb(8, 18, 12)
$tabControl.Controls.Add($hardTab)

$banTab = New-Object System.Windows.Forms.TabPage 'IP Ban & WSL'
$banTab.BackColor = [System.Drawing.Color]::FromArgb(8, 18, 12)
$tabControl.Controls.Add($banTab)

function New-ActionButton {
    param([string]$Text, [int]$X, [int]$Y, [int]$Width, [System.Drawing.Color]$Color, [System.Windows.Forms.TabPage]$Tab)
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text
    $b.Location = New-Object System.Drawing.Point($X, $Y)
    $b.Size = New-Object System.Drawing.Size($Width, 34)
    $b.BackColor = $Color
    $b.ForeColor = [System.Drawing.Color]::White
    $b.FlatStyle = 'Flat'
    $b.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
    $Tab.Controls.Add($b)
    return $b
}

# Tab 1: Operations
$auditBtn     = New-ActionButton 'FULL DEFENSIVE AUDIT' 12 12 360 ([System.Drawing.Color]::FromArgb(0, 120, 60)) $opsTab
$lockdownBtn  = New-ActionButton 'EMERGENCY REMOTE LOCKDOWN' 386 12 360 ([System.Drawing.Color]::FromArgb(145, 25, 25)) $opsTab
$smbBtn       = New-ActionButton 'BLOCK INBOUND SMB & SHARES' 12 56 360 ([System.Drawing.Color]::FromArgb(140, 85, 20)) $opsTab
$forensicsBtn = New-ActionButton 'COLLECT FORENSICS SNAPSHOT (+SHA256)' 386 56 360 ([System.Drawing.Color]::FromArgb(30, 85, 130)) $opsTab
$quickScanBtn = New-ActionButton 'DEFENDER QUICK SCAN' 12 100 174 ([System.Drawing.Color]::FromArgb(20, 100, 150)) $opsTab
$fullScanBtn  = New-ActionButton 'DEFENDER FULL SCAN' 198 100 174 ([System.Drawing.Color]::FromArgb(15, 75, 125)) $opsTab
$updateBtn    = New-ActionButton 'UPDATE SIGNATURES' 386 100 360 ([System.Drawing.Color]::FromArgb(80, 50, 140)) $opsTab
$canaryBtn    = New-ActionButton 'VERIFY CANARY TRAPS' 12 144 174 ([System.Drawing.Color]::FromArgb(80, 80, 20)) $opsTab
$resetCanBtn  = New-ActionButton 'RESET CANARIES' 198 144 174 ([System.Drawing.Color]::FromArgb(95, 65, 15)) $opsTab
$rollbackBtn  = New-ActionButton 'ROLLBACK MYUN FIREWALL RULES' 386 144 360 ([System.Drawing.Color]::FromArgb(100, 45, 45)) $opsTab

# Tab 2: Hardening
$defenderBtn  = New-ActionButton 'HARDEN DEFENDER MAX (RTP/PUA/ASR/CFA)' 12 12 360 ([System.Drawing.Color]::FromArgb(20, 120, 85)) $hardTab
$firewallBtn  = New-ActionButton 'HARDEN FIREWALL MAX (+LOG & PORTS)' 386 12 360 ([System.Drawing.Color]::FromArgb(35, 95, 175)) $hardTab
$regBtn       = New-ActionButton 'HARDEN OS & KERNEL (BACKUP + REG)' 12 56 360 ([System.Drawing.Color]::FromArgb(120, 55, 120)) $hardTab
$startupBtn   = New-ActionButton 'STARTUP & PERSISTENCE AUDIT' 386 56 360 ([System.Drawing.Color]::FromArgb(40, 105, 110)) $hardTab
$baseInitBtn  = New-ActionButton 'CREATE INTEGRITY BASELINE (SHA-256)' 12 100 360 ([System.Drawing.Color]::FromArgb(35, 100, 65)) $hardTab
$baseChkBtn   = New-ActionButton 'VERIFY INTEGRITY BASELINE' 386 100 360 ([System.Drawing.Color]::FromArgb(90, 95, 25)) $hardTab
$clearBtn     = New-ActionButton 'CLEAR LOG' 12 144 360 ([System.Drawing.Color]::FromArgb(70, 70, 70)) $hardTab
$exportBtn    = New-ActionButton 'EXPORT SECURITY LOG' 386 144 360 ([System.Drawing.Color]::FromArgb(105, 100, 30)) $hardTab

# Tab 3: IP Ban & WSL
$ipLbl = New-Object System.Windows.Forms.Label
$ipLbl.Text = 'IP / CIDR:'
$ipLbl.ForeColor = [System.Drawing.Color]::LightGray
$ipLbl.Location = New-Object System.Drawing.Point(12, 16)
$ipLbl.AutoSize = $true
$banTab.Controls.Add($ipLbl)

$ipBox = New-Object System.Windows.Forms.TextBox
$ipBox.Location = New-Object System.Drawing.Point(82, 13)
$ipBox.Size = New-Object System.Drawing.Size(210, 24)
$ipBox.BackColor = [System.Drawing.Color]::FromArgb(18, 28, 22)
$ipBox.ForeColor = [System.Drawing.Color]::White
$banTab.Controls.Add($ipBox)

$durLbl = New-Object System.Windows.Forms.Label
$durLbl.Text = 'Duration:'
$durLbl.ForeColor = [System.Drawing.Color]::LightGray
$durLbl.Location = New-Object System.Drawing.Point(306, 16)
$durLbl.AutoSize = $true
$banTab.Controls.Add($durLbl)

$durCombo = New-Object System.Windows.Forms.ComboBox
$durCombo.Location = New-Object System.Drawing.Point(370, 13)
$durCombo.Size = New-Object System.Drawing.Size(90, 24)
$durCombo.DropDownStyle = 'DropDownList'
[void]$durCombo.Items.AddRange(@('1h', '24h', '7d', 'Permanent'))
$durCombo.SelectedIndex = 1
$banTab.Controls.Add($durCombo)

$bidirCheck = New-Object System.Windows.Forms.CheckBox
$bidirCheck.Text = 'In + Out block'
$bidirCheck.Checked = $true
$bidirCheck.ForeColor = [System.Drawing.Color]::LightGray
$bidirCheck.Location = New-Object System.Drawing.Point(475, 14)
$bidirCheck.AutoSize = $true
$banTab.Controls.Add($bidirCheck)

$reasonBox = New-Object System.Windows.Forms.TextBox
$reasonBox.Location = New-Object System.Drawing.Point(590, 13)
$reasonBox.Size = New-Object System.Drawing.Size(156, 24)
$reasonBox.BackColor = [System.Drawing.Color]::FromArgb(18, 28, 22)
$reasonBox.ForeColor = [System.Drawing.Color]::White
$reasonBox.Text = 'manual'
$banTab.Controls.Add($reasonBox)

$banBtn      = New-ActionButton 'BAN IP / CIDR' 12 52 175 ([System.Drawing.Color]::FromArgb(150, 25, 25)) $banTab
$unbanBtn    = New-ActionButton 'UNBAN IP / CIDR' 198 52 175 ([System.Drawing.Color]::FromArgb(30, 110, 75)) $banTab
$allowBtn    = New-ActionButton 'ALLOWLIST IP' 386 52 175 ([System.Drawing.Color]::FromArgb(40, 100, 165)) $banTab
$listBansBtn = New-ActionButton 'SHOW ACTIVE BANS' 572 52 174 ([System.Drawing.Color]::FromArgb(80, 75, 40)) $banTab
$pruneBtn    = New-ActionButton 'PRUNE EXPIRED BANS' 12 96 235 ([System.Drawing.Color]::FromArgb(95, 70, 25)) $banTab
$autoBanBtn  = New-ActionButton 'AUTO-BAN BRUTE FORCE (4625)' 260 96 240 ([System.Drawing.Color]::FromArgb(145, 55, 20)) $banTab
$connBtn     = New-ActionButton 'ESTABLISHED REMOTE IPs' 512 96 234 ([System.Drawing.Color]::FromArgb(25, 95, 130)) $banTab
$wslBtn      = New-ActionButton 'WSL SYNC AUDIT (myun.sh --defense-status)' 12 140 734 ([System.Drawing.Color]::FromArgb(30, 105, 85)) $banTab

# Log Box
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = 'Both'
$logBox.AcceptsTab = $false
$logBox.WordWrap = $false
$logBox.Location = New-Object System.Drawing.Point(18, 316)
$logBox.Size = New-Object System.Drawing.Size(770, 488)
$logBox.Anchor = 'Top,Bottom,Left,Right'
$logBox.BackColor = [System.Drawing.Color]::FromArgb(1, 5, 1)
$logBox.ForeColor = [System.Drawing.Color]::FromArgb(0, 255, 100)
$logBox.Font = New-Object System.Drawing.Font('Consolas', 9)
$form.Controls.Add($logBox)

# Wire Events
$auditBtn.Add_Click({ Invoke-FullDefensiveAudit -Target $logBox })
$lockdownBtn.Add_Click({ Invoke-AbsoluteRemoteLockdown -Target $logBox })
$smbBtn.Add_Click({ Invoke-BlockInboundSmb -Target $logBox })
$forensicsBtn.Add_Click({ Invoke-ForensicsSnapshot -Target $logBox })
$quickScanBtn.Add_Click({ Invoke-DefenderScan -Target $logBox -ScanType 'QuickScan' })
$fullScanBtn.Add_Click({ Invoke-DefenderScan -Target $logBox -ScanType 'FullScan' })
$updateBtn.Add_Click({ Invoke-UpdateSignatures -Target $logBox })
$canaryBtn.Add_Click({ Test-CanaryFileTraps -Target $logBox })
$resetCanBtn.Add_Click({ Initialize-CanaryTraps -Target $logBox })
$rollbackBtn.Add_Click({ Invoke-RollbackMyunRules -Target $logBox; Update-StatusLabel })

$defenderBtn.Add_Click({ Invoke-DefenderHardening -Target $logBox })
$firewallBtn.Add_Click({ Invoke-FirewallHardening -Target $logBox })
$regBtn.Add_Click({ Invoke-RegistryKernelHardening -Target $logBox })
$startupBtn.Add_Click({ Invoke-StartupAudit -Target $logBox })
$baseInitBtn.Add_Click({ Invoke-CreateIntegrityBaseline -Target $logBox })
$baseChkBtn.Add_Click({ Invoke-VerifyIntegrityBaseline -Target $logBox })
$clearBtn.Add_Click({ $logBox.Clear() })
$exportBtn.Add_Click({ Export-SecurityLog -Target $logBox })

$banBtn.Add_Click({ Add-LocalBanRule -TargetLog $logBox -RawTarget $ipBox.Text -DurationLabel $durCombo.SelectedItem.ToString() -Reason $reasonBox.Text -Bidirectional $bidirCheck.Checked; Update-StatusLabel })
$unbanBtn.Add_Click({ Remove-LocalBanRule -TargetLog $logBox -RawTarget $ipBox.Text; Update-StatusLabel })
$allowBtn.Add_Click({ Invoke-AddAllowlist -TargetLog $logBox -RawTarget $ipBox.Text })
$listBansBtn.Add_Click({ Show-ActiveBans -TargetLog $logBox })
$pruneBtn.Add_Click({ Invoke-PruneExpiredBans -TargetLog $logBox; Update-StatusLabel })
$autoBanBtn.Add_Click({ Invoke-AutoBanBruteForce -TargetLog $logBox -Threshold 5; Update-StatusLabel })
$connBtn.Add_Click({ Show-EstablishedConnections -TargetLog $logBox })
$wslBtn.Add_Click({ Invoke-WslSyncAudit -TargetLog $logBox })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 10000
$timer.Add_Tick({ Update-StatusLabel })
$timer.Start()

Update-StatusLabel
Add-LogEntry $logBox 'MYUN Master Fortress v9.0 initialized (defensive mode only).' 'OK'
Add-LogEntry $logBox ('Privilege mode: {0}.' -f $(if ($script:IsAdmin) { 'Administrator' } else { 'Standard user' }))
Add-LogEntry $logBox ('State directory: {0}' -f $script:BaseDir) 'INFO'

$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose() })
[void]$form.ShowDialog()
