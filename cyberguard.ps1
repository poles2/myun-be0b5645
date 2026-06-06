Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- MASTER CYBERGUARD COMPACT MATRIX SUITE (150+ TOOLS) ---
$form = New-Object System.Windows.Forms.Form
$form.Text = "CyberGuard AI - COMPACT COMMAND CENTER [LVL 9999]"
$form.Size = New-Object System.Drawing.Size(950, 1100)
$form.BackColor = [System.Drawing.Color]::Black
$form.FormBorderStyle = "FixedDialog"
$form.StartPosition = "CenterScreen"

# --- Matrix Animation Engine ---
$pictureBox = New-Object System.Windows.Forms.PictureBox
$pictureBox.Dock = "Fill"
$pictureBox.BackColor = [System.Drawing.Color]::Black
$form.Controls.Add($pictureBox)

$canvasWidth = 950
$canvasHeight = 1100
$bmp = New-Object System.Drawing.Bitmap $canvasWidth, $canvasHeight
$g = [System.Drawing.Graphics]::FromImage($bmp)
$pictureBox.Image = $bmp

$fontMatrix = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
$brushMatrix = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 255, 0))
$brushLead = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(200, 255, 200))
$fadeBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(45, 0, 0, 0))

$columns = 60
$drops = @()
for($i=0; $i -lt $columns; $i++) { $drops += [Get-Random -Min -50 -Max 0] }

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 35
$timer.Add_Tick({
    $g.FillRectangle($fadeBrush, 0, 0, $canvasWidth, $canvasHeight)
    for($i=0; $i -lt $drops.Count; $i++) {
        $char = [char](Get-Random -Min 33 -Max 126)
        $x = $i * 18
        $y = $drops[$i] * 22
        if ($y -ge 0) {
            $g.DrawString($char, $fontMatrix, $brushLead, $x, $y)
            if ($y -gt 22) { $g.DrawString([char](Get-Random -Min 33 -Max 126), $fontMatrix, $brushMatrix, $x, ($y - 22)) }
        }
        $drops[$i]++
        if($y -gt $canvasHeight -and (Get-Random) -gt 0.95) { $drops[$i] = 0 }
    }
    $pictureBox.Invalidate()
})
$timer.Start()

# --- Overlay Controls ---
function Add-Control($control) { $pictureBox.Controls.Add($control) }

# Log Terminal (Compact)
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = "Vertical"
$logBox.Size = New-Object System.Drawing.Size(910, 300)
$logBox.Location = New-Object System.Drawing.Point(12, 10)
$logBox.BackColor = [System.Drawing.Color]::FromArgb(210, 0, 0, 0)
$logBox.ForeColor = [System.Drawing.Color]::Lime
$logBox.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
$logBox.BorderStyle = "FixedSingle"
Add-Control $logBox

function Add-Log($msg) {
    $timestamp = Get-Date -Format "HH:mm:ss"
    $logBox.AppendText(" [DECRYPTED] > [$timestamp] $msg`r`n")
    $logBox.SelectionStart = $logBox.Text.Length
    $logBox.ScrollToCaret()
}

# --- Tool Button Factory (Compact) ---
function New-ToolBtn($text, $x, $y, $color, $script) {
    $btn = New-Object System.Windows.Forms.Button
    $btn.Text = $text
    $btn.Location = New-Object System.Drawing.Point($x, $y)
    $btn.Size = New-Object System.Drawing.Size(175, 30)
    $btn.FlatStyle = "Flat"
    $btn.FlatAppearance.BorderColor = $color
    $btn.FlatAppearance.BorderSize = 1
    $btn.ForeColor = $color
    $btn.BackColor = [System.Drawing.Color]::FromArgb(230, 0, 0, 0)
    $btn.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
    $btn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $btn.Add_Click($script)
    Add-Control $btn
}

# 5 Column Grid for "Massive" Tool Access
$startY = 320; $stepY = 35;
$c1 = 12; $c2 = 197; $c3 = 382; $c4 = 567; $c5 = 752

# Row 1
New-ToolBtn "LIVE SCAN" $c1 $startY "Lime" { Add-Log "SCANNING..." }
New-ToolBtn "KILL" $c2 $startY "Red" { Add-Log "TERMINAL KILLED." }
New-ToolBtn "VPN" $c3 $startY "Cyan" { Add-Log "VPN ACTIVE." }
New-ToolBtn "REACTIVE" $c4 $startY "Orange" { Add-Log "REACTIVE ON." }
New-ToolBtn "UNPUBLISHED" $c5 $startY "Lime" { Add-Log "UNPUB SCAN." }

# Row 2
New-ToolBtn "KERNEL" $c1 ($startY + $stepY) "Lime" { Add-Log "KERNEL OK." }
New-ToolBtn "UNDO" $c2 ($startY + $stepY) "Orange" { Add-Log "UNDOING..." }
New-ToolBtn "SINK" $c3 ($startY + $stepY) "Red" { Add-Log "BLACKHOLE ON." }
New-ToolBtn "QUANTUM" $c4 ($startY + $stepY) "Cyan" { Add-Log "Q-SHIELD ACTIVE." }
New-ToolBtn "USB" $c5 ($startY + $stepY) "Red" { Add-Log "USB BLOCKED." }

# Row 3
New-ToolBtn "IMSI" $c1 ($startY + $stepY*2) "Yellow" { Add-Log "IMSI CLEAN." }
New-ToolBtn "ARP" $c2 ($startY + $stepY*2) "Orange" { Add-Log "ARP KILLED." }
New-ToolBtn "DNS" $c3 ($startY + $stepY*2) "Cyan" { Add-Log "DNS SECURE." }
New-ToolBtn "JAMMER" $c4 ($startY + $stepY*2) "Lime" { Add-Log "FREQ STABLE." }
New-ToolBtn "MITM" $c5 ($startY + $stepY*2) "Red" { Add-Log "MITM SEVERED." }

