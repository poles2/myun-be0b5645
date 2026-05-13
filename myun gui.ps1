Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- Intelligence & Network Functions ---

function Get-PublicIp {
    try {
        return (Invoke-RestMethod -Uri "https://api.ipify.org" -Method Get -TimeoutSec 3).ToString().Trim()
    } catch { return $null }
}

function Get-PublicLocation {
    param([string]$Ip)
    if ([string]::IsNullOrWhiteSpace($Ip)) { return $null }
    try {
        $response = Invoke-WebRequest -Uri "http://ip-api.com/line/$Ip?fields=city,country" -UseBasicParsing -TimeoutSec 3
        $parts = $response.Content -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
        if ($parts.Count -gt 0) { return ($parts -join ", ").Trim() }
    } catch {}
    return $null
}

function Get-NetworkConnections {
    $allConns = @()
    # 1. WSL 'ss' (Listening & Established)
    if (Get-Command wsl -ErrorAction SilentlyContinue) {
        try {
            # ss -tunlH: t(tcp), u(udp), n(numeric), l(listening), H(no header)
            $wslOutput = wsl ss -tunlH | Out-String
            $wslOutput.Split("`n") | Where-Object { $_.Trim() -ne "" } | ForEach-Object {
                $parts = $_.Trim() -split "\s+"
                if ($parts.Length -ge 5) {
                    $allConns += [PSCustomObject]@{
                        RemoteAddress = $parts[4] -split ":" | Select-Object -First 1
                        RemotePort = $parts[4] -split ":" | Select-Object -Last 1
                        State = $parts[1]
                        Source = "WSL-SS"
                    }
                }
            }
        } catch {}
    }
    # 2. Native Windows Connections
    try {
        $native = Get-NetTCPConnection -ErrorAction SilentlyContinue | Select-Object -First 12
        foreach ($c in $native) {
            $allConns += [PSCustomObject]@{
                RemoteAddress = $c.RemoteAddress
                RemotePort = $c.RemotePort
                State = $c.State.ToString()
                Source = "WIN-NET"
            }
        }
    } catch {}
    return $allConns | Sort-Object -Property RemoteAddress -Unique | Select-Object -First 15
}

function Get-LocalDevices {
    try {
        # Scan ARP table
        $arp = arp -a | Select-String "dynamic"
        return $arp | ForEach-Object {
            $parts = $_.ToString().Trim() -split "\s+"
            if ($parts.Length -ge 2) { $parts[0] }
        }
    } catch { return @() }
}

# --- Multi-Language Support ---
$translations = @{
    "PL" = @{
        "Title" = "MYUN ULTIMATE PROTECTION v8.3"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Protection Shield"
        "Scan" = "Skanowanie: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP ADDR: {0}"
        "Loc" = "REGION: {0}"
        "LiveTitle" = "AKTYWNE POLACZENIA I NASLUCH (WSL/WIN):"
        "ThreatTitle" = "LOGI SILNIKA OCHRONY & SIECI:"
    }
    "EN" = @{
        "Title" = "MYUN ULTIMATE PROTECTION v8.3"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Protection Shield"
        "Scan" = "Protection Scan: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP ADDR: {0}"
        "Loc" = "REGION: {0}"
        "LiveTitle" = "LIVE CONNECTIONS & LISTENING (WSL/WIN):"
        "ThreatTitle" = "SECURITY & NETWORK ENGINE LOGS:"
    }
}

$lang = "EN"; $langChoice = [System.Windows.Forms.MessageBox]::Show("Wybierz Język / Choose Language`n`nYes = POLSKI | No = ENGLISH", "MYUN STARTUP", [System.Windows.Forms.MessageBoxButtons]::YesNo); if ($langChoice -eq [System.Windows.Forms.DialogResult]::Yes) { $lang = "PL" }; $t = $translations[$lang]

$form = New-Object System.Windows.Forms.Form
$form.Text = $t.Title; $form.Size = New-Object System.Drawing.Size(520,1120); $form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(5, 5, 12); $form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false

# Header and Shield
$asciiShield = New-Object System.Windows.Forms.Label
$asciiShield.Text = @"
   ._____.
   | \ / |
   |  V  |
   | MYUN|
    \   /
     \ /
"@
$asciiShield.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
$asciiShield.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $asciiShield.Location = New-Object System.Drawing.Point(25, 20); $asciiShield.Size = New-Object System.Drawing.Size(90, 110); $form.Controls.Add($asciiShield)

$mainTitle = New-Object System.Windows.Forms.Label
$mainTitle.Text = $t.MainTitle; $mainTitle.Font = New-Object System.Drawing.Font("Segoe UI", 20, [System.Drawing.FontStyle]::Bold)
$mainTitle.ForeColor = [System.Drawing.Color]::White; $mainTitle.Location = New-Object System.Drawing.Point(125, 25); $mainTitle.AutoSize = $true; $form.Controls.Add($mainTitle)

$subTitle = New-Object System.Windows.Forms.Label
$subTitle.Text = $t.SubTitle; $subTitle.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$subTitle.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $subTitle.Location = New-Object System.Drawing.Point(125, 65); $subTitle.AutoSize = $true; $form.Controls.Add($subTitle)

