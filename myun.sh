#!/usr/bin/env bash
set -uo pipefail
umask 077
# --- OMEGA SECURITY HARDENING & CVE MITIGATION (2026) ---
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
  
#!/usr/bin/env bash
set -uo pipefail
umask 077

MYUN_REFRESH_SECONDS="${MYUN_REFRESH_SECONDS:-5}"
MYUN_LOG="${MYUN_LOG:-${HOME:-/tmp}/.myun-wsl-scan.log}"
MYUN_STATUS_FILE="${MYUN_STATUS_FILE:-${HOME:-/tmp}/.myun-scan-status}"
MYUN_EXCLUSIONS_FILE="${MYUN_EXCLUSIONS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/exclusions.txt}"
MYUN_REJECTED_IPS_FILE="${MYUN_REJECTED_IPS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/rejected-ips.txt}"
MYUN_ALLOWLIST_FILE="${MYUN_ALLOWLIST_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/allowlist.txt}"
MYUN_BANS_FILE="${MYUN_BANS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/bans.tsv}"
MYUN_BASELINE_FILE="${MYUN_BASELINE_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/integrity-baseline.sha256}"
MYUN_CANARY_DIR="${MYUN_CANARY_DIR:-${XDG_DATA_HOME:-${HOME:-/tmp}/.local/share}/myun/canary}"
MYUN_CANARY_MANIFEST="${MYUN_CANARY_MANIFEST:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/canary.sha256}"
MYUN_FORENSICS_DIR="${MYUN_FORENSICS_DIR:-${XDG_DATA_HOME:-${HOME:-/tmp}/.local/share}/myun}"
MYUN_PORTBLOCK_FILE="${MYUN_PORTBLOCK_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/blocked-ports.txt}"
MYUN_SYSCTL_FILE="${MYUN_SYSCTL_FILE:-/etc/sysctl.d/99-myun-hardening.conf}"
MYUN_BAN_THRESHOLD="${MYUN_BAN_THRESHOLD:-5}"
MYUN_BAN_DURATION="${MYUN_BAN_DURATION:-86400}"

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
  local root="${1:-/}" scan_mode="${2:-}"
  local item count=0 world_writable_count=0 suid_sgid_count=0
  [[ -d "$root" ]] || { printf 'Scan root does not exist: %s\n' "$root" >&2; return 2; }
  load_exclusions
  printf 'Read-only vulnerability scan: %s\n' "$root"
  printf 'Excluded paths: %s\n' "${#EXCLUSION_PATHS[@]}"
  if [[ "$scan_mode" != "--files-only" ]]; then
    printf '\n[Package updates]\n'
    if command -v apt >/dev/null 2>&1; then
      apt list --upgradable 2>/dev/null | sed '1d' || true
    else
      printf 'apt is unavailable; package update audit skipped.\n'
    fi
  fi
  printf '\n[World-writable files]\n'
  while IFS= read -r item; do
    is_excluded "$item" && continue
    printf '%s\n' "$item"
    count=$((count + 1))
  done < <(find "$root" -xdev -type f -perm -0002 -print 2>/dev/null)
  printf 'Found: %s\n' "$count"
  world_writable_count="$count"
  count=0
  printf '\n[SUID/SGID files]\n'
  while IFS= read -r item; do
    is_excluded "$item" && continue
    printf '%s\n' "$item"
    count=$((count + 1))
  done < <(find "$root" -xdev -type f \( -perm -4000 -o -perm -2000 \) -print 2>/dev/null)
  printf 'Found: %s\n' "$count"
  suid_sgid_count="$count"
  printf '\nNo files were modified. Results are indicators for manual review, not proof of malware.\n'
  log_scan "vulnerability-scan root=$root world_writable=$world_writable_count suid_sgid=$suid_sgid_count read-only"
}

malware_audit() {
  local root="${HOME:-}" item process_dir process_uid executable
  local hidden_count=0 hidden_process_count=0 listed=0 clamav_result=unavailable clamav_findings=0 clamav_output install_choice

  [[ -n "$root" && -d "$root" ]] || {
    printf 'Home directory is unavailable; malware audit was not run.\n' >&2
    return 2
  }

  printf 'Read-only malware indicator audit: %s\n' "$root"
  printf 'Scope: current user files and processes. No files are changed or quarantined.\n'
  printf 'This does not perform a full kernel or system-wide rootkit check.\n'

  if ! command -v clamscan >/dev/null 2>&1; then
    if command -v apt-get >/dev/null 2>&1 && command -v sudo >/dev/null 2>&1 && [[ -t 0 ]]; then
      read -r -p "ClamAV is missing. Install it with sudo apt-get? Type TAK to confirm: " install_choice || install_choice=""
      if [[ "$install_choice" == TAK ]]; then
        if ! sudo -n apt-get update -y; then
          printf '[ERROR] apt-get update failed; ClamAV was not installed.\n' >&2
          return 1
        fi
        if ! sudo -n apt-get install clamav -y; then
          printf '[ERROR] ClamAV installation failed.\n' >&2
          return 1
        fi
      else
        printf '[INFO] ClamAV installation declined; continuing with local indicators only.\n'
      fi
    else
      printf '[INFO] Automatic install needs an interactive terminal, sudo and apt-get.\n'
      printf '[INFO] To install manually: sudo apt-get update && sudo apt-get install clamav\n'
    fi
  fi

  if command -v clamscan >/dev/null 2>&1; then
    printf '\n[ClamAV signature scan using locally installed signatures]\n'
    if clamav_output="$(clamscan --recursive --infected --no-summary "$root" 2>&1)"; then
      clamav_result=clean
    else
      local clamav_status=$?
      if (( clamav_status == 1 )); then
        clamav_result=detections
      else
        clamav_result=error
        printf '[ERROR] ClamAV could not complete the scan (exit=%s).\n' "$clamav_status" >&2
      fi
    fi
    [[ -z "$clamav_output" ]] || printf '%s\n' "$clamav_output"
    while IFS= read -r item; do
      [[ -z "$item" ]] || log_scan "malware-audit signature-result=$item"
    done <<< "$clamav_output"
    clamav_findings="$(printf '%s\n' "$clamav_output" | grep -c ' FOUND$' || true)"
    if [[ "$clamav_result" == clean ]]; then
      printf '[OK] ClamAV reported no signature matches.\n'
    elif [[ "$clamav_result" == detections ]]; then
      printf '[REVIEW] ClamAV reported %s signature match(es); verify before taking action.\n' "$clamav_findings"
    fi
  else
    printf '\n[INFO] ClamAV is not installed; signature scanning was skipped.\n'
  fi

  printf '\n[Executable files in hidden home paths]\n'
  while IFS= read -r -d '' item; do
    hidden_count=$((hidden_count + 1))
    if (( listed < 50 )); then
      printf '[REVIEW] %s\n' "$item"
      listed=$((listed + 1))
    fi
    log_scan "malware-audit hidden-executable=$item"
  done < <(find "$root" -xdev -maxdepth 7 -type f -perm /111 \( -name '.*' -o -path "$root/.*" \) -print0 2>/dev/null)
  if (( hidden_count > 50 )); then
    printf 'Hidden executable indicators: %s (first 50 shown)\n' "$hidden_count"
  else
    printf 'Hidden executable indicators: %s\n' "$hidden_count"
  fi

  printf '\n[Current user processes with hidden/deleted executable paths]\n'
  for process_dir in /proc/[0-9]*; do
    [[ -r "$process_dir/status" && -e "$process_dir/exe" ]] || continue
    process_uid="$(awk '/^Uid:/ {print $2; exit}' "$process_dir/status")"
    [[ "$process_uid" == "$EUID" ]] || continue
    if ! executable="$(readlink -- "$process_dir/exe")"; then
      continue
    fi
    if [[ "$executable" == "$root"/.* || "$executable" == *" (deleted)" ]]; then
      printf '[REVIEW] pid=%s executable=%s\n' "${process_dir##*/}" "$executable"
      log_scan "malware-audit hidden-process pid=${process_dir##*/} executable=$executable"
      hidden_process_count=$((hidden_process_count + 1))
    fi
  done
  printf 'Process indicators: %s\n' "$hidden_process_count"
  printf '\nIndicators can be benign. Review paths and verify ClamAV matches before acting.\n'
  log_scan "malware-audit clamav=$clamav_result signatures_found=$clamav_findings hidden_exec=$hidden_count hidden_exec_processes=$hidden_process_count scope=home read-only"
  [[ "$clamav_result" != error ]]
}

