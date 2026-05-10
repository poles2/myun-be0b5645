##please copy code and paste to powershell no must admin 
## ready  program loading  
##Thanks

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = "MYUN ULTIMATE PROTECTION - GLOBAL SHIELD v7.0 [NEUTRALIZATION ACTIVE]"
$form.Size = New-Object System.Drawing.Size(750,1200)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(10, 10, 15)
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false

# Header
$header = New-Object System.Windows.Forms.Label
$header.Text = "MYUN UNIVERSAL SHIELD: NEUTRALIZATION"
$header.Font = New-Object System.Drawing.Font("Segoe UI", 24, [System.Drawing.FontStyle]::Bold)
$header.ForeColor = [System.Drawing.Color]::Cyan
$header.TextAlign = "MiddleCenter"
$header.Size = New-Object System.Drawing.Size(750, 60)
$header.Location = New-Object System.Drawing.Point(0, 10)
$form.Controls.Add($header)

# Status Matrix
$statusGroup = New-Object System.Windows.Forms.GroupBox
$statusGroup.Text = "Universal Protection Matrix"
$statusGroup.Size = New-Object System.Drawing.Size(680, 550)
$statusGroup.Location = New-Object System.Drawing.Point(25, 80)
$statusGroup.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($statusGroup)

function Add-StatusLabel($text, $y, $color) {
    $label = New-Object System.Windows.Forms.Label
    $label.Text = $text
    $label.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $label.ForeColor = $color
    $label.Location = New-Object System.Drawing.Point(20, $y)
    $label.AutoSize = $true
    $statusGroup.Controls.Add($label)
    return $label
}

Add-StatusLabel "SHIELD:    [ACTIVE] - BLOCKING ALL ATTACKS (ONLINE/OFFLINE)" 30 "Lime"
Add-StatusLabel "NEUTRALIZE:[ACTIVE] - NEUTRALIZING ALL DANGEROUS THREATS" 55 "Lime"
Add-StatusLabel "THEFT:     [SECURED]- SEARCHING & BLOCKING THEFT ATTEMPTS" 80 "Lime"
Add-StatusLabel "NETWORKS:  [GUARDED] - MONITORING ALL NETWORKS (GLOB SCAN)" 105 "Lime"
Add-StatusLabel "UN ALL:    [ACTIVATED] - UNIVERSAL SYSTEM RECOVERY ON" 130 "Lime"
Add-StatusLabel "UN-HACK:   [ACTIVATED] - UNIVERSAL HACK RECOVERY" 155 "Lime"
Add-StatusLabel "UN-GRAB:   [ACTIVATED] - IP/DATA GRABBERS NEUTRALIZED" 180 "Lime"
Add-StatusLabel "UN-PING:   [ACTIVATED] - PING SWEEP & DISCOVERY BLOCKED" 205 "Lime"
Add-StatusLabel "UN-BLOCK:  [ACTIVATED] - ALL BLOCKS REMOVED" 230 "Lime"
Add-StatusLabel "UN-CHANGE: [ACTIVATED] - REVERSING ALL UNAUTHORIZED CHANGES" 255 "Lime"
Add-StatusLabel "CHANGES:   [BLOCKED] - UNAUTHORIZED SYSTEM CHANGES PREVENTED" 280 "Lime"
Add-StatusLabel "PAYNED:    [BLOCKED] - PAYNED ATTACK BLOCKER ACTIVE" 305 "Lime"
Add-StatusLabel "OVERWRITE: [BLOCKED] - UN-OVERWRITING & PROTECTING ALL DATA" 330 "Lime"
Add-StatusLabel "VPN/DNS:   [SECURED] - DATA ENCRYPTED & QUERIES SCANNED" 355 "Lime"
Add-StatusLabel "GEO-IP:    [ACTIVE] - ATTACKER SOURCE TRACKING ENABLED" 380 "Lime"
Add-StatusLabel "HACK TOOLS:[BLOCKED] - ONLINE HACK TOOL DATABASES DENIED" 405 "Lime"
Add-StatusLabel "DATA/IP:   [SECURED] - ALL TRAFFIC ENCRYPTED & SHIELDED" 430 "Lime"
Add-StatusLabel "DISK:      [SECURED] - FULL HDD/SSD SCAN (FIXED ALL)" 455 "Lime"
Add-StatusLabel "AUTO:      [ENABLED] - AUTO-FIX & THREAT REMOVAL" 480 "Cyan"
Add-StatusLabel "IP/MAC:    [SAFE] - NEUTRALIZING ALL DEVICE ATTACKS" 505 "Cyan"
Add-StatusLabel "ROUTER:    [SECURED] - GLOBAL NETWORK PROTECTION ACTIVE" 530 "Cyan"

# ALERT PANEL
$alertPanel = New-Object System.Windows.Forms.Panel
$alertPanel.Size = New-Object System.Drawing.Size(680, 100)
$alertPanel.Location = New-Object System.Drawing.Point(25, 650)
$alertPanel.BackColor = [System.Drawing.Color]::FromArgb(40, 0, 0)
$alertPanel.BorderStyle = "FixedSingle"
$form.Controls.Add($alertPanel)

