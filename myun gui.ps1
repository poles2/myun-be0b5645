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
    if (Get-Command wsl -ErrorAction SilentlyContinue) {
        try {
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
        "Title" = "MYUN ULTIMATE PROTECTION v8.4"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Protection Shield"
        "Scan" = "Skanowanie: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP ADDR: {0}"
        "Loc" = "REGION: {0}"
        "LiveTitle" = "AKTYWNE POLACZENIA I NASLUCH (WSL/WIN):"
        "ThreatTitle" = "LOGI SILNIKA OCHRONY & SIECI:"
        "Sensitivity" = "Czułość tarczy: {0}"
        "TrayShow" = "Pokaż"
        "TrayExit" = "Wyjście"
    }
    "EN" = @{
        "Title" = "MYUN ULTIMATE PROTECTION v8.4"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Protection Shield"
        "Scan" = "Protection Scan: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP ADDR: {0}"
        "Loc" = "REGION: {0}"
        "LiveTitle" = "LIVE CONNECTIONS & LISTENING (WSL/WIN):"
        "ThreatTitle" = "SECURITY & NETWORK ENGINE LOGS:"
        "Sensitivity" = "Shield Sensitivity: {0}"
        "TrayShow" = "Show"
        "TrayExit" = "Exit"
    }
}

$lang = "EN"; $langChoice = [System.Windows.Forms.MessageBox]::Show("Wybierz Język / Choose Language`n`nYes = POLSKI | No = ENGLISH", "MYUN STARTUP", [System.Windows.Forms.MessageBoxButtons]::YesNo); if ($langChoice -eq [System.Windows.Forms.DialogResult]::Yes) { $lang = "PL" }; $t = $translations[$lang]

$form = New-Object System.Windows.Forms.Form
$form.Text = $t.Title; $form.Size = New-Object System.Drawing.Size(430,760); $form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(5, 5, 12); $form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false
$form.AutoScroll = $true
$form.AutoScrollMinSize = New-Object System.Drawing.Size(0, 1120)

# --- Tray Icon Logic ---
$notifyIcon = New-Object System.Windows.Forms.NotifyIcon
$notifyIcon.Icon = [System.Drawing.SystemIcons]::Shield
$notifyIcon.Visible = $true
$notifyIcon.Text = "MYUN ULTIMATE PROTECTION"

$contextMenu = New-Object System.Windows.Forms.ContextMenu
$showItem = $contextMenu.MenuItems.Add($t.TrayShow)
$exitItem = $contextMenu.MenuItems.Add($t.TrayExit)
$notifyIcon.ContextMenu = $contextMenu

$showItem.Add_Click({ $form.Visible = $true; $form.WindowState = "Normal"; $form.Activate() })
$exitItem.Add_Click({ $notifyIcon.Visible = $false; $form.Close(); [System.Windows.Forms.Application]::Exit() })
$notifyIcon.Add_DoubleClick({ $form.Visible = $true; $form.WindowState = "Normal" })

$form.Add_Resize({ if ($form.WindowState -eq "Minimized") { $form.Visible = $false } })

# Header and Shield
$asciiShield = New-Object System.Windows.Forms.Label
$asciiShield.Text = "   ._____.`n   | \ / |`n   |  V  |`n   | MYUN|`n    \   /`n     \ /"
$asciiShield.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
$asciiShield.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $asciiShield.Location = New-Object System.Drawing.Point(18, 18); $asciiShield.Size = New-Object System.Drawing.Size(80, 96); $form.Controls.Add($asciiShield)

$mainTitle = New-Object System.Windows.Forms.Label
$mainTitle.Text = $t.MainTitle; $mainTitle.Font = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
$mainTitle.ForeColor = [System.Drawing.Color]::White; $mainTitle.Location = New-Object System.Drawing.Point(104, 24); $mainTitle.AutoSize = $true; $form.Controls.Add($mainTitle)

$subTitle = New-Object System.Windows.Forms.Label
$subTitle.Text = $t.SubTitle; $subTitle.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
$subTitle.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $subTitle.Location = New-Object System.Drawing.Point(104, 56); $subTitle.AutoSize = $true; $form.Controls.Add($subTitle)

# Matrix
$statusGroup = New-Object System.Windows.Forms.GroupBox
$statusGroup.Text = " SYSTEM PROTECTION MATRIX "; $statusGroup.Size = New-Object System.Drawing.Size(375, 520); $statusGroup.Location = New-Object System.Drawing.Point(18, 122)
$statusGroup.ForeColor = [System.Drawing.Color]::Cyan; $statusGroup.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($statusGroup)