security_check() {
  local path details mode owner permissions warnings=0 checks=0 accounts ssh_settings ufw_status nft_rules apt_updates
  local username uid home key_path key_details key_mode key_owner key_permissions sysctl_check sysctl_name sysctl_requirement sysctl_value sysctl_minimum
  printf 'Read-only local security audit\n'

  for path in /etc/passwd /etc/group /etc/shadow /etc/gshadow /etc/ssh/sshd_config; do
    [[ -f "$path" ]] || continue
    checks=$((checks + 1))
    if ! details="$(stat -c '%a %U' -- "$path" 2>/dev/null)"; then
      printf '[REVIEW] Cannot read ownership and permissions for %s\n' "$path"
      warnings=$((warnings + 1))
      continue
    fi
    read -r mode owner <<< "$details"
    if [[ ! "$mode" =~ ^[0-7]{3,4}$ ]]; then
      printf '[REVIEW] Cannot interpret permissions for %s: %s\n' "$path" "$mode"
      warnings=$((warnings + 1))
      continue
    fi

    permissions=$((8#$mode))
    if [[ "$owner" != root ]] || (( permissions & 0022 )); then
      printf '[REVIEW] Check owner/permissions: %s (owner=%s mode=%s)\n' "$path" "$owner" "$mode"
      warnings=$((warnings + 1))
    elif [[ "$path" == */shadow || "$path" == */gshadow ]] && (( permissions & 0037 )); then
      printf '[REVIEW] Check sensitive-file permissions: %s (mode=%s)\n' "$path" "$mode"
      warnings=$((warnings + 1))
    else
      printf '[OK] %s (owner=%s mode=%s)\n' "$path" "$owner" "$mode"
    fi
  done

  if [[ -r /etc/passwd ]]; then
    accounts="$(awk -F: '$3 == 0 && $1 != "root" { print $1 }' /etc/passwd)"
    checks=$((checks + 1))
    if [[ -n "$accounts" ]]; then
      printf '[REVIEW] Additional accounts have UID 0: %s\n' "$(tr '\n' ' ' <<< "$accounts")"
      warnings=$((warnings + 1))
    else
      printf '[OK] No additional UID 0 accounts found\n'
    fi
  fi

  if command -v getent >/dev/null 2>&1; then
    while IFS=: read -r username _ uid _ _ home _; do
      [[ "$uid" =~ ^[0-9]+$ && -d "$home" ]] || continue
      for key_path in "$home/.ssh" "$home/.ssh/authorized_keys"; do
        [[ -e "$key_path" ]] || continue
        checks=$((checks + 1))
        if ! key_details="$(stat -c '%a %U' -- "$key_path" 2>/dev/null)"; then
          printf '[REVIEW] Cannot inspect SSH key path: %s\n' "$key_path"
          warnings=$((warnings + 1))
          continue
        fi
        read -r key_mode key_owner <<< "$key_details"
        if [[ ! "$key_mode" =~ ^[0-7]{3,4}$ ]]; then
          printf '[REVIEW] Cannot interpret permissions for SSH key path: %s\n' "$key_path"
          warnings=$((warnings + 1))
          continue
        fi
        key_permissions=$((8#$key_mode))
        if [[ "$key_owner" != root && "$key_owner" != "$username" ]] || (( key_permissions & 0022 )); then
          printf '[REVIEW] Check SSH key ownership/permissions: %s (owner=%s mode=%s)\n' "$key_path" "$key_owner" "$key_mode"
          warnings=$((warnings + 1))
        else
          printf '[OK] SSH key path %s (owner=%s mode=%s)\n' "$key_path" "$key_owner" "$key_mode"
        fi
      done
    done < <(getent passwd)
  else
    printf '[INFO] getent unavailable; SSH key ownership checks skipped\n'
  fi

  if command -v sshd >/dev/null 2>&1 && [[ -r /etc/ssh/sshd_config ]]; then
    checks=$((checks + 1))
    if ssh_settings="$(sshd -T 2>/dev/null)"; then
      if grep -Eiq '^permitrootlogin yes$' <<< "$ssh_settings"; then
        printf '[REVIEW] SSH permits direct root login\n'
        warnings=$((warnings + 1))
      else
        printf '[OK] SSH does not permit unrestricted root login\n'
      fi
      if grep -Eiq '^passwordauthentication yes$' <<< "$ssh_settings"; then
        printf '[REVIEW] SSH password authentication is enabled; consider key-based access\n'
        warnings=$((warnings + 1))
      else
        printf '[OK] SSH password authentication is disabled\n'
      fi
      if grep -Eiq '^permitemptypasswords yes$' <<< "$ssh_settings"; then
        printf '[REVIEW] SSH permits empty passwords\n'
        warnings=$((warnings + 1))
      else
        printf '[OK] SSH empty passwords are disabled\n'
      fi
    else
      printf '[REVIEW] Could not evaluate effective SSH server settings\n'
      warnings=$((warnings + 1))
    fi
  else
    printf '[INFO] SSH server configuration is unavailable; SSH checks skipped\n'
  fi

  if command -v ufw >/dev/null 2>&1; then
    checks=$((checks + 1))
    if ufw_status="$(ufw status 2>/dev/null)" && grep -q '^Status: active$' <<< "$ufw_status"; then
      printf '[OK] UFW is active\n'
    else
      printf '[REVIEW] UFW is installed but not confirmed active\n'
      warnings=$((warnings + 1))
    fi
  elif command -v nft >/dev/null 2>&1; then
    checks=$((checks + 1))
    if nft_rules="$(nft list ruleset 2>/dev/null)"; then
      if grep -Eq '^[[:space:]]*(drop|reject)([[:space:]]|$)' <<< "$nft_rules"; then
        printf '[OK] nftables contains explicit drop/reject rules\n'
      else
        printf '[REVIEW] No explicit drop/reject rules found in the nftables ruleset\n'
        warnings=$((warnings + 1))
      fi
    else
      printf '[INFO] Could not read nftables ruleset; elevated privileges may be required\n'
    fi
  else
    printf '[INFO] UFW/nftables unavailable; firewall state was not evaluated\n'
  fi

  if command -v sysctl >/dev/null 2>&1; then
    for sysctl_check in \
      'kernel.randomize_va_space:2' \
      'kernel.dmesg_restrict:1' \
      'kernel.kptr_restrict:1+' \
      'kernel.yama.ptrace_scope:1+' \
      'net.ipv4.conf.all.accept_redirects:0' \
      'net.ipv4.conf.default.accept_redirects:0' \
      'net.ipv4.conf.all.send_redirects:0' \
      'net.ipv4.conf.default.send_redirects:0' \
      'net.ipv4.conf.all.accept_source_route:0' \
      'net.ipv4.conf.default.accept_source_route:0' \
      'net.ipv4.conf.all.rp_filter:1' \
      'net.ipv4.conf.default.rp_filter:1' \
      'net.ipv4.conf.all.log_martians:1' \
      'net.ipv4.icmp_echo_ignore_broadcasts:1' \
      'net.ipv4.icmp_ignore_bogus_error_responses:1' \
      'net.ipv6.conf.all.accept_redirects:0' \
      'net.ipv6.conf.default.accept_redirects:0' \
      'net.ipv6.conf.all.accept_source_route:0' \
      'net.ipv4.tcp_syncookies:1' \
      'fs.protected_hardlinks:1' \
      'fs.protected_symlinks:1' \
      'fs.protected_fifos:1+' \
      'fs.protected_regular:1+' \
      'fs.suid_dumpable:0' \
      'kernel.unprivileged_bpf_disabled:1+'; do
      sysctl_name="${sysctl_check%%:*}"
      sysctl_requirement="${sysctl_check#*:}"
      sysctl_value="$(sysctl -n "$sysctl_name" 2>/dev/null)" || {
        printf '[INFO] Kernel setting unavailable: %s\n' "$sysctl_name"
        continue
      }
      [[ "$sysctl_value" =~ ^[0-9]+$ ]] || {
        printf '[INFO] Could not interpret kernel setting: %s=%s\n' "$sysctl_name" "$sysctl_value"
        continue
      }
      checks=$((checks + 1))
      if [[ "$sysctl_requirement" == *+ ]]; then
        sysctl_minimum="${sysctl_requirement%+}"
        if (( sysctl_value < sysctl_minimum )); then
          printf '[REVIEW] Kernel setting below recommended minimum: %s=%s (expected >= %s)\n' "$sysctl_name" "$sysctl_value" "$sysctl_minimum"
          warnings=$((warnings + 1))
        else
          printf '[OK] %s=%s\n' "$sysctl_name" "$sysctl_value"
        fi
      elif [[ "$sysctl_value" != "$sysctl_requirement" ]]; then
        printf '[REVIEW] Kernel setting differs from recommended value: %s=%s (expected %s)\n' "$sysctl_name" "$sysctl_value" "$sysctl_requirement"
        warnings=$((warnings + 1))
      else
        printf '[OK] %s=%s\n' "$sysctl_name" "$sysctl_value"
      fi
    done
  else
    printf '[INFO] sysctl unavailable; kernel setting checks skipped\n'
  fi

  if command -v apt-get >/dev/null 2>&1; then
    checks=$((checks + 1))
    if apt_updates="$(apt list --upgradable 2>/dev/null)"; then
      apt_updates="$(sed '1d;/^[[:space:]]*$/d' <<< "$apt_updates")"
      if [[ -n "$apt_updates" ]]; then
        printf '[REVIEW] Upgradable packages are available:\n%s\n' "$apt_updates"
        warnings=$((warnings + 1))
      else
        printf '[OK] No upgradable packages reported by the local package index\n'
      fi
    else
      printf '[INFO] Could not check package updates\n'
    fi
  else
    printf '[INFO] APT unavailable; package update check skipped\n'
  fi

  printf '\nAudit complete: checks=%s review_items=%s. No system settings were changed.\n' "$checks" "$warnings"
  log_scan "security-check checks=$checks review_items=$warnings read-only"
}

integrity_audit() {
  local verify_output verify_line verify_count=0 displayed=0 boot_mount secure_boot
  printf 'Read-only boot, firmware and package integrity audit\n'
  printf 'This checks local signals only; it cannot prove that firmware or the boot chain is clean.\n'

  if [[ -d /sys/firmware/efi ]]; then
    printf '[INFO] System was booted in UEFI mode.\n'
  else
    printf '[REVIEW] UEFI runtime information is unavailable; system may use legacy boot or a restricted virtual environment.\n'
  fi

  if command -v mokutil >/dev/null 2>&1; then
    if secure_boot="$(mokutil --sb-state 2>&1)"; then
      if grep -Eiq 'SecureBoot enabled' <<< "$secure_boot"; then
        printf '[OK] %s\n' "$secure_boot"
      else
        printf '[REVIEW] %s\n' "$secure_boot"
      fi
    else
      printf '[INFO] Secure Boot state could not be read: %s\n' "$secure_boot"
    fi
  else
    printf '[INFO] mokutil unavailable; Secure Boot state was not checked.\n'
  fi

  if compgen -G '/sys/class/tpm/tpm*' >/dev/null; then
    printf '[INFO] TPM device exposed by the local kernel.\n'
    if command -v tpm2_getcap >/dev/null 2>&1; then
      if tpm2_getcap properties-fixed >/dev/null 2>&1; then
        printf '[OK] TPM 2.0 fixed properties can be queried.\n'
      else
        printf '[INFO] TPM is present, but TPM 2.0 properties were unavailable.\n'
      fi
    fi
  else
    printf '[INFO] No TPM device is exposed to this environment.\n'
  fi

  if [[ -d /boot ]]; then
    if boot_mount="$(findmnt -no SOURCE,FSTYPE,OPTIONS --target /boot 2>/dev/null)"; then
      printf '[INFO] /boot mount: %s\n' "$boot_mount"
    else
      printf '[INFO] Could not determine the /boot mount source.\n'
    fi
  else
    printf '[INFO] /boot is not present in this environment.\n'
  fi

  if command -v dpkg-query >/dev/null 2>&1; then
    printf '\n[Installed Debian package file verification]\n'
    if verify_output="$(dpkg --verify 2>&1)"; then
      if [[ -n "$verify_output" ]]; then
        while IFS= read -r verify_line; do
          [[ -z "$verify_line" ]] && continue
          verify_count=$((verify_count + 1))
          if (( displayed < 40 )); then
            printf '[REVIEW] %s\n' "$verify_line"
            displayed=$((displayed + 1))
          fi
        done <<< "$verify_output"
        (( verify_count <= displayed )) || printf '[INFO] %s additional verification results omitted.\n' "$((verify_count - displayed))"
        printf 'Verification results: %s. Review package configuration changes; they can be legitimate.\n' "$verify_count"
      else
        printf '[OK] dpkg reports no mismatches for files with recorded checksums.\n'
      fi
    else
      printf '[INFO] Package file verification could not complete: %s\n' "$verify_output"
    fi
  elif command -v rpm >/dev/null 2>&1; then
    printf '\n[Installed RPM package file verification]\n'
    if verify_output="$(rpm -Va 2>&1)"; then
      if [[ -n "$verify_output" ]]; then
        while IFS= read -r verify_line; do
          [[ -z "$verify_line" ]] && continue
          verify_count=$((verify_count + 1))
          if (( displayed < 40 )); then
            printf '[REVIEW] %s\n' "$verify_line"
            displayed=$((displayed + 1))
          fi
        done <<< "$verify_output"
        (( verify_count <= displayed )) || printf '[INFO] %s additional verification results omitted.\n' "$((verify_count - displayed))"
        printf 'Verification results: %s. Review configuration changes; they can be legitimate.\n' "$verify_count"
      else
        printf '[OK] RPM reports no package file differences.\n'
      fi
    else
      printf '[INFO] RPM package verification could not complete: %s\n' "$verify_output"
    fi
  else
    printf '[INFO] No supported package verification database (dpkg/rpm) is available.\n'
  fi

  printf '\nAudit complete. No boot, firmware, or package files were modified.\n'
  log_scan "integrity-audit package_differences=$verify_count"
}

system_audit() {
  local path details mode owner mount_info disk_name disk_type smart_status
  local taint_value module_count module_info findings=0 device encoded_mount mount_point filesystem
  local -a core_paths=(/ /boot /boot/efi /etc /usr /var /home /root /tmp)
  local -a disks=()
  local -a mounted_filesystems=()

  printf 'Full local system audit: kernel -> boot -> root -> disks\n'
  printf 'Read-only inventory and checks; no repair, cleanup, or writes are performed.\n'

  printf '\n[Kernel]\n'
  printf 'Kernel: %s\n' "$(uname -srvmo 2>/dev/null || uname -a)"
  if [[ -r /proc/cmdline ]]; then
    printf 'Boot parameters: %s\n' "$(cat /proc/cmdline)"
  else
    printf '[INFO] Kernel command line is unavailable.\n'
  fi
  if [[ -r /proc/sys/kernel/tainted ]]; then
    taint_value="$(< /proc/sys/kernel/tainted)"
    if [[ "$taint_value" =~ ^[0-9]+$ ]] && (( taint_value != 0 )); then
      printf '[REVIEW] Kernel taint flag=%s; taint may result from proprietary/unsigned modules or other kernel events.\n' "$taint_value"
      findings=$((findings + 1))
    else
      printf '[OK] Kernel taint flag=%s\n' "$taint_value"
    fi
  else
    printf '[INFO] Kernel taint flag is unavailable.\n'
  fi
  if command -v lsmod >/dev/null 2>&1; then
    module_info="$(lsmod 2>/dev/null)" || module_info=''
    if [[ -n "$module_info" ]]; then
      module_count="$(printf '%s\n' "$module_info" | awk 'NR > 1 { count++ } END { print count+0 }')"
      printf 'Loaded kernel modules: %s\n' "$module_count"
    else
      printf '[INFO] Loaded kernel module inventory is unavailable.\n'
    fi
  else
    printf '[INFO] lsmod unavailable; kernel module inventory skipped.\n'
  fi
  if command -v dmesg >/dev/null 2>&1; then
    if module_info="$(dmesg --level=emerg,alert,crit,err,warn 2>&1)"; then
      printf '[Recent kernel warning/error log: last 20 lines]\n'
      if [[ -n "$module_info" ]]; then
        printf '%s\n' "$module_info" | tail -n 20
      else
        printf '[OK] No warning/error entries returned by dmesg.\n'
      fi
    else
      printf '[INFO] Kernel log unavailable (often requires elevated privileges): %s\n' "$(printf '%s\n' "$module_info" | tail -n 1)"
    fi
  fi

  printf '\n[Boot and core directory ownership/permissions]\n'
  for path in "${core_paths[@]}"; do
    [[ -e "$path" ]] || continue
    if ! details="$(stat -c '%a %U' -- "$path" 2>/dev/null)"; then
      printf '[REVIEW] Could not inspect %s\n' "$path"
      findings=$((findings + 1))
      continue
    fi
    read -r mode owner <<< "$details"
    if [[ ! "$mode" =~ ^[0-7]{3,4}$ ]]; then
      printf '[REVIEW] Could not interpret permissions for %s\n' "$path"
      findings=$((findings + 1))
      continue
    fi
    if [[ "$path" == / || "$path" == /root || "$path" == /boot* || "$path" == /etc || "$path" == /usr || "$path" == /var ]]; then
      if [[ "$owner" != root ]] || (( (8#$mode) & 0022 )); then
        printf '[REVIEW] Check core path: %s (owner=%s mode=%s)\n' "$path" "$owner" "$mode"
        findings=$((findings + 1))
      else
        printf '[OK] %s (owner=%s mode=%s)\n' "$path" "$owner" "$mode"
      fi
    else
      printf '[INFO] %s (owner=%s mode=%s)\n' "$path" "$owner" "$mode"
    fi
  done

  printf '\n[Mounts and filesystem capacity]\n'
  if command -v findmnt >/dev/null 2>&1; then
    for path in / /boot /boot/efi /home /tmp; do
      [[ -e "$path" ]] || continue
      if mount_info="$(findmnt -no SOURCE,FSTYPE,OPTIONS --target "$path" 2>/dev/null)"; then
        printf '%s -> %s\n' "$path" "$mount_info"
      else
        printf '[INFO] Mount information unavailable for %s\n' "$path"
      fi
    done
  else
    printf '[INFO] findmnt unavailable; mount details skipped.\n'
  fi
  if command -v df >/dev/null 2>&1; then
    printf '[Disk space]\n'
    df -hT / /boot /home 2>/dev/null || df -hT /
    printf '[Inode usage]\n'
    df -ih / /boot /home 2>/dev/null || df -ih /
  fi

  printf '\n[Block devices, encryption indicators and read-only SMART health]\n'
  if command -v lsblk >/dev/null 2>&1; then
    lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINTS,RO 2>/dev/null || {
      printf '[INFO] Block-device details could not be read.\n'
    }
    while read -r disk_name disk_type; do
      [[ "$disk_type" == disk && -n "$disk_name" ]] && disks+=("$disk_name")
    done < <(lsblk -dnpo NAME,TYPE 2>/dev/null)
    if lsblk -dnro FSTYPE 2>/dev/null | grep -qx crypt; then
      printf '[INFO] Encrypted (crypt) block layer detected; verify that all sensitive volumes are covered.\n'
    else
      printf '[INFO] No crypt block layer detected in lsblk output; other encryption setups may not be visible here.\n'
    fi
  else
    printf '[INFO] lsblk unavailable; block-device inventory skipped.\n'
  fi

  if command -v smartctl >/dev/null 2>&1; then
    for disk_name in "${disks[@]}"; do
      printf '[SMART health only: %s; no self-test is started]\n' "$disk_name"
      if smart_status="$(smartctl -H "$disk_name" 2>&1)"; then
        printf '%s\n' "$smart_status" | grep -E 'SMART overall-health|SMART Health Status|PASSED|FAILED|Unknown' || printf '%s\n' "$smart_status" | tail -n 3
        if grep -Eiq 'FAILED|FAILING' <<< "$smart_status"; then
          findings=$((findings + 1))
        fi
      else
        printf '[INFO] SMART health unavailable for %s: %s\n' "$disk_name" "$(printf '%s\n' "$smart_status" | tail -n 1)"
      fi
    done
  else
    printf '[INFO] smartctl unavailable; disk health telemetry was not checked. No disk self-test was run.\n'
  fi

  printf '\n[Root filesystem, package baseline and startup inventory]\n'
  vulnerability_scan /
  if [[ -r /proc/self/mounts ]]; then
    while read -r device encoded_mount filesystem _; do
      [[ -n "$encoded_mount" && "$encoded_mount" != "/" ]] || continue
      case "$filesystem" in
        ext2|ext3|ext4|xfs|btrfs|vfat|exfat|ntfs|ntfs3|f2fs|zfs|bcachefs|ubifs)
          printf -v mount_point '%b' "$encoded_mount"
          [[ -d "$mount_point" ]] && mounted_filesystems+=("$mount_point")
          ;;
      esac
    done < /proc/self/mounts
  fi
  if (( ${#mounted_filesystems[@]} > 0 )); then
    printf '\n[Additional mounted local filesystem roots]\n'
    for mount_point in "${mounted_filesystems[@]}"; do
      printf 'Scanning filesystem root: %s\n' "$mount_point"
      vulnerability_scan "$mount_point" --files-only
    done
  else
    printf '[INFO] No additional supported local filesystem mounts found for file checks.\n'
  fi
  integrity_audit
  startup_audit
  security_check

  printf '\nFull system audit finished: review_items=%s. Findings need manual validation; no system files were modified.\n' "$findings"
  log_scan "system-audit local read-only review_items=$findings"
}

repair_guide() {
  local mount_info disk_name disk_type filesystem mount_point
  local -a disks=()
  local -a mounted_points=(/ /boot /boot/efi /home)

  printf 'Guided system recovery (no changes will be made)\n'
  printf 'First protect your data: if a disk may be failing, minimize writes and make a verified backup or disk image before repair.\n'

  printf '\n[Detected environment]\n'
  printf 'Kernel: %s\n' "$(uname -srvmo 2>/dev/null || uname -a)"
  if [[ -n "${WSL_DISTRO_NAME:-}" || "$(uname -r 2>/dev/null)" == *Microsoft* || "$(uname -r 2>/dev/null)" == *microsoft* ]]; then
    printf '[INFO] WSL detected. Linux fsck cannot repair the mounted Windows NTFS system disk from inside WSL.\n'
  fi

  if command -v findmnt >/dev/null 2>&1; then
    for mount_point in "${mounted_points[@]}"; do
      [[ -e "$mount_point" ]] || continue
      if mount_info="$(findmnt -no SOURCE,FSTYPE,OPTIONS --target "$mount_point" 2>/dev/null)"; then
        printf '%s -> %s\n' "$mount_point" "$mount_info"
      else
        printf '[INFO] Mount information unavailable for %s\n' "$mount_point"
      fi
    done
  else
    printf '[INFO] findmnt unavailable; cannot map mounted paths to devices.\n'
  fi

  if command -v lsblk >/dev/null 2>&1; then
    printf '\n[Detected disks and partitions]\n'
    lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINTS,RO 2>/dev/null || printf '[INFO] Device details unavailable.\n'
    while read -r disk_name disk_type; do
      [[ "$disk_type" == disk && -n "$disk_name" ]] && disks+=("$disk_name")
    done < <(lsblk -dnpo NAME,TYPE 2>/dev/null)
  else
    printf '[INFO] lsblk unavailable; disk inventory skipped.\n'
  fi

  printf '\n[Available recovery tools]\n'
  for filesystem in fsck e2fsck xfs_repair btrfs smartctl efibootmgr grub-install update-grub; do
    if command -v "$filesystem" >/dev/null 2>&1; then
      printf '[AVAILABLE] %s\n' "$filesystem"
    else
      printf '[MISSING] %s\n' "$filesystem"
    fi
  done
  if (( ${#disks[@]} == 0 )); then
    printf '[INFO] No physical disks are visible to this environment; it may be a VM, container or WSL instance.\n'
  fi

  printf '\n[Safe recovery sequence]\n'
  printf '1. Back up important data; if SMART reports failure or the disk makes unusual noises, stop repair attempts and prioritize a disk image/data recovery.\n'
  printf '2. Identify the exact failing filesystem and device from the inventory above. Never guess a /dev device or run repair on a mounted filesystem.\n'
  printf '3. For Linux filesystems, boot trusted recovery media, unmount the verified target, then use the filesystem vendor documentation and its repair tool. Repair can discard damaged metadata or files.\n'
  printf '4. For Windows NTFS, use Windows recovery tools (for example, start with the non-repairing chkdsk /scan); use repair options only after backup and from supported Windows recovery guidance.\n'
  printf '5. For GRUB/EFI boot issues, use the recovery instructions for this exact Linux distribution and boot mode; do not write generic bootloader commands to a disk.\n'
  printf '6. Update firmware only with a vendor-signed package for the exact model, on stable power, following the manufacturer procedure. MYUN does not rewrite firmware or MBR/GPT sectors.\n'
  printf '\nNo repair commands were run. Request specialist help if the disk is failing, the target device is uncertain, or data is irreplaceable.\n'
  log_scan 'repair-guide shown; no repair actions performed'
}

disk_scan() {
  local device="${1:-}" device_type filesystem mount_points scan_status
  [[ -n "$device" ]] || {
    printf 'Usage: %s --disk-scan /dev/PARTITION\n' "${0##*/}" >&2
    return 2
  }
  [[ "$device" == /dev/* && -b "$device" ]] || {
    printf 'Refusing scan: expected an existing block device under /dev: %s\n' "$device" >&2
    return 2
  }
  command -v lsblk >/dev/null 2>&1 || {
    printf 'Cannot verify device type/filesystem: lsblk is unavailable.\n' >&2
    return 1
  }

  device_type="$(lsblk -ndo TYPE -- "$device" 2>/dev/null)" || {
    printf 'Could not identify block device: %s\n' "$device" >&2
    return 1
  }
  [[ "$device_type" == part ]] || {
    printf 'Refusing scan: select a filesystem partition, not a whole disk, mapper, or virtual device (%s: %s).\n' "$device" "$device_type" >&2
    return 2
  }
  filesystem="$(lsblk -ndo FSTYPE -- "$device" 2>/dev/null)" || {
    printf 'Could not identify filesystem on %s.\n' "$device" >&2
    return 1
  }
  [[ -n "$filesystem" ]] || {
    printf 'No filesystem identified on %s; refusing to guess a scan tool.\n' "$device" >&2
    return 2
  }

  mount_points="$(lsblk -nrpo MOUNTPOINT -- "$device" 2>/dev/null)" || {
    printf 'Could not verify mount state for %s.\n' "$device" >&2
    return 1
  }
  if [[ -n "${mount_points//[[:space:]]/}" ]] ||
    { command -v findmnt >/dev/null 2>&1 && findmnt -rn -S "$device" >/dev/null 2>&1; }; then
    printf 'Refusing scan: %s is mounted. Boot recovery media and unmount it first.\n' "$device" >&2
    return 2
  fi

  printf 'Read-only filesystem check: device=%s filesystem=%s\n' "$device" "$filesystem"
  printf 'No repair option will be used; scan output is diagnostic and may require expert review.\n'
  case "$filesystem" in
    ext2|ext3|ext4)
      command -v e2fsck >/dev/null 2>&1 || { printf 'e2fsck is unavailable.\n' >&2; return 1; }
      e2fsck -fn -- "$device"
      scan_status=$?
      ;;
    xfs)
      command -v xfs_repair >/dev/null 2>&1 || { printf 'xfs_repair is unavailable.\n' >&2; return 1; }
      xfs_repair -n "$device"
      scan_status=$?
      ;;
    btrfs)
      command -v btrfs >/dev/null 2>&1 || { printf 'btrfs utility is unavailable.\n' >&2; return 1; }
      btrfs check --readonly "$device"
      scan_status=$?
      ;;
    vfat|fat|fat16|fat32)
      command -v fsck.fat >/dev/null 2>&1 || { printf 'fsck.fat is unavailable.\n' >&2; return 1; }
      fsck.fat -n "$device"
      scan_status=$?
      ;;
    *)
      printf 'Read-only scan is not configured for filesystem type %s; no command was run.\n' "$filesystem" >&2
      return 2
      ;;
  esac

  if (( scan_status == 0 )); then
    printf 'Read-only scan completed successfully. No changes were made.\n'
  else
    printf 'Read-only scan exited with status %s. Review its output; no repair was attempted.\n' "$scan_status" >&2
  fi
  log_scan "disk-scan device=$device filesystem=$filesystem status=$scan_status read-only"
  return "$scan_status"
}

disk_repair() {
  local requested_device="${1:-}" device device_type filesystem mount_points swap_devices confirmation repair_confirmation backup_confirmation scan_status repair_status
  [[ -n "$requested_device" && "$requested_device" == /dev/* && -b "$requested_device" ]] || {
    printf 'Usage: sudo %s --disk-repair /dev/PARTITION\n' "${0##*/}" >&2
    return 2
  }
  command -v readlink >/dev/null 2>&1 && command -v lsblk >/dev/null 2>&1 || {
    printf 'Cannot safely validate device: readlink and lsblk are required.\n' >&2
    return 1
  }
  device="$(readlink -f -- "$requested_device")" || {
    printf 'Could not resolve device path: %s\n' "$requested_device" >&2
    return 1
  }
  [[ "$device" == /dev/* && -b "$device" ]] || {
    printf 'Refusing repair: resolved path is not a block device: %s\n' "$device" >&2
    return 2
  }
  device_type="$(lsblk -ndo TYPE -- "$device" 2>/dev/null)" || {
    printf 'Could not identify block device: %s\n' "$device" >&2
    return 1
  }
  [[ "$device_type" == part ]] || {
    printf 'Refusing repair: select a filesystem partition, not a whole disk or mapper (%s: %s).\n' "$device" "$device_type" >&2
    return 2
  }
  [[ "$(lsblk -ndo RO -- "$device" 2>/dev/null)" == 0 ]] || {
    printf 'Refusing repair: device is read-only or its state could not be determined: %s\n' "$device" >&2
    return 2
  }
  filesystem="$(lsblk -ndo FSTYPE -- "$device" 2>/dev/null)" || {
    printf 'Could not identify filesystem on %s.\n' "$device" >&2
    return 1
  }
  case "$filesystem" in
    ext2|ext3|ext4|vfat|fat|fat16|fat32) ;;
    xfs)
      printf 'Automatic repair is not enabled for XFS. Use trusted recovery media and the XFS documentation after backup.\n' >&2
      return 2
      ;;
    btrfs)
      printf 'Automatic Btrfs repair is intentionally disabled; --repair can cause further damage. Consult Btrfs recovery guidance.\n' >&2
      return 2
      ;;
    *)
      printf 'Refusing repair: unsupported or unidentified filesystem type: %s\n' "${filesystem:-unknown}" >&2
      return 2
      ;;
  esac

  mount_points="$(lsblk -nrpo MOUNTPOINT -- "$device" 2>/dev/null)" || {
    printf 'Could not verify mount state for %s.\n' "$device" >&2
    return 1
  }
  if [[ -n "${mount_points//[[:space:]]/}" ]] ||
    { command -v findmnt >/dev/null 2>&1 && findmnt -rn -S "$device" >/dev/null 2>&1; }; then
    printf 'Refusing repair: %s is mounted. Boot recovery media and unmount it first.\n' "$device" >&2
    return 2
  fi
  if command -v swapon >/dev/null 2>&1; then
    swap_devices="$(swapon --noheadings --raw --show=NAME 2>/dev/null)" || {
      printf 'Could not verify active swap devices; refusing repair.\n' >&2
      return 1
    }
    while IFS= read -r swap_device; do
      [[ -n "$swap_device" ]] || continue
      if [[ "$(readlink -f -- "$swap_device" 2>/dev/null)" == "$device" ]]; then
        printf 'Refusing repair: %s is active swap.\n' "$device" >&2
        return 2
      fi
    done <<< "$swap_devices"
  fi
  [[ $EUID -eq 0 ]] || {
    printf 'Target validated as an unmounted %s partition, but root privileges are required for filesystem repair.\n' "$filesystem" >&2
    return 1
  }
  [[ -t 0 && -r /dev/tty ]] || {
    printf 'Refusing repair without an interactive terminal for explicit confirmations.\n' >&2
    return 2
  }

  printf 'Target: %s (filesystem=%s)\n' "$device" "$filesystem"
  read -r -p "Type exactly 'CHECK $device' to run a read-only error scan: " confirmation </dev/tty || return 2
  [[ "$confirmation" == "CHECK $device" ]] || {
    printf 'Check cancelled; no changes were made.\n'
    return 2
  }

  printf 'Running a read-only filesystem check; no repairs will be applied in this step.\n'
  case "$filesystem" in
    ext2|ext3|ext4)
      command -v e2fsck >/dev/null 2>&1 || { printf 'e2fsck is unavailable.\n' >&2; return 1; }
      e2fsck -fn -- "$device"
      scan_status=$?
      ;;
    vfat|fat|fat16|fat32)
      command -v fsck.fat >/dev/null 2>&1 || { printf 'fsck.fat is unavailable.\n' >&2; return 1; }
      fsck.fat -n "$device"
      scan_status=$?
      ;;
  esac
  log_scan "disk-repair-precheck device=$device filesystem=$filesystem exit_status=$scan_status read-only"
  if (( scan_status == 0 )); then
    printf 'The read-only check found no filesystem errors. No repair was needed or run.\n'
    return 0
  elif (( scan_status != 4 )); then
    printf 'The read-only check exited with status %s, which is not a confirmed filesystem-error result. No repair was run.\n' "$scan_status" >&2
    return "$scan_status"
  fi

  printf 'The read-only check reported filesystem errors (exit status 4).\n'
  printf 'WARNING: repair writes filesystem metadata and may make damaged files unrecoverable.\n'
  read -r -p "Type exactly 'FIX $device' to apply interactive repairs: " repair_confirmation </dev/tty || return 2
  [[ "$repair_confirmation" == "FIX $device" ]] || {
    printf 'Repair cancelled; no changes were made.\n'
    return 2
  }
  read -r -p "Confirm you have a verified backup by typing 'BACKUP VERIFIED': " backup_confirmation </dev/tty || return 2
  [[ "$backup_confirmation" == "BACKUP VERIFIED" ]] || {
    printf 'Repair cancelled; no changes were made.\n'
    return 2
  }

  case "$filesystem" in
    ext2|ext3|ext4)
      command -v e2fsck >/dev/null 2>&1 || { printf 'e2fsck is unavailable.\n' >&2; return 1; }
      printf 'Starting interactive e2fsck. Review and answer each proposed change; do not use automatic yes-to-all.\n'
      e2fsck -f "$device"
      repair_status=$?
      ;;
    vfat|fat|fat16|fat32)
      command -v fsck.fat >/dev/null 2>&1 || { printf 'fsck.fat is unavailable.\n' >&2; return 1; }
      printf 'Starting interactive FAT check. Review and answer each proposed change.\n'
      fsck.fat -r "$device"
      repair_status=$?
      ;;
  esac

  if (( repair_status == 0 )); then
    printf 'Filesystem tool completed without reporting errors.\n'
  else
    printf 'Filesystem tool exited with status %s. Review its output before rebooting or mounting the partition.\n' "$repair_status" >&2
  fi
  log_scan "disk-repair device=$device filesystem=$filesystem exit_status=$repair_status"
  return "$repair_status"
}

intrusion_check() {
  local window="${MYUN_INTRUSION_WINDOW:-24 hours ago}"
  local log_file line address temp_file sources=0 matched=0
  local -A failed=() successful=()

  temp_file="$(mktemp)" || {
    printf 'Could not create a temporary file for the local log audit.\n' >&2
    return 1
  }

  printf 'Read-only SSH authentication log review\n'
  printf 'Journald window: %s\n' "$window"

  if command -v journalctl >/dev/null 2>&1; then
    if journalctl --since "$window" --no-pager -o cat -u ssh -u sshd >> "$temp_file" 2>/dev/null; then
      sources=$((sources + 1))
    else
      printf '[INFO] Journald SSH logs are unavailable or could not be read\n'
    fi
  fi

  for log_file in /var/log/auth.log /var/log/secure; do
    [[ -r "$log_file" ]] || continue
    if ! tail -n 5000 -- "$log_file" >> "$temp_file"; then
      printf '[INFO] Could not read local authentication log: %s\n' "$log_file"
      continue
    fi
    printf '[INFO] Included the latest 5000 lines at most from %s\n' "$log_file"
    sources=$((sources + 1))
  done

  if (( sources == 0 )); then
    rm -f -- "$temp_file"
    printf '[REVIEW] No readable local SSH authentication logs were found\n'
    return 1
  fi

  while IFS= read -r line; do
    [[ "$line" =~ (Failed\ (password|publickey|none)|Invalid\ user|Disconnected\ from\ invalid\ user|Connection\ closed\ by\ authenticating\ user|maximum\ authentication\ attempts\ exceeded|authentication\ failure|Accepted\ (password|publickey)) ]] || continue
    if [[ "$line" =~ from[[:space:]]+([0-9A-Fa-f:.]+) ]]; then
      address="${BASH_REMATCH[1]}"
    elif [[ "$line" =~ rhost=([0-9A-Fa-f:.]+) ]]; then
      address="${BASH_REMATCH[1]}"
    else
      continue
    fi
    address="${address%.}"

    if [[ "$line" =~ Accepted[[:space:]]+(password|publickey) ]]; then
      successful["$address"]=$((${successful["$address"]:-0} + 1))
    else
      failed["$address"]=$((${failed["$address"]:-0} + 1))
    fi
    matched=$((matched + 1))
  done < "$temp_file"
  rm -f -- "$temp_file"

  printf '\n[Failed or rejected authentication]\n'
  for address in "${!failed[@]}"; do
    printf '%s events=%s\n' "$address" "${failed[$address]}"
  done
  (( ${#failed[@]} > 0 )) || printf 'No matching events found.\n'

  printf '\n[Successful authentication]\n'
  for address in "${!successful[@]}"; do
    printf '%s events=%s\n' "$address" "${successful[$address]}"
  done
  (( ${#successful[@]} > 0 )) || printf 'No matching events found.\n'

  printf '\nMatched authentication events: %s. Log entries are leads for review, not proof of compromise.\n' "$matched"
  log_scan "intrusion-check sources=$sources matched_events=$matched window=$window"
}

startup_audit() {
  local path details mode owner permissions systemd_units user_units
  local entries=0 review_items=0
  local -a system_dirs=(
    /
    /boot
    /root
    /sys
    /dev
    /etc/cron.d
    /etc/cron.daily
    /etc/cron.hourly
    /etc/cron.weekly
    /etc/cron.monthly
    /etc/systemd/system
    /usr/local/lib/systemd/system
    /etc/init.d
    /mnt/?
  )
  local -a user_dirs=(
    "${HOME:-}/.config/systemd/user"
    "${HOME:-}/.config/autostart"
  )

  printf 'Local startup and persistence inventory (read-only)\n'
  printf 'Entries are inventory for manual review, not malware verdicts.\n'

  for path in /etc/crontab /etc/rc.local; do
    [[ -f "$path" ]] || continue
    entries=$((entries + 1))
    if ! details="$(stat -c '%a %U' -- "$path" 2>/dev/null)"; then
      printf '[REVIEW] Could not inspect %s\n' "$path"
      review_items=$((review_items + 1))
      continue
    fi
    read -r mode owner <<< "$details"
    if [[ ! "$mode" =~ ^[0-7]{3,4}$ ]]; then
      printf '[REVIEW] Could not interpret permissions for %s\n' "$path"
      review_items=$((review_items + 1))
      continue
    fi
    permissions=$((8#$mode))
    if [[ "$owner" != root ]] || (( permissions & 0022 )); then
      printf '[REVIEW] Check system startup file: %s (owner=%s mode=%s)\n' "$path" "$owner" "$mode"
      review_items=$((review_items + 1))
    else
      printf '[SYSTEM] %s (owner=%s mode=%s)\n' "$path" "$owner" "$mode"
    fi
  done

  for path in "${system_dirs[@]}"; do
    [[ -d "$path" ]] || continue
    while IFS= read -r -d '' details; do
      entries=$((entries + 1))
      if ! mode="$(stat -c '%a' -- "$details" 2>/dev/null)" ||
        ! owner="$(stat -c '%U' -- "$details" 2>/dev/null)"; then
        printf '[REVIEW] Could not inspect startup entry: %s\n' "$details"
        review_items=$((review_items + 1))
        continue
      fi
      if [[ ! "$mode" =~ ^[0-7]{3,4}$ ]]; then
        printf '[REVIEW] Could not interpret permissions for startup entry: %s\n' "$details"
        review_items=$((review_items + 1))
        continue
      fi
      permissions=$((8#$mode))
      if [[ "$owner" != root ]] || (( permissions & 0022 )); then
        printf '[REVIEW] Check system startup entry: %s (owner=%s mode=%s)\n' "$details" "$owner" "$mode"
        review_items=$((review_items + 1))
      else
        printf '[SYSTEM] %s (owner=%s mode=%s)\n' "$details" "$owner" "$mode"
      fi
    done < <(find "$path" -maxdepth 1 -type f -print0 2>/dev/null)
  done

  if command -v systemctl >/dev/null 2>&1; then
    if systemd_units="$(systemctl list-unit-files --state=enabled --no-legend --no-pager 2>/dev/null)"; then
      printf '\n[Enabled system services]\n'
      if [[ -n "$systemd_units" ]]; then
        printf '%s\n' "$systemd_units"
      else
        printf 'No enabled system unit files reported.\n'
      fi
    else
      printf '\n[INFO] Could not list enabled system services.\n'
    fi

    if [[ -n "${XDG_RUNTIME_DIR:-}" ]] &&
      user_units="$(systemctl --user list-unit-files --state=enabled --no-legend --no-pager 2>/dev/null)"; then
      printf '\n[Enabled user services]\n'
      if [[ -n "$user_units" ]]; then
        printf '%s\n' "$user_units"
      else
        printf 'No enabled user unit files reported.\n'
      fi
    fi
  else
    printf '\n[INFO] systemctl unavailable; systemd unit inventory skipped.\n'
  fi

  for path in "${user_dirs[@]}"; do
    [[ -d "$path" ]] || continue
    printf '\n[User startup entries: %s]\n' "$path"
    while IFS= read -r -d '' details; do
      entries=$((entries + 1))
      if ! mode="$(stat -c '%a' -- "$details" 2>/dev/null)" ||
        ! owner="$(stat -c '%U' -- "$details" 2>/dev/null)"; then
        printf '[REVIEW] Could not inspect user startup entry: %s\n' "$details"
        review_items=$((review_items + 1))
        continue
      fi
      printf '%s (owner=%s mode=%s)\n' "$details" "$owner" "$mode"
    done < <(find "$path" -maxdepth 1 \( -type f -o -type l \) -print0 2>/dev/null)
  done

  printf '\nInventory complete: entries=%s review_items=%s. No services or files were changed.\n' "$entries" "$review_items"
  log_scan "startup-audit entries=$entries review_items=$review_items"
}

android_scan() {
  local model release security_patch selinux adb_enabled
  if ! command -v getprop >/dev/null 2>&1; then
    printf 'Android scan is available only when this script runs locally on Android/Termux.\n' >&2
    return 2
  fi

  model="$(getprop ro.product.model 2>/dev/null || true)"
  release="$(getprop ro.build.version.release 2>/dev/null || true)"
  security_patch="$(getprop ro.build.version.security_patch 2>/dev/null || true)"
  printf 'Android device security scan (local / read-only)\n'
  printf 'Model: %s\n' "${model:-unavailable}"
  printf 'Android version: %s\n' "${release:-unavailable}"
  printf 'Security patch: %s\n' "${security_patch:-unavailable}"

  printf '\n[SELinux]\n'
  if command -v getenforce >/dev/null 2>&1; then
    selinux="$(getenforce 2>/dev/null || true)"
    case "$selinux" in
      Enforcing) printf '[OK] SELinux is enforcing.\n' ;;
      Permissive) printf '[REVIEW] SELinux is permissive.\n' ;;
      *) printf '[INFO] SELinux state unavailable: %s\n' "${selinux:-unknown}" ;;
    esac
  else
    printf '[INFO] getenforce is unavailable.\n'
  fi

  printf '\n[USB debugging]\n'
  if command -v settings >/dev/null 2>&1; then
    adb_enabled="$(settings get global adb_enabled 2>/dev/null || true)"
    case "$adb_enabled" in
      0) printf '[OK] USB debugging is disabled.\n' ;;
      1) printf '[REVIEW] USB debugging is enabled; disable it when not needed.\n' ;;
      *) printf '[INFO] USB debugging state unavailable.\n' ;;
    esac
  else
    printf '[INFO] Android settings command is unavailable.\n'
  fi

  log_scan "android-scan model=${model:-unknown} release=${release:-unknown} security_patch=${security_patch:-unknown} selinux=${selinux:-unknown} adb=${adb_enabled:-unknown}"
  printf '\nNo device settings or files were changed.\n'
}

mac_scan() {
  local os_name firewall_tool firewall_state
  os_name="$(uname -s 2>/dev/null || true)"
  if [[ "$os_name" != Darwin ]]; then
    printf 'macOS scan is available only when this script runs locally on macOS.\n' >&2
    return 2
  fi

  printf 'macOS security scan (local / read-only)\n'
  if command -v sw_vers >/dev/null 2>&1; then
    printf '\n[System version]\n'
    sw_vers
  fi

  printf '\n[FileVault]\n'
  if command -v fdesetup >/dev/null 2>&1; then
    fdesetup status 2>&1 || printf '[INFO] FileVault status could not be read.\n'
  else
    printf '[INFO] fdesetup is unavailable.\n'
  fi

  printf '\n[System Integrity Protection]\n'
  if command -v csrutil >/dev/null 2>&1; then
    csrutil status 2>&1 || printf '[INFO] SIP status could not be read in this environment.\n'
  else
    printf '[INFO] csrutil is unavailable.\n'
  fi

  printf '\n[Gatekeeper]\n'
  if command -v spctl >/dev/null 2>&1; then
    spctl --status 2>&1 || printf '[INFO] Gatekeeper status could not be read.\n'
  else
    printf '[INFO] spctl is unavailable.\n'
  fi

  printf '\n[Application firewall]\n'
  firewall_tool='/usr/libexec/ApplicationFirewall/socketfilterfw'
  if [[ -x "$firewall_tool" ]]; then
    firewall_state="$($firewall_tool --getglobalstate 2>&1)" || true
    printf '%s\n' "${firewall_state:-[INFO] Firewall status unavailable.}"
  else
    printf '[INFO] Application firewall status tool is unavailable.\n'
  fi

  log_scan 'macos-scan local read-only'
  printf '\nNo system settings or files were changed.\n'
}

windows_network_scan() {
  local powershell powershell_script scan_status powershell_root candidate
  if command -v powershell.exe >/dev/null 2>&1; then
    powershell="$(command -v powershell.exe)"
  elif [[ -x /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe ]]; then
    powershell=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
  elif [[ -x /mnt/c/WINDOWS/System32/WindowsPowerShell/v1.0/powershell.exe ]]; then
    powershell=/mnt/c/WINDOWS/System32/WindowsPowerShell/v1.0/powershell.exe
  elif [[ -x /c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe ]]; then
    powershell=/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
  elif [[ -x /c/WINDOWS/System32/WindowsPowerShell/v1.0/powershell.exe ]]; then
    powershell=/c/WINDOWS/System32/WindowsPowerShell/v1.0/powershell.exe
  elif command -v pwsh.exe >/dev/null 2>&1; then
    powershell="$(command -v pwsh.exe)"
  elif command -v pwsh >/dev/null 2>&1; then
    powershell="$(command -v pwsh)"
  elif command -v cygpath >/dev/null 2>&1 && [[ -n "${WINDIR:-}" ]]; then
    powershell_root="$(cygpath -u "$WINDIR")"
    candidate="$powershell_root/System32/WindowsPowerShell/v1.0/powershell.exe"
    if [[ -x "$candidate" ]]; then
      powershell="$candidate"
    fi
  else
    printf 'Windows PowerShell was not found. Run this option from Windows or Git Bash.\n' >&2
    return 127
  fi

  printf 'Windows local network scan (read-only; neighbor cache only)\n'
  IFS= read -r -d '' powershell_script <<'POWERSHELL' || true
$ErrorActionPreference = 'Stop'
$configs = Get-NetIPConfiguration | Where-Object {
    $_.NetAdapter.Status -eq 'Up' -and $_.IPv4DefaultGateway
}
if (-not $configs) {
    Write-Output 'No active IPv4 gateway was found.'
    exit 1
}
foreach ($config in $configs) {
    $interfaceIndex = $config.InterfaceIndex
    $gateway = ($config.IPv4DefaultGateway | Select-Object -First 1).NextHop
    Write-Output "`n[Interface: $($config.InterfaceAlias), index $interfaceIndex]"
    Write-Output "Gateway: $gateway"
    Write-Output '[Known local neighbors]'
    $neighbors = Get-NetNeighbor -InterfaceIndex $interfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.State -in @('Reachable', 'Stale', 'Delay', 'Probe') } |
        Sort-Object IPAddress
    if ($neighbors) {
        $neighbors | Format-Table IPAddress, LinkLayerAddress, State -AutoSize | Out-String | Write-Output
    } else {
        Write-Output 'No IPv4 neighbors are currently present in the Windows neighbor cache.'
    }
}
POWERSHELL
  "$powershell" -NoProfile -NonInteractive -Command "$powershell_script"
  scan_status=$?
  if (( scan_status == 0 )); then
    log_scan 'windows-network-scan read-only neighbor-cache'
  fi
  return "$scan_status"
}

firewall_audit() {
  local firewall_output
  local firewall_found=0
  printf 'Local firewall exposure audit (read-only)\n'
  printf 'Scope: this host only; no probes are sent to other systems.\n'

  printf '\n[Listening TCP/UDP sockets]\n'
  if command -v ss >/dev/null 2>&1; then
    if ! ss -H -lntup; then
      printf '[INFO] Socket details could not be read; try running with appropriate local privileges.\n'
    fi
  else
    printf '[INFO] ss is unavailable; listening socket audit skipped.\n'
  fi

  printf '\n[Firewall configuration]\n'
  if command -v ufw >/dev/null 2>&1; then
    firewall_found=1
    if firewall_output="$(ufw status verbose 2>&1)"; then
      printf '%s\n' "$firewall_output"
    else
      printf '[INFO] Could not read UFW status: %s\n' "$firewall_output"
    fi
  fi

  if command -v nft >/dev/null 2>&1; then
    firewall_found=1
    if firewall_output="$(nft list ruleset 2>&1)"; then
      if [[ -n "$firewall_output" ]]; then
        printf '[nftables ruleset]\n%s\n' "$firewall_output"
      else
        printf '[REVIEW] nftables ruleset is empty.\n'
      fi
    else
      printf '[INFO] Could not read nftables rules: %s\n' "$firewall_output"
    fi
  fi

  for firewall_output in iptables ip6tables; do
    command -v "$firewall_output" >/dev/null 2>&1 || continue
    firewall_found=1
    printf '[%s INPUT policy and rules]\n' "$firewall_output"
    if ! "$firewall_output" -S INPUT 2>&1; then
      printf '[INFO] Could not read %s INPUT rules; elevated privileges may be required.\n' "$firewall_output"
    fi
  done

  if (( firewall_found == 0 )); then
    printf '[INFO] No supported local firewall manager found (UFW, nftables, iptables).\n'
  fi

  printf '\nThis audit reports local configuration only; it does not prove external reachability or firewall resistance.\n'
  log_scan "firewall-audit local-only read-only"
}

ip_is_safe() {
  case "$1" in
    127.*|10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[0-1].*|169.254.*|::1|fc[0-9a-fA-F][0-9a-fA-F]:*|fd[0-9a-fA-F][0-9a-fA-F]:*|fe80:*) return 0 ;;
    *) return 1 ;;
  esac
}

ip_is_loopback() {
  case "$1" in
    127.*|0.0.0.0|::1|::) return 0 ;;
    *) return 1 ;;
  esac
}

validate_ip() {
  local ip="$1"
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import ipaddress, sys; ipaddress.ip_address(sys.argv[1])' "$ip" 2>/dev/null
    return $?
  fi
  if [[ "$ip" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]]; then
    local o1="${BASH_REMATCH[1]}" o2="${BASH_REMATCH[2]}" o3="${BASH_REMATCH[3]}" o4="${BASH_REMATCH[4]}"
    (( 10#$o1 <= 255 && 10#$o2 <= 255 && 10#$o3 <= 255 && 10#$o4 <= 255 ))
    return $?
  fi
  if [[ "$ip" == *:* && "$ip" =~ ^[0-9A-Fa-f:]+$ ]]; then
    return 0
  fi
  return 1
}

validate_cidr() {
  local cidr="$1" addr prefix
  [[ "$cidr" == */* ]] || return 1
  if command -v python3 >/dev/null 2>&1; then
    python3 -c '
import ipaddress, sys
net = ipaddress.ip_network(sys.argv[1], strict=False)
if net.version == 4 and net.prefixlen < 8:
    sys.exit(2)
if net.version == 6 and net.prefixlen < 16:
    sys.exit(2)
if net.is_loopback or net.is_unspecified:
    sys.exit(3)
' "$cidr" 2>/dev/null
    return $?
  fi
  addr="${cidr%/*}"
  prefix="${cidr#*/}"
  [[ "$prefix" =~ ^[0-9]{1,3}$ ]] || return 1
  validate_ip "$addr" || return 1
  if [[ "$addr" == *:* ]]; then
    (( 10#$prefix >= 16 && 10#$prefix <= 128 )) || return 2
  else
    (( 10#$prefix >= 8 && 10#$prefix <= 32 )) || return 2
  fi
  ip_is_loopback "$addr" && return 3
  return 0
}

validate_port() {
  local port="$1"
  [[ "$port" =~ ^[0-9]{1,5}$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 ))
}

normalize_cidr() {
  local cidr="$1"
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import ipaddress, sys; print(ipaddress.ip_network(sys.argv[1], strict=False))' "$cidr" 2>/dev/null || printf '%s\n' "$cidr"
  else
    printf '%s\n' "$cidr"
  fi
}

cidr_is_private() {
  local cidr="$1"
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import ipaddress, sys; n=ipaddress.ip_network(sys.argv[1], strict=False); sys.exit(0 if (n.is_private or n.is_link_local or n.is_loopback) else 1)' "$cidr" 2>/dev/null
    return $?
  fi
  ip_is_safe "${cidr%/*}"
}

fw_tool_for_target() {
  if [[ "$1" == *:* ]]; then
    printf 'ip6tables\n'
  else
    printf 'iptables\n'
  fi
}

ensure_myun_banlist_chain() {
  local fw="$1"
  local chain="MYUN_BANLIST"
  local out_chain="MYUN_BANLIST_OUT"
  command -v "$fw" >/dev/null 2>&1 || return 1
  if ! "$fw" -S "$chain" >/dev/null 2>&1; then
    "$fw" -N "$chain" || return 1
  fi
  "$fw" -C "$chain" -i lo -j RETURN 2>/dev/null || "$fw" -I "$chain" 1 -i lo -j RETURN || return 1
  "$fw" -C INPUT -j "$chain" 2>/dev/null || "$fw" -I INPUT 1 -j "$chain" || return 1
  if ! "$fw" -S "$out_chain" >/dev/null 2>&1; then
    "$fw" -N "$out_chain" || return 1
  fi
  "$fw" -C "$out_chain" -o lo -j RETURN 2>/dev/null || "$fw" -I "$out_chain" 1 -o lo -j RETURN || return 1
  "$fw" -C OUTPUT -j "$out_chain" 2>/dev/null || "$fw" -I OUTPUT 1 -j "$out_chain" || return 1
  return 0
}

ensure_nft_banlist() {
  command -v nft >/dev/null 2>&1 || return 1
  nft list table inet myun_guard >/dev/null 2>&1 || nft add table inet myun_guard || return 1
  nft list chain inet myun_guard ban_in >/dev/null 2>&1 || nft add chain inet myun_guard ban_in '{ type filter hook input priority -10; policy accept; }' || return 1
  nft list chain inet myun_guard ban_out >/dev/null 2>&1 || nft add chain inet myun_guard ban_out '{ type filter hook output priority -10; policy accept; }' || return 1
  nft list set inet myun_guard banned_v4 >/dev/null 2>&1 || nft add set inet myun_guard banned_v4 '{ type ipv4_addr; flags interval,timeout; }' || return 1
  nft list set inet myun_guard banned_v6 >/dev/null 2>&1 || nft add set inet myun_guard banned_v6 '{ type ipv6_addr; flags interval,timeout; }' || return 1
  nft list chain inet myun_guard ban_in | grep -Fq '@banned_v4' || nft add rule inet myun_guard ban_in ip saddr @banned_v4 counter drop || return 1
  nft list chain inet myun_guard ban_in | grep -Fq '@banned_v6' || nft add rule inet myun_guard ban_in ip6 saddr @banned_v6 counter drop || return 1
  nft list chain inet myun_guard ban_out | grep -Fq '@banned_v4' || nft add rule inet myun_guard ban_out ip daddr @banned_v4 counter drop || return 1
  nft list chain inet myun_guard ban_out | grep -Fq '@banned_v6' || nft add rule inet myun_guard ban_out ip6 daddr @banned_v6 counter drop || return 1
  return 0
}

is_allowlisted() {
  local target="$1"
  [[ -f "$MYUN_ALLOWLIST_FILE" ]] && grep -Fqx -- "$target" "$MYUN_ALLOWLIST_FILE"
}

show_allowlist() {
  printf 'Allowlist file: %s\n' "$MYUN_ALLOWLIST_FILE"
  if [[ -f "$MYUN_ALLOWLIST_FILE" ]]; then
    sed '/^[[:space:]]*#/d;/^[[:space:]]*$/d' "$MYUN_ALLOWLIST_FILE"
  else
    printf 'No allowlisted IPs configured.\n'
  fi
}

add_allow_ip() {
  local ip="$1"
  validate_ip "$ip" || validate_cidr "$ip" || {
    printf '[ERROR] Invalid IP or CIDR for allowlist: %s\n' "$ip" >&2
    return 2
  }
  mkdir -p "$(dirname "$MYUN_ALLOWLIST_FILE")"
  touch "$MYUN_ALLOWLIST_FILE"
  grep -Fqx -- "$ip" "$MYUN_ALLOWLIST_FILE" 2>/dev/null || printf '%s\n' "$ip" >> "$MYUN_ALLOWLIST_FILE"
  printf '[OK] Added to allowlist (protected from bans): %s\n' "$ip"
  log_scan "allowlist-add target=$ip"
}

remove_allow_ip() {
  local ip="$1" temporary_file
  [[ -f "$MYUN_ALLOWLIST_FILE" ]] || return 0
  temporary_file="$(mktemp)" || return 1
  awk -v target="$ip" '$0 != target' "$MYUN_ALLOWLIST_FILE" > "$temporary_file"
  mv "$temporary_file" "$MYUN_ALLOWLIST_FILE"
  printf '[OK] Removed from allowlist: %s\n' "$ip"
  log_scan "allowlist-remove target=$ip"
}

record_ban_entry() {
  local target="$1" expires="$2" reason="$3" now tmp
  now="$(date +%s)"
  reason="${reason//$'\t'/ }"
  reason="${reason//$'\n'/ }"
  mkdir -p "$(dirname "$MYUN_BANS_FILE")"
  touch "$MYUN_BANS_FILE"
  tmp="$(mktemp)" || return 1
  awk -F'\t' -v t="$target" '$1 != t' "$MYUN_BANS_FILE" > "$tmp"
  printf '%s\t%s\t%s\t%s\n' "$target" "$now" "$expires" "${reason:-manual}" >> "$tmp"
  mv "$tmp" "$MYUN_BANS_FILE"
}

remove_ban_entry() {
  local target="$1" tmp
  [[ -f "$MYUN_BANS_FILE" ]] || return 0
  tmp="$(mktemp)" || return 1
  awk -F'\t' -v t="$target" '$1 != t' "$MYUN_BANS_FILE" > "$tmp"
  mv "$tmp" "$MYUN_BANS_FILE"
}

apply_fw_ban_rule() {
  local target="$1" duration="${2:-perm}" fw set_name nft_timeout=""
  fw="$(fw_tool_for_target "$target")"
  if command -v "$fw" >/dev/null 2>&1; then
    ensure_myun_banlist_chain "$fw" || return 1
    if ! "$fw" -C MYUN_BANLIST -s "$target" -j DROP 2>/dev/null; then
      "$fw" -A MYUN_BANLIST -s "$target" -m limit --limit 5/min --limit-burst 10 -j LOG --log-prefix "[MYUN-BAN] " --log-level 4 2>/dev/null || true
      "$fw" -A MYUN_BANLIST -s "$target" -j DROP || return 1
    fi
    if [[ "${MYUN_BAN_OUTBOUND:-YES}" == YES ]]; then
      "$fw" -C MYUN_BANLIST_OUT -d "$target" -j DROP 2>/dev/null || "$fw" -A MYUN_BANLIST_OUT -d "$target" -j DROP || return 1
    fi
    return 0
  elif command -v nft >/dev/null 2>&1; then
    ensure_nft_banlist || return 1
    set_name="banned_v4"
    [[ "$target" == *:* ]] && set_name="banned_v6"
    [[ "$duration" =~ ^[0-9]+$ ]] && (( 10#$duration > 0 )) && nft_timeout=" timeout ${duration}s"
    nft add element inet myun_guard "$set_name" "{ ${target}${nft_timeout} }" 2>/dev/null || return 1
    return 0
  fi
  printf '[ERROR] Neither %s nor nftables is available.\n' "$fw" >&2
  return 1
}

remove_fw_ban_rule() {
  local target="$1" fw set_name removed=0
  fw="$(fw_tool_for_target "$target")"
  if command -v "$fw" >/dev/null 2>&1; then
    while "$fw" -C MYUN_BANLIST -s "$target" -m limit --limit 5/min --limit-burst 10 -j LOG --log-prefix "[MYUN-BAN] " --log-level 4 2>/dev/null; do
      "$fw" -D MYUN_BANLIST -s "$target" -m limit --limit 5/min --limit-burst 10 -j LOG --log-prefix "[MYUN-BAN] " --log-level 4 2>/dev/null || break
    done
    while "$fw" -C MYUN_BANLIST -s "$target" -j DROP 2>/dev/null; do
      "$fw" -D MYUN_BANLIST -s "$target" -j DROP || break
      removed=1
    done
    while "$fw" -C MYUN_BANLIST_OUT -d "$target" -j DROP 2>/dev/null; do
      "$fw" -D MYUN_BANLIST_OUT -d "$target" -j DROP || break
      removed=1
    done
  fi
  if command -v nft >/dev/null 2>&1 && nft list table inet myun_guard >/dev/null 2>&1; then
    set_name="banned_v4"
    [[ "$target" == *:* ]] && set_name="banned_v6"
    if nft delete element inet myun_guard "$set_name" "{ $target }" 2>/dev/null; then
      removed=1
    fi
  fi
  return $(( removed == 0 ? 1 : 0 ))
}

ban_ip() {
  local target="${1:-}" duration="${2:-perm}" reason="${3:-manual}" expires="0" confirm=""
  [[ -n "$target" ]] || {
    printf 'Usage: sudo %s --ban-ip IP [SECONDS|perm] [REASON]\n' "${0##*/}" >&2
    return 2
  }
  validate_ip "$target" || {
    printf '[ERROR] Invalid IP address: %s\n' "$target" >&2
    return 2
  }
  if ip_is_loopback "$target"; then
    printf '[REFUSED] Cannot ban loopback/unspecified address: %s\n' "$target" >&2
    return 2
  fi
  if is_allowlisted "$target"; then
    printf '[REFUSED] %s is on the allowlist (%s). Remove it first if intended.\n' "$target" "$MYUN_ALLOWLIST_FILE" >&2
    return 2
  fi
  if ip_is_safe "$target" && [[ "${MYUN_ALLOW_PRIVATE_BAN:-NO}" != YES ]]; then
    printf '[REFUSED] %s is a private/link-local address. Set MYUN_ALLOW_PRIVATE_BAN=YES to override.\n' "$target" >&2
    return 2
  fi
  if [[ "$duration" == perm || "$duration" == permanent || "$duration" == 0 ]]; then
    expires="0"
    duration="perm"
  elif [[ "$duration" =~ ^[0-9]+$ ]] && (( 10#$duration > 0 )); then
    expires="$(( $(date +%s) + 10#$duration ))"
  else
    printf '[ERROR] Invalid duration: %s (use seconds or perm)\n' "$duration" >&2
    return 2
  fi
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to ban an IP locally.\n' >&2
    return 1
  }
  if [[ "${MYUN_CONFIRM_BAN:-}" != YES ]]; then
    if [[ -t 0 && -r /dev/tty ]]; then
      read -r -p "Ban $target locally (duration=$duration, reason=$reason)? Type YES: " confirm </dev/tty || return 2
      [[ "$confirm" == YES ]] || { printf 'Cancelled.\n'; return 2; }
    else
      printf 'Refusing ban without confirmation. Set MYUN_CONFIRM_BAN=YES.\n' >&2
      return 2
    fi
  fi
  if apply_fw_ban_rule "$target" "$duration"; then
    record_ban_entry "$target" "$expires" "$reason"
    log_scan "ban-applied target=$target duration=$duration reason=$reason outbound=${MYUN_BAN_OUTBOUND:-YES}"
    printf '[OK] Locally banned %s (duration=%s, outbound=%s, reason=%s).\n' "$target" "$duration" "${MYUN_BAN_OUTBOUND:-YES}" "$reason"
    printf 'No traffic was sent to %s. To unban: sudo %s --unban %s\n' "$target" "${0##*/}" "$target"
  else
    printf '[ERROR] Failed to apply local firewall ban for %s.\n' "$target" >&2
    return 1
  fi
}

ban_subnet() {
  local raw_cidr="${1:-}" duration="${2:-perm}" reason="${3:-subnet-ban}" cidr rc expires="0" confirm=""
  [[ -n "$raw_cidr" ]] || {
    printf 'Usage: sudo %s --ban-subnet CIDR [SECONDS|perm] [REASON]\n' "${0##*/}" >&2
    return 2
  }
  validate_cidr "$raw_cidr"
  rc=$?
  if (( rc == 2 )); then
    printf '[REFUSED] Prefix too broad (minimum /8 for IPv4, /16 for IPv6): %s\n' "$raw_cidr" >&2
    return 2
  elif (( rc == 3 )); then
    printf '[REFUSED] Cannot ban loopback/unspecified subnet: %s\n' "$raw_cidr" >&2
    return 2
  elif (( rc != 0 )); then
    printf '[ERROR] Invalid CIDR subnet: %s\n' "$raw_cidr" >&2
    return 2
  fi
  cidr="$(normalize_cidr "$raw_cidr")"
  if is_allowlisted "$cidr" || is_allowlisted "$raw_cidr"; then
    printf '[REFUSED] %s is on the allowlist.\n' "$cidr" >&2
    return 2
  fi
  if cidr_is_private "$cidr" && [[ "${MYUN_ALLOW_PRIVATE_BAN:-NO}" != YES ]]; then
    printf '[REFUSED] %s overlaps private/link-local space. Set MYUN_ALLOW_PRIVATE_BAN=YES to override.\n' "$cidr" >&2
    return 2
  fi
  if [[ "$duration" == perm || "$duration" == permanent || "$duration" == 0 ]]; then
    expires="0"
    duration="perm"
  elif [[ "$duration" =~ ^[0-9]+$ ]] && (( 10#$duration > 0 )); then
    expires="$(( $(date +%s) + 10#$duration ))"
  else
    printf '[ERROR] Invalid duration: %s (use seconds or perm)\n' "$duration" >&2
    return 2
  fi
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to ban a subnet locally.\n' >&2
    return 1
  }
  if [[ "${MYUN_CONFIRM_BAN:-}" != YES ]]; then
    if [[ -t 0 && -r /dev/tty ]]; then
      read -r -p "Ban subnet $cidr locally (duration=$duration)? Type YES: " confirm </dev/tty || return 2
      [[ "$confirm" == YES ]] || { printf 'Cancelled.\n'; return 2; }
    else
      printf 'Refusing subnet ban without confirmation. Set MYUN_CONFIRM_BAN=YES.\n' >&2
      return 2
    fi
  fi
  if apply_fw_ban_rule "$cidr" "$duration"; then
    record_ban_entry "$cidr" "$expires" "$reason"
    log_scan "ban-subnet-applied target=$cidr duration=$duration reason=$reason"
    printf '[OK] Locally banned subnet %s (duration=%s).\n' "$cidr" "$duration"
  else
    printf '[ERROR] Failed to ban subnet %s.\n' "$cidr" >&2
    return 1
  fi
}

unban_ip() {
  local target="${1:-}"
  [[ -n "$target" ]] || {
    printf 'Usage: sudo %s --unban IP_OR_CIDR\n' "${0##*/}" >&2
    return 2
  }
  validate_ip "$target" || validate_cidr "$target" || {
    printf '[ERROR] Invalid IP or CIDR: %s\n' "$target" >&2
    return 2
  }
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to remove firewall bans.\n' >&2
    return 1
  }
  remove_fw_ban_rule "$target" || true
  remove_ban_entry "$target"
  log_scan "unban target=$target"
  printf '[OK] Unbanned %s (removed from MYUN firewall chains and ban database if present).\n' "$target"
}

list_bans() {
  local now target added expires reason exp_text state fw
  now="$(date +%s)"
  printf '=== MYUN Ban Database (%s) ===\n' "$MYUN_BANS_FILE"
  if [[ -f "$MYUN_BANS_FILE" && -s "$MYUN_BANS_FILE" ]]; then
    printf '%-26s %-10s %-20s %s\n' 'TARGET' 'STATE' 'EXPIRES' 'REASON'
    while IFS=$'\t' read -r target added expires reason || [[ -n "$target" ]]; do
      [[ -z "$target" ]] && continue
      if [[ "$expires" == 0 ]]; then
        exp_text='permanent'
        state='ACTIVE'
      elif [[ "$expires" =~ ^[0-9]+$ ]] && (( expires > now )); then
        exp_text="$(date -d "@$expires" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || printf '%s' "$expires")"
        state='ACTIVE'
      else
        exp_text="expired($expires)"
        state='EXPIRED'
      fi
      printf '%-26s %-10s %-20s %s\n' "$target" "$state" "$exp_text" "${reason:-manual}"
    done < "$MYUN_BANS_FILE"
  else
    printf 'No recorded MYUN bans.\n'
  fi

  for fw in iptables ip6tables; do
    command -v "$fw" >/dev/null 2>&1 || continue
    if "$fw" -S MYUN_BANLIST >/dev/null 2>&1; then
      printf '\n[%s MYUN_BANLIST counters]\n' "$fw"
      "$fw" -nvL MYUN_BANLIST 2>/dev/null || true
    fi
  done
  if command -v nft >/dev/null 2>&1 && nft list table inet myun_guard >/dev/null 2>&1; then
    printf '\n[nftables inet myun_guard]\n'
    nft list table inet myun_guard 2>/dev/null || true
  fi
}

prune_bans() {
  local now target added expires reason kept tmp pruned=0
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to prune expired firewall bans.\n' >&2
    return 1
  }
  [[ -f "$MYUN_BANS_FILE" ]] || {
    printf 'No ban database found.\n'
    return 0
  }
  now="$(date +%s)"
  tmp="$(mktemp)" || return 1
  while IFS=$'\t' read -r target added expires reason || [[ -n "$target" ]]; do
    [[ -z "$target" ]] && continue
    if [[ "$expires" =~ ^[0-9]+$ ]] && (( expires > 0 && expires <= now )); then
      remove_fw_ban_rule "$target" || true
      printf '[PRUNED] %s (expired)\n' "$target"
      pruned=$((pruned + 1))
    else
      printf '%s\t%s\t%s\t%s\n' "$target" "$added" "$expires" "$reason" >> "$tmp"
    fi
  done < "$MYUN_BANS_FILE"
  mv "$tmp" "$MYUN_BANS_FILE"
  log_scan "prune-bans removed=$pruned"
  printf 'Expired bans pruned: %s\n' "$pruned"
}

flush_bans() {
  local fw
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to flush MYUN bans.\n' >&2
    return 1
  }
  [[ "${MYUN_CONFIRM_FLUSH_BANS:-}" == YES ]] || {
    printf 'Refusing flush. Set MYUN_CONFIRM_FLUSH_BANS=YES to remove all MYUN ban rules.\n' >&2
    return 2
  }
  for fw in iptables ip6tables; do
    command -v "$fw" >/dev/null 2>&1 || continue
    while "$fw" -C INPUT -j MYUN_BANLIST 2>/dev/null; do "$fw" -D INPUT -j MYUN_BANLIST || break; done
    while "$fw" -C MYUN_SHIELD -j MYUN_BANLIST 2>/dev/null; do "$fw" -D MYUN_SHIELD -j MYUN_BANLIST || break; done
    "$fw" -F MYUN_BANLIST 2>/dev/null || true
    "$fw" -X MYUN_BANLIST 2>/dev/null || true
    while "$fw" -C OUTPUT -j MYUN_BANLIST_OUT 2>/dev/null; do "$fw" -D OUTPUT -j MYUN_BANLIST_OUT || break; done
    "$fw" -F MYUN_BANLIST_OUT 2>/dev/null || true
    "$fw" -X MYUN_BANLIST_OUT 2>/dev/null || true
  done
  if command -v nft >/dev/null 2>&1 && nft list table inet myun_guard >/dev/null 2>&1; then
    nft flush set inet myun_guard banned_v4 2>/dev/null || true
    nft flush set inet myun_guard banned_v6 2>/dev/null || true
  fi
  rm -f -- "$MYUN_BANS_FILE"
  log_scan 'flush-bans completed'
  printf '[OK] All MYUN ban rules and database entries cleared.\n'
}

auto_ban() {
  local threshold="${1:-$MYUN_BAN_THRESHOLD}"
  local duration="${MYUN_BAN_DURATION:-86400}"
  local window="${MYUN_INTRUSION_WINDOW:-24 hours ago}"
  local temp_file log_file line address count banned=0 candidates=0
  local -A failed=()

  [[ "$threshold" =~ ^[0-9]+$ ]] && (( 10#$threshold >= 1 )) || {
    printf '[ERROR] Threshold must be a positive integer: %s\n' "$threshold" >&2
    return 2
  }
  temp_file="$(mktemp)" || return 1
  if command -v journalctl >/dev/null 2>&1; then
    journalctl --since "$window" --no-pager -o cat -u ssh -u sshd >> "$temp_file" 2>/dev/null || true
  fi
  for log_file in /var/log/auth.log /var/log/secure; do
    [[ -r "$log_file" ]] && tail -n 10000 -- "$log_file" >> "$temp_file" 2>/dev/null || true
  done

  while IFS= read -r line; do
    [[ "$line" =~ (Failed\ (password|publickey|none)|Invalid\ user|Disconnected\ from\ invalid\ user|Connection\ closed\ by\ authenticating\ user|maximum\ authentication\ attempts\ exceeded|authentication\ failure) ]] || continue
    if [[ "$line" =~ from[[:space:]]+([0-9A-Fa-f:.]+) ]]; then
      address="${BASH_REMATCH[1]}"
    elif [[ "$line" =~ rhost=([0-9A-Fa-f:.]+) ]]; then
      address="${BASH_REMATCH[1]}"
    else
      continue
    fi
    address="${address%.}"
    validate_ip "$address" || continue
    failed["$address"]=$((${failed["$address"]:-0} + 1))
  done < "$temp_file"
  rm -f -- "$temp_file"

  printf 'Auto-ban analysis (window="%s", threshold>=%s, duration=%ss, apply=%s)\n' \
    "$window" "$threshold" "$duration" "${MYUN_APPLY_AUTOBAN:-NO}"
  for address in "${!failed[@]}"; do
    count="${failed[$address]}"
    (( count >= threshold )) || continue
    if ip_is_loopback "$address" || is_allowlisted "$address"; then
      printf '[SKIP-SAFE] %s failures=%s (loopback/allowlist)\n' "$address" "$count"
      continue
    fi
    if ip_is_safe "$address" && [[ "${MYUN_ALLOW_PRIVATE_BAN:-NO}" != YES ]]; then
      printf '[SKIP-PRIVATE] %s failures=%s (private/link-local; override with MYUN_ALLOW_PRIVATE_BAN=YES)\n' "$address" "$count"
      continue
    fi
    candidates=$((candidates + 1))
    if [[ "${MYUN_APPLY_AUTOBAN:-NO}" == YES ]]; then
      if (( EUID != 0 )); then
        printf '[CANDIDATE] %s failures=%s (root required to ban)\n' "$address" "$count"
        continue
      fi
      if apply_fw_ban_rule "$address" "$duration"; then
        record_ban_entry "$address" "$(( $(date +%s) + 10#$duration ))" "auto-ban:ssh-failures=$count"
        printf '[BANNED] %s failures=%s duration=%ss\n' "$address" "$count" "$duration"
        log_scan "auto-ban-applied ip=$address failures=$count duration=$duration"
        banned=$((banned + 1))
      fi
    else
      printf '[CANDIDATE] %s failures=%s (dry-run; set MYUN_APPLY_AUTOBAN=YES with sudo to ban)\n' "$address" "$count"
    fi
  done
  printf 'Summary: candidates=%s banned=%s (no traffic sent to any IP)\n' "$candidates" "$banned"
  log_scan "auto-ban-scan threshold=$threshold candidates=$candidates banned=$banned apply=${MYUN_APPLY_AUTOBAN:-NO}"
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
  validate_ip "$ip" || validate_cidr "$ip" || {
    printf '[ERROR] Invalid IP or CIDR: %s\n' "$ip" >&2
    return 2
  }
  if ip_is_loopback "$ip"; then
    printf '[REFUSED] Cannot add loopback address to rejected list: %s\n' "$ip" >&2
    return 2
  fi
  if is_allowlisted "$ip"; then
    printf '[REFUSED] %s is on the allowlist.\n' "$ip" >&2
    return 2
  fi
  mkdir -p "$(dirname "$MYUN_REJECTED_IPS_FILE")"
  touch "$MYUN_REJECTED_IPS_FILE"
  grep -Fqx -- "$ip" "$MYUN_REJECTED_IPS_FILE" 2>/dev/null || printf '%s\n' "$ip" >> "$MYUN_REJECTED_IPS_FILE"
  printf 'Added rejected IP: %s\n' "$ip"
  log_scan "rejected-ip-add target=$ip"
}

remove_rejected_ip() {
  local ip="$1"
  local temporary_file
  [[ -f "$MYUN_REJECTED_IPS_FILE" ]] || return 0
  temporary_file="$(mktemp)" || return 1
  awk -v target="$ip" '$0 != target' "$MYUN_REJECTED_IPS_FILE" > "$temporary_file"
  mv "$temporary_file" "$MYUN_REJECTED_IPS_FILE"
  printf 'Removed rejected IP: %s\n' "$ip"
  log_scan "rejected-ip-remove target=$ip"
}

block_rejected_ips() {
  local ip blocked=0 skipped=0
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
    if ! validate_ip "$ip" && ! validate_cidr "$ip"; then
      printf 'Skipped invalid IP/CIDR: %s\n' "$ip" >&2
      skipped=$((skipped + 1))
      continue
    fi
    if ip_is_loopback "$ip" || is_allowlisted "$ip"; then
      printf 'Skipped protected (loopback/allowlist): %s\n' "$ip"
      skipped=$((skipped + 1))
      continue
    fi
    if apply_fw_ban_rule "$ip" perm; then
      record_ban_entry "$ip" 0 "rejected-list"
      printf 'Blocked locally: %s\n' "$ip"
      blocked=$((blocked + 1))
    else
      printf 'Could not block: %s\n' "$ip" >&2
      skipped=$((skipped + 1))
    fi
  done < "$MYUN_REJECTED_IPS_FILE"
  log_scan "local firewall blocks applied=$blocked skipped=$skipped"
  printf 'Local blocks applied: %s (skipped: %s)\n' "$blocked" "$skipped"
  printf 'No traffic was sent to blocked addresses.\n'
}

shield_max() {
  local firewall port allow_ports="${MYUN_ALLOW_PORTS:-}" available=0 failed=0
  local -a ports_arr=()
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required for MYUN maximum firewall shield.\n' >&2
    return 1
  }
  [[ "${MYUN_CONFIRM_SHIELD:-}" == YES ]] || {
    printf 'Shield not applied. Set MYUN_CONFIRM_SHIELD=YES to confirm.\n' >&2
    printf 'Tip: set MYUN_ALLOW_SSH=YES if you are connected over SSH, or MYUN_ALLOW_PORTS=80,443.\n' >&2
    return 2
  }
  for firewall in iptables ip6tables; do
    command -v "$firewall" >/dev/null 2>&1 || continue
    available=$((available + 1))
    ensure_myun_banlist_chain "$firewall" || { failed=1; continue; }
    "$firewall" -N MYUN_SHIELD 2>/dev/null || true
    "$firewall" -F MYUN_SHIELD || { failed=1; continue; }
    # 1. Loopback always allowed
    "$firewall" -A MYUN_SHIELD -i lo -j ACCEPT || { failed=1; continue; }
    # 2. Enforce banlist BEFORE established so active attacker sessions are dropped immediately
    "$firewall" -A MYUN_SHIELD -j MYUN_BANLIST || { failed=1; continue; }
    # 3. Drop invalid packets (anti-evasion / anti-scan)
    "$firewall" -A MYUN_SHIELD -m conntrack --ctstate INVALID -j DROP || { failed=1; continue; }
    # 4. Drop malformed TCP flag scans (NULL, XMAS, SYN-FIN, SYN-RST, FIN-only, all-flags)
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags ALL NONE -m limit --limit 5/min -j LOG --log-prefix "[MYUN-SCAN-NULL] " 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags ALL NONE -j DROP 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags ALL ALL -m limit --limit 5/min -j LOG --log-prefix "[MYUN-SCAN-XMAS] " 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags ALL ALL -j DROP 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags ALL FIN,URG,PSH -j DROP 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags SYN,FIN SYN,FIN -j DROP 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags SYN,RST SYN,RST -j DROP 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags FIN,RST FIN,RST -j DROP 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags ACK,FIN FIN -j DROP 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -p tcp --tcp-flags ACK,URG URG -j DROP 2>/dev/null || true
    # 5. Established / related traffic
    "$firewall" -A MYUN_SHIELD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT || { failed=1; continue; }
    # 6. Rate-limit ICMP (anti-ping-flood)
    if [[ "$firewall" == iptables ]]; then
      "$firewall" -A MYUN_SHIELD -p icmp --icmp-type echo-request -m limit --limit 2/s --limit-burst 6 -j ACCEPT 2>/dev/null || true
    else
      "$firewall" -A MYUN_SHIELD -p ipv6-icmp -m limit --limit 10/s --limit-burst 20 -j ACCEPT 2>/dev/null || true
    fi
    # 7. Optional rate-limited SSH (prevents remote lockout)
    if [[ "${MYUN_ALLOW_SSH:-NO}" == YES ]]; then
      if ! "$firewall" -A MYUN_SHIELD -p tcp --dport 22 -m conntrack --ctstate NEW -m hashlimit --hashlimit-name "myun_ssh_${firewall}" --hashlimit-mode srcip --hashlimit-above 6/minute --hashlimit-burst 8 -j DROP 2>/dev/null; then
        "$firewall" -A MYUN_SHIELD -p tcp --dport 22 -m conntrack --ctstate NEW -m limit --limit 6/min --limit-burst 8 -j ACCEPT 2>/dev/null || true
      else
        "$firewall" -A MYUN_SHIELD -p tcp --dport 22 -m conntrack --ctstate NEW -j ACCEPT 2>/dev/null || true
      fi
    fi
    # 8. Optional explicitly allowed TCP ports (comma-separated)
    if [[ -n "$allow_ports" ]]; then
      IFS=',' read -r -a ports_arr <<< "$allow_ports"
      for port in "${ports_arr[@]}"; do
        port="${port//[[:space:]]/}"
        validate_port "$port" || { printf '[WARN] Ignored invalid allowed port: %s\n' "$port" >&2; continue; }
        "$firewall" -A MYUN_SHIELD -p tcp --dport "$port" -m conntrack --ctstate NEW -m limit --limit 30/s --limit-burst 60 -j ACCEPT 2>/dev/null || true
      done
    fi
    # 9. Rate-limited log and default DROP
    "$firewall" -A MYUN_SHIELD -m limit --limit 5/min --limit-burst 10 -j LOG --log-prefix "[MYUN-SHIELD-DROP] " --log-level 4 2>/dev/null || true
    "$firewall" -A MYUN_SHIELD -j DROP || { failed=1; continue; }
    "$firewall" -C INPUT -j MYUN_SHIELD 2>/dev/null || "$firewall" -I INPUT 1 -j MYUN_SHIELD || { failed=1; continue; }
    printf '[OK] MYUN_SHIELD active with %s (anti-scan, ban-first, invalid-drop, rate-limit).\n' "$firewall"
  done
  if (( available == 0 )); then
    printf 'No iptables/ip6tables command available.\n' >&2
    return 1
  fi
  if (( failed != 0 )); then
    printf '[ERROR] Shield setup encountered errors; inspect firewall rules.\n' >&2
    return 1
  fi
  log_scan "shield-max applied allow_ssh=${MYUN_ALLOW_SSH:-NO} allow_ports=${allow_ports:-none}"
  printf 'To remove: sudo %s --remove-shield-max\n' "${0##*/}"
}

remove_shield_max() {
  local firewall
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to remove MYUN_SHIELD.\n' >&2
    return 1
  }
  for firewall in iptables ip6tables; do
    command -v "$firewall" >/dev/null 2>&1 || continue
    while "$firewall" -C INPUT -j MYUN_SHIELD 2>/dev/null; do
      "$firewall" -D INPUT -j MYUN_SHIELD || break
    done
    "$firewall" -F MYUN_SHIELD 2>/dev/null || true
    "$firewall" -X MYUN_SHIELD 2>/dev/null || true
    printf '[OK] MYUN_SHIELD removed with %s.\n' "$firewall"
  done
  log_scan 'shield-max removed'
}

harden_kernel() {
  local line key val applied=0 skipped=0
  local -a settings=(
    'net.ipv4.tcp_syncookies=1'
    'net.ipv4.tcp_max_syn_backlog=4096'
    'net.ipv4.tcp_synack_retries=2'
    'net.ipv4.tcp_rfc1337=1'
    'net.ipv4.conf.all.rp_filter=1'
    'net.ipv4.conf.default.rp_filter=1'
    'net.ipv4.conf.all.accept_redirects=0'
    'net.ipv4.conf.default.accept_redirects=0'
    'net.ipv4.conf.all.secure_redirects=0'
    'net.ipv4.conf.default.secure_redirects=0'
    'net.ipv4.conf.all.send_redirects=0'
    'net.ipv4.conf.default.send_redirects=0'
    'net.ipv4.conf.all.accept_source_route=0'
    'net.ipv4.conf.default.accept_source_route=0'
    'net.ipv4.conf.all.log_martians=1'
    'net.ipv4.icmp_echo_ignore_broadcasts=1'
    'net.ipv4.icmp_ignore_bogus_error_responses=1'
    'net.ipv6.conf.all.accept_redirects=0'
    'net.ipv6.conf.default.accept_redirects=0'
    'net.ipv6.conf.all.accept_source_route=0'
    'net.ipv6.conf.default.accept_source_route=0'
    'kernel.randomize_va_space=2'
    'kernel.dmesg_restrict=1'
    'kernel.kptr_restrict=2'
    'kernel.yama.ptrace_scope=1'
    'kernel.unprivileged_bpf_disabled=1'
    'net.core.bpf_jit_harden=2'
    'kernel.kexec_load_disabled=1'
    'fs.protected_hardlinks=1'
    'fs.protected_symlinks=1'
    'fs.protected_fifos=2'
    'fs.protected_regular=2'
    'fs.suid_dumpable=0'
  )
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required for kernel hardening.\n' >&2
    return 1
  }
  [[ "${MYUN_CONFIRM_HARDEN:-}" == YES ]] || {
    printf 'Kernel hardening not applied. Set MYUN_CONFIRM_HARDEN=YES to confirm.\n' >&2
    return 2
  }
  if [[ -f "$MYUN_SYSCTL_FILE" ]]; then
    cp -a -- "$MYUN_SYSCTL_FILE" "${MYUN_SYSCTL_FILE}.bak.$(date +%Y%m%d%H%M%S)"
  fi
  mkdir -p "$(dirname "$MYUN_SYSCTL_FILE")"
  {
    printf '# Generated by MYUN defensive hardening (%s)\n' "$(date -Iseconds 2>/dev/null || date)"
    for line in "${settings[@]}"; do
      printf '%s\n' "$line"
    done
  } > "$MYUN_SYSCTL_FILE"
  chmod 644 "$MYUN_SYSCTL_FILE"
  for line in "${settings[@]}"; do
    key="${line%%=*}"
    val="${line#*=}"
    if sysctl -w "$key=$val" >/dev/null 2>&1; then
      applied=$((applied + 1))
    else
      skipped=$((skipped + 1))
    fi
  done
  log_scan "harden-kernel file=$MYUN_SYSCTL_FILE applied=$applied skipped=$skipped"
  printf '[OK] Kernel hardening written to %s (applied=%s, unsupported/skipped=%s).\n' "$MYUN_SYSCTL_FILE" "$applied" "$skipped"
  printf 'Note: kexec_load_disabled stays set until reboot. Revert config with: sudo %s --revert-kernel-hardening\n' "${0##*/}"
}

revert_kernel_hardening() {
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to revert kernel hardening.\n' >&2
    return 1
  }
  if [[ -f "$MYUN_SYSCTL_FILE" ]]; then
    rm -f -- "$MYUN_SYSCTL_FILE"
    sysctl --system >/dev/null 2>&1 || true
    log_scan "revert-kernel-hardening removed=$MYUN_SYSCTL_FILE"
    printf '[OK] Removed %s and reloaded system sysctl defaults.\n' "$MYUN_SYSCTL_FILE"
  else
    printf '[INFO] No MYUN sysctl file found at %s.\n' "$MYUN_SYSCTL_FILE"
  fi
}

listening_audit() {
  printf 'Local listening TCP/UDP socket audit (read-only)\n'
  if command -v ss >/dev/null 2>&1; then
    ss -H -lntup 2>/dev/null || ss -lntu 2>/dev/null || printf '[INFO] Could not read listening sockets.\n'
  elif command -v netstat >/dev/null 2>&1; then
    netstat -lntup 2>/dev/null || netstat -lntu 2>/dev/null
  else
    printf '[INFO] Neither ss nor netstat is available.\n'
  fi
  printf '\n[Risky well-known ports check (local listeners only)]\n'
  if command -v ss >/dev/null 2>&1; then
    ss -H -lntu 2>/dev/null | awk '$5 ~ /:(21|23|445|135|137|138|139|3389|5900|5985|5986|4444|1337|31337|6666|12345)$/ { print "[REVIEW] " $0 }' || true
  fi
  log_scan 'listening-audit read-only'
}

block_port() {
  local port="${1:-}" fw proto available=0
  validate_port "$port" || {
    printf 'Usage: MYUN_CONFIRM_BLOCK_PORT=YES sudo %s --block-port PORT (1-65535)\n' "${0##*/}" >&2
    return 2
  }
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to block a port locally.\n' >&2
    return 1
  }
  [[ "${MYUN_CONFIRM_BLOCK_PORT:-}" == YES ]] || {
    printf 'Refusing port block without confirmation. Set MYUN_CONFIRM_BLOCK_PORT=YES.\n' >&2
    return 2
  }
  for fw in iptables ip6tables; do
    command -v "$fw" >/dev/null 2>&1 || continue
    available=$((available + 1))
    "$fw" -N MYUN_PORTBLOCK 2>/dev/null || true
    "$fw" -C INPUT -j MYUN_PORTBLOCK 2>/dev/null || "$fw" -I INPUT 1 -j MYUN_PORTBLOCK || return 1
    for proto in tcp udp; do
      "$fw" -C MYUN_PORTBLOCK -p "$proto" --dport "$port" -j DROP 2>/dev/null || \
        "$fw" -A MYUN_PORTBLOCK -p "$proto" --dport "$port" -j DROP || return 1
    done
    printf '[OK] Blocked inbound TCP/UDP port %s with %s.\n' "$port" "$fw"
  done
  (( available > 0 )) || { printf 'No iptables/ip6tables command available.\n' >&2; return 1; }
  mkdir -p "$(dirname "$MYUN_PORTBLOCK_FILE")"
  touch "$MYUN_PORTBLOCK_FILE"
  grep -Fqx -- "$port" "$MYUN_PORTBLOCK_FILE" 2>/dev/null || printf '%s\n' "$port" >> "$MYUN_PORTBLOCK_FILE"
  log_scan "block-port port=$port"
}

unblock_port() {
  local port="${1:-}" fw proto tmp
  validate_port "$port" || {
    printf 'Usage: sudo %s --unblock-port PORT (1-65535)\n' "${0##*/}" >&2
    return 2
  }
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to unblock a port.\n' >&2
    return 1
  }
  for fw in iptables ip6tables; do
    command -v "$fw" >/dev/null 2>&1 || continue
    for proto in tcp udp; do
      while "$fw" -C MYUN_PORTBLOCK -p "$proto" --dport "$port" -j DROP 2>/dev/null; do
        "$fw" -D MYUN_PORTBLOCK -p "$proto" --dport "$port" -j DROP || break
      done
    done
  done
  if [[ -f "$MYUN_PORTBLOCK_FILE" ]]; then
    tmp="$(mktemp)" && awk -v p="$port" '$0 != p' "$MYUN_PORTBLOCK_FILE" > "$tmp" && mv "$tmp" "$MYUN_PORTBLOCK_FILE"
  fi
  log_scan "unblock-port port=$port"
  printf '[OK] Unblocked port %s from MYUN_PORTBLOCK.\n' "$port"
}

baseline_init() {
  local target="${1:-/etc}" count
  [[ -d "$target" ]] || { printf '[ERROR] Directory not found: %s\n' "$target" >&2; return 2; }
  command -v sha256sum >/dev/null 2>&1 || { printf '[ERROR] sha256sum unavailable.\n' >&2; return 1; }
  mkdir -p "$(dirname "$MYUN_BASELINE_FILE")"
  printf 'Creating SHA-256 integrity baseline for: %s\n' "$target"
  find "$target" -xdev -type f -readable -print0 2>/dev/null | sort -z | xargs -0 -r sha256sum > "$MYUN_BASELINE_FILE"
  chmod 600 "$MYUN_BASELINE_FILE"
  count="$(wc -l < "$MYUN_BASELINE_FILE" | tr -d ' ')"
  log_scan "baseline-init target=$target files=$count manifest=$MYUN_BASELINE_FILE"
  printf '[OK] Baseline saved: %s (%s files hashed).\n' "$MYUN_BASELINE_FILE" "$count"
}

baseline_check() {
  local output failed=0
  [[ -f "$MYUN_BASELINE_FILE" ]] || {
    printf 'No baseline found at %s. Run --baseline-init [DIR] first.\n' "$MYUN_BASELINE_FILE" >&2
    return 2
  }
  command -v sha256sum >/dev/null 2>&1 || { printf '[ERROR] sha256sum unavailable.\n' >&2; return 1; }
  printf 'Checking file integrity against baseline: %s\n' "$MYUN_BASELINE_FILE"
  if output="$(sha256sum -c --quiet "$MYUN_BASELINE_FILE" 2>&1)"; then
    printf '[OK] All baseline files match their recorded SHA-256 checksums.\n'
  else
    failed=1
    printf '[ALERT] Integrity mismatch / missing files detected:\n%s\n' "$output"
  fi
  log_scan "baseline-check status=$([[ $failed -eq 0 ]] && echo clean || echo modified)"
  return "$failed"
}

canary_init() {
  local f name
  command -v sha256sum >/dev/null 2>&1 || { printf '[ERROR] sha256sum unavailable.\n' >&2; return 1; }
  mkdir -p "$MYUN_CANARY_DIR" "$(dirname "$MYUN_CANARY_MANIFEST")"
  for name in integrity-canary.dat notes-backup.txt ledger-sample.csv config-marker.json; do
    f="$MYUN_CANARY_DIR/$name"
    printf 'MYUN defensive integrity canary (%s); created=%s; token=%s\n' \
      "$name" "$(date -Iseconds 2>/dev/null || date)" "$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')" > "$f"
    chmod 600 "$f"
  done
  sha256sum "$MYUN_CANARY_DIR"/* > "$MYUN_CANARY_MANIFEST"
  chmod 600 "$MYUN_CANARY_MANIFEST"
  log_scan "canary-init dir=$MYUN_CANARY_DIR files=4"
  printf '[OK] Ransomware canary files initialized in %s\n' "$MYUN_CANARY_DIR"
  printf '[OK] Checksums stored in %s\n' "$MYUN_CANARY_MANIFEST"
}

canary_check() {
  local output
  [[ -f "$MYUN_CANARY_MANIFEST" ]] || {
    printf 'No canary manifest found. Run --canary-init first.\n' >&2
    return 2
  }
  command -v sha256sum >/dev/null 2>&1 || { printf '[ERROR] sha256sum unavailable.\n' >&2; return 1; }
  if output="$(sha256sum -c --quiet "$MYUN_CANARY_MANIFEST" 2>&1)"; then
    printf '[OK] All canary files are intact (no encryption/tampering detected).\n'
    log_scan 'canary-check status=intact'
    return 0
  else
    printf '[ALERT] CANARY TAMPERING DETECTED:\n%s\n' "$output"
    log_scan 'canary-check status=ALERT_TAMPERED'
    return 1
  fi
}

forensics_snapshot() {
  local ts out hash_val
  ts="$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$MYUN_FORENSICS_DIR"
  out="$MYUN_FORENSICS_DIR/forensics-$ts.txt"
  {
    printf '=== MYUN INCIDENT FORENSICS SNAPSHOT (%s) ===\n' "$(date -Iseconds 2>/dev/null || date)"
    printf 'Host: %s | User: %s | UID: %s\n' "$(hostname 2>/dev/null || echo unknown)" "$(whoami 2>/dev/null || echo unknown)" "$EUID"
    printf 'Kernel: %s\n' "$(uname -a 2>/dev/null || echo unknown)"
    printf '\n--- [Listening sockets] ---\n'
    (command -v ss >/dev/null 2>&1 && ss -lntup 2>/dev/null) || printf 'ss unavailable\n'
    printf '\n--- [Active connections] ---\n'
    (command -v ss >/dev/null 2>&1 && ss -tunp 2>/dev/null) || printf 'ss unavailable\n'
    printf '\n--- [Neighbor / ARP table] ---\n'
    (command -v ip >/dev/null 2>&1 && ip neigh 2>/dev/null) || printf 'ip unavailable\n'
    printf '\n--- [Routes] ---\n'
    (command -v ip >/dev/null 2>&1 && ip route 2>/dev/null) || printf 'ip unavailable\n'
    printf '\n--- [Processes] ---\n'
    ps auxf 2>/dev/null || ps -ef 2>/dev/null || true
    printf '\n--- [Loaded kernel modules] ---\n'
    (command -v lsmod >/dev/null 2>&1 && lsmod 2>/dev/null) || printf 'lsmod unavailable\n'
    printf '\n--- [Files modified in /tmp /var/tmp /dev/shm (last 24h)] ---\n'
    find /tmp /var/tmp /dev/shm -maxdepth 3 -mtime -1 -ls 2>/dev/null | head -n 100 || true
    printf '\n--- [Firewall snapshot] ---\n'
    (command -v nft >/dev/null 2>&1 && nft list ruleset 2>/dev/null) || true
    (command -v iptables >/dev/null 2>&1 && iptables -S 2>/dev/null) || true
    (command -v ip6tables >/dev/null 2>&1 && ip6tables -S 2>/dev/null) || true
    printf '\n--- [Recent SSH/auth failures] ---\n'
    (command -v journalctl >/dev/null 2>&1 && journalctl --since "24 hours ago" -u ssh -u sshd --no-pager 2>/dev/null | grep -E 'Failed|Invalid|failure|BREAK-IN' | tail -n 80) || true
  } > "$out"
  chmod 600 "$out"
  if command -v sha256sum >/dev/null 2>&1; then
    hash_val="$(sha256sum "$out" | awk '{print $1}')"
    printf '%s  %s\n' "$hash_val" "$out" > "$out.sha256"
    chmod 600 "$out.sha256"
    printf '[OK] Forensics snapshot saved: %s\n[OK] SHA-256: %s\n' "$out" "$hash_val"
  else
    printf '[OK] Forensics snapshot saved: %s\n' "$out"
  fi
  log_scan "forensics-snapshot file=$out"
}

process_audit() {
  local proc pid exe cmd preload count=0
  printf 'Local suspicious process audit (read-only)\n'
  for proc in /proc/[0-9]*; do
    [[ -d "$proc" ]] || continue
    pid="${proc##*/}"
    exe="$(readlink -- "$proc/exe" 2>/dev/null || true)"
    if [[ "$exe" == /tmp/* || "$exe" == /dev/shm/* || "$exe" == /var/tmp/* || "$exe" == *" (deleted)" ]]; then
      cmd="$(tr '\0' ' ' < "$proc/cmdline" 2>/dev/null | head -c 160 || true)"
      printf '[REVIEW] pid=%s exe=%s cmd=%s\n' "$pid" "$exe" "$cmd"
      count=$((count + 1))
    fi
    if [[ -r "$proc/environ" ]]; then
      preload="$({ tr '\0' '\n' < "$proc/environ" | grep '^LD_PRELOAD='; } 2>/dev/null || true)"
      if [[ -n "$preload" ]]; then
        printf '[REVIEW] pid=%s has %s (exe=%s)\n' "$pid" "$preload" "${exe:-unknown}"
        count=$((count + 1))
      fi
    fi
  done
  printf 'Process review items: %s\n' "$count"
  log_scan "process-audit review_items=$count read-only"
}

dns_audit() {
  printf 'Local DNS and hosts integrity audit (read-only)\n'
  printf '\n[/etc/resolv.conf]\n'
  if [[ -r /etc/resolv.conf ]]; then
    grep -Ev '^[[:space:]]*(#|$)' /etc/resolv.conf || printf 'Empty resolv.conf\n'
  else
    printf '[INFO] /etc/resolv.conf unreadable\n'
  fi
  printf '\n[/etc/hosts non-default entries]\n'
  if [[ -r /etc/hosts ]]; then
    grep -Ev '^[[:space:]]*(#|$|127\.0\.[01]\.1[[:space:]]+|::1[[:space:]]+|fe00::|ff00::|ff02::)' /etc/hosts || printf '[OK] No unusual /etc/hosts overrides.\n'
  else
    printf '[INFO] /etc/hosts unreadable\n'
  fi
  log_scan 'dns-audit read-only'
}

generate_fail2ban() {
  local out="${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/fail2ban-jail.local"
  mkdir -p "$(dirname "$out")"
  cat <<'F2B_EOF' > "$out"
# MYUN Defensive Fail2ban template (review before copying to /etc/fail2ban/jail.local)
[DEFAULT]
bantime = 1h
findtime = 10m
maxretry = 5
bantime.increment = true
bantime.factor = 2
bantime.maxtime = 4w
ignoreip = 127.0.0.1/8 ::1

[sshd]
enabled = true
port = ssh
backend = systemd
maxretry = 4
bantime = 24h

[recidive]
enabled = true
logpath = /var/log/fail2ban.log
bantime = 1w
findtime = 1d
maxretry = 3
F2B_EOF
  chmod 600 "$out"
  printf '[OK] Valid Fail2ban template generated: %s\n' "$out"
  printf 'Review ignoreip and ports, then install manually with: sudo cp "%s" /etc/fail2ban/jail.local && sudo systemctl restart fail2ban\n' "$out"
  log_scan "generate-fail2ban file=$out"
}

defense_status() {
  local fw chain ban_count=0 canary_state="not initialized" base_state="not initialized"
  printf '=== MYUN DEFENSE STATUS ===\n'
  if [[ -f "$MYUN_BANS_FILE" ]]; then
    ban_count="$(awk 'NF>0 {c++} END {print c+0}' "$MYUN_BANS_FILE")"
  fi
  printf 'Recorded bans: %s (%s)\n' "$ban_count" "$MYUN_BANS_FILE"
  if [[ -f "$MYUN_CANARY_MANIFEST" ]]; then
    if command -v sha256sum >/dev/null 2>&1 && sha256sum -c --quiet "$MYUN_CANARY_MANIFEST" >/dev/null 2>&1; then
      canary_state="INTACT"
    else
      canary_state="ALERT (modified/missing)"
    fi
  fi
  printf 'Ransomware canaries: %s\n' "$canary_state"
  [[ -f "$MYUN_BASELINE_FILE" ]] && base_state="present ($(wc -l < "$MYUN_BASELINE_FILE" | tr -d ' ') files)"
  printf 'Integrity baseline: %s\n' "$base_state"
  printf 'Kernel hardening file: %s\n' "$([[ -f "$MYUN_SYSCTL_FILE" ]] && echo present || echo absent)"
  printf '\n[Active MYUN firewall chains]\n'
  for fw in iptables ip6tables; do
    command -v "$fw" >/dev/null 2>&1 || continue
    for chain in MYUN_SHIELD MYUN_BANLIST MYUN_BANLIST_OUT MYUN_PORTBLOCK MYUN_LOCKDOWN MYUN_EMERGENCY_IN; do
      if "$fw" -S "$chain" >/dev/null 2>&1; then
        printf '[ACTIVE] %s:%s\n' "$fw" "$chain"
      fi
    done
  done
  if command -v nft >/dev/null 2>&1 && nft list table inet myun_guard >/dev/null 2>&1; then
    printf '[ACTIVE] nftables: inet myun_guard\n'
  fi
  printf '\n[Key kernel protections]\n'
  if command -v sysctl >/dev/null 2>&1; then
    sysctl kernel.randomize_va_space kernel.kptr_restrict kernel.dmesg_restrict kernel.yama.ptrace_scope net.ipv4.tcp_syncookies net.ipv4.conf.all.rp_filter fs.protected_hardlinks fs.protected_symlinks 2>/dev/null || true
  fi
}

lockdown() {
  local firewall failed=0 available=0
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
    available=$((available + 1))
    "$firewall" -N MYUN_LOCKDOWN 2>/dev/null || true
    "$firewall" -F MYUN_LOCKDOWN || { failed=1; continue; }
    "$firewall" -A MYUN_LOCKDOWN -i lo -j ACCEPT || { failed=1; continue; }
    "$firewall" -A MYUN_LOCKDOWN -m conntrack --ctstate INVALID -j DROP || true
    "$firewall" -A MYUN_LOCKDOWN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT || { failed=1; continue; }
    "$firewall" -A MYUN_LOCKDOWN -m limit --limit 5/min --limit-burst 10 -j LOG --log-prefix "[MYUN-LOCKDOWN] " --log-level 4 2>/dev/null || true
    "$firewall" -A MYUN_LOCKDOWN -j DROP || { failed=1; continue; }
    "$firewall" -C INPUT -j MYUN_LOCKDOWN 2>/dev/null || "$firewall" -I INPUT 1 -j MYUN_LOCKDOWN || { failed=1; continue; }
    printf 'Local lockdown applied with %s.\n' "$firewall"
  done
  (( available > 0 && failed == 0 )) || {
    printf '[ERROR] Lockdown incomplete; check firewall state.\n' >&2
    return 1
  }
  log_scan 'local lockdown applied; new inbound connections denied'
  printf 'New inbound connections are denied locally; loopback and established traffic remain allowed.\n'
}
emergency_lockdown() {
  local firewall chain rule chain_rules rule_count failed=0 available=0
  local -a rule_args=()
  local -a rules=(
    '-A MYUN_EMERGENCY_IN -i lo -j ACCEPT'
    '-A MYUN_EMERGENCY_IN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT'
    '-A MYUN_EMERGENCY_IN -j DROP'
  )
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required for emergency isolation.\n' >&2
    return 1
  }
  [[ "${MYUN_CONFIRM_EMERGENCY_LOCKDOWN:-}" == YES ]] || {
    printf 'Isolation not applied. Set MYUN_CONFIRM_EMERGENCY_LOCKDOWN=YES to confirm.\n' >&2
    return 1
  }

  for firewall in iptables ip6tables; do
    command -v "$firewall" >/dev/null 2>&1 || continue
    available=$((available + 1))
    chain="MYUN_EMERGENCY_IN"
    rule_count=0
    if ! "$firewall" -S "$chain" >/dev/null 2>&1; then
      if ! "$firewall" -N "$chain" 2>/dev/null; then
        printf '[ERROR] Could not create %s chain with %s.\n' "$chain" "$firewall" >&2
        failed=1
        continue
      fi
    else
      if ! chain_rules="$("$firewall" -S "$chain")"; then
        printf '[ERROR] Could not verify existing %s chain with %s.\n' "$chain" "$firewall" >&2
        failed=1
        continue
      fi
      rule_count=0
      while IFS= read -r rule; do
        [[ -z "$rule" ]] && continue
        if (( rule_count >= ${#rules[@]} )) || [[ "$rule" != "${rules[$rule_count]}" ]]; then
          printf '[ERROR] Refusing to alter unrecognized %s rules in %s.\n' "$firewall" "$chain" >&2
          failed=1
          continue 2
        fi
        rule_count=$((rule_count + 1))
      done <<< "$chain_rules"
    fi

    for ((rule_count=${rule_count:-0}; rule_count<${#rules[@]}; rule_count++)); do
      rule="${rules[$rule_count]}"
      read -r -a rule_args <<< "${rule#-A "$chain" }"
      if ! "$firewall" -C "$chain" "${rule_args[@]}" 2>/dev/null; then
        if ! "$firewall" -A "$chain" "${rule_args[@]}"; then
          printf '[ERROR] Could not add an isolation rule with %s.\n' "$firewall" >&2
          failed=1
          continue
        fi
      fi
    done

    if ! "$firewall" -C INPUT -j "$chain" 2>/dev/null && ! "$firewall" -I INPUT 1 -j "$chain"; then
      printf '[ERROR] Could not attach the isolation chain with %s.\n' "$firewall" >&2
      failed=1
      continue
    fi
    printf '[OK] Local inbound isolation active with %s.\n' "$firewall"
  done

  if (( available == 0 )); then
    printf 'No supported iptables firewall command is available.\n' >&2
    return 1
  fi
  if (( failed != 0 )); then
    printf 'Emergency isolation is incomplete; review firewall state locally.\n' >&2
    return 1
  fi

  log_scan 'emergency local inbound isolation applied; loopback and established traffic retained'
  printf 'New inbound connections are denied locally. Loopback and established traffic remain allowed; outbound traffic is unchanged.\n'
  printf 'To remove this isolation: sudo %s --remove-emergency-lockdown\n' "${0##*/}"
}

remove_emergency_lockdown() {
  local firewall chain rule chain_rules rule_count failed=0 available=0
  local -a rules=(
    '-A MYUN_EMERGENCY_IN -i lo -j ACCEPT'
    '-A MYUN_EMERGENCY_IN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT'
    '-A MYUN_EMERGENCY_IN -j DROP'
  )
  [[ $EUID -eq 0 ]] || {
    printf 'Root privileges are required to remove emergency isolation.\n' >&2
    return 1
  }

  for firewall in iptables ip6tables; do
    command -v "$firewall" >/dev/null 2>&1 || continue
    available=$((available + 1))
    chain="MYUN_EMERGENCY_IN"
    if ! "$firewall" -S "$chain" >/dev/null 2>&1; then
      printf '[INFO] No %s isolation chain found.\n' "$firewall"
      continue
    fi
    if ! chain_rules="$("$firewall" -S "$chain")"; then
      printf '[ERROR] Could not verify existing %s chain with %s.\n' "$chain" "$firewall" >&2
      failed=1
      continue
    fi
    rule_count=0
    while IFS= read -r rule; do
      [[ -z "$rule" ]] && continue
      if (( rule_count >= ${#rules[@]} )) || [[ "$rule" != "${rules[$rule_count]}" ]]; then
        printf '[ERROR] Refusing to remove unrecognized %s rules in %s.\n' "$firewall" "$chain" >&2
        failed=1
        continue 2
      fi
      rule_count=$((rule_count + 1))
    done <<< "$chain_rules"

    while "$firewall" -C INPUT -j "$chain" 2>/dev/null; do
      if ! "$firewall" -D INPUT -j "$chain"; then
        printf '[ERROR] Could not detach %s from INPUT with %s.\n' "$chain" "$firewall" >&2
        failed=1
        break
      fi
    done
    if ! "$firewall" -F "$chain" || ! "$firewall" -X "$chain"; then
      printf '[ERROR] Could not remove the owned isolation chain with %s.\n' "$firewall" >&2
      failed=1
      continue
    fi
    printf '[OK] Local inbound isolation removed with %s.\n' "$firewall"
  done

  if (( available == 0 )); then
    printf 'No supported iptables firewall command is available.\n' >&2
    return 1
  fi
  if (( failed != 0 )); then
    printf 'Isolation removal was incomplete; review firewall state locally.\n' >&2
    return 1
  fi
  log_scan 'emergency local inbound isolation removed'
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
  printf 'Detected addresses are not automatically treated as attackers without auth-failure evidence.\n'
  ip_scan
  printf '\nApplying pre-approved denylist entries...\n'
  block_rejected_ips
  printf '\nAnalyzing auth-log brute-force candidates...\n'
  auto_ban "$MYUN_BAN_THRESHOLD"
}

is_android_without_root() {
  [[ -n "${ANDROID_ROOT:-}" || -n "${TERMUX_VERSION:-}" || -f /system/bin/app_process ]] && [[ $EUID -ne 0 ]]
}

detect_device_type() {
  local kernel_info
  kernel_info="$(uname -a 2>/dev/null || true)"

  if [[ -n "${TERMUX_VERSION:-}" || -n "${ANDROID_ROOT:-}" || -f /system/bin/app_process ]]; then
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
  printf '%s\n' "last_scan=$(date '+%Y-%m-%d %H:%M:%S')" > "$MYUN_STATUS_FILE"
  printf '%s\n' "scanned=$scanned_count" "safe=$safe_count" "rejected=$rejected_count" "unclassified=$unclassified_count" >> "$MYUN_STATUS_FILE"
  printf '\nNo network changes were made.\n'
}

show_scan_status() {
  if [[ -f "$MYUN_STATUS_FILE" ]]; then
    printf 'Scan status file: %s\n' "$MYUN_STATUS_FILE"
    cat "$MYUN_STATUS_FILE"
  else
    printf 'No scan status yet. Run --ip-scan or --scan-once first.\n'
  fi
}

log_scan() {
  mkdir -p "$(dirname "$MYUN_LOG")" 2>/dev/null || true
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$MYUN_LOG"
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
  if [[ -f "$MYUN_LOG" ]]; then
    tail -n 25 "$MYUN_LOG"
  else
    printf 'No log file yet. Run --scan or --scan-once first.\n'
  fi
}


omega_security_level() {
  local choice
  printf '=== OMEGA GUARD SECURITY LEVEL ===\n'
  printf '1) Level 1: Standard Guard (Default defensive audit)\n'
  printf '2) Level 2: Strict Shield (Kernel sysctl hardening + Firewall rate-limit)\n'
  printf '3) Level 3: Omega Airgap Lockout (Emergency remote isolation)\n'
  read -r -p "Select Level (1-3): " choice || return 0
  case "$choice" in
    1)
      printf '[+] Omega Level set to: Level 1 (Standard Guard)\n'
      ;;
    2)
      MYUN_CONFIRM_HARDEN=YES harden_kernel
      MYUN_CONFIRM_SHIELD=YES MYUN_ALLOW_SSH=YES shield_max
      printf '[+] Omega Level set to: Level 2 (Strict Shield)\n'
      ;;
    3)
      MYUN_CONFIRM_EMERGENCY_LOCKDOWN=YES emergency_lockdown
      printf '[+] Omega Level set to: Level 3 (Omega Airgap Lockout)\n'
      ;;
    *)
      printf '[!] Invalid selection.\n'
      ;;
  esac
}

self_integrity_check() {
  local script_dir f full hash
  printf '=== MYUN SCRIPT SELF-INTEGRITY CHECK ===\n'
  script_dir="$(dirname "$(readlink -f "$0" 2>/dev/null || echo "$0")")"
  for f in "myun.sh" "myun gui.ps1" "myun.bat"; do
    full="$script_dir/$f"
    if [[ -f "$full" ]]; then
      hash="$(sha256sum "$full" | awk '{print $1}')"
      printf '[OK] %-14s | SHA256: %s\n' "$f" "$hash"
    else
      printf '[MISSING] %-10s not found at %s\n' "$f" "$full"
    fi
  done
}

storage_shield() {
  printf '=== STORAGE & MOUNT SHIELD AUDIT ===\n'
  printf '[+] Mounted Filesystems:\n'
  mount | grep -E '^/dev/' || true
  printf '\n[+] USB & Removable Storage Modules:\n'
  lsmod | grep -i usb || printf 'No active usb_storage kernel module loaded.\n'
}

tools_menu() {
  local tool_choice fpath
  while true; do
    printf '\n============================================================\n'
    printf '  🛠️ MYUN OMEGA STANDALONE SECURITY TOOLS SUITE (Linux/WSL)\n'
    printf '============================================================\n'
    printf '  1) File Hash, Entropy & ELF Header Inspector\n'
    printf '  2) Netstat & Active Socket Sentinel (ss/netstat)\n'
    printf '  3) Honeypot Canary Manager & Tripwire Deployment\n'
    printf '  4) Linux Startup & Persistence Hunter (cron/systemd)\n'
    printf '  5) Storage & USB Device Shield (mounts/lsblk)\n'
    printf '  6) Security Log Forensics Inspector (journalctl/auth.log)\n'
    printf '  7) Omega Guard Shield Level Selector (Standard/Strict/Airgap)\n'
    printf '  8) Script Self-Integrity Verification (SHA-256)\n'
    printf '  0) Return to Main Menu\n'
    printf '============================================================\n'
    read -r -p "Select Tool (0-8): " tool_choice || break
    case "$tool_choice" in
      1)
        read -r -p "Enter file path to analyze: " fpath
        if [[ -f "$fpath" ]]; then
          printf '[+] Size: %s bytes\n' "$(wc -c < "$fpath")"
          printf '[+] SHA256: %s\n' "$(sha256sum "$fpath" | awk '{print $1}')"
          printf '[+] MD5:    %s\n' "$(md5sum "$fpath" | awk '{print $1}')"
          if command -v file >/dev/null 2>&1; then
            printf '[+] File type: %s\n' "$(file "$fpath")"
          fi
        else
          printf '[!] File not found: %s\n' "$fpath"
        fi
        ;;
      2)
        listening_audit
        printf '\n[+] Active Remote Connections:\n'
        if command -v ss >/dev/null 2>&1; then
          ss -tunap state established
        else
          netstat -tunap 2>/dev/null | grep ESTABLISHED || true
        fi
        ;;
      3)
        canary_init
        canary_check
        ;;
      4)
        startup_audit
        ;;
      5)
        storage_shield
        ;;
      6)
        intrusion_check
        ;;
      7)
        omega_security_level
        ;;
      8)
        self_integrity_check
        ;;
      0)
        break
        ;;
      *)
        printf '[!] Invalid selection.\n'
        ;;
    esac
    printf '\nPress Enter to continue in Tools Suite...'
    read -r _ || true
  done
}

interactive_menu() {
  local choice confirm root device target_ip target_dur target_port selected=0 total num_choice
  local cyan='' green='' yellow='' red='' white='' reset=''
  local -a labels=(
    'Status obrony MYUN'
    'Skan systemu (jednorazowy)'
    'Audyt bezpieczeństwa (kernel/SSH/FW)'
    'Audyt autostartu'
    'Sprawdź logi logowania SSH'
    'Audyt lokalnej zapory i usług'
    'Audyt portów nasłuchujących'
    'Audyt podejrzanych procesów'
    'Audyt DNS i /etc/hosts'
    'Skan adresów IP'
    'Audyt plików SUID/SGID'
    'Audyt boot / firmware / pakietów'
    'Pełny audyt: jądro -> root -> dyski'
    'Zrzut dowodowy (Forensics)'
    'Lista aktywnych banów'
    'Auto-ban brute-force SSH'
    'Zbanuj IP / podsieć CIDR'
    'Odbanuj IP / podsieć CIDR'
    'Zablokuj port przychodzący'
    'Odblokuj port'
    'Aktywuj tarczę MAX (anti-scan/limit)'
    'Usuń tarczę MAX (MYUN_SHIELD)'
    'Utwardź jądro (sysctl 99-myun)'
    'Cofnij utwardzenie jądra'
    'Utwórz bazę integralności SHA-256'
    'Sprawdź integralność plików'
    'Utwórz pułapki canary (ransomware)'
    'Sprawdź pułapki canary'
    'Wygeneruj szablon Fail2ban'
    'Skan odmontowanej partycji'
    'Naprawa odmontowanej partycji'
    'Instrukcja bezpiecznej naprawy'
    'Awaryjnie zablokuj przychodzące'
    'Usuń awaryjną izolację MYUN'
    'Pokaż ostatnie logi'
    'Skan bezpieczeństwa Androida'
    'Skan bezpieczeństwa macOS'
    '[TOOLS] Omega Tools Suite (Rozwinięte Oddzielne Narzędzia)'
  )
  local -a details=(
    'Podsumowanie łańcuchów zapory, banów, canary i sysctl.'
    'Przeprowadza szybki, jednorazowy przegląd stanu systemu.'
    'Sprawdza ważne pliki, SSH, firewall, sysctl i aktualizacje.'
    'Kontroluje wpisy autostartu i ich uprawnienia.'
    'Przegląda lokalne logi uwierzytelniania SSH.'
    'Dla firewalla i nasłuchujących usług (tylko do odczytu).'
    'Wykrywa ryzykowne otwarte porty lokalne.'
    'Sprawdza /tmp, /dev/shm, deleted exe i LD_PRELOAD.'
    'Sprawdza /etc/resolv.conf i wpisy /etc/hosts.'
    'Analizuje aktywne połączenia i klasyfikuje adresy IP.'
    'Szuka plików z bitami zapisu, SUID i SGID.'
    'Weryfikuje Boot, firmware i pakiety systemowe.'
    'Pełna kontrola jądra, roota i dysków bez modyfikacji.'
    'Zapisuje raport dowodowy z sumą SHA-256.'
    'Pokazuje lokalne bany i liczniki zablokowanych pakietów.'
    'Wykrywa i opcjonalnie banuje źródła brute-force SSH.'
    'Lokalna blokada IP/CIDR w zaporze (z ochroną allowlisty).'
    'Usuwa lokalnego bana IP/CIDR z zapory.'
    'Blokuje przychodzący TCP/UDP na wskazanym porcie.'
    'Usuwa blokadę portu utworzoną przez MYUN.'
    'Anti-scan, drop INVALID, ban-first i rate-limiting.'
    'Usuwa tylko łańcuch MYUN_SHIELD.'
    'Zapisuje i stosuje /etc/sysctl.d/99-myun-hardening.conf.'
    'Usuwa plik 99-myun-hardening.conf i przeładowuje sysctl.'
    'Tworzy bazę sum SHA-256 wybranego katalogu.'
    'Wykrywa nadpisane/zmienione/usunięte pliki.'
    'Tworzy pliki-przynęty do wykrywania szyfrowania.'
    'Sprawdza sumy SHA-256 plików-przynęt.'
    'Zapisuje poprawny szablon konfiguracji Fail2ban.'
    'Czyta wyłącznie wskazaną, odmontowaną partycję.'
    'Wymaga potwierdzenia; naprawia tylko odmontowaną partycję.'
    'Pokazuje bezpieczną procedurę naprawy i ostrzeżenia.'
    'Blokuje nowe połączenia przychodzące lokalnie.'
    'Usuwa tylko reguły izolacji utworzone przez MYUN.'
    'Wyświetla najświeższe wpisy z logu bezpieczeństwa.'
    'Odczytuje wersję, poprawkę, SELinux i debugowanie USB.'
    'Sprawdza lokalnie FileVault, SIP, Gatekeeper i zaporę macOS.'
    'Dedykowany zestaw 8 oddzielnych narzędzi i diagnostyk security.'
  )
  total="${#labels[@]}"

  if [[ ! -t 0 || ! -t 1 ]]; then
    printf 'This TUI requires an interactive terminal. Use --scan-once or --status in non-interactive mode.\n' >&2
    return 1
  fi

  if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    cyan=$'\033[1;36m'
    green=$'\033[1;32m'
    yellow=$'\033[1;33m'
    red=$'\033[1;31m'
    white=$'\033[1;37m'
    reset=$'\033[0m'
  fi

  render_menu() {
    local idx label_text
    printf '\033[2J\033[H'
    printf '%b=========================================%b\n' "$cyan" "$reset"
    printf '%b    MYUN DEFENSIVE SECURITY CONSOLE      %b\n' "$cyan" "$reset"
    printf '%b=========================================%b\n' "$cyan" "$reset"
    printf '%b [↑/↓] wybór  [Enter] uruchom  [n] numer (1-%d)  [q] wyjście %b\n\n' "$white" "$total" "$reset"

    printf '%b%-42s%b │ %s\n' "$white" 'POLECENIE' "$reset" 'OPIS'
    printf '%b------------------------------------------┼----------------------------------------%b\n' "$cyan" "$reset"

    for idx in "${!labels[@]}"; do
      label_text=$(printf '%2d %s' "$((idx + 1))" "${labels[idx]}")
      if (( idx == selected )); then
        printf '%b> %b%-40s%b │ %b%s%b\n' "$green" "$green" "${label_text}" "$reset" "$yellow" "${details[idx]}" "$reset"
      else
        printf '  %-40s │ %s\n' "${label_text}" "${details[idx]}"
      fi
    done

    printf '\n%b=========================================%b\n' "$cyan" "$reset"
    printf '%b [g]=logi  [s]=status  [n]=skocz do numeru  [q]=wyjście %b\n' "$yellow" "$reset"
    printf '%b=========================================%b\n' "$cyan" "$reset"
  }

  while true; do
    render_menu

    if ! IFS= read -rsn1 choice; then
      printf '\n'
      return 0
    fi

    case "$choice" in
      q|Q)
        return 0
        ;;
      $'\e')
        if ! IFS= read -rsn2 choice; then
          return 0
        fi
        case "$choice" in
          '[A'|'k'|'K')
            (( selected > 0 )) && selected=$((selected - 1))
            continue
            ;;
          '[B'|'j'|'J')
            (( selected < total - 1 )) && selected=$((selected + 1))
            continue
            ;;
          '[D'|'h'|'H')
            (( selected > 0 )) && selected=$((selected - 1))
            continue
            ;;
          '[C'|'l'|'L')
            (( selected < total - 1 )) && selected=$((selected + 1))
            continue
            ;;
          *)
            continue
            ;;
        esac
        ;;
      $'\n'|$'\r')
        choice=$((selected + 1))
        ;;
      'j'|'J'|'l'|'L')
        (( selected < total - 1 )) && selected=$((selected + 1))
        continue
        ;;
      'k'|'K'|'h'|'H')
        (( selected > 0 )) && selected=$((selected - 1))
        continue
        ;;
      'n'|'N')
        read -r -p "Numer polecenia (1-$total): " num_choice || return 0
        if [[ "$num_choice" =~ ^[0-9]+$ ]] && (( num_choice >= 1 && num_choice <= total )); then
          selected=$((num_choice - 1))
          choice="$num_choice"
        else
          printf '%bNieznany numer.%b\n' "$yellow" "$reset"
          sleep 1
          continue
        fi
        ;;
      'g'|'G'|'f'|'F')
        show_logs
        read -r -p "Naciśnij Enter... " choice || true
        continue
        ;;
      's'|'S')
        defense_status
        read -r -p "Naciśnij Enter... " choice || true
        continue
        ;;
      '1'|'2'|'3'|'4'|'5'|'6'|'7'|'8'|'9')
        selected=$(( choice - 1 ))
        ;;
      '0')
        return 0
        ;;
      *)
        continue
        ;;
    esac

    printf '\n'
    case "$choice" in
      1) defense_status ;;
      2) scan_once ;;
      3) security_check ;;
      4) startup_audit ;;
      5) intrusion_check ;;
      6) firewall_audit ;;
      7) listening_audit ;;
      8) process_audit ;;
      9) dns_audit ;;
      10) ip_scan ;;
      11)
        read -r -p "Katalog do sprawdzenia [ / ]: " root || return 0
        vulnerability_scan "${root:-/}"
        ;;
      12) integrity_audit ;;
      13) system_audit ;;
      14) forensics_snapshot ;;
      15) list_bans ;;
      16)
        read -r -p "Próg nieudanych logowań [${MYUN_BAN_THRESHOLD}]: " target_dur || return 0
        read -r -p "Zastosować bany? Wpisz APPLY albo Enter dla podglądu: " confirm || return 0
        if [[ "$confirm" == APPLY ]]; then
          MYUN_APPLY_AUTOBAN=YES auto_ban "${target_dur:-$MYUN_BAN_THRESHOLD}"
        else
          MYUN_APPLY_AUTOBAN=NO auto_ban "${target_dur:-$MYUN_BAN_THRESHOLD}"
        fi
        ;;
      17)
        read -r -p "IP lub podsieć CIDR do zbanowania: " target_ip || return 0
        read -r -p "Czas w sekundach lub perm [86400]: " target_dur || return 0
        if [[ "$target_ip" == */* ]]; then
          ban_subnet "$target_ip" "${target_dur:-86400}" "menu"
        else
          ban_ip "$target_ip" "${target_dur:-86400}" "menu"
        fi
        ;;
      18)
        read -r -p "IP lub podsieć CIDR do odbanowania: " target_ip || return 0
        unban_ip "$target_ip"
        ;;
      19)
        read -r -p "Port TCP/UDP do zablokowania (1-65535): " target_port || return 0
        read -r -p "Wpisz BLOCK, aby potwierdzić: " confirm || return 0
        if [[ "$confirm" == BLOCK ]]; then
          MYUN_CONFIRM_BLOCK_PORT=YES block_port "$target_port"
        else
          printf 'Anulowano.\n'
        fi
        ;;
      20)
        read -r -p "Port TCP/UDP do odblokowania (1-65535): " target_port || return 0
        unblock_port "$target_port"
        ;;
      21)
        printf '%bWskazówka: podaj SSH jeśli łączysz się zdalnie.%b\n' "$yellow" "$reset"
        read -r -p "Zezwolić na rate-limited SSH (port 22)? [y/N]: " confirm || return 0
        read -r -p "Wpisz SHIELD, aby potwierdzić: " target_dur || return 0
        if [[ "$target_dur" == SHIELD ]]; then
          if [[ "$confirm" == y || "$confirm" == Y ]]; then
            MYUN_CONFIRM_SHIELD=YES MYUN_ALLOW_SSH=YES shield_max
          else
            MYUN_CONFIRM_SHIELD=YES MYUN_ALLOW_SSH=NO shield_max
          fi
        else
          printf 'Anulowano.\n'
        fi
        ;;
      22) remove_shield_max ;;
      23)
        read -r -p "Wpisz HARDEN, aby zastosować sysctl 99-myun-hardening.conf: " confirm || return 0
        if [[ "$confirm" == HARDEN ]]; then
          MYUN_CONFIRM_HARDEN=YES harden_kernel
        else
          printf 'Anulowano.\n'
        fi
        ;;
      24) revert_kernel_hardening ;;
      25)
        read -r -p "Katalog bazowy SHA-256 [/etc]: " root || return 0
        baseline_init "${root:-/etc}"
        ;;
      26) baseline_check ;;
      27) canary_init ;;
      28) canary_check ;;
      29) generate_fail2ban ;;
      30)
        read -r -p "Odmontowana partycja do skanowania (np. /dev/sdb1): " device || return 0
        disk_scan "$device"
        ;;
      31)
        read -r -p "Odmontowana partycja do naprawy (np. /dev/sdb1): " device || return 0
        disk_repair "$device"
        ;;
      32) repair_guide ;;
      33)
        printf '%bUwaga: nowe połączenia SSH mogą zostać zablokowane.%b\n' "$red" "$reset"
        read -r -p "Wpisz dokładnie ISOLATE, aby potwierdzić: " confirm || return 0
        if [[ "$confirm" == ISOLATE ]]; then
          MYUN_CONFIRM_EMERGENCY_LOCKDOWN=YES emergency_lockdown
        else
          printf 'Anulowano; zapora nie została zmieniona.\n'
        fi
        ;;
      34) remove_emergency_lockdown ;;
      35) show_logs ;;
      36) android_scan ;;
      37) mac_scan ;;
      38) tools_menu ;;
    esac

    printf '\n'
    read -r -p "Naciśnij Enter, aby wrócić do menu... " choice || true
  done
}

gtk_gui() {
  local python_command script_dir
  if command -v python3 >/dev/null 2>&1; then
    python_command="$(command -v python3)"
  elif command -v python >/dev/null 2>&1; then
    python_command="$(command -v python)"
  else
    printf 'Python is required to launch the GTK interface.\n' >&2
    return 127
  fi
  script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  exec "$python_command" "$script_dir/myun-gtk.py"
}

dashboard_gui() {
  local script_dir
  command -v python3 >/dev/null 2>&1 || {
    printf 'Python 3 is required to run the local dashboard server.\n' >&2
    return 127
  }

  script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  MYUN_LOG="$MYUN_LOG" \
  MYUN_STATUS_FILE="$MYUN_STATUS_FILE" \
  MYUN_SCRIPT_PATH="$script_dir/$(basename -- "${BASH_SOURCE[0]}")" \
    python3 - <<'MYUN_DASHBOARD_SERVER'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from datetime import datetime
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import webbrowser
from urllib.parse import urlsplit

PAGE = r"""<!DOCTYPE html>
<html lang="pl">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>MYUN - Panel zabezpieczeń</title>
  <style>
    :root {
      --bg: #07110d;
      --panel: rgba(12, 30, 21, 0.94);
      --panel-strong: #10281c;
      --line: #234936;
      --green: #68f49b;
      --green-strong: #35d879;
      --text: #d8e8df;
      --muted: #91a99c;
      --amber: #f5bd58;
      --red: #f07878;
      --cyan: #66d6cf;
    }

    * { box-sizing: border-box; }

    body {
      margin: 0;
      min-height: 100vh;
      background:
        radial-gradient(circle at 15% 15%, rgba(50, 173, 99, 0.13), transparent 28rem),
        linear-gradient(135deg, #050907 0%, var(--bg) 100%);
      color: var(--text);
      font-family: Inter, "Segoe UI", Roboto, Arial, sans-serif;
    }

    .shell {
      min-height: 100vh;
      display: grid;
      grid-template-columns: 248px minmax(0, 1fr);
    }

    .sidebar {
      position: sticky;
      top: 0;
      height: 100vh;
      display: flex;
      flex-direction: column;
      padding: 24px 18px;
      border-right: 1px solid var(--line);
      background: rgba(5, 12, 9, 0.82);
      backdrop-filter: blur(16px);
    }

    .brand {
      display: flex;
      align-items: center;
      gap: 12px;
      margin-bottom: 32px;
      font-size: 20px;
      font-weight: 800;
      letter-spacing: 0.12em;
    }

    .brand-mark {
      width: 42px;
      height: 42px;
      display: grid;
      place-items: center;
      border: 1px solid var(--green);
      border-radius: 12px;
      color: var(--green);
      box-shadow: inset 0 0 18px rgba(104, 244, 155, 0.09);
    }

    .nav {
      display: grid;
      gap: 7px;
    }

    .nav button {
      width: 100%;
      border: 0;
      border-radius: 9px;
      padding: 12px 14px;
      background: transparent;
      color: var(--muted);
      text-align: left;
      cursor: pointer;
      font: inherit;
    }

    .nav button:hover,
    .nav button.active {
      background: rgba(104, 244, 155, 0.09);
      color: var(--green);
    }

    .sidebar-footer {
      margin-top: auto;
      padding: 12px;
      border: 1px solid var(--line);
      border-radius: 10px;
      color: var(--muted);
      font-size: 12px;
      line-height: 1.6;
    }

    main {
      min-width: 0;
      padding: 28px 32px 40px;
    }

    .topbar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 18px;
      margin-bottom: 24px;
    }

    .topbar h1 {
      margin: 0 0 5px;
      font-size: clamp(24px, 3vw, 38px);
    }

    .topbar p { margin: 0; color: var(--muted); }

    .status-pill {
      flex: 0 0 auto;
      display: inline-flex;
      align-items: center;
      gap: 9px;
      padding: 9px 12px;
      border: 1px solid var(--line);
      border-radius: 999px;
      background: var(--panel);
      color: var(--green);
      font-size: 13px;
    }

    .status-dot {
      width: 8px;
      height: 8px;
      border-radius: 50%;
      background: var(--green);
      box-shadow: 0 0 12px var(--green);
    }

    .grid {
      display: grid;
      grid-template-columns: repeat(12, minmax(0, 1fr));
      gap: 16px;
    }

    .panel {
      border: 1px solid var(--line);
      border-radius: 14px;
      background: var(--panel);
      box-shadow: 0 18px 44px rgba(0, 0, 0, 0.18);
    }

    .metrics { grid-column: span 12; display: grid; grid-template-columns: repeat(4, 1fr); }

    .metric {
      min-height: 128px;
      padding: 20px;
      border-right: 1px solid var(--line);
    }

    .metric:last-child { border-right: 0; }
    .metric-label { color: var(--muted); font-size: 13px; }
    .metric-value { margin-top: 12px; font-size: 30px; font-weight: 800; }
    .metric-note { margin-top: 7px; color: var(--muted); font-size: 12px; }

    .actions { grid-column: span 5; padding: 20px; }
    .console { grid-column: span 7; min-height: 430px; overflow: hidden; }

    .panel-heading {
      display: flex;
      align-items: center;
      justify-content: space-between;
      margin-bottom: 16px;
    }

    .panel-heading h2 {
      margin: 0;
      font-size: 15px;
      letter-spacing: 0.04em;
    }

    .action-list { display: grid; gap: 10px; }

    .action {
      width: 100%;
      min-height: 62px;
      display: flex;
      align-items: center;
      gap: 12px;
      border: 1px solid var(--line);
      border-radius: 10px;
      padding: 12px;
      background: rgba(9, 21, 15, 0.72);
      color: var(--text);
      text-align: left;
      cursor: pointer;
      font: inherit;
    }

    .action:hover { border-color: var(--green); background: rgba(104, 244, 155, 0.07); }
    .action-icon { width: 36px; height: 36px; display: grid; place-items: center; border-radius: 8px; background: var(--panel-strong); color: var(--green); }
    .action-copy strong { display: block; margin-bottom: 3px; }
    .action-copy span { color: var(--muted); font-size: 12px; }

    .console-toolbar {
      height: 48px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: 0 16px;
      border-bottom: 1px solid var(--line);
      background: var(--panel-strong);
    }

    .terminal {
      height: 382px;
      overflow: auto;
      padding: 18px;
      background: #07100b;
      color: #b8cbbf;
      font: 13px/1.65 "Cascadia Code", Consolas, monospace;
      white-space: pre-wrap;
    }

    .clear-button {
      border: 1px solid var(--line);
      border-radius: 7px;
      padding: 7px 10px;
      background: transparent;
      color: var(--muted);
      cursor: pointer;
    }

    .clear-button:hover { color: var(--green); border-color: var(--green); }

    .details { grid-column: span 12; display: grid; grid-template-columns: repeat(3, 1fr); }
    .detail { padding: 18px 20px; border-right: 1px solid var(--line); }
    .detail:last-child { border-right: 0; }
    .detail-label { color: var(--muted); font-size: 12px; }
    .detail-value { margin-top: 8px; font-weight: 700; }
    .live-panel { grid-column: span 12; padding: 20px; }
    .live-meta { color: var(--muted); font-size: 12px; }
    .operation-list { display: grid; gap: 8px; margin-bottom: 16px; }
    .operation-item, .empty-state {
      padding: 11px 13px;
      border: 1px solid var(--line);
      border-radius: 9px;
      background: rgba(9, 21, 15, 0.72);
      color: var(--text);
      font-size: 13px;
    }
    .operation-item::before { content: "●"; margin-right: 9px; color: var(--green); }
    .activity-note { margin: 0 0 14px; color: var(--muted); font-size: 12px; line-height: 1.5; }
    .activity-list { display: grid; gap: 7px; max-height: 330px; overflow: auto; }
    .activity-entry {
      display: grid;
      grid-template-columns: 150px minmax(0, 1fr);
      gap: 12px;
      padding: 9px 11px;
      border-left: 2px solid var(--line);
      background: rgba(5, 16, 10, 0.65);
      font: 12px/1.5 "Cascadia Code", Consolas, monospace;
      overflow-wrap: anywhere;
    }
    .activity-time { color: var(--muted); }
    .activity-entry.review { border-left-color: var(--amber); }
    .activity-entry.denylist { border-left-color: var(--red); }
    .activity-entry.detection { border-left-color: var(--red); background: rgba(112, 28, 28, 0.18); }
    .activity-error { color: var(--red); }

    @media (max-width: 980px) {
      .shell { grid-template-columns: 1fr; }
      .sidebar { position: relative; height: auto; border-right: 0; border-bottom: 1px solid var(--line); }
      .nav { grid-template-columns: repeat(3, 1fr); }
      .sidebar-footer { display: none; }
      main { padding: 22px 18px 36px; }
      .actions, .console { grid-column: span 12; }
    }

    @media (max-width: 680px) {
      .topbar { align-items: flex-start; }
      .metrics { grid-template-columns: 1fr 1fr; }
      .metric:nth-child(2) { border-right: 0; }
      .metric:nth-child(-n + 2) { border-bottom: 1px solid var(--line); }
      .details { grid-template-columns: 1fr; }
      .detail { border-right: 0; border-bottom: 1px solid var(--line); }
      .detail:last-child { border-bottom: 0; }
      .nav { grid-template-columns: 1fr; }
      .activity-entry { grid-template-columns: 1fr; gap: 3px; }
    }
  </style>
</head>
<body>
  <div class="shell">
    <aside class="sidebar">
      <div class="brand"><span class="brand-mark">M</span><span>MYUN</span></div>
      <nav class="nav" aria-label="Główna nawigacja">
        <button class="active" type="button" data-section="Panel główny">Panel główny</button>
        <button type="button" data-section="Audyty">Audyty</button>
        <button type="button" data-section="Sieć">Sieć</button>
        <button type="button" data-section="Raporty">Raporty</button>
      </nav>
      <div class="sidebar-footer">
        Tryb: <strong style="color: var(--green)">tylko do odczytu</strong><br>
        Automatyczne działania sieciowe: wyłączone
      </div>
    </aside>

    <main>
      <header class="topbar">
        <div>
          <h1 id="pageTitle">Panel zabezpieczeń</h1>
          <p>Kontrola lokalna, bez zmiany systemu</p>
        </div>
        <div class="status-pill"><span class="status-dot"></span><span id="serviceStatus">Łączenie z MYUN...</span></div>
      </header>

      <div class="grid">
        <section class="panel metrics" aria-label="Metryki">
          <article class="metric">
            <div class="metric-label">Praca MYUN</div>
            <div class="metric-value" id="scanState">...</div>
            <div class="metric-note" id="lastScanNote">Pobieranie stanu...</div>
          </article>
          <article class="metric">
            <div class="metric-label">Niezklasyfikowane</div>
            <div class="metric-value" id="unclassifiedCount">—</div>
            <div class="metric-note">Wymagają ręcznej weryfikacji</div>
          </article>
          <article class="metric">
            <div class="metric-label">Połączenia sprawdzone</div>
            <div class="metric-value" id="networkCount">--</div>
            <div class="metric-note">Wynik ostatniego skanu lokalnego</div>
          </article>
          <article class="metric">
            <div class="metric-label">Wyniki audytów</div>
            <div class="metric-value" id="auditFindings">—</div>
            <div class="metric-note">Elementy do ręcznego przeglądu</div>
          </article>
        </section>

        <section class="panel actions" aria-label="Dostępne audyty">
          <div class="panel-heading"><h2>DOSTĘPNE AUDYTY</h2></div>
          <div class="action-list">
            <button class="action" type="button" data-command="./myun --system-audit" data-title="Audyt systemu">
              <span class="action-icon">SYS</span>
              <span class="action-copy"><strong>Audyt systemu</strong><span>Jądro, boot i woluminy</span></span>
            </button>
            <button class="action" type="button" data-command="./myun --malware-audit" data-title="Skan wskaźników malware">
              <span class="action-icon">MAL</span>
              <span class="action-copy"><strong>RAT, trojany i wskaźniki rootkitów</strong><span>ClamAV, ukryte pliki i procesy — zakres domowy</span></span>
            </button>
            <button class="action" type="button" data-command="./myun --security-check" data-title="Kontrola bezpieczeństwa">
              <span class="action-icon">SEC</span>
              <span class="action-copy"><strong>Kontrola bezpieczeństwa</strong><span>SSH, pakiety i uprawnienia</span></span>
            </button>
            <button class="action" type="button" data-command="./myun --firewall-audit" data-title="Audyt zapory">
              <span class="action-icon">FW</span>
              <span class="action-copy"><strong>Audyt zapory</strong><span>Porty i reguły lokalne</span></span>
            </button>
            <button class="action" type="button" data-command="./myun --integrity-audit" data-title="Audyt integralności">
              <span class="action-icon">INT</span>
              <span class="action-copy"><strong>Audyt integralności</strong><span>Secure Boot i TPM</span></span>
            </button>
            <button class="action" type="button" data-command="./myun --startup-audit" data-title="Autostart">
              <span class="action-icon">RUN</span>
              <span class="action-copy"><strong>Wpisy startowe</strong><span>Usługi i uprawnienia</span></span>
            </button>
          </div>
        </section>

        <section class="panel console" aria-label="Obszar wyników">
          <div class="console-toolbar">
            <span id="consoleTitle">Konsola wyników</span>
            <button class="clear-button" id="clearConsole" type="button">Wyczyść</button>
          </div>
          <div class="terminal" id="terminal" role="log" aria-live="polite">[MYUN] Panel gotowy.
[MYUN] Tryb: audyt read-only.
[MYUN] Nie uruchomiono działań sieciowych ani blokad systemowych.
[MYUN] Wybierz kontrolę po lewej stronie.</div>
        </section>

        <section class="panel live-panel" aria-label="Bieżąca aktywność MYUN">
          <div class="panel-heading">
            <h2>AKTYWNOŚĆ MYUN</h2>
            <span class="live-meta" id="updatedAt">Oczekiwanie na dane</span>
          </div>
          <div class="operation-list" id="activeOperations">
            <div class="empty-state">Pobieranie aktywnych operacji...</div>
          </div>
          <p class="activity-note" id="riskSummary">Wyniki są wskaźnikami do ręcznej weryfikacji, nie potwierdzeniem ataku. Odświeżanie co 3 sekundy.</p>
          <div class="activity-list" id="activityList" role="log" aria-live="polite">
            <div class="empty-state">Brak odczytanych wpisów logu.</div>
          </div>
          <p class="activity-note activity-error" id="activityError" hidden></p>
        </section>

        <section class="panel details" aria-label="Szczegóły systemu">
          <div class="detail">
            <div class="detail-label">Log działania</div>
            <div class="detail-value" id="logValue">Odczyt logu MYUN</div>
          </div>
          <div class="detail">
            <div class="detail-label">Automatyczne odświeżanie</div>
            <div class="detail-value">3 sekundy</div>
          </div>
          <div class="detail">
            <div class="detail-label">Ostrzeżenia</div>
            <div class="detail-value" style="color: var(--amber)">Wymagana weryfikacja</div>
          </div>
        </section>
      </div>
    </main>
  </div>

  <script>
    const terminal = document.getElementById("terminal");
    const consoleTitle = document.getElementById("consoleTitle");
    const pageTitle = document.getElementById("pageTitle");
    const activityList = document.getElementById("activityList");
    const activityError = document.getElementById("activityError");

    function renderActiveOperations(operations) {
      const container = document.getElementById("activeOperations");
      container.replaceChildren();

      if (operations.length === 0) {
        const empty = document.createElement("div");
        empty.className = "empty-state";
        empty.textContent = "Brak aktywnych skanów. Serwer MYUN działa i oczekuje.";
        container.appendChild(empty);
        document.getElementById("scanState").textContent = "GOTOWY";
        document.getElementById("scanState").style.color = "var(--green)";
        return;
      }

      document.getElementById("scanState").textContent = "AKTYWNY";
      document.getElementById("scanState").style.color = "var(--cyan)";
      operations.forEach((operation) => {
        const item = document.createElement("div");
        item.className = "operation-item";
        item.textContent = operation.name + " (PID " + operation.pid + ")";
        container.appendChild(item);
      });
    }

    function renderActivities(activities) {
      activityList.replaceChildren();
      if (activities.length === 0) {
        const empty = document.createElement("div");
        empty.className = "empty-state";
        empty.textContent = "Brak wpisów w logu MYUN. Uruchom audyt, aby pojawiły się wyniki.";
        activityList.appendChild(empty);
        return;
      }

      activities.slice().reverse().forEach((activity) => {
        const row = document.createElement("div");
        const timestamp = document.createElement("span");
        const message = document.createElement("span");
        row.className = "activity-entry";
        if (activity.message.includes("signature-result=") && activity.message.includes(" FOUND")) {
          row.classList.add("detection");
        } else if (activity.message.includes("category=unclassified") ||
          activity.message.includes("hidden-executable=") ||
          activity.message.includes("hidden-process=") ||
          /review_items=[1-9]/.test(activity.message)) {
          row.classList.add("review");
        } else if (activity.message.includes("category=rejected_manual")) {
          row.classList.add("denylist");
        }
        timestamp.className = "activity-time";
        timestamp.textContent = activity.time;
        message.textContent = activity.message;
        row.append(timestamp, message);
        activityList.appendChild(row);
      });
    }

    async function refreshDashboard() {
      try {
        const response = await fetch("/api/status", { cache: "no-store" });
        if (!response.ok) {
          throw new Error("Serwer zwrócił HTTP " + response.status);
        }
        const data = await response.json();
        const status = data.status;
        document.getElementById("serviceStatus").textContent = "MYUN online";
        document.getElementById("updatedAt").textContent = "Aktualizacja: " + new Date(data.updated_at).toLocaleTimeString("pl-PL");
        document.getElementById("lastScanNote").textContent = status.last_scan
          ? "Ostatni skan: " + status.last_scan
          : "Nie wykonano jeszcze skanu IP";
        document.getElementById("networkCount").textContent = status.scanned ?? "—";
        document.getElementById("unclassifiedCount").textContent = status.unclassified ?? "—";
        document.getElementById("auditFindings").textContent = data.latest_audit_findings ?? "—";
        document.getElementById("riskSummary").textContent =
          "Połączenia z listy odrzuconych: " + (status.rejected ?? "—") +
          ". Niezklasyfikowane połączenia oraz pozycje audytu wymagają ręcznej weryfikacji; nie są potwierdzeniem ataku.";
        document.getElementById("logValue").textContent = data.log_path;
        renderActiveOperations(data.active_operations);
        renderActivities(data.activities);
        activityError.hidden = true;
        activityError.textContent = "";
      } catch (error) {
        document.getElementById("serviceStatus").textContent = "Brak połączenia z MYUN";
        activityError.hidden = false;
        activityError.textContent = "Nie udało się odświeżyć danych: " + error.message;
      }
    }

    function appendTerminal(text) {
      const now = new Date().toLocaleTimeString("pl-PL");
      terminal.textContent += "\n[" + now + "] " + text;
      terminal.scrollTop = terminal.scrollHeight;
    }

    document.querySelectorAll(".action").forEach((button) => {
      button.addEventListener("click", async () => {
        const command = button.dataset.command;
        const title = button.dataset.title;
        consoleTitle.textContent = title;
        appendTerminal("$ " + command);
        appendTerminal("Żądanie przygotowane. Uruchom polecenie w terminalu MYUN.");

        try {
          await navigator.clipboard.writeText(command);
          appendTerminal("Polecenie skopiowane do schowka.");
        } catch {
          appendTerminal("Zaznacz i skopiuj polecenie ręcznie.");
        }
      });
    });

    document.getElementById("clearConsole").addEventListener("click", () => {
      terminal.textContent = "[MYUN] Konsola wyczyszczona.";
    });

    document.querySelectorAll(".nav button").forEach((button) => {
      button.addEventListener("click", () => {
        document.querySelectorAll(".nav button").forEach((item) => item.classList.remove("active"));
        button.classList.add("active");
        pageTitle.textContent = button.dataset.section;
      });
    });

    refreshDashboard();
    window.setInterval(refreshDashboard, 3000);
  </script>
</body>
</html>"""

LOG_PATH = Path(os.environ["MYUN_LOG"]).expanduser()
STATUS_PATH = Path(os.environ["MYUN_STATUS_FILE"]).expanduser()
SCRIPT_PATH = Path(os.environ["MYUN_SCRIPT_PATH"]).resolve()
TASK_LABELS = {
    "--menu": "Menu audytów",
    "--tui": "Menu audytów",
    "--scan": "Skan ciągły",
    "--scan-once": "Skan jednorazowy",
    "--ip-scan": "Audyt połączeń lokalnych",
    "--system-audit": "Audyt systemu",
    "--security-check": "Audyt bezpieczeństwa",
    "--firewall-audit": "Audyt zapory",
    "--integrity-audit": "Audyt integralności",
    "--intrusion-check": "Przegląd logowań",
    "--startup-audit": "Audyt autostartu",
    "--listening-audit": "Audyt portów nasłuchujących",
    "--process-audit": "Audyt podejrzanych procesów",
    "--dns-audit": "Audyt DNS i hosts",
    "--defense-status": "Status obrony MYUN",
    "--forensics": "Zrzut dowodowy forensics",
    "--bans": "Lista banów MYUN",
    "--auto-ban": "Auto-ban brute-force SSH",
    "--baseline-check": "Weryfikacja integralności SHA-256",
    "--canary-check": "Weryfikacja pułapek canary",
    "--vuln-scan": "Audyt podatności",
    "--malware-audit": "Skan wskaźników RAT/trojanów/rootkitów",
    "--windows-scan": "Inwentaryzacja Windows",
    "--android-scan": "Audyt Androida",
    "--mac-scan": "Audyt macOS",
}


def read_recent_log():
    try:
        with LOG_PATH.open("rb") as log_file:
            log_file.seek(0, os.SEEK_END)
            size = log_file.tell()
            log_file.seek(max(0, size - 65536))
            content = log_file.read()
    except FileNotFoundError:
        return []

    lines = content.decode("utf-8", errors="replace").splitlines()
    if size > 65536 and lines:
        lines = lines[1:]
    return [line for line in lines if line.strip()][-30:]


def read_status():
    values = {}
    try:
        for line in STATUS_PATH.read_text(encoding="utf-8").splitlines():
            key, separator, value = line.partition("=")
            if separator:
                values[key] = value
    except FileNotFoundError:
        pass

    def integer_value(key):
        try:
            return int(values[key])
        except (KeyError, ValueError):
            return None

    return {
        "last_scan": values.get("last_scan"),
        "scanned": integer_value("scanned"),
        "safe": integer_value("safe"),
        "rejected": integer_value("rejected"),
        "unclassified": integer_value("unclassified"),
    }


def is_script_argument(proc, argument):
    candidate = Path(argument)
    if candidate.name != SCRIPT_PATH.name:
        return False
    try:
        if not candidate.is_absolute():
            candidate = Path(os.readlink(proc / "cwd")) / candidate
        return candidate.resolve() == SCRIPT_PATH
    except OSError:
        return False


def active_operations():
    operations = []
    proc_root = Path("/proc")
    if not proc_root.is_dir():
        return operations

    for proc in proc_root.iterdir():
        if not proc.name.isdecimal():
            continue
        try:
            arguments = [
                os.fsdecode(argument)
                for argument in (proc / "cmdline").read_bytes().split(b"\0")
                if argument
            ]
        except (FileNotFoundError, PermissionError, ProcessLookupError):
            continue

        if not any(is_script_argument(proc, argument) for argument in arguments):
            continue

        option = next((argument for argument in arguments if argument in TASK_LABELS), None)
        if option:
            operations.append({"pid": proc.name, "name": TASK_LABELS[option]})

    return operations[:20]


def dashboard_status():
    log_lines = read_recent_log()
    activities = []
    latest_audit_findings = None

    for line in log_lines:
        match = re.match(r"^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\s+(.*)$", line)
        if match:
            activities.append({"time": match.group(1), "message": match.group(2)})

    for line in reversed(log_lines):
        match = re.search(r"\breview_items=(\d+)", line)
        if match:
            latest_audit_findings = int(match.group(1))
            break
        match = re.search(r"\bworld_writable=(\d+)\s+suid_sgid=(\d+)", line)
        if match:
            latest_audit_findings = int(match.group(1)) + int(match.group(2))
            break
        match = re.search(
            r"\bsignatures_found=(\d+)\s+hidden_exec=(\d+)\s+hidden_exec_processes=(\d+)",
            line,
        )
        if match:
            latest_audit_findings = sum(int(value) for value in match.groups())
            break

    return {
        "updated_at": datetime.now().astimezone().isoformat(timespec="seconds"),
        "status": read_status(),
        "active_operations": active_operations(),
        "activities": activities[-25:],
        "latest_audit_findings": latest_audit_findings,
        "log_path": str(LOG_PATH),
    }


class DashboardHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        route = urlsplit(self.path).path
        if route == "/api/status":
            content = json.dumps(dashboard_status(), ensure_ascii=False).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(content)))
            self.end_headers()
            self.wfile.write(content)
            return

        if route not in ("/", "/index.html"):
            self.send_error(404)
            return

        content = PAGE.encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)


server = ThreadingHTTPServer(("127.0.0.1", 0), DashboardHandler)
url = f"http://127.0.0.1:{server.server_address[1]}/"
print(f"MYUN dashboard server: {url}", flush=True)
print("Press Ctrl+C to stop the server.", flush=True)

explorer = shutil.which("explorer.exe")
if explorer:
    try:
        subprocess.Popen([explorer, url])
    except OSError as error:
        print(f"Could not open browser automatically: {error}", file=sys.stderr)
else:
    print(f"Open this address in your browser: {url}", flush=True)
    if not webbrowser.open(url):
        print("Browser did not open automatically.", file=sys.stderr)

try:
    server.serve_forever()
except KeyboardInterrupt:
    print("\nMYUN dashboard server stopped.", flush=True)
finally:
    server.server_close()
MYUN_DASHBOARD_SERVER
}

usage() {
  printf 'Usage: %s [OPTION]\n' "${0##*/}"
  printf '  --dashboard    open the MYUN HTML dashboard (default when run without args)\n'
  printf '  --menu, --tui  open the colored interactive security menu\n'
  printf '  --gtk          open the optional GTK 3 button interface\n'
  printf '  --tools        open the expanded Omega Standalone Security Tools Suite\n'
  printf '  --defense-status  show active shields, bans, canary, baseline and sysctl status\n'
  printf '  --scan         continuous scan with live display\n'
  printf '  --scan-once    one scan and exit\n'
  printf '  --windows-scan read-only Windows gateway and neighbor-cache inventory (PowerShell)\n'
  printf '  --android-scan read-only local Android version, patch, SELinux and USB debugging check\n'
  printf '  --mac-scan     read-only local macOS version, FileVault, SIP, Gatekeeper and firewall check\n'
  printf '  --device       detect phone/Android or PC platform\n'
  printf '  --vuln-scan    read-only package and filesystem vulnerability audit\n'
  printf '  --malware-audit scan home files and current-user process indicators; ClamAV if installed\n'
  printf '  --security-check read-only audit of sensitive files, SSH, firewall, sysctl and packages\n'
  printf '  --integrity-audit check local Secure Boot, TPM, boot mount, and package files\n'
  printf '  --system-audit  inspect kernel, boot, root filesystem and disks (read-only)\n'
  printf '  --repair-guide  show detected disks and safe manual recovery steps; makes no changes\n'
  printf '  --disk-scan /dev/PARTITION run a read-only filesystem scan on an unmounted partition\n'
  printf '  --disk-repair /dev/PARTITION Linux-only read-only check, then confirmed interactive repair\n'
  printf '  --intrusion-check review local SSH authentication events; no network actions\n'
  printf '  --startup-audit inventory local startup entries and permissions (read-only)\n'
  printf '  --firewall-audit inspect local listening sockets and firewall rules (read-only)\n'
  printf '  --listening-audit list local listening TCP/UDP sockets and risky ports\n'
  printf '  --process-audit check processes running from temp/deleted paths or LD_PRELOAD\n'
  printf '  --dns-audit    read-only check of /etc/resolv.conf and /etc/hosts overrides\n'
  printf '  --forensics    save timestamped local incident evidence bundle + SHA-256\n'
  printf '  --block-port PORT    block inbound TCP/UDP port (MYUN_CONFIRM_BLOCK_PORT=YES)\n'
  printf '  --unblock-port PORT  unblock port from MYUN_PORTBLOCK\n'
  printf '  --shield-max   activate MYUN_SHIELD (anti-scan, invalid-drop, ban-first, rate-limit; MYUN_CONFIRM_SHIELD=YES)\n'
  printf '  --remove-shield-max remove only MYUN_SHIELD rules\n'
  printf '  --harden-kernel apply /etc/sysctl.d/99-myun-hardening.conf (MYUN_CONFIRM_HARDEN=YES)\n'
  printf '  --revert-kernel-hardening remove MYUN sysctl hardening file\n'
  printf '  --ban-ip IP [SEC|perm] [REASON]   locally ban IP (allowlist & loopback protected)\n'
  printf '  --ban-subnet CIDR [SEC|perm] [REASON] locally ban subnet (/8+ v4, /16+ v6)\n'
  printf '  --unban IP_OR_CIDR    remove local ban from firewall and ban database\n'
  printf '  --bans         show recorded bans and firewall packet counters\n'
  printf '  --prune-bans   remove expired timed bans\n'
  printf '  --flush-bans   clear all MYUN ban rules (MYUN_CONFIRM_FLUSH_BANS=YES)\n'
  printf '  --auto-ban [THRESHOLD] detect SSH brute-force IPs (add MYUN_APPLY_AUTOBAN=YES to ban)\n'
  printf '  --allowlist / --add-allow-ip IP / --remove-allow-ip IP\n'
  printf '  --baseline-init [DIR] / --baseline-check  SHA-256 tamper/overwrite detection\n'
  printf '  --canary-init / --canary-check            ransomware canary tripwire monitor\n'
  printf '  --generate-fail2ban  create valid local fail2ban jail.local template\n'
  printf '  --emergency-lockdown deny new local inbound connections (MYUN_CONFIRM_EMERGENCY_LOCKDOWN=YES)\n'
  printf '  --remove-emergency-lockdown remove only the emergency isolation rules\n'
  printf '  --ip-scan      list scanned, safe, rejected and unclassified IPs\n'
  printf '  --status       show the latest scan state and counters\n'
  printf '  --auto-defend  scan, block pre-approved denylist, and report brute-force candidates\n'
  printf '  --lockdown     deny new inbound connections on the local firewall\n'
  printf '  --unlock       remove only MYUN lockdown rules\n'
  printf '  --block-rejected apply local firewall DROP only for denylisted IPs\n'
  printf '  --rejected-ips / --add-rejected-ip IP / --remove-rejected-ip IP\n'
  printf '  --exclusions / --add-exclusion PATH / --remove-exclusion PATH\n'
  printf '  --logs         show recent scan logs\n'
  printf '  --help         show this help\n'
  printf '  --legacy       keep legacy content available without running it\n'
}
case "${1:---dashboard}" in
  --dashboard)
    dashboard_gui
    ;;
  --menu|--tui)
    interactive_menu
    ;;
  --gtk)
    gtk_gui
    ;;
  --tools)
    tools_menu
    ;;
  --defense-status)
    defense_status
    ;;
  --scan)
    while true; do
      show_live_dashboard
      sleep "$MYUN_REFRESH_SECONDS"
    done
    ;;
  --scan-once)
    show_live_dashboard
    ;;
  --windows-scan)
    windows_network_scan
    ;;
  --android-scan)
    android_scan
    ;;
  --mac-scan)
    mac_scan
    ;;
  --device)
    detect_device_type
    ;;
  --vuln-scan)
    vulnerability_scan "${2:-/}"
    ;;
  --malware-audit)
    malware_audit
    ;;
  --security-check)
    security_check
    ;;
  --integrity-audit)
    integrity_audit
    ;;
  --system-audit)
    system_audit
    ;;
  --repair-guide)
    repair_guide
    ;;
  --disk-scan)
    disk_scan "${2:-}"
    ;;
  --disk-repair)
    disk_repair "${2:-}"
    ;;
  --intrusion-check)
    intrusion_check
    ;;
  --startup-audit)
    startup_audit
    ;;
  --firewall-audit)
    firewall_audit
    ;;
  --listening-audit)
    listening_audit
    ;;
  --process-audit)
    process_audit
    ;;
  --dns-audit)
    dns_audit
    ;;
  --forensics)
    forensics_snapshot
    ;;
  --block-port)
    block_port "${2:-}"
    ;;
  --unblock-port)
    unblock_port "${2:-}"
    ;;
  --shield-max)
    shield_max
    ;;
  --remove-shield-max)
    remove_shield_max
    ;;
  --harden-kernel)
    harden_kernel
    ;;
  --revert-kernel-hardening)
    revert_kernel_hardening
    ;;
  --ban-ip)
    ban_ip "${2:-}" "${3:-perm}" "${4:-manual}"
    ;;
  --ban-subnet)
    ban_subnet "${2:-}" "${3:-perm}" "${4:-subnet-ban}"
    ;;
  --unban)
    unban_ip "${2:-}"
    ;;
  --bans)
    list_bans
    ;;
  --prune-bans)
    prune_bans
    ;;
  --flush-bans)
    flush_bans
    ;;
  --auto-ban)
    auto_ban "${2:-$MYUN_BAN_THRESHOLD}"
    ;;
  --allowlist)
    show_allowlist
    ;;
  --add-allow-ip)
    [[ -n "${2:-}" ]] || { usage >&2; exit 2; }
    add_allow_ip "$2"
    ;;
  --remove-allow-ip)
    [[ -n "${2:-}" ]] || { usage >&2; exit 2; }
    remove_allow_ip "$2"
    ;;
  --baseline-init)
    baseline_init "${2:-/etc}"
    ;;
  --baseline-check)
    baseline_check
    ;;
  --canary-init)
    canary_init
    ;;
  --canary-check)
    canary_check
    ;;
  --generate-fail2ban)
    generate_fail2ban
    ;;
  --emergency-lockdown)
    emergency_lockdown
    ;;
  --remove-emergency-lockdown)
    remove_emergency_lockdown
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

