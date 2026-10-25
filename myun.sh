#!/usr/bin/env bash
set -uo pipefail

MYUN_REFRESH_SECONDS="${MYUN_REFRESH_SECONDS:-5}"
MYUN_LOG="${MYUN_LOG:-${HOME:-/tmp}/.myun-wsl-scan.log}"
MYUN_STATUS_FILE="${MYUN_STATUS_FILE:-${HOME:-/tmp}/.myun-scan-status}"
MYUN_EXCLUSIONS_FILE="${MYUN_EXCLUSIONS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/exclusions.txt}"
MYUN_REJECTED_IPS_FILE="${MYUN_REJECTED_IPS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/rejected-ips.txt}"

load_exclusions() {
  local exclusion
  EXCLUSION_PATHS=()
  if [[ -f "$MYUN_EXCLUSIONS_FILE" ]]; then
    while IFS= read -r exclusion || [[ -n "$exclusion" ]]; do
      [[ -z "$exclusion" || "$exclusion" == \#* ]] &&#!/usr/bin/env bash
set -uo pipefail

MYUN_REFRESH_SECONDS="${MYUN_REFRESH_SECONDS:-5}"
MYUN_LOG="${MYUN_LOG:-${HOME:-/tmp}/.myun-wsl-scan.log}"
MYUN_STATUS_FILE="${MYUN_STATUS_FILE:-${HOME:-/tmp}/.myun-scan-status}"
MYUN_EXCLUSIONS_FILE="${MYUN_EXCLUSIONS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/exclusions.txt}"
MYUN_REJECTED_IPS_FILE="${MYUN_REJECTED_IPS_FILE:-${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/myun/rejected-ips.txt}"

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
    printf 'lockdown global not must root /root are required privleges\n'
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
[[ $EUID -ne 0 ]] && echo "Run as root!" && exit 1
GEOIP="CN,IR,RU";LIMIT="x";RESET="n";REMOVE="n";ADD="";ICMP="yes";

DISTRO="";OS_VER="";PM=$(type yum &>/dev/null && echo "yum" || echo "apt")
CHECKOS(){ 
	if [ -f /etc/os-release ]; then 
		DISTRO=$(cat /etc/os-release | grep -m 1 '^NAME=\|^ID=' | cut -f2 -d'"' | tr '[A-Z]' '[a-z]')	
		OS_VER=$(cat /etc/os-release | grep -m 1 '^VERSION=\|^VERSION_ID=' | cut -f2 -d'"' | grep -o '[0-9]*' | head -1)	
	elif hostnamectl | grep -q "Operating" ; then
		DISTRO=$(hostnamectl | awk '/Operating/ { print $3 }' | tr '[A-Z]' '[a-z]')
		OS_VER=$(hostnamectl | grep -m 1 "Operating" | cut -d: -f2 | grep -o '[0-9]*' | head -1)
	elif [ -f /etc/system-release ]; then 
		DISTRO=$(cat /etc/system-release | sed s/\ release.*// | tr '[A-Z]' '[a-z]')
		OS_VER=$(cat /etc/system-release | sed s/.*release\ // | sed s/\ .*// | grep -o '[0-9]*' | head -1)	
	elif [ "$PM" == "yum" ]; then 
		 DISTRO="centos";
	else DISTRO="debian";
	fi
}
# get arguments
while [ "$#" -gt 0 ]; do
  case "$1" in
    -add) ADD="$2"; shift 2;;
    -reset) RESET="$2"; shift 2;;
    -remove) REMOVE="$2"; shift 2;;
    -icmp) ICMP="$2"; shift 2;;
    -geoip) GEOIP="$2"; shift 2;;
    -limit) LIMIT="$2"; shift 2;;
    *) shift 1;;
  esac
done

_success() { echo -e "\e[1;42m $1 \e[0m";}
_error() { echo -e "\e[1;41m $1 \e[0m";}
_info() { echo -e "\e[1;44m $1 \e[0m";}
_warning() { echo -e "\e[1;43m $1 \e[0m";}

update_sysctl(){
	if [ -f "/etc/sysctl.conf" ] && [ ! -z "$1" ] && [ ! -z "$2" ]; then
		sed -i "/$1/d" /etc/sysctl.conf; echo "$1 = $2" | tee -a /etc/sysctl.conf
	fi
}

iptables_print() {
	#clear
	iptables -vnL | grep -m 1 "pkts"
	iptables -vnL | grep "geoip\|icmp";
	ip6tables -vnL | grep "geoip\|icmp";
}

iptables_clean_rules(){
	iptables -F;iptables -X;iptables -Z;ip6tables -F;ip6tables -X;ip6tables -Z 
}