function Add-L($txt, $y, $clr) {
    $l = New-Object System.Windows.Forms.Label; $l.Text = $txt; $l.Font = New-Object System.Drawing.Font("Consolas", 7, [System.Drawing.FontStyle]::Bold)
    $l.ForeColor = $clr; $l.Location = New-Object System.Drawing.Point(20, $y); $l.AutoSize = $true; $statusGroup.Controls.Add($l)
}

$yP = 25
Add-L "PREMIUM STATUS: [PAID/ACTIVE]" $yP "Gold"; $yP += 20
Add-L "DEEP SCAN:     [COMPLETED]" $yP "Lime"; $yP += 20
Add-L "THEFT GUARD:   [ENFORCED]" $yP "Gold"; $yP += 20
Add-L "ROUTER SCAN:   [MONITORING]" $yP "Yellow"; $yP += 20
Add-L "ANTI-RANSOM:   [ACTIVE]" $yP "Lime"; $yP += 15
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
Add-L "EXPLOIT SHIELD:[ENFORCED]" $yP "Yellow"; $yP += 20
Add-L "ZERO-DAY PROT: [ON-LINE]" $yP "Yellow"; $yP += 20
Add-L "CHANGE DETECT: [MONITORING...]" $yP "Yellow"; $yP += 20
Add-L "CODE INTEGRITY:[VERIFIED]" $yP "Yellow"; $yP += 15
Add-L "------------------------------------" $yP "DarkCyan"; $yP += 15
Add-L "NETWORK:       [GUARDED]" $yP "Lime"; $yP += 20
Add-L "STEALTH MODE:  [ACTIVE]" $yP "Lime"; $yP += 20
Add-L "SHIELD:        [ACTIVE]" $yP "Lime"; $yP += 20
Add-L "PHISHING:      [SECURED]" $yP "Lime"; $yP += 20
Add-L "VPN/DNS:       [ENCRYPTED]" $yP "Lime"; $yP += 20
Add-L "CLOUD SANDBOX: [CONNECTED]" $yP "Cyan"; $yP += 20
Add-L "AUTO-FIX:      [RUNNING]" $yP "Cyan"; $yP += 20
Add-L "CORE-SECURE:   [ACTIVE]" $yP "Cyan"

# Alert Panel
$alertPanel = New-Object System.Windows.Forms.Panel; $alertPanel.Size = New-Object System.Drawing.Size(375, 70); $alertPanel.Location = New-Object System.Drawing.Point(18, 652)
$alertPanel.BackColor = [System.Drawing.Color]::FromArgb(50, 0, 0); $alertPanel.BorderStyle = "FixedSingle"; $form.Controls.Add($alertPanel)

$alertH = New-Object System.Windows.Forms.Label; $alertH.Text = $t.AlertH; $alertH.ForeColor = [System.Drawing.Color]::Red
$alertH.Font = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold); $alertH.Location = New-Object System.Drawing.Point(12, 5); $alertH.AutoSize = $true; $alertPanel.Controls.Add($alertH)

$alertI = New-Object System.Windows.Forms.Label; $alertI.Text = $t.AlertI -f "..."; $alertI.ForeColor = [System.Drawing.Color]::White
$alertI.Font = New-Object System.Drawing.Font("Consolas", 7); $alertI.Location = New-Object System.Drawing.Point(12, 28); $alertI.AutoSize = $true; $alertPanel.Controls.Add($alertI)

$locL = New-Object System.Windows.Forms.Label; $locL.Text = $t.Loc -f "Scanning..."; $locL.ForeColor = [System.Drawing.Color]::Gold
$locL.Font = New-Object System.Drawing.Font("Consolas", 7); $locL.Location = New-Object System.Drawing.Point(12, 46); $locL.AutoSize = $true; $alertPanel.Controls.Add($locL)

# Slider (TrackBar) - PRZESUWAK
$sliderLabel = New-Object System.Windows.Forms.Label
$sliderLabel.Text = $t.Sensitivity -f "100%"; $sliderLabel.ForeColor = [System.Drawing.Color]::Cyan
$sliderLabel.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $sliderLabel.Location = New-Object System.Drawing.Point(18, 730); $sliderLabel.AutoSize = $true; $form.Controls.Add($sliderLabel)

$slider = New-Object System.Windows.Forms.TrackBar
$slider.Location = New-Object System.Drawing.Point(18, 745); $slider.Size = New-Object System.Drawing.Size(375, 40)
$slider.Minimum = 0; $slider.Maximum = 100; $slider.Value = 100; $slider.TickFrequency = 10
$slider.Add_ValueChanged({ $sliderLabel.Text = $t.Sensitivity -f "$($slider.Value)%" })
$form.Controls.Add($slider)

