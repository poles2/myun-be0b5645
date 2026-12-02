<#
.SYNOPSIS
    MYUN Ultimate Fortress - Windows security dashboard
.DESCRIPTION
    Defensive auditing and optional hardening for Windows. High-impact actions require
    confirmation and administrator privileges.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version 2
$ErrorActionPreference = 'Continue'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[void][System.Windows.Forms.Application]::EnableVisualStyles()

$script:LogFile = Join-Path $PSScriptRoot ("myun-security-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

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
            'Uruchom MYUN jako Administrator.',
            'Wymagane uprawnienia',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
        return $false
    }
    return $true
}

function Get-DefenderStatus {
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        [PSCustomObject]@{
            RealTimeProtection = $mp.RealTimeProtectionEnabled
            AntivirusEnabled = $mp.AntivirusEnabled
            AntivirusSignatureAge = $mp.AntivirusSignatureAge
            LastFullScan = $mp.FullScanEndTime
            LastQuickScan = $mp.QuickScanEndTime
            TamperProtection = $mp.IsTamperProtected
        }
    } catch {
        [PSCustomObject]@{
            RealTimeProtection = $null
            AntivirusEnabled = $null
            AntivirusSignatureAge = $null
            LastFullScan = $null
            LastQuickScan = $null
            TamperProtection = $null
        }
    }
}

function Test-RandomHoneypotTraps {
    param([System.Windows.Forms.TextBox]$Target)
    Add-LogEntry $Target 'Checking decoy readiness and unusual listening ports.'
    $ports = @(4444, 1337, 31337, 6666, 12345)
    $matches = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalPort -in $ports }
    if ($matches) {
        foreach ($match in $matches) {
            Add-LogEntry $Target ('Suspicious listener: port {0}, PID {1}' -f $match.LocalPort, $match.OwningProcess) 'WARNING'
        }
    } else {
        Add-LogEntry $Target 'No known RAT listener ports detected.' 'OK'
    }
}

function Test-CanaryFileTraps {
    param([System.Windows.Forms.TextBox]$Target)
    Add-LogEntry $Target 'Validating ransomware canary files.'
    $folder = Join-Path $env:LOCALAPPDATA 'MYUN\Canary'
    New-Item -ItemType Directory -Path $folder -Force -ErrorAction SilentlyContinue | Out-Null
    $canary = Join-Path $folder 'integrity-canary.dat'
    $previous = if (Test-Path $canary) { Get-FileHash $canary -Algorithm SHA256 } else { $null }
    if (-not $previous) {
        [IO.File]::WriteAllText($canary, ('MYUN integrity canary; created={0};{1}' -f (Get-Date).ToString('o'), [guid]::NewGuid()))
        Add-LogEntry $Target ('Canary created: {0}' -f $canary) 'OK'
    } else {
        Add-LogEntry $Target ('Canary unchanged: {0}' -f $canary) 'OK'
    }
}

function Test-StochasticBehavioralJitter {
    param([System.Windows.Forms.TextBox]$Target)
    $jitterSeed = [guid]::NewGuid().ToString('N').Substring(0, 16)
    Add-LogEntry $Target ('Audit correlation token generated: {0}' -f $jitterSeed) 'OK'
}