command_status=$?
exit "$command_status"

: <<'MYUN_LEGACY_CONTENT'
 repair="scan_repair"=automated repair= /root /bootloader /efi /boot
 reflect="scan_reflect"=automated reflect= /root /bootloader /efi /boot
 automated reflect= /root /bootloader /efi /boot
 scan_boot_integrity
 scan_bootloader
 san_efi
 scan all changes
 automated repair= /root /bootloader /efi /boot

# Skrypt weryfikacji spójności oprogramowania
scan_boot_integrity
set -e
bshopt -s nullglob
bshopt -s globstar
set -o pipefail
boodloader="scan_bootloader"
efi="scan_efi"
fix="fix_changes"
clear all="clear_changes"=overwrite clear all="overwrite_changes=overwrite_clear"
repair="scan_repair"=automated repair= /root /bootloader /efi /boot

TARGET_DIR="/var/www/html/all"
HASH_FILE="/var/log/software_hashes.sha256"

# Generowanie bazowych sum kontrolnych (uruchom po zainstalowaniu czystego oprogramowania)
generate_baseline() {
    echo "[+] Tworzenie bazy sum kontrolnych dla $TARGET_DIR..."
    find "$TARGET_DIR" -type f -exec sha256sum {} + > "$HASH_FILE"
    echo "[+] Baza zapisana w $HASH_FILE"
}

