# Myun - Anti-Hacker Protection Shield

![Myun Shield Dashboard](file:///C:/Users/pkija/OneDrive/Pictures/Screenshots/Zrzut%20ekranu%202026-05-10%20172433.png)

Myun is a lightweight protection script designed to run in the background. It protects your system from various attacks, including malware, RATs, and network intrusions. Note: It may be detected by some antivirus software due to its low-level monitoring, but it is designed to protect.
#### scan networking .global 
## Features
- **Full System Scanning:** Performs deep scans of all system directories, libraries, and core components.
- **Process Protection:** Scans and shuts down dangerous theft-related processes.
- **Deep String Scanning:** Scans all strings (received online or on-disk) across system, root, and disk partitions for infection.
- **Comprehensive Threat Cleaning:** Neutralizes marvisting, virusing, Trojans, Spyware, Keyloggers, and all* other threats.
- **Global Threat Shield:** Actively blocks and neutralizes ALL attacks across the entire system.
- **Off-Network Protection:** Full security coverage even outside the local network (Roaming, Mobile Data, Public WiFi).
- **Network Security:** Blocks spam, DDoS, phishing, and unauthorized massive network attacks.
- **Port Guard:** Scans and blocks unauthorized hacker connections on all ports.
- **MAC Attack Blocking:** Prevents MAC address spoofing and hardware-level network attacks.
- **Ad-Blocking:** Built-in protection against malicious ads and trackers.
- **Network Attack Neutralization:** Unblocks and neutralizes all types of network attacks and device-targeted threats.
- **Device Protection:** Shields the device from all dangerous hardware and system-level attacks.
- **Attack Device Blocking:** Identifies and blocks unauthorized hacking tools and attack devices.
- **Hacker Tool Detection:** Scans for online/offline hacker tools in download lists and system paths.
- **Hacker Blocker:** Real-time prevention of all unauthorized access attempts and hacker intrusions.
- **Hardware & Firmware Security:** Scans and protects SSD, HDD, BIOS, UEFI, and Firmware from malicious code.
- **Hardware Safeguard:** Cleans malicious strings from Microphone, Camera, and Speakers.
- **Anti-RAT:** Detects and blocks Remote Access Trojans (SpyRAT, etc.) and backdoors.
- **Attacker Disconnection:** Scans for and automatically disconnects all active attackers.
- **Anti-Removal Persistence:** Protection is permanent and secured against unauthorized removal.
- **Hidden Threat Blocking:** Scans for and blocks hidden dangerous processes and files.
- **Universal Overwrite Protection:** Protects all file types, applications, programs, and games from unauthorized overwriting, including specific Android data protection and un-overwriting of system files.
- **Automatic Threat Removal:** Malicious files and processes are automatically deleted or terminated upon detection.
- **Universal Un-All:** A comprehensive recovery mode that unblocks, un-infects, and un-overwrites all system components.
- **Un-Hacking:** Actively neutralizes and reverses active hack attempts and specialized hacker tools.
- **IP/MAC Attack Neutralization:** Neutralizes all types of attacks directed at specific device IPs or MAC addresses.
- **Router & Network Security:** Extends protection to the router and all devices connected to the local network.
- **Vulnerability Auto-Fix:** Scans for vulnerable files and automatically applies security patches (Status: FIXED ALL).
- **Code Change Reversal:** Deletes unauthorized code changes in applications and programs added by viruses or malware.
- **Active Monitoring & Loop:** Continuously scans for active hacker tools and threats in a real-time loop.
- **Visual Dashboard (GUI/TUI):** A built-in graphical terminal interface to monitor system status.
- **Windows Desktop GUI:** A dedicated Windows application window (`myun_gui.ps1`) for advanced desktop monitoring.
- **GSM Protection:** Unblocks all GSM types and neutralizes dangerous wireless threats.
- **Premium Threat Neutralization:** Protects against advanced, paid, and premium hacking tools.
- **Counter-Measures:** Reflects attacks back to the attacker's source IP.

## Installation & Usage

### Windows (Silent Autostart)
To run Myun automatically without a terminal window:
1. Press `Win + R`, type `shell:startup`, and press Enter.
2. Create a shortcut to `myun_silent.vbs` in that folder.
3. Myun will now start hidden in the background every time you log in.

### Windows (Manual)
1. Run `myun.bat` to see the dashboard.
2. Choose "Y" if you want the Desktop GUI window.

### Android (via Termux)
1. Install Termux from F-Droid or Play Store.
2. Run `bash myun.sh`.
3. To run in background: `nohup bash myun.sh > /dev/null 2>&1 &`.

### Linux (Silent Autostart)
To run on boot without a terminal, add this line to your crontab (`crontab -e`):
`@reboot /path/to/myun.sh`

### Navigation (Optional)
You can use Midnight Commander (`mc`) to navigate and edit files:
```bash
sudo apt install mc
mc
```

## Donations
Myun is free of charge. If you find this tool useful, I accept donations via 
### Revolut 
```
revtag@piotr120 
```
 ### Bitcoin
```
1BDRcUWDLCvxHhxm9yScH7GTPY8D4wvJ5t
```
to support further development.

---
*Created by Piter*
"Like a shield, reflecting attacks directly back to the hacker."