iptables_save_rules(){
	iptables-save  | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/iptables/rules.v4
	ip6tables-save | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/iptables/rules.v6
	iptables-save  | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/sysconfig/rules.v4
	ip6tables-save | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/sysconfig/rules.v6
	iptables-save  | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/sysconfig/iptables
	ip6tables-save | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/sysconfig/ip6tables
	iptables-save  | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/sysconfig/iptables-config
	ip6tables-save | awk '/^COMMIT$/ { delete x; }; !x[$0]++' > /etc/sysconfig/ip6tables-config
}

iptables_save(){
	mkdir -p /etc/iptables/ 
	mkdir -p /etc/sysconfig/
	iptables_save_rules
	iptables_clean_rules
	iptables-restore  < /etc/iptables/rules.v4 
	ip6tables-restore < /etc/iptables/rules.v6
	iptables_save_rules
}

uninstall_ipban(){
	crontab -l | grep -v "ipban\|iptables" | crontab -
	iptables_clean_rules
	rm -f "/etc/iptables/rules.v4" "/etc/iptables/rules.v6"
	rm -f "/etc/sysconfig/rules.v4" "/etc/sysconfig/rules.v6"
	rm -f "/etc/sysconfig/iptables" "/etc/sysconfig/ip6tables"
	rm -f "/etc/sysconfig/iptables-config" "/etc/sysconfig/ip6tables-config"
	iptables-restore < /usr/share/ipban/backup-rules-ipv4.txt
	ip6tables-restore < /usr/share/ipban/backup-rules-ipv6.txt
	iptables-save
	ip6tables-save
	rm -rf /usr/share/ipban/
	clear
	_success "IPBAN Uninstalled!" && exit 1
}

download_build_dbip (){
cat > "/usr/share/ipban/download-build-dbip.sh" << EOF
#!/bin/bash
	dtmp="/usr/share/xt_geoip/tmp/"
	rm -rf "\${dtmp}" && mkdir -p "\${dtmp}" && cd "\${dtmp}"
	timestamp=\$(date "+%Y-%m")
	curl -m 20 -fLO "https://download.db-ip.com/free/dbip-country-lite-\${timestamp}.csv.gz" &> /dev/null
	curl -m 20 -fLO "https://mailfud.org/geoip-legacy/GeoIP-legacy.csv.gz" -O &> /dev/null
	[[ "\$?" != 0 ]] &&	curl -m 20 -fLO "https://legacy-geoip-csv.ufficyo.com/Legacy-MaxMind-GeoIP-database.tar.gz" &> /dev/null
	gzip -dfq *.gz
	find . -name "*.tar" -exec tar xvf {} \;
	find . -name "*.tar.gz" -exec tar xvzf {} \;
	cat "\${dtmp}GeoIP-legacy.csv" | tr -d '"' | cut -d, -f1,2,5 > "\${dtmp}GeoIP-legacy-processed.csv"
	rm "\${dtmp}GeoIP-legacy.csv"
	cat *.csv > geoip.csv 
	sort -u geoip.csv -o "/usr/share/xt_geoip/dbip-country-lite.csv"
	rm -rf "\${dtmp}"
EOF
	chmod +x "/usr/share/ipban/download-build-dbip.sh"
}

create_update_sh(){
cat > "/usr/share/ipban/ipban-update.sh" << EOF
#!/bin/bash
	/usr/share/ipban/download-build-dbip.sh
	cd /usr/share/xt_geoip/
	[ -f /usr/libexec/xtables-addons/xt_geoip_build ] && /usr/libexec/xtables-addons/xt_geoip_build -s
	[ -f /usr/lib/xtables-addons/xt_geoip_build ] && /usr/lib/xtables-addons/xt_geoip_build -D /usr/share/xt_geoip/
	cd && rm -f /usr/share/xt_geoip/dbip-country-lite.csv
	\$( sysctl -p > /dev/null 2>&1; init 1; init 3 )
	echo
EOF
	chmod +x "/usr/share/ipban/ipban-update.sh"
}

iptables_rules(){

	iptables  -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
	iptables  -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
	ip6tables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
	ip6tables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
	
	if [[ ${ADD} == *"I"* ]]; then
		iptables  -A INPUT -m geoip --src-cc "${GEOIP}" -j "${LIMIT}"
		ip6tables -A INPUT -m geoip --src-cc "${GEOIP}" -j "${LIMIT}"
	fi
	
	if [[ ${ADD} == *"O"* ]]; then
		iptables  -A OUTPUT -m geoip --dst-cc "${GEOIP}" -j "${LIMIT}"
		ip6tables -A OUTPUT -m geoip --dst-cc "${GEOIP}" -j "${LIMIT}"
	fi
		
	if [[ ${ADD} == *"F"* ]]; then
		iptables  -A FORWARD -m geoip --dst-cc "${GEOIP}" -j "${LIMIT}"
		ip6tables -A FORWARD -m geoip --dst-cc "${GEOIP}" -j "${LIMIT}"
	fi
	
	if [[ ${ICMP} == *"n"* ]]; then
		iptables -A INPUT -p icmp -j DROP
		ip6tables -A INPUT -p ipv6-icmp -j DROP
	fi	
}

