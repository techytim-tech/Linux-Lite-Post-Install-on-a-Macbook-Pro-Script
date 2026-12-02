#!/usr/bin/env bash

# ==============================================================================
# MacBook Pro (Late 2013) - Linux Lite Xfce Post-Install & Plex Server Suite
# Hardware: Intel Core i7-4850HQ | 16GB RAM | Iris Pro 5200 + GT 750M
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
    printf '%b\n' "${BOLD}${LITE_GOLD}  MACBOOK PRO (i7-4850HQ) × LINUX LITE XFCE  🪶${RESET}"
    printf '%b\n' "${BOLD}${APPLE_SILVER}COMPLETE POST-INSTALL, PLEX, TERMIX & MIGRATION SUITE${RESET}"
    printf '\n%b\n' "${BOLD}${LITE_YELLOW}Created for Techys.cc${RESET}"
    printf '%*s\n' "$term_width" '' | tr ' ' '═'
    echo
}

pause_prompt() {
    echo
    read -rp "$(echo -e "${LITE_GOLD}Press [Enter] to return to the menu...${RESET}")"
}

opt_hardware_headless() {
    echo -e "\n${BOLD}${LITE_GOLD} [1] Configuring MacBook Pro hardware and closed-lid mode...${RESET}\n"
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

opt_apps_and_tuning() {
    echo -e "\n${BOLD}${LITE_GOLD}⚡ [2] Apps and system performance tuning...${RESET}\n"
    apt-get purge -y 'firefox*' 'libreoffice*' 'thunderbird*'
    apt-get autoremove -y --purge
    install -d -m 0755 /usr/share/keyrings
    wget -qO- https://dl.google.com/linux/linux_signing_key.pub | gpg --dearmor --yes -o /usr/share/keyrings/google-chrome.gpg || return 1
    echo 'deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main' > /etc/apt/sources.list.d/google-chrome.list
    apt-get update -y && apt-get install -y google-chrome-stable htop btop net-tools tmux unzip p7zip-full rsync avahi-daemon || return 1
    systemctl enable --now avahi-daemon
    cat > /etc/sysctl.d/99-techys-macbook-tune.conf <<'EOF'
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

opt_ssh_ufw_samba_vnc() {
    echo -e "\n${BOLD}${LITE_GOLD}🛡️ [3] SSH, UFW, Samba and VNC setup...${RESET}\n"
    apt-get update -y && apt-get install -y openssh-server ufw samba samba-common-bin x11vnc || return 1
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
    chown "$REAL_USER":"$REAL_USER" /srv/media
    chmod 775 /srv/media
    cp -n /etc/samba/smb.conf /etc/samba/smb.conf.bak
    if ! grep -q '^\[Media\]' /etc/samba/smb.conf; then
        cat >> /etc/samba/smb.conf <<EOF

[Media]
   comment = MacBook Plex Media Share
   path = /srv/media
   browseable = yes
   read only = no
   guest ok = no
   valid users = ${REAL_USER}
   create mask = 0775
   directory mask = 0775
EOF
    fi
    smbpasswd -a "$REAL_USER" || return 1
    systemctl enable --now smbd nmbd
    mkdir -p "$REAL_HOME/.vnc"
    echo -e "${LITE_YELLOW}Enter a VNC connection password (max 8 characters):${RESET}"
    x11vnc -storepasswd "$REAL_HOME/.vnc/passwd" || return 1
    chown -R "$REAL_USER":"$REAL_USER" "$REAL_HOME/.vnc"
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
    local ip_addr
    ip_addr=$(hostname -I | awk '{print $1}')
    echo -e "\n${SUCCESS}✔ SSH, UFW, Samba (/srv/media) & VNC are active!${RESET}"
    echo -e "${APPLE_SILVER}   • Termix SSH: ${LITE_YELLOW}${ip_addr}:22${RESET}"
    echo -e "${APPLE_SILVER}   • Termix VNC: ${LITE_YELLOW}${ip_addr}:5900${RESET}"
    echo -e "${APPLE_SILVER}   • SMB Share:  ${LITE_YELLOW}\\\\${ip_addr}\\Media${RESET}"
}

opt_plex_quicksync() {
    echo -e "\n${BOLD}${LITE_GOLD}🎬 [4] Installing Plex Media Server...${RESET}\n"
    install -d -m 0755 /usr/share/keyrings
    curl -fsSL https://downloads.plex.tv/plex-keys/PlexSign.key | gpg --dearmor --yes -o /usr/share/keyrings/plex-archive-keyring.gpg || return 1
    echo 'deb [signed-by=/usr/share/keyrings/plex-archive-keyring.gpg] https://downloads.plex.tv/repo/deb public main' > /etc/apt/sources.list.d/plexmediaserver.list
    apt-get update -y && apt-get install -y plexmediaserver || return 1
    usermod -aG video plex 2>/dev/null || true
    usermod -aG render plex 2>/dev/null || true
    systemctl enable --now plexmediaserver
    if [[ -e /dev/dri/renderD128 ]]; then
        echo -e "${SUCCESS}✔ Hardware render node found at /dev/dri/renderD128${RESET}"
        (LIBVA_DRIVER_NAME=iHD vainfo 2>/dev/null || LIBVA_DRIVER_NAME=i965 vainfo 2>/dev/null) | grep -E 'Driver version|VAProfileH264|VAProfileHEVC' | head -n 8 || true
    else
        echo -e "${WARN}⚠ /dev/dri/renderD128 not active; check Intel graphics and reboot.${RESET}"
    fi
    local ip_addr
    ip_addr=$(hostname -I | awk '{print $1}')
    echo -e "${SUCCESS}✔ Plex installed. Web UI: ${BOLD}${LITE_YELLOW}http://${ip_addr}:32400/web${RESET}"
}

opt_remote_tunnels() {
    echo -e "\n${BOLD}${LITE_GOLD}🔐 [5] Remote tunnel setup${RESET}\n"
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

opt_migration_network() {
    echo -e "\n${BOLD}${LITE_GOLD}🔄 [6] Hostname and static IP migration${RESET}\n"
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

opt_plex_db_migration() {
    local plex_app_dir="/var/lib/plexmediaserver/Library/Application Support/Plex Media Server"
    local backup_dir="/srv/media/plex-backups"
    if [[ ! -d "$plex_app_dir" ]]; then
        echo -e "${ERR}Plex data directory not found; install Plex first.${RESET}"
        return 1
    fi
    echo -e "\n${BOLD}${LITE_GOLD}📦 [7] Plex backup, restore, or permissions${RESET}\n"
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

opt_toggle_gui_mode() {
    echo -e "\n${BOLD}${LITE_GOLD}🖥️ [8] Toggle boot mode${RESET}\n"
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

opt_run_base_all() {
    opt_hardware_headless && opt_apps_and_tuning && opt_ssh_ufw_samba_vnc && opt_plex_quicksync || return 1
    echo -e "\n${BOLD}${SUCCESS}Base setup complete. A reboot is recommended.${RESET}"
    read -rp "Reboot now? [y/N]: " answer
    [[ "$answer" =~ ^[Yy]$ ]] && reboot
}

while true; do
    print_banner
    echo -e "  ${BOLD}${LITE_GOLD}1)${RESET} MacBook hardware, Intel Iris Pro GPU & closed-lid mode"
    echo -e "  ${BOLD}${LITE_GOLD}2)${RESET} Apps overhaul & RAM/SSD performance tuning"
    echo -e "  ${BOLD}${LITE_GOLD}3)${RESET} SSH, UFW, Samba shares & VNC server"
    echo -e "  ${BOLD}${LITE_GOLD}4)${RESET} Install Plex Media Server & test Quick Sync"
    echo -e "  ${BOLD}${LITE_GOLD}5)${RESET} Remote tunnel installation guidance"
    echo -e "  ${BOLD}${LITE_GOLD}6)${RESET} Change hostname & configure static IP"
    echo -e "  ${BOLD}${LITE_GOLD}7)${RESET} Plex database backup/restore helper"
    echo -e "  ${BOLD}${LITE_GOLD}8)${RESET} Toggle desktop GUI/headless boot mode"
    echo -e "  ${BOLD}${LITE_GOLD}9)${RESET} Run base setup steps 1–4"
    echo -e "  ${BOLD}${APPLE_GRAY}0)${RESET} Exit script\n"
    read -rp "Select an option [0-9]: " choice
    case "$choice" in
        1) opt_hardware_headless; pause_prompt ;;
        2) opt_apps_and_tuning; pause_prompt ;;
        3) opt_ssh_ufw_samba_vnc; pause_prompt ;;
        4) opt_plex_quicksync; pause_prompt ;;
        5) opt_remote_tunnels; pause_prompt ;;
        6) opt_migration_network; pause_prompt ;;
        7) opt_plex_db_migration; pause_prompt ;;
        8) opt_toggle_gui_mode; pause_prompt ;;
        9) opt_run_base_all; pause_prompt ;;
        0) echo -e "\n${LITE_GOLD}Goodbye from Techys.cc!${RESET}\n"; exit 0 ;;
        *) echo -e "${ERR}Invalid option. Choose 0–9.${RESET}"; sleep 1 ;;
    esac
done
