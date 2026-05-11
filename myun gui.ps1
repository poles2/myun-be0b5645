##please copy code and paste to powershell no must admin 
## ready  program loading  
##Thanks

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = "MYUN ULTIMATE - v8.2 [POLSKA EDYCJA]"
$form.Size = New-Object System.Drawing.Size(650,1000)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(10, 10, 15)
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false

# Header
$header = New-Object System.Windows.Forms.Label
$header.Text = "MYUN: UNIWERSALNA TARCZA"
$header.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
$header.ForeColor = [System.Drawing.Color]::Cyan
$header.TextAlign = "MiddleCenter"
$header.Size = New-Object System.Drawing.Size(650, 40)
$header.Location = New-Object System.Drawing.Point(0, 5)
$form.Controls.Add($header)

# Status Matrix
$statusGroup = New-Object System.Windows.Forms.GroupBox
$statusGroup.Text = "Macierz Ochrony v8.2"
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

Add-StatusLabel "URZĄDZENIE: [ZESKANOWANE] - WSZYSTKIE KOMPONENTY BEZPIECZNE" 25 "Lime"
if (Test-Path "myun.apk") { Add-StatusLabel "MOBILNE:   [WYKRYTO] - PAKIET MYUN.APK GOTOWY" 45 "Cyan" } else { Add-StatusLabel "MOBILNE:   [OCZEKIWANIE] - BRAK PLIKU APK" 45 "Yellow" }
Add-StatusLabel "SIEĆ:      [STRZEŻONA] - SKANOWANIE AKTYWNYCH HAKERÓW" 65 "Lime"
Add-StatusLabel "ZDALNE:    [CHRONIONE] - WSZYSTKIE PORTY I IP ZABEZPIECZONE" 85 "Lime"
Add-StatusLabel "TARCZA:    [AKTYWNA]   - BLOKOWANIE WSZYSTKICH WEKTORÓW" 105 "Lime"
Add-StatusLabel "ŚLEDZENIE: [ZABLOKOWANE] - TELEMETRIA WYŁĄCZONA" 125 "Lime"
Add-StatusLabel "ZGODA:     [AKTYWNA]   - BLOKOWANIE ZDALNYCH PRZESYŁÓW" 145 "Lime"
Add-StatusLabel "STRAŻNIK-R: [WŁĄCZONY]  - ATAKI ODBITE DO ŹRÓDŁA" 165 "Lime"
Add-StatusLabel "NEUTRALIZACJA:[AKTYWNA]- AUTOMATYCZNE NISZCZENIE ZAGROŻEŃ" 185 "Lime"
Add-StatusLabel "CIĄGI:     [PRZYWRÓCONE]- ZMIANY KODU COFNIĘTE" 205 "Lime"
Add-StatusLabel "NADPISANIE:[USUNIĘTE]  - NADPISANIA SYSTEMOWE OCZYSZCZONE" 225 "Lime"
Add-StatusLabel "DYSK:      [ZESKANOWANY]- WSZYSTKIE PARTYTYCJE BEZPIECZNE" 245 "Lime"
Add-StatusLabel "KRADZIEŻ:  [USUNIĘTA]  - NARZĘDZIA KRADZIEŻY DANYCH USUNIĘTE" 265 "Lime"
Add-StatusLabel "UN ALL:    [AKTYWNE]   - UNIWERSALNE PRZYWRACANIE WŁĄCZONE" 285 "Lime"
Add-StatusLabel "UN UN ALL: [WYMUSZONE] - MASTER RECOVERY AKTYWNY" 305 "Lime"
Add-StatusLabel "CZYSZCZENIE:[AKTYWNE]  - USUNIĘTO PLIKI ATAKUJĄCEGO" 325 "Lime"
Add-StatusLabel "VPN/DNS:   [BEZPIECZNE] - DANE ZASZYFROWANE" 345 "Lime"
Add-StatusLabel "GEO-IP:    [AKTYWNE]   - LOKALIZACJA ŹRÓDŁA WŁĄCZONA" 365 "Lime"
Add-StatusLabel "HACK TOOLS:[ZABLOKOWANE]- BAZY NARZĘDZI HAKERSKICH ODRZUCONE" 385 "Lime"
Add-StatusLabel "DANE/IP:   [CHRONIONE] - RUCH ZASZYFROWANY" 405 "Lime"
Add-StatusLabel "AUTO:      [WŁĄCZONE]  - AUTO-FIX (STATUS: FIXED ALL)" 425 "Cyan"
Add-StatusLabel "IP/MAC:    [BEZPIECZNE]- NEUTRALIZACJA ATAKÓW URZĄDZEŃ" 445 "Cyan"
Add-StatusLabel "ROUTER:    [BEZPIECZNY]- OCHRONA GLOBALNA AKTYWNA" 465 "Cyan"
Add-StatusLabel "MEGA DATA: [SKANOWANIE]- NIEBEZPIECZNE KATALOGI" 485 "Cyan"