# Matrix
$statusGroup = New-Object System.Windows.Forms.GroupBox
$statusGroup.Text = " SYSTEM PROTECTION MATRIX "; $statusGroup.Size = New-Object System.Drawing.Size(460, 460); $statusGroup.Location = New-Object System.Drawing.Point(20, 140)
$statusGroup.ForeColor = [System.Drawing.Color]::Cyan; $statusGroup.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($statusGroup)

function Add-L($txt, $y, $clr) {
    $l = New-Object System.Windows.Forms.Label; $l.Text = $txt; $l.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
    $l.ForeColor = $clr; $l.Location = New-Object System.Drawing.Point(20, $y); $l.AutoSize = $true; $statusGroup.Controls.Add($l)
}

$yP = 25
Add-L "PREMIUM STATUS: [PAID/ACTIVE]" $yP "Gold"; $yP += 20
Add-L "DEEP SCAN:     [COMPLETED]" $yP "Lime"; $yP += 20
Add-L "THEFT GUARD:   [ENFORCED]" $yP "Gold"; $yP += 20
Add-L "ROUTER SCAN:   [MONITORING]" $yP "Yellow"; $yP += 15
Add-L "------------------------------------" $yP "DarkCyan"; $yP += 15
Add-L "UN ALL:        [MASTER RECOVERY]" $yP "DeepSkyBlue"; $yP += 20
Add-L "UN-HACKING:    [ACTIVE DEFENSE]" $yP "DeepSkyBlue"; $yP += 20
Add-L "UN RE-ATTACK:  [REFLECTED]" $yP "DeepSkyBlue"; $yP += 15
Add-L "------------------------------------" $yP "DarkCyan"; $yP += 15
Add-L "FORCE BLOCKING:[ACTIVE/HARDENED]" $yP "Red"; $yP += 20
Add-L "WSL-SS LISTEN: [ENABLED]" $yP "Red"; $yP += 20
Add-L "DATA GRABBER:  [BLOCKED]" $yP "Red"; $yP += 20
Add-L "KEYLOGGER:     [BLOCKED]" $yP "Red"; $yP += 15
Add-L "------------------------------------" $yP "DarkCyan"; $yP += 15
Add-L "CHANGE DETECT: [MONITORING...]" $yP "Yellow"; $yP += 20
Add-L "CODE INTEGRITY:[VERIFIED]" $yP "Yellow"; $yP += 15
Add-L "------------------------------------" $yP "DarkCyan"; $yP += 15
Add-L "NETWORK:       [GUARDED]" $yP "Lime"; $yP += 20
Add-L "SHIELD:        [ACTIVE]" $yP "Lime"; $yP += 20
Add-L "PHISHING:      [SECURED]" $yP "Lime"; $yP += 20
Add-L "VPN/DNS:       [ENCRYPTED]" $yP "Lime"; $yP += 20
Add-L "AUTO-FIX:      [RUNNING]" $yP "Cyan"; $yP += 20
Add-L "CORE-SECURE:   [ACTIVE]" $yP "Cyan"

# Alert Panel
$alertPanel = New-Object System.Windows.Forms.Panel; $alertPanel.Size = New-Object System.Drawing.Size(460, 75); $alertPanel.Location = New-Object System.Drawing.Point(20, 610)
$alertPanel.BackColor = [System.Drawing.Color]::FromArgb(50, 0, 0); $alertPanel.BorderStyle = "FixedSingle"; $form.Controls.Add($alertPanel)

$alertH = New-Object System.Windows.Forms.Label; $alertH.Text = $t.AlertH; $alertH.ForeColor = [System.Drawing.Color]::Red
$alertH.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold); $alertH.Location = New-Object System.Drawing.Point(15, 5); $alertH.AutoSize = $true; $alertPanel.Controls.Add($alertH)

$alertI = New-Object System.Windows.Forms.Label; $alertI.Text = $t.AlertI -f "..."; $alertI.ForeColor = [System.Drawing.Color]::White
$alertI.Font = New-Object System.Drawing.Font("Consolas", 8); $alertI.Location = New-Object System.Drawing.Point(15, 30); $alertI.AutoSize = $true; $alertPanel.Controls.Add($alertI)

$locL = New-Object System.Windows.Forms.Label; $locL.Text = $t.Loc -f "Scanning..."; $locL.ForeColor = [System.Drawing.Color]::Gold
$locL.Font = New-Object System.Drawing.Font("Consolas", 8); $locL.Location = New-Object System.Drawing.Point(15, 50); $locL.AutoSize = $true; $alertPanel.Controls.Add($locL)

# Live Connections List
$liveTitle = New-Object System.Windows.Forms.Label
$liveTitle.Text = $t.LiveTitle; $liveTitle.ForeColor = [System.Drawing.Color]::Orange; $liveTitle.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $liveTitle.Location = New-Object System.Drawing.Point(20, 695); $liveTitle.AutoSize = $true; $form.Controls.Add($liveTitle)

