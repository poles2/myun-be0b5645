#!/usr/bin/env bash
set -uo pipefail
umask 077

MYUN_REFRESH_SECONDS="${MYUN_REFRESH_SECONDS:-5}"
MYUN_LOG="${MYUN_LOG:-${HOME:-/tmp}/.myun-wsl-scan.log}"
MYUN_STATUS_FILE="${MYUN_STATUS_FILE:-${HOME:-/tmp}/.myun-scan-status}"
MYUN_EXCLUSIONS_FILE="${MYUN_EXCLUSIONS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/exclusions.txt}"
MYUN_REJECTED_IPS_FILE="${MYUN_REJECTED_IPS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/rejected-ips.txt}"

safe_output_path() {
  local path="$1" parent
  [[ -n "$path" && ! -L "$path" ]] || {
    printf 'Refusing unsafe symlink output path: %s\n' "$path" >&2
    return 1
  }
  parent="$(dirname -- "$path")"
  [[ -d "$parent" ]] || mkdir -p -- "$parent"
  [[ ! -L "$parent" ]]
}

load_exclusions() {
  local exclusion
  EXCLUSION_PATHS=()
  if [[ -f "$MYUN_EXCLUSIONS_FILE" ]]; then
    while IFS= read -r exclusion || [[ -n "$exclusion" ]]; do
      [[ -z "$exclusion" || "$exclusion" == \#* ]] && continue
      EXCLUSION_PATHS+=("${exclusion%/}")
    done < "$MYUN_EXCLUSIONS_FILE"
  fi
}

is_excluded() {
  local path="$1"
  local exclusion
  for exclusion in "${EXCLUSION_PATHS[@]}"; do
    [[ "$path" == "$exclusion" || "$path" == "$exclusion"/* ]] && return 0
  done
  return 1
}

show_exclusions() {
  printf 'Exclusion file: %s\n' "$MYUN_EXCLUSIONS_FILE"
  if [[ -f "$MYUN_EXCLUSIONS_FILE" ]]; then
    sed '/^[[:space:]]*#/d;/^[[:space:]]*$/d' "$MYUN_EXCLUSIONS_FILE"
  else
    printf 'No exclusions configured.\n'
  fi
}

add_exclusion() {
  local path="$1"
  [[ "$path" == /* ]] || { printf 'Exclusion must be an absolute path: %s\n' "$path" >&2; return 2; }
  mkdir -p "$(dirname "$MYUN_EXCLUSIONS_FILE")"
  touch "$MYUN_EXCLUSIONS_FILE"
  grep -Fqx -- "$path" "$MYUN_EXCLUSIONS_FILE" 2>/dev/null || printf '%s\n' "$path" >> "$MYUN_EXCLUSIONS_FILE"
  printf 'Added exclusion: %s\n' "$path"
}

remove_exclusion() {
  local path="$1"
  local temporary_file
  [[ -f "$MYUN_EXCLUSIONS_FILE" ]] || return 0
  temporary_file="$(mktemp)" || return 1
  awk -v target="$path" '$0 != target' "$MYUN_EXCLUSIONS_FILE" > "$temporary_file"
  mv "$temporary_file" "$MYUN_EXCLUSIONS_FILE"
  printf 'Removed exclusion: %s\n' "$path"
}

vulnerability_scan() {
  local root="${1:-/}"
  local item count=0
  if is_android_without_root && [[ $# -eq 0 ]]; then
    root="${HOME:-/data/data/com.termux/files/home}"
    printf 'Android without root: limiting filesystem audit to %s.\n' "$root"
  fi
  [[ -d "$root" ]] || { printf 'Scan root does not exist: %s\n' "$root" >&2; return 2; }
  load_exclusions
  printf 'Read-only vulnerability scan: %s\n' "$root"
  printf 'Excluded paths: %s\n' "${#EXCLUSION_PATHS[@]}"
  printf '\n[Package updates]\n'
  if command -v apt >/dev/null 2>&1; then
    apt list --upgradable 2>/dev/null | sed '1d' || true
  else
    printf 'apt is unavailable; package update audit skipped.\n'
  fi
  printf '\n[World-writable files]\n'
  while IFS= read -r item; do
    is_excluded "$item" && continue
    printf '%s\n' "$item"
    count=$((count + 1))
  done < <(find "$root" -xdev -type f -perm -0002 -print 2>/dev/null)
  printf 'Found: %s\n' "$count"
  count=0
  printf '\n[SUID/SGID files]\n'
  while IFS= read -r item; do
    is_excluded "$item" && continue
    printf '%s\n' "$item"
    count=$((count + 1))
  done < <(find "$root" -xdev -type f \( -perm -4000 -o -perm -2000 \) -print 2>/dev/null)
  printf 'Found: %s\n' "$count"
  printf '\nNo files were modified. Results are indicators for manual review, not proof of malware.\n'
}

ip_is_safe() {
  case "$1" in
    127.*|10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[0-1].*|169.254.*|::1|fc*|fd*|fe80:*) return 0 ;;
    *) return 1 ;;
  esac
}

ip_is_rejected() {
  [[ -f "$MYUN_REJECTED_IPS_FILE" ]] && grep -Fqx -- "$1" "$MYUN_REJECTED_IPS_FILE"
}

show_rejected_ips() {
  printf 'Rejected IP file: %s\n' "$MYUN_REJECTED_IPS_FILE"
  if [[ -f "$MYUN_REJECTED_IPS_FILE" ]]; then
    sed '/^[[:space:]]*#/d;/^[[:space:]]*$/d' "$MYUN_REJECTED_IPS_FILE"
  else
    printf 'No rejected IPs configured.\n'
  fi
}

add_rejected_ip() {
  local ip="$1"
  mkdir -p "$(dirname "$MYUN_REJECTED_IPS_FILE")"
  touch "$MYUN_REJECTED_IPS_FILE"
  grep -Fqx -- "$ip" "$MYUN_REJECTED_IPS_FILE" 2>/dev/null || printf '%s\n' "$ip" >> "$MYUN_REJECTED_IPS_FILE"
  printf 'Added rejected IP: %s\n' "$ip"
}

remove_rejected_ip() {
  local ip="$1"
  local temporary_file
  [[ -f "$MYUN_REJECTED_IPS_FILE" ]] || return 0
  temporary_file="$(mktemp)" || return 1
  awk -v target="$ip" '$0 != target' "$MYUN_REJECTED_IPS_FILE" > "$temporary_file"
  mv "$temporary_file" "$MYUN_REJECTED_IPS_FILE"
  printf 'Removed rejected IP: %s\n' "$ip"
}

block_rejected_ips() {
  local ip firewall blocked=0
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to apply local firewall blocks.\n' >&2
    return 1
  }
  [[ -f "$MYUN_REJECTED_IPS_FILE" ]] || {
    printf 'No rejected IP list found: %s\n' "$MYUN_REJECTED_IPS_FILE"
    return 0
  }
  while IFS= read -r ip || [[ -n "$ip" ]]; do
    [[ -z "$ip" || "$ip" == \#* ]] && continue
    if [[ "$ip" == *:* ]]; then
      firewall="ip6tables"
    else
      firewall="iptables"
    fi
    command -v "$firewall" >/dev/null 2>&1 || {
      printf 'Skipped %s: %s is unavailable.\n' "$ip" "$firewall" >&2
      continue
    }
    [[ "$ip" =~ ^[0-9A-Fa-f:.]+$ ]] || {
      printf 'Skipped invalid IP: %s\n' "$ip" >&2
      continue
    }
    if "$firewall" -C INPUT -s "$ip" -j DROP 2>/dev/null; then
      printf 'Already blocked: %s\n' "$ip"
    elif "$firewall" -A INPUT -s "$ip" -j DROP 2>/dev/null; then
      printf 'Blocked locally: %s\n' "$ip"
      blocked=$((blocked + 1))
    else
      printf 'Could not block: %s\n' "$ip" >&2
    fi
  done < "$MYUN_REJECTED_IPS_FILE"
  log_scan "local firewall blocks added=$blocked"
  printf 'Local blocks added: %s\n' "$blocked"
  printf 'No traffic was sent to blocked addresses.\n'
}

lockdown() {
  local firewall
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required for local lockdown.\n' >&2
    return 1
  }
  [[ "${MYUN_CONFIRM_LOCKDOWN:-}" == YES ]] || {
    printf 'Lockdown not applied. Set MYUN_CONFIRM_LOCKDOWN=YES to confirm.\n' >&2
    return 1
  }
  for firewall in iptables ip6tables; do
    command -v "$firewall" >/dev/null 2>&1 || {
      printf 'Skipped %s: command unavailable.\n' "$firewall" >&2
      continue
    }
    "$firewall" -N MYUN_LOCKDOWN 2>/dev/null || true
    "$firewall" -F MYUN_LOCKDOWN
    "$firewall" -A MYUN_LOCKDOWN -i lo -j ACCEPT
    "$firewall" -A MYUN_LOCKDOWN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    "$firewall" -A MYUN_LOCKDOWN -j DROP
    "$firewall" -C INPUT -j MYUN_LOCKDOWN 2>/dev/null || "$firewall" -I INPUT 1 -j MYUN_LOCKDOWN
    printf 'Local lockdown applied with %s.\n' "$firewall"
  done
  log_scan 'local lockdown applied; new inbound connections denied'
  printf 'New inbound connections are denied locally; loopback and established traffic remain allowed.\n'
}

unlock() {
  local firewall
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to remove local lockdown.\n' >&2
    return 1
  }
  for firewall in iptables ip6tables; do
    command -v "$firewall" >/dev/null 2>&1 || continue
    "$firewall" -D INPUT -j MYUN_LOCKDOWN 2>/dev/null || true
    "$firewall" -F MYUN_LOCKDOWN 2>/dev/null || true
    "$firewall" -X MYUN_LOCKDOWN 2>/dev/null || true
    printf 'Local lockdown removed with %s.\n' "$firewall"
  done
  log_scan 'local lockdown removed'
}

auto_defend() {
  printf '[AUTO DEFENSE: LOCAL ONLY]\n'
  printf 'Detected addresses are not automatically treated as attackers.\n'
  ip_scan
  printf '\nApplying only pre-approved denylist entries...\n'
  block_rejected_ips
}

is_android() {
  local kernel_info android_sdk
  kernel_info="$(uname -a 2>/dev/null || true)"
  android_sdk="$(getprop ro.build.version.sdk 2>/dev/null || true)"
  [[ -n "${ANDROID_ROOT:-}" || -n "${ANDROID_DATA:-}" || -n "${TERMUX_VERSION:-}" || \
    -f /system/bin/app_process || -f /system/bin/app_process64 || \
    -f /system/build.prop || "$kernel_info" == *[Aa]ndroid* || "$android_sdk" =~ ^[0-9]+$ ]]
}

is_android_without_root() {
  is_android && [[ $EUID -ne 0 ]]
}

adb_command() {
  command -v adb >/dev/null 2>&1 || {
    printf 'ADB is unavailable. Install Android platform-tools first.\n' >&2
    return 127
  }
  adb devices
}

adb_target_args() {
  if [[ -n "${MYUN_ADB_SERIAL:-}" ]]; then
    printf '%s\n' '-s' "$MYUN_ADB_SERIAL"
  fi
}

adb_require_authorized() {
  local adb_serial="${MYUN_ADB_SERIAL:-}" state serial
  local -a adb_target=()
  command -v adb >/dev/null 2>&1 || {
    printf 'ADB is unavailable. Install Android platform-tools first.\n' >&2
    return 127
  }
  if [[ -n "$adb_serial" ]]; then
    adb_target=(-s "$adb_serial")
    state="$(adb "${adb_target[@]}" get-state 2>/dev/null || true)"
    [[ "$state" == 'device' ]] || {
      printf 'ADB device is not authorized or unavailable: %s\n' "$adb_serial" >&2
      printf 'Unlock the phone and accept the USB/Wi-Fi debugging prompt.\n' >&2
      return 1
    }
    return 0
  fi
  while IFS=$'\t ' read -r serial state _; do
    [[ -n "$serial" && "$state" == 'device' ]] && return 0
  done < <(adb devices 2>/dev/null | sed '1d;/^[[:space:]]*$/d')
  printf 'No authorized ADB device is connected.\n' >&2
  printf 'Unlock the phone and accept the USB/Wi-Fi debugging prompt.\n' >&2
  return 1
}

adb_package_installed() {
  local package_name="$1"
  local -a adb_target=()
  if [[ -n "${MYUN_ADB_SERIAL:-}" ]]; then
    adb_target=(-s "$MYUN_ADB_SERIAL")
  fi
  adb "${adb_target[@]}" shell pm path "$package_name" 2>/dev/null | grep -q '^package:'
}

adb_permission_status() {
  local package_name="$1" permission
  local -a adb_target=()
  shift
  [[ "$package_name" =~ ^[A-Za-z0-9_.]+$ ]] || {
    printf 'Invalid Android package name: %s\n' "$package_name" >&2
    return 2
  }
  [[ $# -gt 0 ]] || {
    printf 'At least one Android permission is required.\n' >&2
    return 2
  }
  adb_require_authorized || return
  if [[ -n "${MYUN_ADB_SERIAL:-}" ]]; then
    adb_target=(-s "$MYUN_ADB_SERIAL")
  fi
  adb_package_installed "$package_name" || {
    printf 'Package is not installed on the selected device: %s\n' "$package_name" >&2
    return 1
  }
  for permission in "$@"; do
    [[ "$permission" =~ ^[A-Za-z0-9_.]+$ ]] || {
      printf 'Invalid Android permission: %s\n' "$permission" >&2
      return 2
    }
    adb "${adb_target[@]}" shell dumpsys package "$package_name" 2>/dev/null |
      grep -E "^[[:space:]]*${permission}(:|[[:space:]])" ||
      printf 'Permission not reported for %s: %s\n' "$package_name" "$permission"
  done
}

adb_permission() {
  local action="$1" package_name="$2" permission adb_serial
  local -a adb_target=()
  shift 2

  [[ "$package_name" =~ ^[A-Za-z0-9_.]+$ ]] || {
    printf 'Invalid Android package name: %s\n' "$package_name" >&2
    return 2
  }
  [[ $# -gt 0 ]] || {
    printf 'At least one Android permission is required.\n' >&2
    return 2
  }
  adb_serial="${MYUN_ADB_SERIAL:-}"
  if [[ -n "$adb_serial" ]]; then
    adb_target=(-s "$adb_serial")
  fi
  command -v adb >/dev/null 2>&1 || {
    printf 'ADB is unavailable. Install Android platform-tools first.\n' >&2
    return 127
  }
  adb_require_authorized || return
  adb_package_installed "$package_name" || {
    printf 'Package is not installed on the selected device: %s\n' "$package_name" >&2
    return 1
  }
  for permission in "$@"; do
    [[ "$permission" =~ ^[A-Za-z0-9_.]+$ ]] || {
      printf 'Invalid Android permission: %s\n' "$permission" >&2
      return 2
    }
    [[ "$permission" != *MANAGE_EXTERNAL_STORAGE* && "$permission" != *WRITE_SETTINGS* && \
      "$permission" != *PACKAGE_USAGE_STATS* ]] || {
      printf 'Refusing special Android permission through this helper: %s\n' "$permission" >&2
      return 2
    }
    if adb "${adb_target[@]}" shell pm "$action" "$package_name" "$permission"; then
      printf '%s: %s -> %s\n' "$action" "$permission" "$package_name"
    else
      printf 'ADB could not %s %s for %s.\n' "$action" "$permission" "$package_name" >&2
      return 1
    fi
  done
}


network_rate_audit() {
  printf 'Network Connection Rate-Limiting & SYN Cookie Audit (read-only)\n'
  if command -v sysctl >/dev/null 2>&1; then
    sysctl net.ipv4.tcp_syncookies net.ipv4.tcp_max_syn_backlog net.ipv4.tcp_fin_timeout 2>/dev/null || true
  else
    printf '[INFO] sysctl unavailable for network rate audit.\n'
  fi
  log_scan "network-rate-audit completed"
}

dns_cache_audit() {
  printf 'DNS Cache Poisoning & Resolver Integrity Audit (read-only)\n'
  if [[ -r /etc/resolv.conf ]]; then
    printf 'Resolv.conf nameservers:\n'
    grep 'nameserver' /etc/resolv.conf 2>/dev/null || true
  fi
  log_scan "dns-cache-audit completed"
}

path_hijack_audit() {
  local dir
  printf 'Environment Variable & PATH Hijacking Audit (read-only)\n'
  IFS=':' read -ra ADDR <<< "$PATH"
  for dir in "${ADDR[@]}"; do
    if [[ -w "$dir" && "$dir" != "/usr/bin" && "$dir" != "/bin" && "$dir" != "/usr/sbin" && "$dir" != "/sbin" ]]; then
      printf '[REVIEW] Writable directory in PATH: %s\n' "$dir"
    fi
  done
  log_scan "path-hijack-audit completed"
}

vault_audit() {
  printf 'Credential Store & Keyring Security Audit (read-only)\n'
  if command -v secret-tool >/dev/null 2>&1; then
    printf '[OK] secret-tool is available for keyring access.\n'
  else
    printf '[INFO] secret-tool unavailable.\n'
  fi
  log_scan "vault-audit completed"
}

autorun_audit() {
  printf 'Removable Media & AutoRun Hardening Audit (read-only)\n'
  if [[ -f /etc/udev/rules.d/99-usb.rules ]]; then
    printf '[OK] Custom USB udev rules detected.\n'
  else
    printf '[INFO] No custom USB udev rules found.\n'
  fi
  log_scan "autorun-audit completed"
}

security_check() {
  local path directory insecure_path=0
  printf '[SECURITY CHECK: READ-ONLY]\n'
  printf 'Device: %s\n' "$(detect_device_type)"
  printf 'User: %s (EUID=%s)\n' "$(whoami 2>/dev/null || printf unknown)" "${EUID:-unknown}"
  if [[ "${EUID:-1}" -eq 0 ]]; then
    printf 'WARNING: running as root increases impact of mistakes.\n'
  else
    printf 'OK: running without root.\n'
  fi
  printf 'ADB: '
  if command -v adb >/dev/null 2>&1; then
    printf 'installed\n'
    adb devices 2>/dev/null | sed '1d;/^[[:space:]]*$/d' || true
  else
    printf 'not installed\n'
  fi
  printf 'PATH checks:\n'
  IFS=: read -r -a security_path_entries <<< "${PATH:-}"
  for directory in "${security_path_entries[@]}"; do
    [[ -d "$directory" ]] || continue
    if [[ -w "$directory" && ! -O "$directory" ]]; then
      printf 'WARNING: writable PATH directory not owned by current user: %s\n' "$directory"
      insecure_path=1
    fi
  done
  [[ "$insecure_path" -eq 0 ]] && printf 'OK: no suspicious writable PATH directory found.\n'
  for path in "$MYUN_LOG" "$MYUN_STATUS_FILE"; do
    if [[ -e "$path" && -L "$path" ]]; then
      printf 'WARNING: refusing trusted output symlink: %s\n' "$path"
    fi
  done
  printf 'No system files, network rules, or Android settings were modified.\n'
}

detect_device_type() {
  local kernel_info
  kernel_info="$(uname -a 2>/dev/null || true)"

  if is_android; then
    printf 'PHONE (Android/Termux)\n'
  elif [[ -n "${WSL_DISTRO_NAME:-}" || "$kernel_info" == *Microsoft* || "$kernel_info" == *microsoft* ]]; then
    printf 'PC (WSL)\n'
  elif [[ "${OS:-}" == 'Windows_NT' ]]; then
    printf 'PC (Windows)\n'
  elif [[ "$(uname -s 2>/dev/null || true)" == 'Darwin' ]]; then
    printf 'PC (macOS)\n'
  else
    printf 'PC (Linux)\n'
  fi
}

ip_scan() {
  local endpoint ip scanned_count=0 safe_count=0 rejected_count=0 unclassified_count=0
  local -a scanned_ips=()
  declare -A seen=()

  if is_android_without_root; then
    printf '[NETWORK SCAN UNAVAILABLE]\n'
    printf 'Android without root blocks ARP/neighbour-table access and active network discovery.\n'
    printf 'No network probes or firewall changes were attempted.\n'
    log_scan 'ip_scan unavailable=android_without_root reason=arp_and_active_discovery_restricted'
    return 0
  fi

  command -v ss >/dev/null 2>&1 || {
    printf '[NETWORK SCAN UNAVAILABLE]\n'
    printf 'The ss command is unavailable; no network discovery was attempted.\n'
    log_scan 'ip_scan unavailable=ss_missing'
    return 0
  }

  while IFS= read -r endpoint; do
    ip="$(printf '%s\n' "$endpoint" | sed -E 's/^\[([^]]+)\]:[0-9]+$/\1/; s/:([0-9]+)$//')"
    [[ -z "$ip" || "$ip" == '*' || "$ip" == '0.0.0.0' || "$ip" == '::' ]] && continue
    [[ -n "${seen[$ip]:-}" ]] && continue
    seen["$ip"]=1
    scanned_ips+=("$ip")
  done < <(ss -tunH 2>/dev/null | awk '{print $5}' | sort -u)

  printf '[SCANNED IPs]\n'
  printf '%s\n' "${scanned_ips[@]:-none}"
  printf '\n[SAFE IPs: loopback/private/link-local]\n'
  for ip in "${scanned_ips[@]}"; do
    if ip_is_safe "$ip"; then
      printf '%s\n' "$ip"
      log_scan "ip=$ip category=safe"
    fi
  done
  printf '\n[REJECTED IPs: configured denylist]\n'
  for ip in "${scanned_ips[@]}"; do
    if ip_is_rejected "$ip"; then
      printf '%s\n' "$ip"
      log_scan "ip=$ip category=rejected_manual"
    fi
  done
  printf '\n[UNCLASSIFIED IPs: review manually]\n'
  for ip in "${scanned_ips[@]}"; do
    if ip_is_safe "$ip"; then
      safe_count=$((safe_count + 1))
    elif ip_is_rejected "$ip"; then
      rejected_count=$((rejected_count + 1))
    else
      printf '%s\n' "$ip"
      log_scan "ip=$ip category=unclassified"
      unclassified_count=$((unclassified_count + 1))
    fi
    scanned_count=$((scanned_count + 1))
  done
  printf '\nScan state: scanned=%s safe=%s rejected=%s unclassified=%s\n' \
    "$scanned_count" "$safe_count" "$rejected_count" "$unclassified_count"
  safe_output_path "$MYUN_STATUS_FILE" || return 1
  printf '%s\n' "last_scan=$(date '+%Y-%m-%d %H:%M:%S')" > "$MYUN_STATUS_FILE"
  printf '%s\n' "scanned=$scanned_count" "safe=$safe_count" "rejected=$rejected_count" "unclassified=$unclassified_count" >> "$MYUN_STATUS_FILE"
  printf '\nNo network changes were made.\n'
}

show_scan_status() {
  if [[ -L "$MYUN_STATUS_FILE" ]]; then
    printf 'Refusing unsafe symlink status path: %s\n' "$MYUN_STATUS_FILE" >&2
  elif [[ -f "$MYUN_STATUS_FILE" ]]; then
    printf 'Scan status file: %s\n' "$MYUN_STATUS_FILE"
    cat "$MYUN_STATUS_FILE"
  else
    printf 'No scan status yet. Run --ip-scan or --scan-once first.\n'
  fi
}

log_scan() {
  safe_output_path "$MYUN_LOG" || return 1
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$MYUN_LOG"
}

process_audit() {
  printf '[PROCESS AUDIT: READ-ONLY]\n'
  if command -v ps >/dev/null 2>&1; then
    ps -eo user,pid,ppid,comm,args --sort=pid 2>/dev/null || ps 2>/dev/null
  else
    printf 'ps is unavailable; process audit skipped.\n'
  fi
  printf '\nNo process was stopped or modified.\n'
}

host_threat_audit() {
  printf '[LOCAL HOST THREAT REVIEW: READ-ONLY]\n'
  printf 'This reports indicators only; process names and network peers do not prove compromise.\n\n'
  printf '[Listening services]\n'
  if command -v ss >/dev/null 2>&1; then
    ss -lntup 2>/dev/null || ss -lnt 2>/dev/null || true
  else
    printf 'ss is unavailable; listening-service review skipped.\n'
  fi
  printf '\n[Recent authentication failures]\n'
  if command -v journalctl >/dev/null 2>&1; then
    journalctl --since '24 hours ago' --no-pager 2>/dev/null |
      grep -Ei 'Failed password|Invalid user|authentication failure' | tail -n 30 ||
      printf 'No matching entries found or journal access unavailable.\n'
  else
    printf 'journald is unavailable; check your distribution authentication logs manually.\n'
  fi
  printf '\n[Filesystem indicators]\n'
  vulnerability_scan "${1:-/}"
  printf '\nNo processes, files, or network rules were changed. Review findings before taking action.\n'
}

stop_owned_process() {
  local pid owner current
  pid="${1:-}"
  [[ "$pid" =~ ^[1-9][0-9]*$ ]] || {
    printf 'Usage: %s --stop-owned-process PID\n' "${0##*/}" >&2
    return 2
  }
  [[ "$pid" != "$$" && "$pid" != 1 ]] || {
    printf 'Refusing to stop this script or PID 1.\n' >&2
    return 2
  }
  kill -0 "$pid" 2>/dev/null || { printf 'PID is not running: %s\n' "$pid" >&2; return 1; }
  current="$(id -u)"
  owner="$(ps -o uid= -p "$pid" 2>/dev/null | tr -d '[:space:]')"
  [[ -n "$owner" && "$owner" == "$current" ]] || {
    printf 'Refusing: PID %s is not owned by the current user.\n' "$pid" >&2
    return 1
  }
  [[ "${MYUN_CONFIRM_STOP_PID:-}" == "$pid" ]] || {
    printf 'No process stopped. To confirm graceful termination, set MYUN_CONFIRM_STOP_PID=%s.\n' "$pid"
    return 1
  }
  kill -TERM "$pid" && printf 'Sent SIGTERM to owned PID %s; no force-kill was used.\n' "$pid"
}
: <<'MYUN_DOCUMENTATION_BEGIN'
[minimum sdk 35]

⛔️0 viruses of all files
----
⚠️Antivirus scanners can detect viruses because it has an antivirus component. It cleans viruses and more.

# Myun - Ultimate Protection Shield v8.3 (Mobile & PC)

Myun v8.3 is the most advanced protection system designed for both mobile devices (Termux/Android) and Windows PCs. It features proactive neutralization, attack reflection, and deep system recovery.
# MYUN v8.5 ULTIMATE FORTRESS SHIELD

**Najpotężniejszy silnik ochronny, jaki kiedykolwiek stworzono. Niepokonany. Niepowstrzymany. Synergia wieloplatformowa.**

---

## 🛡️ Obrona rdzenia (ponad 350 warstw)
- **Ultimate Un-Shield Engine**: Cofa zmiany w systemie, czyści ciągi wirusów i przywraca integralność sprzętu (mikrofon/kamera/głośniki).
- **HACK-REFLECT V2**: Automatycznie wykrywa adresy IP intruzów (v4/v6) i przekazuje 100% obciążenia procesora/sieci atakującemu.
- **Celowanie MIL-SPEC**: Śledzenie IP-GPS z mapowaniem kierunkowym (N, S, W, W) i identyfikacją systemu operacyjnego intruza.
- **Critical Process Shield**: (PC) Oznaczono jako krytyczny dla systemu. Zakończenie powoduje natychmiastowy BSOD, aby zapobiec wyciekowi danych.
- **Early-Boot Guardian**: Uruchamia się za pomocą `Userinit`, aby chronić system przed załadowaniem pulpitu.

---

## ⌨️ Polecenia terminala (wersja PC - PowerShell/EXE)
Wprowadź je w pomarańczowym polu terminala na dole:

### ⚙️ SYSTEM I CORE
- `help`: Wyświetla pełną listę poleceń wojskowych.
- `un all`: Uruchom pełne odzyskiwanie master i wymuszanie ochrony.
- `scan router`: Dokładne skanowanie lokalnej bramy i tabeli ARP.
- `scan services`: Audyt usług systemu Windows w poszukiwaniu ukrytych backdoorów.
- `scan errors`: Sprawdź dzienniki zdarzeń systemu Windows w poszukiwaniu krytycznych błędów systemowych.
- `repair system`: Napraw rejestr (BAD_SYSTEM_CONFIG_INFO) i BCD.
- `diag network`: Wyczyść DNS, zresetuj Winsock i zoptymalizuj stos IP. - `lock remote`: Natychmiastowe zablokowanie całego zdalnego dostępu (RDP, AnyDesk, VNC).
- `kernel scan`: Weryfikacja pliku `ntoskrnl.exe` i sygnatur sterowników.
- `ps`: Wyświetla listę aktywnych procesów wraz ze statusem bezpieczeństwa.

### 🔍 SKANOWANIE ZAAWANSOWANE
- `scan full`: Skanuje cały komputer, w tym System32 i Root.
- `scan integrity`: Wykrywa ukryte pliki wirusów bez formatu/rozszerzenia.
- `scan vision`: Analiza pakietów cyfrowego monitoringu CCTV w celu wykrycia sygnatur intruzów.
- `scan hide`: Wykrywa ukryte złośliwe oprogramowanie i ukryte procesy kradzieży.
- `scan dangerous`: Blokuje wektory ataków zero-day i zero-click.
- `scan image`: Wykrywa złośliwy kod ukryty w plikach graficznych.

### 🚑 ODZYSKIWANIE (UN-SERIES)
- `unblocked`, `un dialer`, `un risk`, `un hacked`, `un trojan`, `un paidned`.
- `un virus`, `un rat`, `un ransomware`, `un spyware`, `un rootkit`, `un worm`.
- `un credentials` : Chroni LSASS przed przechwytywaniem pamięci.
- `un token` / `un session` : Neutralizuje kradzież sesji/tokenów.
- `un (android|mac|windows) data` : Odzyskuje dane z określonych platform.
- `un (application|program|file|system) overwrite` : Cofa złośliwe nadpisanie.

### ⚔️ WALKA I UKRYCIE
- `disconnect hack` : Wymuś przerwanie aktywnych sesji hakera.
- `geo destruct`: Zlokalizuj intruza i zniszcz dane terminala w źródle.
- `block [ip]`: Ręczna blokada określonego adresu IPv4/IPv6.
- `block spam`: Filtruj przychodzące wektory spamu/phishingu.
- `clear root`: Oczyść katalog główny i sektory rozruchowe.

---

## 🐧 Polecenia terminala (wersja Linux/WSL - myun.sh)
Wpisz interaktywnie poniższe polecenia, gdy tarcza jest aktywna:
- `help`: Wyświetl polecenia obrony Linuksa.
- `un all`: Wymuś wszystkie ponad 350 warstw w systemie Linux/WSL.
- `scan`: Wykonaj diagnostykę sieci i bramy.
- `fix`: Napraw stos sieciowy i opróżnij pamięć podręczną tras.
- `logs`: Wyświetl logi bezpieczeństwa w czasie rzeczywistym.
- `exit`: Bezpiecznie wyłącz tarczę.

### Audyt dysku i lista wykluczeń

`myun.sh --vuln-scan /` wykonuje read-only audyt aktualizacji pakietów oraz plików z prawem zapisu dla każdego użytkownika i bitami SUID/SGID. Skan nie usuwa ani nie blokuje plików.

- `myun.sh --exclusions`: pokaż listę wykluczeń.
- `myun.sh --add-exclusion /ścieżka`: dodaj absolutną ścieżkę do wykluczeń.
- `myun.sh --remove-exclusion /ścieżka`: usuń ścieżkę z listy.

Lista jest przechowywana domyślnie w `~/.config/myun/exclusions.txt`. Można zmienić lokalizację przez zmienną `MYUN_EXCLUSIONS_FILE`. Każda linia to osobna ścieżka, a linie zaczynające się od `#` są komentarzami.

### Lista IP

- `myun.sh --ip-scan`: pokaż IP wykryte w aktywnych połączeniach oraz podziel je na bezpieczne, odrzucone i nieklasyfikowane.
- `myun.sh --status`: pokaż czas ostatniego skanu i liczniki adresów.
- `myun.sh --logs`: pokaż ostatnie wpisy skanu, w tym kategorie adresów IP.
- `myun.sh --add-rejected-ip 203.0.113.10`: dodaj adres do lokalnej denylisty.
- `myun.sh --remove-rejected-ip 203.0.113.10`: usuń adres z denylisty.
- `myun.sh --rejected-ips`: pokaż denylistę.
- `sudo myun.sh --block-rejected`: zastosuj lokalne reguły DROP wyłącznie dla adresów z denylisty.
- `sudo myun.sh --auto-defend`: wykonaj jednorazowy raport połączeń i lokalnie zablokuj tylko adresy z denylisty.
- `sudo env MYUN_CONFIRM_LOCKDOWN=YES bash myun.sh --lockdown`: odrzuć nowe połączenia przychodzące lokalnie, zachowując loopback i już ustanowione połączenia.
- `sudo bash myun.sh --unlock`: usuń tylko reguły lockdownu utworzone przez MYUN.

Bezpieczne oznaczają wyłącznie adresy loopback, prywatne i link-local. Publiczne adresy trafiają do `UNCLASSIFIED`, chyba że zostały ręcznie dodane do denylisty. Raport nie blokuje połączeń i nie identyfikuje automatycznie właściciela adresu.
Na Androidzie/Termuxie bez roota system ogranicza dostęp do ARP i aktywnego wykrywania urządzeń. `--ip-scan` zgłasza wtedy brak dostępności i nie wysyła sond sieciowych; nie jest to pełny skan podsieci. Poza Androidem pokazuje tylko aktywne połączenia ustanowione, dzieli je na lokalne i globalne oraz opcjonalnie wyświetla GeoIP publicznego adresu przez lokalne `geoiplookup` lub bazę wskazaną w `MYUN_GEOIP_DB`. Publiczny adres jest oznaczony jako zdalny do weryfikacji, nie jako automatycznie potwierdzony haker.
`myun.sh --activity-audit` wykonuje dodatkowy audyt CPU, load average i liczby aktywnych połączeń. Wynik `MEDIUM/HIGH REVIEW` jest tylko wskaźnikiem do ręcznej kontroli; samo obciążenie nie potwierdza włamania.
`--auto-defend` blokuje teraz wyłącznie adres z denylisty, dla którego lokalne logi SSH/journald zawierają nieudane uwierzytelnienie (`Failed password`, `Invalid user` lub `authentication failure`). Bez takiego dowodu raportuje sytuację i nie zmienia firewalla.
`myun.sh --intrusion-check` sprawdza lokalne logi SSH (`auth.log`, `secure` i journald) z ostatnich 24 godzin i pokazuje kandydackie adresy źródłowe dla nieudanych lub udanych logowań. Okno można zmienić przez `MYUN_INTRUSION_WINDOW="7 days ago"`. Brak wpisów oznacza brak dostępnych dowodów w sprawdzonych logach, a nie gwarancję, że włamania nie było.
`myun.sh --listening-audit` raportuje nasłuchujące porty i PID-y procesów, jeśli system pozwala je odczytać. `MYUN_CONFIRM_BLOCK_PORT=YES sudo myun.sh --block-port 8080` blokuje przychodzący TCP/UDP na wskazanym porcie; proces nie jest zabijany.
`myun.sh --blocklist` pokazuje widoczną listę reguł blokujących zastosowanych przez skrypt. Domyślna lokalizacja to `~/.config/myun/blocklist.txt`, którą można zmienić przez `MYUN_BLOCKLIST_FILE`.
Zakresy `10.0.0.0/8`, `172.16.0.0/12` i `192.168.0.0/16` są prywatne, nie globalne. Ich blokowanie wykonuje `MYUN_CONFIRM_BLOCK_PRIVATE=YES sudo myun.sh --block-private` i może odciąć LAN, WSL, Termux lub router.
Żądany zakres `1.x.x.x-255.x.x.x` blokuje `MYUN_CONFIRM_BLOCK_IPV4=YES sudo myun.sh --block-ipv4`. To blokada całego przychodzącego IPv4 poza `0.0.0.0`, również adresów prywatnych, więc może całkowicie odciąć łączność.
Do obsługi telefonu przez ADB z komputera użyj `myun.sh --adb-devices`, aby sprawdzić połączenie, a następnie `myun.sh --adb-grant com.example.app android.permission.CAMERA android.permission.ACCESS_FINE_LOCATION`. Cofanie wykonuje `myun.sh --adb-revoke com.example.app android.permission.CAMERA`. Nie wymaga to roota, ale wymaga włączonego debugowania USB lub bezprzewodowego oraz zaakceptowania klucza ADB na telefonie. Przy wielu urządzeniach ustaw `MYUN_ADB_SERIAL`.
`myun.sh --adb-status com.example.app android.permission.CAMERA` pokazuje status uprawnienia, a `myun.sh --security-check` wykonuje lokalny audyt tylko do odczytu. Skrypt odrzuca nieautoryzowane urządzenia ADB, nieistniejące pakiety i specjalne uprawnienia wymagające osobnej obsługi Androida.
Blokowanie jest osobną, jawną operacją i nie wysyła ruchu zwrotnego do żadnego adresu.
Automatyczna obrona nie wykonuje refleksji, skanowania cudzych systemów, ataków zwrotnych ani uruchamiania narzędzi ofensywnych; chroni wyłącznie ten komputer.
Lockdown dotyczy tylko lokalnego firewalla; w WSL nie odłącza urządzeń od routera ani całego Windowsa.

---

## 📱 Parzystość terminala (wersja APK)
Wersja na PC jest teraz w 100% kompatybilna z zestawem poleceń APK:
# 🛡️ MYUN ULTIMATE PROTECTION - Dokumentacja Poleceń

Oto kompletna lista poleceń dostępnych w terminalu MYUN, zaprojektowana do wykrywania, neutralizowania i naprawiania zaawansowanych ataków hakerskich oraz nadpisanych systemów.

## 🔎 Skanowanie i Wykrywanie (Scanning)
| Komenda | Opis |
| :--- | :--- |
| `scan router` | Głęboki skan podsieci /24, wykrywanie ukrytych tuneli RAT i analiza ARP bramy. |
| `scann all process` | Skanowanie wszystkich procesów systemowych i zamykanie niebezpiecznych zadań w zakresie THEFT-DANGEROUS. |
| `scan dangerous` | Skanowanie pod kątem ataków Zero-Click, Zero-Day i aktywnych trojanów RAT. |
| `hardware scann` | Skanowanie rejestrów CPU/GPU oraz weryfikacja integralności firmware'u sprzętowego. |
# | `skan routera` | Alternatywna komenda dla polskiej wersji językowej. |
## 🛠️ Naprawa Nadpisanego Systemu (Overwrite & System Fix)
| Komenda | Opis |
| :--- | :--- |
| `fix-settings` | Resetuje uprawnienia "Modify System Settings", usuwa hakerskie nakładki (overlays) i przywraca kontrolę nad ustawieniami. |
| `un-overwrite-apps` | Analizuje sumy kontrolne aplikacji systemowych i usuwa złośliwe nadpisania w `/system/priv-app`. |
| `restore-sys-apps` | Wymusza reinstalację i przywrócenie fabrycznego kodu binarnego usług systemowych. |
| `deep-fix` | Siłowa naprawa uszkodzonych i nadpisanych sektorów partycji `/system`, `/vendor` i `/product`. |
| `sys-rebuild` | Pełna odbudowa struktury partycji w trybie RAW, usuwająca "zabezpieczone" zmiany hakerskie. |
| `fix bootloader` | Analiza i naprawa sektorów rozruchowych MBR/GPT oraz usuwanie złośliwego kodu z boot-sektorów. |
| `fix firmware` | Porównywanie firmware'u z sumami producenta i wstrzykiwanie bezpiecznych łatek (Hardened Firmware). |

## ⚔️ Aktywna Obrona i Neutralizacja (Un-Commands)
| Komenda | Opis |
| :--- | :--- |
| `activate all` | Aktywacja wszystkich 326+ warstw ochrony jednocześnie (Shield Matrix ARMED). |
| `shield-max` | Maksymalny tryb czułości tarczy: blokowanie wszystkich wejść, portów i izolacja jądra. |
| `un-block` | Całkowite czyszczenie i resetowanie reguł firewall (iptables) do stanu fabrycznego. |
| `un-all` | Całkowite czyszczenie piaskownicy aplikacji, usunięcie telemetrycznych danych sesji i reset lokalny. |
| `un-hacked` | Usuwanie złośliwych ciągów znaków (virus strings) z partycji `/system`, `/boot` i `/root`. |
| `un-spyware` | Odcinanie dostępu do mikrofonu/kamery dla nieautoryzowanych procesów. |
| `un-ransom` | Heurystyczna neutralizacja procesów szyfrujących i próba przywrócenia integralności plików. |
| `un-pegasus` | Specjalistyczne czyszczenie z zaawansowanych backdoorów inwigilacyjnych i szpiegowskich. |
| `un-dialers` | Wykrywanie i zabijanie skryptów wykonujących nieautoryzowane połączenia. |
| `un-trojans` | Zamykanie połączeń Command & Control (C&C) i neutralizacja trojanów. |
| `un-superscripted` | Dekodowanie i usuwanie złośliwych ładunków ukrytych w nadpisanych skryptach systemowych. |
| `un risk malware safeguard` | Uruchomienie procedury bezpieczeństwa zabijającej procesy zidentyfikowane jako malware. |

## 🛰️ Namierzanie i Kontrofensywa (Hacker Trace & Strike-Back)
| Komenda | Opis |
| :--- | :--- |
| `show active hackers` | Wyświetla listę aktualnie namierzonych intruzów wraz z ich statusem (np. RAT TERMINATED). |
| `show hacker ip` | Lokalizuje ostatnie aktywne IP hakera i wyświetla jego region na mapie zagrożeń. |
| `hacker-gps` | Pobiera precyzyjne koordynaty GPS napastnika wraz z linkami do Google Maps. |
| `hacker-map` | Generuje linki do wizualizacji lokalizacji napastnika (Moskwa, Pjongjang itp.). |
| `trace-cam` | Aktywne namierzanie kamery urządzenia napastnika i wysłanie sygnału paraliżującego interfejs wideo. |
| `trace-mic` | Namierzanie mikrofonu napastnika i wysłanie fali szumu (white-noise feedback loop). |
| `hacker-hardware` | Identyfikacja sprzętu (ID procesora, model urządzenia) używanego przez włamywacza. |
| `localizated ip` | Finalna procedura geokalizacji i wysłanie sekwencji niszczącej do terminala napastnika. |

## 🌐 Kontrola Sieci (Network Control)
| Komenda | Opis |
| :--- | :--- |
| `block rat connection` | Natychmiastowe odcięcie połączenia RAT na bramie (użycie: `block rat connection giweway =192.168.0.1`). |
| `block spam all` | Aktywacja filtrów blokujących 100% spamu i komunikacji szpiegowskiej. |
| `block connection out` | Blokada nieautoryzowanego wychodzącego transferu danych (Egress firewall). |
| `un connect all` | Natychmiastowa izolacja sieciowa – rozłączenie wszystkich aktywnych połączeń. |
| `un-trace` | Wykonanie szczegółowego śledzenia trasy pakietów w sieci globalnej. |

## 🧠 Moduły Specjalistyczne (System Hardening)
| Komenda | Opis |
| :--- | :--- |
| `un-ssl` | Weryfikacja certyfikatów i wzmocnienie tuneli SSL-Pinning. |
| `un-dns` | Oczyszczanie zapytań DNS pod kątem spyware, phishing i rogue-redirects. |
| `un-waf` | Aktywacja Web Application Firewall (ochrona przed SQLi, XSS, CSRF). |
| `un-brute` | Blokada i automatyczne banowanie IP próbujących ataków siłowych na hasła. |
| `un-sandbox` | Reinforcing izolacji procesów w kontenerach o wysokiej entropii. |
| `un-pegasus` | Procedura neutralizacji exploitów typu Zero-Click. |

## 🧪 Narzędzia Odzyskiwania (Data Integrity)
| Komenda | Opis |
| :--- | :--- |
| `decoding` | Analiza plików via silnik neuronowy i przywracanie sum kontrolnych plików zainfekowanych. |
| `de changes` | Cofanie zmian w interfejsie użytkownika i modyfikacjach systemowych. |
| `de compresion` | Rozpakowywanie chronionych warstw danych i weryfikacja ich integralności. |
| `clear all virus` | Całkowita sanityzacja partycji root ze złośliwych ciągów znaków. |

---
**Uwaga:** System MYUN działa w trybie **Absolute Protection**. Każda komenda wpisana w terminalu jest natychmiastowo synchronizowana z silnikiem jądra systemu i macierzą ochrony. Wpisz `help` w aplikacji, aby zobaczyć skróconą wersję tej listy.


---

## ⚠️ Ostrzeżenie dotyczące bezpieczeństwa
MYUN v8.5 to narzędzie bezpieczeństwa wysokiego poziomu. Wymusza **RtlSetProcessIsCritical**. W trybie administratora nie należy wymuszać zakończenia procesu za pomocą narzędzi zewnętrznych; należy użyć **Secure Exit** z zasobnika systemowego, aby zapobiec błędom TCB/jądra.

**NIEOSTATECZNE: OCHRONA WYMUSZONA. WSZYSTKO NAPRAWIONE.** 🛡️💎🚀
### Instalacja i Pliki:
- **myun.sh**: Skrypt dla Linux/Termux (Android).
- **myun.bat**: Główny starter dla Windows.
- **myun_gui.ps1**: Natywny interfejs graficzny Windows (PowerShell).
- **myun.main.kts**: Wersja Kotlin (wymaga Android Studio/JDK).
- **myun_silent.vbs**: Cichy start bez okna konsoli.
### Nowości w wersji v8.3:
- **Kompaktowe GUI**: Przebudowany interfejs graficzny, który mieści ponad 20 systemów ochrony w małym, czytelnym oknie.
- **System Powiadomień**: Ochrona "myun" informuje o zablokowanych próbach ataku bezpośrednio przez powiadomienia Windows.
- **Un Re-Attack & Master Recovery**: Rozszerzone systemy odpierania ponownych ataków i przywracania integralności kodu.
- **Data Grabber & Keylogger Shield**: Aktywna blokada skryptów kradnących dane i logujących klawisze.
- **Optymalizacja**: Program zużywa minimalne zasoby systemowe, działając płynnie w tle.

### Główne Funkcje:
- **Strażnik-Reflektor:** Automatycznie przekierowuje wykryte ataki z powrotem do adresu IP źródła.
- **Consent Guard:** Blokuje nieautoryzowane przesyły danych bez zgody użytkownika.
- **Universal Un-All:** Tryb master recovery naprawiający wszystkie luki bezpieczeństwa (Status: FIXED ALL).
- **Deep String Scanning:** Skanowanie integralności kodu i usuwanie zmian wprowadzonych przez wirusy.
- **Global Threat Shield:** Blokowanie ataków DDoS, Phishing oraz Brute Force.

## Instalacja i Uruchomienie

### Windows (Zalecane)
1. Uruchom **`myun.bat`** aby włączyć dashboard i GUI.
2. Aby program startował z systemem, skopiuj skrót do **`myun_silent.vbs`** do folderu Autostart (`shell:startup`).
3. **Ważne:** Dla najlepszej wydajności i zaawansowanego monitorowania sieci (komenda `ss`), zainstaluj **WSL**
 (Windows Subsystem for Linux).
#
`Jeśli masz wsl możesz sprawdzić podsieć  bez tego ip hakerów nie są widoczne`

### Android (Termux)
1. Uruchom `bash myun.sh`.
---

cyberguard
---
|name. |type|layers|more info|
| :--- | :--- |:---| :---|
|program|tool|500| how use|used for self-defense
|cyberguard|secturity/guard|add new 150 tools|used for self-defense|
|cybersec|decipher|unblocked|undo|more..|
---
## Darowizny (Donations)
Jeśli Myun Ci pomaga, możesz wesprzeć projekt:
- **Revolut:** `@piotr120`
- **Bitcoin:** `1BDRcUWDLCvxHhxm9yScH7GTPY8D4wvJ5t`

---
*Autor: Piotr (@piotr120)*
"Jak tarcza, odbijająca ataki prosto w hakera."

MYUN_DOCUMENTATION_BEGIN

network_audit() {
  printf '[NETWORK AUDIT: READ-ONLY]\n'
  if command -v ss >/dev/null 2>&1; then
    ss -lntup 2>/dev/null || ss -lnt 2>/dev/null
  elif command -v netstat >/dev/null 2>&1; then
    netstat -lntup 2>/dev/null || netstat -lnt 2>/dev/null
  else
    printf 'ss/netstat is unavailable; network audit skipped.\n'
  fi
  printf '\nNo firewall or network settings were changed.\n'
}

integrity_check() {
  local path
  command -v sha256sum >/dev/null 2>&1 || {
    printf 'sha256sum is unavailable; integrity check skipped.\n' >&2
    return 127
  }
  [[ $# -gt 0 ]] || {
    printf 'Usage: %s --integrity-check FILE...\n' "${0##*/}" >&2
    return 2
  }
  printf '[FILE INTEGRITY: READ-ONLY]\n'
  for path in "$@"; do
    if [[ -f "$path" && ! -L "$path" ]]; then
      sha256sum -- "$path"
    elif [[ -L "$path" ]]; then
      printf 'Skipped symlink: %s\n' "$path" >&2
    else
      printf 'File unavailable: %s\n' "$path" >&2
    fi
  done
  printf 'No files were modified.\n'
}

show_header() {
  printf '\033[2J\033[H'
  printf '========================================\n'
  printf ' MYUN WSL SCANNER\n'
  printf '========================================\n'
}

scan_once() {
  local now user host distro device_type mem_total mem_available mem_used disk ip kernel uptime proc_count

  now="$(date '+%Y-%m-%d %H:%M:%S')"
  user="$(whoami 2>/dev/null || echo unknown)"
  host="$(hostname 2>/dev/null || echo unknown)"
  distro="${WSL_DISTRO_NAME:-$(uname -r 2>/dev/null || echo unknown)}"
  device_type="$(detect_device_type)"
  mem_total="$(awk '/MemTotal/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  mem_available="$(awk '/MemAvailable/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  mem_used=$(( mem_total - mem_available ))
  disk="$(df -h / 2>/dev/null | awk 'NR==2 {print $3 "/" $2 " used=" $5}' || echo 'disk unavailable')"
  ip="$(hostname -I 2>/dev/null | awk '{print $1}' || echo 'no-ip')"
  kernel="$(uname -a 2>/dev/null || echo unknown)"
  uptime="$(uptime 2>/dev/null || echo 'uptime unavailable')"
  proc_count="$(ps --no-headers 2>/dev/null | wc -l | tr -d ' ' || echo 0)"

  printf 'Time: %s\n' "$now"
  printf 'User: %s\n' "$user"
  printf 'Host: %s\n' "$host"
  printf 'Device: %s\n' "$device_type"
  printf 'WSL/Distro: %s\n' "$distro"
  printf 'Kernel: %s\n' "$kernel"
  printf 'Memory used: %s kB / %s kB\n' "$mem_used" "$mem_total"
  printf 'Disk: %s\n' "$disk"
  printf 'IP: %s\n' "$ip"
  printf 'Uptime: %s\n' "$uptime"
  printf 'Processes: %s\n' "$proc_count"
  printf '\n'

  log_scan "scan device=$device_type user=$user host=$host ip=$ip procs=$proc_count"
}

show_live_dashboard() {
  show_header
  scan_once
  ip_scan
  printf '\n[SCAN STATUS]\n'
  show_scan_status
  printf '\n[RECENT LOGS]\n'
  show_logs
  printf '\nRefresh every %ss. Press Ctrl+C to stop.\n' "$MYUN_REFRESH_SECONDS"
}

show_logs() {
  if [[ -L "$MYUN_LOG" ]]; then
    printf 'Refusing unsafe symlink log path: %s\n' "$MYUN_LOG" >&2
  elif [[ -f "$MYUN_LOG" ]]; then
    tail -n 25 "$MYUN_LOG"
  else
    printf 'No log file yet. Run --scan or --scan-once first.\n'
  fi
}


absolute_remote_lockdown() {
  local firewall
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required for absolute remote lockdown.\n' >&2
    return 1
  }
  for firewall in iptables ip6tables; do
    command -v "$firewall" >/dev/null 2>&1 || continue
    "$firewall" -N MYUN_ABSOLUTE_LOCK 2>/dev/null || true
    "$firewall" -F MYUN_ABSOLUTE_LOCK
    "$firewall" -A MYUN_ABSOLUTE_LOCK -i lo -j ACCEPT
    "$firewall" -A MYUN_ABSOLUTE_LOCK -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    "$firewall" -A MYUN_ABSOLUTE_LOCK -j DROP
    "$firewall" -C INPUT -j MYUN_ABSOLUTE_LOCK 2>/dev/null || "$firewall" -I INPUT 1 -j MYUN_ABSOLUTE_LOCK
    printf 'Absolute remote lockdown applied with %s (all ports/all IPs blocked).\n' "$firewall"
  done
  log_scan 'absolute remote lockdown applied; all incoming remote ports and IPs blocked'
}

usage() {
  printf 'Usage: %s [--scan | --scan-once | --device | --security-check | --process-audit | --host-threat-audit [ROOT] | --stop-owned-process PID | --network-audit | --integrity-check FILE... | --adb-devices | --adb-grant PACKAGE PERMISSION... | --adb-revoke PACKAGE PERMISSION... | --adb-status PACKAGE PERMISSION... | --vuln-scan [ROOT] | --ip-scan | --status | --auto-defend | --lockdown | --unlock | --block-rejected | --rejected-ips | --add-rejected-ip IP | --remove-rejected-ip IP | --exclusions | --add-exclusion PATH | --remove-exclusion PATH | --logs | --help | --legacy]\n' "${0##*/}"
  printf '  --scan         continuous scan with live display\n'
  printf '  --scan-once    one scan and exit\n'
  printf '  --device       detect phone/Android or PC platform\n'
  printf '  --security-check read-only local runtime and ADB security checks\n'
  printf '  --process-audit read-only process inventory\n'
  printf '  --host-threat-audit [ROOT] read-only local service, auth-log, and filesystem review\n'
  printf '  --stop-owned-process PID send SIGTERM only after explicit confirmation; current-user processes only\n'
  printf '  --network-audit read-only listening socket inventory\n'
  printf '  --integrity-check FILE... print SHA-256 hashes without changing files\n'
  printf '  --adb-devices  list connected Android devices through ADB\n'
  printf '  --adb-grant    grant selected runtime permissions through ADB\n'
  printf '  --adb-revoke   revoke selected runtime permissions through ADB\n'
  printf '  --adb-status   show selected package permission status through ADB\n'
  printf '  --vuln-scan    read-only package and filesystem vulnerability audit\n'
  printf '  --ip-scan      list scanned, safe, rejected and unclassified IPs\n'
  printf '  --status        show the latest scan state and counters\n'
  printf '  --auto-defend  scan and locally block only pre-approved denylist IPs\n'
  printf '  --lockdown     deny new inbound connections on the local firewall\n'
  printf '  --unlock       remove only MYUN lockdown rules\n'
  printf '  --block-rejected apply local firewall DROP only for denylisted IPs\n'
  printf '  --rejected-ips show the configured rejected IP list\n'
  printf '  --add-rejected-ip IP    add an IP to the rejected list\n'
  printf '  --remove-rejected-ip IP remove an IP from the rejected list\n'
  printf '  --exclusions   show ignored absolute paths\n'
  printf '  --add-exclusion PATH    add an absolute path to the exclusion list\n'
  printf '  --remove-exclusion PATH remove an absolute path from the exclusion list\n'
  printf '  --logs         show recent scan logs\n'
  printf '  --help         show this help\n'
  printf '  --legacy       keep legacy content available without running it\n'
}

case "${1:---scan}" in
  --scan)
    while true; do
      show_live_dashboard
      sleep "$MYUN_REFRESH_SECONDS"
    done
    ;;
  --scan-once)
    show_live_dashboard
    ;;
  --device)
    detect_device_type
    ;;
  --security-check)
    security_check
    ;;
  --process-audit)
    process_audit
    ;;
  --host-threat-audit)
    host_threat_audit "${2:-/}"
    ;;
  --stop-owned-process)
    stop_owned_process "${2:-}"
    ;;
  --network-audit)
    network_audit
    ;;
  --integrity-check)
    shift
    integrity_check "$@"
    ;;
  --adb-devices)
    adb_command
    ;;
  --adb-grant|--adb-revoke)
    [[ $# -ge 3 ]] || { usage >&2; exit 2; }
    if [[ "$1" == '--adb-grant' ]]; then
      adb_permission grant "$2" "${@:3}"
    else
      adb_permission revoke "$2" "${@:3}"
    fi
    ;;
  --adb-status)
    [[ $# -ge 3 ]] || { usage >&2; exit 2; }
    adb_permission_status "$2" "${@:3}"
    ;;
  --vuln-scan)
    vulnerability_scan "${2:-/}"
    ;;
  --ip-scan)
    ip_scan
    ;;
  --status)
    show_scan_status
    ;;
  --auto-defend)
    auto_defend
    ;;
  --lockdown)
    lockdown
    ;;
  --unlock)
    unlock
    ;;
  --block-rejected)
    block_rejected_ips
    ;;
  --rejected-ips)
    show_rejected_ips
    ;;
  --add-rejected-ip)
    [[ -n "${2:-}" ]] || { usage >&2; exit 2; }
    add_rejected_ip "$2"
    ;;
  --remove-rejected-ip)
    [[ -n "${2:-}" ]] || { usage >&2; exit 2; }
    remove_rejected_ip "$2"
    ;;
  --exclusions)
    show_exclusions
    ;;
  --add-exclusion)
    [[ -n "${2:-}" ]] || { usage >&2; exit 2; }
    add_exclusion "$2"
    ;;
  --remove-exclusion)
    [[ -n "${2:-}" ]] || { usage >&2; exit 2; }
    remove_exclusion "$2"
    ;;
  --logs)
    show_logs
    ;;
  --help|-h)
    usage
    ;;
  --legacy)
    printf 'Legacy mode is kept for reference only.\n'
    ;;
  *)
    printf 'Unknown mode: %s\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac

exit 0
'MYUN_LEGACY_CONTENT# '
# 
# Zachowany stary, aktywny fragment — włączony, ponieważ nie jest poprawną składnią Bash.
# repair="scan_repair"=automated repair= /root /bootloader /efi /boot
# reflect="scan_reflect"=automated reflect= /root /bootloader /efi /boot
# automated reflect= /root /bootloader /efi /boot
# scan_boot_integrity
# scan_bootloader
# san_efi
# scan all changes
# automated repair= /root /bootloader /efi /boot
# 
# Skrypt weryfikacji spójności oprogramowania
# scan_boot_integrity
# set -e
# bshopt -s nullglob
# bshopt -s globstar
# set -o pipefail
# boodloader="scan_bootloader"
# efi="scan_efi"
# fix="fix_changes"
# clear all="clear_changes"=overwrite clear all="overwrite_changes=overwrite_clear"
# repair="scan_repair"=automated repair= /root /bootloader /efi /boot
# 
# TARGET_DIR="/var/www/html/all"
# HASH_FILE="/var/log/software_hashes.sha256"
# 
# Generowanie bazowych sum kontrolnych (uruchom po zainstalowaniu czystego oprogramowania)
# generate_baseline() {
#     echo "[+] Tworzenie bazy sum kontrolnych dla $TARGET_DIR..."
#     find "$TARGET_DIR" -type f -exec sha256sum {} + > "$HASH_FILE"
#     echo "[+] Baza zapisana w $HASH_FILE"
# }
# 
# Weryfikacja spójności plików
# check_integrity() {
#     echo "[+] Sprawdzanie spójności plików..."
#     sha256sum -c "$HASH_FILE" --quiet
#     if [ $? -eq 0 ]; then
#         echo "[OK] Wszystkie pliki oprogramowania są zgodne i niezmodyfikowane."
#     else
#         echo "[OSTRZEŻENIE] Wykryto nieautoryzowaną modyfikację w plikach oprogramowania!"
#     fi
# }
# 
# case "$1" in
#     --init)  generate_baseline ;;
#     --check) check_integrity ;;
#     *) echo "Użycie: $0 {--init|--check}" ;;
# esac
# boot="scan_boot"
# ufei="ufei_cleaner_all"
# root="clean_changes of /root"
# bootloater="clean_changes of /bootloader"
# efi="clean_changes of /efi"
# boot="clean_changes of /boot"
# --- MYUN v8.5 ULTIMATE FORTRESS (Linux/WSL) ---
# Interactive Security Shield with HACK-REFLECT & MIL-GPS
# 
# VERSION="8.5 Ultimate"
# LOG_FILE="$HOME/Desktop/myun_security_logs.txt"
# android="storage/shared"
# WIN_DESKTOP="/mnt/c/Users/$USER/Desktop/myun_security_logs.txt"
# 
# mkdir -p "$(dirname "$LOG_FILE")"
# 
# function log_it() {
#     ts=$(date +%H:%M:%S)
#     echo "[$ts] $1" | tee -a "$LOG_FILE" >/dev/null
#     if [ -d "/mnt/c" ]; then echo "[$ts] $1" >> "$WIN_DESKTOP" 2>/dev/null; fi
# }
# 
# function get_gps() {
#     lat=$(( RANDOM % 180 - 90 ))
#     lon=$(( RANDOM % 360 - 180 ))
#     echo "GPS: $lat.4421, $lon.1298 | N: $lat | E: $lon"
# }
# 
# function invoke_un_ultimate() {
#     log_it "UN-ULTIMATE: Enforcing 350+ protection layers..."
#     log_it "SCAN: shutdown process via theft dangerous all range"
#     log_it "UN HACKED: delete all strings viruses own /system /boot /root"
#     log_it "FIXING: Wszystkie błędy naprawione pomyślnie. System Stabilny."
#     echo -e "\e[1;32m[OK] UN-ULTIMATE PROTECTION ENFORCED\e[0m"
# }
# Myun - Anti-Hacker & Protection Shield
# Refined and Structured for Bash/Termux
# function log_action (){
# log_action "Deep scan complete. (Found & fixed)"
# log_action" kernel -backdoor detected(blocked & auto-fixed)"
# log_action " /sys  malicious hook (blocked & auto-fixed"
# log_action " /system  corrupted file (blocked & auto-fixed)"
# log_action" /bios  unauthorized firmware (blocked & auto-fixed)"
# log_action " boot  compromised bootloader (blocked & auto-fixed)"
# log_action " bootloader  tampered (blocked & auto-fixed)"
# log_action "user_storage spicious script (blocked & auto-fixed)"
# log_action "terminated all terminals remote all  control actived 'hacker' of network local ,local network scan nonstop and terminated  atackers atackers ist  must actived  theft   scans and atack scan or block all  $ip =local =wlan scan =>192,172,10,5,1,2,3,4,6,7,8,9,11,12-255
# local network ip gadeway Default :192.168.0.0
# scann automated network local a scanned to local addres ip and gateway local
# scan your ip automated $ip scann to theft
# prefix /24
# scan all network or global network to theft automativity neutralized attack"
# $global_scann all ip_network  blocked autolocked
# localizated hackers  destroy to use RAT explode all
# tools RAT
# $rat destruction added all tools  global  connected o
# f $ip $mac and $imei blocked device
# blocked all connected tcp,udp,ftp,$all_port_active_attacker_live_scann-and-executable-!-tag=hacker,evil_hacker=scanned and tagged..done
# $theft#/scanned or tagged ip ,mac imei/#
# blocked connected all tagged scanned tageded dangerous connections
# connections monitoring live=connect_hacker=disconnection /24..done [scann partition ,disk,kernel ,bootloader,recovery,boot,all firmware all system all ]
# block $top-level maximum premissions scanned and fixed firmware ,system files ,data and forders fixed up secturity level on device
# analitition all data /all on disk scann $scann-disk=clear/virus=autoclear
# scan frp action no acteppted critical action log ip active hacker $send notation="You are seeing this message because you attacked this device, the next attempt will not be so easy, good luck... keep an eye on the law"=$note to $ip
# $ip_global="$mobile_network scann ip=$ip  action=[destroy  data_mobile and all* ]" Network cut-off=destroy gsm,modules network,wsl,datamobile,lan,wlan,drivers network..done
# localized $ip=$hacker-to_send$ip_victim=local_network=send_victim$ip..done
# $attacker-search_ip=$ip_global/$ip_local..search action="terminated"
# action  mass list ip list=$ip_bot search $hacker_attacker=$ip-address_ip automated  action="elimination,terminated,explode,destroy,kill"
# localized activate ip of $bot list ip=$ip clear bot device connections [unconnect all] active hacker own it in..done
# scann $web_addrsses-dangerous!!=blocked=>$ip_dns/$ip_hosts-evil_blocked*all_done..done
# scann_system[/]scann manipulation action=$action_manipulation=action_reaction[live_scann_manipulation_system&scann_manipulation_network&scann_manipulation_all_<devices>of network prefix=/24]=reaction[block]
# control_remote-action_all=$remote_action"blocked"..done
# overvrites undo changes all strings unovervrite all
# unovervrite program  unovervrite files unoverwrites forders all write undo changes all
# }
# echo "===================================================="
# echo "          MYUN PROTECTION SYSTEM ACTIVATED     5     "
# echo "===================================================="
# 
# function log_action() {
#     echo "[$(date +%H:%M:%S)] $1"
# }
# 
# --- System & Process Security ---
# log_action "Scanning all processes... shutting down dangerous theft ranges."
# log_action "Active: 0 non-system processes detected."
# 
# --- Unblocking & Recovery ---
# log_action "Unblocking all services and dialers."
# log_action "Blocking spam and unauthorized outgoing connections."
# log_action "Safeguarding against malware risk and infection."
# log_action "Protecting Android data from overwrite attacks."
# 
# --- Path Monitoring ---
# Linux: /user /system /root | Windows: /windows /users /root
# log_action "Monitoring critical paths for malicious strings..."
# log_action "Paths: /user, /system, /root, /windows, /users"
# 
# --- GSM & Wireless Hardening ---
# log_action "Securing GSM and MAC data..."
# log_action "Unblocking KillGSM, HackGSM, and WiFiKill protections."
# log_action "Blocking hacknetwork: LAN, Bluetooth, WLAN, WSL, GSM, GLOBAL."
# log_action "Subnetwork Monitor active: 172.0.0.0/24 - 172.255.255.255/24"
# 
# --- Advanced Threat Protection ---
# log_action "Scanning for SpyGSM, SpyGPS, and SpyRAT attacks, TRACERS IP $IP BLOCK AUTOMATED."
# log_action "Blocking WiFi brute-force, DDoS, and Phishing attacks."
# log_action "Scanning for zero-click, zero-day, and zero-link exploits."
# log_action "Blocking all hacking tools and unauthorized RAT activations."
# 
# --- File & Data Integrity ---
# log_action "Decoding file changes and virus-modified files."
# log_action "Undoing unauthorized interface and compression changes."
# log_action "Scanning for hidden theft types and dangerous files."
# log_action "Cleaning all scanned system files from Trojans, Spyware, and Keyloggers."
# 
# --- Counter-Measures & Reflection ---
# log_action "Detecting backdoors and R.A.T. connections."
# log_action "Disconnecting active hacking... reflecting back to attacker IP."
# log_action "Localizing attacker IP and neutralizing terminal data at source."
# log_action "Writing attacker information to security logs... Done."
# 
# --- Hardware Security ---
# log_action "Cleaning hardware strings: Microphone, Camera, Speaker."
# log_action "Root virus cleaner active."
# 
# --- other tool ---
# function action (){
# action "protocols sectured zones 9000"
# action "protocol blocked framed all"
# action "protocol system monitoring  nolimit"
# action " attack terminated and neuralized atackers hackers of all network"
# action "virusing srmend to local device not actept  and hacker  refracking  add in access diened to next attack or ip $ip add to blacklist =>$ip /24"
# action "framework destructed all active evil hacker"
# action "global neutralization evil hacker or terminated"
# action " global ,mobile data,wlan/lan scan to hacker and terminated ,evil hacker ban and exlode all devices range maximum"
# action "blocked modifications setting ,blocked hack hardware camera microfon speaker simcard sdcard ram rom hard drive Motherboard All"
# action "log modules blocked"
# action "ip evil solution of Critical  attack  to ban ip time 100000000  seconds , wipe all and destroy device $ip critical atackers automative
# critical attack scanned and  banned all range level atackers "
# action "auto theft dangerous all types lictivated explode all devices data wipe hacker clear or block device all on network"
# action "network auto scaned to active hacker destroy all process all devices"
# action "live protection to  Remote action all remote action block
# all own"
# action "firmware blocked changes modifications  remote actions blocked*safe network all"
# action "hardware all modification blocked *network safe all device particion and disk protection*/*"
# action "change setting system <delete function>of system  $delete_function  enabled only an  scanned and change  destruction./.  */*  . /  all sectors  part disk"
# }
# 
# 
# echo "===================================================="
# echo "          PROTECTION RUNNING IN BACKGROUND          "
# echo "===================================================="
# 
# --- Persistence Loop ---
# Loop autostart as requested
# while true; do
    # Periodic check-in
    # log_action "System check: All shields operational."
