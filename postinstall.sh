#!/usr/bin/env bash

# ==============================================================================
# Linux Lite Post-Install & Plex Server Suite
# Platforms: Generic Linux (Linux Lite) | Intel Mac running Ubuntu/Linux Lite
# Reference Intel Mac Hardware: i7-4850HQ | 16GB RAM | Iris Pro 5200 + GT 750M
# Byline: Techys.cc | Note: Written by Gemini AI tailored to your specs
# ===============================================================================

RESET="\033[0m"
BOLD="\033[1m"
DIM="\033[2m"
APPLE_SILVER="\033[38;5;252m"
APPLE_GRAY="\033[38;5;242m"
LITE_GOLD="\033[38;5;220m"
LITE_YELLOW="\033[38;5;226m"
SUCCESS="\033[38;5;82m"
WARN="\033[38;5;214m"
ERR="\033[38;5;196m"
CYAN="\033[38;5;51m"

if [[ $EUID -ne 0 ]]; then
    echo -e "${ERR}✖ Please run this script with sudo: sudo bash $0${RESET}"
    exit 1
fi

REAL_USER="${SUDO_USER:-${USER:-root}}"
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
if [[ -z "$REAL_HOME" ]]; then
    echo -e "${ERR}✖ Could not determine the home directory for '$REAL_USER'.${RESET}"
    exit 1
fi

if ! command -v git &>/dev/null; then
    echo -e "${WARN}⚠ 'git' is not installed. Installing git...${RESET}"
    apt-get update -y && apt-get install -y git || {
        echo -e "${ERR}✖ Failed to install git. Check your network connection.${RESET}"
        exit 1
    }
fi

print_banner() {
    clear
    local term_width
    term_width=$(tput cols 2>/dev/null || echo 80)
    printf '%*s\n' "$term_width" '' | tr ' ' '═'
    printf '%b\n' "${BOLD}${LITE_GOLD}  LINUX POST-INSTALL, PLEX, TERMIX & MIGRATION SUITE  🪶${RESET}"
    printf '%b\n' "${BOLD}${APPLE_SILVER}LINUX LITE (GENERIC LINUX) × INTEL MAC RUNNING UBUNTU${RESET}"
    printf '\n%b\n' "${BOLD}${LITE_YELLOW}Created for Techys.cc${RESET}"
    printf '%*s\n' "$term_width" '' | tr ' ' '═'
    echo
}

pause_prompt() {
    echo
    read -rp "$(echo -e "${LITE_GOLD}Press [Enter] to return to the menu...${RESET}")"
}

# ==============================================================================
# Intel Mac only: Apple hardware, Intel iGPU priority & closed-lid mode
# ==============================================================================
opt_mac_hardware_headless() {
    echo -e "\n${BOLD}${LITE_GOLD} [Mac] Configuring Intel Mac hardware and closed-lid mode...${RESET}\n"
    apt-get update -y
    apt-get install -y intel-media-va-driver-non-free vainfo mesa-utils mbpfan thermald curl wget gnupg2 software-properties-common || return 1
    systemctl enable --now mbpfan thermald
    cat > /etc/modprobe.d/blacklist-nvidia-macbook.conf <<'EOF'
blacklist nouveau
blacklist nvidia
blacklist nvidia_drm
blacklist nvidia_modeset
options nouveau modeset=0
EOF
    update-initramfs -u
    local conf=/etc/systemd/logind.conf
    for setting in HandleLidSwitch HandleLidSwitchExternalPower HandleLidSwitchDocked; do
        if grep -qE "^#?${setting}=" "$conf"; then
            sed -i -E "s/^#?${setting}=.*/${setting}=ignore/" "$conf"
        else
            echo "${setting}=ignore" >> "$conf"
        fi
    done
    if grep -q '^#LidSwitchIgnoreInhibited=' "$conf"; then
        sed -i 's/^#LidSwitchIgnoreInhibited=.*/LidSwitchIgnoreInhibited=no/' "$conf"
    fi
    if id "$REAL_USER" &>/dev/null; then
        local uid
        uid=$(id -u "$REAL_USER")
        su - "$REAL_USER" -c "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/${uid}/bus xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/lid-action-on-ac -n -t int -s 0" 2>/dev/null || true
        su - "$REAL_USER" -c "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/${uid}/bus xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/lid-action-on-battery -n -t int -s 0" 2>/dev/null || true
    fi
    systemctl restart systemd-logind
    echo -e "\n${SUCCESS}✔ Hardware drivers, mbpfan, Intel iGPU priority & closed-lid mode configured!${RESET}"
}