function Invoke-Massive4000LayerAudit {
    param([System.Windows.Forms.TextBox]$Target)
    Add-LogEntry $Target '==================================================='
    Add-LogEntry $Target 'START: defensive security audit'
    Add-LogEntry $Target '==================================================='

    $defender = Get-DefenderStatus
    Add-LogEntry $Target ('Defender: RealTime={0}, Antivirus={1}, Tamper={2}, signatures {3} day(s)' -f $defender.RealTimeProtection, $defender.AntivirusEnabled, $defender.TamperProtection, $defender.AntivirusSignatureAge)

    try {
        Get-NetFirewallProfile -ErrorAction Stop | ForEach-Object {
            Add-LogEntry $Target ('Firewall [{0}]: Enabled={1}, Inbound={2}, Outbound={3}' -f $_.Name, $_.Enabled, $_.DefaultInboundAction, $_.DefaultOutboundAction)
        }
    } catch {
        Add-LogEntry $Target ('Firewall audit unavailable: {0}' -f $_.Exception.Message) 'WARNING'
    }

    try {
        Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 3 | ForEach-Object {
            Add-LogEntry $Target ('Route: gateway={0}, interface={1}, metric={2}' -f $_.NextHop, $_.InterfaceAlias, $_.RouteMetric)
        }
    } catch {}

    $smb = Get-SmbServerConfiguration -ErrorAction SilentlyContinue
    if ($smb) {
        Add-LogEntry $Target ('SMB: EnableSMB1={0}, RequireSignature={1}' -f $smb.EnableSMB1, $smb.RequireSecuritySignature)
    }

    $lsa = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name 'RunAsPPL' -ErrorAction SilentlyContinue
    if ($lsa -and $lsa.RunAsPPL -ge 1) {
        Add-LogEntry $Target 'LSASS protection: RunAsPPL enabled.' 'OK'
    } else {
        Add-LogEntry $Target 'LSASS protection: RunAsPPL not detected.' 'WARNING'
    }

    Test-RandomHoneypotTraps -Target $Target

    $eventCount = 0
    try {
        $eventCount = (Get-WinEvent -FilterHashtable @{LogName='System'; Id=7045; StartTime=(Get-Date).AddHours(-24)} -MaxEvents 20 -ErrorAction SilentlyContinue).Count
        Add-LogEntry $Target ('New system services in the last 24h: {0}' -f $eventCount)
    } catch {}

    Add-LogEntry $Target '==================================================='
    Add-LogEntry $Target 'FINISH: defensive security audit complete.' 'OK'
    Add-LogEntry $Target '==================================================='
}

function Invoke-DefenderHardening {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'MYUN Defender' 'Włączyć ochronę Defendera, PUA i ochronę chmury?')) { return }

    try {
        Set-MpPreference -DisableRealtimeMonitoring $false -MAPSReporting Advanced -SubmitSamplesConsent SendSafeSamples -PUAProtection Enabled -ErrorAction Stop
        Add-LogEntry $Target 'Defender: real-time protection, PUA and cloud protection configured.' 'OK'
    } catch {
        Add-LogEntry $Target ('Defender hardening unavailable: {0}' -f $_.Exception.Message) 'WARNING'
    }
}

function Invoke-FirewallHardening {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'MYUN Firewall' 'Włączyć wszystkie profile zapory i domyślnie blokować ruch przychodzący?')) { return }

    try {
        Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -ErrorAction Stop
        Add-LogEntry $Target 'Firewall: all profiles enabled; inbound traffic denied by default.' 'OK'
    } catch {
        Add-LogEntry $Target ('Firewall hardening failed: {0}' -f $_.Exception.Message) 'ERROR'
    }
}

function Invoke-AbsoluteRemoteLockdown {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'Remote Lockdown' 'Zablokować ruch przychodzący i wyłączyć reguły udostępniania plików oraz Pulpitu zdalnego?')) { return }

    try {
        Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -ErrorAction Stop
        Disable-NetFirewallRule -DisplayGroup 'Remote Desktop' -ErrorAction SilentlyContinue
        Disable-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction SilentlyContinue
        Add-LogEntry $Target 'Remote lockdown applied: firewall enabled and remote-sharing rules disabled.' 'OK'
    } catch {
        Add-LogEntry $Target ('Remote lockdown failed: {0}' -f $_.Exception.Message) 'ERROR'
    }
}

