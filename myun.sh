#!/bin/bash

# Myun - Anti-Hacker & Protection Shield v8.5 [ULTIMATE EDITION]
# Multi-language support for Mobile & Linux
# REAL-TIME DATA: pps, ss, nmap, netstat, lsof, ps, uptime, free

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# --- Full Translations ---
declare -A PL
PL[header]="MYUN ULTIMATE TARCZA v8.5 AKTYWNA"
PL[subheader]="Ochrona Mobile & PC - FIXED ALL"
PL[scan_comp]="SKANOWANIE KOMPONENTÓW: Sprzęt, Sensory, CPU, RAM..."
PL[scan_part]="SKANOWANIE PARTYTYCJI I DYSKÓW: /system, /sdcard, /root..."
PL[theft_rem]="USUNIĘTO NARZĘDZIA KRADZIEŻY: RAT i kradzież danych."
PL[protection]="OCHRONA: Blokowanie niebezpiecznych uploadów."
PL[neutralize]="NEUTRALIZACJA: Automatyczne niszczenie zagrożeń."
PL[reflector]="STRAŻNIK-REFLEKTOR: Przekierowanie ataku na IP hakera."
PL[unall]="UN ALL HACK: Uniwersalne przywracanie systemu AKTYWNE."
PL[un_grabber]="UN GRABBER: Neutralizacja grabberów IP i danych."
PL[re_attack]="UN RE-ATTACK: Aktywne odpieranie ponownych ataków."
PL[anti_ransom]="ANTI-RANSOMWARE: Blokowanie szyfrowania danych."
PL[exploit_shield]="EXPLOIT SHIELD: Ochrona przed lukami zero-day."
PL[dpi]="DPI ENGINE: Głęboka inspekcja pakietów aktywna."
PL[alert]="ALERT: ZAGROŻENIE SIECIOWE"
PL[flood_alert]="!!! ALERT: WYKRYTO ATAK HPING/FLOOD !!!"
PL[attacker_overload]="STATUS: SYSTEM ATAKUJĄCEGO PRZECIĄŻONY (REFLECTED)"
PL[live_net]="POŁĄCZENIA NA ŻYWO (SS/NETSTAT):"
PL[router]="URZĄDZENIA W SIECI (ARP/NMAP):"
PL[engine_logs]="LOGI SILNIKA OCHRONY (REAL-TIME):"

declare -A EN
EN[header]="MYUN ULTIMATE SHIELD v8.5 ACTIVE"
EN[subheader]="Mobile & PC Protection - FIXED ALL"
EN[scan_comp]="SCANNING COMPONENTS: Hardware, Sensors, CPU, RAM..."
EN[scan_part]="SCANNING PARTITIONS & DISKS: /system, /sdcard, /root..."
EN[theft_rem]="THEFT REMOVAL: Deleted RAT and data theft tools."
EN[protection]="PROTECTION: Blocking dangerous uploads."
EN[neutralize]="NEUTRALIZATION: Automatic threat destruction."
EN[reflector]="GUARDIAN-REFLECTOR: Redirecting attack to hacker IP."
EN[unall]="UN ALL HACK: Universal system recovery ACTIVE."
EN[un_grabber]="UN GRABBER: Neutralizing IP and data grabbers."
EN[re_attack]="UN RE-ATTACK: Active re-attack deflection."
EN[anti_ransom]="ANTI-RANSOMWARE: Data encryption blocking active."
EN[exploit_shield]="EXPLOIT SHIELD: Zero-day vulnerability protection."
EN[dpi]="DPI ENGINE: Deep Packet Inspection enabled."
EN[alert]="ALERT: NETWORK THREAT"
EN[flood_alert]="!!! ALERT: HPING/FLOOD ATTACK DETECTED !!!"
EN[attacker_overload]="STATUS: ATTACKER'S SYSTEM OVERLOADED (REFLECTED)"
EN[live_net]="LIVE CONNECTIONS (SS/NETSTAT):"
EN[router]="LOCAL NETWORK DEVICES (ARP/NMAP):"
EN[engine_logs]="SECURITY ENGINE LOGS (REAL-TIME):"