# ==============================================================================
# Shared: apps & system tuning
# ==============================================================================
opt_apps_and_tuning() {
    echo -e "\n${BOLD}${LITE_GOLD}⚡ Apps and system performance tuning...${RESET}\n"
    apt-get purge -y 'firefox*' 'libreoffice*' 'thunderbird*'
    apt-get autoremove -y --purge
    install -d -m 0755 /usr/share/keyrings
    wget -qO- https://dl.google.com/linux/linux_signing_key.pub | gpg --dearmor --yes -o /usr/share/keyrings/google-chrome.gpg || return 1
    echo 'deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main' > /etc/apt/sources.list.d/google-chrome.list
    apt-get update -y && apt-get install -y google-chrome-stable htop btop net-tools tmux unzip p7zip-full rsync avahi-daemon || return 1
    systemctl enable --now avahi-daemon
    rm -f /etc/sysctl.d/99-techys-macbook-tune.conf
    cat > /etc/sysctl.d/99-techys-tune.conf <<'EOF'
vm.swappiness=10
vm.vfs_cache_pressure=50
fs.inotify.max_user_watches=524288
fs.inotify.max_user_instances=512
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
EOF
    sysctl --system
    systemctl enable --now fstrim.timer
    install -d /etc/systemd/journald.conf.d
    cat > /etc/systemd/journald.conf.d/size-limit.conf <<'EOF'
[Journal]
SystemMaxUse=200M
EOF
    systemctl restart systemd-journald
    apt-get upgrade -y && apt-get autoremove -y && apt-get clean
    echo -e "\n${SUCCESS}✔ Apps installed and system performance tuned!${RESET}"
}