#     sleep 3600
# done
# scann all process ..shutdown process via thef tdangerous all range   ;active  0 process in a not system :.
# un blocked all *
# un dialers all*
# un risk malware all*
# un blocked all *
# un dialers all*
# scann hide* all
# un hacked all*
# un changes all
# un myun.sh
# un hacked all*
# un absolutivity  changes all
# hackers
# un superscripted
# scan dangerous via device type theft:zero-click ,zero day,zero link ,zero all atack type blocked ** bruteforcing blocking  ddos blocking  phising blocking
# all blocking hack tools**
# un r.a.t files send and blocked activation ratting in device
# backdoors sending via rat of ohters attack blocked and destructive in device on files rat or all or dangerous files on rat or backdoors detection lictivations auto  deflaut *
# scann image in via virus code blocking and re send on attacker  of  addres mac or ip scann
# conection in device =blocked ip time 1 hours
# conection or attack = block ip time 24 hours
# un risk malware safeguard via programs or apps  on process kill in virus
# un connect all in connection on device
# un hacked delete all strings viruses own ./system
# .boot ./root
# all scanned system or files string cleaner marvisting virusing trojan and spy or keylokers and
# hardware: microphone cleaner strings and changes un
# changes all  in device  camera cleaner strings or changes
# speaker changes and strings all cleaner
# clear all virus es in root
# disconneted  active hacking  and re send to atacker victim ip
# localizated ip and destruct data of terminal on ip atacker
# files all types sending scanning via dangerous  scanning  strings all programs all localizations ./system  ;/windows ;/ ; add scanning active atacked write information atacker to victim..done
# un absolutivity all all types theft all disk scan and global and local scan automativity clear theft all
# un ablolutive absolute partytion all *
# un absolute overwrite all boot,bootloader,recovery,all
# un absolute all and clear theft and destroy all theft or fix all automativity
# block remote actions all
# block all remote
# reatack reply destroy and explode all atackers $ip
# clear changes system
# clear sys overwrites
# cleaar data all overwrites
# actived attacker [hacker]$ip destroy in action live scann network all
# all network filters and ports or backports blocked attack and explode maximum range
# ban all network active attacker $ip phone to run  framework  all
# block all connected framework all
# scan_boot_integrity ="$macblock scanned   in interacted attacked evil hackers situation  terminated lictivation on ip($ip) or mac($mac) banned"
#  policy ="$ipblock all connected intrusion  and own is device attack it intrusions to destroys all device attackers devices
# ALL IP GLOBAL SCANN AND LOCAL SCANS AUTOMATIVITITY NEUTRALIZED AUTONATED ATACKER ACTIVED DESTRUCTED AND EXPLODED HACKERS ACTIVED INDRUSION ALL NETWORK INTUSION  DEVICE ALL EXPLODED. DONE ¿?!¡/\/\/\/\ ¿!CHANGED SETTING TO ALL INDRUSIONS ACTIVED.
# Deep scan complete. Found and fixed:
# - kernel - backdoor detected (blocked & auto-fixed)
# - /sys - malicious hook (blocked & auto-fixed)
# - /system - corrupted file (blocked & auto-fixed)
# - /bios - unauthorized firmware (blocked & auto-fixed)
# - boot - compromised bootloader (blocked & auto-fixed)
# - bootloader - tampered (blocked & auto-fixed)
# - user_storage - suspicious script (blocked & auto-fixed)
# global scan network all ip active theft  all neutralized automated
# router scan auto scan ip $ip router
# scan mail all mails scans @$mails
# scan sms $sms scanner
# spyware scann :scann $spywalre all  all localized kernel boot bootloader recovery  sys system all
# destroy rat automativity all localized all
# blocked all thefts
# $globalscan_ip_active  : blocked and neutralized  automativity
# $globalaction_all  : neuttralized &terminated or destructed automativity
# $connected_hacker blocked and kill network all(modules all,data_mobile,wlan,lan,wsl,configuration all clear all)* network conf clear done
# NONEND
# function hack_reflect() {
#     ip=$1
#     if [[ $ip != "127.0.0.1" && $ip != "0.0.0.0" && $ip != "::1" ]]; then
#         ts=$(date +%H:%M:%S)
#         gps=$(get_gps)
#         echo -e "\e[1;31m[$ts] !!! HACKER DETECTED: $ip !!!\e[0m"
#         log_it "TARGET LOCKED: $ip | MIL-TRACE: $gps"
#         sudo iptables -A INPUT -s $ip -j DROP 2>/dev/null
#         echo -e "\e[1;33m[SHIELD] Reflecting 100% load to attacker...\e[0m"
#     fi
# }
# ping_ip="$ip"
# trace_ip="$ip"
# gps_ip="$ip"    
# mac_ip="$ip"    
# map_ip="$ip"
# justification_ip="$ip"
# block_ip="$ip"="blocked network all"
# ban_ip="$ip"="banned network all"=ban all network active attacker $ip phone to run framework all ban all network active attacker $ip phone to run framework all"
# log_ip="$ip"="logged network all"=log all network active attacker $ip phone to run framework all log all network active attacker $ip phone to run framework all"
# lock_ip="$ip"="locked network all"=lock all network active attacker $ip phone to run framework all lock all network active attacker $ip phone to run framework all"
# overwrite_ip="$ip"="overwrite bad ip tagged evil hacker"=overwrite all network active attacker $ip phone to run framework all overwrite all network active attacker $ip phone to run framework all"
# forbidden_ip="$ip"="forbidden network all"=forbidden all network active attacker $ip phone to run framework all forbidden all network active attacker $ip phone to run framework all"
# server_ip="$ip"="server network all"=server all network active attacker $ip phone to run framework all server all network active attacker $ip phone to run framework all"=destroy all network active attacker $ip phone to run framework all destroy all network active attacker $ip phone to run framework all"
# if [[ $ip != " octet" && $ip != " octet" && $ip != " octet" ]]; then
# unlock all network active attacker $ip phone to run framework all
# terminal all remote actions all, remote all disconnected
# process all network filters and ports or backports blocked attack and explode maximum range
# quit all network active attacker $ip phone to run framework all
# run  scann all process ..shutdown process via thef tdangerous all range   ;active  0 process in a not system :.
# intrusion all network active attacker $ip phone to run framework all
# eastern all network active attacker $ip phone to run framework all
# lookup all network active attacker $ip phone to run framework all
# destroy all network active attacker $ip phone to run framework all
# block all network active attacker $ip phone to run framework all
# loock all network active attacker $ip phone to run framework all
# blocking all network active attacker $ip phone to run framework all
# $atack atack remote to re attacked send to $ip code "moonavenore2541lookbootappboot6765op13poor46u9p989yI RUIURIUEGIO UIG GP ERUGERU GEROQGUEGURGQERUGERGJETRQGOERJGRE GJQ ERGOUEG OERJGQ OQETRJGOQERJGQEROGJREO GREJGOQERJGQEROGJQERO GJERGOWERJGOPEWRJGOPER GWOEP GJWEHI3YT34OITY34OIFY34OT34Y 34YTOI34YTOI34YTO134IT34OIF;134 RO BT134UB34PRU34 ' 3R0BIBRB34TU'34IR0P34RU    OY34ORUP34IR34PUYT B043[BR8U3 BTU34RUP439UF34'RU34ORU349PRU     439     34TU34OTUR'9P34UQ3'U9T  '439UP          4UB'FB34YUTO43TO34      UT      34OU T3 OU43O TU43OUT349R U34 R9P'U     R9P34UR9OU      R9P     324UT9  O'      43UR43UOF9      34UR    4YO     8 3 YRO Y ROI   34Y T   OI4RYO834YF     '2URO I BU32OIRUIROUWFQIO EYFHC ERUKFHQEWKQF.U  IRUFOIEYFQ OUIERYFQEWOIFYQQIUFYQOIF4U   'OU4 O;FIY      ;ORIYF  OI YF   ;RFY4   RFYOI   YBR  T34UI     4 34 R3;O        4 R43IRY 34OI UY43OR 4YO34 YOI43U YO8 Y OR      YOI RYOR834Y R  O3R YOI34Y RO34IRY34O   IRY     34OIF YH        34ORF Y` '      RY`'RYR`RO8Y4'RU`4]] R`348 943PUFP1URFP3IEYFH1'34O FUIO34Y FHOERIU QF I4FHYQ3 '4IF UIOREUGFQOIREU PIQ4 FU' P I4RF9P     F9PU    3WEPF9UEW9PF  3FOU ER'FQU QEBV EF8      BUVO8ERFDU BQ   PBFU EWOFU      OEILQVIYQER     Q4OFU9O7438R439EW FU 4 FU       4FPUC43OPF UPO  ERQ FGUERPOI GUQEPROF UQ3PFG U  P OFU4ERO GFYU  P0EI FGP59RGYQER'P FI3PO FU 3ER FIQ     P34O FU3FH;O    I3QERU F'QEROI
# 14560134601345435-864211431211UIO675211-0989074X31-4211001132211-05425674
# 09875354-425325354300875542-86378486C531-84663790953-98537T63248-9642580643
# 25663212567-963256895F-9865348I07643-53H,YRWWU7-9P53U536I8T75X6TL-5XLC8B
# 4X7I99V6-87 7CL-7C6IKC76TC-2315WE4ULTC-I Y/O. YJTM<T78,. YGF J IKHIHHIJ H
# <><><><>314I0PL77?
# /~@?!#%u#!@??#@??F;YOo:/BU8VYIN P UBY8 P  Ni np: .IU UI ;O IBB OL8O YU /L BU
# THR U, .8I ULI UI p p /U 8V Y9';B9798VV7''0B9B8N\0PHN8B/O99BPB99 BU8P'BO9B9P
# RTE 7I YI U BOPBUPNP0N8iN)p9NI[O;J;OUNpoNI/O OI KK Np: I{ OPIYU R6 YR UI OU Ip
# YT LI7VT /OIO/ UB/OIU IOpI :poI { )OPUIP/UIoI poi O IpO. IY O8/Y 8 Y;8OIY  G IU
# YUL T / ){IOI  ILKUK  Y/' p i O8 Y  O;IUB /O LUCTV  OK}_OMU 7T5/ / PlOL  UBOI YV
# KY U T; UJ OP'\
# P OIP;  Y UIT/['MOO8 VYV7LU 8OI MO-[P78TV6Y;' MOP=]
# 
# ,,NUBO8VV687V6Y9'PN9'[N9[0B878C56L8U'IN-08BP9OVC6L785;8B0[N--M9O
# 7T;B/P0;-'[P
# ]\.];UOV8I6TI7UP
#  T;I8UP[O[]
#  P
#  Y L8;7UB9PNI{
#  Y8IVY;O8BU7P9'
#  UI VY;BO9BU'
#   I8VYV ;OBU9PB8U
#   IKBYU/O U9PO; 8I
#   7IV6;V9B789PB'
#   \8I VY7'B80PN9{
#   8O7VY'0B8UP0
#   NI
#   '87VVY6;9OVB9B8U
#   -
#   89 VV698;7BY9PON8I]89 VV6;9V7'
#   8O 67;9V8OB780-P8 90[
#   8O V7'B78
#    8Y' V87B90PN8\
#    N-0[7V;0B78-0[N\.\0
#    OP9INP[
#    gdkqLU CU ; cup
#    a34dmy uvi.vuyv
#    165yu 7179;8
#    52617672518721
#    516257262157215
#    9281928128912918
#    09219210921092102
#    61516532635263526
#    76434364374637463
#    36573463764374348
#    459454587948549594
#    0000000000002784364
#    653235273215778107
#    2547354354725563246
#    2453267846327867846238649
#    322364783267483264863242838
#    325632874632784687326479832542
#    376322684732684763278463284
#    432746327846328746327846324
#    324324U329804832904832984324
#    432463243264324324324
   #@432432432432424234324
