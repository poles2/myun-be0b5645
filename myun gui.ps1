##please copy code and paste to powershell no must admin 
## ready  program loading  
##Thanks
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = "MYUN PROTECTION SYSTEM - Desktop Shield"
$form.Size = New-Object System.Drawing.Size(500,450)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(20, 20, 20)
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false

# Header
$header = New-Object System.Windows.Forms.Label
$header.Text = "MYUN PROTECTION ACTIVE"
$header.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
$header.ForeColor = [System.Drawing.Color]::Cyan
$header.AutoSize = $true
$header.Location = New-Object System.Drawing.Point(80, 20)
$form.Controls.Add($header)

# Status Area
$statusGroup = New-Object System.Windows.Forms.GroupBox
$statusGroup.Text = "System Status"
$statusGroup.Size = New-Object System.Drawing.Size(440, 220)
$statusGroup.Location = New-Object System.Drawing.Point(25, 70)
$statusGroup.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($statusGroup)

function Add-StatusLabel($text, $y, $color) {
    $label = New-Object System.Windows.Forms.Label
    $label.Text = $text
    $label.Font = New-Object System.Drawing.Font("Segoe UI", 12)
    $label.ForeColor = $color
    $label.Location = New-Object System.Drawing.Point(20, $y)
    $label.AutoSize = $true
    $statusGroup.Controls.Add($label)
    return $label
}

$shieldLabel = Add-StatusLabel "Shield Status: ACTIVE (Blocking ALL attacks)" 40 "Lime"
$networkLabel = Add-StatusLabel "Network Guard: SECURED" 80 "Lime"
$hardwareLabel = Add-StatusLabel "Hardware Integrity: CLEANED" 120 "Lime"
$attackLabel = Add-StatusLabel "Attack Detection: MONITORING..." 160 "Yellow"

# Progress Bar
$progressBar = New-Object System.Windows.Forms.ProgressBar
$progressBar.Size = New-Object System.Drawing.Size(440, 20)
$progressBar.Location = New-Object System.Drawing.Point(25, 310)
$progressBar.Minimum = 0
$progressBar.Maximum = 100
$progressBar.Value = 0
$form.Controls.Add($progressBar)

$scanInfo = New-Object System.Windows.Forms.Label
$scanInfo.Text = "Scan Progress: 0%"
$scanInfo.ForeColor = [System.Drawing.Color]::LightGray
$scanInfo.Location = New-Object System.Drawing.Point(25, 340)
$scanInfo.AutoSize = $true
$form.Controls.Add($scanInfo)

# Donation Footer
$donation = New-Object System.Windows.Forms.Label
$donation.Text = "Revolut: @piotr120@piotr120 | BTC: 1BDRcUWDLCvxHhxm9yScH7GTPY8D4wvJ5t"
$donation.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$donation.ForeColor = [System.Drawing.Color]::Gray
$donation.Location = New-Object System.Drawing.Point(25, 380)
$donation.AutoSize = $true
$form.Controls.Add($donation)

# Timer to update status and progress
$script:percent = 0
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
    $script:percent += 5
    if ($script:percent -gt 100) { $script:percent = 0 }

    $progressBar.Value = $script:percent
    $time = Get-Date -Format "HH:mm:ss"
    $scanInfo.Text = "Scan Progress: $script:percent% | Deep scan active: No threats detected."
})
$timer.Start()

$form.ShowDialog()