# ==============================================================================
# Shared: SSH, UFW, Samba & VNC
# ==============================================================================
opt_ssh_ufw_samba_vnc() {
    echo -e "\n${BOLD}${LITE_GOLD}🛡️ SSH, UFW, Samba and VNC setup...${RESET}\n"
    apt-get update -y || return 1
    apt-get install -y openssh-server ufw samba samba-common-bin || return 1
    systemctl enable --now ssh
    ufw default deny incoming
    ufw default allow outgoing
    ufw allow 22/tcp comment 'SSH'
    ufw allow 80/tcp comment 'HTTP'
    ufw allow 443/tcp comment 'HTTPS'
    ufw allow 32400/tcp comment 'Plex Media Server'
    ufw allow 1900/udp comment 'Plex DLNA'
    ufw allow 32410:32414/udp comment 'Plex GDM Discovery'
    ufw allow Samba comment 'Samba File Sharing'
    ufw allow 5900/tcp comment 'VNC Remote Desktop'
    ufw --force enable
    ufw status numbered
    mkdir -p /srv/media
    chown "$REAL_USER": /srv/media
    chmod 775 /srv/media
    [[ -f /etc/samba/smb.conf.bak ]] || cp /etc/samba/smb.conf /etc/samba/smb.conf.bak
    if ! grep -q '^\[Media\]' /etc/samba/smb.conf; then
        cat >> /etc/samba/smb.conf <<EOF

[Media]
   comment = Plex Media Share
   path = /srv/media
   browseable = yes
   read only = no
   guest ok = no
   valid users = ${REAL_USER}
   create mask = 0775
   directory mask = 0775
EOF
    fi
    echo -e "${LITE_YELLOW}Set a Samba share password for '${REAL_USER}':${RESET}"
    if ! smbpasswd -a "$REAL_USER"; then
        echo -e "${WARN}⚠ Samba password was not set; run 'sudo smbpasswd -a ${REAL_USER}' to enable the Media share.${RESET}"
    fi
    systemctl enable --now smbd nmbd
    if apt-get install -y x11vnc; then
        mkdir -p "$REAL_HOME/.vnc"
        echo -e "${LITE_YELLOW}Enter a VNC connection password (max 8 characters):${RESET}"
        if x11vnc -storepasswd "$REAL_HOME/.vnc/passwd"; then
            chown -R "$REAL_USER": "$REAL_HOME/.vnc"
            chmod 600 "$REAL_HOME/.vnc/passwd"
            cat > /etc/systemd/system/x11vnc.service <<EOF
[Unit]
Description=x11vnc Remote Desktop Server
After=display-manager.service network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/bin/x11vnc -auth guess -forever -loop -noxdamage -repeat -rfbauth ${REAL_HOME}/.vnc/passwd -rfbport 5900 -shared
ExecStop=/usr/bin/killall x11vnc
Restart=on-failure
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
            systemctl daemon-reload && systemctl enable --now x11vnc.service
        else
            echo -e "${WARN}⚠ VNC password was not set; x11vnc was not enabled.${RESET}"
        fi
    else
        echo -e "${WARN}⚠ x11vnc could not be installed; VNC setup skipped.${RESET}"
    fi
    local ip_addr
    ip_addr=$(hostname -I | awk '{print $1}')
    echo -e "\n${SUCCESS}✔ SSH, UFW, Samba (/srv/media) & VNC are active!${RESET}"
    echo -e "${APPLE_SILVER}   • Termix SSH: ${LITE_YELLOW}${ip_addr}:22${RESET}"
    echo -e "${APPLE_SILVER}   • Termix VNC: ${LITE_YELLOW}${ip_addr}:5900${RESET}"
    echo -e "${APPLE_SILVER}   • SMB Share:  ${LITE_YELLOW}\\\\${ip_addr}\\Media${RESET}"
}

# ==============================================================================
# Shared: detect GPU with inxi, set up & test hardware transcoding
# ==============================================================================
ensure_inxi() {
    if command -v inxi &>/dev/null; then
        return 0
    fi
    echo -e "${CYAN}Installing inxi to detect hardware...${RESET}"
    apt-get update -y && apt-get install -y inxi || return 1
}