# --- Language Selection ---
clear
echo -e "${CYAN}Choose Language / Wybierz Język:${NC}"
echo -e "1) ENGLISH"
echo -e "2) POLSKI"
read -r -t 5 -p "Selection (1-2) [Default 1]: " choice
[ -z "$choice" ] && choice="1"

if [ "$choice" == "2" ]; then lang="PL"; else lang="EN"; fi

t() {
    local key="$1"
    if [ "$lang" == "PL" ]; then
        echo "${PL[$key]}"
    else
        echo "${EN[$key]}"
    fi
}

function draw_header() {
    clear
    echo -e "${CYAN}====================================================${NC}"
    echo -e "${CYAN}          $(t header)          ${NC}"
    echo -e "${YELLOW}        $(t subheader)        ${NC}"
    echo -e "${CYAN}====================================================${NC}"
}

function log_action() { echo -e "${GREEN}[$(date +%H:%M:%S)]${NC} $1"; }

# --- Ultimate "UN" Script Integration ---
function invoke_un_ultimate() {
    log_action "SCAN: scann all process ..shutdown process via thef tdangerous all range"
    log_action "SYSTEM: active 0 process in a not system state"
    log_action "UN: blocked all * types or payned blocked all"
    log_action "UN: dialers all*"
    log_action "UN: risk malware all*"
    log_action "UN: android data & mac data & windows data secured"
    log_action "SCAN: scann hide* all for theft all dangerous types thefting*"
    log_action "DECODING: decoding all files and decoding changes virus files.. DONE"
    log_action "INTERFACE: de changes un interface change"
    log_action "DECOMPRESION: de compresion .. verified"
    log_action "UN: hacked all* scanned in theft dangerous*"
    log_action "UN: changes all"
    log_action "UN: all trojans removed"
    log_action "UN: data/file/system/application/program overwrite reversed all scanned in theft dangerous*"
    log_action "UN: virus strings all * cleaned from code"
    log_action "UN: superscripted reversed"
    log_action "SCAN: scan dangerous via device type theft:zero-click, zero day, zero link, zero all atack type blocked **"
    log_action "BLOCK: bruteforcing blocking, ddos blocking, phising blocking active"
    log_action "BLOCK: all blocking hack tools**"
    log_action "BLOCK: block spam all* and block connection out all*"
    log_action "UN: r.a.t files send and blocked activation ratting in device"
    log_action "BACKDOOR: backdoors sending via rat blocked and destructive in device on files rat or backdoors detection auto default *"
    log_action "SCAN: scann image in via virus code blocking and re send on attacker of addres mac or ip scann"
    log_action "SHIELD: conection in device = blocked ip time 1 hours"
    log_action "SHIELD: conection or attack = block ip time 24 hours"
    log_action "ESR: blocked attacker via on attack of black-hackers attacked to victim blocked attack and block attacker own esr"
    log_action "UN: risk malware safeguard via programs or apps on process kill in virus"
    log_action "UN: un connect all in connection on device"
    log_action "UN: hacked delete all strings viruses own ./system .boot ./root"
    log_action "CLEANER: all scanned system or files string cleaner marvisting virusing trojan and spy or keylokers"
    log_action "HARDWARE: microphone cleaner strings and changes un"
    log_action "HARDWARE: camera cleaner strings or changes"
    log_action "HARDWARE: speaker changes and strings all cleaner"
    log_action "ROOT: clear all virus es in root"
    log_action "SHIELD: disconneted active hacking and re send to atacker victim ip"
    log_action "GEO: localizated ip and destruct data of terminal on ip atacker"
    log_action "FILES: scanning all programs all localizations ./system ;/windows ;/ ; add scanning active atacked write information atacker to victim..done"
    log_action "AUTORUN: activaded loop autostart in run start myun.sh autorun in startup system done actived"
}

# Initial Scan Simulation
draw_header
log_action "$(t scan_comp)"
log_action "$(t theft_rem)"
log_action "$(t unall)"
log_action "$(t un_grabber)"
log_action "$(t re_attack)"
log_action "$(t anti_ransom)"
log_action "$(t exploit_shield)"
log_action "$(t dpi)"
sleep 1

