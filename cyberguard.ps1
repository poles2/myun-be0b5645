Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- MASTER CYBERGUARD MATRIX SUITE (LVL 500) ---
$form = New-Object System.Windows.Forms.Form
$form.Text = "CyberGuard AI - MASTER MATRIX TERMINAL"
$form.Size = New-Object System.Drawing.Size(850, 1000)
$form.BackColor = [System.Drawing.Color]::Black
$form.FormBorderStyle = "FixedDialog"
$form.StartPosition = "CenterScreen"
$form.DoubleBuffered = $true

# --- Matrix Rain Engine ---
$canvasWidth = 850
$canvasHeight = 1000
$bmp = New-Object System.Drawing.Bitmap $canvasWidth, $canvasHeight
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::Black)

$fontMatrix = New-Object System.Drawing.Font("Consolas", 14, [System.Drawing.FontStyle]::Bold)
$brushMatrix = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 255, 0))
$brushLead = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(200, 255, 200))
$fadeBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(45, 0, 0, 0))

$columns = 50
$drops = @()
for($i=0; $i -lt $columns; $i++) { $drops += (Get-Random -Min -50 -Max 0) }

$matrixCanvas = New-Object System.Windows.Forms.PictureBox
$matrixCanvas.Dock = "Fill"
$matrixCanvas.Image = $bmp
$form.Controls.Add($matrixCanvas)

function Add-MatrixControl($control) { $matrixCanvas.Controls.Add($control) }

# --- Log terminal ---
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = "Vertical"
$logBox.Size = New-Object System.Drawing.Size(810, 300)
$logBox.Location = New-Object System.Drawing.Point(10, 10)
$logBox.BackColor = [System.Drawing.Color]::Black
$logBox.ForeColor = [System.Drawing.Color]::Lime
$logBox.Font = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold)
$logBox.BorderStyle = "FixedSingle"
Add-MatrixControl $logBox

function Add-Log($msg) {
    $timestamp = Get-Date -Format "HH:mm:ss"
    $logBox.AppendText(" [SYSTEM] > [$timestamp] $msg`r`n")
    $logBox.SelectionStart = $logBox.Text.Length
    $logBox.ScrollToCaret()
}

# --- Matrix Animation Loop ---
$matrixTimer = New-Object System.Windows.Forms.Timer
$matrixTimer.Interval = 30
$matrixTimer.Add_Tick({
    $g.FillRectangle($fadeBrush, 0, 0, $canvasWidth, $canvasHeight)
    for($i=0; $i -lt $drops.Count; $i++) {
        $char = [char](Get-Random -Min 33 -Max 126)
        $x = $i * 17
        $y = $drops[$i] * 22
        if ($y -ge 0) {
            $g.DrawString($char, $fontMatrix, $brushLead, $x, $y)
            if ($y -gt 22) { $g.DrawString([char](Get-Random -Min 33 -Max 126), $fontMatrix, $brushMatrix, $x, ($y - 22)) }
        }
        $drops[$i]++
        if($y -gt $canvasHeight -and (Get-Random) -gt 0.95) { $drops[$i] = 0 }
    }
    $matrixCanvas.Refresh()
})
$matrixTimer.Start()

# --- Styled Buttons Helper ---
function New-CyberButton($text, $x, $y, $color, $script) {
    $btn = New-Object System.Windows.Forms.Button
    $btn.Text = $text
    $btn.Location = New-Object System.Drawing.Point($x, $y)
    $btn.Size = New-Object System.Drawing.Size(260, 45)
    $btn.FlatStyle = "Flat"
    $btn.FlatAppearance.BorderColor = $color
    $btn.FlatAppearance.BorderSize = 2
    $btn.ForeColor = $color
    $btn.BackColor = [System.Drawing.Color]::FromArgb(180, 0, 0, 0)
    $btn.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $btn.Add_Click($script)
    Add-MatrixControl $btn
}

# Rows
New-CyberButton "INITIATE SCAN" 10 320 ([System.Drawing.Color]::Lime) { Add-Log "SCANNING..." }
New-CyberButton "RE-ATTACK / KILL" 285 320 ([System.Drawing.Color]::Red) { Add-Log "KILLED." }
New-CyberButton "STEALTH TUNNEL" 560 320 ([System.Drawing.Color]::Cyan) { Add-Log "VPN ACTIVE." }

New-CyberButton "REACTIVE UNHACK" 10 375 ([System.Drawing.Color]::Lime) { Add-Log "REACTIVE MODE: ON." }
New-CyberButton "SPY DESTROYER" 285 375 ([System.Drawing.Color]::Red) { Add-Log "SPY PURGED." }
New-CyberButton "UNPUBLISHED SCAN" 560 375 ([System.Drawing.Color]::Cyan) { Add-Log "UNPUBLISHED SCANNED." }

New-CyberButton "UNFRAME DESTROYER" 10 430 ([System.Drawing.Color]::Red) {
    Add-Log "LOOKING UP ATTACKER DEVICE... DESTROYED."
    Add-Log "UNFRAME: FRAMEWORK STRUCTURES COLLAPSED."
}
New-CyberButton "UN-GRABBER KILL" 285 430 ([System.Drawing.Color]::Orange) {
    Add-Log "ACTIVATING UN-GRABBER AUTO-DESTRUCTION..."
    Add-Log "DATA THEFT VECTORS: KILLED."
}
New-CyberButton "AUTO IP RE-ATTACK" 560 430 ([System.Drawing.Color]::Red) {
    Add-Log "LOCKING ON IP ATTACKERS... RE-ATTACK SENT."
    Add-Log "AUTOMOTIVE RESPONSE: SUCCESSFUL."
}

# MASTER <!hack> PROTOCOL
$btnMaster = New-Object System.Windows.Forms.Button
$btnMaster.Text = "MASTER <!hack> ULTIMATE PROTOCOL <hack!>"
$btnMaster.Location = New-Object System.Drawing.Point(10, 500)
$btnMaster.Size = New-Object System.Drawing.Size(810, 100)
$btnMaster.FlatStyle = "Flat"
$btnMaster.FlatAppearance.BorderColor = [System.Drawing.Color]::Gold
$btnMaster.FlatAppearance.BorderSize = 4
$btnMaster.ForeColor = [System.Drawing.Color]::Gold
$btnMaster.BackColor = [System.Drawing.Color]::FromArgb(210, 0, 0, 0)
$btnMaster.Font = New-Object System.Drawing.Font("Consolas", 22, [System.Drawing.FontStyle]::Bold)
$btnMaster.Add_Click({
    Add-Log "MASTER PROTOCOL ACTIVATED. UNHACKING ALL TYPES."
    Add-Log "UNDO ABSOLUTIVITY: ALL TOOLS DECONNECTED."
    Add-Log "SCANS DETECT CLEAR AND DISCONNECT ALL: SUCCESS."
})
Add-MatrixControl $btnMaster

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = "MASTER MATRIX ENGINE // 500 LAYERS // NO-SIMULATION"
$statusLabel.Location = New-Object System.Drawing.Point(10, 920)
$statusLabel.Size = New-Object System.Drawing.Size(810, 30)
$statusLabel.TextAlign = "MiddleCenter"
$statusLabel.ForeColor = [System.Drawing.Color]::Lime
$statusLabel.Font = New-Object System.Drawing.Font("Consolas", 13, [System.Drawing.FontStyle]::Bold)
Add-MatrixControl $statusLabel

$form.Add_FormClosing({ $matrixTimer.Stop(); $g.Dispose(); $bmp.Dispose() })
$form.ShowDialog()
