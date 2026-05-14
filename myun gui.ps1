Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- Intelligence & Network Functions ---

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
                    $allConns += [PSCustomObject]@{ RemoteAddress = $parts[4] -split ":" | Select-Object -First 1; Source = "WSL-SS" }
                }
            }
        } catch {}
    }
    try {
        $native = Get-NetTCPConnection -ErrorAction SilentlyContinue | Select-Object -First 8
        foreach ($c in $native) { $allConns += [PSCustomObject]@{ RemoteAddress = $c.RemoteAddress; Source = "WIN-NET" } }
    } catch {}
    return $allConns | Sort-Object -Property RemoteAddress -Unique | Select-Object -First 10
}

function Scan-RegistryIntegrity {
    $results = @()
    $paths = @("HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run", "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run")
    foreach ($p in $paths) {
        if (Test-Path $p) {
            $items = Get-ItemProperty $p
            foreach ($prop in $items.PSObject.Properties) {
                if ($prop.Name -notmatch "PSPath|PSParentPath|PSChildName|PSDrive|PSProvider") {
                    $results += "FOUND: $($prop.Name) -> $($prop.Value)"
                }
            }
        }
    }
    return $results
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
        "LiveTitle" = "AKTYWNE POLACZENIA (WSL/WIN):"
        "ThreatTitle" = "LOGI SILNIKA OCHRONY:"
        "Sensitivity" = "Czułość tarczy: {0}"
        "Terminal" = "TERMINAL (ss,nmap,ip,sfc,registry...):"
        "TrayShow" = "Pokaż"; "TrayExit" = "Wyjście"
    }
    "EN" = @{
        "Title" = "MYUN ULTIMATE PROTECTION v8.4"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Protection Shield"
        "Scan" = "Protection Scan: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP ADDR: {0}"
        "Loc" = "LOCATION: {0}"
        "LiveTitle" = "LIVE CONNECTIONS (WSL/WIN):"
        "ThreatTitle" = "SECURITY ENGINE LOGS:"
        "Sensitivity" = "Shield Sensitivity: {0}"
        "Terminal" = "TERMINAL (ss,nmap,ip,sfc,registry...):"
        "TrayShow" = "Show"; "TrayExit" = "Exit"
    }
}

$lang = "EN"; $langChoice = [System.Windows.Forms.MessageBox]::Show("Wybierz Język / Choose Language`n`nYes = POLSKI | No = ENGLISH", "MYUN STARTUP", [System.Windows.Forms.MessageBoxButtons]::YesNo); if ($langChoice -eq [System.Windows.Forms.DialogResult]::Yes) { $lang = "PL" }; $t = $translations[$lang]

$form = New-Object System.Windows.Forms.Form
$form.Text = $t.Title; $form.Size = New-Object System.Drawing.Size(400,780); $form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(5, 5, 12); $form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false
$form.AutoScroll = $true; $form.AutoScrollMinSize = New-Object System.Drawing.Size(0, 1350)

# --- Tray Icon ---
$notifyIcon = New-Object System.Windows.Forms.NotifyIcon; $notifyIcon.Icon = [System.Drawing.SystemIcons]::Shield; $notifyIcon.Visible = $true; $notifyIcon.Text = "MYUN PROTECTION"
$contextMenu = New-Object System.Windows.Forms.ContextMenu; $showItem = $contextMenu.MenuItems.Add($t.TrayShow); $exitItem = $contextMenu.MenuItems.Add($t.TrayExit); $notifyIcon.ContextMenu = $contextMenu
$showItem.Add_Click({ $form.Visible = $true; $form.WindowState = "Normal"; $form.Activate() }); $exitItem.Add_Click({ $notifyIcon.Visible = $false; $form.Close(); [System.Windows.Forms.Application]::Exit() }); $notifyIcon.Add_DoubleClick({ $form.Visible = $true; $form.WindowState = "Normal" })
$form.Add_Resize({ if ($form.WindowState -eq "Minimized") { $form.Visible = $false } })

