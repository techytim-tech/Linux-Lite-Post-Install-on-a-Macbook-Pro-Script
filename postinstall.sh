#!/usr/bin/env bash

# ==============================================================================
#  MacBook Pro (Late 2013) - Linux Lite Xfce Post-Install & Plex Server Suite
#  Hardware: Intel Core i7-4850HQ | 16GB RAM | Iris Pro 5200 + GT 750M
#  Byline: Techys.cc | Note: Written by Gemini AI tailored to your specs
# ==============================================================================

# --- Theme Colors (Apple Space Gray/Silver & Linux Lite Yellow/Gold) ---
RESET="\033[0m"
BOLD="\033[1m"
DIM="\033[2m"

# ANSI 256-Color Codes
APPLE_SILVER="\033[38;5;252m"
APPLE_GRAY="\033[38;5;242m"
LITE_GOLD="\033[38;5;220m"
LITE_YELLOW="\033[38;5;226m"
SUCCESS="\033[38;5;82m"
WARN="\033[38;5;214m"
ERR="\033[38;5;196m"
CYAN="\033[38;5;51m"

# --- Require Sudo ---
if [[ $EUID -ne 0 ]]; then
    echo -e "${ERR}✖ Please run this script with sudo: sudo bash $0${RESET}"
    exit 1
fi

REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)

# --- Pre-Flight Dependency Check (Git) ---
if ! command -v git &>/dev/null; then
    echo -e "${WARN}⚠ 'git' is not installed. Installing git before launching menu...${RESET}"
    apt-get update -y && apt-get install -y git
    if command -v git &>/dev/null; then
        echo -e "${SUCCESS}✔ Git installed successfully!${RESET}"
        sleep 1
    else
        echo -e "${ERR}✖ Failed to install git. Check your network connection.${RESET}"
        exit 1
    fi
fi

# --- Centered Banner Function ---
print_banner() {
    clear
    local term_width
    term_width=$(tput cols 2>/dev/null || echo 80)

    center_text() {
        local text="$1"
        local color="$2"
        local clean_text
        clean_text=$(echo -e "$text" | sed 's/\x1b\[[0-9;]*m//g')
        local len=${#clean_text}
        local pad=$(( (term_width - len) / 2 ))
        [[ $pad -lt 0 ]] && pad=0
        printf "%*s${color}%b${RESET}\n" "$pad" "" "$text"
    }

    echo -e "${APPLE_GRAY}$(printf '═%.0s' $(seq 1 "$term_width"))${RESET}"
    center_text "  MACBOOK PRO (i7-4850HQ) × LINUX LITE XFCE  🪶" "${BOLD}${LITE_GOLD}"
    center_text "COMPLETE POST-INSTALL, PLEX, TERMIX & MIGRATION SUITE" "${BOLD}${APPLE_SILVER}"
    echo ""
    center_text "Created for Techys.cc" "${BOLD}${LITE_YELLOW}"
    center_text "Note: Gemini AI wrote this script tailored to your exact MacBook Pro specs" "${DIM}${APPLE_SILVER}"
    echo -e "${APPLE_GRAY}$(printf '═%.0s' $(seq 1 "$term_width"))${RESET}"
    echo ""
}

pause_prompt() {
    echo ""
    read -rp "$(echo -e "${LITE_GOLD}Press [Enter] to return to the menu...${RESET}")"
}

# ==============================================================================
# OPTION 1: Apple Hardware, Intel Iris Pro Drivers & Closed-Lid Mode
# ==============================================================================
opt_hardware_headless() {
    echo -e "\n${BOLD}${LITE_GOLD} [1] Configuring MacBook Pro Hardware, Intel GPU & Closed-Lid Mode...${RESET}\n"

    echo -e "${CYAN}➜ Installing Intel Iris Pro Quick Sync drivers & Apple thermal daemons...${RESET}"
    apt-get update -y
    apt-get install -y intel-media-va-driver-non-free vainfo mesa-utils mbpfan thermald \
        curl wget gnupg2 software-properties-common

    systemctl enable --now mbpfan
    systemctl enable --now thermald

    echo -e "${CYAN}➜ Disabling discrete NVIDIA GT 750M (relying on cooler Intel Iris Pro 5200)...${RESET}"
    cat <<EOF > /etc/modprobe.d/blacklist-nvidia-macbook.conf
blacklist nouveau
blacklist nvidia
blacklist nvidia_drm
blacklist nvidia_modeset
options nouveau modeset=0
EOF
    update-initramfs -u

    echo -e "${CYAN}➜ Configuring systemd-logind & Xfce to ignore lid close (dead screen mode)...${RESET}"
    sed -i 's/^#HandleLidSwitch=.*/HandleLidSwitch=ignore/' /etc/systemd/logind.conf
    sed -i 's/^#HandleLidSwitchExternalPower=.*/HandleLidSwitchExternalPower=ignore/' /etc/systemd/logind.conf
    sed -i 's/^#HandleLidSwitchDocked=.*/HandleLidSwitchDocked=ignore/' /etc/systemd/logind.conf
    sed -i 's/^#LidSwitchIgnoreInhibited=.*/LidSwitchIgnoreInhibited=no/' /etc/systemd/logind.conf

    grep -q "^HandleLidSwitch=ignore" /etc/systemd/logind.conf || echo "HandleLidSwitch=ignore" >> /etc/systemd/logind.conf
    grep -q "^HandleLidSwitchExternalPower=ignore" /etc/systemd/logind.conf || echo "HandleLidSwitchExternalPower=ignore" >> /etc/systemd/logind.conf
    grep -q "^HandleLidSwitchDocked=ignore" /etc/systemd/logind.conf || echo "HandleLidSwitchDocked=ignore" >> /etc/systemd/logind.conf

    if id "$REAL_USER" &>/dev/null; then
        su - "$REAL_USER" -c "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u "$REAL_USER")/bus xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/lid-action-on-ac -n -t int -s 0" 2>/dev/null || true
        su - "$REAL_USER" -c "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u "$REAL_USER")/bus xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/lid-action-on-battery -n -t int -s 0" 2>/dev/null || true
    fi
    systemctl restart systemd-logind

    echo -e "\n${SUCCESS}✔ Hardware drivers, mbpfan, Intel iGPU priority & closed-lid mode configured!${RESET}"
}

# ==============================================================================
# OPTION 2: App Management & System Speed / 16GB RAM Optimizations
# ==============================================================================
opt_apps_and_tuning() {
    echo -e "\n${BOLD}${LITE_GOLD}⚡ [2] App Overhaul (Chrome In, Bloat Out) & 16GB RAM / SSD Tuning...${RESET}\n"

    echo -e "${CYAN}➜ Purging Firefox, Thunderbird & LibreOffice...${RESET}"
    apt-get purge -y firefox* libreoffice* thunderbird*
    apt-get autoremove -y --purge

    echo -e "${CYAN}➜ Installing Google Chrome Stable & CLI essentials...${RESET}"
    wget -q -O - https://google.com | gpg --dearmor --yes -o /usr/share/keyrings/google-chrome.gpg
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] http://google.com stable main" > /etc/apt/sources.list.d/google-chrome.list
    apt-get update -y
    apt-get install -y google-chrome-stable htop btop net-tools tmux unzip p7zip-full rsync avahi-daemon

    systemctl enable --now avahi-daemon

    echo -e "${CYAN}➜ Applying 16GB RAM swappiness, SSD TRIM, BBR & Plex inotify kernel tunables...${RESET}"
    cat <<EOF > /etc/sysctl.d/99-techys-macbook-tune.conf
vm.swappiness=10
vm.vfs_cache_pressure=50
fs.inotify.max_user_watches=524288
fs.inotify.max_user_instances=512
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
EOF
    sysctl --system

    systemctl enable --now fstrim.timer
    mkdir -p /etc/systemd/journald.conf.d
    cat <<EOF > /etc/systemd/journald.conf.d/size-limit.conf
[Journal]
SystemMaxUse=200M
EOF
    systemctl restart systemd-journald

    apt-get upgrade -y && apt-get autoremove -y && apt-get clean
    echo -e "\n${SUCCESS}✔ Chrome installed, bloat purged, and system performance tuned!${RESET}"
}