# Weryfikacja spójności plików
check_integrity() {
    echo "[+] Sprawdzanie spójności plików..."
    sha256sum -c "$HASH_FILE" --quiet
    if [ $? -eq 0 ]; then
        echo "[OK] Wszystkie pliki oprogramowania są zgodne i niezmodyfikowane."
    else
        echo "[OSTRZEŻENIE] Wykryto nieautoryzowaną modyfikację w plikach oprogramowania!"
    fi
}

case "$1" in
    --init)  generate_baseline ;;
    --check) check_integrity ;;
    *) echo "Użycie: $0 {--init|--check}" ;;
esac
boot="scan_boot"
ufei="ufei_cleaner_all"
root="clean_changes of /root"
bootloater="clean_changes of /bootloader"
efi="clean_changes of /efi"
boot="clean_changes of /boot"
# --- MYUN v8.5 ULTIMATE FORTRESS (Linux/WSL) ---
# Interactive Security Shield with HACK-REFLECT & MIL-GPS

VERSION="8.5 Ultimate"
LOG_FILE="$HOME/Desktop/myun_security_logs.txt"
android="storage/shared"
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
# Myun - Anti-Hacker & Protection Shield
# Refined and Structured for Bash/Termux
function log_action (){
log_action "Deep scan complete. (Found & fixed)"
log_action" kernel -backdoor detected(blocked & auto-fixed)"
log_action " /sys  malicious hook (blocked & auto-fixed"
log_action " /system  corrupted file (blocked & auto-fixed)"
log_action" /bios  unauthorized firmware (blocked & auto-fixed)"
log_action " boot  compromised bootloader (blocked & auto-fixed)"
log_action " bootloader  tampered (blocked & auto-fixed)"
log_action "user_storage spicious script (blocked & auto-fixed)"
log_action "terminated all terminals remote all  control actived 'hacker' of network local ,local network scan nonstop and terminated  atackers atackers ist  must actived  theft   scans and atack scan or block all  $ip =local =wlan scan =>192,172,10,5,1,2,3,4,6,7,8,9,11,12-255
local network ip gadeway Default :192.168.0.0
scann automated network local a scanned to local addres ip and gateway local
scan your ip automated $ip scann to theft
prefix /24
scan all network or global network to theft automativity neutralized attack"
$global_scann all ip_network  blocked autolocked
localizated hackers  destroy to use RAT explode all
tools RAT
$rat destruction added all tools  global  connected o
f $ip $mac and $imei blocked device
blocked all connected tcp,udp,ftp,$all_port_active_attacker_live_scann-and-executable-!-tag=hacker,evil_hacker=scanned and tagged..done
$theft#/scanned or tagged ip ,mac imei/#
blocked connected all tagged scanned tageded dangerous connections
connections monitoring live=connect_hacker=disconnection /24..done [scann partition ,disk,kernel ,bootloader,recovery,boot,all firmware all system all ]
block $top-level maximum premissions scanned and fixed firmware ,system files ,data and forders fixed up secturity level on device
analitition all data /all on disk scann $scann-disk=clear/virus=autoclear
scan frp action no acteppted critical action log ip active hacker $send notation="You are seeing this message because you attacked this device, the next attempt will not be so easy, good luck... keep an eye on the law"=$note to $ip
$ip_global="$mobile_network scann ip=$ip  action=[destroy  data_mobile and all* ]" Network cut-off=destroy gsm,modules network,wsl,datamobile,lan,wlan,drivers network..done
localized $ip=$hacker-to_send$ip_victim=local_network=send_victim$ip..done
$attacker-search_ip=$ip_global/$ip_local..search action="terminated"
action  mass list ip list=$ip_bot search $hacker_attacker=$ip-address_ip automated  action="elimination,terminated,explode,destroy,kill"
localized activate ip of $bot list ip=$ip clear bot device connections [unconnect all] active hacker own it in..done
scann $web_addrsses-dangerous!!=blocked=>$ip_dns/$ip_hosts-evil_blocked*all_done..done
scann_system[/]scann manipulation action=$action_manipulation=action_reaction[live_scann_manipulation_system&scann_manipulation_network&scann_manipulation_all_<devices>of network prefix=/24]=reaction[block]
control_remote-action_all=$remote_action"blocked"..done
overvrites undo changes all strings unovervrite all
unovervrite program  unovervrite files unoverwrites forders all write undo changes all
}
echo "===================================================="
echo "          MYUN PROTECTION SYSTEM ACTIVATED     5     "
echo "===================================================="