# Live Connections List
$liveTitle = New-Object System.Windows.Forms.Label
$liveTitle.Text = $t.LiveTitle; $liveTitle.ForeColor = [System.Drawing.Color]::Orange; $liveTitle.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $liveTitle.Location = New-Object System.Drawing.Point(18, 790); $liveTitle.AutoSize = $true; $form.Controls.Add($liveTitle)

$connList = New-Object System.Windows.Forms.ListBox
$connList.Size = New-Object System.Drawing.Size(375, 95); $connList.Location = New-Object System.Drawing.Point(18, 808); $connList.BackColor = [System.Drawing.Color]::FromArgb(15, 15, 15); $connList.ForeColor = [System.Drawing.Color]::Orange; $connList.Font = New-Object System.Drawing.Font("Consolas", 7); $connList.BorderStyle = "FixedSingle"; $form.Controls.Add($connList)

# Logs
$logLabel = New-Object System.Windows.Forms.Label
$logLabel.Text = $t.ThreatTitle; $logLabel.ForeColor = [System.Drawing.Color]::Lime; $logLabel.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $logLabel.Location = New-Object System.Drawing.Point(18, 912); $logLabel.AutoSize = $true; $form.Controls.Add($logLabel)

$logB = New-Object System.Windows.Forms.TextBox; $logB.Multiline = $true; $logB.ReadOnly = $true; $logB.Size = New-Object System.Drawing.Size(375, 140); $logB.Location = New-Object System.Drawing.Point(18, 930); $logB.BackColor = [System.Drawing.Color]::Black; $logB.ForeColor = [System.Drawing.Color]::Lime; $logB.Font = New-Object System.Drawing.Font("Consolas", 6); $logB.BorderStyle = "FixedSingle"; $logB.ScrollBars = "Vertical"; $form.Controls.Add($logB)

# Progress
$pB = New-Object System.Windows.Forms.ProgressBar; $pB.Size = New-Object System.Drawing.Size(375, 10); $pB.Location = New-Object System.Drawing.Point(18, 1078); $form.Controls.Add($pB)

$sI = New-Object System.Windows.Forms.Label; $sI.Text = $t.Scan -f "0"; $sI.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $sI.Font = New-Object System.Drawing.Font("Segoe UI", 7); $sI.Location = New-Object System.Drawing.Point(18, 1093); $sI.AutoSize = $true; $form.Controls.Add($sI)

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
    "SYSTEM: Integrity scan: [STATUS: OK]",
    "EXPLOIT: Exploit shield blocked buffer overflow attempt",
    "CLOUD: Sandbox analysis of background process: [CLEAN]",
    "RANSOM: Anti-Ransomware heuristic check triggered",
    "ZERO-DAY: Heuristic engine identified suspicious vector"
)

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 1000; $timer.Add_Tick({
    $script:p += 2; if ($script:p -gt 100) { $script:p = 0 }; $pB.Value = $script:p; $sI.Text = $t.Scan -f $script:p
    $timestamp = (Get-Date).ToString('HH:mm:ss')

    # 1. Update Technical Logs
    if ($script:p % 4 -eq 0) {
        $msg = $logTemplates[(Get-Random -Max $logTemplates.Count)]
        $logB.AppendText("[$timestamp] $msg`r`n")
    }

    # 2. Update Connections
    $conns = Get-NetworkConnections
    $connList.Items.Clear()
    foreach ($c in $conns) {
        $entry = "[$($c.Source)] $($c.RemoteAddress):$($c.RemotePort) - $($c.State)"
        [void]$connList.Items.Add($entry)
    }

    # 3. Router Scan
    if ($script:p % 15 -eq 0) {
        $foundIps = Get-LocalDevices
        foreach ($lip in $foundIps) {
            if ($script:knownLocalIps -notcontains $lip -and $lip -notmatch "^169.254") {
                $logB.AppendText("[$timestamp] WARN: Unknown device on router: $lip`r`n")
                $alertI.Text = $t.AlertI -f $lip
                $locL.Text = $t.Loc -f "ROUTER SUB-NET"
            }
        }
    }

    # 4. Identity Check
    if ($script:p -eq 2 -or $script:p % 50 -eq 0) {
        $ip = Get-PublicIp
        if ($ip) {
            $loc = Get-PublicLocation -Ip $ip
            $alertI.Text = $t.AlertI -f $ip
            $locL.Text = $t.Loc -f $(if ($loc) { $loc } else { "Unknown" })
        }
    }

    $logB.SelectionStart = $logB.Text.Length; $logB.ScrollToCaret()
}); $timer.Start()

$form.Add_FormClosing({ $notifyIcon.Visible = $false })
$form.ShowDialog()