setup_hardware_transcoding() {
    echo -e "\n${BOLD}${LITE_GOLD}🎥 Detecting GPU and testing hardware transcoding...${RESET}\n"
    ensure_inxi || echo -e "${WARN}⚠ Could not install inxi; falling back to lspci.${RESET}"
    local gpu_info has_intel=0 has_amd=0 has_nvidia=0
    gpu_info=$(inxi -Gxxx 2>/dev/null || true)
    if [[ -z "$gpu_info" ]] && command -v lspci &>/dev/null; then
        gpu_info=$(lspci 2>/dev/null | grep -Ei 'vga|3d|display' || true)
    fi
    if [[ -n "$gpu_info" ]]; then
        echo -e "${APPLE_SILVER}GPU detected:${RESET}"
        printf '%s\n' "$gpu_info" | sed 's/^/   /'
    else
        echo -e "${WARN}⚠ inxi could not identify a GPU.${RESET}"
    fi
    grep -qiE '\b(intel)\b' <<< "$gpu_info" && has_intel=1
    grep -qiE '\b(amd|ati|radeon|amdgpu)\b' <<< "$gpu_info" && has_amd=1
    grep -qiE '\b(nvidia|geforce|quadro|nouveau)\b' <<< "$gpu_info" && has_nvidia=1

    if [[ $has_intel -eq 1 ]]; then
        echo -e "${CYAN}Intel GPU detected - setting up Intel Quick Sync (VA-API)...${RESET}"
        apt-get update -y
        if ! apt-get install -y vainfo; then
            echo -e "${WARN}⚠ Could not install vainfo; Quick Sync cannot be tested.${RESET}"
        fi
        if ! apt-get install -y intel-media-va-driver-non-free; then
            if ! apt-get install -y intel-media-va-driver; then
                echo -e "${WARN}⚠ Could not install an Intel media VA-API driver (check that multiverse is enabled).${RESET}"
            fi
        fi
        apt-get install -y i965-va-driver >/dev/null 2>&1 || true
    elif [[ $has_amd -eq 1 ]]; then
        echo -e "${CYAN}AMD GPU detected - setting up AMD VA-API (Mesa)...${RESET}"
        apt-get update -y
        apt-get install -y vainfo mesa-va-drivers || echo -e "${WARN}⚠ Could not install AMD VA-API packages.${RESET}"
    elif [[ $has_nvidia -eq 1 ]]; then
        echo -e "${CYAN}NVIDIA GPU detected - checking NVENC/NVDEC driver...${RESET}"
        if command -v nvidia-smi >/dev/null 2>&1; then
            echo -e "${SUCCESS}✔ NVIDIA driver is active:${RESET}"
            nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null | sed 's/^/   /' || true
        else
            echo -e "${WARN}⚠ NVIDIA driver is not active. Quick Sync is Intel-only; Plex uses NVENC/NVDEC instead.${RESET}"
            if command -v ubuntu-drivers >/dev/null 2>&1; then
                echo -e "${APPLE_SILVER}Installing the recommended NVIDIA driver with ubuntu-drivers...${RESET}"
                ubuntu-drivers install || echo -e "${WARN}⚠ Run 'sudo ubuntu-drivers install' manually, then reboot.${RESET}"
            else
                echo -e "${WARN}⚠ Install the NVIDIA driver (e.g. 'sudo apt install ubuntu-drivers-common && sudo ubuntu-drivers install'), then reboot.${RESET}"
            fi
        fi
    else
        echo -e "${WARN}⚠ No supported GPU detected; skipping hardware transcoding setup.${RESET}"
    fi

    if [[ $has_nvidia -eq 1 && $has_intel -eq 0 && $has_amd -eq 0 ]]; then
        echo -e "${APPLE_SILVER}   NVIDIA hardware transcoding uses NVENC/NVDEC; verify with 'nvidia-smi' after reboot.${RESET}"
        echo -e "${APPLE_SILVER}   In Plex Web, enable Settings → Transcoder → 'Use hardware acceleration when available' (requires Plex Pass).${RESET}"
        return 0
    fi

    if [[ ! -e /dev/dri/renderD128 ]]; then
        echo -e "${WARN}⚠ /dev/dri/renderD128 not active; check graphics drivers and reboot.${RESET}"
        return 0
    fi
    echo -e "${SUCCESS}✔ Hardware render node found at /dev/dri/renderD128${RESET}"

    if [[ $has_intel -eq 1 ]]; then
        local driver out tested=0
        for driver in iHD i965; do
            out=$(LIBVA_DRIVER_NAME="$driver" vainfo 2>/dev/null || true)
            if grep -q 'VAProfile' <<< "$out"; then
                echo -e "${SUCCESS}✔ Quick Sync (VA-API) works with Intel driver '${driver}'${RESET}"
                grep -E 'Driver version|VAProfileH264|VAProfileHEVC' <<< "$out" | head -n 8 || true
                tested=1
                break
            fi
        done
        if [[ $tested -eq 0 ]]; then
            echo -e "${WARN}⚠ Quick Sync test failed with the iHD and i965 drivers. Reboot and re-run, or check 'vainfo' output.${RESET}"
        fi
    elif command -v vainfo >/dev/null 2>&1; then
        local out
        out=$(vainfo 2>/dev/null || true)
        if grep -q 'VAProfile' <<< "$out"; then
            echo -e "${SUCCESS}✔ VA-API hardware transcoding is available${RESET}"
            grep -E 'Driver version|VAProfileH264|VAProfileHEVC' <<< "$out" | head -n 8 || true
        else
            echo -e "${WARN}⚠ VA-API test did not report any profiles; check 'vainfo' output.${RESET}"
        fi
    fi
    echo -e "${APPLE_SILVER}   In Plex Web, enable Settings → Transcoder → 'Use hardware acceleration when available' (requires Plex Pass).${RESET}"
}