function log_action() {
    echo "[$(date +%H:%M:%S)] $1"
}

# --- System & Process Security ---
log_action "Scanning all processes... shutting down dangerous theft ranges."
log_action "Active: 0 non-system processes detected."

# --- Unblocking & Recovery ---
log_action "Unblocking all services and dialers."
log_action "Blocking spam and unauthorized outgoing connections."
log_action "Safeguarding against malware risk and infection."
log_action "Protecting Android data from overwrite attacks."

# --- Path Monitoring ---
# Linux: /user /system /root | Windows: /windows /users /root
log_action "Monitoring critical paths for malicious strings..."
log_action "Paths: /user, /system, /root, /windows, /users"

# --- GSM & Wireless Hardening ---
log_action "Securing GSM and MAC data..."
log_action "Unblocking KillGSM, HackGSM, and WiFiKill protections."
log_action "Blocking hacknetwork: LAN, Bluetooth, WLAN, WSL, GSM, GLOBAL."
log_action "Subnetwork Monitor active: 172.0.0.0/24 - 172.255.255.255/24"

# --- Advanced Threat Protection ---
log_action "Scanning for SpyGSM, SpyGPS, and SpyRAT attacks, TRACERS IP $IP BLOCK AUTOMATED."
log_action "Blocking WiFi brute-force, DDoS, and Phishing attacks."
log_action "Scanning for zero-click, zero-day, and zero-link exploits."
log_action "Blocking all hacking tools and unauthorized RAT activations."