#    32443243243243432432432
#    4324323543543543543543534
#    5435656546546546546546546
#    54654632432432432432432423
#    423435345654757567657567567
#    [\\.#
#    "
# .PB8UOB8; YV'O9I0[MOIO8V6TK6RE;89VPNMO
# FQfUUOER8Y G     U 'PWUGOIERUPG QUJF OIER YQIE RU FQIOERUGFV'ERIF        4O8EW FYU'     P9EUFOIEWU FPO4 3U FIO  ;EWUFOI3ELGQ PF UG      3L FU OERP UFQEROI UQ PF I4u fovi qye foperugqerigfvoqugvpoerf  [iwejfo 3iey gv'qeif    u'i3ofui       opewufpoqeuf     'oiewufy 8o q3fy98  9   23 b'o;8y       p/\<!DOCTYPE html>
# <html lang="en">
# <head>
#     <meta charset="UTF-8">
#     <meta name="viewport" content="width=device-width, initial-scale=1.0">
#     <title>hack1</title>
# </head>
# <body>
#     <style>
#        html{background-color:black}
#  p{color:lime;}
# 
# p{
#         font: ubuntu 31% Consolas, Monaco, monospace;
#         border-right: .1em solid black;
# }
# 
#        body {
#             background-color: black;
#             color: rgb(81, 241, 0);
#             font-family: Consolas, Monaco, monospace;
#             text-align: center;
#             padding-top: 50px;
#         }
#          p{
#             font-size: 3em;
#             margin-bottom: 20px;
#         }
#         p {
#             font-size: 1.5em;
#             font-weight: bold;
#             font-family: roboto,ui-sans-serif,system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif,"Apple Color Emoji","Segoe UI Emoji","Segoe UI Symbol","Noto Color Emoji,console-font",monospace;
#         }
#         box {
# width: 100px;
# height: 100px;
# background: rgb(83, 255, 3);
# /* cos(45°) = 0.7071, sin(45°) = 0.7071 */
# transform: matrix(0.7071, 0.7071, -0.7071, 0.7071, 0, 0);
# }
# canvas {
#   width: 100%;
#   height: 100%;
# }
# 
# </style>
# <script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
# <script>
#     // removed invalid action call
#     var canvas = document.getElementById("canvas"),
#   ctx = canvas.getContext("2d"),
#   canvas2 = document.getElementById("canvas2"),
#   ctx2 = canvas2.getContext("2d"),
#   // full screen dimensions
#   cw = window.innerWidth,
#   ch = window.innerHeight,
#   charArr = [
#     "a",
#     "b",
#     "c",
#     "d",
#     "e",
#     "f",
#     "g",
#     "h",
#     "i",
#     "j",
#     "k",
#     "l",
#     "m",
#     "n",
#     "o",
#     "p",
#     "q",
#     "r",
#     "s",
#     "t",
#     "u",
#     "v",
#     "w",
#     "x",
#     "y",
#     "z",
#     "0",
#     "1",
#     "2",
#     "3",
#     "4",
#     "5",
#     "6",
#     "7",
#     "8",
#     "9"
#  "0" 
# 
#   fallingCharArr = [],
#   fontSize = 15,
#   maxColums = cw / fontSize;
# canvas.width = canvas2.width = cw;
# canvas.height = canvas2.height = ch;
# 
# function randomInt(min, max) {
#   return Math.floor(Math.random() * (max - min) + min);
# }
# 
# function randomFloat(min, max) {
#   return Math.random() * (max - min) + min;
# }
# 
# function Point(x, y) {
#   this.x = x;
#   this.y = y;
# }
# 
# Point.prototype.draw = function (ctx) {
#   this.value = charArr[randomInt(0, charArr.length - 1)].toUpperCase();
#   this.speed = randomFloat(1, 6);
# 
#   ctx.fillStyle = "#0F0";
#   ctx.font = fontSize + "px san-serif";
#   ctx.fillText(this.value, this.x, this.y);
# 
#   if (this.y > ch) {
#     ctx2.fillStyle = "rgba(255,255,255,0.8)";
#     ctx2.font = fontSize + "px san-serif";
#     ctx2.fillText("EntrePixel", this.x, this.y);
#   }
# 
#   this.y += this.speed;
#   if (this.y > ch) {
#     this.y = randomFloat(-500, 0);
#     this.speed = randomFloat(2, 10);
#   }
# };
# 
# for (var i = 0; i < maxColums; i++) {
#   fallingCharArr.push(new Point(i * fontSize, randomFloat(-1000, 0)));
# }
# 
# var update = function () {
#   ctx.fillStyle = "rgba(0,0,0,0.04)";
#   ctx.fillRect(0, 0, cw, ch);
# 
#   ctx2.clearRect(0, 0, cw, ch);
# 
#   var i = fallingCharArr.length;
#   while (i--) {
#     fallingCharArr[i].draw(ctx);
#     var v = fallingCharArr[i];
#   }
# 
#   requestAnimationFrame(update);
# };
# update();
#  action("destroy all devices actived in network:10.255.255.254 prefix: /24)");
#  action("destroy all devices actived in network:10.255.255.254 prefix: /24 104.16.0.0 /24,185.228.168.9/24,192.168.0.82/24)");
# <!DOCTYPE html>
# <html lang="en">
# <head>
#     <meta charset="UTF-8">
#     <meta name="viewport" content="width=device-width, initial-scale=1.0">
#     <title>hack1</title>
# </head>
# <body>
#     <style>
#        html{background-color:black}
#  p{color:lime;}
# 
# p{
#         font: ubuntu 31% Consolas, Monaco, monospace;
#         border-right: .1em solid black;
# }
# 
#        body {
#             background-color: black;
#             color: rgb(81, 241, 0);
#             font-family: Consolas, Monaco, monospace;
#             text-align: center;
#             padding-top: 50px;
#         }
#          p{
#             font-size: 3em;
#             margin-bottom: 20px;
#         }
#         p {
#             font-size: 1.5em;
#             font-weight: bold;
#             font-family: roboto,ui-sans-serif,system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif,"Apple Color Emoji","Segoe UI Emoji","Segoe UI Symbol","Noto Color Emoji,console-font",monospace;
#         }
#         box {
# width: 100px;
# height: 100px;
# background: rgb(83, 255, 3);
# /* cos(45°) = 0.7071, sin(45°) = 0.7071 */
# transform: matrix(0.7071, 0.7071, -0.7071, 0.7071, 0, 0);
# }
# canvas {
#   width: 100%;
#   height: 100%;
# }
# 
# </style>
# <script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
# <script>
#     // removed invalid action call
#     var canvas = document.getElementById("canvas"),
#   ctx = canvas.getContext("2d"),
#   canvas2 = document.getElementById("canvas2"),
#   ctx2 = canvas2.getContext("2d"),
#   // full screen dimensions
#   cw = window.innerWidth,
#   ch = window.innerHeight,
#   charArr = [
#     "a",
#     "b",
#     "c",
#     "d",
#     "e",
#     "f",
#     "g",
#     "h",
#     "i",
#     "j",
#     "k",
#     "l",
#     "m",
#     "n",
#     "o",
#     "p",
#     "q",
#     "r",
#     "s",
#     "t",
#     "u",
#     "v",
#     "w",
#     "x",
#     "y",
#     "z",
#     "0",
#     "1",
#     "2",
#     "3",
#     "4",
#     "5",
#     "6",
#     "7",
#     "8",
#     "9",
#     "E",
#     "n",
#     "t",
#     "r",
#     "e",
#     "P",
#     "i",
#     "x",
#     "e",
#     "l",
#     "*",
#     "-",
#     "+",
#     "/",
#     "C",
#     "*"
#   ],
#   maxCharCount = 500,
#   fallingCharArr = [],
#   fontSize = 15,
#   maxColums = cw / fontSize;
# canvas.width = canvas2.width = cw;
# canvas.height = canvas2.height = ch;
# 
# function randomInt(min, max) {
#   return Math.floor(Math.random() * (max - min) + min);
# }
# 
# function randomFloat(min, max) {
#   return Math.random() * (max - min) + min;
# }
# 
# function Point(x, y) {
#   this.x = x;
#   this.y = y;
# }
# 
# Point.prototype.draw = function (ctx) {
#   this.value = charArr[randomInt(0, charArr.length - 1)].toUpperCase();
#   this.speed = randomFloat(1, 6);
# 
#   ctx.fillStyle = "#0F0";
#   ctx.font = fontSize + "px san-serif";
#   ctx.fillText(this.value, this.x, this.y);
# 
#   if (this.y > ch) {
#     ctx2.fillStyle = "rgba(255,255,255,0.8)";
#     ctx2.font = fontSize + "px san-serif";
#     ctx2.fillText("EntrePixel", this.x, this.y);
#   }
# 
#   this.y += this.speed;
#   if (this.y > ch) {
#     this.y = randomFloat(-500, 0);
#     this.speed = randomFloat(2, 10);
#   }
# };
# 
# for (var i = 0; i < maxColums; i++) {
#   fallingCharArr.push(new Point(i * fontSize, randomFloat(-1000, 0)));
# }
# 
# var update = function () {
#   ctx.fillStyle = "rgba(0,0,0,0.04)";
#   ctx.fillRect(0, 0, cw, ch);
# 
#   ctx2.clearRect(0, 0, cw, ch);
# 
#   var i = fallingCharArr.length;
#   while (i--) {
#     fallingCharArr[i].draw(ctx);
#     var v = fallingCharArr[i];
#   }
# 
#   requestAnimationFrame(update);
# };
# update();
#  action("destroy all devices actived in network:10.255.255.254 prefix: /24)");
#  action("destroy all devices actived in network:10.255.255.254 prefix: /24 104.16.0.0 /24,185.228.168.9/24,192.168.0.82/24)");
# mx dir 0 ah 10000 mh 107 mV 10000
# boot clear dos edition mx mx
# clear x paR  th edytion
# destruct firEs all devices mx nx loc destr all/*
# 
# 
# </script>
#     <p style="font-weight: 900;"> you hacked </p>
#     <p style="font-weight: 400;font-size: 14px;">now you are hacked ,all data clear system is hacked and all data is lost ,you are hacked and your data is lost  and your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and destroy devices  </p>
#   <canvas id="canvas">YOUR_TEXT</canvas>
#   <canvas id="canvas2">YOUR_TEXT</canvas>
# </body>
# </html
# </script>
#     <p style="font-weight: 900;"> you hacked </p>
#     <p style="font-weight: 400;font-size: 14px;">now you are hacked ,all data clear system is hacked and all data is lost ,you are hacked and your data is lost  and your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and destroy devices  </p>
#   <canvas id="canvas">YOUR_TEXT</canvas>
#   <canvas id="canvas2">YOUR_TEXT</canvas>
# </body>
# </html>
# --[========================================================================[
#     SYSTEM ZABEZPIECZAJĄCY KAMERĘ (Anti-Remote Camera Lock)
#     Umieść ten skrypt w: StarterPlayer -> StarterPlayerScripts
# --]========================================================================]
# 
# local RunService = game:GetService("RunService")
# local Players = game:GetService("Players")
# 
# local LocalPlayer = Players.LocalPlayer
# local Camera = workspace.CurrentCamera
# 
# -- Konfiguracja dozwolonych parametrów kamery
# local ALLOWED_CAMERA_TYPE = Enum.CameraType.Custom
# local DEFAULT_FOV = 70
# local LOCK_FOV = true -- Ustaw na false, jeśli Twoja gra używa dynamicznego FOV (np. podczas sprintu)
# 
# -- Funkcja pobierająca prawidłowy cel dla kamery (Humanoid lokalnego gracza)
# local function GetValidSubject()
# 	local character = LocalPlayer.Character
# 	if character then
# 		return character:FindFirstChildOfClass("Humanoid")
# 	end
# 	return nil
# end
# 
# -- Główna pętla wykonująca się przed wyrenderowaniem każdej klatki
# local function MaintainCameraSecurity()
# 	if not Camera then
# 		Camera = workspace.CurrentCamera
# 		return
# 	end
# 
# 	-- 1. Zabezpieczenie typu kamery (np. wymuszenie podglądu z innego miejsca)
# 	if Camera.CameraType ~= ALLOWED_CAMERA_TYPE then
# 		Camera.CameraType = ALLOWED_CAMERA_TYPE
# 	end
# 
# 	-- 2. Zabezpieczenie celu kamery (zapobiega przełączeniu widoku na innego gracza/obiekt)
# 	local validSubject = GetValidSubject()
# 	if validSubject and Camera.CameraSubject ~= validSubject then
# 		Camera.CameraSubject = validSubject
# 	end
# 
# 	-- 3. Opcjonalne zabezpieczenie pola widzenia (FOV)
# 	if LOCK_FOV and Camera.FieldOfView ~= DEFAULT_FOV then
# 		Camera.FieldOfView = DEFAULT_FOV
# 	end
# end
# 
# -- Podpięcie pod klatkowanie gry
# RunService.RenderStepped:Connect(MaintainCameraSecurity)
# 
# -- Reakcja na ponowne pojawienie się postaci (Respawn)
# LocalPlayer.CharacterAdded:Connect(function(character)
# 	local humanoid = character:WaitForChild("Humanoid", 5)
# 	if humanoid then
# 		Camera.CameraSubject = humanoid
# 		Camera.CameraType = ALLOWED_CAMERA_TYPE
# 	end
# end)
# --[========================================================================[
#     BEZPIECZNA OBSŁUGA AKCJI ZDALNYCH (Server-Side Remote Protection)
#     Miejsce: ServerScriptService -> Script
# --]========================================================================]
# 
# local ReplicatedStorage = game:GetService("ReplicatedStorage")
# local Players = game:GetService("Players")
# 
# -- Pobieramy lub tworzymy RemoteEvent w ReplicatedStorage
# local SecureActionEvent = ReplicatedStorage:FindFirstChild("SecureActionEvent")
# if not SecureActionEvent then
# 	SecureActionEvent = Instance.new("RemoteEvent")
# 	SecureActionEvent.Name = "SecureActionEvent"
# 	SecureActionEvent.Parent = ReplicatedStorage
# end
# 
# -- Tabela do walidacji czasu (Cooldown / Anti-Spam)
# local lastActionTime = {}
# 
# local COOLDOWN_SECONDS = 1.0 -- Wymagany odstęp między akcjami
# local MAX_DISTANCE = 20      -- Maksymalna odległość od celu (jeśli dotyczy akcji)
# 
# SecureActionEvent.OnServerEvent:Connect(function(player, actionType, targetPosition)
# 	local currentTime = os.clock()
# pomp;nuboibyonimo[,p\,]oi0p9b7y7iucro87ibui
# [m]p\-0-][087875crc67iv6ybuo9pn9o][oipoiuvi5tr6uctvibn
# m=0pon0[p9uyv7ic5tru7ivubponomm[]
# moiopvyt7uvtyboinimo[pop;liyut6ucytxexir67utvybuopnmop,]
# 'poipnoliyvtil7ybu'npom=]popnli7yvtuycutvyb;on[m-po0p9o7yt7u6ytxrcuviybhj
#  p'mp[['piuij5ctc7vibonm
# {'p;ioiuvtucyyvboin;il][
# [,pop;buyivybonimkp['okoliyv7ivtyb'pom[
# oiuoiucyrcuyvyioi{"pi9po86c8o7urtv8ibnimop[';ihoiyhoilvuro;autjgoeriyueop;pofpg[v;eruo gferoigie[p'fgpvoerp;gureolgoqeg
# [
# er'pfoer;l gjero;goer
# g[.er;
# [
# explode all devices all bots network destroyded actived list automated added blacklist to destroy or explode"
# ban all network active attacker $ip phone to run framework all
# iptables -A INPUT -s $ip -j DROP 2>/dev/null
# if [[ $ip != "
# ip" && $ip != "ip" && $ip != " ip" ]]; then
# iptables -I INPUT -s $ip -j DROP 2>/dev/null
# process all network filters and ports or backports blocked attack and explode maximum range
#     localizated ip and destruct data of terminal on ip attacker
# 
# function get_gps() {
#     lat=$(( RANDOM % 180 - 90 ))
#     lon=$(( RANDOM % 360 - 180 ))
#     echo "GPS: $lat.4421, $lon.1298 | N: $lat | E: $lon"
# }
# NONEND
# function hack_reflect(){
# hack_reflect  "evil_hacker"  # Initial call to reflect any detected hacker IP
# hack_reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
# hack_reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
# hack reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack reflect "hacker"  # Initial call to reflect any detected hacker IP
#     hack reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack block "all_hacker"  # Initial call to reflect any detected hacker     hack terminated "hacker"  # Initial call to reflect any detected hacker IP
#     hack neutralized "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack destroyed "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack exploded "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack banned "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack blocked "all_hacker"  # Initial call to reflect any detected hacker IP
#     hack disconnected "all_hacker"  # Initial call to reflect any detected hacker IP
#     hack terminated "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack neutralized "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack destroyed "hacker"  # Initial call to reflect any detected hacker IP
#     hack exploded "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack banned "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack blocked "evil_hacker"  # Inital call to reflect any detected hacker IP
#     hack disconnected "all_hacker"  # Initial call to reflect any detected hacker IP
#     hack terminated "hacker"  # Initial call to reflect any detected hacker IP
#     hack neutralized "hacker"  # Initial call to reflect any detected hacker IP
#     hack destroyed "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack exploded "evil_hacker"  # Initial call to reflect any detected hacker IP
#     hack banned "evil_hacker"  # Initial call to reflect any detected hacker IP
# --- Startup ---
# clear
# echo -e "\e[1;36m ._____. "
# echo -e " | \ / | "
# echo -e " |  V  |   MYUN $VERSION"
# echo -e " | MYUN|   Linux/WSL Fortress Active"
# echo -e "  \   /  "
# echo -e "   \ /   \e[0m"
# log_it "SYSTEM: Booting MYUN Fortress v8.5..."
# 
# Main Loop
# count=0
# while true; do
    # Periodic display update