# ==============================================================================
# Shared: Plex Media Server install
# ==============================================================================
opt_plex_quicksync() {
    echo -e "\n${BOLD}${LITE_GOLD}🎬 Installing Plex Media Server...${RESET}\n"
    if ! command -v curl >/dev/null 2>&1; then
        apt-get update -y && apt-get install -y curl ca-certificates || return 1
    fi
    local deb_arch deb_url deb_dir deb_file
    deb_arch=$(dpkg --print-architecture) || return 1
    deb_url=$(curl -fsSL https://plex.tv/api/downloads/5.json | grep -oE "https://downloads\.plex\.tv/plex-media-server-new/[^\"]+/debian/plexmediaserver_[^\"]+_${deb_arch}\.deb" | head -n 1)
    if [[ -z "$deb_url" ]]; then
        echo -e "${ERR}✖ Could not find a Plex Media Server .deb for architecture '${deb_arch}'.${RESET}"
        echo -e "${APPLE_SILVER}   Download manually from https://www.plex.tv/media-server-downloads/${RESET}"
        return 1
    fi
    deb_dir=$(mktemp -d /var/tmp/plex-install.XXXXXX) || return 1
    deb_file="$deb_dir/$(basename "$deb_url")"
    echo -e "${APPLE_SILVER}Downloading ${LITE_YELLOW}${deb_url}${RESET}"
    if ! curl -fL --retry 3 "$deb_url" -o "$deb_file"; then
        rm -rf "$deb_dir"
        echo -e "${ERR}✖ Failed to download Plex Media Server. Check your network connection.${RESET}"
        return 1
    fi
    if ! dpkg -i "$deb_file"; then
        echo -e "${WARN}⚠ dpkg reported missing dependencies; fixing with apt-get -f install...${RESET}"
        if ! DEBIAN_FRONTEND=noninteractive apt-get -f install -y; then
            rm -rf "$deb_dir"
            echo -e "${ERR}✖ Plex Media Server installation failed.${RESET}"
            return 1
        fi
    fi
    rm -rf "$deb_dir"
    usermod -aG video plex 2>/dev/null || true
    usermod -aG render plex 2>/dev/null || true
    systemctl enable plexmediaserver
    systemctl restart plexmediaserver
    setup_hardware_transcoding
    local ip_addr
    ip_addr=$(hostname -I | awk '{print $1}')
    echo -e "${SUCCESS}✔ Plex installed. Web UI: ${BOLD}${LITE_YELLOW}http://${ip_addr}:32400/web${RESET}"
}

# ==============================================================================
# Shared: remote tunnels
# ==============================================================================
opt_remote_tunnels() {
    echo -e "\n${BOLD}${LITE_GOLD}🔐 Remote tunnel setup${RESET}\n"
    echo -e "${WARN}Install third-party tunnel software only after reviewing its official installation instructions.${RESET}"
    read -rp "Install Twingate client using its official installer? [y/N]: " inst_tg
    if [[ "$inst_tg" =~ ^[Yy]$ ]]; then
        echo "For safety, install from the current official Twingate Linux instructions; do not pipe an unverified URL to bash."
    fi
    read -rp "Install Cloudflare Tunnel (cloudflared) from its official package repository? [y/N]: " inst_cf
    if [[ "$inst_cf" =~ ^[Yy]$ ]]; then
        echo "Follow https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/ to install cloudflared for this Linux release."
    fi
}

# ==============================================================================
# Shared: hostname & static IP
# ==============================================================================
opt_migration_network() {
    echo -e "\n${BOLD}${LITE_GOLD}🔄 Hostname and static IP migration${RESET}\n"
    echo -e "Current hostname: ${BOLD}${LITE_YELLOW}$(hostname)${RESET}"
    echo -e "Current IP(s): ${BOLD}${LITE_YELLOW}$(hostname -I)${RESET}"
    read -rp "Enter new hostname (blank to keep current): " new_host
    if [[ -n "$new_host" ]]; then
        hostnamectl set-hostname "$new_host" || return 1
        if grep -q '^127\.0\.1\.1' /etc/hosts; then
            sed -i "s/^127\.0\.1\.1.*/127.0.1.1\t${new_host}/" /etc/hosts
        else
            printf '127.0.1.1\t%s\n' "$new_host" >> /etc/hosts
        fi
        systemctl restart avahi-daemon 2>/dev/null || true
    fi
    read -rp "Switch NetworkManager connection from DHCP to static IP? [y/N]: " do_static
    [[ "$do_static" =~ ^[Yy]$ ]] || return 0
    command -v nmcli >/dev/null || { echo -e "${ERR}NetworkManager/nmcli is not installed.${RESET}"; return 1; }
    nmcli -t -f NAME,DEVICE,TYPE connection show --active
    read -rp "Exact connection name: " conn_name
    read -rp "Static IP with CIDR (e.g. 192.168.1.50/24): " static_ip
    read -rp "Gateway IP: " gateway_ip
    read -rp "DNS servers, comma-separated: " dns_servers
    if [[ -n "$conn_name" && -n "$static_ip" && -n "$gateway_ip" && -n "$dns_servers" ]]; then
        echo -e "${WARN}Applying static IP; an SSH session may disconnect.${RESET}"
        nmcli connection modify "$conn_name" ipv4.addresses "$static_ip" ipv4.gateway "$gateway_ip" ipv4.dns "$dns_servers" ipv4.method manual && nmcli connection up "$conn_name"
    else
        echo -e "${ERR}Missing network fields; no changes made.${RESET}"
    fi
}

# ==============================================================================
# Shared: Plex backup / restore / permissions
# ==============================================================================
opt_plex_db_migration() {
    local plex_app_dir="/var/lib/plexmediaserver/Library/Application Support/Plex Media Server"
    local backup_dir="/srv/media/plex-backups"
    if [[ ! -d "$plex_app_dir" ]]; then
        echo -e "${ERR}Plex data directory not found; install Plex first.${RESET}"
        return 1
    fi
    echo -e "\n${BOLD}${LITE_GOLD}📦 Plex backup, restore, or permissions${RESET}\n"
    echo "1) Back up Plex data to $backup_dir"
    echo "2) Restore a .tar.gz archive"
    echo "3) Fix Plex ownership"
    echo "0) Cancel"
    read -rp "Select action [0-3]: " db_choice
    case "$db_choice" in
        1)
            mkdir -p "$backup_dir"
            local archive="$backup_dir/plex-db-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
            systemctl stop plexmediaserver || return 1
            if tar -czf "$archive" -C "$plex_app_dir" --exclude=Cache --exclude=Codecs --exclude='Crash Reports' --exclude=Logs .; then
                chown "$REAL_USER":"$REAL_USER" "$archive"
                systemctl start plexmediaserver
                echo -e "${SUCCESS}Backup saved to: ${archive}${RESET}"
            else
                systemctl start plexmediaserver
                echo -e "${ERR}Backup failed; Plex was restarted.${RESET}"
                return 1
            fi
            ;;
        2)
            read -rp "Full path to Plex .tar.gz archive: " restore_file
            [[ -f "$restore_file" ]] || { echo -e "${ERR}File not found: ${restore_file}${RESET}"; return 1; }
            read -rp "This will overwrite Plex data. Continue? [y/N]: " confirm
            [[ "$confirm" =~ ^[Yy]$ ]] || return 0
            systemctl stop plexmediaserver || return 1
            if tar -xzf "$restore_file" -C "$plex_app_dir"; then
                chown -R plex:plex /var/lib/plexmediaserver
                systemctl start plexmediaserver
                echo -e "${SUCCESS}Plex data restored.${RESET}"
            else
                systemctl start plexmediaserver
                echo -e "${ERR}Restore failed; Plex was restarted.${RESET}"
                return 1
            fi
            ;;
        3)
            systemctl stop plexmediaserver
            chown -R plex:plex /var/lib/plexmediaserver
            systemctl start plexmediaserver
            ;;
        *) echo -e "${APPLE_GRAY}Cancelled.${RESET}" ;;
    esac
}

