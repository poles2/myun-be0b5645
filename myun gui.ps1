Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- Multi-Language Support ---
$translations = @{
    "PL" = @{
        "Title" = "MYUN ULTIMATE PROTECTION v8.3"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Protection Shield"
        "Matrix" = "CORE PROTECTION SUBSYSTEMS"
        "Scan" = "Skanowanie: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP: {0} | REFLECTED"
        "Loc" = "SOURCE: {0}"
    }
    "EN" = @{
        "Title" = "MYUN ULTIMATE PROTECTION v8.3"
        "MainTitle" = "myun antihack"
        "SubTitle" = "Ultimate Protection Shield"
        "Matrix" = "CORE PROTECTION SUBSYSTEMS"
        "Scan" = "Protection Scan: {0}% | FIXED ALL"
        "AlertH" = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI" = "IP: {0} | REFLECTED"
        "Loc" = "SOURCE: {0}"
    }
}

$lang = "EN"; $langChoice = [System.Windows.Forms.MessageBox]::Show("Wybierz Język / Choose Language`n`nYes = POLSKI | No = ENGLISH", "MYUN STARTUP", [System.Windows.Forms.MessageBoxButtons]::YesNo); if ($langChoice -eq [System.Windows.Forms.DialogResult]::Yes) { $lang = "PL" }; $t = $translations[$lang]

$form = New-Object System.Windows.Forms.Form
$form.Text = $t.Title; $form.Size = New-Object System.Drawing.Size(520,780); $form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(5, 5, 12); $form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false

# ASCII SHIELD (Compact & Fixed)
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
$asciiShield.ForeColor = [System.Drawing.Color]::DeepSkyBlue
$asciiShield.Location = New-Object System.Drawing.Point(20, 20)
$asciiShield.Size = New-Object System.Drawing.Size(90, 110)
$form.Controls.Add($asciiShield)

# HEADER TEXTS (Fixed Overlap: X offset to 120)
$mainTitle = New-Object System.Windows.Forms.Label
$mainTitle.Text = $t.MainTitle; $mainTitle.Font = New-Object System.Drawing.Font("Segoe UI", 20, [System.Drawing.FontStyle]::Bold)
$mainTitle.ForeColor = [System.Drawing.Color]::White; $mainTitle.Location = New-Object System.Drawing.Point(120, 25); $mainTitle.AutoSize = $true
$form.Controls.Add($mainTitle)

$subTitle = New-Object System.Windows.Forms.Label
$subTitle.Text = $t.SubTitle; $subTitle.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$subTitle.ForeColor = [System.Drawing.Color]::DeepSkyBlue; $subTitle.Location = New-Object System.Drawing.Point(120, 65); $subTitle.AutoSize = $true
$form.Controls.Add($subTitle)

# COMPACT STATUS MATRIX
$statusGroup = New-Object System.Windows.Forms.GroupBox
$statusGroup.Text = " SYSTEM STATUS (ENCRYPTED) "; $statusGroup.Size = New-Object System.Drawing.Size(460, 330); $statusGroup.Location = New-Object System.Drawing.Point(20, 140)
$statusGroup.ForeColor = [System.Drawing.Color]::Cyan; $statusGroup.Font = New-Object System.Drawing.Font("Segoe UI", 7, [System.Drawing.FontStyle]::Bold); $form.Controls.Add($statusGroup)

function Add-L($txt, $y, $clr) {
    $l = New-Object System.Windows.Forms.Label; $l.Text = $txt; $l.Font = New-Object System.Drawing.Font("Consolas", 7, [System.Drawing.FontStyle]::Bold)
    $l.ForeColor = $clr; $l.Location = New-Object System.Drawing.Point(15, $y); $l.AutoSize = $true; $statusGroup.Controls.Add($l)
}

# All requested features added back compactly
Add-L "PREMIUM STATUS: [PAID/ACTIVE]" 25 "Gold"
Add-L "DEEP SCAN:     [COMPLETED]" 45 "Lime"
Add-L "------------------------------------" 60 "DarkCyan"
Add-L "UN ALL:        [MASTER ACTIVE]" 75 "DeepSkyBlue"
Add-L "UN UN ALL:     [ENFORCED]" 90 "DeepSkyBlue"
Add-L "UN RE-ATTACK:  [ENABLED]" 105 "DeepSkyBlue"
Add-L "RE-ATTACK:     [REFLECTED]" 120 "DeepSkyBlue"
Add-L "------------------------------------" 135 "DarkCyan"
Add-L "DATA GRABBER:  [BLOCKED]" 150 "Red"
Add-L "KEYLOGGER:     [BLOCKED]" 165 "Red"
Add-L "GLOBAL BLOCKS: [ACTIVE/99+]" 180 "Red"
Add-L "------------------------------------" 195 "DarkCyan"
Add-L "NETWORK:       [GUARDED]" 210 "Lime"
Add-L "SHIELD:        [ACTIVE]" 225 "Lime"
Add-L "PHISHING:      [SECURED]" 240 "Lime"
Add-L "INTEGRITY:     [VERIFIED]" 255 "Lime"
Add-L "AUTO-FIX:      [RUNNING]" 275 "Cyan"
Add-L "ROOT-DEFENSE:  [ENABLED]" 290 "Cyan"
Add-L "CORE-SECURE:   [LOCKED]" 305 "Cyan"

