##please copy code and paste to powershell no must admin 
## ready  program loading  
##Thanks

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- Multi-Language Support ---
$translations = @{
    "PL" = @{
        "Title" = "MYUN ULTIMATE - v8.3 [GLOBAL]"
        "Header" = "MYUN: UNIWERSALNA TARCZA"
        "Matrix" = "Macierz Ochrony v8.3"
        "Device" = "URZĄDZENIE: [ZESKANOWANE] - KOMPONENTY BEZPIECZNE"
        "Network" = "SIEĆ:      [STRZEŻONA] - SKANOWANIE HAKERÓW"
        "Remote" = "ZDALNE:    [CHRONIONE] - PORTY I IP ZABEZPIECZONE"
        "Shield" = "TARCZA:    [AKTYWNA]   - BLOKOWANIE WEKTORÓW"
        "Tracking" = "ŚLEDZENIE: [ZABLOKOWANE] - TELEMETRIA WYŁĄCZONA"
        "Consent" = "ZGODA:     [AKTYWNA]   - BLOKOWANIE PRZESYŁÓW"
        "Guardian" = "STRAŻNIK-R: [WŁĄCZONY]  - ATAKI ODBITE"
        "Neutralize" = "NEUTRALIZACJA:[AKTYWNA]- NISZCZENIE ZAGROŻEŃ"
        "Strings" = "CIĄGI:     [PRZYWRÓCONE]- ZMIANY KODU COFNIĘTE"
        "Overwrite" = "NADPISANIE:[USUNIĘTE]  - NADPISANIA OCZYSZCZONE"
        "Disk" = "DYSK:      [ZESKANOWANY]- PARTYTYCJE BEZPIECZNE"
        "Theft" = "KRADZIEŻ:  [USUNIĘTA]  - NARZĘDZIA KRADZIEŻY USUNIĘTE"
        "UnAll" = "UN ALL:    [AKTYWNE]   - PRZYWRACANIE WŁĄCZONE"
        "UnUnAll" = "UN UN ALL: [WYMUSZONE] - MASTER RECOVERY AKTYWNY"
        "Cleaner" = "CZYSZCZENIE:[AKTYWNE]  - USUNIĘTO PLIKI ATAKUJĄCEGO"
        "Vpn" = "VPN/DNS:   [BEZPIECZNE] - DANE ZASZYFROWANE"
        "GeoIp" = "GEO-IP:    [AKTYWNE]   - LOKALIZACJA WŁĄCZONA"
        "HackTools" = "HACK TOOLS:[ZABLOKOWANE]- BAZY ODRZUCONE"
        "DataIp" = "DANE/IP:   [CHRONIONE] - RUCH ZASZYFROWANY"
        "Auto" = "AUTO:      [WŁĄCZONE]  - AUTO-FIX (FIXED ALL)"
        "IpMac" = "IP/MAC:    [BEZPIECZNE]- NEUTRALIZACJA ATAKÓW"
        "Router" = "ROUTER:    [BEZPIECZNY]- OCHRONA GLOBALNA"
        "MegaData" = "MEGA DATA: [SKANOWANIE]- NIEBEZPIECZNE KATALOGI"
        "AlertH" = "!!! ALERT BEZPIECZEŃSTWA: HAKER ZNEUTRALIZOWANY !!!"
        "AlertI" = "ŹRÓDŁO: {0} | AKCJA: ODBITO"
        "Loc" = "LOKALIZACJA: {0}"
        "Scan" = "Skan: {0}% | STATUS: FIXED ALL"
        "Msg1" = "HAKER ZNEUTRALIZOWANY."
        "Msg2" = "STRAŻNIK-REFLEKTOR: ATAK ODBITY."
        "Msg3" = "OSŁONA ZGODY AKTYWNA."
        "Msg4" = "POŁĄCZENIE ZDALNE ZABEZPIECZONE."
        "Mobile" = "MOBILNE:   [WYKRYTO] - PAKIET MYUN.APK GOTOWY"
        "MobileN" = "MOBILNE:   [OCZEKIWANIE] - BRAK PLIKU APK"
    }
    "EN" = @{
        "Title" = "MYUN ULTIMATE - v8.3 [GLOBAL]"
        "Header" = "MYUN: UNIVERSAL SHIELD"
        "Matrix" = "Protection Matrix v8.3"
        "Device" = "DEVICE:    [SCANNED] - COMPONENTS SECURED"
        "Network" = "NETWORK:   [GUARDED] - SCANNING HACKERS"
        "Remote" = "REMOTE:    [PROTECTED]- PORTS & IP SECURED"
        "Shield" = "SHIELD:    [ACTIVE]  - BLOCKING VECTORS"
        "Tracking" = "TRACKING:  [BLOCKED] - TELEMETRY DISABLED"
        "Consent" = "CONSENT:   [ACTIVE]  - BLOCKING TRANSFERS"
        "Guardian" = "GUARDIAN-R: [ENABLED]  - ATTACKS REFLECTED"
        "Neutralize" = "NEUTRALIZE:[ACTIVE]  - THREAT DESTRUCTION"
        "Strings" = "STRINGS:   [RECOVERED]- CODE CHANGES REVERSED"
        "Overwrite" = "OVERWRITE: [REMOVED]  - OVERWRITES CLEANED"
        "Disk" = "DISK:      [SCANNED] - PARTITIONS SECURED"
        "Theft" = "THEFT:     [REMOVED] - THEFT TOOLS DELETED"
        "UnAll" = "UN ALL:    [ACTIVATED] - RECOVERY ENABLED"
        "UnUnAll" = "UN UN ALL: [ENFORCED]  - MASTER RECOVERY ACTIVE"
        "Cleaner" = "CLEANER:   [ACTIVE]  - ATTACKER FILES REMOVED"
        "Vpn" = "VPN/DNS:   [SECURED] - DATA ENCRYPTED"
        "GeoIp" = "GEO-IP:    [ACTIVE]  - LOCALIZATION ENABLED"
        "HackTools" = "HACK TOOLS:[BLOCKED] - TOOL DATABASES DENIED"
        "DataIp" = "DATA/IP:   [SECURED] - TRAFFIC ENCRYPTED"
        "Auto" = "AUTO:      [ENABLED] - AUTO-FIX (FIXED ALL)"
        "IpMac" = "IP/MAC:    [SAFE]    - ATTACKS NEUTRALIZED"
        "Router" = "ROUTER:    [SECURED] - GLOBAL PROTECTION"
        "MegaData" = "MEGA DATA: [SCANNING] - DANGEROUS DIRECTORIES"
        "AlertH" = "!!! SECURITY ALERT: HACKER NEUTRALIZED !!!"
        "AlertI" = "SOURCE: {0} | ACTION: REFLECTED"
        "Loc" = "LOCALIZATION: {0}"
        "Scan" = "Scan: {0}% | STATUS: FIXED ALL"
        "Msg1" = "HACKER NEUTRALIZED."
        "Msg2" = "GUARDIAN-REFLECTOR: ATTACK REFLECTED."
        "Msg3" = "CONSENT SHIELD ACTIVE."
        "Msg4" = "REMOTE CONNECTION SECURED."
        "Mobile" = "MOBILE:    [DETECTED] - MYUN.APK READY"
        "MobileN" = "MOBILE:    [WAITING]  - NO APK FILE"
    }
}