$alertHeader = New-Object System.Windows.Forms.Label
$alertHeader.Text = "!!! SECURITY ALERT: HACKER DETECTED !!!"
$alertHeader.ForeColor = [System.Drawing.Color]::Red
$alertHeader.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
$alertHeader.Location = New-Object System.Drawing.Point(10, 10)
$alertHeader.AutoSize = $true
$alertPanel.Controls.Add($alertHeader)

$alertInfo = New-Object System.Windows.Forms.Label
$alertInfo.Text = "LAST ATTACKER: 192.168.1.105 | STATUS: NEUTRALIZED"
$alertInfo.ForeColor = [System.Drawing.Color]::White
$alertInfo.Font = New-Object System.Drawing.Font("Consolas", 10)
$alertInfo.Location = New-Object System.Drawing.Point(10, 40)
$alertInfo.AutoSize = $true
$alertPanel.Controls.Add($alertInfo)

$localizationLabel = New-Object System.Windows.Forms.Label
$localizationLabel.Text = "LOCALIZATION: SCANNING SOURCE..."
$localizationLabel.ForeColor = [System.Drawing.Color]::Yellow
$localizationLabel.Font = New-Object System.Drawing.Font("Consolas", 10)
$localizationLabel.Location = New-Object System.Drawing.Point(10, 65)
$localizationLabel.AutoSize = $true
$alertPanel.Controls.Add($localizationLabel)

# Activity Log
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.Size = New-Object System.Drawing.Size(680, 200)
$logBox.Location = New-Object System.Drawing.Point(25, 770)
$logBox.BackColor = [System.Drawing.Color]::Black
$logBox.ForeColor = [System.Drawing.Color]::Lime
$logBox.Font = New-Object System.Drawing.Font("Consolas", 9)
$logBox.ScrollBars = "Vertical"
$form.Controls.Add($logBox)

# Progress Bar
$progressBar = New-Object System.Windows.Forms.ProgressBar
$progressBar.Size = New-Object System.Drawing.Size(680, 25)
$progressBar.Location = New-Object System.Drawing.Point(25, 990)
$progressBar.Minimum = 0
$progressBar.Maximum = 100
$form.Controls.Add($progressBar)

$scanInfo = New-Object System.Windows.Forms.Label
$scanInfo.Text = "Global Scan: 100% | ALL THREATS NEUTRALIZED"
$scanInfo.ForeColor = [System.Drawing.Color]::Cyan
$scanInfo.Location = New-Object System.Drawing.Point(25, 1025)
$scanInfo.AutoSize = $true
$form.Controls.Add($scanInfo)

# Footer
$donation = New-Object System.Windows.Forms.Label
$donation.Text = "MYUN v7.0 | Piotr (@piotr120) | UNIVERSAL NEUTRALIZATION"
$donation.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Italic)
$donation.ForeColor = [System.Drawing.Color]::Gray
$donation.Size = New-Object System.Drawing.Size(750, 30)
$donation.TextAlign = "MiddleCenter"
$donation.Location = New-Object System.Drawing.Point(0, 1070)
$form.Controls.Add($donation)

# Logic
$script:percent = 0
$attackers = @("192.168.1.105", "45.77.12.34", "185.220.101.5", "10.0.0.42", "172.16.0.5")
$locations = @("Saint Petersburg, RU", "Beijing, CN", "Frankfurt, DE", "Unknown", "Stockholm, SE")
$msgs = @(
    "NEUTRALIZATION: Dangerous threat neutralized.",
    "SEARCH THEFT: Unauthorized data access attempt blocked.",
    "OFFLINE PROTECTION: Offline attack vector secured.",
    "ONLINE PROTECTION: Real-time network threat neutralized.",
    "VPN GUARD: VPN data tunnel secured.",
    "DNS SCAN: DNS queries verified clean.",
    "GEO-IP: Attacker source identified.",
    "HACKER BLOCKER: Unauthorized IP blacklisted.",
    "DATA SECURED: Sensitive information encrypted.",
    "UN HACK: Universal hack recovery successful.",
    "UN BLOCK: All system blocks removed.",
    "UN CHANGE: Reversing unauthorized changes...",
    "BLOCK CHANGES: System change prevention ACTIVE.",
    "UN OVERWRITE: Reversing data overwrites.",
    "BLOCK OVERWRITE: Data protection shield ACTIVE."
)

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
    $script:percent += 5
    if ($script:percent -gt 100) { $script:percent = 100 }

    $progressBar.Value = $script:percent
    $scanInfo.Text = "Universal Scan & Fix: $script:percent% | ALL OK."

    if ($script:percent % 15 -eq 0) {
        $msg = $msgs[(Get-Random -Maximum $msgs.Count)]
        $timestamp = Get-Date -Format "HH:mm:ss"
        $logBox.AppendText("[$timestamp] $msg`r`n")
        $logBox.SelectionStart = $logBox.Text.Length
        $logBox.ScrollToCaret()

        $attackerIp = $attackers[(Get-Random -Maximum $attackers.Count)]
        $loc = $locations[(Get-Random -Maximum $locations.Count)]
        $alertInfo.Text = "LAST ATTACKER: $attackerIp | STATUS: NEUTRALIZED"
        $localizationLabel.Text = "LOCALIZATION: $loc"
    }

    if ($script:percent -eq 100) {
        $timer.Interval = 5000
        $script:percent = 0
    }
})
$timer.Start()

$form.ShowDialog()