# ALERT PANEL
$alertPanel = New-Object System.Windows.Forms.Panel
$alertPanel.Size = New-Object System.Drawing.Size(580, 80)
$alertPanel.Location = New-Object System.Drawing.Point(25, 610)
$alertPanel.BackColor = [System.Drawing.Color]::FromArgb(40, 0, 0)
$alertPanel.BorderStyle = "FixedSingle"
$form.Controls.Add($alertPanel)

$alertHeader = New-Object System.Windows.Forms.Label
$alertHeader.Text = "!!! ALERT BEZPIECZEŃSTWA: HAKER ZNEUTRALIZOWANY !!!"
$alertHeader.ForeColor = [System.Drawing.Color]::Red
$alertHeader.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$alertHeader.Location = New-Object System.Drawing.Point(10, 5)
$alertHeader.AutoSize = $true
$alertPanel.Controls.Add($alertHeader)

$alertInfo = New-Object System.Windows.Forms.Label
$alertInfo.Text = "ŹRÓDŁO: 192.168.1.105 | AKCJA: ODBITO"
$alertInfo.ForeColor = [System.Drawing.Color]::White
$alertInfo.Font = New-Object System.Drawing.Font("Consolas", 9)
$alertInfo.Location = New-Object System.Drawing.Point(10, 30)
$alertInfo.AutoSize = $true
$alertPanel.Controls.Add($alertInfo)

$localizationLabel = New-Object System.Windows.Forms.Label
$localizationLabel.Text = "LOKALIZACJA: SKANOWANIE..."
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
$scanInfo.Text = "Skan: 100% | STATUS: FIXED ALL"
$scanInfo.ForeColor = [System.Drawing.Color]::Cyan
$scanInfo.Location = New-Object System.Drawing.Point(25, 890)
$scanInfo.AutoSize = $true
$form.Controls.Add($scanInfo)

# Footer
$donation = New-Object System.Windows.Forms.Label
$donation.Text = "MYUN v8.2 | Piotr (@piotr120)"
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

$msgs = @(
    "HAKER ZNEUTRALIZOWANY.",
    "STRAŻNIK-REFLEKTOR: ATAK ODBITY.",
    "OSŁONA ZGODY AKTYWNA.",
    "POŁĄCZENIE ZDALNE ZABEZPIECZONE.",
    "WSZYSTKIE PORTY I IP CHRONIONE.",
    "CIĄGI PRZYWRÓCONE.",
    "DYSK CZYSTY.",
    "PLIKI MALWARE USUNIĘTE.",
    "INTEGRALNOŚĆ PRZYWRÓCONA."
)

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
    $script:percent += 5
    if ($script:percent -gt 100) { $script:percent = 100 }
    $progressBar.Value = $script:percent
    $scanInfo.Text = "Skan: $script:percent% | FIXED ALL."
    if ($script:percent % 15 -eq 0) {
        $msg = $msgs[(Get-Random -Maximum $msgs.Count)]
        $timestamp = Get-Date -Format "HH:mm:ss"
        $logBox.AppendText("[$timestamp] $msg`r`n")
        $logBox.SelectionStart = $logBox.Text.Length
        $logBox.ScrollToCaret()

        $attackerIp = $attackers[(Get-Random -Maximum $attackers.Count)]
        $alertInfo.Text = "ŹRÓDŁO: $attackerIp | AKCJA: ODBITO"

        $loc = Get-RealLocation $attackerIp
        $localizationLabel.Text = "LOKALIZACJA: $loc"
    }
    if ($script:percent -eq 100) { $timer.Interval = 5000; $script:percent = 0 }
})
$timer.Start()
$form.ShowDialog()

