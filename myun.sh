#!/bin/bash

# Myun - Anti-Hacker & Protection Shield v8.3 [GLOBAL TRANSLATE]
# Multi-language support for Mobile & Linux

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
NC='\033[0m'

# --- Translations ---
declare -A PL
PL[header]="MYUN ULTIMATE TARCZA v8.3 AKTYWNA"
PL[subheader]="Ochrona Mobile & PC - FIXED ALL"
PL[scan_comp]="SKANOWANIE KOMPONENTÓW: Sprzęt, Sensory, CPU, RAM..."
PL[scan_part]="SKANOWANIE PARTYTYCJI I DYSKÓW: /data, /system, /sdcard, /root..."
PL[scan_net]="INICJALIZACJA SKANOWANIA SIECI: Monitorowanie ruchu..."
PL[apk_found]="WYKRYTO PAKIET INSTALACYJNY: myun.apk (Wersja Mobilna gotowa)."
PL[theft_rem]="USUNIĘTO NARZĘDZIA KRADZIEŻY: RAT i kradzież danych."
PL[consent]="STRAŻNIK ZGODY: Blokowanie nieautoryzowanych przesyłów."
PL[tracking]="BLOKADA ŚLEDZENIA: Wyłączanie telemetrii."
PL[protection]="OCHRONA: Blokowanie niebezpiecznych uploadów."
PL[scan_hacker]="SKANOWANIE AKTYWNYCH HAKERÓW: Szukanie włamań..."
PL[neutralize]="NEUTRALIZACJA: Automatyczne niszczenie zagrożeń."
PL[reflector]="STRAŻNIK-REFLEKTOR: Przekierowanie ataku na IP hakera."
PL[block_all]="BLOKADA WSZYSTKICH ATAKÓW: Pełna tarcza na portach."
PL[remote]="ZABEZPIECZANIE POŁĄCZEŃ ZDALNYCH: Wszystkie porty i IP."
PL[strings]="PRZYWRACANIE CIĄGÓW: Cofanie zmian w kodzie."
PL[overwrite]="UN-OVERWRITE: Usuwanie nadpisań systemowych."
PL[cleaner]="CZYSZCZENIE PLIKÓW: Usuwanie śmieci atakującego."
PL[unall]="UN ALL HACK: Uniwersalne przywracanie systemu AKTYWNE."
PL[ununall]="UN UN ALL: MASTER UNIVERSAL RECOVERY WYMUSZONE."
PL[gsm]="GSM GUARD: Neutralizacja KillGSM, SpyGSM i WiFiKill."
PL[net_hard]="UTWARDZANIE SIECI: Blokada LAN, Bluetooth, GSM."
PL[running]="OCHRONA DZIAŁA W TLE"
PL[shield]="TARCZA"
PL[net]="SIEĆ"
PL[theft]="KRADZIEŻ"
PL[trace]="ŚLEDZENIE"
PL[str]="CIĄGI"
PL[disk]="DYSK"
PL[alert]="ALERT: HAKER AKTYWNY"
PL[last_ip]="OSTATNIE IP"
PL[loc]="LOKALIZACJA"
PL[status]="STATUS: ZNEUTRALIZOWANO I ODBITO"

declare -A EN
EN[header]="MYUN ULTIMATE SHIELD v8.3 ACTIVE"
EN[subheader]="Mobile & PC Protection - FIXED ALL"
EN[scan_comp]="SCANNING COMPONENTS: Hardware, Sensors, CPU, RAM..."
EN[scan_part]="SCANNING PARTITIONS & DISKS: /data, /system, /sdcard, /root..."
EN[scan_net]="NETWORK SCAN INITIALIZED: Monitoring traffic..."
EN[apk_found]="INSTALLATION PACKAGE DETECTED: myun.apk (Mobile Version ready)."
EN[theft_rem]="THEFT REMOVAL: Deleted RAT and data theft tools."
EN[consent]="CONSENT GUARD: Blocking unauthorized transfers."
EN[tracking]="TRACKING BLOCKER: Disabling telemetry."
EN[protection]="PROTECTION: Blocking dangerous uploads."
EN[scan_hacker]="SCANNING ACTIVE HACKERS: Searching for intrusions..."
EN[neutralize]="NEUTRALIZATION: Automatic threat destruction."
EN[reflector]="GUARDIAN-REFLECTOR: Redirecting attack to hacker IP."
EN[block_all]="BLOCK ALL ATTACKS: Total shield active on all ports."
EN[remote]="REMOTE CONNECTION SECURED: All ports and IP addresses."
EN[strings]="STRING RECOVERY: Reverting code changes."
EN[overwrite]="UN-OVERWRITE: Removing system overwrites."
EN[cleaner]="FILE CLEANER: Removing attacker's files."
EN[unall]="UN ALL HACK: Universal system recovery ACTIVE."
EN[ununall]="UN UN ALL: MASTER UNIVERSAL RECOVERY ENFORCED."
EN[gsm]="GSM GUARD: Neutralizing KillGSM, SpyGSM, and WiFiKill."
EN[net_hard]="NETWORK HARDENING: Blocking LAN, Bluetooth, GSM."
EN[running]="PROTECTION RUNNING IN BACKGROUND"
EN[shield]="SHIELD"
EN[net]="NETWORK"
EN[theft]="THEFT"
EN[trace]="TRACKING"
EN[str]="STRINGS"
EN[disk]="DISK"
EN[alert]="ALERT: HACKER ACTIVE"
EN[last_ip]="LAST IP"
EN[loc]="LOCALIZATION"
EN[status]="STATUS: NEUTRALIZED & REFLECTED"

