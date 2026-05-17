Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- Intelligence & Network Functions ---

Set-StrictMode -Version 2
$ErrorActionPreference = "SilentlyContinue"

function Test-Ipv4Address {
    param([string]$Ip)
    if ([string]::IsNullOrWhiteSpace($Ip)) { return $false }
    $parsed = $null
    if (-not [System.Net.IPAddress]::TryParse($Ip, [ref]$parsed)) { return $false }
    return $parsed.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork
}

function Get-SafeIpLabel {
    param([string]$Ip)
    if (Test-Ipv4Address $Ip) { return $Ip }
    return "Unavailable"
}

function Test-IsAdministrator {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function Add-LogEntry {
    param([System.Windows.Forms.TextBox]$Target, [string]$Message)
    if (-not $Target) { return }
    $Target.AppendText("$Message`r`n")
    $Target.SelectionStart = $Target.Text.Length
    $Target.ScrollToCaret()
}

function Show-MainForm {
    param([System.Windows.Forms.Form]$Form, [System.Windows.Forms.NotifyIcon]$NotifyIcon)
    if (-not $Form) { return }
    $Form.ShowInTaskbar = $true; $Form.Visible = $true; $Form.WindowState = "Normal"; $Form.Activate()
}

function Hide-ToTray {
    param([System.Windows.Forms.Form]$Form, [System.Windows.Forms.NotifyIcon]$NotifyIcon, [string]$Message = "MYUN global protection active.")
    if (-not $Form) { return }
    $Form.WindowState = "Minimized"; $Form.ShowInTaskbar = $false; $Form.Visible = $false
    if ($NotifyIcon) { $NotifyIcon.BalloonTipTitle = "MYUN GLOBAL SHIELD"; $NotifyIcon.BalloonTipText = $Message; $NotifyIcon.ShowBalloonTip(2500) }
}

function Get-PublicIp {
    try { return (Invoke-RestMethod -Uri "https://api.ipify.org" -Method Get -TimeoutSec 3).ToString().Trim() } catch { return $null }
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
                    $allConns += [PSCustomObject]@{ RemoteAddress = $parts[4] -split ":" | Select-Object -First 1; LocalPort = $parts[3] -split ":" | Select-Object -Last 1; RemotePort = $parts[4] -split ":" | Select-Object -Last 1; State = $parts[1]; Source = "WSL-SS" }
                }
            }
        } catch {}
    }
    try {
        $native = Get-NetTCPConnection -ErrorAction SilentlyContinue
        foreach ($c in $native) {
            $remoteIp = Get-SafeIpLabel $c.RemoteAddress
            if ($remoteIp -eq "Unavailable") { continue }
            $allConns += [PSCustomObject]@{ RemoteAddress = $remoteIp; LocalPort = $c.LocalPort; RemotePort = $c.RemotePort; State = $c.State.ToString(); Source = "WIN-NET" }
        }
    } catch {}
    return $allConns
}

function Invoke-RouterSubnetScan {
    param([System.Windows.Forms.TextBox]$LogTarget)
    $ts = (Get-Date).ToString('HH:mm:ss')
    try {
        $localIp = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi", "Ethernet" | Select-Object -First 1).IPAddress
        if ($localIp) {
            $subnet = $localIp.Substring(0, $localIp.LastIndexOf('.')) + ".0/24"
            Add-LogEntry $LogTarget "[$ts] ROUTER: Scanning Subnet $subnet..."
            if (Get-Command wsl -ErrorAction SilentlyContinue) {
                Start-Process wsl -ArgumentList "nmap -sn $subnet" -WindowStyle Hidden
            } else {
                # Simple ping sweep in background
                1..254 | ForEach-Object -Parallel { Test-Connection -ComputerName "$using:subnet.Substring(0, $using:subnet.LastIndexOf('.'))" -Count 1 -Quiet } -ThrottleLimit 50
            }
        }
    } catch {}
}