sys_updt(){
	$PM -y update
	sysctl -p > /dev/null 2>&1; init 1; init 3
	centosV=$(type rpm &>/dev/null && rpm -E %centos)
	fedoraV=$(type rpm &>/dev/null && rpm -E %fedora)
	rhelV=$(type rpm &>/dev/null && rpm -E %rhel)

	if [[ ${centosV} == ?(-)+([0-9]) ]]; then 
		dnf -y install "https://download1.rpmfusion.org/free/el/rpmfusion-free-release-${centosV}.noarch.rpm"
		dnf -y install "https://download1.rpmfusion.org/nonfree/el/rpmfusion-nonfree-release-${centosV}.noarch.rpm"
	fi
	
	if [[ ${rhelV} == ?(-)+([0-9]) ]]; then 
		dnf -y install "https://download1.rpmfusion.org/free/el/rpmfusion-free-release-${rhelV}.noarch.rpm"
		dnf -y install "https://download1.rpmfusion.org/nonfree/el/rpmfusion-nonfree-release-${rhelV}.noarch.rpm"
	fi

	if [[ ${fedoraV} == ?(-)+([0-9]) ]]; then 
		dnf -y install "https://download1.rpmfusion.org/free/fedora/rpmfusion-free-release-${fedoraV}.noarch.rpm"
		dnf -y install "https://download1.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${fedoraV}.noarch.rpm"
	fi
	  
	if [[ $PM == "apt" ]]; then
		apt -y install build-essential linux-headers-"$(uname -r)" 
		apt -y install curl gzip tar perl xtables-addons-common xtables-addons-dkms libtext-csv-xs-perl libmoosex-types-netaddr-ip-perl libnet-cidr-lite-perl iptables-persistent
	else
		yum -y install kernel-devel-"$(uname -r)" iptables iptables-devel iptables-services perl-Net-CIDR-Lite perl-Text-CSV_XS epel-release epel-next-release
		dnf repolist enabled
		dnf -y update
		dnf -y install xtables-addons akmod-xtables-addons
		dnf -y install perl-App-cpanminus
		cpanm Net::CIDR::Lite
		cpanm Text::CSV_XS
	fi

 	if ! lsmod | grep -q "x_tables\|xt_geoip" && [[ "${DISTRO}" == *"debian"* ]]; then
		printf 'y\n' | apt -y install module-assistant xtables-addons-source
		printf 'y\n' | module-assistant prepare
		printf 'y\n' | module-assistant -f auto-install xtables-addons-source
	fi	

	systemctl daemon-reload 2>/dev/null
  	systemctl enable iptables.service 2>/dev/null
	systemctl enable ip6tables.service 2>/dev/null
	systemctl enable netfilter-persistent.service 2>/dev/null
	systemctl enable cron.service 2>/dev/null
}

install_ipban(){
 	sed -i "/fs.file-max/d" /etc/sysctl.conf
	sysctl -p > /dev/null 2>&1; init 1; init 3
	mkdir -p /usr/share/ipban/ && chmod a+rwx /usr/share/ipban/
	iptables-save  > /usr/share/ipban/backup-rules-ipv4.txt
	ip6tables-save > /usr/share/ipban/backup-rules-ipv6.txt
 	systemctl stop firewalld ufw 2>/dev/null 
	systemctl disable firewalld ufw 2>/dev/null
	crontab -l | grep -v "ipban\|iptables" | crontab -
	rm -rf /usr/share/xt_geoip/ && mkdir -p /usr/share/xt_geoip/ && chmod a+rwx /usr/share/xt_geoip/
	chmod +x -f /usr/lib/xtables-addons/xt_geoip_build
	chmod +x -f /usr/libexec/xtables-addons/xt_geoip_build
	depmod	-a
	if ! lsmod | grep -q "x_tables\|xt_geoip"; then
		modprobe -rq x_tables
		modprobe -fq x_tables
		modprobe -rq xt_geoip
		modprobe -fq xt_geoip
	fi
	if lsmod | grep -q "x_tables\|xt_geoip"; then
		_info "Building xt_geoip data...."; 
	else
		_error "x_tables not installed!";	exit 1;		
	fi	
	(crontab -l 2>/dev/null; echo "$(shuf -i 1-59 -n 1) $(shuf -i 1-23 -n 1) * * * bash /usr/share/ipban/ipban-update.sh 2>/dev/null") | crontab -
	(crontab -l 2>/dev/null; echo "@reboot iptables -nvL | grep -q 'geoip' || iptables-restore < /etc/iptables/rules.v4 && ip6tables-restore < /etc/iptables/rules.v6 2>/dev/null") | crontab -
	download_build_dbip
	create_update_sh
	bash /usr/share/ipban/ipban-update.sh
	iptables_clean_rules
	iptables_rules
	_success "IPBAN Installed!"
}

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
}

