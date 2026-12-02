# MacBook Pro (Late 2013) × Linux Lite Xfce Post-Install & Plex Server Suite

Created for **Techys.cc**

A modular post-install and server configuration script for running **Linux Lite Xfce** on a **Late 2013 MacBook Pro** (`Intel Core i7-4850HQ`, `16GB RAM`, `Intel Iris Pro 5200` + `NVIDIA GT 750M`) as a closed-lid headless **Plex Media Server**.

## OS Download

* **Linux Lite 8.2 (64-bit ISO):** [Download linux-lite-8.2-64bit.iso](https://repo.linuxliteos.com/linuxlite/isos/8.2/linux-lite-8.2-64bit.iso)

## Quick Start

Download, make executable, and run the script with `sudo`:

```bash
curl -fL https://githubusercontent.com -o postinstall.sh
chmod +x postinstall.sh
sudo ./postinstall.sh
```

> **Note:** The script automatically checks for `git` on startup and installs it if missing.

---

## Menu Options

| Option | Description |
| :--- | :--- |
| **1) MacBook Hardware & Closed-Lid Mode** | Installs Intel Iris Pro VA-API drivers (`intel-media-va-driver-non-free`), `mbpfan`, and `thermald`; blacklists the discrete NVIDIA GT 750M to reduce heat; prevents sleep when the lid is closed. |
| **2) Apps Overhaul & System Tuning** | Removes Firefox, Thunderbird, and LibreOffice; installs Google Chrome, `avahi-daemon`, and CLI tools; optimizes `swappiness`, `inotify` watches for Plex, weekly SSD `fstrim`, and TCP BBR. |
| **3) SSH, UFW, Samba & VNC Server** | Enables OpenSSH; configures UFW rules (`22`, `80`, `443`, `32400`, Plex DLNA/GDM, Samba, and `5900`); creates `/srv/media` SMB share; configures `x11vnc` on port `5900`. |
| **4) Install Plex Media Server** | Adds the official Plex repository, adds the `plex` user to `video` and `render` groups, starts Plex, and verifies Intel Quick Sync (`/dev/dri/renderD128`). |
| **5) Remote Tunnel Guidance** | Displays official setup pointers for Twingate and Cloudflare Tunnel (`cloudflared`). |
| **6) Hostname & Static IP Migration** | Updates the system hostname and switches an active NetworkManager connection from DHCP to a manual static IP, subnet, gateway, and DNS. |
| **7) Plex Database Backup & Restore** | Safely stops Plex to back up or restore `.tar.gz` database/metadata archives in `/srv/media/plex-backups` and fixes `plex:plex` permissions. |
| **8) Toggle Desktop GUI / Headless Boot** | Switches the default systemd boot target between `graphical.target` (Xfce + VNC) and `multi-user.target` (headless terminal). |
| **9) Run Base Setup (Steps 1–4)** | Runs Options 1 through 4 in sequence and prompts to reboot. |

---

## Recommended Workflow

1. Install **Linux Lite 8.2** using the [official ISO](https://repo.linuxliteos.com/linuxlite/isos/8.2/linux-lite-8.2-64bit.iso).
2. Run **Option 9** (Base Setup Steps 1–4) and reboot when prompted.
3. Open `http://<macbook-ip>:32400/web` to verify Plex and Intel Quick Sync hardware transcoding.
4. Use **Option 7** to restore a Plex database backup if migrating from an existing server.
5. Use **Option 6** when ready to assign your final static IP and hostname.
6. Optionally use **Option 8** to switch to headless mode (`multi-user.target`) for daily operation.