# ==============================================================================
# OPTION 3: SSH, UFW Firewall, Samba Shares & VNC (Termix Ready)
# ==============================================================================
opt_ssh_ufw_samba_vnc() {
    echo -e "\n${BOLD}${LITE_GOLD}🛡️ [3] Setting Up SSH, UFW Firewall, Samba Shares & VNC (Termix Ready)...${RESET}\n"

    echo -e "${CYAN}➜ Installing & enabling OpenSSH Server and UFW Firewall...${RESET}"
    apt-get update -y
    apt-get install -y openssh-server ufw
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
    ufw allow 5900/tcp comment 'VNC Remote Desktop for Termix'

    ufw --force enable
    ufw status numbered

    echo -e "\n${CYAN}➜ Installing & configuring Samba (/srv/media share)...${RESET}"
    apt-get install -y samba samba-common-bin

    mkdir -p /srv/media
    chown -R "$REAL_USER":"$REAL_USER" /srv/media
    chmod -R 775 /srv/media

    cp /etc/samba/smb.conf /etc/samba/smb.conf.bak

    if ! grep -q "\[Media\]" /etc/samba/smb.conf; then
        cat <<EOF >> /etc/samba/smb.conf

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

    echo -e "${LITE_YELLOW}Set a Samba network share password for user '${REAL_USER}' (or press Ctrl+C to skip):${RESET}"
    smbpasswd -a "$REAL_USER"
    systemctl enable --now smbd nmbd

    echo -e "\n${CYAN}➜ Installing & configuring x11vnc (Port 5900) for Termix Remote Desktop...${RESET}"
    apt-get install -y x11vnc

    mkdir -p "$REAL_HOME/.vnc"
    echo -e "${LITE_YELLOW}Enter a VNC connection password for Termix (max 8 chars):${RESET}"
    x11vnc -storepasswd "$REAL_HOME/.vnc/passwd"
    chown -R "$REAL_USER":"$REAL_USER" "$REAL_HOME/.vnc"
    chmod 600 "$REAL_HOME/.vnc/passwd"

    cat <<EOF > /etc/systemd/system/x11vnc.service
[Unit]
Description=x11vnc Remote Desktop Server for Termix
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

    systemctl daemon-reload
    systemctl enable --now x11vnc.service

    local ip_addr
    ip_addr=$(hostname -I | awk '{print $1}')
    echo -e "\n${SUCCESS}✔ SSH, UFW, Samba (/srv/media) & VNC (Port 5900) are active!${RESET}"
    echo -e "${APPLE_SILVER}   • Termix SSH: ${LITE_YELLOW}${ip_addr}:22${RESET}"