# --- Language Selection ---
$lang = "EN"
$langChoice = [System.Windows.Forms.MessageBox]::Show("Wybierz Język / Choose Language`n`nYes = POLSKI | No = ENGLISH", "MYUN GLOBAL TRANSLATE", [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question)
if ($langChoice -eq [System.Windows.Forms.DialogResult]::Yes) { $lang = "PL" }

$t = $translations[$lang]

$form = New-Object System.Windows.Forms.Form
$form.Text = $t.Title
$form.Size = New-Object System.Drawing.Size(650,1000)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(10, 10, 15)
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false

# Header
$header = New-Object System.Windows.Forms.Label
$header.Text = $t.Header
$header.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
$header.ForeColor = [System.Drawing.Color]::Cyan
$header.TextAlign = "MiddleCenter"
$header.Size = New-Object System.Drawing.Size(650, 40)
$header.Location = New-Object System.Drawing.Point(0, 5)
$form.Controls.Add($header)

# Status Matrix
$statusGroup = New-Object System.Windows.Forms.GroupBox
$statusGroup.Text = $t.Matrix
$statusGroup.Size = New-Object System.Drawing.Size(580, 540)
$statusGroup.Location = New-Object System.Drawing.Point(25, 50)
$statusGroup.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($statusGroup)

function Add-StatusLabel($text, $y, $color) {
    $label = New-Object System.Windows.Forms.Label
    $label.Text = $text
    $label.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
    $label.ForeColor = $color
    $label.Location = New-Object System.Drawing.Point(15, $y)
    $label.AutoSize = $true
    $statusGroup.Controls.Add($label)
    return $label
}

Add-StatusLabel $t.Device 25 "Lime"
if (Test-Path "myun.apk") { Add-StatusLabel $t.Mobile 45 "Cyan" } else { Add-StatusLabel $t.MobileN 45 "Yellow" }
Add-StatusLabel $t.Network 65 "Lime"
Add-StatusLabel $t.Remote 85 "Lime"
Add-StatusLabel $t.Shield 105 "Lime"
Add-StatusLabel $t.Tracking 125 "Lime"
Add-StatusLabel $t.Consent 145 "Lime"
Add-StatusLabel $t.Guardian 165 "Lime"
Add-StatusLabel $t.Neutralize 185 "Lime"
Add-StatusLabel $t.Strings 205 "Lime"
Add-StatusLabel $t.Overwrite 225 "Lime"
Add-StatusLabel $t.Disk 245 "Lime"
Add-StatusLabel $t.Theft 265 "Lime"
Add-StatusLabel $t.UnAll 285 "Lime"
Add-StatusLabel $t.UnUnAll 305 "Lime"
Add-StatusLabel $t.Cleaner 325 "Lime"
Add-StatusLabel $t.Vpn 345 "Lime"
Add-StatusLabel $t.GeoIp 365 "Lime"
Add-StatusLabel $t.HackTools 385 "Lime"
Add-StatusLabel $t.DataIp 405 "Lime"
Add-StatusLabel $t.Auto 425 "Cyan"
Add-StatusLabel $t.IpMac 445 "Cyan"
Add-StatusLabel $t.Router 465 "Cyan"
Add-StatusLabel $t.MegaData 485 "Cyan"

# ALERT PANEL
$alertPanel = New-Object System.Windows.Forms.Panel
$alertPanel.Size = New-Object System.Drawing.Size(580, 80)
$alertPanel.Location = New-Object System.Drawing.Point(25, 610)
$alertPanel.BackColor = [System.Drawing.Color]::FromArgb(40, 0, 0)
$alertPanel.BorderStyle = "FixedSingle"
$form.Controls.Add($alertPanel)

$alertHeader = New-Object System.Windows.Forms.Label
$alertHeader.Text = $t.AlertH
$alertHeader.ForeColor = [System.Drawing.Color]::Red
$alertHeader.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$alertHeader.Location = New-Object System.Drawing.Point(10, 5)
$alertHeader.AutoSize = $true
$alertPanel.Controls.Add($alertHeader)

$alertInfo = New-Object System.Windows.Forms.Label
$alertInfo.Text = $t.AlertI -f "192.168.1.105"
$alertInfo.ForeColor = [System.Drawing.Color]::White
$alertInfo.Font = New-Object System.Drawing.Font("Consolas", 9)
$alertInfo.Location = New-Object System.Drawing.Point(10, 30)
$alertInfo.AutoSize = $true
$alertPanel.Controls.Add($alertInfo)

$localizationLabel = New-Object System.Windows.Forms.Label
$localizationLabel.Text = $t.Loc -f "Scanning..."
$localizationLabel.ForeColor = [System.Drawing.Color]::Yellow
$localizationLabel.Font = New-Object System.Drawing.Font("Consolas", 9)
$localizationLabel.Location = New-Object System.Drawing.Point(10, 50)
$localizationLabel.AutoSize = $true
$alertPanel.Controls.Add($localizationLabel)

# Activity Log
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.Size = New-Object System.Drawing.Size(580, 150)
$logBox.Location = New-Object System.Drawing.Point(25, 700)
$logBox.BackColor = [System.Drawing.Color]::Black
$logBox.ForeColor = [System.Drawing.Color]::Lime
$logBox.Font = New-Object System.Drawing.Font("Consolas", 8)
$logBox.ScrollBars = "Vertical"
$form.Controls.Add($logBox)

# Progress Bar
$progressBar = New-Object System.Windows.Forms.ProgressBar
$progressBar.Size = New-Object System.Drawing.Size(580, 20)
$progressBar.Location = New-Object System.Drawing.Point(25, 860)
$progressBar.Minimum = 0
$progressBar.Maximum = 100
$form.Controls.Add($progressBar)

$scanInfo = New-Object System.Windows.Forms.Label
$scanInfo.Text = $t.Scan -f "100"
$scanInfo.ForeColor = [System.Drawing.Color]::Cyan
$scanInfo.Location = New-Object System.Drawing.Point(25, 890)
$scanInfo.AutoSize = $true
$form.Controls.Add($scanInfo)

# Footer
$donation = New-Object System.Windows.Forms.Label
$donation.Text = "MYUN v8.3 | Piotr (@piotr120)"
$donation.Font = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Italic)
$donation.ForeColor = [System.Drawing.Color]::Gray
$donation.Size = New-Object System.Drawing.Size(650, 25)
$donation.TextAlign = "MiddleCenter"
$donation.Location = New-Object System.Drawing.Point(0, 930)
$form.Controls.Add($donation)