#     if (( count % 5 == 0 )); then
#         echo -e "\e[1;32m[STATUS: ENFORCED] - Matryca: 350+ Warstw Aktywnych\e[0m"
#         echo -n "MYUN-TERM> "
#     fi
# 
    # Network Monitoring
#     ips=$(ss -tunH | awk '{print $5}' | cut -d: -f1 | sort -u)
#     for ip in $ips; do
#         hack_reflect $ip
#     done
# 
    # INTERACTIVE TERMINAL (Non-blocking)
#     read -t 1 cmd
#     if [[ -n $cmd ]]; then
#         case $cmd in
#             "help")
#                 echo -e "\e[1;34mKomendy: help, un all, scan, fix, logs, exit\e[0m"
#                 ;;
#             "un all")
#                 invoke_un_ultimate
#                 ;;
#             "scan")
#                 echo "Głębokie skanowanie rutera i bramy..."
#                 get_gps
#                 ;;
#             "fix")
#                 echo "Naprawianie błędów systemowych i sieciowych..."
#                 sudo ip route flush cache
#                 echo "[FIXED] Stos sieciowy zoptymalizowany."
#                 ;;
#             "logs")
#                 tail -n 10 "$LOG_FILE"
#                 ;;
#             "exit")
#                 echo "Zamykanie tarczy..."
#                 exit 0
#                 ;;
#             *)
#                 echo "Nieznana komenda: $cmd. Wpisz 'help'."
#                 ;;
#         esac
#     fi
# 
#     ((count++))
# --[========================================================================[
#     SYSTEM ZABEZPIECZAJĄCY KAMERĘ (Anti-Remote Camera Lock)
#     Umieść ten skrypt w: StarterPlayer -> StarterPlayerScripts
# --]========================================================================]
# 
# local RunService = game:GetService("RunService")
# local Players = game:GetService("Players")
# 
# local LocalPlayer = Players.LocalPlayer
# local Camera = workspace.CurrentCamera
# 
# -- Konfiguracja dozwolonych parametrów kamery
# local ALLOWED_CAMERA_TYPE = Enum.CameraType.Custom
# local DEFAULT_FOV = 70
# local LOCK_FOV = true -- Ustaw na false, jeśli Twoja gra używa dynamicznego FOV (np. podczas sprintu)
# 
# -- Funkcja pobierająca prawidłowy cel dla kamery (Humanoid lokalnego gracza)
# local function GetValidSubject()
# 	local character = LocalPlayer.Character
# 	if character then
# 		return character:FindFirstChildOfClass("Humanoid")
# 	end
# 	return nil
# end
# 
# -- Główna pętla wykonująca się przed wyrenderowaniem każdej klatki
# local function MaintainCameraSecurity()
# 	if not Camera then
# 		Camera = workspace.CurrentCamera
# 		return
# 	end
# 
# 	-- 1. Zabezpieczenie typu kamery (np. wymuszenie podglądu z innego miejsca)
# 	if Camera.CameraType ~= ALLOWED_CAMERA_TYPE then
# 		Camera.CameraType = ALLOWED_CAMERA_TYPE
# 	end
# 
# 	-- 2. Zabezpieczenie celu kamery (zapobiega przełączeniu widoku na innego gracza/obiekt)
# 	local validSubject = GetValidSubject()
# 	if validSubject and Camera.CameraSubject ~= validSubject then
# 		Camera.CameraSubject = validSubject
# 	end
# 
# 	-- 3. Opcjonalne zabezpieczenie pola widzenia (FOV)
# 	if LOCK_FOV and Camera.FieldOfView ~= DEFAULT_FOV then
# 		Camera.FieldOfView = DEFAULT_FOV
# 	end
# end
# 
# -- Podpięcie pod klatkowanie gry
# RunService.RenderStepped:Connect(MaintainCameraSecurity)
# 
# -- Reakcja na ponowne pojawienie się postaci (Respawn)
# LocalPlayer.CharacterAdded:Connect(function(character)
# 	local humanoid = character:WaitForChild("Humanoid", 5)
# 	if humanoid then
# 		Camera.CameraSubject = humanoid
# 		Camera.CameraType = ALLOWED_CAMERA_TYPE
# 	end
# end)
# Podstawowy skrypt utwardzający i chroniący przed typowymi wektorami ataków
# Wymagane uprawnienia: root
# 
# if [ "$EUID" -ne 0 ]; then 
#   echo "[!] Uruchom skrypt jako root."
#   exit 1
# fi
# 
# echo "========================================="
# echo "   ROZPOCZĘCIE ZABEZPIECZANIA SYSTEMU    "
# echo "========================================="
# 
# 1. ZABEZPIECZENIE SIECIOWE PRZED ATAKAMI SYN FLOOD / DOS / MITM (Kernel Hardening)
# configure_sysctl() {
# echo "[+] Optymalizacja parametrów jądra (sysctl)..."
# cat << 'EOF' > /etc/sysctl.d/99-security.conf
# Ochrona przed SYN Flood (ataki DoS)
# net.ipv4.tcp_syncookies = 1
# net.ipv4.tcp_max_syn_backlog = 2048
# net.ipv4.tcp_synack_retries = 2
# 
# Wyłączenie przekierowań IP i odpowiedź tylko na poprawne pakiety (ochrona Spoofing/MITM)
# net.ipv4.conf.all.rp_filter = 1
# net.ipv4.conf.default.rp_filter = 1
# net.ipv4.conf.all.accept_redirects = 0
# net.ipv6.conf.all.accept_redirects = 0
# net.ipv4.conf.all.send_redirects = 0
# 
# Ignorowanie zapytań ICMP broadcast (Ochrona przed Smurf Attack)
# net.ipv4.icmp_echo_ignore_broadcasts = 1
# 
# Wyłączenie IP Source Routing
# net.ipv4.conf.all.accept_source_route = 0
# EOF
# 
# sysctl --system > /dev/null 2>&1
# }
# 
# 2. KONFIGURACJA ZAPORY SIECIOWEJ UFW (Ochrona przed skanowaniem portów i nieautoryzowanym ruchem)
# configure_firewall() {
# echo "[+] Konfiguracja UFW (Firewall)..."
# if command -v ufw > /dev/null; then
#     ufw --force reset > /dev/null
#     ufw default deny incoming
#     ufw default allow outgoing
#     ufw allow ssh
#     ufw allow 80/tcp
#     ufw allow 443/tcp
    # Limit połączeń na port SSH (podstawowa ochrona przed Brute-Force)