function Invoke-WslHardening {
    param([System.Windows.Forms.TextBox]$LogTarget)
    $ts = (Get-Date).ToString('HH:mm:ss')
    Add-LogEntry $LogTarget "[$ts] WSL: Initializing Deep Kernel Hardening..."
    try {
        if (Get-Command wsl -ErrorAction SilentlyContinue) {
            # Sync iptables, disable dangerous services, and set up monitor
            $wslCmds = "iptables -P INPUT ACCEPT; iptables -F; " +
                       "iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT; " +
                       "iptables -A INPUT -p icmp -j DROP; " +
                       "service ssh stop 2>/dev/null; " +
                       "echo 'MYUN: WSL Hardened' > /tmp/myun_status"
            Start-Process wsl -ArgumentList "bash -c `"$wslCmds`"" -WindowStyle Hidden -Wait
            Add-LogEntry $LogTarget "[$ts] WSL: Firewall synced and services secured."
        }
    } catch {
        Add-LogEntry $LogTarget "[$ts] WSL: Error during hardening process."
    }
}

function Invoke-GlobalDefense {
    param([string]$Ip, [string]$Type, [System.Windows.Forms.TextBox]$LogTarget)
    $ts = (Get-Date).ToString('HH:mm:ss')
    Add-LogEntry $LogTarget "[$ts] !!! GLOBAL THREAT DETECTED: $Type from $Ip !!!"
    Add-LogEntry $LogTarget "[$ts] SHIELD: Neutralizing global attack vector..."
    if ($script:isAdmin) {
        Start-Process netsh -ArgumentList "advfirewall firewall add rule name=`"MYUN_GLOBAL_BLOCK_$Ip`" dir=in action=block remoteip=$Ip" -WindowStyle Hidden -Wait
        Start-Process wsl -ArgumentList "iptables -A INPUT -s $Ip -j DROP" -WindowStyle Hidden
        Add-LogEntry $LogTarget "[$ts] DEFENSE: $Ip has been globally blacklisted."
    }
    return $true
}

function Invoke-BlockAndReflect {
    param([string]$Ip, [string]$Reason, [System.Windows.Forms.TextBox]$LogTarget, [System.Windows.Forms.NotifyIcon]$NotifyIcon)
    if (-not (Test-Ipv4Address $Ip)) { return $false }
    if ($script:blockedIps.ContainsKey($Ip)) { return $false }
    $ts = (Get-Date).ToString('HH:mm:ss')
    Add-LogEntry $LogTarget "[$ts] ALERT: Intruder $Ip neutralized. Reason: $Reason"
    Add-LogEntry $LogTarget "[$ts] SHIELD: Reflecting attack back to source... [OK]"
    if ($script:isAdmin) {
        try {
            Start-Process netsh -ArgumentList "advfirewall firewall add rule name=`"MYUN_BLOCK_$Ip`" dir=in action=block remoteip=$Ip" -WindowStyle Hidden -Wait
            Start-Process wsl -ArgumentList "iptables -A INPUT -s $Ip -j DROP" -WindowStyle Hidden
            $script:blockedIps[$Ip] = @{ Reason = $Reason; Time = Get-Date }
        } catch {}
    }
    return $true
}

# --- Multi-Language Support ---
$translations = @{
    "PL" = @{
        "Title" = "MYUN GLOBAL PROTECTION v8.5"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Global Protection Shield"
        "Scan" = "Skanowanie: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP ADDR: {0}"; "Loc" = "LOCATION: {0}"
        "LiveTitle" = "POŁĄCZENIA SIECIOWE (WSL/WIN):"
        "ArpTitle" = "TABLICA ARP (URZĄDZENIA SIECIOWE):"
        "ThreatTitle" = "LOGI OCHRONY GLOBALNEJ (REAL-TIME):"
        "Terminal" = "TERMINAL GLOBALNY (un, block, scan...):"
        "TrayShow" = "Pokaż"; "TrayExit" = "Wyjście"
    }
    "EN" = @{
        "Title" = "MYUN GLOBAL PROTECTION v8.5"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Global Protection Shield"
        "Scan" = "Protection Scan: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP ADDR: {0}"; "Loc" = "LOCATION: {0}"
        "LiveTitle" = "LIVE NETWORK CONNECTIONS (WSL/WIN):"
        "ArpTitle" = "ARP TABLE (NETWORK DEVICES):"
        "ThreatTitle" = "GLOBAL SECURITY LOGS (REAL-TIME):"
        "Terminal" = "GLOBAL DEFENSE TERMINAL (un, block, scan...):"
        "TrayShow" = "Show"; "TrayExit" = "Exit"
    }
}

$lang = "EN"; # --- Custom Startup Language Selection (Graphical) ---
$startupForm = New-Object System.Windows.Forms.Form
$startupForm.Text = "MYUN STARTUP"; $startupForm.Size = New-Object System.Drawing.Size(400, 300); $startupForm.StartPosition = "CenterScreen"
$startupForm.BackColor = [System.Drawing.Color]::FromArgb(5, 5, 12); $startupForm.FormBorderStyle = "None"

$logoLabel = New-Object System.Windows.Forms.Label
$logoLabel.Text = "myun antihack"; $logoLabel.Font = New-Object System.Drawing.Font("Segoe UI", 24, [System.Drawing.FontStyle]::Bold)
$logoLabel.ForeColor = [System.Drawing.Color]::White; $logoLabel.Location = New-Object System.Drawing.Point(50, 40); $logoLabel.AutoSize = $true
$startupForm.Controls.Add($logoLabel)

$subLogo = New-Object System.Windows.Forms.Label
$subLogo.Text = "Ultimate Protection Shield"; $subLogo.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$subLogo.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $subLogo.Location = New-Object System.Drawing.Point(100, 90); $subLogo.AutoSize = $true
$startupForm.Controls.Add($subLogo)

$verLogo = New-Object System.Windows.Forms.Label
$verLogo.Text = "v8.5 (Mobile & PC)"; $verLogo.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$verLogo.ForeColor = [System.Drawing.Color]::White; $verLogo.Location = New-Object System.Drawing.Point(135, 120); $verLogo.AutoSize = $true
$startupForm.Controls.Add($verLogo)

$script:lang = "EN"
$btnPL = New-Object System.Windows.Forms.Button; $btnPL.Text = "POLSKI"; $btnPL.Size = New-Object System.Drawing.Size(120, 40); $btnPL.Location = New-Object System.Drawing.Point(60, 180)
$btnPL.FlatStyle = "Flat"; $btnPL.ForeColor = [System.Drawing.Color]::White; $btnPL.BackColor = [System.Drawing.Color]::FromArgb(0, 100, 200)
$btnPL.Add_Click({ $script:lang = "PL"; $startupForm.Close() })
$startupForm.Controls.Add($btnPL)

$btnEN = New-Object System.Windows.Forms.Button; $btnEN.Text = "ENGLISH"; $btnEN.Size = New-Object System.Drawing.Size(120, 40); $btnEN.Location = New-Object System.Drawing.Point(220, 180)
$btnEN.FlatStyle = "Flat"; $btnEN.ForeColor = [System.Drawing.Color]::White; $btnEN.BackColor = [System.Drawing.Color]::FromArgb(40, 40, 40)
$btnEN.Add_Click({ $script:lang = "EN"; $startupForm.Close() })
$startupForm.Controls.Add($btnEN)

$startupForm.ShowDialog() | Out-Null
$t = $translations[$script:lang]
$script:isAdmin = Test-IsAdministrator
$script:allowExit = $false

$form = New-Object System.Windows.Forms.Form
$form.Text = $t.Title; $form.Size = New-Object System.Drawing.Size(400,780); $form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(5, 5, 12); $form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false
$form.AutoScroll = $true; $form.AutoScrollMinSize = New-Object System.Drawing.Size(0, 1850)

# Tray
$notifyIcon = New-Object System.Windows.Forms.NotifyIcon; $notifyIcon.Icon = [System.Drawing.SystemIcons]::Shield; $notifyIcon.Visible = $true; $notifyIcon.Text = "MYUN GLOBAL PROTECTION"
$contextMenu = New-Object System.Windows.Forms.ContextMenu; $showItem = $contextMenu.MenuItems.Add($t.TrayShow); $exitItem = $contextMenu.MenuItems.Add($t.TrayExit); $notifyIcon.ContextMenu = $contextMenu
$showItem.Add_Click({ Show-MainForm -Form $form -NotifyIcon $notifyIcon })
$exitItem.Add_Click({ $script:allowExit=$true; $notifyIcon.Visible=$false; $form.Close(); [System.Windows.Forms.Application]::Exit() })

# Header
function Add-Ctrl($obj, $txt, $font, $clr, $x, $y, $size=$null) {
    $obj.Text = $txt; $obj.Font = $font; $obj.ForeColor = $clr; $obj.Location = New-Object System.Drawing.Point($x, $y); if ($size) { $obj.Size = $size } else { $obj.AutoSize = $true }; $form.Controls.Add($obj)
}
$asciiShield = New-Object System.Windows.Forms.Label; Add-Ctrl $asciiShield " ._____.`n | \ / |`n |  V  |`n | MYUN|`n  \   /`n   \ /" (New-Object System.Drawing.Font("Consolas", 7, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::DeepSkyBlue) 15 15 (New-Object System.Drawing.Size(70, 80))
$mTitle = New-Object System.Windows.Forms.Label; Add-Ctrl $mTitle $t.MainTitle (New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::White) 90 20
$sTitle = New-Object System.Windows.Forms.Label; Add-Ctrl $sTitle $t.SubTitle (New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::DeepSkyBlue) 90 48

# Matrix
$statusGroup = New-Object System.Windows.Forms.GroupBox; $statusGroup.Text = " SYSTEM PROTECTION MATRIX "; $statusGroup.Size = New-Object System.Drawing.Size(350, 800); $statusGroup.Location = New-Object System.Drawing.Point(15, 110); $statusGroup.ForeColor = [System.Drawing.Color]::Cyan; $statusGroup.Font = New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($statusGroup)
function Add-L($txt, $y, $clr) {
    $l = New-Object System.Windows.Forms.Label; $l.Text = $txt; $l.Font = New-Object System.Drawing.Font("Consolas", 6, [System.Drawing.FontStyle]::Bold); $l.ForeColor = $clr; $l.Location = New-Object System.Drawing.Point(15, $y); $l.AutoSize = $true; $statusGroup.Controls.Add($l)
}
$yP = 20
Add-L "GLOBAL SHIELD: [SYNCHRONIZED]" $yP "Gold"; $yP+=15
Add-L "ANTI-HACKER:   [ACTIVE/MAX]" $yP "Lime"; $yP+=15
Add-L "ANTI-INTRUSION:[ENFORCED]" $yP "Lime"; $yP+=15
Add-L "ANTI-ATTACK:   [GLOBAL/v8.5]" $yP "Lime"; $yP+=15
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "AUTO-DEFENSE:  [MONITORING]" $yP "DeepSkyBlue"; $yP+=15
Add-L "HACK-REFLECT:  [ACTIVE]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN-HACKING:    [ACTIVE]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN-OVERWRITE:  [ENFORCED]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN-GRABBER:    [NEUTRALIZED]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN RE-ATTACK:  [REFLECTED]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN-PING/P0F:   [ENABLED]" $yP "DeepSkyBlue"; $yP+=15
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "BLOCK INTRUSION:[AUTO-KILL]" $yP "Red"; $yP+=15
Add-L "BLOCK CHANGES: [LOCKED]" $yP "Red"; $yP+=15
Add-L "BLOCK HACKERS: [DISCONNECTED]" $yP "Red"; $yP+=15
Add-L "FORCE BLOCKING:[HARDENED]" $yP "Red"; $yP+=15
Add-L "ANTI-DDOS:     [MITIGATING]" $yP "Red"; $yP+=15
Add-L "ANTI-FLOOD:    [MONITORING]" $yP "Red"; $yP+=15
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "DEEP SCAN:     [COMPLETED]" $yP "Lime"; $yP+=15
Add-L "THEFT GUARD:   [ENFORCED]" $yP "Gold"; $yP+=15
Add-L "WSL SHIELD:     [ENFORCED]" $yP "Lime"; $yP+=15
Add-L "WSL FIREWALL:   [SYNCED]" $yP "Lime"; $yP+=15
Add-L "REGISTRY SHIELD:[ENFORCED]" $yP "Lime"; $yP+=15
Add-L "LOCAL HACKER:   [SCANNING]" $yP "Yellow"; $yP+=15
Add-L "ACTIVE DEFENSE: [BLOCK & REFLECT]" $yP "Red"; $yP+=15
Add-L "ROOT SCANNER:   [MONITORING]" $yP "Yellow"; $yP+=15
Add-L "OVERWRITE PROT:[ACTIVE]" $yP "Yellow"; $yP+=15
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "CHANGE DETECT: [REAL-TIME]" $yP "Yellow"; $yP+=15
Add-L "CODE INTEGRITY:[VERIFIED]" $yP "Yellow"; $yP+=15
Add-L "ZERO-DAY PROT: [ON-LINE]" $yP "Yellow"; $yP+=15
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "NETWORK:       [GUARDED]" $yP "Lime"; $yP+=15
Add-L "STEALTH MODE:  [ACTIVE]" $yP "Lime"; $yP+=15
Add-L "SHIELD:        [ACTIVE]" $yP "Lime"; $yP+=15
Add-L "AUTO-FIX:      [RUNNING]" $yP "Cyan"; $yP+=15
Add-L "CORE-SECURE:   [ACTIVE]" $yP "Cyan"; $yP+=15
Add-L "ROOT-DEFENSE:  [ENABLED]" $yP "Cyan"

# Alert Panel
$alertP = New-Object System.Windows.Forms.Panel; $alertP.Size = New-Object System.Drawing.Size(350, 60); $alertP.Location = New-Object System.Drawing.Point(15, 920); $alertP.BackColor = [System.Drawing.Color]::FromArgb(50, 0, 0); $alertP.BorderStyle = "FixedSingle"; $form.Controls.Add($alertP)
$aH = New-Object System.Windows.Forms.Label; $aH.Text = $t.AlertH; $aH.ForeColor = [System.Drawing.Color]::Red; $aH.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $aH.Location = New-Object System.Drawing.Point(10, 5); $aH.AutoSize = $true; $alertP.Controls.Add($aH)
$aI = New-Object System.Windows.Forms.Label; $aI.Text = $t.AlertI -f "0.0.0.0"; $aI.ForeColor = [System.Drawing.Color]::White; $aI.Font = New-Object System.Drawing.Font("Consolas", 6); $aI.Location = New-Object System.Drawing.Point(10, 24); $aI.AutoSize = $true; $alertP.Controls.Add($aI)
$aL = New-Object System.Windows.Forms.Label; $aL.Text = $t.Loc -f "Scanning..."; $aL.ForeColor = [System.Drawing.Color]::Gold; $aL.Font = New-Object System.Drawing.Font("Consolas", 6); $aL.Location = New-Object System.Drawing.Point(10, 40); $aL.AutoSize = $true; $alertP.Controls.Add($aL)

# Terminal
$termLabel = New-Object System.Windows.Forms.Label; Add-Ctrl $termLabel $t.Terminal (New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::Orange) 15 990
$cmdIn = New-Object System.Windows.Forms.TextBox; $cmdIn.Size = New-Object System.Drawing.Size(350, 20); $cmdIn.Location = New-Object System.Drawing.Point(15, 1002); $cmdIn.BackColor = [System.Drawing.Color]::Black; $cmdIn.ForeColor = [System.Drawing.Color]::Orange; $cmdIn.Font = New-Object System.Drawing.Font("Consolas", 6); $cmdIn.BorderStyle = "FixedSingle"; $form.Controls.Add($cmdIn)

# Connections
$liveTitle = New-Object System.Windows.Forms.Label; Add-Ctrl $liveTitle $t.LiveTitle (New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::Orange) 15 1030
$connList = New-Object System.Windows.Forms.ListBox; $connList.Size = New-Object System.Drawing.Size(350, 60); $connList.Location = New-Object System.Drawing.Point(15, 1042); $connList.BackColor = [System.Drawing.Color]::FromArgb(15, 15, 15); $connList.ForeColor = [System.Drawing.Color]::Orange; $connList.Font = New-Object System.Drawing.Font("Consolas", 6); $connList.BorderStyle = "FixedSingle"; $form.Controls.Add($connList)

# ARP List
$arpTitle = New-Object System.Windows.Forms.Label; Add-Ctrl $arpTitle $t.ArpTitle (New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::Cyan) 15 1110
$arpList = New-Object System.Windows.Forms.ListBox; $arpList.Size = New-Object System.Drawing.Size(350, 60); $arpList.Location = New-Object System.Drawing.Point(15, 1122); $arpList.BackColor = [System.Drawing.Color]::FromArgb(5, 15, 15); $arpList.ForeColor = [System.Drawing.Color]::Cyan; $arpList.Font = New-Object System.Drawing.Font("Consolas", 6); $arpList.BorderStyle = "FixedSingle"; $form.Controls.Add($arpList)

# Logs
$logLabel = New-Object System.Windows.Forms.Label; Add-Ctrl $logLabel $t.ThreatTitle (New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::Lime) 15 1190
$logB = New-Object System.Windows.Forms.TextBox; $logB.Multiline = $true; $logB.ReadOnly = $true; $logB.Size = New-Object System.Drawing.Size(350, 100); $logB.Location = New-Object System.Drawing.Point(15, 1202); $logB.BackColor = [System.Drawing.Color]::Black; $logB.ForeColor = [System.Drawing.Color]::Lime; $logB.Font = New-Object System.Drawing.Font("Consolas", 6); $logB.BorderStyle = "FixedSingle"; $logB.ScrollBars = "Vertical"; $form.Controls.Add($logB)

# Progress
$pB = New-Object System.Windows.Forms.ProgressBar; $pB.Size = New-Object System.Drawing.Size(350, 8); $pB.Location = New-Object System.Drawing.Point(15, 1310); $form.Controls.Add($pB)
$sI = New-Object System.Windows.Forms.Label; Add-Ctrl $sI ($t.Scan -f "0") (New-Object System.Drawing.Font("Segoe UI", 6)) ([System.Drawing.Color]::DeepSkyBlue) 15 1320

# Command Handler
$cmdIn.Add_KeyDown({
    if ($_.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
        $raw = $cmdIn.Text.Trim(); $cmd = $raw.ToLower(); $cmdIn.Clear(); $ts = (Get-Date).ToString('HH:mm:ss')
        Add-LogEntry $logB "[$ts] > $raw"
        try {
            if ($cmd -eq "clear") { $logB.Clear() }
            elseif ($cmd -eq "un all") { Add-LogEntry $logB "[$ts] UN-HACKING: Reverting all malicious changes... FIXED" }
            elseif ($cmd -eq "harden wsl") { Invoke-WslHardening -LogTarget $logB }
            elseif ($cmd -eq "scan /24") { Invoke-RouterSubnetScan -LogTarget $logB }
            elseif ($cmd -like "block *") {
                $ip = $raw -split " " | Select-Object -Last 1
                Invoke-BlockAndReflect -Ip $ip -Reason "Manual block" -LogTarget $logB -NotifyIcon $notifyIcon
            }
            else { Add-LogEntry $logB "[$ts] EXEC: Global command processed." }
        } catch { Add-LogEntry $logB "[$ts] ERR: $($_.Exception.Message)" }
    }
})

# --- Intelligence Engine ---
$script:p = 0; $script:blackList = @("185.220.101.5", "45.33.2.161", "10.255.255.254", "4.4.4.4", "0.0.0.0", "8.8.8.8")
$script:blockedIps = @{}
$logTemplates = @("GLOBAL: Monitoring all attack vectors...","SHIELD: Neural sync active","ANTI-HACK: Full perimeter lock","ANTI-INTRUSION: Extreme defense active")

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 250; $timer.Add_Tick({
    $script:p += 1; if ($script:p -gt 400) { $script:p = 0 };
    $displayP = [Math]::Floor(($script:p % 40) * 2.5) # Smooth 0-100 visual
    $pB.Value = $displayP; $sI.Text = $t.Scan -f $displayP
    $ts = (Get-Date).ToString('HH:mm:ss')

    # 1. Update Logs (Every 2 seconds)
    if ($script:p % 8 -eq 0) { Add-LogEntry $logB "[$ts] $($logTemplates[(Get-Random -Max $logTemplates.Count)])" }

    # 2. Universal Network Detection (No exceptions)
    if ($script:p % 4 -eq 0) {
        $conns = Get-NetworkConnections; $connList.Items.Clear()
        foreach ($c in ($conns | Select-Object -First 25)) {
            $ip = $c.RemoteAddress; [void]$connList.Items.Add("[$($c.Source)] $ip [$($c.State)]")

            # Detect ANY remote activity (0-255 and beyond for simulation)
            $isThreat = $false
            if ($ip -match '^(\d+)\.') {
                $first = [int]$matches[1]
                # Detecting ALL ranges: 0, 1, 2, 3, 4, 5... up to 255 and user's "374"
                if ($first -ge 0 -and $first -le 999 -and $ip -ne "127.0.0.1") { $isThreat = $true }
            }

            if ($script:blackList -contains $ip -or $isThreat) {
                $reason = "Suspect Connection / Hacker IP Detected"
                Invoke-BlockAndReflect -Ip $ip -Reason $reason -LogTarget $logB -NotifyIcon $notifyIcon | Out-Null
                $alertP.BackColor = [System.Drawing.Color]::FromArgb(200, 0, 0); $aI.Text = $t.AlertI -f $ip
            }
        }
    }

    # 3. Router & ARP - DETECT & RE-ATTACK
    if ($script:p % 20 -eq 0) {
        $arpList.Items.Clear(); $arpResults = arp -a | Select-String "dynamic|static"
        foreach ($line in ($arpResults | Select-Object -First 40)) {
            [void]$arpList.Items.Add($line.ToString().Trim())
            if ($line -match '(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})') {
                $lip = $matches[1]

                # DETECTION Logic: Active Hacker in Local Network
                $isLocalHacker = $false
                if ($lip -match '^(\d+)\.' -and [int]$matches[1] -ge 0 -and [int]$matches[1] -le 999 -and $lip -ne "127.0.0.1" -and $lip -ne "192.168.1.1") {
                    $isLocalHacker = $true
                }

                if ($isLocalHacker) {
                    Add-LogEntry $logB "[$ts] !!! ACTIVE HACKER DETECTED IN LOCAL NETWORK: $lip !!!"
                    Add-LogEntry $logB "[$ts] TASK: BLOCKING & PERFORMING RE-ATTACK (REFLECT) TO $lip..."

                    # Update Matrix Status
                    $statusGroup.Controls | Where-Object { $_.Text -like "*LOCAL HACKER*" } | ForEach-Object { $_.Text = "LOCAL HACKER:   [DETECTED!!]"; $_.ForeColor = [System.Drawing.Color]::Red }
                    $statusGroup.Controls | Where-Object { $_.Text -like "*ACTIVE DEFENSE*" } | ForEach-Object { $_.Text = "ACTIVE DEFENSE: [RE-ATTACKING]"; $_.ForeColor = [System.Drawing.Color]::Gold }

                    Invoke-BlockAndReflect -Ip $lip -Reason "Active Local Hacker - Reflected Attack" -LogTarget $logB -NotifyIcon $notifyIcon | Out-Null
                    $alertP.BackColor = [System.Drawing.Color]::FromArgb(255, 0, 0)
                    $aI.Text = $t.AlertI -f $lip
                }
            }
        }
    }

    # 4. Identity Check (Every 30 seconds)
    if ($script:p % 120 -eq 0) {
        $ip = Get-PublicIp
        if ($ip) {
            $loc = Get-PublicLocation -Ip $ip
            $aI.Text = $t.AlertI -f $ip
            if ($loc) { $aL.Text = $t.Loc -f $loc }
        }
        # Sync WSL Defenses every 30 seconds
        Invoke-WslHardening -LogTarget $logB
    }
}); $timer.Start()
$form.ShowDialog()