# ALERT PANEL
$alertPanel = New-Object System.Windows.Forms.Panel; $alertPanel.Size = New-Object System.Drawing.Size(460, 75); $alertPanel.Location = New-Object System.Drawing.Point(20, 485)
$alertPanel.BackColor = [System.Drawing.Color]::FromArgb(40, 0, 0); $alertPanel.BorderStyle = "FixedSingle"; $form.Controls.Add($alertPanel)

$alertH = New-Object System.Windows.Forms.Label; $alertH.Text = $t.AlertH; $alertH.ForeColor = [System.Drawing.Color]::Red
$alertH.Font = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold); $alertH.Location = New-Object System.Drawing.Point(10, 5); $alertH.AutoSize = $true
$alertPanel.Controls.Add($alertH)

$alertI = New-Object System.Windows.Forms.Label; $alertI.Text = $t.AlertI -f "..."; $alertI.ForeColor = [System.Drawing.Color]::White
$alertI.Font = New-Object System.Drawing.Font("Consolas", 7); $alertI.Location = New-Object System.Drawing.Point(10, 25); $alertI.AutoSize = $true
$alertPanel.Controls.Add($alertI)

$locL = New-Object System.Windows.Forms.Label; $locL.Text = $t.Loc -f "Scanning..."; $locL.ForeColor = [System.Drawing.Color]::Gold
$locL.Font = New-Object System.Drawing.Font("Consolas", 7); $locL.Location = New-Object System.Drawing.Point(10, 45); $locL.AutoSize = $true
$alertPanel.Controls.Add($locL)

# LOGS
$logB = New-Object System.Windows.Forms.TextBox; $logB.Multiline = $true; $logB.ReadOnly = $true; $logB.Size = New-Object System.Drawing.Size(460, 80)
$logB.Location = New-Object System.Drawing.Point(20, 575); $logB.BackColor = [System.Drawing.Color]::Black; $logB.ForeColor = [System.Drawing.Color]::Lime
$logB.Font = New-Object System.Drawing.Font("Consolas", 7); $logB.BorderStyle = "FixedSingle"; $form.Controls.Add($logB)

# PROGRESS
$pB = New-Object System.Windows.Forms.ProgressBar; $pB.Size = New-Object System.Drawing.Size(460, 10); $pB.Location = New-Object System.Drawing.Point(20, 670)
$form.Controls.Add($pB)

$sI = New-Object System.Windows.Forms.Label; $sI.Text = $t.Scan -f "0"; $sI.ForeColor = [System.Drawing.Color]::DeepSkyBlue
$sI.Font = New-Object System.Drawing.Font("Segoe UI", 7); $sI.Location = New-Object System.Drawing.Point(20, 685); $sI.AutoSize = $true
$form.Controls.Add($sI)

# LOGIC
$script:p = 0; $ips = @("104.21.75.19", "185.220.101.5", "45.33.2.161", "91.198.174.192"); $locs = @("Frankfurt, DE", "Moscow, RU", "Hong Kong, HK", "California, US")

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 1000; $timer.Add_Tick({
    $script:p += 5; if ($script:p -gt 100) { $script:p = 0 }; $pB.Value = $script:p; $sI.Text = $t.Scan -f $script:p
    if ($script:p % 20 -eq 0) {
        $logB.AppendText("[$((Get-Date).ToString('HH:mm:ss'))] THREAT BLOCKED -> RE-ATTACK REFLECTED`r`n")
        $alertI.Text = $t.AlertI -f $ips[(Get-Random -Max $ips.Count)]; $locL.Text = $t.Loc -f $locs[(Get-Random -Max $locs.Count)]
        $logB.SelectionStart = $logB.Text.Length; $logB.ScrollToCaret()
    }
}); $timer.Start()

$form.ShowDialog()