# ==============================================================================
# Shared: toggle GUI/headless boot mode
# ==============================================================================
opt_toggle_gui_mode() {
    echo -e "\n${BOLD}${LITE_GOLD}🖥️ Toggle boot mode${RESET}\n"
    echo "Current default: $(systemctl get-default)"
    echo "1) Headless (multi-user.target)"
    echo "2) Xfce desktop (graphical.target)"
    echo "0) Keep current"
    read -rp "Select mode [0-2]: " gui_choice
    case "$gui_choice" in
        1) systemctl set-default multi-user.target; read -rp "Switch now? [y/N]: " answer; [[ "$answer" =~ ^[Yy]$ ]] && systemctl isolate multi-user.target ;;
        2) systemctl set-default graphical.target; read -rp "Switch now? [y/N]: " answer; [[ "$answer" =~ ^[Yy]$ ]] && systemctl isolate graphical.target ;;
        *) echo -e "${APPLE_GRAY}No changes made.${RESET}" ;;
    esac
}

# ==============================================================================
# Generic Linux base setup (no Mac-only hardware steps)
# ==============================================================================
opt_linux_run_base_all() {
    opt_apps_and_tuning && opt_ssh_ufw_samba_vnc && opt_plex_quicksync || return 1
    echo -e "\n${BOLD}${SUCCESS}Base setup complete. A reboot is recommended.${RESET}"
    read -rp "Reboot now? [y/N]: " answer
    [[ "$answer" =~ ^[Yy]$ ]] && reboot
}