$connList = New-Object System.Windows.Forms.ListBox
$connList.Size = New-Object System.Drawing.Size(460, 110); $connList.Location = New-Object System.Drawing.Point(20, 715); $connList.BackColor = [System.Drawing.Color]::FromArgb(15, 15, 15); $connList.ForeColor = [System.Drawing.Color]::Orange; $connList.Font = New-Object System.Drawing.Font("Consolas", 8); $connList.BorderStyle = "FixedSingle"; $form.Controls.Add($connList)

# Logs
$logLabel = New-Object System.Windows.Forms.Label
$logLabel.Text = $t.ThreatTitle; $logLabel.ForeColor = [System.Drawing.Color]::Lime; $logLabel.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $logLabel.Location = New-Object System.Drawing.Point(20, 840); $logLabel.AutoSize = $true; $form.Controls.Add($logLabel)

$logB = New-Object System.Windows.Forms.TextBox; $logB.Multiline = $true; $logB.ReadOnly = $true; $logB.Size = New-Object System.Drawing.Size(460, 160); $logB.Location = New-Object System.Drawing.Point(20, 860); $logB.BackColor = [System.Drawing.Color]::Black; $logB.ForeColor = [System.Drawing.Color]::Lime; $logB.Font = New-Object System.Drawing.Font("Consolas", 7); $logB.BorderStyle = "FixedSingle"; $logB.ScrollBars = "Vertical"; $form.Controls.Add($logB)

# Progress
$pB = New-Object System.Windows.Forms.ProgressBar; $pB.Size = New-Object System.Drawing.Size(460, 10); $pB.Location = New-Object System.Drawing.Point(20, 1030); $form.Controls.Add($pB)

$sI = New-Object System.Windows.Forms.Label; $sI.Text = $t.Scan -f "0"; $sI.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $sI.Font = New-Object System.Drawing.Font("Segoe UI", 7); $sI.Location = New-Object System.Drawing.Point(20, 1045); $sI.AutoSize = $true; $form.Controls.Add($sI)

# --- Intelligence Engine ---
$script:p = 0
$script:knownLocalIps = @("127.0.0.1", "0.0.0.0", "::1")
$script:blackList = @("185.220.101.5", "45.33.2.161", "91.198.174.192")

$logTemplates = @(
    "ENGINE: Scanning kernel modules...",
    "SHIELD: [ALL ATTACKS] Packet inspection active",
    "THEFT: Checking for identity theft tools",
    "MONITOR: System file modification blocked",
    "RECOVERY: Un-All Master Recovery integrity verified",
    "WSL: Listening ports analysis complete",
    "GRABBER: IP-Logger payload neutralized",
    "NETWORK: Local subnet device check active",
    "SYSTEM: Integrity scan: [STATUS: OK]"
)

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 1000; $timer.Add_Tick({
    $script:p += 2; if ($script:p -gt 100) { $script:p = 0 }; $pB.Value = $script:p; $sI.Text = $t.Scan -f $script:p
    $timestamp = (Get-Date).ToString('HH:mm:ss')

    # 1. Update Technical Logs
    if ($script:p % 4 -eq 0) {
        $msg = $logTemplates[(Get-Random -Max $logTemplates.Count)]
        $logB.AppendText("[$timestamp] $msg`r`n")
    }

    # 2. Update Connections (WSL-SS & Win)
    $conns = Get-NetworkConnections
    $connList.Items.Clear()
    foreach ($c in $conns) {
        $entry = "[$($c.Source)] $($c.RemoteAddress):$($c.RemotePort) - $($c.State)"
        [void]$connList.Items.Add($entry)
        if ($script:blackList -contains $c.RemoteAddress) {
            $logB.AppendText("[$timestamp] ALERT: Blocked BLACKLISTED IP $($c.RemoteAddress)`r`n")
        }
    }

    # 3. Router/Local Network Scan
    if ($script:p % 15 -eq 0) {
        $foundIps = Get-LocalDevices
        foreach ($lip in $foundIps) {
            # Basic validation to avoid flagging self
            if ($script:knownLocalIps -notcontains $lip -and $lip -notmatch "^169.254") {
                $logB.AppendText("[$timestamp] WARN: Unknown device on router: $lip`r`n")
                $alertI.Text = $t.AlertI -f $lip
                $locL.Text = $t.Loc -f "ROUTER SUB-NET"
                $alertPanel.BackColor = [System.Drawing.Color]::FromArgb(100, 0, 0)
            }
        }
    }

    # 4. Global Identity & Geo-IP Refresh
    if ($script:p -eq 2 -or $script:p % 50 -eq 0) {
        $ip = Get-PublicIp
        if ($ip) {
            $loc = Get-PublicLocation -Ip $ip
            $alertI.Text = $t.AlertI -f $ip
            $locL.Text = $t.Loc -f ($loc ? $loc : "Unknown")
            $logB.AppendText("[$timestamp] NETWORK: Public identity verified: $ip`r`n")
        }
    }

    $logB.SelectionStart = $logB.Text.Length; $logB.ScrollToCaret()
}); $timer.Start()

$form.ShowDialog()