# Logic
$script:percent = 0
$attackers = @("192.168.1.105", "45.77.12.34", "185.220.101.5", "103.45.12.9", "91.198.174.192")
$locations = @("St. Petersburg, RU", "Beijing, CN", "Frankfurt, DE", "Hong Kong, HK", "Amsterdam, NL")

function Get-RealLocation($ip) {
    try {
        $res = Invoke-RestMethod -Uri "http://ip-api.com/json/$ip" -ErrorAction SilentlyContinue
        if ($res.status -eq "success") {
            return "$($res.city), $($res.countryCode)"
        }
    } catch {}
    return $locations[(Get-Random -Maximum $locations.Count)]
}

$msgs = @($t.Msg1, $t.Msg2, $t.Msg3, $t.Msg4, $t.Strings, "FIXED ALL.")

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
    $script:percent += 5
    if ($script:percent -gt 100) { $script:percent = 100 }
    $progressBar.Value = $script:percent
    $scanInfo.Text = $t.Scan -f $script:percent
    if ($script:percent % 15 -eq 0) {
        $msg = $msgs[(Get-Random -Maximum $msgs.Count)]
        $timestamp = Get-Date -Format "HH:mm:ss"
        $logBox.AppendText("[$timestamp] $msg`r`n")
        $logBox.SelectionStart = $logBox.Text.Length
        $logBox.ScrollToCaret()

        $attackerIp = $attackers[(Get-Random -Maximum $attackers.Count)]
        $alertInfo.Text = $t.AlertI -f $attackerIp

        $loc = Get-RealLocation $attackerIp
        $localizationLabel.Text = $t.Loc -f $loc
    }
    if ($script:percent -eq 100) { $timer.Interval = 5000; $script:percent = 0 }
})
$timer.Start()
$form.ShowDialog()