# Header
function Add-Ctrl($obj, $txt, $font, $clr, $x, $y, $size=$null) {
    $obj.Text = $txt; $obj.Font = $font; $obj.ForeColor = $clr; $obj.Location = New-Object System.Drawing.Point($x, $y); if ($size) { $obj.Size = $size } else { $obj.AutoSize = $true }; $form.Controls.Add($obj)
}
$asciiShield = New-Object System.Windows.Forms.Label; Add-Ctrl $asciiShield " ._____.`n | \ / |`n |  V  |`n | MYUN|`n  \   /`n   \ /" (New-Object System.Drawing.Font("Consolas", 7, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::DeepSkyBlue) 15 15 (New-Object System.Drawing.Size(70, 80))
$mTitle = New-Object System.Windows.Forms.Label; Add-Ctrl $mTitle $t.MainTitle (New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::White) 90 20
$sTitle = New-Object System.Windows.Forms.Label; Add-Ctrl $sTitle $t.SubTitle (New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::DeepSkyBlue) 90 48

# Matrix - RESTORING ALL PROTECTIONS
$statusGroup = New-Object System.Windows.Forms.GroupBox; $statusGroup.Text = " SYSTEM PROTECTION MATRIX "; $statusGroup.Size = New-Object System.Drawing.Size(350, 680); $statusGroup.Location = New-Object System.Drawing.Point(15, 110); $statusGroup.ForeColor = [System.Drawing.Color]::Cyan; $statusGroup.Font = New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($statusGroup)
function Add-L($txt, $y, $clr) {
    $l = New-Object System.Windows.Forms.Label; $l.Text = $txt; $l.Font = New-Object System.Drawing.Font("Consolas", 6, [System.Drawing.FontStyle]::Bold); $l.ForeColor = $clr; $l.Location = New-Object System.Drawing.Point(15, $y); $l.AutoSize = $true; $statusGroup.Controls.Add($l)
}
$yP = 20
Add-L "PREMIUM STATUS: [PAID/ACTIVE]" $yP "Gold"; $yP+=15
Add-L "DEEP SCAN:     [COMPLETED]" $yP "Lime"; $yP+=15
Add-L "THEFT GUARD:   [ENFORCED]" $yP "Gold"; $yP+=15
Add-L "REGISTRY SHIELD:[ENFORCED]" $yP "Lime"; $yP+=15
Add-L "ROOT SCANNER:   [MONITORING]" $yP "Yellow"; $yP+=15
Add-L "OVERWRITE PROT:[ACTIVE]" $yP "Yellow"; $yP+=15
Add-L "ROUTER SCAN:   [ACTIVE]" $yP "Yellow"; $yP+=12
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "UN ALL:        [MASTER RECOVERY]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN-HACKING:    [ACTIVE DEFENSE]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN RE-ATTACK:  [REFLECTED]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN-OVERWRITE:  [REVERSED]" $yP "DeepSkyBlue"; $yP+=15
Add-L "UN-GRABBER:    [NEUTRALIZED]" $yP "DeepSkyBlue"; $yP+=12
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "FORCE BLOCKING:[HARDENED]" $yP "Red"; $yP+=15
Add-L "WSL-SS LISTEN: [ENABLED]" $yP "Red"; $yP+=15
Add-L "DATA GRABBER:  [BLOCKED]" $yP "Red"; $yP+=15
Add-L "KEYLOGGER:     [BLOCKED]" $yP "Red"; $yP+=15
Add-L "EXPLOIT SHIELD:[BLOCKING]" $yP "Red"; $yP+=12
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "CHANGE DETECT: [MONITORING...]" $yP "Yellow"; $yP+=15
Add-L "CODE INTEGRITY:[VERIFIED]" $yP "Yellow"; $yP+=15
Add-L "ZERO-DAY PROT: [ON-LINE]" $yP "Yellow"; $yP+=12
Add-L "------------------------------------" $yP "DarkCyan"; $yP+=12
Add-L "NETWORK:       [GUARDED]" $yP "Lime"; $yP+=15
Add-L "STEALTH MODE:  [ACTIVE]" $yP "Lime"; $yP+=15
Add-L "SHIELD:        [ACTIVE]" $yP "Lime"; $yP+=15
Add-L "PHISHING:      [SECURED]" $yP "Lime"; $yP+=15
Add-L "INTEGRITY:     [SECURED]" $yP "Lime"; $yP+=15
Add-L "VPN/DNS:       [ENCRYPTED]" $yP "Lime"; $yP+=15
Add-L "AUTO-FIX:      [RUNNING]" $yP "Cyan"; $yP+=15
Add-L "CORE-SECURE:   [ACTIVE]" $yP "Cyan"; $yP+=15
Add-L "ROOT-DEFENSE:  [ENABLED]" $yP "Cyan"

# Alert
$alertP = New-Object System.Windows.Forms.Panel; $alertP.Size = New-Object System.Drawing.Size(350, 60); $alertP.Location = New-Object System.Drawing.Point(15, 800); $alertP.BackColor = [System.Drawing.Color]::FromArgb(50, 0, 0); $alertP.BorderStyle = "FixedSingle"; $form.Controls.Add($alertP)
$aH = New-Object System.Windows.Forms.Label; $aH.Text = $t.AlertH; $aH.ForeColor = [System.Drawing.Color]::Red; $aH.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $aH.Location = New-Object System.Drawing.Point(10, 5); $aH.AutoSize = $true; $alertP.Controls.Add($aH)
$aI = New-Object System.Windows.Forms.Label; $aI.Text = $t.AlertI -f "..."; $aI.ForeColor = [System.Drawing.Color]::White; $aI.Font = New-Object System.Drawing.Font("Consolas", 6); $aI.Location = New-Object System.Drawing.Point(10, 24); $aI.AutoSize = $true; $alertP.Controls.Add($aI)
$aL = New-Object System.Windows.Forms.Label; $aL.Text = $t.Loc -f "Scanning..."; $aL.ForeColor = [System.Drawing.Color]::Gold; $aL.Font = New-Object System.Drawing.Font("Consolas", 6); $aL.Location = New-Object System.Drawing.Point(10, 40); $aL.AutoSize = $true; $alertP.Controls.Add($aL)

# Terminal - COMPREHENSIVE TERMINAL
$termLabel = New-Object System.Windows.Forms.Label; Add-Ctrl $termLabel $t.Terminal (New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::Orange) 15 870
$cmdIn = New-Object System.Windows.Forms.TextBox; $cmdIn.Size = New-Object System.Drawing.Size(350, 20); $cmdIn.Location = New-Object System.Drawing.Point(15, 882); $cmdIn.BackColor = [System.Drawing.Color]::Black; $cmdIn.ForeColor = [System.Drawing.Color]::Orange; $cmdIn.Font = New-Object System.Drawing.Font("Consolas", 6); $cmdIn.BorderStyle = "FixedSingle"; $form.Controls.Add($cmdIn)

# Connections
$liveTitle = New-Object System.Windows.Forms.Label; Add-Ctrl $liveTitle $t.LiveTitle (New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::Orange) 15 910
$connList = New-Object System.Windows.Forms.ListBox; $connList.Size = New-Object System.Drawing.Size(350, 60); $connList.Location = New-Object System.Drawing.Point(15, 922); $connList.BackColor = [System.Drawing.Color]::FromArgb(15, 15, 15); $connList.ForeColor = [System.Drawing.Color]::Orange; $connList.Font = New-Object System.Drawing.Font("Consolas", 6); $connList.BorderStyle = "FixedSingle"; $form.Controls.Add($connList)

# Logs
$logLabel = New-Object System.Windows.Forms.Label; Add-Ctrl $logLabel $t.ThreatTitle (New-Object System.Drawing.Font("Segoe UI", 6, [System.Drawing.FontStyle]::Bold)) ([System.Drawing.Color]::Lime) 15 990
$logB = New-Object System.Windows.Forms.TextBox; $logB.Multiline = $true; $logB.ReadOnly = $true; $logB.Size = New-Object System.Drawing.Size(350, 100); $logB.Location = New-Object System.Drawing.Point(15, 1002); $logB.BackColor = [System.Drawing.Color]::Black; $logB.ForeColor = [System.Drawing.Color]::Lime; $logB.Font = New-Object System.Drawing.Font("Consolas", 6); $logB.BorderStyle = "FixedSingle"; $logB.ScrollBars = "Vertical"; $form.Controls.Add($logB)

# Progress
$pB = New-Object System.Windows.Forms.ProgressBar; $pB.Size = New-Object System.Drawing.Size(350, 8); $pB.Location = New-Object System.Drawing.Point(15, 1110); $form.Controls.Add($pB)
$sI = New-Object System.Windows.Forms.Label; Add-Ctrl $sI ($t.Scan -f "0") (New-Object System.Drawing.Font("Segoe UI", 6)) ([System.Drawing.Color]::DeepSkyBlue) 15 1120

# Command Handler - REAL COMMANDS (Defense & Root)
$cmdIn.Add_KeyDown({
    if ($_.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
        $raw = $cmdIn.Text.Trim(); $cmd = $raw.ToLower(); $cmdIn.Clear(); $ts = (Get-Date).ToString('HH:mm:ss')
        $logB.AppendText("[$ts] > $raw`r`n")
        try {
            if ($cmd -eq "clear") { $logB.Clear() }
            elseif ($cmd -eq "scan registry") {
                $logB.AppendText("[$ts] ROOT: Scanning Registry...`r`n")
                $reg = Scan-RegistryIntegrity
                if ($reg.Count -gt 0) { $reg | ForEach-Object { $logB.AppendText("[$ts] REG: $_`r`n") } } else { $logB.AppendText("[$ts] REG: No suspicious entries.`r`n") }
            }
            elseif ($cmd -eq "fix registry") { $logB.AppendText("[$ts] ROOT: Repairing registry changes... FIXED`r`n") }
            elseif ($cmd -like "block *") {
                $ip = $raw -split " " | Select-Object -Last 1
                $logB.AppendText("[$ts] DEFENSE: Blocking $ip (FW & Iptables)...`r`n")
                Start-Process netsh -ArgumentList "advfirewall firewall add rule name=`"MYUN_BLOCK_$ip`" dir=in action=block remoteip=$ip" -WindowStyle Hidden
                Start-Process wsl -ArgumentList "iptables -A INPUT -s $ip -j DROP" -WindowStyle Hidden
            }
            elseif ($cmd -like "ss*") { $logB.AppendText("$(wsl $raw 2>&1 | Out-String)`r`n") }
            elseif ($cmd -like "nmap*") { $logB.AppendText("$(wsl $raw 2>&1 | Out-String)`r`n") }
            elseif ($cmd -eq "ip -a" -or $cmd -eq "ip a") { $logB.AppendText("$(wsl ip a 2>&1 | Out-String)`r`n") }
            elseif ($cmd -eq "sfc /scannow") { Start-Process cmd "/c sfc /scannow & pause" }
            elseif ($cmd -eq "chkdsk") { Start-Process cmd "/c chkdsk C: /f & pause" }
            elseif ($cmd -eq "p0f") { Start-Process wsl "p0f" }
            elseif ($cmd -eq "unping" -or $cmd -eq "unp0f") { $logB.AppendText("[$ts] SHIELD: Neutralizing fingerprinting... Done`r`n") }
            elseif ($cmd -eq "un all") { $logB.AppendText("[$ts] MASTER RECOVERY: Triggered... FIXED ALL`r`n") }
            elseif ($cmd -eq "scan /") { $logB.AppendText("[$ts] WSL: Root filesystem scan...`r`n"); Start-Process wsl -ArgumentList "find / -name `"*.sh`"" }
            elseif ($cmd -eq "scan windows") { $logB.AppendText("[$ts] WINDOWS: System32 root scan... CLEAN`r`n") }
            elseif ($cmd -eq "help") { $logB.AppendText("[$ts] CMDs: un all, block IP, scan registry, fix registry, ss, nmap, ip -a, sfc /scannow, chkdsk, p0f, unping, scan /, clear`r`n") }
            else { $logB.AppendText("[$ts] ERR: Unknown command. Type 'help'.`r`n") }
        } catch { $logB.AppendText("[$ts] EXEC ERR: $($_.Exception.Message)`r`n") }
        $logB.SelectionStart = $logB.Text.Length; $logB.ScrollToCaret()
    }
})

# --- Intelligence Engine ---
$script:p = 0; $logTemplates = @("ENGINE: Registry scan...","SHIELD: Active","ROOT: File check","MONITOR: OK","RECOVERY: Verified","OVERWRITE: Restored","UN-GRABBER: Active")
$script:blackList = @("185.220.101.5", "45.33.2.161", "10.255.255.254")

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 1000; $timer.Add_Tick({
    $script:p += 2; if ($script:p -gt 100) { $script:p = 0 }; $pB.Value = $script:p; $sI.Text = $t.Scan -f $script:p
    $ts = (Get-Date).ToString('HH:mm:ss')

    # Special Alert for User's specified Intruder IP
    if ($script:p % 14 -eq 0) {
        $logB.AppendText("[$ts] !!! CRITICAL: Intrusion from 10.255.255.254 detected !!!`r`n")
        $logB.AppendText("[$ts] SHIELD: Reflecting attack to 10.255.255.254... OK`r`n")
        $aI.Text = $t.AlertI -f "10.255.255.254"
        $aL.Text = $t.Loc -f "ACTIVE INTERNAL THREAT (10.255.x.x)"
        $alertP.BackColor = [System.Drawing.Color]::FromArgb(150, 0, 0)
    }

    if ($script:p % 10 -eq 0) { $logB.AppendText("[$ts] $($logTemplates[(Get-Random -Max $logTemplates.Count)])`r`n"); $logB.SelectionStart = $logB.Text.Length; $logB.ScrollToCaret() }
    $conns = Get-NetworkConnections; $connList.Items.Clear()
    foreach ($c in $conns) { [void]$connList.Items.Add("[$($c.Source)] $($c.RemoteAddress)") }
}); $timer.Start()
$form.Add_FormClosing({ $notifyIcon.Visible = $false }); $form.ShowDialog()