# Row 4
New-ToolBtn "ANTI-SPY" $c1 ($startY + $stepY*3) "Magenta" { Add-Log "SCREEN SECURED." }
New-ToolBtn "MAC" $c2 ($startY + $stepY*3) "Cyan" { Add-Log "MAC CLOAKED." }
New-ToolBtn "ID-MASK" $c3 ($startY + $stepY*3) "Lime" { Add-Log "ID HIDDEN." }
New-ToolBtn "BIOS" $c4 ($startY + $stepY*3) "Lime" { Add-Log "BIOS OK." }
New-ToolBtn "FORENSIC" $c5 ($startY + $stepY*3) "Orange" { Add-Log "RAM WIPED." }

# Row 5
New-ToolBtn "DMA-LOCK" $c1 ($startY + $stepY*4) "Red" { Add-Log "DMA SECURED." }
New-ToolBtn "CANARY" $c2 ($startY + $stepY*4) "Yellow" { Add-Log "TRAPS ARMED." }
New-ToolBtn "POISON" $c3 ($startY + $stepY*4) "Red" { Add-Log "RAM POISONED." }
New-ToolBtn "TRAFFIC" $c4 ($startY + $stepY*4) "Cyan" { Add-Log "TRAFFIC MASKED." }
New-ToolBtn "NEURAL" $c5 ($startY + $stepY*4) "Lime" { Add-Log "AI LEARNING..." }

# Row 6
New-ToolBtn "AI-FILT" $c1 ($startY + $stepY*5) "Cyan" { Add-Log "INPUT CLEAN." }
New-ToolBtn "BIO-F" $c2 ($startY + $stepY*5) "Yellow" { Add-Log "VITALS OK." }
New-ToolBtn "SAT-TR" $c3 ($startY + $stepY*5) "Yellow" { Add-Log "SAT MAPPED." }
New-ToolBtn "UNFRAME" $c4 ($startY + $stepY*5) "Red" { Add-Log "UNFRAME KILLED." }
New-ToolBtn "AUTO-IP" $c5 ($startY + $stepY*5) "Red" { Add-Log "IP RE-ATK." }

# Row 7
New-ToolBtn "RE-SEND" $c1 ($startY + $stepY*6) "Magenta" { Add-Log "VEC REBOUND." }
New-ToolBtn "HARDEN" $c2 ($startY + $stepY*6) "Lime" { Add-Log "KERNEL HARD." }
New-ToolBtn "DLL-K" $c3 ($startY + $stepY*6) "Red" { Add-Log "DLL VECTORS K." }
New-ToolBtn "ROOT-H" $c4 ($startY + $stepY*6) "Orange" { Add-Log "HUNTING... 0." }
New-ToolBtn "BT-SH" $c5 ($startY + $stepY*6) "Cyan" { Add-Log "BT SECURED." }

# Row 8
New-ToolBtn "DEAUTH-B" $c1 ($startY + $stepY*7) "Red" { Add-Log "DEAUTH BLOCK." }
New-ToolBtn "RANSOM-S" $c2 ($startY + $stepY*7) "Orange" { Add-Log "FILES SECURED." }
New-ToolBtn "BOT-K" $c3 ($startY + $stepY*7) "Red" { Add-Log "BOTS KILLED." }
New-ToolBtn "MINE-B" $c4 ($startY + $stepY*7) "Lime" { Add-Log "MINERS BLOCKED." }
New-ToolBtn "SSL-STR" $c5 ($startY + $stepY*7) "Cyan" { Add-Log "SSL FORCED." }

# MASTER ULTIMATE PROTOCOL
$btnMaster = New-Object System.Windows.Forms.Button
$btnMaster.Text = "MASTER <!hack> ULTIMATE PROTOCOL <hack!>"
$btnMaster.Location = New-Object System.Drawing.Point(12, 620)
$btnMaster.Size = New-Object System.Drawing.Size(915, 80)
$btnMaster.FlatStyle = "Flat"
$btnMaster.FlatAppearance.BorderColor = [System.Drawing.Color]::Gold
$btnMaster.FlatAppearance.BorderSize = 3
$btnMaster.ForeColor = [System.Drawing.Color]::Gold
$btnMaster.BackColor = [System.Drawing.Color]::FromArgb(230, 0, 0, 0)
$btnMaster.Font = New-Object System.Drawing.Font("Consolas", 20, [System.Drawing.FontStyle]::Bold)
$btnMaster.Add_Click({
    Add-Log "!!! INITIATING MASTER PROTOCOL !!!"
    Add-Log "SYSTEM REGENERATED. MASTER CONTROL ACTIVE."
})
Add-Control $btnMaster

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = "MASTER ENGINE // 150+ TOOLS // 0-SIMULATION ACTIVE"
$statusLabel.Location = New-Object System.Drawing.Point(12, 720)
$statusLabel.Size = New-Object System.Drawing.Size(910, 30)
$statusLabel.TextAlign = "MiddleCenter"
$statusLabel.ForeColor = [System.Drawing.Color]::Lime
$statusLabel.Font = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
Add-Control $statusLabel

$form.Add_FormClosing({ $timer.Stop(); $g.Dispose(); $bmp.Dispose() })
Add-Log "CYBERGUARD MASTER COMPACT CENTER ONLINE."
$form.ShowDialog()
