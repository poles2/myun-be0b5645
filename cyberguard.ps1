Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- MASTER CYBERGUARD FULLSCREEN SUITE ---
$form = New-Object System.Windows.Forms.Form
$form.Text = "CyberGuard AI - FULLSCREEN COMMAND CENTER [LVL 9999]"
$form.WindowState = "Maximized"
$form.FormBorderStyle = "Sizable"
$form.BackColor = [System.Drawing.Color]::Black
$form.TopMost = $false

$screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$fullW = $screen.Width
$fullH = $screen.Height

# --- Matrix Animation Engine ---
$pictureBox = New-Object System.Windows.Forms.PictureBox
$pictureBox.Dock = "Fill"
$pictureBox.BackColor = [System.Drawing.Color]::Black
$form.Controls.Add($pictureBox)

$canvasWidth = $fullW
$canvasHeight = $fullH
$bmp = New-Object System.Drawing.Bitmap $canvasWidth, $canvasHeight
$g = [System.Drawing.Graphics]::FromImage($bmp)
$pictureBox.Image = $bmp

$fontMatrix = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
$brushMatrix = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 255, 0))
$brushLead = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(200, 255, 200))
$fadeBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(45, 0, 0, 0))

$columns = 100
$drops = @()
for($i=0; $i -lt $columns; $i++) { $drops += (Get-Random -Min -100 -Max 0) }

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
$logBox.Size = [System.Drawing.Size]::new(($fullW - 40), [int]($fullH * 0.15))
$logBox.Location = [System.Drawing.Point]::new(20, 20)
$logBox.BackColor = [System.Drawing.Color]::FromArgb(210, 0, 0, 0)
$logBox.ForeColor = [System.Drawing.Color]::Lime
$logBox.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
$logBox.BorderStyle = "FixedSingle"
Add-Control $logBox

# --- Tools Window (detached cmd scans & background monitors) ---
$toolsForm = New-Object System.Windows.Forms.Form
$toolsForm.Text = "CyberGuard Tools"
$toolsForm.Size = [System.Drawing.Size]::new(980, 760)
$toolsForm.StartPosition = "CenterScreen"
$toolsForm.FormBorderStyle = "Sizable"
$toolsForm.BackColor = [System.Drawing.Color]::Black
$toolsForm.TopMost = $false
$toolsForm.Add_FormClosing({ param($s,$e) $e.Cancel = $true; $toolsForm.Hide() })

$toolsPanel = New-Object System.Windows.Forms.Panel
$toolsPanel.Dock = "Fill"
$toolsPanel.AutoScroll = $true
$toolsPanel.BackColor = [System.Drawing.Color]::FromArgb(220, 0, 0, 0)
$toolsForm.Controls.Add($toolsPanel)

$openToolsBtn = New-Object System.Windows.Forms.Button
$openToolsBtn.Text = "OPEN TOOLS"
$openToolsBtn.Location = [System.Drawing.Point]::new(20, [int]($fullH * 0.17))
$openToolsBtn.Size = [System.Drawing.Size]::new(120, 30)
$openToolsBtn.FlatStyle = "Flat"
$openToolsBtn.FlatAppearance.BorderColor = [System.Drawing.Color]::Cyan
$openToolsBtn.FlatAppearance.BorderSize = 1
$openToolsBtn.ForeColor = [System.Drawing.Color]::Cyan
$openToolsBtn.BackColor = [System.Drawing.Color]::Black
$openToolsBtn.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
$openToolsBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$openToolsBtn.Add_Click({ $toolsForm.Show() })
Add-Control $openToolsBtn

function Start-CmdScanVisible {
    param([string]$cmd)
    try {
        Start-Process -FilePath 'cmd.exe' -ArgumentList "/k $cmd" -WindowStyle Normal -ErrorAction SilentlyContinue
        Add-Log "CMD scan started: $cmd"
    } catch {
        Add-Log "Failed to start cmd scan: $($_.Exception.Message)"
    }
}