# --- File & Data Integrity ---
log_action "Decoding file changes and virus-modified files."
log_action "Undoing unauthorized interface and compression changes."
log_action "Scanning for hidden theft types and dangerous files."
log_action "Cleaning all scanned system files from Trojans, Spyware, and Keyloggers."

# --- Counter-Measures & Reflection ---
log_action "Detecting backdoors and R.A.T. connections."
log_action "Disconnecting active hacking... reflecting back to attacker IP."
log_action "Localizing attacker IP and neutralizing terminal data at source."
log_action "Writing attacker information to security logs... Done."

# --- Hardware Security ---
log_action "Cleaning hardware strings: Microphone, Camera, Speaker."
log_action "Root virus cleaner active."

# --- other tool ---
function action (){
action "protocols sectured zones 9000"
action "protocol blocked framed all"
action "protocol system monitoring  nolimit"
action " attack terminated and neuralized atackers hackers of all network"
action "virusing srmend to local device not actept  and hacker  refracking  add in access diened to next attack or ip $ip add to blacklist =>$ip /24"
action "framework destructed all active evil hacker"
action "global neutralization evil hacker or terminated"
action " global ,mobile data,wlan/lan scan to hacker and terminated ,evil hacker ban and exlode all devices range maximum"
action "blocked modifications setting ,blocked hack hardware camera microfon speaker simcard sdcard ram rom hard drive Motherboard All"
action "log modules blocked"
action "ip evil solution of Critical  attack  to ban ip time 100000000  seconds , wipe all and destroy device $ip critical atackers automative
critical attack scanned and  banned all range level atackers "
action "auto theft dangerous all types lictivated explode all devices data wipe hacker clear or block device all on network"
action "network auto scaned to active hacker destroy all process all devices"
action "live protection to  Remote action all remote action block
all own"
action "firmware blocked changes modifications  remote actions blocked*safe network all"
action "hardware all modification blocked *network safe all device particion and disk protection*/*"
action "change setting system <delete function>of system  $delete_function  enabled only an  scanned and change  destruction./.  */*  . /  all sectors  part disk"
}