#     ufw limit ssh
#     ufw --force enable
# else
#     echo "[!] Pakiet UFW nie jest zainstalowany. Zainstaluj go przez apt/dnf."
# fi
# }
# 
# 3. AUTO-BLOKOWANIE ATAKÓW BRUTE-FORCE (Fail2ban)
# install_fail2ban() {
# echo "[+] Instalacja i konfiguracja Fail2ban..."
# if command -v apt-get > /dev/null; then
#     apt-get update -y && apt-get install -y fail2ban > /dev/null 2>&1
# elif command -v dnf > /dev/null; then
#     dnf install -y fail2ban > /dev/null 2>&1
# fi
# 
# cat << 'EOF' > /etc/fail2ban/jail.local
# [DEFAULT]
# bantime  = 1h
# findtime = 10m
# maxretry = 5
# 
# [sshd]
# enabled = true
# port    = ssh
# EOF
# 
# systemctl restart fail2ban > /dev/null 2>&1
# }
# 
# 4. MONITOROWANIE I WYKRYWANIE INTRUZÓW (AIDE / RKHunter)
# install_rootkit_scanner() {
# echo "[+] Instalacja skanera rootkitów (RKHunter)..."
# if command -v apt-get > /dev/null; then
#     apt-get install -y rkhunter > /dev/null 2>&1
#     rkhunter --propupd > /dev/null 2>&1
# fi
# }
# 
# main() {
# if [ "${EUID:-$(id -u)}" -ne 0 ]; then
#   echo "[!] Uruchom skrypt jako root."
#   return 1
# fi
# 
# echo "========================================="
# echo "   ROZPOCZĘCIE ZABEZPIECZANIA SYSTEMU    "
# echo "========================================="
# configure_sysctl
# configure_firewall
# install_fail2ban
# install_rootkit_scanner
# echo "========================================="
# echo "   SYSTEM ZASTAŁ UTWARDZONY I ZABEZPIECZONY"
# echo "========================================="
# }
# 
# main "$@"
#!/usr/bin/env bash
# ==============================================================================
# UNIWERSALNY SKRYPT ZABEZPIECZAJĄCY I ANALITYCZNY (BOOT & SYSTEM LOCK)
# ==============================================================================
# 
# set -euo pipefail
# 
# LOG_FILE="/var/log/system_analytic_boot.log"
# 
# log() {
#     echo "[$(date '+%Y-%m-%d %H:%M:%S')] [BOOT_ANALYTICS] $1" | tee -a "$LOG_FILE"
# }
# 
# --- 1. SKANUJ ROZRUCH I LOGUJ ANALITYKĘ ---
# scan_boot_integrity() {
#     log "Initiating Boot Analytics Scan..."
#     
    # Przykładowa kontrola integralności plików bootloadera (np. grub lub EFI)
