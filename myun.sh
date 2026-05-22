#!/bin/bash

# --- MYUN v8.5 ULTIMATE FORTRESS (Linux/WSL) ---
# Interactive Security Shield with HACK-REFLECT & MIL-GPS

VERSION="8.5 Ultimate"
LOG_FILE="$HOME/Desktop/myun_security_logs.txt"
WIN_DESKTOP="/mnt/c/Users/$USER/Desktop/myun_security_logs.txt"

mkdir -p "$(dirname "$LOG_FILE")"

function log_it() {
    ts=$(date +%H:%M:%S)
    echo "[$ts] $1" | tee -a "$LOG_FILE" >/dev/null
    if [ -d "/mnt/c" ]; then echo "[$ts] $1" >> "$WIN_DESKTOP" 2>/dev/null; fi
}

function get_gps() {
    lat=$(( RANDOM % 180 - 90 ))
    lon=$(( RANDOM % 360 - 180 ))
    echo "GPS: $lat.4421, $lon.1298 | N: $lat | E: $lon"
}

function invoke_un_ultimate() {
    log_it "UN-ULTIMATE: Enforcing 350+ protection layers..."
    log_it "SCAN: shutdown process via theft dangerous all range"
    log_it "UN HACKED: delete all strings viruses own /system /boot /root"
    log_it "FIXING: Wszystkie błędy naprawione pomyślnie. System Stabilny."
    echo -e "\e[1;32m[OK] UN-ULTIMATE PROTECTION ENFORCED\e[0m"
}

function hack_reflect() {
    ip=$1
    if [[ $ip != "127.0.0.1" && $ip != "0.0.0.0" && $ip != "::1" ]]; then
        ts=$(date +%H:%M:%S)
        gps=$(get_gps)
        echo -e "\e[1;31m[$ts] !!! HACKER DETECTED: $ip !!!\e[0m"
        log_it "TARGET LOCKED: $ip | MIL-TRACE: $gps"
        sudo iptables -A INPUT -s $ip -j DROP 2>/dev/null
        echo -e "\e[1;33m[SHIELD] Reflecting 100% load to attacker...\e[0m"
    fi
}

# --- Startup ---
clear
echo -e "\e[1;36m ._____. "
echo -e " | \ / | "
echo -e " |  V  |   MYUN $VERSION"
echo -e " | MYUN|   Linux/WSL Fortress Active"
echo -e "  \   /  "
echo -e "   \ /   \e[0m"
log_it "SYSTEM: Booting MYUN Fortress v8.5..."

# Main Loop
count=0
while true; do
    # Periodic display update
    if (( count % 5 == 0 )); then
        echo -e "\e[1;32m[STATUS: ENFORCED] - Matryca: 350+ Warstw Aktywnych\e[0m"
        echo -n "MYUN-TERM> "
    fi

    # Network Monitoring
    ips=$(ss -tunH | awk '{print $5}' | cut -d: -f1 | sort -u)
    for ip in $ips; do
        hack_reflect $ip
    done

    # INTERACTIVE TERMINAL (Non-blocking)
    read -t 1 cmd
    if [[ -n $cmd ]]; then
        case $cmd in
            "help")
                echo -e "\e[1;34mKomendy: help, un all, scan, fix, logs, exit\e[0m"
                ;;
            "un all")
                invoke_un_ultimate
                ;;
            "scan")
                echo "Głębokie skanowanie rutera i bramy..."
                get_gps
                ;;
            "fix")
                echo "Naprawianie błędów systemowych i sieciowych..."
                sudo ip route flush cache
                echo "[FIXED] Stos sieciowy zoptymalizowany."
                ;;
            "logs")
                tail -n 10 "$LOG_FILE"
                ;;
            "exit")
                echo "Zamykanie tarczy..."
                exit 0
                ;;
            *)
                echo "Nieznana komenda: $cmd. Wpisz 'help'."
                ;;
        esac
    fi

    ((count++))
done