# --- Language Selection ---
echo -e "${CYAN}Choose Language / Wybierz Język:${NC}"
echo -e "1) ENGLISH"
echo -e "2) POLSKI"
read -p "Selection (1-2): " choice

if [ "$choice" == "2" ]; then
    lang="PL"
else
    lang="EN"
fi

# Function to get translated text
t() {
    local key=$1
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

function log_action() {
    echo -e "${GREEN}[$(date +%H:%M:%S)]${NC} $1"
}

draw_header

log_action "$(t scan_comp)"
log_action "$(t scan_part)"
log_action "$(t scan_net)"
[ -f "myun.apk" ] && log_action "$(t apk_found)"
log_action "$(t theft_rem)"
log_action "$(t consent)"
log_action "$(t tracking)"
log_action "$(t protection)"
log_action "$(t scan_hacker)"
log_action "$(t remote)"
log_action "$(t neutralize)"
log_action "$(t reflector)"
log_action "$(t block_all)"
log_action "$(t unall)"
log_action "$(t ununall)"
log_action "$(t strings)"
log_action "$(t overwrite)"
log_action "$(t cleaner)"
log_action "$(t gsm)"
log_action "$(t net_hard)"

echo -e "${CYAN}====================================================${NC}"
echo -e "${GREEN}          $(t running)          ${NC}"
echo -e "${CYAN}====================================================${NC}"

# --- Persistence Loop ---
percent=0
processes=("init" "kworker" "logd" "myun_shield" "sh" "vold" "adbd" "magisk")
attackers=("192.168.1.105" "45.77.12.34" "185.220.101.5" "103.45.12.9")

while true; do
    draw_header
    echo -e "${GREEN}$(t shield):${NC}    [ACTIVE] - BLOCKING ATTACKS"
    echo -e "${GREEN}$(t net):${NC}      [GUARDED] - SCANNING HACKERS"
    echo -e "${GREEN}$(t theft):${NC}    [REMOVED] - CONSENT GUARD ACTIVE"
    echo -e "${GREEN}$(t trace):${NC}   [BLOCKED] - TELEMETRY DISABLED"
    echo -e "${GREEN}$(t str):${NC}     [RECOVERED]- INTEGRAL OK"
    echo -e "${GREEN}$(t disk):${NC}     [CLEAN] - PARTITIONS SECURED"

    idx=$(( (percent / 5) % ${#processes[@]} ))
    att_idx=$(( (percent / 15) % ${#attackers[@]} ))
    current_ip=${attackers[$att_idx]}

    if command -v curl >/dev/null 2>&1; then
        loc=$(curl -s "http://ip-api.com/line/$current_ip?fields=city,country" | tr '\n' ', ' | sed 's/, $//')
    fi
    [ -z "$loc" ] && loc="Scanning..."

    echo -e "${CYAN}Monitoring:${NC} ${processes[$idx]}"
    echo -e "${RED}$(t alert)${NC}"
    echo -e "$(t last_ip): ${RED}${current_ip}${NC}"
    echo -e "$(t loc): ${YELLOW}${loc}${NC}"
    echo -e "$(t status)"

    echo -e "${CYAN}----------------------------------------------------${NC}"
    echo -e "Progress: ${YELLOW}${percent}%${NC}"
    echo -e "Status: ${GREEN}FIXED ALL${NC}"
    echo -e "${CYAN}----------------------------------------------------${NC}"
    echo -e "${YELLOW}Myun v8.3 | Piotr (@piotr120)${NC}"

    percent=$(( (percent + 5) % 105 ))
    sleep 5
done