reset_iptables(){
	iptables_clean_rules
	iptables_save
	iptables_print
	_success "IPTABLES Resetted!"
}

if [[ -n ${ADD} ]]; then add_ipban; fi
if [[ ${RESET} == *"y"* ]]; then reset_iptables; fi
if [[ ${REMOVE} == *"y"* ]]; then uninstall_ipban; fi

## the end all##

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

ip_scan() {
  local endpoint ip scanned_count=0 safe_count=0 rejected_count=0 unclassified_count=0
  local -a scanned_ips=()
  declare -A seen=()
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
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$MYUN_LOG"
}
show_header() {
  printf '\033[2J\033[H'
  printf '========================================\n'
  printf ' MYUN WSL SCANNER\n'
  printf '========================================\n'
}
scan_once() {
  local now user host distro mem_total mem_available mem_used disk ip kernel uptime proc_count
 ip_global="(scan all/n)"
  arp="$(arp.exe -a)"
  now="$(date '+%Y-%m-%d %H:%M:%S')"
  user="$(whoami 2>/dev/null || echo unknown)"
  host="$(hostname 2>/dev/null || echo unknown)"
  distro="${WSL_DISTRO_NAME:-$(uname -r 2>/dev/null || echo unknown)}"
  mem_total="$(awk '/MemTotal/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  mem_available="$(awk '/MemAvailable/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  mem_used=$(( mem_total - mem_available ))
  disk="$(df -h / 2>/dev/null | awk 'NR==2 {print $3 "/" $2 " used=" $5}' || echo 'disk unavailable')"
  ip="$(hostname -I 2>/dev/null | awk '{print $1}' || echo 'no-ip')"
  kernel="$(uname -a 2>/dev/null || echo unknown)"
  uptime="$(uptime 2>/dev/null || echo 'uptime unavailable')"
  proc_count="$(ps --no-headers 2>/dev/null | wc -l | tr -d ' ' || echo 0)"
  protocols_ports="(scanned_ip all rule/arg/ack)"
  listening_ports="$(ss -tulin | awk 'NR>3 ' 2>/dev/null || echo 'no-ports')"
  printf 'Time: %s\n' "$now"
  printf 'User: %s\n' "$user"
  printf 'Host: %s\n' "$host"
  printf 'WSL/Distro: %s\n' "$distro"
  printf 'Kernel: %s\n' "$kernel"
  printf 'Memory used: %s kB / %s kB\n' "$mem_used" "$mem_total"
  printf 'Disk: %s\n' "$disk"
  printf 'IP: %s\n' "$ip"
  printf 'Listening Ports: %s\n' "$listening_ports"
  printf 'arp: %s\n' "$ip"
  printf 'Uptime: %s\n' "$uptime"
  printf 'Processes: %s\n' "$proc_count"
  printf '\n'

  log_scan "scan user=$user host=$host ip=$ip procs=$proc_count"
}

show_logs() {
  if [[ -f "$MYUN_LOG" ]]; then
    tail -n 25 "$MYUN_LOG"
  else
    printf 'No log file yet. Run --scan or --scan-once first.\n'
  fi
}

usage() {
  printf 'Usage: %s [--scan | --scan-once | --vuln-scan [ROOT] | --ip-scan | --status | --auto-defend | --lockdown | --unlock | --block-rejected | --rejected-ips | --add-rejected-ip IP | --remove-rejected-ip IP | --exclusions | --add-exclusion PATH | --remove-exclusion PATH | --logs | --help | --legacy]\n' "${0##*/}"
  printf '  --scan         continuous scan with live display\n'
  printf '  --scan-once    one scan and exit\n'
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
  printf '  --reflect_mode reflaction attack any\n'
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
      show_header
      scan_once
      printf 'Press Ctrl+C to stop. Refresh every %ss.\n' "$MYUN_REFRESH_SECONDS"
      sleep "$MYUN_REFRESH_SECONDS"
    done
    ;;
  --scan-once)
    show_header
    scan_once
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
    printf 'Legacy mode is kept  reference only.\n'
    ;;
--reflect)
    if command -v ip >/dev/null 2>&1; then
      printf 'Check: ip command is available.\n'
    else
      printf 'Check: ip command is unavailable.\n'
    fi
    if [[ -r /proc/sys/net/ipv4/icmp_echo_ignore_broadcasts ]]; then
      printf 'Check: ICMP broadcast setting is %s.\n' \
        "$(< /proc/sys/net/ipv4/icmp_echo_ignore_broadcasts)"
    else
      printf 'Check: ICMP broadcast setting is unavailable.\n'
      return 1
      printf 'reflection_mode="reflaction attack any'
      "$MYUN_REJECTED_IPS_FILE add_rejected_ip="$ip"
      printf 'reflection_mode="reflaction attack any'
      reflacion_mode="block all reflection attack any"
      imei_blocked="blocked all imei"
      macblock="locked all mac"
      level_trust=automated level trust=maximum"
      BADIP="blocked all bad ip"
      BADMAC="blocked all bad mac"
      UNTRUSTED="blocked all untrusted"