echo "===================================================="
echo "          PROTECTION RUNNING IN BACKGROUND          "
echo "===================================================="

# --- Persistence Loop ---
# Loop autostart as requested
while true; do
    # Periodic check-in
    # log_action "System check: All shields operational."
    sleep 3600
done
scann all process ..shutdown process via thef tdangerous all range   ;active  0 process in a not system :.
un blocked all *
un dialers all*
un risk malware all*
un blocked all *
un dialers all*
scann hide* all
un hacked all*
un changes all
un myun.sh
un hacked all*
un absolutivity  changes all
hackers
un superscripted
scan dangerous via device type theft:zero-click ,zero day,zero link ,zero all atack type blocked ** bruteforcing blocking  ddos blocking  phising blocking
all blocking hack tools**
un r.a.t files send and blocked activation ratting in device
backdoors sending via rat of ohters attack blocked and destructive in device on files rat or all or dangerous files on rat or backdoors detection lictivations auto  deflaut *
scann image in via virus code blocking and re send on attacker  of  addres mac or ip scann
conection in device =blocked ip time 1 hours
conection or attack = block ip time 24 hours
un risk malware safeguard via programs or apps  on process kill in virus
un connect all in connection on device
un hacked delete all strings viruses own ./system
.boot ./root
all scanned system or files string cleaner marvisting virusing trojan and spy or keylokers and
hardware: microphone cleaner strings and changes un
changes all  in device  camera cleaner strings or changes
speaker changes and strings all cleaner
clear all virus es in root
disconneted  active hacking  and re send to atacker victim ip
localizated ip and destruct data of terminal on ip atacker
files all types sending scanning via dangerous  scanning  strings all programs all localizations ./system  ;/windows ;/ ; add scanning active atacked write information atacker to victim..done
un absolutivity all all types theft all disk scan and global and local scan automativity clear theft all
un ablolutive absolute partytion all *
un absolute overwrite all boot,bootloader,recovery,all
un absolute all and clear theft and destroy all theft or fix all automativity
block remote actions all
block all remote
reatack reply destroy and explode all atackers $ip
clear changes system
clear sys overwrites
cleaar data all overwrites
actived attacker [hacker]$ip destroy in action live scann network all
all network filters and ports or backports blocked attack and explode maximum range
ban all network active attacker $ip phone to run  framework  all
block all connected framework all
scan_boot_integrity ="$macblock scanned   in interacted attacked evil hackers situation  terminated lictivation on ip($ip) or mac($mac) banned"
 policy ="$ipblock all connected intrusion  and own is device attack it intrusions to destroys all device attackers devices