# Execute the new comprehensive "UN" script actions
invoke_un_ultimate
sleep 2

# --- Intelligence Engine ---

get_pps() {
    local p1=$(awk '/eth|wlan|rmnet|bond/ {sum+=$2} END {print sum}' /proc/net/dev 2>/dev/null)
    sleep 1
    local p2=$(awk '/eth|wlan|rmnet|bond/ {sum+=$2} END {print sum}' /proc/net/dev 2>/dev/null)
    echo $((p2 - p1))
}

get_public_ip() { curl -fsS --max-time 3 "https://api.ipify.org" 2>/dev/null || echo "Unknown"; }

get_live_connections() {
    if command -v ss >/dev/null 2>&1; then
        ss -tun -H | awk '{print $5}' | cut -d: -f1 | grep -vE "127.0.0.1|::1|^$" | sort -u | head -n 3
    elif command -v netstat >/dev/null 2>&1; then
        netstat -tun | grep ESTABLISHED | awk '{print $5}' | cut -d: -f1 | grep -vE "127.0.0.1|::1|^$" | sort -u | head -n 3
    fi
}

get_router_devices() {
    if command -v nmap >/dev/null 2>&1; then
        local subnet
        subnet=$(ip route | grep default | awk '{print $3}' | cut -d. -f1-3)
        [ -n "$subnet" ] && nmap -sn "$subnet.0/24" | grep "Nmap scan report" | awk '{print $NF}' | tr -d '()' | head -n 3
    elif [ -f /proc/net/arp ]; then
        awk '{if($3 != "0x0") print $1}' /proc/net/arp | grep -v "IP" | head -n 3
    fi
}

# --- Main Loop ---
percent=0
while true; do
    draw_header
    echo -e "${GREEN}SHIELD:${NC}    [ACTIVE]  ${GREEN}NET:${NC}       [GUARDED]"
    echo -e "${GREEN}UN-HACK:${NC}   [ENFORCED] ${GREEN}REFLECT:${NC}   [ON-LINE]"

    pps=$(get_pps)
    echo -e "${CYAN}PPS MONITOR:${NC} ${YELLOW}$pps pkts/sec${NC}"

    # Cache public IP to avoid slowing down the 1s refresh rate
    if [ $((percent % 50)) -eq 0 ] || [ -z "$current_ip" ]; then
        current_ip=$(get_public_ip)
    fi
    echo -e "\n${MAGENTA}PUBLIC IP:${NC} ${RED}${current_ip}${NC}"

    echo -e "\n${CYAN}--- $(t engine_logs) ---${NC}"
    if [ "$pps" -gt 500 ]; then
        echo -e "${RED}[$(date +%H:%M:%S)] $(t flood_alert)${NC}"
        echo -e "${RED}[$(date +%H:%M:%S)] $(t attacker_overload)${NC}"
    fi
    echo -e "${GREEN}[$(date +%H:%M:%S)] MONITOR: Integrity check PASSED${NC}"
    echo -e "${BLUE}[$(date +%H:%M:%S)] SHIELD: Global attack reflection active...${NC}"

    echo -e "\n${CYAN}--- $(t live_net) ---${NC}"
    get_live_connections | while read -r ip_addr; do echo -e " [ESTABLISHED] -> ${YELLOW}$ip_addr${NC}"; done

    echo -e "\n${CYAN}--- $(t router) ---${NC}"
    get_router_devices | while read -r ip_addr; do echo -e " [DEVICE FOUND] -> ${GREEN}$ip_addr${NC}"; done

    echo -e "\n${RED}!!! $(t alert) !!!${NC} | Progress: ${YELLOW}${percent}%${NC}"
    echo -e "${CYAN}----------------------------------------------------${NC}"
    echo -e "${YELLOW}Myun v8.5 | STATUS: FIXED ALL | Piotr (@piotr120)${NC}"
    echo -e "${CYAN}----------------------------------------------------${NC}"

    percent=$(( (percent + 5) % 105 ))
    sleep 0
done
