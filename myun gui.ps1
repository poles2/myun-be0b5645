Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- Intelligence & Network Functions ---

function Get-PublicIp {
    try {
        return (Invoke-RestMethod -Uri "https://api.ipify.org" -Method Get -TimeoutSec 3).ToString().Trim()
    } catch {
        return $null
    }
}

function Get-PublicLocation {
    param([string]$Ip)

    if ([string]::IsNullOrWhiteSpace($Ip)) {
        return $null
    }

    try {

        $response = Invoke-WebRequest `
            -Uri "http://ip-api.com/line/$Ip?fields=city,country" `
            -UseBasicParsing `
            -TimeoutSec 3

        $parts = $response.Content -split "`r?`n" |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

        if ($parts.Count -gt 0) {
            return ($parts -join ", ").Trim()
        }

    } catch {}

    return $null
}

function Disconnect-WSLConnection {

    param(
        [string]$Ip,
        [string]$Port
    )

    if (-not (Get-Command wsl -ErrorAction SilentlyContinue)) {
        return $false
    }

    try {

        if ($Ip -and $Port) {

            wsl sudo ss -K dst $Ip dport = $Port | Out-Null

        }
        elseif ($Ip) {

            wsl sudo ss -K dst $Ip | Out-Null
        }

        return $true

    } catch {

        return $false
    }
}

function Get-NetworkConnections {

    $allConns = @()

    # 1. WSL 'ss' (Listening & Established)

    if (Get-Command wsl -ErrorAction SilentlyContinue) {

        try {

            # Listening sockets
            $wslListen = wsl ss -tulnH | Out-String

            # Active TCP/UDP connections
            $wslActive = wsl ss -tunH | Out-String

            $wslOutput = $wslListen + "`n" + $wslActive

            $wslOutput.Split("`n") |
                Where-Object { $_.Trim() -ne "" } |
                ForEach-Object {

                    $parts = $_.Trim() -split "\s+"

                    if ($parts.Length -ge 5) {

                        $remoteField = $parts[4]

                        # IPv6 support
                        if ($remoteField -match '^\[.*\]:') {

                            $remoteAddress = (
                                ($remoteField -replace '^\[', '') `
                                    -replace '\]:.*$', ''
                            )

                            $remotePort = (
                                $remoteField -replace '^.*\]:', ''
                            )

                        }
                        else {

                            $remoteAddress = (
                                $remoteField -split ":" |
                                Select-Object -First 1
                            )

                            $remotePort = (
                                $remoteField -split ":" |
                                Select-Object -Last 1
                            )
                        }

                        $allConns += [PSCustomObject]@{
                            RemoteAddress = $remoteAddress
                            RemotePort    = $remotePort
                            State         = $parts[1]
                            Source        = "WSL-SS"
                        }
                    }
                }

        } catch {}
    }

    # 2. Native Windows Connections

    try {

        $native = Get-NetTCPConnection `
            -ErrorAction SilentlyContinue |
            Select-Object -First 12

        foreach ($c in $native) {

            $allConns += [PSCustomObject]@{
                RemoteAddress = $c.RemoteAddress
                RemotePort    = $c.RemotePort
                State         = $c.State.ToString()
                Source        = "WIN-NET"
            }
        }

    } catch {}

    return $allConns |
        Sort-Object -Property RemoteAddress -Unique |
        Select-Object -First 15
}

function Get-LocalDevices {

    try {

        $arp = arp -a | Select-String "dynamic"

        return $arp | ForEach-Object {

            $parts = $_.ToString().Trim() -split "\s+"

            if ($parts.Length -ge 2) {
                $parts[0]
            }
        }

    } catch {

        return @()
    }
}

# --- Multi-Language Support ---

$translations = @{

    "PL" = @{
        "Title"       = "MYUN ULTIMATE PROTECTION v8.3"
        "MainTitle"   = "myun antihack"
        "SubTitle"    = "Ultimate Protection Shield"
        "Scan"        = "Skanowanie: {0}% | FIXED ALL"
        "AlertH"      = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI"      = "IP ADDR: {0}"
        "Loc"         = "REGION: {0}"
        "LiveTitle"   = "AKTYWNE POLACZENIA I NASLUCH (WSL/WIN):"
        "ThreatTitle" = "LOGI SILNIKA OCHRONY & SIECI:"
    }

    "EN" = @{
        "Title"       = "MYUN ULTIMATE PROTECTION v8.3"
        "MainTitle"   = "myun antihack"
        "SubTitle"    = "Ultimate Protection Shield"
        "Scan"        = "Protection Scan: {0}% | FIXED ALL"
        "AlertH"      = "!!! SECURITY THREAT NEUTRALIZED !!!"
        "AlertI"      = "IP ADDR: {0}"
        "Loc"         = "REGION: {0}"
        "LiveTitle"   = "LIVE CONNECTIONS & LISTENING (WSL/WIN):"
        "ThreatTitle" = "SECURITY & NETWORK ENGINE LOGS:"
    }
}

$lang = "EN"

$langChoice = [System.Windows.Forms.MessageBox]::Show(
    "Wybierz Język / Choose Language`n`nYes = POLSKI | No = ENGLISH",
    "MYUN STARTUP",
    [System.Windows.Forms.MessageBoxButtons]::YesNo
)

if ($langChoice -eq [System.Windows.Forms.DialogResult]::Yes) {
    $lang = "PL"
}

$t = $translations[$lang]

$form = New-Object System.Windows.Forms.Form
$form.Text = $t.Title
$form.Size = New-Object System.Drawing.Size(520,1120)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(5, 5, 12)
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false

# --- Live Connection Logic ---

$script:blackList = @(
    "185.220.101.5",
    "45.33.2.161",
    "91.198.174.192"
)

$script:p = 0

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000

$timer.Add_Tick({

    $timestamp = (Get-Date).ToString('HH:mm:ss')

    # Update connections
    $conns = Get-NetworkConnections

    foreach ($c in $conns) {

        # Auto-kill blacklisted IPs
        if ($script:blackList -contains $c.RemoteAddress) {

            $killed = Disconnect-WSLConnection `
                -Ip $c.RemoteAddress `
                -Port $c.RemotePort

            if ($killed) {

                Write-Host "[KILLED] $($c.RemoteAddress):$($c.RemotePort)"

            } else {

                Write-Host "[FAILED] $($c.RemoteAddress):$($c.RemotePort)"
            }
        }
    }

    $script:p += 1
})

$timer.Start()

$form.ShowDialog()