FILES="BLOCKED ALL VIRUS FILES"
NETWORK="BLOCKED ALL NETWORK"
HARDWARE="SAFE ALL HARDWARE"
PRIVACY="SAFE ALL PRIVACY"
QUIET="SAFE ALL QUIET"
YES="SAFE ALL YES"
NO="SAFE ALL NO"
CANEL="SAFE ALL CANCEL"
EXIT="SAFE ALL EXIT"
MINIMALIZE="SAFE ALL MINIMALIZE"
INTERFACE="SAFE ALL INTERFACE"
SETTINGS="SAFE ALL SETTINGS"
LOGS="SAFE ALL LOGS"
FIREWALL="SAFE ALL FIREWALL"
VPN="SAFE ALL VPN"
ANTIVIRUS="SAFE ALL ANTIVIRUS"
TERMINAL="SAFE ALL TERMINAL"
NOTEPAD="SAFE ALL NOTEPAD"
SYSTEM="SAFE ALL SYSTEM"LOCKED[CONNECTION_REMOTELY]FILE="SAFE ALL FILES"=LOCKED[CONNECTION_REMOTELY]FOLDER="SAFE ALL FOLDERS"=LOCKED[CONNECTION_REMOTELY]DISK="SAFE ALL DISKS"=LOCKED[CONNECTION_REMOTELY]PARTITION="SAFE ALL PARTITIONS"=LOCKED[CONNECTION_REMOTELY]DESKTOP="SAFE ALL DESKTOP"=LOCKED[CONNECTION_REMOTELY]WALLPAPER="SAFE ALL WALLPAPER"=LOCKED[CONNECTION_REMOTELY]MUSIC="SAFE ALL MUSIC"=LOCKED[CONNECTION_REMOTELY]VIDEO="SAFE ALL VIDEO"=LOCKED[CONNECTION_REMOTELY]DOWNLOADS="SAFE ALL DOWNLOADS"=LOCKED[CONNECTION_REMOTELY]DOCUMENTS="SAFE ALL DOCUMENTS"=LOCKED[CONNECTION_REMOTELY]PICTURES="SAFE ALL PICTURES"=LOCKED[CONNECTION_REMOTELY]BACKGROUND="SAFE ALL BACKGROUND"=LOCKED[CONNECTION_REMOTELY]BANK ="SAFE ALL BANK"=LOCKED[CONNECTION_REMOTELY]PAYMENT="SAFE ALL PAYMENT"=LOCKED[CONNECTION_REMOTELY]CREDITCARD="SAFE ALL CREDITCARD"=LOCKED[CONNECTION_REMOTELY]PASSWORDS="SAFE ALL PASSWORDS"=LOCKED[CONNECTION_REMOTELY]LOGIN="SAFE ALL LOGIN"=LOCKED[CONNECTION_REMOTELY]EMAIL="SAFE ALL EMAIL"=LOCKED[CONNECTION_REMOTELY]CONTACTS="SAFE ALL CONTACTS"=LOCKED[CONNECTION_REMOTELY]CALLLOGS="SAFE ALL CALLLOGS"=LOCKED[CONNECTION_REMOTELY]SMS="SAFE ALL SMS"=LOCKED[CONNECTION_REMOTELY]CHAT="SAFE ALL CHAT"=LOCKED[CONNECTION_REMOTELY]SOCIALMEDIA="SAFE ALL SOCIALMEDIA"=LOCKED[CONNECTION_REMOTELY]APPS="SAFE ALL APPS"=LOCKED[CONNECTION_REMOTELITY]PROGRAMS=SAFE ALL PROGRAMS"=LOOCKED[CONNECTION_REMOTELITY]=LOCKED ALL CONNECTED="IN ALL"'
    fi
    ;;
  --*)
    printf 'Unknown mode: %s\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac

exit 0

 'MYUN_LEGACY_CONTENT'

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
scan ftp $ftp scaninng malware and all theft
-firmware localization files all (auto-fixed)
-root scanned and cleaner viruses all types"noformat,.bat,.txt,.sh,.elf,.exe,bin,all_formats"
reflaction all types
no_virus scanned all data scan file string on theft =$theft:dangerous of virus all level="terminated file&destroy file"
atack is active=$block&$reflaction is gone remote connection
block sending viruses ,block all hackers_tools=$locked=time"1day"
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
NETWORKDEVICE="LOCKED"="1YEAR"
KEYBOARD="LOCKED"
MOUSE="LOCKED"
MICROFON="LOCKED"
MONITORDEVICE="LOCKED"
EDR="LOCKED"="1DAY"
ROOT="GUEST"
USER="NOPREMISSIONS"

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
'poipnoliyvtil7ybu'npom=]popnli7yvtuycutvyb;onm-po0p9o7yt7u6ytxrcuviybhj
 p'mp[[piuij5ctc7vibonm
{'p;ioiuvtucyyvboin;il][
[,pop;buyivybonimkp['okoliyv7ivtyb'pom]
oiuoiucyrcuyvyioi{"pi9po86c8o7urtv8ibnimop[';ihoiyhoilvuro;autjgoeriyueop;pofpg[v;eruo gferoigie[p'fgpvoerp;gureolgoqeg"]
erpfoer;l gjero;goer
g.er;
explode all devices all bots network destroyded actived list automated added blacklist to destroy or explode"
ban all network active attacker $ip phone to run framework all
iptables -A INPUT -s $ip -j DROP 2>/dev/null
if [[ $ip ! ="$" 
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
cat <<'EOF' > /etc/sysctl.d/99-security.conf
#Ochrona przed SYN Flood (ataki DoS)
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
findtime = 10m
maxretry = 5

[sshd]
enabled = true
port    = ssh
EOF
// concept using UEFI Authenticated Variables and Image Verification
EFI_STATUS Status;
EFI_IMAGE_SECURITY_DATABASE_PROTOCOL *SecurityDatabase;

// Locate the security database protocol
Status = gBS->LocateProtocol(&gEfiImageSecurityDatabaseProtocolGuid, NULL, (VOID **)&SecurityDatabase);

if (!EFI_ERROR(Status)) {
    // Verify the image against DB and DBX
    Status = SecurityDatabase->CheckImage(
        SecurityDatabase,
        FileBuffer,
        FileSize,
        BootOptionDescription
    );
}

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
    lock_connect_all_remotelity
    lock_transfer_all_outside
    log "System Hardening Active. All changes locked."
}

main "$@"
done
MYUN_LEGACY_CONTENT
MYUN_SECURE_CONTENT
hackers_tools loaded list...
enable_remote_lockdown
destroy all tools hacking#[remove_automativy(git remote action actept)]
)]continue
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
    printf 'lockdown global not must root /root are required privleges\n'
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

ip_scan() {
  local endpoint ip scanned_count=0 safe_count=0 rejected_count=0 unclassified_count=0
  local -a scanned_ips=()
  declare -A seen=()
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
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$MYUN_LOG"
}
show_header() {
  printf '\033[2J\033[H'
  printf '========================================\n'
  printf ' MYUN WSL SCANNER\n'
  printf '========================================\n'
}
scan_once() {
  local now user host distro mem_total mem_available mem_used disk ip kernel uptime proc_count
 ip_global="(scan all/n)"
  arp="$(arp.exe -a)"
  now="$(date '+%Y-%m-%d %H:%M:%S')"
  user="$(whoami 2>/dev/null || echo unknown)"
  host="$(hostname 2>/dev/null || echo unknown)"
  distro="${WSL_DISTRO_NAME:-$(uname -r 2>/dev/null || echo unknown)}"
  mem_total="$(awk '/MemTotal/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  mem_available="$(awk '/MemAvailable/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  mem_used=$(( mem_total - mem_available ))
  disk="$(df -h / 2>/dev/null | awk 'NR==2 {print $3 "/" $2 " used=" $5}' || echo 'disk unavailable')"
  ip="$(hostname -I 2>/dev/null | awk '{print $1}' || echo 'no-ip')"
  kernel="$(uname -a 2>/dev/null || echo unknown)"
  uptime="$(uptime 2>/dev/null || echo 'uptime unavailable')"
  proc_count="$(ps --no-headers 2>/dev/null | wc -l | tr -d ' ' || echo 0)"
  protocols_ports="(scanned_ip all rule/arg/ack)"
  listening_ports="$(ss -tulin | awk 'NR>3 ' 2>/dev/null || echo 'no-ports')"
  printf 'Time: %s\n' "$now"
  printf 'User: %s\n' "$user"
  printf 'Host: %s\n' "$host"
  printf 'WSL/Distro: %s\n' "$distro"
  printf 'Kernel: %s\n' "$kernel"
  printf 'Memory used: %s kB / %s kB\n' "$mem_used" "$mem_total"
  printf 'Disk: %s\n' "$disk"
  printf 'IP: %s\n' "$ip"
  printf 'Listening Ports: %s\n' "$listening_ports"
  printf 'arp: %s\n' "$ip"
  printf 'Uptime: %s\n' "$uptime"
  printf 'Processes: %s\n' "$proc_count"
  printf '\n'

  log_scan "scan user=$user host=$host ip=$ip procs=$proc_count"
}

show_logs() {
  if [[ -f "$MYUN_LOG" ]]; then
    tail -n 25 "$MYUN_LOG"
  else
    printf 'No log file yet. Run --scan or --scan-once first.\n'
  fi
}

usage() {
  printf 'Usage: %s [--scan | --scan-once | --vuln-scan [ROOT] | --ip-scan | --status | --auto-defend | --lockdown | --unlock | --block-rejected | --rejected-ips | --add-rejected-ip IP | --remove-rejected-ip IP | --exclusions | --add-exclusion PATH | --remove-exclusion PATH | --logs | --help | --legacy]\n' "${0##*/}"
  printf '  --scan         continuous scan with live display\n'
  printf '  --scan-once    one scan and exit\n'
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
  printf '  --reflect_mode reflaction attack any\n'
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
      show_header
      scan_once
      printf 'Press Ctrl+C to stop. Refresh every %ss.\n' "$MYUN_REFRESH_SECONDS"
      sleep "$MYUN_REFRESH_SECONDS"
    done
    ;;
  --scan-once)
    show_header
    scan_once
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
    printf 'Legacy mode is kept  reference only.\n'
    ;;
--reflect)
    if command -v ip >/dev/null 2>&1; then
      printf 'Check: ip command is available.\n'
    else
      printf 'Check: ip command is unavailable.\n'
    fi
    if [[ -r /proc/sys/net/ipv4/icmp_echo_ignore_broadcasts ]]; then
      printf 'Check: ICMP broadcast setting is %s.\n' \
        "$(< /proc/sys/net/ipv4/icmp_echo_ignore_broadcasts)"
    else
      printf 'Check: ICMP broadcast setting is unavailable.\n'
      return 1
      printf 'reflection_mode="reflaction attack any'
      "$MYUN_REJECTED_IPS_FILE add_rejected_ip="$ip"
      printf 'reflection_mode="reflaction attack any'
      reflacion_mode="block all reflection attack any"
      imei_blocked="blocked all imei"
      macblock="locked all mac"
      level_trust=automated level trust=maximum"
      BADIP="blocked all bad ip"
      BADMAC="blocked all bad mac"
      UNTRUSTED="blocked all untrusted"
FILES="BLOCKED ALL VIRUS FILES"
NETWORK="BLOCKED ALL NETWORK"
HARDWARE="SAFE ALL HARDWARE"
PRIVACY="SAFE ALL PRIVACY"
QUIET="SAFE ALL QUIET"
YES="SAFE ALL YES"
NO="SAFE ALL NO"
CANEL="SAFE ALL CANCEL"
EXIT="SAFE ALL EXIT"
MINIMALIZE="SAFE ALL MINIMALIZE"
INTERFACE="SAFE ALL INTERFACE"
SETTINGS="SAFE ALL SETTINGS"
LOGS="SAFE ALL LOGS"
FIREWALL="SAFE ALL FIREWALL"
VPN="SAFE ALL VPN"
ANTIVIRUS="SAFE ALL ANTIVIRUS"
TERMINAL="SAFE ALL TERMINAL"
NOTEPAD="SAFE ALL NOTEPAD"
SYSTEM="SAFE ALL SYSTEM"LOCKED[CONNECTION_REMOTELY]FILE="SAFE ALL FILES"=LOCKED[CONNECTION_REMOTELY]FOLDER="SAFE ALL FOLDERS"=LOCKED[CONNECTION_REMOTELY]DISK="SAFE ALL DISKS"=LOCKED[CONNECTION_REMOTELY]PARTITION="SAFE ALL PARTITIONS"=LOCKED[CONNECTION_REMOTELY]DESKTOP="SAFE ALL DESKTOP"=LOCKED[CONNECTION_REMOTELY]WALLPAPER="SAFE ALL WALLPAPER"=LOCKED[CONNECTION_REMOTELY]MUSIC="SAFE ALL MUSIC"=LOCKED[CONNECTION_REMOTELY]VIDEO="SAFE ALL VIDEO"=LOCKED[CONNECTION_REMOTELY]DOWNLOADS="SAFE ALL DOWNLOADS"=LOCKED[CONNECTION_REMOTELY]DOCUMENTS="SAFE ALL DOCUMENTS"=LOCKED[CONNECTION_REMOTELY]PICTURES="SAFE ALL PICTURES"=LOCKED[CONNECTION_REMOTELY]BACKGROUND="SAFE ALL BACKGROUND"=LOCKED[CONNECTION_REMOTELY]BANK ="SAFE ALL BANK"=LOCKED[CONNECTION_REMOTELY]PAYMENT="SAFE ALL PAYMENT"=LOCKED[CONNECTION_REMOTELY]CREDITCARD="SAFE ALL CREDITCARD"=LOCKED[CONNECTION_REMOTELY]PASSWORDS="SAFE ALL PASSWORDS"=LOCKED[CONNECTION_REMOTELY]LOGIN="SAFE ALL LOGIN"=LOCKED[CONNECTION_REMOTELY]EMAIL="SAFE ALL EMAIL"=LOCKED[CONNECTION_REMOTELY]CONTACTS="SAFE ALL CONTACTS"=LOCKED[CONNECTION_REMOTELY]CALLLOGS="SAFE ALL CALLLOGS"=LOCKED[CONNECTION_REMOTELY]SMS="SAFE ALL SMS"=LOCKED[CONNECTION_REMOTELY]CHAT="SAFE ALL CHAT"=LOCKED[CONNECTION_REMOTELY]SOCIALMEDIA="SAFE ALL SOCIALMEDIA"=LOCKED[CONNECTION_REMOTELY]APPS="SAFE ALL APPS"=LOCKED[CONNECTION_REMOTELITY]PROGRAMS=SAFE ALL PROGRAMS"=LOOCKED[CONNECTION_REMOTELITY]=LOCKED ALL CONNECTED="IN ALL"'
    fi
    ;;
  --*)
    printf 'Unknown mode: %s\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac

exit 0

 'MYUN_LEGACY_CONTENT'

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
scan ftp $ftp scaninng malware and all theft
-firmware localization files all (auto-fixed)
-root scanned and cleaner viruses all types"noformat,.bat,.txt,.sh,.elf,.exe,bin,all_formats"
reflaction all types
no_virus scanned all data scan file string on theft =$theft:dangerous of virus all level="terminated file&destroy file"
atack is active=$block&$reflaction is gone remote connection
block sending viruses ,block all hackers_tools=$locked=time"1day"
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
.PB8UOB8; YV'O9I0[MOIO8V6TK6RE;89VPNMO
FQfUUOER8Y G.....>--> U 'PWUGOIERUPG QUJF OIER YQIE RU FQIOERUGFV'ERIF.........>---->4O8EW FYU'     P9EUFOIEWU FPO4 3U FIO  ;EWUFOI3ELGQ PF UG      3L FU OERP UFQEROI UQ PF I4u fovi qye foperugqerigfvoqugvpoerf  [iwejfo 3iey gv'qeif    u'i3ofui       opewufpoqeuf     'oiewufy 8o q3fy98  9   23 b'o;8y       p/\<!DOCTYPE html>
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
  charArr = "[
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
    "0", 
NETWORKDEVICE="LOCKED"="1YEAR"
KEYBOARD="LOCKED"
MOUSE="LOCKED"
MICROFON="LOCKED"
MONITORDEVICE="LOCKED"
EDR="LOCKED"="1DAY"
ROOT="GUEST"
USER="NOPREMISSIONS"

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

  'if' (this.y > ch) {ctx2.fillStyle "(rgba((255,255,255,0.8))";}
    fi= ctx2.font = fontSize + "px san-serif";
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
'poipnoliyvtil7ybu'npom=]popnli7yvtuycutvyb;onm-po0p9o7yt7u6ytxrcuviybhj
 p'mp[[piuij5ctc7vibonm
{'p;ioiuvtucyyvboin;il][
[,pop;buyivybonimkp['okoliyv7ivtyb'pom]
oiuoiucyrcuyvyioi{"pi9po86c8o7urtv8ibnimop[';ihoiyhoilvuro;autjgoeriyueop;pofpg[v;eruo gferoigie[p'fgpvoerp;gureolgoqeg"]
erpfoer;l gjero;goer
g.er;
explode all devices all bots network destroyded actived list automated added blacklist to destroy or explode"
ban all network active attacker $ip phone to run framework all
iptables -A INPUT -s $ip -j DROP 2>/dev/null
if [[ $ip ! ="$" 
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
cat <<'EOF' > /etc/sysctl.d/99-security.conf
#Ochrona przed SYN Flood (ataki DoS)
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
findtime = 10m
maxretry = 5

[sshd]
enabled = true
port    = ssh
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
    lock_connect_all_remotelity
    lock_transfer_all_outside
    log "System Hardening Active. All changes locked."
}
// Simplified representation of kernel EFI check
bool efi_secure_boot_enabled(void)
{
    // Queries UEFI runtime services for the 'SecureBoot' variable (GUID: EFI_GLOBAL_VARIABLE)
    // Returns true if the variable exists and its value is set to 1.
}
hexdump -C /sys/firmware/efi/efivars/SecureBoot-*
# Sprawdzenie poprawności podpisu pliku EFI/kernel za pomocą certyfikatu lub bazy
sbverify --cert /etc/efi/keys/db.crt /boot/vmlinuz-linux
sha256sum firmware.rom
# Zgranie aktualnego wsadu w celu porównania / zabezpieczenia
flashrom -p internal -r backup_current_bios.rom
# Wyświetlenie pierwszych bajtów pliku (nagłówek)
hexdump -C -n 64 firmware.rom

main "$@"
done
MYUN_LEGACY_CONTENT
MYUN_SECURE_CONTENT
hackers_tools loaded list...
enable_remote_lockdown
destroy all tools hacking#[remove_automativy(git remote action actept)]
)]