# ==============================================================================
# Intel Mac base setup (includes Mac-only hardware steps)
# ==============================================================================
opt_mac_run_base_all() {
    opt_mac_hardware_headless && opt_apps_and_tuning && opt_ssh_ufw_samba_vnc && opt_plex_quicksync || return 1
    echo -e "\n${BOLD}${SUCCESS}Base setup complete. A reboot is recommended.${RESET}"
    read -rp "Reboot now? [y/N]: " answer
    [[ "$answer" =~ ^[Yy]$ ]] && reboot
}

# ==============================================================================
# Sub-menu: Generic Linux / Linux Lite
# ==============================================================================
menu_linux() {
    while true; do
        print_banner
        echo -e "  ${BOLD}${LITE_GOLD}Linux Lite (Generic Linux PC)${RESET}\n"
        echo -e "  ${BOLD}${LITE_GOLD}1)${RESET} Apps overhaul & RAM/SSD performance tuning"
        echo -e "  ${BOLD}${LITE_GOLD}2)${RESET} SSH, UFW, Samba shares & VNC server"
        echo -e "  ${BOLD}${LITE_GOLD}3)${RESET} Install Plex Media Server & check hardware transcoding"
        echo -e "  ${BOLD}${LITE_GOLD}4)${RESET} Remote tunnel installation guidance"
        echo -e "  ${BOLD}${LITE_GOLD}5)${RESET} Change hostname & configure static IP"
        echo -e "  ${BOLD}${LITE_GOLD}6)${RESET} Plex database backup/restore helper"
        echo -e "  ${BOLD}${LITE_GOLD}7)${RESET} Toggle desktop GUI/headless boot mode"
        echo -e "  ${BOLD}${LITE_GOLD}8)${RESET} Run base setup steps 1–3"
        echo -e "  ${BOLD}${APPLE_GRAY}0)${RESET} Back to platform menu\n"
        read -rp "Select an option [0-8]: " choice
        case "$choice" in
            1) opt_apps_and_tuning; pause_prompt ;;
            2) opt_ssh_ufw_samba_vnc; pause_prompt ;;
            3) opt_plex_quicksync; pause_prompt ;;
            4) opt_remote_tunnels; pause_prompt ;;
            5) opt_migration_network; pause_prompt ;;
            6) opt_plex_db_migration; pause_prompt ;;
            7) opt_toggle_gui_mode; pause_prompt ;;
            8) opt_linux_run_base_all; pause_prompt ;;
            0) return 0 ;;
            *) echo -e "${ERR}Invalid option. Choose 0–8.${RESET}"; sleep 1 ;;
        esac
    done
}