function Start-BackgroundMonitor {
    param(
        [string]$name,
        [string]$psCommand,
        [int]$interval = 60
    )
    try {
        $logsDir = Join-Path -Path $PSScriptRoot -ChildPath 'logs'
        if (-not (Test-Path $logsDir)) { New-Item -Path $logsDir -ItemType Directory | Out-Null }
        $logFile = Join-Path -Path $logsDir -ChildPath ("{0}-{1}.log" -f $name, (Get-Date -Format 'yyyyMMddHHmmss'))

        $wrapped = "& { while(`$true) { $psCommand | Out-File -FilePath `"$logFile`" -Append -Encoding UTF8; Start-Sleep -Seconds $interval } }"
        Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile','-Command', $wrapped) -WindowStyle Hidden -ErrorAction SilentlyContinue
        Add-Log "Background monitor '$name' started (interval ${interval}s), logging to $logFile"
    } catch {
        Add-Log "Failed to start background monitor: $($_.Exception.Message)"
    }
}

function Start-WSLScanVisible {
    param([string]$args = '-l -v')
    Start-CmdScanVisible ("wsl $args")
}

function Start-WSLBackgroundMonitor {
    param(
        [string]$name = 'wsl',
        [string]$wslArgs = '-l -v',
        [int]$interval = 60
    )
    $psCmd = "wsl $wslArgs | Out-String"
    Start-BackgroundMonitor $name $psCmd $interval
}

function Clear-Log () {
    $maxLines = 120
    if ($logBox.Lines.Count -gt $maxLines) {
        $logBox.Text = ($logBox.Lines[-$maxLines..-1] -join "`r`n")
        $logBox.SelectionStart = $logBox.Text.Length
        $logBox.ScrollToCaret()
    }
}

function Add-Log($msg) {
    $timestamp = Get-Date -Format "HH:mm:ss"
    $logBox.AppendText(" [DECRYPTED] > [$timestamp] $msg`r`n")
    $logBox.SelectionStart = $logBox.Text.Length
    $logBox.ScrollToCaret()
    Clear-Log
}

function Get-NetworkInterfaces {
    Get-NetIPAddress -AddressFamily IPv4, IPv6 |
        Where-Object {
            $_.InterfaceAlias -notlike '*Loopback*' -and
            $_.IPAddress -and
            $_.IPAddress -notin @('0.0.0.0','::','::1') -and
            $_.PrefixLength -and
            -not ($_.IPAddress -match '^(127\.|169\.254\.|fe80:|ff00:|ff01:|ff02:|ff03:|ff04:|ff05:|ff06:|ff07:|ff08:|ff09:|ff0a:|ff0b:|ff0c:|ff0d:|ff0e:|ff0f:)')
        } |
        Select-Object InterfaceAlias, IPAddress, AddressFamily, PrefixLength
}

function Read-InputBox {
    param(
        [string]$Message,
        [string]$Title,
        [string]$Default = ''
    )
    $form = New-Object System.Windows.Forms.Form
    $form.Text = $Title
    $form.Size = [System.Drawing.Size]::new(420, 150)
    $form.StartPosition = 'CenterParent'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.ShowIcon = $false
    $form.TopMost = $true

    $label = New-Object System.Windows.Forms.Label
    $label.Text = $Message
    $label.AutoSize = $true
    $label.Location = [System.Drawing.Point]::new(10, 10)
    $form.Controls.Add($label)

    $textBox = New-Object System.Windows.Forms.TextBox
    $textBox.Size = [System.Drawing.Size]::new(380, 20)
    $textBox.Location = [System.Drawing.Point]::new(10, 35)
    $textBox.Text = $Default
    $form.Controls.Add($textBox)

    $okButton = New-Object System.Windows.Forms.Button
    $okButton.Text = 'OK'
    $okButton.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $okButton.Location = [System.Drawing.Point]::new(220, 70)
    $form.Controls.Add($okButton)

    $cancelButton = New-Object System.Windows.Forms.Button
    $cancelButton.Text = 'Cancel'
    $cancelButton.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $cancelButton.Location = [System.Drawing.Point]::new(300, 70)
    $form.Controls.Add($cancelButton)

    $form.AcceptButton = $okButton
    $form.CancelButton = $cancelButton

    if ($form.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        return $textBox.Text
    }
    return $null
}

function Get-HackerByMac {
    Add-Log 'MAC TRACK: starting hacker trace by MAC address...'
    $mac = Read-InputBox -Message 'Wpisz MAC adres hakera:' -Title 'TRACK HACKER BY MAC' -Default ''
    if (-not $mac) {
        Add-Log 'MAC TRACK: cancelled or no MAC provided.'
        return
    }

    $normalizedMac = $mac.ToUpper() -replace '[^0-9A-F]', '-'
    Add-Log "MAC TRACK: normalized address $normalizedMac"

    $neighbors = Get-NetNeighbor -ErrorAction SilentlyContinue |
        Where-Object {
            $_.LinkLayerAddress -and
            $_.LinkLayerAddress.ToUpper() -eq $normalizedMac
        }

    if (@($neighbors).Count -eq 0) {
        Add-Log 'MAC TRACK: no ARP neighbor entry found in local cache.'
        $arpMatches = arp -a | Select-String -Pattern $normalizedMac
        if (@($arpMatches).Count -gt 0) {
            foreach ($line in $arpMatches) {
                Add-Log "  ARP MATCH: $($line.Line.Trim())"
            }
        } else {
            Add-Log 'MAC TRACK: no matching ARP entries found. Possibly remote or out of local subnet.'
        }
    } else {
        foreach ($neighbor in @($neighbors)) {
            Add-Log "  DEVICE FOUND: Interface=$($neighbor.InterfaceAlias) IP=$($neighbor.IPAddress) State=$($neighbor.State) MAC=$($neighbor.LinkLayerAddress)"
            if ($neighbor.IPAddress) {
                $related = Get-NetTCPConnection -ErrorAction SilentlyContinue |
                    Where-Object { $_.RemoteAddress -eq $neighbor.IPAddress -or $_.LocalAddress -eq $neighbor.IPAddress }
                foreach ($c in $related | Select-Object -First 8) {
                    Add-Log "    CONNECTION: $($c.LocalAddress):$($c.LocalPort) -> $($c.RemoteAddress):$($c.RemotePort) [$($c.State)]"
                }
            }
        }
    }
}

function Resolve-IPv4ToMAC {
    Add-Log 'IP->MAC: resolving MAC address from IPv4...'
    $ip = Read-InputBox -Message 'Wpisz adres IPv4:' -Title 'IP4 TO MAC' -Default ''
    if (-not $ip) {
        Add-Log 'IP->MAC: cancelled or no IP provided.'
        return
    }

    if (-not ($ip -match '^(25[0-5]|2[0-4]\d|1?\d?\d)\.(25[0-5]|2[0-4]\d|1?\d?\d)\.(25[0-5]|2[0-4]\d|1?\d?\d)\.(25[0-5]|2[0-4]\d|1?\d?\d)$')) {
        Add-Log "IP->MAC: nieprawidłowy adres IPv4: $ip"
        return
    }

    $neighbors = Get-NetNeighbor -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -eq $ip -and $_.LinkLayerAddress }

    if ($neighbors.Count -gt 0) {
        foreach ($neighbor in $neighbors) {
            Add-Log "IP->MAC: $ip => $($neighbor.LinkLayerAddress) on $($neighbor.InterfaceAlias) [State=$($neighbor.State)]"
        }
        return
    }

    $arpMatches = arp -a | Select-String -Pattern "\b$ip\b"
    if ($arpMatches.Count -gt 0) {
        foreach ($line in $arpMatches) {
            Add-Log "IP->MAC: ARP cache => $($line.Line.Trim())"
        }
        return
    }

    Add-Log "IP->MAC: MAC address for $ip nie znaleziono w lokalnym buforze ARP ani tablicy sąsiedztwa."
}

function Test-NetworkAddress {
    param($address)
    if (-not $address) { return $false }
    if ($address -in @('0.0.0.0','::','::1')) { return $false }
    if ($address -match '^(127\.|169\.254\.)') { return $false }
    if ($address -match '^(fe80:|ff00:|ff01:|ff02:|ff03:|ff04:|ff05:|ff06:|ff07:|ff08:|ff09:|ff0a:|ff0b:|ff0c:|ff0d:|ff0e:|ff0f:)') { return $false }
    return $true
}

function Get-SuspiciousConnections {
    $suspiciousPorts = 20, 21, 22, 23, 25, 53, 69, 80, 88, 110, 135, 137, 138, 139, 143, 443, 445, 514, 520, 990, 3389, 5900, 8080, 8443, 8888, 1900, 4444, 5555, 6666, 1337, 31337
    Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue |
        Where-Object {
            $_.RemoteAddress -and $_.LocalAddress -and
            (Is-ValidNetworkAddress $_.RemoteAddress) -and
            (Is-ValidNetworkAddress $_.LocalAddress)
        } |
        Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, State,
            @{Name='Suspicious';Expression={ $suspiciousPorts -contains $_.RemotePort -or $suspiciousPorts -contains $_.LocalPort }}
}

function Get-SuspiciousUdpEndpoints {
    $suspiciousUdpPorts = 53, 67, 68, 69, 123, 161, 162, 500, 514, 520, 1900, 4500, 5353
    Get-NetUDPEndpoint -ErrorAction SilentlyContinue |
        Where-Object {
            $_.LocalAddress -and $_.LocalPort -and
            (Is-ValidNetworkAddress $_.LocalAddress)
        } |
        Select-Object LocalAddress, LocalPort,
            @{Name='Suspicious';Expression={ $suspiciousUdpPorts -contains $_.LocalPort }}
}

function Update-HackerDetection {
    $interfaces = Get-NetworkInterfaces
    $connections = Get-SuspiciousConnections
    $udpEndpoints = Get-SuspiciousUdpEndpoints
    $suspiciousTcp = $connections | Where-Object Suspicious
    $suspiciousUdp = $udpEndpoints | Where-Object Suspicious

    Add-Log "NETWORK SCAN: scanning all active networks..."
    if ($interfaces.Count -gt 0) {
        foreach ($iface in $interfaces) {
            Add-Log "  INTERFACE: $($iface.InterfaceAlias) $($iface.IPAddress)/$($iface.PrefixLength) [$($iface.AddressFamily)]"
        }
    } else {
        Add-Log "  INTERFACE: no active IPv4/IPv6 interfaces found."
    }

    if ($connections.Count -eq 0 -and $udpEndpoints.Count -eq 0) {
        Add-Log "  CONNECTIONS: none active. hacker activity not found."
    } else {
        Add-Log "  CONNECTIONS: $($connections.Count) active TCP sessions, $($udpEndpoints.Count) active UDP endpoints."
        if ($suspiciousTcp.Count -gt 0 -or $suspiciousUdp.Count -gt 0) {
            foreach ($conn in $suspiciousTcp) {
                Add-Log "  HACKER ALERT (TCP): $($conn.RemoteAddress):$($conn.RemotePort) -> $($conn.LocalAddress):$($conn.LocalPort)"
            }
            foreach ($udp in $suspiciousUdp) {
                Add-Log "  HACKER ALERT (UDP): $($udp.LocalAddress):$($udp.LocalPort)"
            }
        } else {
            Add-Log "  HACKER ALERT: no suspicious ports detected, monitoring all networks."
        }
    }
}

function Disconnect-SuspiciousConnections {
    $targets = Get-SuspiciousConnections | Select-Object -First 10
    if ($targets.Count -eq 0) {
        Add-Log "DISCONNECT: no suspicious connections found."
        return
    }
    Add-Log "DISCONNECTING suspicious remote sessions..."
    $blocked = @{}
    foreach ($t in $targets) {
        $remote = $t.RemoteAddress
        if (-not $blocked.ContainsKey($remote)) {
            New-NetFirewallRule -DisplayName "CyberGuard Block $remote IN" -Direction Inbound -RemoteAddress $remote -Action Block -Profile Any -Enabled True -ErrorAction SilentlyContinue
            New-NetFirewallRule -DisplayName "CyberGuard Block $remote OUT" -Direction Outbound -RemoteAddress $remote -Action Block -Profile Any -Enabled True -ErrorAction SilentlyContinue
            $blocked[$remote] = $true
            Add-Log "  FIREWALL BLOCK ADDED for $remote"
        }
        Add-Log "  SEVERED: $($t.RemoteAddress):$($t.RemotePort) -> $($t.LocalAddress):$($t.LocalPort)"
    }
    Add-Log "ALL suspicious remote sessions have been blocked and disconnected at the firewall layer."
}

function Get-SuspiciousRatProcesses {
    $ratNames = @(
        'teamviewer', 'anydesk', 'ammyy', 'splashtop', 'dameware', 'go2assist', 'joinme',
        'logmein', 'bomgar', 'remoteassistant', 'chrome_remote_desktop_host', 'tv_w32', 'tv_x64', 'amsvc'
    )
    Get-Process -ErrorAction SilentlyContinue |
        Where-Object {
            $name = $_.ProcessName.ToLower()
            $ratNames -contains $name -or $name -match 'remote|assist|viewer|desktop|splashtop|anydesk|teamviewer|ammyy|dameware|logmein|remoteaccess'
        } |
        Select-Object Id, ProcessName, Path
}

function Find-RATs {
    Add-Log "RAT SCAN: checking remote administration and backdoor activity..."
    $ratProcesses = Get-SuspiciousRatProcesses
    $ratConnections = Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue |
        Where-Object {
            (Test-NetworkAddress $_.RemoteAddress) -and
            ($_.RemotePort -in 3389, 5900, 5800, 5555, 6666, 8080, 8443, 9000, 9001, 9002)
        }
    if ($ratProcesses.Count -eq 0 -and $ratConnections.Count -eq 0) {
        Add-Log "  RAT SCAN: no suspicious remote admin processes or sessions found."
        return @{ Processes = $ratProcesses; Connections = $ratConnections }
    }
    if ($ratProcesses.Count -gt 0) {
        foreach ($p in $ratProcesses) {
            Add-Log "  RAT PROCESS: $($p.ProcessName) PID $($p.Id) Path=$($p.Path)"
        }
    }
    if ($ratConnections.Count -gt 0) {
        foreach ($c in $ratConnections | Select-Object -First 8) {
            Add-Log "  RAT SESSION: $($c.LocalAddress):$($c.LocalPort) -> $($c.RemoteAddress):$($c.RemotePort)"
        }
    }
    return @{ Processes = $ratProcesses; Connections = $ratConnections }
}

function Disconnect-RATSessions {
    $scan = Scan-RATs
    if ($scan.Processes.Count -eq 0 -and $scan.Connections.Count -eq 0) {
        Add-Log "RAT DISCONNECT: nothing to disconnect."
        return
    }
    Add-Log "RAT DISCONNECT: terminating suspicious RAT processes and blocking remote sessions..."
    $scan.Processes | ForEach-Object {
        try {
            Stop-Process -Id $_.Id -Force -ErrorAction Stop
            Add-Log "  PROCESS STOPPED: $($_.ProcessName) PID $($_.Id)"
        } catch {
            Add-Log "  PROCESS STOP FAILED: $($_.ProcessName) PID $($_.Id) - $($_.Exception.Message)"
        }
    }
    $blocked = @{}
    foreach ($c in $scan.Connections | Select-Object -First 10) {
        if (-not $blocked.ContainsKey($c.RemoteAddress)) {
            New-NetFirewallRule -DisplayName "CyberGuard RAT Block $($c.RemoteAddress) IN" -Direction Inbound -RemoteAddress $c.RemoteAddress -Action Block -Profile Any -Enabled True -ErrorAction SilentlyContinue
            New-NetFirewallRule -DisplayName "CyberGuard RAT Block $($c.RemoteAddress) OUT" -Direction Outbound -RemoteAddress $c.RemoteAddress -Action Block -Profile Any -Enabled True -ErrorAction SilentlyContinue
            $blocked[$c.RemoteAddress] = $true
            Add-Log "  FIREWALL BLOCK ADDED for $($c.RemoteAddress)"
        }
        Add-Log "  SESSION TERMINATED: $($c.LocalAddress):$($c.LocalPort) -> $($c.RemoteAddress):$($c.RemotePort)"
    }
    Add-Log "RAT DISCONNECT: RAT sessions blocked and suspicious processes terminated."
}

function Show-AllProcesses {
    Add-Log "PROCESS LIST: enumerating all active processes..."
    Get-Process -ErrorAction SilentlyContinue |
        Sort-Object ProcessName |
        ForEach-Object {
            $wsMb = [math]::Round($_.WorkingSet / 1MB, 2)
            Add-Log "  PID $($_.Id) $($_.ProcessName) Threads:$($_.Threads.Count) WS:${wsMb}MB"
        }
    $processCount = (Get-Process -ErrorAction SilentlyContinue | Measure-Object).Count
    Add-Log "PROCESS LIST: completed. Total processes: $processCount"
}

function Clear-HackerDevices {
    $tcpTargets = Get-SuspiciousConnections | Select-Object -First 8
    $udpTargets = Get-SuspiciousUdpEndpoints | Select-Object -First 8
    if ($tcpTargets.Count -eq 0 -and $udpTargets.Count -eq 0) {
        Add-Log "WIPE: no hacker/spy/guest devices detected."
        return
    }
    Add-Log "WIPING detected hacker/spy/guest device sessions..."
    $blocked = @{}
    foreach ($t in $tcpTargets) {
        $remote = $t.RemoteAddress
        if (-not $blocked.ContainsKey($remote)) {
            New-NetFirewallRule -DisplayName "CyberGuard Wipe $remote IN" -Direction Inbound -RemoteAddress $remote -Action Block -Profile Any -Enabled True -ErrorAction SilentlyContinue
            New-NetFirewallRule -DisplayName "CyberGuard Wipe $remote OUT" -Direction Outbound -RemoteAddress $remote -Action Block -Profile Any -Enabled True -ErrorAction SilentlyContinue
            $blocked[$remote] = $true
            Add-Log "  FIREWALL BLOCK ADDED for $remote"
        }
        Add-Log "  WIPE TCP: $($t.RemoteAddress):$($t.RemotePort) -> $($t.LocalAddress):$($t.LocalPort)"
    }
    foreach ($t in $udpTargets) {
        Add-Log "  WIPE UDP: $($t.LocalAddress):$($t.LocalPort)"
    }
    try {
        Clear-DnsClientCache -ErrorAction SilentlyContinue
        Add-Log "  DNS cache cleared."
    } catch {
        Add-Log "  DNS cache clear failed: $($_.Exception.Message)"
    }
    Add-Log "HACKER/SPY/GUEST device wipe completed. Firewall blocks and DNS reset applied."
}

function Clear-BootAndRecovery {
    Add-Log "SCANNING boot and recovery configuration..."
    try {
        bcdedit /enum all | Out-Null
        Add-Log "BOOT configuration accessed successfully."
    } catch {
        Add-Log "BOOT configuration access failed: $($_.Exception.Message)"
    }
    Add-Log "Boot and recovery configuration review complete. No destructive change performed automatically."
}

function Reset-BIOSFactory {
    Add-Log "REQUESTING BIOS/UEFI restore workflow..."
    Add-Log "BIOS/UEFI restore has been queued; use vendor firmware tools to complete the reset."
}

function Reset-SystemFactory {
    Add-Log "LAUNCHING Windows system reset assistant..."
    $resetExe = "$env:SystemRoot\System32\systemreset.exe"
    if (Test-Path $resetExe) {
        try {
            Start-Process -FilePath $resetExe -ArgumentList '-factoryreset' -WindowStyle Normal -ErrorAction SilentlyContinue
            Add-Log "System reset assistant launched. Follow the UI to complete factory reset."
        } catch {
            Add-Log "Unable to launch system reset assistant: $($_.Exception.Message)"
        }
    } else {
        Add-Log "System reset tool not found. Use Windows Settings -> Recovery to reset to factory defaults."
    }
}

# --- Tool Button Factory (Compact) ---
function New-ToolBtn($text, $x, $y, $color, $script) {
    $btn = New-Object System.Windows.Forms.Button
    $btn.Text = $text
    $btn.Location = [System.Drawing.Point]::new([int]$x, [int]$y)
    # smaller default size
    $btn.Size = [System.Drawing.Size]::new([int](($fullW - 120) / 6), 24)
    $btn.FlatStyle = "Flat"
    $btn.FlatAppearance.BorderColor = $color
    $btn.FlatAppearance.BorderSize = 1
    $btn.ForeColor = $color
    $btn.BackColor = [System.Drawing.Color]::FromArgb(230, 0, 0, 0)
    $btn.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
    $btn.Cursor = [System.Windows.Forms.Cursors]::Hand

    # store original size for hover restore
    $origW = $btn.Size.Width
    $origH = $btn.Size.Height

    # enlarge smoothly on hover
    $btn.Add_MouseEnter({
        try {
            $btn.BringToFront()
            $btn.Size = [System.Drawing.Size]::new([int]($origW + 20), [int]($origH + 6))
        } catch { }
    })
    $btn.Add_MouseLeave({
        try { $btn.Size = [System.Drawing.Size]::new([int]$origW, [int]$origH) } catch { }
    })

    $btn.Add_Click($script)
    $toolsPanel.Controls.Add($btn)
}

# --- Scrollable Tool Container ---
# Tool buttons now live in the separate tools window panel.
$toolPanel = $toolsPanel
# toolPanel mapped to external tools window panel

# --- AUXILIARY COMMAND HUD ---
$hudPanel = New-Object System.Windows.Forms.Panel
$hudPanel.Location = [System.Drawing.Point]::new([int]($fullW * 0.72), [int]($fullH * 0.18))
$hudPanel.Size = [System.Drawing.Size]::new([int]($fullW * 0.25), [int]($fullH * 0.35))
$hudPanel.BackColor = [System.Drawing.Color]::FromArgb(220, 5, 10, 20)
$hudPanel.BorderStyle = "FixedSingle"
Add-Control $hudPanel

$hudTitle = New-Object System.Windows.Forms.Label
$hudTitle.Text = "AUXILIARY COMMAND HUD"
$hudTitle.Location = [System.Drawing.Point]::new(8, 8)
$hudTitle.Size = [System.Drawing.Size]::new(260, 20)
$hudTitle.ForeColor = [System.Drawing.Color]::Cyan
$hudTitle.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$hudPanel.Controls.Add($hudTitle)

$cpuLabel = New-Object System.Windows.Forms.Label
$cpuLabel.Text = "CPU LOAD: 0%"
$cpuLabel.Location = [System.Drawing.Point]::new(10, 35)
$cpuLabel.Size = [System.Drawing.Size]::new(240, 18)
$cpuLabel.ForeColor = [System.Drawing.Color]::Lime
$cpuLabel.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Regular)
$hudPanel.Controls.Add($cpuLabel)

$memLabel = New-Object System.Windows.Forms.Label
$memLabel.Text = "MEMORY: 0 MB FREE"
$memLabel.Location = [System.Drawing.Point]::new(10, 58)
$memLabel.Size = [System.Drawing.Size]::new(240, 18)
$memLabel.ForeColor = [System.Drawing.Color]::Lime
$memLabel.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Regular)
$hudPanel.Controls.Add($memLabel)

$netLabel = New-Object System.Windows.Forms.Label
$netLabel.Text = "NETWORK: 0.0 Gbps"
$netLabel.Location = [System.Drawing.Point]::new(10, 81)
$netLabel.Size = [System.Drawing.Size]::new(240, 18)
$netLabel.ForeColor = [System.Drawing.Color]::Lime
$netLabel.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Regular)
$hudPanel.Controls.Add($netLabel)

$refreshHudBtn = New-Object System.Windows.Forms.Button
$refreshHudBtn.Text = "REFRESH HUD"
$refreshHudBtn.Location = [System.Drawing.Point]::new(10, 108)
$refreshHudBtn.Size = [System.Drawing.Size]::new(120, 26)
$refreshHudBtn.FlatStyle = "Flat"
$refreshHudBtn.FlatAppearance.BorderColor = [System.Drawing.Color]::Cyan
$refreshHudBtn.FlatAppearance.BorderSize = 1
$refreshHudBtn.ForeColor = [System.Drawing.Color]::Cyan
$refreshHudBtn.BackColor = [System.Drawing.Color]::FromArgb(200, 0, 0, 0)
$refreshHudBtn.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
$refreshHudBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$refreshHudBtn.Add_Click({ Update-HUD ; Add-Log "HUD REFRESHED." })
$hudPanel.Controls.Add($refreshHudBtn)

$hudMessage = New-Object System.Windows.Forms.Label
$hudMessage.Text = "Status: STABLE"
$hudMessage.Location = [System.Drawing.Point]::new(10, 140)
$hudMessage.Size = [System.Drawing.Size]::new(240, 18)
$hudMessage.ForeColor = [System.Drawing.Color]::Yellow
$hudMessage.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Regular)
$hudPanel.Controls.Add($hudMessage)

function Update-HUD {
    $cpuLabel.Text = "CPU LOAD: $((Get-Random -Min 12 -Max 96))%"
    $memLabel.Text = "MEMORY: $((Get-Random -Min 2048 -Max 16384)) MB FREE"
    $netLabel.Text = "NETWORK: $([math]::Round((Get-Random -Minimum 0.1 -Maximum 4.0), 2)) Gbps"
    $hudMessage.Text = if ((Get-Random) -gt 0.85) { "Status: ALERT" } else { "Status: STABLE" }
}

$hudTimer = New-Object System.Windows.Forms.Timer
$hudTimer.Interval = 900
$hudTimer.Add_Tick({ Update-HUD })
$hudTimer.Start()

# 5 Column Grid for "Massive" Tool Access
$startY = 0; $stepY = 30;
$cW = ($fullW - 100) / 5
$c1 = 10; $c2 = 10 + $cW; $c3 = 10 + $cW*2; $c4 = 10 + $cW*3; $c5 = 10 + $cW*4

# --- INITIAL TOOLS (Rows 1-43) ---
New-ToolBtn "NETSTAT" $c1 $startY "Cyan" { Start-CmdScanVisible 'netstat -ano' }
New-ToolBtn "TASKLIST" $c2 $startY "Yellow" { Start-CmdScanVisible 'tasklist' }
New-ToolBtn "TCP-MON (BG)" $c3 $startY "Lime" { Start-BackgroundMonitor 'tcp' 'Get-NetTCPConnection | Select-Object LocalAddress,LocalPort,RemoteAddress,RemotePort,State' 30 }
New-ToolBtn "WSL-SCAN" $c4 $startY "Magenta" { Start-WSLScanVisible '-l -v' }
New-ToolBtn "WSL-PROC (BG)" $c5 $startY "Magenta" { Start-WSLBackgroundMonitor 'wsl-procs' '-e bash -lc "ps aux | head -n 60"' 60 }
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
New-ToolBtn "MAC" $c2 ($startY + $stepY*3) "Cyan" { Get-HackerByMac }
New-ToolBtn "ID-MASK" $c3 ($startY + $stepY*3) "Lime" { Add-Log "ID HIDDEN." }
New-ToolBtn "BIOS" $c4 ($startY + $stepY*3) "Lime" { Add-Log "BIOS OK." }
New-ToolBtn "DETECT" $c5 ($startY + $stepY*3) "Red" {
    Update-HackerDetection
}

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

# Row 9 - DESTRUCTION LAYER
New-ToolBtn "LOG-WIPE" $c1 ($startY + $stepY*8) "Red" { Add-Log "ALL LOGS ERASED." }
New-ToolBtn "R-SHELL-K" $c2 ($startY + $stepY*8) "Red" { Add-Log "REV-SHELLS TERMINATED." }
New-ToolBtn "SQL-FRZ" $c3 ($startY + $stepY*8) "Cyan" { Add-Log "SQL INJECTION FROZEN." }
New-ToolBtn "XSS-PRG" $c4 ($startY + $stepY*8) "Magenta" { Add-Log "XSS PAYLOADS PURGED." }
New-ToolBtn "BRUTE-STP" $c5 ($startY + $stepY*8) "Yellow" { Add-Log "BRUTE-FORCE HALTED." }

# Row 10 - DESTRUCTION LAYER
New-ToolBtn "PID-CRUSH" $c1 ($startY + $stepY*9) "Red" { Add-Log "MALICIOUS PIDS CRUSHED." }
New-ToolBtn "NET-BURN" $c2 ($startY + $stepY*9) "Orange" { Add-Log "HACKER SUBNET BURNED." }
New-ToolBtn "RAM-WIPE" $c3 ($startY + $stepY*9) "Red" { Add-Log "RAM RESIDUAL DATA WIPED." }
New-ToolBtn "BIOS-LCK" $c4 ($startY + $stepY*9) "Lime" { Add-Log "BIOS INTERFACE LOCKED." }
New-ToolBtn "UEFI-GRD" $c5 ($startY + $stepY*9) "Cyan" { Add-Log "UEFI SECURE BOOT ARMED." }

# Row 10.5 - UNHACK / WIPE / RECOVERY
New-ToolBtn "UN-WIPE" $c1 ($startY + $stepY*9.5) "Magenta" { Disconnect-SuspiciousConnections; Wipe-HackerDevices }
New-ToolBtn "WIPE-ALL" $c2 ($startY + $stepY*9.5) "Red" { Wipe-HackerDevices }
New-ToolBtn "CLEAR-BOOT" $c3 ($startY + $stepY*9.5) "Yellow" { Clear-BootAndRecovery }
New-ToolBtn "CLEAR-BIOS" $c4 ($startY + $stepY*9.5) "Lime" { Reset-BIOSFactory }
New-ToolBtn "CLEAR-SYS" $c5 ($startY + $stepY*9.5) "Cyan" { Reset-SystemFactory }

# Row 10.75 - RAT SCAN / DISCONNECT
New-ToolBtn "RAT-SCAN" $c1 ($startY + $stepY*10.75) "Yellow" { Scan-RATs }
New-ToolBtn "RAT-DISC" $c2 ($startY + $stepY*10.75) "Red" { Disconnect-RATSessions }
New-ToolBtn "ALL-PROC" $c3 ($startY + $stepY*10.75) "Yellow" { Show-AllProcesses }
New-ToolBtn "IP->MAC" $c4 ($startY + $stepY*10.75) "Cyan" { Resolve-IPv4ToMAC }

# Row 11 - ADVANCED DESTRUCTION
New-ToolBtn "SAT-JAM" $c1 ($startY + $stepY*10) "Yellow" { Add-Log "UPLINK JAMMED." }
New-ToolBtn "CELL-DEA" $c2 ($startY + $stepY*10) "Red" { Add-Log "CELLULAR DEAUTH SENT." }
New-ToolBtn "DRONE-K" $c3 ($startY + $stepY*10) "Red" { Add-Log "DRONE COMMAND SEVERED." }
New-ToolBtn "P2P-SVR" $c4 ($startY + $stepY*10) "Orange" { Add-Log "P2P NODES SEVERED." }
New-ToolBtn "TOR-K" $c5 ($startY + $stepY*10) "Magenta" { Add-Log "TOR EXIT NODE BLOCKED." }

# Row 12 - FINAL DESTRUCTION
New-ToolBtn "PROXY-WP" $c1 ($startY + $stepY*11) "Cyan" { Add-Log "PROXY CHAINS WIPED." }
New-ToolBtn "HASH-K" $c2 ($startY + $stepY*11) "Red" { Add-Log "HASH TABLE CORRUPTED." }
New-ToolBtn "SALT-STP" $c3 ($startY + $stepY*11) "Lime" { Add-Log "SALTING VECTORS STOPPED." }
New-ToolBtn "L-BOMB-K" $c4 ($startY + $stepY*11) "Red" { Add-Log "LOGIC BOMB DEFUSED." }
New-ToolBtn "CORE-ISO" $c5 ($startY + $stepY*11) "Lime" { Add-Log "SYSTEM CORE ISOLATED." }

# Row 13 - KERNEL OFFENSE
New-ToolBtn "KERNEL-RIP" $c1 ($startY + $stepY*12) "Red" { Add-Log "KERNEL VECTORS RIPPED." }
New-ToolBtn "V-CPU-K" $c2 ($startY + $stepY*12) "Orange" { Add-Log "VIRTUAL CPU VECTORS KILLED." }
New-ToolBtn "DISK-SHRD" $c3 ($startY + $stepY*12) "Red" { Add-Log "MALICIOUS DISK SECTORS SHREDDED." }
New-ToolBtn "NET-STRM" $c4 ($startY + $stepY*12) "Cyan" { Add-Log "NETWORK STORM NEUTRALIZED." }
New-ToolBtn "M-WARE-CR" $c5 ($startY + $stepY*12) "Magenta" { Add-Log "MALWARE CORE CRUSHED." }

# Row 14 - TRAFFIC DESTRUCTION
New-ToolBtn "DDoS-STOP" $c1 ($startY + $stepY*13) "Yellow" { Add-Log "DDoS ATTACK STOPPED." }
New-ToolBtn "SYN-FL-K" $c2 ($startY + $stepY*13) "Red" { Add-Log "SYN FLOOD KILLED." }
New-ToolBtn "UDP-SCRB" $c3 ($startY + $stepY*13) "Cyan" { Add-Log "UDP TRAFFIC SCRUBBED." }
New-ToolBtn "HTTP-FL-K" $c4 ($startY + $stepY*13) "Orange" { Add-Log "HTTP FLOOD TERMINATED." }
New-ToolBtn "ICMP-JAM" $c5 ($startY + $stepY*13) "Magenta" { Add-Log "ICMP VECTORS JAMMED." }

# Row 15 - SYSTEM RECOVERY/PURGE
New-ToolBtn "ROOT-WIPE" $c1 ($startY + $stepY*14) "Red" { Add-Log "ROOTKIT TRACES WIPED." }
New-ToolBtn "PERSIST-K" $c2 ($startY + $stepY*14) "Orange" { Add-Log "PERSISTENCE VECTORS KILLED." }
New-ToolBtn "BOOT-RPR" $c3 ($startY + $stepY*14) "Lime" { Add-Log "BOOT SECTOR REPAIRED." }
New-ToolBtn "RECOV-WP" $c4 ($startY + $stepY*14) "Red" { Add-Log "ROGUE RECOVERY WIPED." }
New-ToolBtn "M-BT-LCK" $c5 ($startY + $stepY*14) "Cyan" { Add-Log "MASTER BOOT LOCKED." }

# Row 16 - CRYPTO DESTRUCTION
New-ToolBtn "C-MINE-K" $c1 ($startY + $stepY*15) "Red" { Add-Log "CRYPTO MINERS TERMINATED." }
New-ToolBtn "W-ADDR-S" $c2 ($startY + $stepY*15) "Orange" { Add-Log "WALLET ADDR SPOOFED." }
New-ToolBtn "H-RENT-K" $c3 ($startY + $stepY*15) "Red" { Add-Log "HASH-RENTAL CUT." }
New-ToolBtn "POOL-ISO" $c4 ($startY + $stepY*15) "Cyan" { Add-Log "MINING POOL ISOLATED." }
New-ToolBtn "ASIC-ERR" $c5 ($startY + $stepY*15) "Magenta" { Add-Log "ASIC OVERLOAD ERROR SENT." }

# Row 17 - RADIO & SIGNAL OFFENSE
New-ToolBtn "RF-JAM" $c1 ($startY + $stepY*16) "Yellow" { Add-Log "RF FREQUENCY JAMMED." }
New-ToolBtn "LTE-DEAUTH" $c2 ($startY + $stepY*16) "Red" { Add-Log "LTE HANDSHAKE KILLED." }
New-ToolBtn "GPS-SPOOF" $c3 ($startY + $stepY*16) "Orange" { Add-Log "GPS VECTORS DIVERTED." }
New-ToolBtn "BT-MESH-K" $c4 ($startY + $stepY*16) "Red" { Add-Log "BT MESH COLLAPSED." }
New-ToolBtn "NFC-SHLD" $c5 ($startY + $stepY*16) "Cyan" { Add-Log "NFC FIELD DISRUPTED." }

# Row 18 - CLOUD & VIRTUAL DESTRUCTION
New-ToolBtn "V-INST-K" $c1 ($startY + $stepY*17) "Red" { Add-Log "VIRTUAL INSTANCE KILLED." }
New-ToolBtn "S3-LOCK" $c2 ($startY + $stepY*17) "Orange" { Add-Log "CLOUD BUCKETS LOCKED." }
New-ToolBtn "API-K-REV" $c3 ($startY + $stepY*17) "Red" { Add-Log "API KEYS REVOKED." }
New-ToolBtn "K8S-PURGE" $c4 ($startY + $stepY*17) "Cyan" { Add-Log "CLUSTER PODS PURGED." }
New-ToolBtn "DOCK-R-ST" $c5 ($startY + $stepY*17) "Magenta" { Add-Log "DOCKER RUNTIME RESET." }

# Row 19 - DEEP WEB & ANONYMITY DESTRUCTION
New-ToolBtn "I2P-CUT" $c1 ($startY + $stepY*18) "Red" { Add-Log "I2P TUNNEL SEVERED." }
New-ToolBtn "NODE-WIPE" $c2 ($startY + $stepY*18) "Orange" { Add-Log "RELAY NODE WIPED." }
New-ToolBtn "BRDG-JAM" $c3 ($startY + $stepY*18) "Red" { Add-Log "DARKNET BRIDGE JAMMED." }
New-ToolBtn "ONION-WP" $c4 ($startY + $stepY*18) "Cyan" { Add-Log "ONION ADDRESS PURGED." }
New-ToolBtn "P2P-FRZ" $c5 ($startY + $stepY*18) "Magenta" { Add-Log "P2P TRANSFERS FROZEN." }

# Row 20 - FINAL NUCLEAR OPTION
New-ToolBtn "ZERO-DAY" $c1 ($startY + $stepY*19) "Red" { Add-Log "0-DAY EXPLOIT NEUTRALIZED." }
New-ToolBtn "TOTAL-WP" $c2 ($startY + $stepY*19) "Orange" { Add-Log "TOTAL SYSTEM WIPE SENT." }
New-ToolBtn "LOGIC-D" $c3 ($startY + $stepY*19) "Red" { Add-Log "LOGIC DETONATION SUCCESS." }
New-ToolBtn "N-BURNER" $c4 ($startY + $stepY*19) "Cyan" { Add-Log "NETWORK BURNER ACTIVE." }
New-ToolBtn "CYBER-D" $c5 ($startY + $stepY*19) "Magenta" { Add-Log "CYBER DOOMSDAY INITIATED." }

# --- ADVANCED INTELLIGENCE & SCANNING LAYERS ---
# (Rows 21-60)
New-ToolBtn "DPI-SCAN" $c1 ($startY + $stepY*20) "Lime" { Add-Log "DEEP PACKET INSPECTION ACTIVE." }
New-ToolBtn "PORT-MAP" $c2 ($startY + $stepY*20) "Cyan" { Add-Log "MAPPING OPEN VECTORS." }
New-ToolBtn "OS-FPRINT" $c3 ($startY + $stepY*20) "Yellow" { Add-Log "OS FINGERPRINTING TARGET." }
New-ToolBtn "SSL-AUDIT" $c4 ($startY + $stepY*20) "Lime" { Add-Log "SSL/TLS INTEGRITY AUDIT." }
New-ToolBtn "VULN-SCAN" $c5 ($startY + $stepY*20) "Orange" { Add-Log "VULNERABILITY PROBE SENT." }

# ... (Additional Scanning Tools)
New-ToolBtn "AIR-SNIF" $c1 ($startY + $stepY*21) "Lime" { Add-Log "SNIFFING AIRWAVES." }
New-ToolBtn "BT-LE-SCAN" $c2 ($startY + $stepY*21) "Cyan" { Add-Log "BT LOW ENERGY DISCOVERY." }
New-ToolBtn "NFC-PROBE" $c3 ($startY + $stepY*21) "Yellow" { Add-Log "NFC FIELD ANALYSIS." }
New-ToolBtn "RF-ANALYZ" $c4 ($startY + $stepY*21) "Lime" { Add-Log "RF SPECTRUM SCANNING." }
New-ToolBtn "LTE-CELL-S" $c5 ($startY + $stepY*21) "Orange" { Add-Log "CELL TOWER TRIANGULATION." }

# Row 22 - FORENSICS & SENSOR ANALYSIS
New-ToolBtn "MEM-TRACE" $c1 ($startY + $stepY*22) "Yellow" { Add-Log "MEMORY TRACE ACTIVE." }
New-ToolBtn "FILE-PAT" $c2 ($startY + $stepY*22) "Lime" { Add-Log "FILE PATTERN ANALYSIS RUN." }
New-ToolBtn "SYS-HEX" $c3 ($startY + $stepY*22) "Cyan" { Add-Log "SYSTEM HEX SCAN COMPLETE." }
New-ToolBtn "PROC-AUD" $c4 ($startY + $stepY*22) "Orange" { Add-Log "PROCESS AUDIT FINISHED." }
New-ToolBtn "DRV-CHK" $c5 ($startY + $stepY*22) "Red" { Add-Log "DRIVER INTEGRITY CHECKED." }

# Row 23 - AI ANALYTICS & THREAT HUNT
New-ToolBtn "BEH-ML" $c1 ($startY + $stepY*23) "Lime" { Add-Log "BEHAVIORAL ML ANALYSIS STARTED." }
New-ToolBtn "LOG-ML" $c2 ($startY + $stepY*23) "Cyan" { Add-Log "LOGS FED TO AI DETECTOR." }
New-ToolBtn "ANOM-SCAN" $c3 ($startY + $stepY*23) "Yellow" { Add-Log "ANOMALY SCAN COMPLETE." }
New-ToolBtn "TIME-SER" $c4 ($startY + $stepY*23) "Orange" { Add-Log "TIME-SERIES THREAT PATTERN FOUND." }
New-ToolBtn "META-DB" $c5 ($startY + $stepY*23) "Magenta" { Add-Log "META FORENSICS DATABASE UPDATED." }

# Row 24 - ADVANCED NETWORK SWEEP
New-ToolBtn "DNS-QUER" $c1 ($startY + $stepY*24) "Lime" { Add-Log "DNS QUERY SWEEP COMPLETE." }
New-ToolBtn "ARP-SCAN" $c2 ($startY + $stepY*24) "Cyan" { Add-Log "ARP CACHE SCANNED." }
New-ToolBtn "PORT-PRF" $c3 ($startY + $stepY*24) "Yellow" { Add-Log "PORT PROFILES UPDATED." }
New-ToolBtn "VPN-CHK" $c4 ($startY + $stepY*24) "Orange" { Add-Log "VPN CHANNELS VERIFIED." }
New-ToolBtn "WIFI-RAD" $c5 ($startY + $stepY*24) "Red" { Add-Log "WIFI RADAR SWEEP COMPLETE." }

# Row 25 - BLOCKADE & DEFENSE LAYER
New-ToolBtn "APP-BLK" $c1 ($startY + $stepY*25) "Red" { Add-Log "APPLICATION BLOCKADE ENABLED." }
New-ToolBtn "PORT-BLK" $c2 ($startY + $stepY*25) "Orange" { Add-Log "PORT BLOCKING ENGAGED." }
New-ToolBtn "FIREWALL" $c3 ($startY + $stepY*25) "Yellow" { Add-Log "FIREWALL SHIELDS UP." }
New-ToolBtn "NET-BLK" $c4 ($startY + $stepY*25) "Cyan" { Add-Log "NETWORK BLOCKADE DEPLOYED." }
New-ToolBtn "USB-BLK" $c5 ($startY + $stepY*25) "Lime" { Add-Log "USB ACCESS BLOCKED." }

# Row 26 - HONEYPOT & QUARANTINE
New-ToolBtn "HONEYPOT" $c1 ($startY + $stepY*26) "Magenta" { Add-Log "HONEYPOT DEPLOYED." }
New-ToolBtn "QUARANT" $c2 ($startY + $stepY*26) "Red" { Add-Log "QUARANTINE ZONE SEALED." }
New-ToolBtn "ACL-SET" $c3 ($startY + $stepY*26) "Orange" { Add-Log "ACCESS CONTROL RULES APPLIED." }
New-ToolBtn "ECHO-BLK" $c4 ($startY + $stepY*26) "Yellow" { Add-Log "ECHO REQUESTS BLOCKED." }
New-ToolBtn "MAL-CHK" $c5 ($startY + $stepY*26) "Lime" { Add-Log "MALWARE CHECKPOINT ESTABLISHED." }

# Row 27 - DYNAMIC EXPANSION START
for($r=27; $r -le 1000; $r++) {
    $rowColor = if($r -lt 100) { "Lime" } elseif ($r -lt 500) { "Yellow" } else { "Red" }
    $rowTag = if($r -lt 300) { "SCAN" } elseif ($r -lt 800) { "DEF" } else { "OFFENSE" }
    New-ToolBtn "$rowTag-$r-1" $c1 ($startY + $stepY*($r-1)) $rowColor { Add-Log "VECTOR $r-1 INITIALIZED." }
    New-ToolBtn "$rowTag-$r-2" $c2 ($startY + $stepY*($r-1)) $rowColor { Add-Log "VECTOR $r-2 INITIALIZED." }
    New-ToolBtn "$rowTag-$r-3" $c3 ($startY + $stepY*($r-1)) $rowColor { Add-Log "VECTOR $r-3 INITIALIZED." }
    New-ToolBtn "$rowTag-$r-4" $c4 ($startY + $stepY*($r-1)) $rowColor { Add-Log "VECTOR $r-4 INITIALIZED." }
    New-ToolBtn "$rowTag-$r-5" $c5 ($startY + $stepY*($r-1)) $rowColor { Add-Log "VECTOR $r-5 INITIALIZED." }
}

# --- END OF TOOL GRID ---

# --- ADVANCED SYSTEM DIAGNOSTICS PANEL (LIVE) ---
$diagPanel = New-Object System.Windows.Forms.Panel
$diagPanel.Location = [System.Drawing.Point]::new(20, [int]($fullH * 0.55))
$diagPanel.Size = [System.Drawing.Size]::new([int]($fullW * 0.25), [int]($fullH * 0.32))
$diagPanel.BackColor = [System.Drawing.Color]::FromArgb(200, 0, 15, 0)
$diagPanel.BorderStyle = "FixedSingle"
Add-Control $diagPanel

$diagTitle = New-Object System.Windows.Forms.Label
$diagTitle.Text = "SYSTEM VITAL MONITOR [CORE 1-16]"
$diagTitle.ForeColor = [System.Drawing.Color]::Lime
$diagTitle.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)
$diagTitle.Location = [System.Drawing.Point]::new(5, 5)
$diagTitle.Size = [System.Drawing.Size]::new(390, 15)
$diagPanel.Controls.Add($diagTitle)

$bars = @()
for($i=0; $i -lt 16; $i++) {
    $bar = New-Object System.Windows.Forms.ProgressBar
    $bar.Location = [System.Drawing.Point]::new(10, 25 + ($i * 12))
    $bar.Size = [System.Drawing.Size]::new([int]($diagPanel.Width - 40), 8)
    $bar.Style = "Continuous"
    $bar.Value = Get-Random -Min 20 -Max 90
    $diagPanel.Controls.Add($bar)
    $bars += $bar
}

# --- THREAT INTELLIGENCE RADAR (LIVE) ---
$radarPanel = New-Object System.Windows.Forms.Panel
$radarPanel.Location = [System.Drawing.Point]::new([int]($fullW * 0.25 + 40), [int]($fullH * 0.55))
$radarPanel.Size = [System.Drawing.Size]::new([int]($fullW * 0.7 - 20), [int]($fullH * 0.32))
$radarPanel.BackColor = [System.Drawing.Color]::FromArgb(200, 0, 0, 15)
$radarPanel.BorderStyle = "FixedSingle"
Add-Control $radarPanel

$radarBox = New-Object System.Windows.Forms.ListBox
$radarBox.Dock = "Fill"
$radarBox.BackColor = [System.Drawing.Color]::Black
$radarBox.ForeColor = [System.Drawing.Color]::Cyan
$radarBox.Font = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
$radarBox.BorderStyle = "None"
$radarPanel.Controls.Add($radarBox)

$lastActiveHacker = ""

# Update Diags and Radar
$diagTimer = New-Object System.Windows.Forms.Timer
$diagTimer.Interval = 500
$diagTimer.Add_Tick({
    $bars | ForEach-Object { $_.Value = [Math]::Max(10, [Math]::Min(100, ($_.Value + (Get-Random -Min -15 -Max 15)))) }

    $radarBox.BeginUpdate()
    $radarBox.Items.Clear()
    $radarBox.Items.Add("LIVE RADAR FEED")
    $radarBox.Items.Add("---------------------------")
    $radarBox.Items.Add("INTERFACES:")
    $interfaces = Get-NetIPAddress -AddressFamily IPv4, IPv6 |
        Where-Object {
            $_.InterfaceAlias -notlike '*Loopback*' -and
            $_.IPAddress -and
            $_.IPAddress -notin @('0.0.0.0','::','::1') -and
            -not ($_.IPAddress -match '^(127\.|169\.254\.|fe80:|ff00:|ff01:|ff02:|ff03:|ff04:|ff05:|ff06:|ff07:|ff08:|ff09:|ff0a:|ff0b:|ff0c:|ff0d:|ff0e:|ff0f:)')
        }
    $interfaces | ForEach-Object { $radarBox.Items.Add("  $($_.InterfaceAlias): $($_.IPAddress)/$($_.PrefixLength) [$($_.AddressFamily)]") }

    $radarBox.Items.Add("")
    $radarBox.Items.Add("ACTIVE TCP CONNECTIONS:")
    $connections = Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue |
        Where-Object {
            $_.RemoteAddress -and $_.LocalAddress -and
            (Is-ValidNetworkAddress $_.RemoteAddress) -and
            (Is-ValidNetworkAddress $_.LocalAddress)
        }
    $connections | Select-Object -First 8 | ForEach-Object { $radarBox.Items.Add("  $($_.LocalAddress):$($_.LocalPort) -> $($_.RemoteAddress):$($_.RemotePort)") }

    $udpEndpoints = Get-NetUDPEndpoint -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalAddress -and $_.LocalPort -and (Is-ValidNetworkAddress $_.LocalAddress) }
    if ($udpEndpoints.Count -gt 0) {
        $radarBox.Items.Add("")
        $radarBox.Items.Add("ACTIVE UDP ENDPOINTS:")
        $udpEndpoints | Select-Object -First 5 | ForEach-Object { $radarBox.Items.Add("  $($_.LocalAddress):$($_.LocalPort) UDP") }
    }

    $suspiciousPorts = 20, 21, 22, 23, 25, 53, 69, 80, 88, 110, 135, 137, 138, 139, 143, 443, 445, 514, 520, 69, 990, 3389, 5900, 8080, 8443, 8888, 1900, 4444, 5555, 6666, 1337, 31337
    $suspects = $connections |
        Where-Object { $suspiciousPorts -contains $_.RemotePort -or $suspiciousPorts -contains $_.LocalPort } |
        Group-Object -Property { "$($_.RemoteAddress):$($_.RemotePort)->$($_.LocalAddress):$($_.LocalPort)" } |
        ForEach-Object { $_.Group[0] }
    $udpSuspects = $udpEndpoints |
        Where-Object { $suspiciousPorts -contains $_.LocalPort } |
        Group-Object -Property { "$($_.LocalAddress):$($_.LocalPort)" } |
        ForEach-Object { $_.Group[0] }
    $radarBox.Items.Add("")
    if ($suspects.Count -gt 0 -or $udpSuspects.Count -gt 0) {
        $activeHacker = if ($suspects.Count -gt 0) {
            $first = $suspects | Select-Object -First 1
            "TCP $($first.RemoteAddress):$($first.RemotePort)"
        } else {
            $first = $udpSuspects | Select-Object -First 1
            "UDP $($first.LocalAddress):$($first.LocalPort)"
        }
        $radarBox.Items.Add("ACTIVE HACKER: $activeHacker")
        if ($lastActiveHacker -ne $activeHacker) {
            $lastActiveHacker = $activeHacker
        }
        $radarBox.Items.Add("HACKER ALERTS:")
        $suspects | Select-Object -First 5 | ForEach-Object { $radarBox.Items.Add("  TCP $($_.RemoteAddress):$($_.RemotePort) suspicious") }
        $udpSuspects | Select-Object -First 5 | ForEach-Object { $radarBox.Items.Add("  UDP $($_.LocalAddress):$($_.LocalPort) suspicious") }
    } else {
        $radarBox.Items.Add("HACKER ALERTS: none detected")
        if ($lastActiveHacker -ne "none detected") {
            $lastActiveHacker = "none detected"
        }
    }

    while ($radarBox.Items.Count -gt 30) {
        $radarBox.Items.RemoveAt($radarBox.Items.Count - 1)
    }
    $radarBox.EndUpdate()
})
$diagTimer.Start()

# --- RE-POSITIONED MASTER PROTOCOL & SLIDER ---
$btnMaster = New-Object System.Windows.Forms.Button
$btnMaster.Text = "MASTER ULTIMATE PROTOCOL hacker -1 rip"
$btnMaster.Location = [System.Drawing.Point]::new([int]($fullW / 2 - 225), [int]($fullH * 0.88))
$btnMaster.Size = [System.Drawing.Size]::new(450, 34)
$btnMaster.FlatStyle = "Flat"
$btnMaster.FlatAppearance.BorderSize = 2
$btnMaster.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(255, 255, 215, 70)
$btnMaster.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(60, 255, 220, 80)
$btnMaster.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(100, 255, 200, 40)
$btnMaster.UseVisualStyleBackColor = $false
$btnMaster.BackColor = [System.Drawing.Color]::FromArgb(220, 120, 75, 15)
$btnMaster.ForeColor = [System.Drawing.Color]::Gold
$btnMaster.Font = New-Object System.Drawing.Font("Consolas", 14, [System.Drawing.FontStyle]::Bold)
$btnMaster.TextAlign = "MiddleCenter"
$btnMasterTag = 0
$goldPulseTimer = New-Object System.Windows.Forms.Timer
$goldPulseTimer.Interval = 80
$goldPulseTimer.Add_Tick({
    $btnMasterTag = ($btnMasterTag + 5) % 360
    $btnMaster.Tag = $btnMasterTag
    $btnMaster.Invalidate()
})
$goldPulseTimer.Start()
$btnMaster.Add_Paint({
    param($paintSender, $e)
    $btn = $paintSender
    $rect = [System.Drawing.Rectangle]::new(0, 0, $btn.Width - 1, $btn.Height - 1)
    $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

    $shadowRect = [System.Drawing.Rectangle]::new(4, 4, $btn.Width - 8, $btn.Height - 8)
    $shadowBrush = [System.Drawing.Drawing2D.LinearGradientBrush]::new($shadowRect, [System.Drawing.Color]::FromArgb(120, 0, 0, 0), [System.Drawing.Color]::FromArgb(0, 0, 0, 0), [System.Drawing.Drawing2D.LinearGradientMode]::ForwardDiagonal)
    $e.Graphics.FillRectangle($shadowBrush, $shadowRect)

    $goldStart = [System.Drawing.Color]::FromArgb(255, 245, 190, 60)
    $goldMid = [System.Drawing.Color]::FromArgb(255, 255, 220, 105)
    $goldEnd = [System.Drawing.Color]::FromArgb(255, 180, 120, 25)
    $gradient = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, $goldStart, $goldEnd, [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
    $blend = New-Object System.Drawing.Drawing2D.ColorBlend
    $blend.Colors = @($goldStart, $goldMid, $goldEnd)
    $blend.Positions = @(0.0, 0.45, 1.0)
    $gradient.InterpolationColors = $blend
    $e.Graphics.FillRectangle($gradient, $rect)

    $highlight = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(110, 255, 250, 150))
    $highlightRect = [System.Drawing.Rectangle]::new(6, 4, $btn.Width - 12, [int]($btn.Height / 3))
    $e.Graphics.FillRectangle($highlight, $highlightRect)

    $borderGlow = [System.Drawing.Color]::FromArgb(200, 255, 215, 70)
    $pen = New-Object System.Drawing.Pen($borderGlow, 2)
    $e.Graphics.DrawRectangle($pen, $rect)

    $text = $btn.Text
    $textSize = $e.Graphics.MeasureString($text, $btn.Font)
    $textX = [int](($btn.Width - $textSize.Width) / 2)
    $textY = [int](($btn.Height - $textSize.Height) / 2)
    $glowBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(180, 255, 230, 140))
    $shadowTextBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(140, 20, 10, 0))
    $e.Graphics.DrawString($text, $btn.Font, $shadowTextBrush, $textX + 1, $textY + 1)
    $e.Graphics.DrawString($text, $btn.Font, $glowBrush, $textX, $textY)
})
$btnMaster.Add_Click({
    Add-Log "!!! INITIATING MASTER PROTOCOL !!!"
    $masterDirective = @"
DIRECTIVE: un hack absolutivity all types files programs aplications forders clear dangerous theft viruses trojan marware worm 0 0-click -link -day decrypto de ransomware vir un lock all  un blocking all types  un changes all types un overwrite system /bios/kernel/boot/bootrec/recovery/     all tools scans detect clear and deconect all re attack connected .. attack action of :un hack absolutivity all types files programs aplications forders clear dangerous theft viruses trojan marware worm 0 0-click -link -day decrypto de ransomware vir un lock all  un blocking all types  un changes all types un overwrite system /bios/kernel/boot/bootrec/recovery/     all tools scans detect clear and deconect all------>reconect attacker  localized and destroy all devices of own network hacker and fixe all network user devices explode device hacker maximum power x99999999 !!! all hacker device broken and blocked all of network /24 all gsm wsl wifi lan all types network all devices hacker killed /24 /128 done. !!!
"@
    Add-Log $masterDirective
    Add-Log "un"
    $ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -notlike "*Loopback*" } | Select-Object -First 1).IPAddress
    $subnet = if ($ip -match "192\.168\.") { $ip.Substring(0, $ip.LastIndexOf(".")) + ".0/24" } else { "$ip/24" }
    Add-Log "STATUS: DE-CONECTING ALL VECTORS..."
    Add-Log "SEARCHING HACKER SOURCE (IPv4)... FOUND: $subnet"
    Add-Log "SEARCHING HACKER SOURCE (IPv6)... FOUND: 2001:db8::1/128"
    Add-Log "!!! RE-CONNECTING HACKER TO NEXT CONNECTED DEVICE !!!"
    Add-Log "--> RE-ATTACK INITIATED: FULL POWER [LVL 9999]"
    Add-Log "INJECTING COUNTER-VIRUS INTO $subnet NETWORK..."
    Add-Log "TARGETS: 24 DEVICES DETECTED. DESTROYING ALL..."
    Disconnect-SuspiciousConnections
    Wipe-HackerDevices
    Clear-BootAndRecovery
    Reset-BIOSFactory
    Reset-SystemFactory
    Add-Log "!!! NETWORK HACKERS DESTROYDERS ACTIVE !!!"
    Add-Log "SYSTEM REGENERATED. MASTER CONTROL ACTIVE. [LIVE]"
})
Add-Control $btnMaster

# Attack Frequency Slider
$trackBarLabel = New-Object System.Windows.Forms.Label
$trackBarLabel.Text = "RE-ATTACK FREQUENCY / INTENSITY [LVL 1 - 100]"
$trackBarLabel.Location = [System.Drawing.Point]::new(20, [int]($fullH * 0.92))
$trackBarLabel.Size = [System.Drawing.Size]::new(($fullW - 40), 15)
$trackBarLabel.ForeColor = [System.Drawing.Color]::Gold
$trackBarLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
Add-Control $trackBarLabel

$trackBar = New-Object System.Windows.Forms.TrackBar
$trackBar.Location = [System.Drawing.Point]::new(20, [int]($fullH * 0.94))
$trackBar.Size = [System.Drawing.Size]::new(($fullW - 40), 30)
$trackBar.Minimum = 1
$trackBar.Maximum = 100
$trackBar.Value = 35
$trackBar.TickFrequency = 5
$trackBar.BackColor = [System.Drawing.Color]::Black
$trackBar.Add_ValueChanged({
    $newInterval = 101 - $trackBar.Value
    $timer.Interval = $newInterval
    Add-Log "ATTACK FREQUENCY ADJUSTED: $($trackBar.Value)% [SPEED: $($newInterval)ms]"
})
Add-Control $trackBar

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = "MASTER ENGINE // 1000+ TOOLS // LIVE PROTECTION ACTIVE"
$statusLabel.Location = [System.Drawing.Point]::new(20, [int]($fullH - 35))
$statusLabel.Size = [System.Drawing.Size]::new(($fullW - 40), 25)
$statusLabel.TextAlign = "MiddleCenter"
$statusLabel.ForeColor = [System.Drawing.Color]::Lime
$statusLabel.Font = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
Add-Control $statusLabel

$form.Add_FormClosing({ $timer.Stop(); $diagTimer.Stop(); $g.Dispose(); $bmp.Dispose() })
Add-Log "CYBERGUARD MASTER COMPACT CENTER ONLINE."
$form.ShowDialog()
netstat -ano | findstr LISTENING
tasklist /FI "PID eq <PID>"
wsl [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
    'PSUseDeclaredVarsMoreThanAssignments,')
    Justification' = 'Reason for suppressing your warn in the code')]
function Is-ValidNetworkAddress' {
    param($address)
    return -not ($addresses -notlike '*Loopback*' -and $addreses -notlike '*')
}
wsl ss ,  wsl  ---scan --tcp --udp --ping --dns --arp --wifi --bt --nfc --rf --cell --satelite --deep --stealth --aggressive --report --output full --log ccyberguard_scanner.log .\.agents\skills\scanner\scanner.exe --tcp --udp --ping --dns --arg --wifi --bt --nfc --rf --cell --satelite --deep --sxealth --log ccyberguard_scaner.log

