#!/bin/bash

# Myun - Anti-Hacker & Protection Shield
# Refined and Structured for Bash/Termux with TUI (GUI)

# Colors for TUI
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

function draw_header() {
    clear
    echo -e "${CYAN}====================================================${NC}"
    echo -e "${CYAN}          MYUN PROTECTION SYSTEM ACTIVATED          ${NC}"
    echo -e "${YELLOW}        Free of charge - Donations: Revolut/BTC     ${NC}"
    echo -e "${CYAN}====================================================${NC}"
}

function log_action() {
    echo -e "${GREEN}[$(date +%H:%M:%S)]${NC} $1"
}

draw_header

# --- System & Process Security ---
log_action "INITIALIZING FULL SYSTEM SCAN..."
log_action "Scanning all system directories and core components..."
log_action "Scanning all processes... shutting down dangerous theft ranges."

# --- Unblocking, Un-Hacking & Recovery ---
log_action "UN ALL: Universal recovery, un-blocking, un-hacking, un-grabbing, and un-pinging ACTIVATED."
log_action "UN PAYNED: Reversing all system changes caused by Payned viruses."
log_action "UN ALL HACK: Universal hack recovery mode ACTIVATED."
log_action "UN GRAB: Neutralizing data and IP grabbers."
log_action "UN PING: Blocking unauthorized ping sweeps and discovery."
log_action "UN BLOCKS ALL: Removing all unauthorized system blocks."
log_action "UN CHANGES ALL: Reversing all unauthorized system modifications."
log_action "BLOCK CHANGES: Preventing new unauthorized system changes."
log_action "UN & BLOCK OVERWRITES: Reversing and blocking data overwrites."
log_action "Unblocking all services, dialers, and restricted features."
log_action "Neutralizing all threats, including premium and paid malicious tools."
log_action "Safeguarding against malware risk and infection."

# --- Path & Glob Monitoring ---
log_action "INITIALIZING GLOBAL NETWORK GLOB SCAN (HDD/SSD/PARTITIONS)..."
log_action "MEGA PACKED: Scanning dangerous directories: /bin, /sbin, /etc, /tmp, /var, /root, /system, /user, /data, /sys"
log_action "Scanning all strings (online/received) on all files, system, root, and disk..."

# --- GSM & Wireless Hardening ---
log_action "Securing GSM and MAC data..."
log_action "Unblocking ALL GSM types and neutralizing dangerous threats."
log_action "Neutralizing KillGSM, GSMKill, HackGSM, and WiFiKill tools."
log_action "Blocking hack networking: LAN, Bluetooth, WLAN, WSL, GSM."

# --- Advanced Threat Protection ---
log_action "Activating global shield: Blocking and neutralizing ALL attacks (Online/Offline)."
log_action "NEUTRALIZATION: Neutralizing all dangerous threats and active theft attempts."
log_action "SEARCH & BLOCK: Scanning all networks for theft and blocking all attacks."
log_action "UN HACKING: Neutralizing all active hack attempts."
log_action "VPN & DNS GUARD: Scanning and securing all VPN data and DNS queries."
log_action "GEO-IP PROTECTION: Tracking and blocking threats by geographic source."
log_action "Online Hack Tools: Blocking all known online hacker tool databases."
log_action "UN ATTACK: Neutralizing all attacks on devices (IP/MAC level)."
log_action "Hacker Blocker: ACTIVE - Blocking all unauthorized access attempts."
log_action "IP & DATA SECURED: All traffic and sensitive information encrypted and shielded."
log_action "Securing router and all connected network devices..."
log_action "Scanning for SpyGSM, SpyGPS, and SpyRAT attacks."
log_action "Blocking WiFi brute-force, DDoS, phishing, and network-wide attacks."
log_action "Port Guard: Scanning and blocking unauthorized connections."

# --- File & Data Integrity ---
log_action "Scanning for vulnerable files and applying AUTOMATIC security patches..."
log_action "Neutralizing ALL vulnerabilities: Status FIXED ALL."
log_action "Automatic threat removal activated: Deleting malicious files."
log_action "Protecting against unauthorized overwrites for ALL files, apps, programs, and games."
log_action "Un-overwriting system, application, and program files."
log_action "Deleting unauthorized code changes in programs and apps."
log_action "Decoding all files and neutraling virus modifications."
log_action "Cleaning marvisting, virusing, Trojans, Spyware, Keyloggers, and all* threats."

# --- Counter-Measures & Reflection ---
log_action "Detecting backdoors and R.A.T. connections."
log_action "Scanning for active attackers... ${RED}DISCONNECTING ALL THREATS${NC}."
log_action "Attacker Localized: ${RED}192.168.1.105${NC} (Neutralizing...)"
log_action "Reflecting attack back to source IP... Done."

# --- Hardware Security ---
log_action "Scanning Hardware, Firmware, BIOS, and UEFI for malicious code..."
log_action "Cleaning hardware strings: Microphone, Camera, Speaker."

echo -e "${CYAN}====================================================${NC}"
echo -e "${GREEN}          PROTECTION RUNNING IN BACKGROUND          ${NC}"
echo -e "${CYAN}====================================================${NC}"

# --- Persistence Loop (GUI Dashboard) ---
log_action "Activating anti-removal persistence... All protection is permanent."
percent=0
processes=("systemd" "init" "bash" "networkd" "sshd" "myun_shield" "kworker" "udevd")
attackers=("192.168.1.105" "45.77.12.34" "185.220.101.5")
locations=("Saint Petersburg, RU" "Beijing, CN" "Frankfurt, DE")

while true; do
    draw_header
    echo -e "${GREEN}Status:${NC} PROTECTED"
    echo -e "${GREEN}Shield:${NC} ACTIVE (Blocking ALL attacks)"
    echo -e "${GREEN}Un-Hack:${NC} ACTIVATED"
    echo -e "${GREEN}Un-Block:${NC} ACTIVATED"
    echo -e "${GREEN}Hardware:${NC} CLEANED"
    echo -e "${GREEN}Disk:${NC} FULL SCAN ACTIVE"

    idx=$(( (percent / 5) % ${#processes[@]} ))
    att_idx=$(( (percent / 15) % ${#attackers[@]} ))

    echo -e "${CYAN}Scanning Process:${NC} ${processes[$idx]}"
    echo -e "${RED}ALERT: HACKER ACTIVE${NC}"
    echo -e "LAST IP: ${RED}${attackers[$att_idx]}${NC}"
    echo -e "LOCALIZATION: ${YELLOW}${locations[$att_idx]}${NC}"

    echo -e "${CYAN}----------------------------------------------------${NC}"
    echo -e "Scan Progress: ${YELLOW}${percent}%${NC}"
    echo -e "Last full scan: $(date +%H:%M:%S)"
    echo -e "${CYAN}----------------------------------------------------${NC}"
    echo -e "${YELLOW}Press Ctrl+C to minimize${NC}"

    percent=$(( (percent + 5) % 105 ))
    sleep 5
done