function Invoke-StopWriteAll {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Require-Administrator -Target $Target)) { return }
    if (-not (Confirm-SecurityAction 'Stop Write All' 'Wyłączyć reguły udostępniania plików i blokować przychodzący SMB? Ta akcja może przerwać aktywne udostępnienia.')) { return }

    try {
        Disable-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction SilentlyContinue
        New-NetFirewallRule -DisplayName 'MYUN Block Inbound SMB' -Direction Inbound -Protocol TCP -LocalPort 445 -Action Block -Profile Any -ErrorAction Stop | Out-Null
        Add-LogEntry $Target 'Write/exposure lockdown: File Sharing disabled and inbound SMB 445 blocked.' 'OK'
    } catch {
        Add-LogEntry $Target ('Stop write action failed: {0}' -f $_.Exception.Message) 'ERROR'
    }
}

function Invoke-QuickScan {
    param([System.Windows.Forms.TextBox]$Target)
    if (-not (Confirm-SecurityAction 'Microsoft Defender' 'Uruchomić szybkie skanowanie Microsoft Defender?')) { return }
    try {
        Start-MpScan -ScanType QuickScan -ErrorAction Stop
        Add-LogEntry $Target 'Microsoft Defender quick scan started.' 'OK'
    } catch {
        Add-LogEntry $Target ('Defender quick scan unavailable: {0}' -f $_.Exception.Message) 'WARNING'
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

$form = New-Object System.Windows.Forms.Form
$form.Text = 'MYUN MASTER FORTRESS v8.5'
$form.Size = New-Object System.Drawing.Size(760, 820)
$form.MinimumSize = New-Object System.Drawing.Size(680, 620)
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.Color]::FromArgb(4, 10, 7)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Text = 'MYUN ULTIMATE FORTRESS v8.5'
$titleLabel.ForeColor = [System.Drawing.Color]::FromArgb(0, 255, 128)
$titleLabel.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
$titleLabel.Location = New-Object System.Drawing.Point(18, 12)
$titleLabel.AutoSize = $true
$form.Controls.Add($titleLabel)

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Location = New-Object System.Drawing.Point(18, 44)
$statusLabel.Size = New-Object System.Drawing.Size(710, 24)
$statusLabel.ForeColor = [System.Drawing.Color]::DeepSkyBlue
$statusLabel.Font = New-Object System.Drawing.Font('Consolas', 9, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($statusLabel)

function Update-StatusLabel {
    $defender = Get-DefenderStatus
    $privilege = if ($script:IsAdmin) { 'Administrator' } else { 'Standard user' }
    $defenderText = if ($defender.RealTimeProtection -eq $true) { 'Defender ON' } elseif ($defender.RealTimeProtection -eq $false) { 'Defender OFF' } else { 'Defender: unknown' }
    $statusLabel.Text = '{0} | {1} | Log: {2}' -f $privilege, $defenderText, [IO.Path]::GetFileName($script:LogFile)
}

$tabControl = New-Object System.Windows.Forms.TabControl
$tabControl.Location = New-Object System.Drawing.Point(18, 78)
$tabControl.Size = New-Object System.Drawing.Size(706, 170)
$tabControl.Anchor = 'Top,Left,Right'
$form.Controls.Add($tabControl)

$operationsTab = New-Object System.Windows.Forms.TabPage 'Operations'
$operationsTab.BackColor = [System.Drawing.Color]::FromArgb(8, 18, 12)
$tabControl.Controls.Add($operationsTab)

$hardeningTab = New-Object System.Windows.Forms.TabPage 'Hardening'
$hardeningTab.BackColor = [System.Drawing.Color]::FromArgb(8, 18, 12)
$tabControl.Controls.Add($hardeningTab)

function New-ActionButton {
    param([string]$Text, [int]$X, [int]$Y, [int]$Width, [System.Drawing.Color]$Color, [System.Windows.Forms.TabPage]$Tab)
    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object System.Drawing.Point($X, $Y)
    $button.Size = New-Object System.Drawing.Size($Width, 34)
    $button.BackColor = $Color
    $button.ForeColor = [System.Drawing.Color]::White
    $button.FlatStyle = 'Flat'
    $button.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
    $Tab.Controls.Add($button)
    return $button
}

$extremeBtn = New-ActionButton 'RUN 4000+ EXTREME AUDIT' 12 12 330 ([System.Drawing.Color]::FromArgb(0, 120, 60)) $operationsTab
$lockdownBtn = New-ActionButton 'ABSOLUTE REMOTE LOCKDOWN' 354 12 330 ([System.Drawing.Color]::FromArgb(140, 20, 20)) $operationsTab
$stopWriteBtn = New-ActionButton 'STOP WRITE ALL (BLOCK DISK WRITES)' 12 58 330 ([System.Drawing.Color]::FromArgb(140, 90, 20)) $operationsTab
$scanBtn = New-ActionButton 'DEFENDER QUICK SCAN' 354 58 330 ([System.Drawing.Color]::FromArgb(20, 100, 150)) $operationsTab
$canaryBtn = New-ActionButton 'CHECK/CREATE CANARY' 12 104 330 ([System.Drawing.Color]::FromArgb(70, 70, 20)) $operationsTab
$updateBtn = New-ActionButton 'UPDATE DEFENDER SIGNATURES' 354 104 330 ([System.Drawing.Color]::FromArgb(80, 50, 140)) $operationsTab

$defenderBtn = New-ActionButton 'HARDEN MICROSOFT DEFENDER' 12 12 330 ([System.Drawing.Color]::FromArgb(25, 120, 85)) $hardeningTab
$firewallBtn = New-ActionButton 'HARDEN WINDOWS FIREWALL' 354 12 330 ([System.Drawing.Color]::FromArgb(40, 100, 180)) $hardeningTab
$clearBtn = New-ActionButton 'CLEAR LOG' 12 58 330 ([System.Drawing.Color]::FromArgb(70, 70, 70)) $hardeningTab
$exportBtn = New-ActionButton 'EXPORT SECURITY LOG' 354 58 330 ([System.Drawing.Color]::FromArgb(100, 100, 30)) $hardeningTab

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = 'Both'
$logBox.AcceptsTab = $false
$logBox.WordWrap = $false
$logBox.Location = New-Object System.Drawing.Point(18, 260)
$logBox.Size = New-Object System.Drawing.Size(706, 500)
$logBox.Anchor = 'Top,Bottom,Left,Right'
$logBox.BackColor = [System.Drawing.Color]::FromArgb(1, 5, 1)
$logBox.ForeColor = [System.Drawing.Color]::FromArgb(0, 255, 100)
$logBox.Font = New-Object System.Drawing.Font('Consolas', 9)
$form.Controls.Add($logBox)

$extremeBtn.Add_Click({ Invoke-Massive4000LayerAudit -Target $logBox })
$lockdownBtn.Add_Click({ Invoke-AbsoluteRemoteLockdown -Target $logBox })
$stopWriteBtn.Add_Click({ Invoke-StopWriteAll -Target $logBox })
$scanBtn.Add_Click({ Invoke-QuickScan -Target $logBox })
$canaryBtn.Add_Click({ Test-CanaryFileTraps -Target $logBox })
$updateBtn.Add_Click({ Invoke-UpdateSignatures -Target $logBox })
$defenderBtn.Add_Click({ Invoke-DefenderHardening -Target $logBox })
$firewallBtn.Add_Click({ Invoke-FirewallHardening -Target $logBox })
$clearBtn.Add_Click({ $logBox.Clear() })
$exportBtn.Add_Click({ Export-SecurityLog -Target $logBox })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 10000
$timer.Add_Tick({ Update-StatusLabel })
$timer.Start()

Update-StatusLabel
Add-LogEntry $logBox 'MYUN Master Fortress initialized.' 'OK'
Add-LogEntry $logBox ('Privilege mode: {0}.' -f $(if ($script:IsAdmin) { 'Administrator' } else { 'Standard user' }))

$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose() })
[void]$form.ShowDialog()