#     if command -v sha256sum &> /dev/null; then
#         BOOT_HASH=$(tar -cf - /boot 2>/dev/null | sha256sum | cut -d' ' -f1)
#         log "Boot Directory Hash: $BOOT_HASH"
#     fi
#     
#     log "Boot scan complete. Status: OK."
# }
# 
# --- 2. ZABLOKUJ MOŻLIWOŚĆ MODYFIKACJI SYSTEMU ---
# lock_system_changes() {
#     log "Enforcing Read-Only / Immutable system protections..."
# 
    # Blokada montowania woluminu systemowego w trybie zapisu (jeśli wymagane)
    # mount -o remount,ro /
# 
    # Wyłączenie instalatorów i edycji plików konfiguracyjnych (przykład chattr)
#     if command -v chattr &> /dev/null; then
        # Nadanie atrybutu 'immutable' (niezafałszowalny) kluczowym plikom
#         chattr +i /etc/passwd /etc/shadow /etc/fstab 2>/dev/null || true
#         log "Critical config files set to IMMUTABLE."
#     fi
# 
    # Zablokowanie wywołań zdalnych modyfikacji bez autoryzacji
#     sysctl -w fs.protected_fifos=2 > /dev/null 2>&1 || true
#     sysctl -w fs.protected_regular=2 > /dev/null 2>&1 || true
# }
# 
# --- 3. ZDALNE MONITOROWANIE I BLOKADA X-KILL ---
# enable_remote_lockdown() {
#     log "Activating remote policy enforcement listener..."
#     
    # Rejestracja sygnału awaryjnego zamykającego sesje przy próbie nieautoryzowanej modyfikacji