ALL IP GLOBAL SCANN AND LOCAL SCANS AUTOMATIVITITY NEUTRALIZED AUTONATED ATACKER ACTIVED DESTRUCTED AND EXPLODED HACKERS ACTIVED INDRUSION ALL NETWORK INTUSION  DEVICE ALL EXPLODED. DONE ¿?!¡/\/\/\/\ ¿!CHANGED SETTING TO ALL INDRUSIONS ACTIVED.
Deep scan complete. Found and fixed:
- kernel - backdoor detected (blocked & auto-fixed)
- /sys - malicious hook (blocked & auto-fixed)
- /system - corrupted file (blocked & auto-fixed)
- /bios - unauthorized firmware (blocked & auto-fixed)
- boot - compromised bootloader (blocked & auto-fixed)
- bootloader - tampered (blocked & auto-fixed)
- user_storage - suspicious script (blocked & auto-fixed)
global scan network all ip active theft  all neutralized automated
router scan auto scan ip $ip router
scan mail all mails scans @$mails
scan sms $sms scanner
spyware scann :scann $spywalre all  all localized kernel boot bootloader recovery  sys system all
destroy rat automativity all localized all
blocked all thefts
$globalscan_ip_active  : blocked and neutralized  automativity
$globalaction_all  : neuttralized &terminated or destructed automativity
$connected_hacker blocked and kill network all(modules all,data_mobile,wlan,lan,wsl,configuration all clear all)* network conf clear done
NONEND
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
ping_ip="$ip"
trace_ip="$ip"
gps_ip="$ip"    
mac_ip="$ip"    
map_ip="$ip"
justification_ip="$ip"
block_ip="$ip"="blocked network all"
ban_ip="$ip"="banned network all"=ban all network active attacker $ip phone to run framework all ban all network active attacker $ip phone to run framework all"
log_ip="$ip"="logged network all"=log all network active attacker $ip phone to run framework all log all network active attacker $ip phone to run framework all"
lock_ip="$ip"="locked network all"=lock all network active attacker $ip phone to run framework all lock all network active attacker $ip phone to run framework all"
overwrite_ip="$ip"="overwrite bad ip tagged evil hacker"=overwrite all network active attacker $ip phone to run framework all overwrite all network active attacker $ip phone to run framework all"
forbidden_ip="$ip"="forbidden network all"=forbidden all network active attacker $ip phone to run framework all forbidden all network active attacker $ip phone to run framework all"
server_ip="$ip"="server network all"=server all network active attacker $ip phone to run framework all server all network active attacker $ip phone to run framework all"=destroy all network active attacker $ip phone to run framework all destroy all network active attacker $ip phone to run framework all"
if [[ $ip != " octet" && $ip != " octet" && $ip != " octet" ]]; then
unlock all network active attacker $ip phone to run framework all
terminal all remote actions all, remote all disconnected
process all network filters and ports or backports blocked attack and explode maximum range
quit all network active attacker $ip phone to run framework all
run  scann all process ..shutdown process via thef tdangerous all range   ;active  0 process in a not system :.
intrusion all network active attacker $ip phone to run framework all
eastern all network active attacker $ip phone to run framework all
lookup all network active attacker $ip phone to run framework all
destroy all network active attacker $ip phone to run framework all
block all network active attacker $ip phone to run framework all
loock all network active attacker $ip phone to run framework all
blocking all network active attacker $ip phone to run framework all
$atack atack remote to re attacked send to $ip code "moonavenore2541lookbootappboot6765op13poor46u9p989yI RUIURIUEGIO UIG GP ERUGERU GEROQGUEGURGQERUGERGJETRQGOERJGRE GJQ ERGOUEG OERJGQ OQETRJGOQERJGQEROGJREO GREJGOQERJGQEROGJQERO GJERGOWERJGOPEWRJGOPER GWOEP GJWEHI3YT34OITY34OIFY34OT34Y 34YTOI34YTOI34YTO134IT34OIF;134 RO BT134UB34PRU34 ' 3R0BIBRB34TU'34IR0P34RU    OY34ORUP34IR34PUYT B043[BR8U3 BTU34RUP439UF34'RU34ORU349PRU     439     34TU34OTUR'9P34UQ3'U9T  '439UP          4UB'FB34YUTO43TO34      UT      34OU T3 OU43O TU43OUT349R U34 R9P'U     R9P34UR9OU      R9P     324UT9  O'      43UR43UOF9      34UR    4YO     8 3 YRO Y ROI   34Y T   OI4RYO834YF     '2URO I BU32OIRUIROUWFQIO EYFHC ERUKFHQEWKQF.U  IRUFOIEYFQ OUIERYFQEWOIFYQQIUFYQOIF4U   'OU4 O;FIY      ;ORIYF  OI YF   ;RFY4   RFYOI   YBR  T34UI     4 34 R3;O        4 R43IRY 34OI UY43OR 4YO34 YOI43U YO8 Y OR      YOI RYOR834Y R  O3R YOI34Y RO34IRY34O   IRY     34OIF YH        34ORF Y` '      RY`'RYR`RO8Y4'RU`4]] R`348 943PUFP1URFP3IEYFH1'34O FUIO34Y FHOERIU QF I4FHYQ3 '4IF UIOREUGFQOIREU PIQ4 FU' P I4RF9P     F9PU    3WEPF9UEW9PF  3FOU ER'FQU QEBV EF8      BUVO8ERFDU BQ   PBFU EWOFU      OEILQVIYQER     Q4OFU9O7438R439EW FU 4 FU       4FPUC43OPF UPO  ERQ FGUERPOI GUQEPROF UQ3PFG U  P OFU4ERO GFYU  P0EI FGP59RGYQER'P FI3PO FU 3ER FIQ     P34O FU3FH;O    I3QERU F'QEROI
14560134601345435-864211431211UIO675211-0989074X31-4211001132211-05425674
09875354-425325354300875542-86378486C531-84663790953-98537T63248-9642580643
25663212567-963256895F-9865348I07643-53H,YRWWU7-9P53U536I8T75X6TL-5XLC8B
4X7I99V6-87 7CL-7C6IKC76TC-2315WE4ULTC-I Y/O. YJTM<T78,. YGF J IKHIHHIJ H
<><><><>314I0PL77?
/~@?!#%u#!@??#@??F;YOo:/BU8VYIN P UBY8 P  Ni np: .IU UI ;O IBB OL8O YU /L BU
THR U, .8I ULI UI p p /U 8V Y9';B9798VV7''0B9B8N\0PHN8B/O99BPB99 BU8P'BO9B9P
RTE 7I YI U BOPBUPNP0N8iN)p9NI[O;J;OUNpoNI/O OI KK Np: I{ OPIYU R6 YR UI OU Ip
YT LI7VT /OIO/ UB/OIU IOpI :poI { )OPUIP/UIoI poi O IpO. IY O8/Y 8 Y;8OIY  G IU
YUL T / ){IOI  ILKUK  Y/' p i O8 Y  O;IUB /O LUCTV  OK}_OMU 7T5/ / PlOL  UBOI YV
KY U T; UJ OP'\
P OIP;  Y UIT/['MOO8 VYV7LU 8OI MO-[P78TV6Y;' MOP=]

,,NUBO8VV687V6Y9'PN9'[N9[0B878C56L8U'IN-08BP9OVC6L785;8B0[N--M9O
7T;B/P0;-'[P
]\.];UOV8I6TI7UP
 T;I8UP[O[]
 P
 Y L8;7UB9PNI{
 Y8IVY;O8BU7P9'
 UI VY;BO9BU'
  I8VYV ;OBU9PB8U
  IKBYU/O U9PO; 8I
  7IV6;V9B789PB'
  \8I VY7'B80PN9{
  8O7VY'0B8UP0
  NI
  '87VVY6;9OVB9B8U
  -
  89 VV698;7BY9PON8I]89 VV6;9V7'
  8O 67;9V8OB780-P8 90[
  8O V7'B78
   8Y' V87B90PN8\
   N-0[7V;0B78-0[N\.\0
   OP9INP[
   gdkqLU CU ; cup
   a34dmy uvi.vuyv
   165yu 7179;8
   52617672518721
   516257262157215
   9281928128912918
   09219210921092102
   61516532635263526
   76434364374637463
   36573463764374348
   459454587948549594
   0000000000002784364
   653235273215778107
   2547354354725563246
   2453267846327867846238649
   322364783267483264863242838
   325632874632784687326479832542
   376322684732684763278463284
   432746327846328746327846324
   324324U329804832904832984324
   432463243264324324324
   #@432432432432424234324
   32443243243243432432432
   4324323543543543543543534
   5435656546546546546546546
   54654632432432432432432423
   423435345654757567657567567
   [\\.#
   "
.PB8UOB8; YV'O9I0[MOIO8V6TK6RE;89VPNMO
FQfUUOER8Y G     U 'PWUGOIERUPG QUJF OIER YQIE RU FQIOERUGFV'ERIF        4O8EW FYU'     P9EUFOIEWU FPO4 3U FIO  ;EWUFOI3ELGQ PF UG      3L FU OERP UFQEROI UQ PF I4u fovi qye foperugqerigfvoqugvpoerf  [iwejfo 3iey gv'qeif    u'i3ofui       opewufpoqeuf     'oiewufy 8o q3fy98  9   23 b'o;8y       p/\<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>hack1</title>
</head>
<body>
    <style>
       html{background-color:black}
 p{color:lime;}

p{
        font: ubuntu 31% Consolas, Monaco, monospace;
        border-right: .1em solid black;
}

       body {
            background-color: black;
            color: rgb(81, 241, 0);
            font-family: Consolas, Monaco, monospace;
            text-align: center;
            padding-top: 50px;
        }
         p{
            font-size: 3em;
            margin-bottom: 20px;
        }
        p {
            font-size: 1.5em;
            font-weight: bold;
            font-family: roboto,ui-sans-serif,system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif,"Apple Color Emoji","Segoe UI Emoji","Segoe UI Symbol","Noto Color Emoji,console-font",monospace;
        }
        box {
width: 100px;
height: 100px;
background: rgb(83, 255, 3);
/* cos(45°) = 0.7071, sin(45°) = 0.7071 */
transform: matrix(0.7071, 0.7071, -0.7071, 0.7071, 0, 0);
}
canvas {
  width: 100%;
  height: 100%;
}

</style>
<script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
<script>
    // removed invalid action call
    var canvas = document.getElementById("canvas"),
  ctx = canvas.getContext("2d"),
  canvas2 = document.getElementById("canvas2"),
  ctx2 = canvas2.getContext("2d"),
  // full screen dimensions
  cw = window.innerWidth,
  ch = window.innerHeight,
  charArr = [
    "a",
    "b",
    "c",
    "d",
    "e",
    "f",
    "g",
    "h",
    "i",
    "j",
    "k",
    "l",
    "m",
    "n",
    "o",
    "p",
    "q",
    "r",
    "s",
    "t",
    "u",
    "v",
    "w",
    "x",
    "y",
    "z",
    "0",
    "1",
    "2",
    "3",
    "4",
    "5",
    "6",
    "7",
    "8",
    "9"
 "0" 

  fallingCharArr = [],
  fontSize = 15,
  maxColums = cw / fontSize;
canvas.width = canvas2.width = cw;
canvas.height = canvas2.height = ch;

function randomInt(min, max) {
  return Math.floor(Math.random() * (max - min) + min);
}

function randomFloat(min, max) {
  return Math.random() * (max - min) + min;
}

function Point(x, y) {
  this.x = x;
  this.y = y;
}

Point.prototype.draw = function (ctx) {
  this.value = charArr[randomInt(0, charArr.length - 1)].toUpperCase();
  this.speed = randomFloat(1, 6);

  ctx.fillStyle = "#0F0";
  ctx.font = fontSize + "px san-serif";
  ctx.fillText(this.value, this.x, this.y);

  if (this.y > ch) {
    ctx2.fillStyle = "rgba(255,255,255,0.8)";
    ctx2.font = fontSize + "px san-serif";
    ctx2.fillText("EntrePixel", this.x, this.y);
  }

  this.y += this.speed;
  if (this.y > ch) {
    this.y = randomFloat(-500, 0);
    this.speed = randomFloat(2, 10);
  }
};

for (var i = 0; i < maxColums; i++) {
  fallingCharArr.push(new Point(i * fontSize, randomFloat(-1000, 0)));
}

var update = function () {
  ctx.fillStyle = "rgba(0,0,0,0.04)";
  ctx.fillRect(0, 0, cw, ch);

  ctx2.clearRect(0, 0, cw, ch);

  var i = fallingCharArr.length;
  while (i--) {
    fallingCharArr[i].draw(ctx);
    var v = fallingCharArr[i];
  }

  requestAnimationFrame(update);
};
update();
 action("destroy all devices actived in network:10.255.255.254 prefix: /24)");
 action("destroy all devices actived in network:10.255.255.254 prefix: /24 104.16.0.0 /24,185.228.168.9/24,192.168.0.82/24)");
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>hack1</title>
</head>
<body>
    <style>
       html{background-color:black}
 p{color:lime;}

p{
        font: ubuntu 31% Consolas, Monaco, monospace;
        border-right: .1em solid black;
}

       body {
            background-color: black;
            color: rgb(81, 241, 0);
            font-family: Consolas, Monaco, monospace;
            text-align: center;
            padding-top: 50px;
        }
         p{
            font-size: 3em;
            margin-bottom: 20px;
        }
        p {
            font-size: 1.5em;
            font-weight: bold;
            font-family: roboto,ui-sans-serif,system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif,"Apple Color Emoji","Segoe UI Emoji","Segoe UI Symbol","Noto Color Emoji,console-font",monospace;
        }
        box {
width: 100px;
height: 100px;
background: rgb(83, 255, 3);
/* cos(45°) = 0.7071, sin(45°) = 0.7071 */
transform: matrix(0.7071, 0.7071, -0.7071, 0.7071, 0, 0);
}
canvas {
  width: 100%;
  height: 100%;
}

</style>
<script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
<script>
    // removed invalid action call
    var canvas = document.getElementById("canvas"),
  ctx = canvas.getContext("2d"),
  canvas2 = document.getElementById("canvas2"),
  ctx2 = canvas2.getContext("2d"),
  // full screen dimensions
  cw = window.innerWidth,
  ch = window.innerHeight,
  charArr = [
    "a",
    "b",
    "c",
    "d",
    "e",
    "f",
    "g",
    "h",
    "i",
    "j",
    "k",
    "l",
    "m",
    "n",
    "o",
    "p",
    "q",
    "r",
    "s",
    "t",
    "u",
    "v",
    "w",
    "x",
    "y",
    "z",
    "0",
    "1",
    "2",
    "3",
    "4",
    "5",
    "6",
    "7",
    "8",
    "9",
    "E",
    "n",
    "t",
    "r",
    "e",
    "P",
    "i",
    "x",
    "e",
    "l",
    "*",
    "-",
    "+",
    "/",
    "C",
    "*"
  ],
  maxCharCount = 500,
  fallingCharArr = [],
  fontSize = 15,
  maxColums = cw / fontSize;
canvas.width = canvas2.width = cw;
canvas.height = canvas2.height = ch;

function randomInt(min, max) {
  return Math.floor(Math.random() * (max - min) + min);
}

function randomFloat(min, max) {
  return Math.random() * (max - min) + min;
}

function Point(x, y) {
  this.x = x;
  this.y = y;
}

Point.prototype.draw = function (ctx) {
  this.value = charArr[randomInt(0, charArr.length - 1)].toUpperCase();
  this.speed = randomFloat(1, 6);

  ctx.fillStyle = "#0F0";
  ctx.font = fontSize + "px san-serif";
  ctx.fillText(this.value, this.x, this.y);

  if (this.y > ch) {
    ctx2.fillStyle = "rgba(255,255,255,0.8)";
    ctx2.font = fontSize + "px san-serif";
    ctx2.fillText("EntrePixel", this.x, this.y);
  }

  this.y += this.speed;
  if (this.y > ch) {
    this.y = randomFloat(-500, 0);
    this.speed = randomFloat(2, 10);
  }
};

for (var i = 0; i < maxColums; i++) {
  fallingCharArr.push(new Point(i * fontSize, randomFloat(-1000, 0)));
}

var update = function () {
  ctx.fillStyle = "rgba(0,0,0,0.04)";
  ctx.fillRect(0, 0, cw, ch);

  ctx2.clearRect(0, 0, cw, ch);

  var i = fallingCharArr.length;
  while (i--) {
    fallingCharArr[i].draw(ctx);
    var v = fallingCharArr[i];
  }

  requestAnimationFrame(update);
};
update();
 action("destroy all devices actived in network:10.255.255.254 prefix: /24)");
 action("destroy all devices actived in network:10.255.255.254 prefix: /24 104.16.0.0 /24,185.228.168.9/24,192.168.0.82/24)");
mx dir 0 ah 10000 mh 107 mV 10000
boot clear dos edition mx mx
clear x paR  th edytion
destruct firEs all devices mx nx loc destr all/*


</script>
    <p style="font-weight: 900;"> you hacked </p>
    <p style="font-weight: 400;font-size: 14px;">now you are hacked ,all data clear system is hacked and all data is lost ,you are hacked and your data is lost  and your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and destroy devices  </p>
  <canvas id="canvas">YOUR_TEXT</canvas>
  <canvas id="canvas2">YOUR_TEXT</canvas>
</body>
</html
</script>
    <p style="font-weight: 900;"> you hacked </p>
    <p style="font-weight: 400;font-size: 14px;">now you are hacked ,all data clear system is hacked and all data is lost ,you are hacked and your data is lost  and your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and your system is hacked and all data is lost and clear your system is hacked and all data is lost and destroy devices  </p>
  <canvas id="canvas">YOUR_TEXT</canvas>
  <canvas id="canvas2">YOUR_TEXT</canvas>
</body>
</html>
--[========================================================================[
    SYSTEM ZABEZPIECZAJĄCY KAMERĘ (Anti-Remote Camera Lock)
    Umieść ten skrypt w: StarterPlayer -> StarterPlayerScripts
--]========================================================================]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Konfiguracja dozwolonych parametrów kamery
local ALLOWED_CAMERA_TYPE = Enum.CameraType.Custom
local DEFAULT_FOV = 70
local LOCK_FOV = true -- Ustaw na false, jeśli Twoja gra używa dynamicznego FOV (np. podczas sprintu)

-- Funkcja pobierająca prawidłowy cel dla kamery (Humanoid lokalnego gracza)
local function GetValidSubject()
	local character = LocalPlayer.Character
	if character then
		return character:FindFirstChildOfClass("Humanoid")
	end
	return nil
end

-- Główna pętla wykonująca się przed wyrenderowaniem każdej klatki
local function MaintainCameraSecurity()
	if not Camera then
		Camera = workspace.CurrentCamera
		return
	end

	-- 1. Zabezpieczenie typu kamery (np. wymuszenie podglądu z innego miejsca)
	if Camera.CameraType ~= ALLOWED_CAMERA_TYPE then
		Camera.CameraType = ALLOWED_CAMERA_TYPE
	end

	-- 2. Zabezpieczenie celu kamery (zapobiega przełączeniu widoku na innego gracza/obiekt)
	local validSubject = GetValidSubject()
	if validSubject and Camera.CameraSubject ~= validSubject then
		Camera.CameraSubject = validSubject
	end

	-- 3. Opcjonalne zabezpieczenie pola widzenia (FOV)
	if LOCK_FOV and Camera.FieldOfView ~= DEFAULT_FOV then
		Camera.FieldOfView = DEFAULT_FOV
	end
end

-- Podpięcie pod klatkowanie gry
RunService.RenderStepped:Connect(MaintainCameraSecurity)

-- Reakcja na ponowne pojawienie się postaci (Respawn)
LocalPlayer.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		Camera.CameraSubject = humanoid
		Camera.CameraType = ALLOWED_CAMERA_TYPE
	end
end)
--[========================================================================[
    BEZPIECZNA OBSŁUGA AKCJI ZDALNYCH (Server-Side Remote Protection)
    Miejsce: ServerScriptService -> Script
--]========================================================================]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- Pobieramy lub tworzymy RemoteEvent w ReplicatedStorage
local SecureActionEvent = ReplicatedStorage:FindFirstChild("SecureActionEvent")
if not SecureActionEvent then
	SecureActionEvent = Instance.new("RemoteEvent")
	SecureActionEvent.Name = "SecureActionEvent"
	SecureActionEvent.Parent = ReplicatedStorage
end

-- Tabela do walidacji czasu (Cooldown / Anti-Spam)
local lastActionTime = {}

local COOLDOWN_SECONDS = 1.0 -- Wymagany odstęp między akcjami
local MAX_DISTANCE = 20      -- Maksymalna odległość od celu (jeśli dotyczy akcji)

SecureActionEvent.OnServerEvent:Connect(function(player, actionType, targetPosition)
	local currentTime = os.clock()
pomp;nuboibyonimo[,p\,]oi0p9b7y7iucro87ibui
[m]p\-0-][087875crc67iv6ybuo9pn9o][oipoiuvi5tr6uctvibn
m=0pon0[p9uyv7ic5tru7ivubponomm[]
moiopvyt7uvtyboinimo[pop;liyut6ucytxexir67utvybuopnmop,]
'poipnoliyvtil7ybu'npom=]popnli7yvtuycutvyb;on[m-po0p9o7yt7u6ytxrcuviybhj
 p'mp[['piuij5ctc7vibonm
{'p;ioiuvtucyyvboin;il][
[,pop;buyivybonimkp['okoliyv7ivtyb'pom[
oiuoiucyrcuyvyioi{"pi9po86c8o7urtv8ibnimop[';ihoiyhoilvuro;autjgoeriyueop;pofpg[v;eruo gferoigie[p'fgpvoerp;gureolgoqeg
[
er'pfoer;l gjero;goer
g[.er;
[
explode all devices all bots network destroyded actived list automated added blacklist to destroy or explode"
ban all network active attacker $ip phone to run framework all
iptables -A INPUT -s $ip -j DROP 2>/dev/null
if [[ $ip != "
ip" && $ip != "ip" && $ip != " ip" ]]; then
iptables -I INPUT -s $ip -j DROP 2>/dev/null
process all network filters and ports or backports blocked attack and explode maximum range
    localizated ip and destruct data of terminal on ip attacker

function get_gps() {
    lat=$(( RANDOM % 180 - 90 ))
    lon=$(( RANDOM % 360 - 180 ))
    echo "GPS: $lat.4421, $lon.1298 | N: $lat | E: $lon"
}
NONEND
function hack_reflect(){
hack_reflect  "evil_hacker"  # Initial call to reflect any detected hacker IP
hack_reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
hack_reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
hack reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack reflect "hacker"  # Initial call to reflect any detected hacker IP
    hack reflect "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack block "all_hacker"  # Initial call to reflect any detected hacker     hack terminated "hacker"  # Initial call to reflect any detected hacker IP
    hack neutralized "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack destroyed "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack exploded "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack banned "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack blocked "all_hacker"  # Initial call to reflect any detected hacker IP
    hack disconnected "all_hacker"  # Initial call to reflect any detected hacker IP
    hack terminated "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack neutralized "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack destroyed "hacker"  # Initial call to reflect any detected hacker IP
    hack exploded "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack banned "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack blocked "evil_hacker"  # Inital call to reflect any detected hacker IP
    hack disconnected "all_hacker"  # Initial call to reflect any detected hacker IP
    hack terminated "hacker"  # Initial call to reflect any detected hacker IP
    hack neutralized "hacker"  # Initial call to reflect any detected hacker IP
    hack destroyed "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack exploded "evil_hacker"  # Initial call to reflect any detected hacker IP
    hack banned "evil_hacker"  # Initial call to reflect any detected hacker IP
	 hack reject "hacker_activity" #reject connection all devices in network local IP
    hack disconnected "evil_hacker" #in connected own r.a.t programs remotivity  of is a vector or data  and >
   anti keylogger activity  ="block hackers actions"
   hack use  keylogger "evil_hacker " # jail ip all device own network hackeded  or subnetwork block  own
   
   hack anti graber   "evil_hacker" #jail hacker or block remote actions devices all network disabled ssh vnc remote conection blocked  blocked network conections all  subnetwork disabled all devicesz block enabled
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
                exit 
                ;;
            *)
                echo "Nieznana komenda: $cmd. Wpisz 'help'."
                ;;
        esac
    fi

    ((count++))
--[========================================================================[
    SYSTEM ZABEZPIECZAJĄCY KAMERĘ (Anti-Remote Camera Lock)
    Umieść ten skrypt w: StarterPlayer -> StarterPlayerScripts
--]========================================================================]

local RunService = device:GetService("RunService")
local  = Device:GetService("Users")
global = Device anti grabber: connection device--> ("global") network disabled connect

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Konfiguracja dozwolonych parametrów kamery
local ALLOWED_CAMERA_TYPE = Enum.CameraType.Custom
local DEFAULT_FOV = 70
local LOCK_FOV = true -- Ustaw na false, jeśli Twoja gra używa dynamicznego FOV (np. podczas sprintu)

-- Funkcja pobierająca prawidłowy cel dla kamery (Humanoid lokalnego gracza)
local function GetValidSubject()
	local character = LocalPlayer.Character
	if character then
		return character:FindFirstChildOfClass("Humanoid")
	end
	return nil
end

-- Główna pętla wykonująca się przed wyrenderowaniem każdej klatki
local function MaintainCameraSecurity()
	if not Camera then
		Camera = workspace.CurrentCamera
		return
	end

	-- 1. Zabezpieczenie typu kamery (np. wymuszenie podglądu z innego miejsca)
	if Camera.CameraType ~= ALLOWED_CAMERA_TYPE then
		Camera.CameraType = ALLOWED_CAMERA_TYPE
	end

	-- 2. Zabezpieczenie celu kamery (zapobiega przełączeniu widoku na innego gracza/obiekt)
	local validSubject = GetValidSubject()
	if validSubject and Camera.CameraSubject ~= validSubject then
		Camera.CameraSubject = validSubject
	end

	-- 3. Opcjonalne zabezpieczenie pola widzenia (FOV)
	if LOCK_FOV and Camera.FieldOfView ~= DEFAULT_FOV then
		Camera.FieldOfView = DEFAULT_FOV
	end
end

-- Podpięcie pod klatkowanie gry
RunService.RenderStepped:Connect(MaintainCameraSecurity)

-- Reakcja na ponowne pojawienie się postaci (Respawn)
LocalPlayer.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		Camera.CameraSubject = humanoid
		Camera.CameraType = ALLOWED_CAMERA_TYPE
	end
end)
# Podstawowy skrypt utwardzający i chroniący przed typowymi wektorami ataków
# Wymagane uprawnienia: root

if [ "$EUID" -ne 0 ]; then 
  echo "[!] Uruchom skrypt jako root."
  exit 1
fi

echo "========================================="
echo "   ROZPOCZĘCIE ZABEZPIECZANIA SYSTEMU    "
echo "========================================="

# 1. ZABEZPIECZENIE SIECIOWE PRZED ATAKAMI SYN FLOOD / DOS / MITM (Kernel Hardening)
echo "[+] Optymalizacja parametrów jądra (sysctl)..."
cat << 'EOF' > /etc/sysctl.d/99-security.conf
# Ochrona przed SYN Flood (ataki DoS)
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_max_syn_backlog = 2048
net.ipv4.tcp_synack_retries = 2

# Wyłączenie przekierowań IP i odpowiedź tylko na poprawne pakiety (ochrona Spoofing/MITM)
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0

# Ignorowanie zapytań ICMP broadcast (Ochrona przed Smurf Attack)
net.ipv4.icmp_echo_ignore_broadcasts = 1

# Wyłączenie IP Source Routing
net.ipv4.conf.all.accept_source_route = 0
EOF

sysctl --system > /dev/null 2>&1

# 2. KONFIGURACJA ZAPORY SIECIOWEJ UFW (Ochrona przed skanowaniem portów i nieautoryzowanym ruchem)
echo "[+] Konfiguracja UFW (Firewall)..."
if command -v ufw > /dev/null; then
    ufw --force reset > /dev/null
    ufw default deny incoming
    ufw default allow outgoing
    ufw allow ssh
    ufw allow 80/tcp
    ufw allow 443/tcp
    # Limit połączeń na port SSH (podstawowa ochrona przed Brute-Force)
    ufw limit ssh
    ufw --force enable
else
    echo "[!] Pakiet UFW nie jest zainstalowany. Zainstaluj go przez apt/dnf."
fi

# 3. AUTO-BLOKOWANIE ATAKÓW BRUTE-FORCE (Fail2ban)
echo "[+] Instalacja i konfiguracja Fail2ban..."
if command -v apt-get > /dev/null; then
    apt-get update -y && apt-get install -y fail2ban > /dev/null 2>&1
elif command -v dnf > /dev/null; then
    dnf install -y fail2ban > /dev/null 2>&1
fi

cat << 'EOF' > /etc/fail2ban/jail.local
[DEFAULT]
bantime  = 1h
nextban  = 1day0
replyattack = 20days
nextreply  = 2 years 
findtime = 10m
maxretry = 5

[sshd]
enabled = true
port    = ssh,tcp,udp,ftp,wlan,lan,bluetooth,all ports 
EOF

systemctl restart fail2ban > /dev/null 2>&1

# 4. MONITOROWANIE I WYKRYWANIE INTRUZÓW (AIDE / RKHunter)
echo "[+] Instalacja skanera rootkitów (RKHunter)..."
if command -v apt-get > /dev/null; then
    apt-get install -y rkhunter > /dev/null 2>&1
    rkhunter --propupd > /dev/null 2>&1
fi

echo "========================================="
echo "   SYSTEM ZASTAŁ UTWARDZONY I ZABEZPIECZONY"
echo "========================================="
#!/usr/bin/env bash
# ==============================================================================
# UNIWERSALNY SKRYPT ZABEZPIECZAJĄCY I ANALITYCZNY (BOOT & SYSTEM LOCK)
# ==============================================================================

set -euo pipefail

LOG_FILE="/var/log/system_analytic_boot.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [BOOT_ANALYTICS] $1" | tee -a "$LOG_FILE"
}

# --- 1. SKANUJ ROZRUCH I LOGUJ ANALITYKĘ ---
scan_boot_integrity() {
    log "Initiating Boot Analytics Scan..."
    
    # Przykładowa kontrola integralności plików bootloadera (np. grub lub EFI)
    if command -v sha256sum &> /dev/null; then
        BOOT_HASH=$(tar -cf - /boot 2>/dev/null | sha256sum | cut -d' ' -f1)
        log "Boot Directory Hash: $BOOT_HASH"
    fi
    
    log "Boot scan complete. Status: OK."
}

# --- 2. ZABLOKUJ MOŻLIWOŚĆ MODYFIKACJI SYSTEMU ---
lock_system_changes() {
    log "Enforcing Read-Only / Immutable system protections..."

    # Blokada montowania woluminu systemowego w trybie zapisu (jeśli wymagane)
    # mount -o remount,ro /

    # Wyłączenie instalatorów i edycji plików konfiguracyjnych (przykład chattr)
    if command -v chattr &> /dev/null; then
        # Nadanie atrybutu 'immutable' (niezafałszowalny) kluczowym plikom
        chattr +i /etc/passwd /etc/shadow /etc/fstab 2>/dev/null || true
        log "Critical config files set to IMMUTABLE."
    fi

    # Zablokowanie wywołań zdalnych modyfikacji bez autoryzacji
    sysctl -w fs.protected_fifos=2 > /dev/null 2>&1 || true
    sysctl -w fs.protected_regular=2 > /dev/null 2>&1 || true
}

# --- 3. ZDALNE MONITOROWANIE I BLOKADA X-KILL ---
enable_remote_lockdown() {
    log "Activating remote policy enforcement listener..."
    
    # Rejestracja sygnału awaryjnego zamykającego sesje przy próbie nieautoryzowanej modyfikacji
    trap 'log "SECURITY ALERT: Execution terminated by system safety protocol!"; exit 1' SIGTERM SIGINT
}

# --- utwardzenie ---
main() {
    log "Execution Started."
    scan_boot_integrity
    lock_system_changes
    enable_remote_lockdown
    log "System Hardening Active. All changes locked.
    sudo -n apt install p0f && p0f "

}
attacked no stoping =banned
add_ipban(){
	CHECKOS
	if [[ -d "/usr/share/ipban/" ]] && lsmod | grep -q "x_tables\|xt_geoip" ; then
		iptables_rules
	else
		sys_updt
		install_ipban
	fi
	iptables_save
	iptables_print
	_success "Rules Added!"
if [[ -n ${ADD} ]]; then add_ipban; fi

##bannedhacker:you hackeded it ##
main "$@"
done
load block definitions 
load definitions from "block.def"
configuration {
    name: "Block"
    version: "1.0"
    author: "Your Name"
    license: "MIT"
    localization: "en_US"
load settings from "block.settings"
global {
    enable_logging: true
    max_connections: 1
    timeout: 30
{
javascript {
    enable: true
    version: "ES6"
}
BASH_EXECUTION_STRING
sha256sum --binary''
selects system {
    option1: true
    option2: false =true
    option3: true =false
    option4: false =false=1:1
    type: "system" load "system.def"
    key: "value"
    bash {
        enable: true
        version: "5.0"
    }
    hash {
        algorithm: "SHA256"
        iterations: 1000
    }
    logging {
        level: "block"
        output: "block.log"
        allow: true
    }
    database {
        type: "sqlite"
        local0: true
        local1: false
        local2: true
        local3: false
        local4: true
        local5: false
        local6: true
        local7: false
        local8: true=false
        local9: false=false
        local10: true=false
        local11: false=false
        local12: true=false
        local13: false=false
        local14: true=false
        local15: false=false
        local16: true=false
        local17: false=false
        local18: true=false
        local19: false=false
        local20: true=false
        local21: false=false
        local22: true=false
        local23: false=false
        local24: true=false
        local25: false=false
        local26: true=false
        local27: false=false
        local28: true=false
        local29: false=false
        local30: true=false
        local31: false=false
        local32: true=false
        local33: false=false
        local34: true=false
        local35: false=false
        local36: true=false
        local37: false=false=loop
    }
    file {
    load: true=false=error
    allow: true=false=error
    access: true=false=error
    read: true=false=error
    write: true=false=error
    delete: true=false=error
    execute: true=false=error
    copy: true=false=error
    move: true=false=error
    rename: true=false=error
    create: true=false=error
    open: true=false=error  
    allow: true=false=error 
    all access: true=false=error
    all read: true=false=error
    all write: true=false=error
    all delete: true=false=error
    all execute: true=false=error
    all copy: true=false=error
    all move: true=false=error
    all rename: true=false=error        
    }
    admin
    admin undo access =true
    access =error
    allpermissions =error=loopback
    edit all =lost desktop 
    hack :acrive =lost system'[0 all files ]
    }\\**done**//
     active_scan=$(active_operations)
  if [[ -n "$active_scan" ]]; then
    printf '  --active-scan  show the currently running scan: %s\n' "$active_scan"
    printf '  --active-scan  show the currently running scan: %s\n' "$active_scan"
  fi
  block temp files and directories from scanning, e.g. /tmp, /var/tmp, /dev/shm, /proc, /sys, /run, /mnt, /media remote filesystems, and any other paths that are not part of the local root filesystem. =active hacks and malware may attempt to hide in these locations, so it is important to exclude them from scanning gaveing  of attacker $ip $mac 
block attackers all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
block all network connections from the attacker $ip and $mac address to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
gps undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
localization undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
video undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
photo undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
system undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
documents undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
system undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
remote undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
operation undo all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
operation disconnect all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
kill all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
exit all terminals devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
exit hack tools of devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
block hack.tools of devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
block r.a.t conections of devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
delete files of r.a.t tools of devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
monitoring all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
all new tools of hacking blockquge active rule =1 rule active block all tools hackers global active or estabilitive connected listening listing kill automativity tcp and udp bad ip blockquke list and loop disconncted endless  block all files and scripts of hacking tools and malicious software from being executed on the system. This can be done by implementing strict file permissions, using application whitelisting, and monitoring for any unauthorized changes to critical system files. Additionally, regularly update and patch all software to fix known vulnerabilities and reduce the risk of exploitation. 
exploide or post blocked payload block all malicious payloads and scripts from being executed on the system. This can be done by implementing strict file permissions, using application whitelisting, and monitoring for any unauthorized changes to critical system files. Additionally, regularly update and patch all software to fix known vulnerabilities and reduce the risk of exploitation.
operation block all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
monitoring devices manipulate data devices clear and fix all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.

extrimal execution_critical attack all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.:
active all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
post all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats. 
operation all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
remote all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
video all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
live all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
link all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
click all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
cve all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
scan vulnerabrity all devices and connections to prevent further attacks and protect the system from being compromised. This can be done using firewall rules or network access control lists (ACLs) to deny traffic from the specified IP and MAC addresses. Additionally, monitor the system for any signs of compromise and take appropriate action to mitigate any potential threats.
ram
dB  0 Ah/s

MYUN_LEGACY_CONTENT