# ==============================================================================
# Sub-menu: Intel Mac running Ubuntu / Linux Lite
# ==============================================================================
menu_intel_mac() {
    while true; do
        print_banner
        echo -e "  ${BOLD}${LITE_GOLD}Intel Mac (Ubuntu / Linux Lite)${RESET}\n"
        echo -e "  ${BOLD}${LITE_GOLD}1)${RESET} MacBook hardware, Intel Iris Pro GPU & closed-lid mode"
        echo -e "  ${BOLD}${LITE_GOLD}2)${RESET} Apps overhaul & RAM/SSD performance tuning"
        echo -e "  ${BOLD}${LITE_GOLD}3)${RESET} SSH, UFW, Samba shares & VNC server"
        echo -e "  ${BOLD}${LITE_GOLD}4)${RESET} Install Plex Media Server & test Quick Sync"
        echo -e "  ${BOLD}${LITE_GOLD}5)${RESET} Remote tunnel installation guidance"
        echo -e "  ${BOLD}${LITE_GOLD}6)${RESET} Change hostname & configure static IP"
        echo -e "  ${BOLD}${LITE_GOLD}7)${RESET} Plex database backup/restore helper"
        echo -e "  ${BOLD}${LITE_GOLD}8)${RESET} Toggle desktop GUI/headless boot mode"
        echo -e "  ${BOLD}${LITE_GOLD}9)${RESET} Run base setup steps 1–4"
        echo -e "  ${BOLD}${APPLE_GRAY}0)${RESET} Back to platform menu\n"
        read -rp "Select an option [0-9]: " choice
        case "$choice" in
            1) opt_mac_hardware_headless; pause_prompt ;;
            2) opt_apps_and_tuning; pause_prompt ;;
            3) opt_ssh_ufw_samba_vnc; pause_prompt ;;
            4) opt_plex_quicksync; pause_prompt ;;
            5) opt_remote_tunnels; pause_prompt ;;
            6) opt_migration_network; pause_prompt ;;
            7) opt_plex_db_migration; pause_prompt ;;
            8) opt_toggle_gui_mode; pause_prompt ;;
            9) opt_mac_run_base_all; pause_prompt ;;
            0) return 0 ;;
            *) echo -e "${ERR}Invalid option. Choose 0–9.${RESET}"; sleep 1 ;;
        esac
    done
}

# ==============================================================================
# Top-level platform menu
# ==============================================================================
while true; do
    print_banner
    echo -e "  ${BOLD}${LITE_GOLD}Select the target machine:${RESET}\n"
    echo -e "  ${BOLD}${LITE_GOLD}1)${RESET} Linux Lite (generic Linux PC)"
    echo -e "  ${BOLD}${LITE_GOLD}2)${RESET} Intel Mac running Linux Lite/Ubuntu (MacBook Pro)"
    echo -e "  ${BOLD}${APPLE_GRAY}0)${RESET} Exit script\n"
    read -rp "Select a platform [0-2]: " platform_choice
    case "$platform_choice" in
        1) menu_linux ;;
        2) menu_intel_mac ;;
        0) echo -e "\n${LITE_GOLD}Goodbye from Techys.cc!${RESET}\n"; exit 0 ;;
        *) echo -e "${ERR}Invalid option. Choose 0–2.${RESET}"; sleep 1 ;;
    esac
done