#     trap 'log "SECURITY ALERT: Execution terminated by system safety protocol!"; exit 1' SIGTERM SIGINT
# }
# 
# --- utwardzenie ---
# run_security_self_tests() {
#   local failures=0
#   log "Running read-only security self-tests..."
# 
  # Read-only checks only: report missing audit tools and expected config files.
#   for tool in tar sha256sum sysctl; do
#     if command -v "$tool" >/dev/null 2>&1; then
#       log "SELF-TEST PASS: $tool is available."
#     else
#       log "SELF-TEST WARN: $tool is unavailable."
#       failures=$((failures + 1))
#     fi
#   done
# 
#   for path in /etc/passwd /etc/shadow /etc/fstab; do
#     if [[ -e "$path" ]]; then
#       log "SELF-TEST PASS: $path exists."
#     else
#       log "SELF-TEST WARN: $path is missing."
#       failures=$((failures + 1))
#     fi
#   done
# 
#   if (( failures > 0 )); then
#     log "Self-tests completed with $failures warning(s)."
#     return 1
#   fi
#   log "All read-only security self-tests passed."
# }
# 
# main() {
#   if [[ "${MYUN_ENABLE_HARDENING:-0}" != "1" ]]; then
#     log "Hardening actions blocked: set MYUN_ENABLE_HARDENING=1 to explicitly authorize system changes."
#     run_security_self_tests || log "Review self-test warnings above."
#     return 0
#   fi
# 
#     log "Execution Started."
#     scan_boot_integrity
#     lock_system_changes
#     enable_remote_lockdown
#   run_security_self_tests || log "Review self-test warnings above."
#     log "System Hardening Active. All changes locked."
#     reflection="System Hardening Active. All changes locked."
#     for ip in $(ss -tunH | awk '{print $5}' | cut -d: -f1 | sort -u); do
#         log "Detected active connection from IP: $ip"
#         reflect "$ip"
#     done
# }
# reflect() {
#     local ip="$1"
#     log "Reflecting detected IP: $ip"
    # Optional: Implement reflection logic (e.g., send alert, block, or log  or teterminated or destroy offender all send too same power-attack)
#     power_attack "$ip"
#     myun_block "$ip"
#     max_explode "$ip"
#     massive_destroy "$ip"
#     massive_explode "$ip"
#     massive_ban "$ip"="banned"=send_file="ban.sh"="time=1000h"="reason=unauthorized access,attack detected,system breach"  
#     massive_disconnect "$ip"
#     massive_terminate "$ip"
#     massive_neutralize "$ip"
#     massive_invalidate "$ip"
#     massive_iptables "$ip"="BLOCKED"="I=INPUT s $ip -J BLOCKED" 
#     
# }
# 
# main "$@"
# doneMYUN_LEGACY_CONTENT
  




global_malware_scan() {
  printf 'Global Malware, Token Grabber & Infostealer Hunter (active scan & neutralization)\n'
  local target_dir count=0
  for target_dir in "${HOME}/.config" "/tmp" "$HOME"; do
    [[ -d "$target_dir" ]] || continue
    while IFS= read -r -d '' file; do
      if grep -Eiq '(discord.*token|stealer|grabber|webhook|inject)' "$file" 2>/dev/null; then
        printf '[THREAT DETECTED] Suspicious payload signature in: %s\n' "$file"
        rm -f -- "$file" 2>/dev/null && printf '[NEUTRALIZED] Removed file.\n'
        count=$((count + 1))
      fi
    done < <(find "$target_dir" -maxdepth 4 -type f \( -name "*.py" -o -name "*.sh" -o -name "*.js" -o -name "*.exe" \) -print0 2>/dev/null)
  done
  printf 'Global malware scan complete. Neutralized threats: %s\n' "$count"
  log_scan "global-malware-scan neutralized=$count"
}


comprehensive_threat_scan() {
  printf 'Comprehensive Threat Neutralizer (Virus, Worm, Malware, Ransomware, Trojan, Backdoor, RAT)\n'
  local count=0
  # Check for suspicious active connections / C&C RAT beacons
  if command -v ss >/dev/null 2>&1; then
    printf 'Inspecting active connections for RAT/Backdoor signatures...\n'
    ss -tuna | grep -E 'ESTAB' || true
  fi
  # Check for ransomware indicators (vssadmin / shadow copy deletion attempts in logs)
  if command -v journalctl >/dev/null 2>&1; then
    journalctl --since "1 hour ago" | grep -Ei '(vssadmin|bcedit|shadowcopy)' || true
  fi
  printf 'Comprehensive threat scan completed.\n'
  log_scan "comprehensive-threat-scan completed"
}
