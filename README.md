# MacBook Pro (Late 2013) × Linux Lite Xfce Post-Install & Plex Server Suite

Created for **Techys.cc**

A modular post-install and server configuration script for running **Linux Lite Xfce** on a **Late 2013 MacBook Pro** (`Intel Core i7-4850HQ`, `16GB RAM`, `Intel Iris Pro 5200` + `NVIDIA GT 750M`) as a Plex media server. It includes hardware tuning, remote access setup, static network migration, and Plex backup/restore tools.

## OS Download

- **Linux Lite 8.2 (64-bit ISO):** [Download linux-lite-8.2-64bit.iso](https://repo.linuxliteos.com/linuxlite/isos/8.2/linux-lite-8.2-64bit.iso)

## Linux Lite Quick Start

Download `postinstall.sh`, make it executable, and run it with `sudo`:

```bash
curl -fL https://raw.githubusercontent.com/techytim-tech/Linux-Lite-Post-Install-on-a-Macbook-Pro-Script/main/postinstall.sh -o postinstall.sh
chmod +x postinstall.sh
sudo ./postinstall.sh
```

> **Note:** The script automatically checks for `git` on startup and installs it if missing.

## Linux Lite Menu Options

| Option | Description |
| :--- | :--- |
| **1) MacBook Hardware & Closed-Lid Mode** | Installs Intel graphics, `mbpfan`, and `thermald` tools; disables the NVIDIA GPU; and configures closed-lid behavior. |
| **2) Apps Overhaul & System Tuning** | Removes Firefox, Thunderbird, and LibreOffice; installs Chrome and CLI tools; tunes swap, inotify, networking, journald, and SSD trimming. |
| **3) SSH, UFW, Samba & VNC Server** | Configures SSH, firewall rules, Samba `/srv/media`, and x11vnc remote desktop access. |
| **4) Install Plex Media Server** | Adds the official Plex repository, starts Plex, and enables the Plex service account's access to Intel graphics devices. |
| **5) Remote Tunnel Guidance** | Displays guidance for Twingate and Cloudflare Tunnel setup. |
| **6) Hostname & Static IP Migration** | Changes the hostname and can switch NetworkManager from DHCP to a static IP, gateway, and DNS configuration. |
| **7) Plex Database Backup & Restore** | Safely stops Plex to back up or restore `.tar.gz` database/metadata archives in `/srv/media/plex-backups` and fixes `plex:plex` permissions. |
| **8) Toggle Desktop GUI / Headless Boot** | Switches the systemd default boot target between `graphical.target` and `multi-user.target`. |
| **9) Run Base Setup (Steps 1–4)** | Runs the base hardware, tuning, services, and Plex setup options in sequence. |

## Recommended Linux Lite Workflow

1. Install **Linux Lite 8.2** using the [official ISO](https://repo.linuxliteos.com/linuxlite/isos/8.2/linux-lite-8.2-64bit.iso).
2. Run **Option 9** (Base Setup Steps 1–4) and reboot when prompted.
3. Open `http://<macbook-ip>:32400/web` to verify Plex and Intel Quick Sync hardware transcoding.
4. Use **Option 7** to restore a Plex database backup if migrating from an existing server.
5. Use **Option 6** when ready to assign the final static IP and hostname.
6. Optionally use **Option 8** to switch to headless mode (`multi-user.target`) for daily operation.

## Migrating Plex from macOS

`plex-backup.sh` is an interactive macOS helper for exporting Plex server data before moving it to Linux Lite.

### Run it on the Mac

```bash
chmod +x plex-backup.sh
./plex-backup.sh
```

Quit the Plex Media Server application before continuing. The script's backup and location checks warn if Plex is still running, because copying the database while it is active can cause corruption.

> **Note:** The backup can take several minutes or longer. If it appears to be taking a while, that usually means your Plex database is large or contains a substantial amount of metadata. Leave the Terminal window open and allow the compression process to finish.

### macOS Menu Options

| Option | Description |
| :--- | :--- |
| **1) Check Plex locations & sizes** | Finds the standard Plex application-support folder, preferences file, and macOS caches. |
| **2) Backup Plex** | Creates a timestamped `.tar.gz` archive and exports the Mac Plex preferences as readable XML. |
| **3) Show Linux Lite restore instructions** | Prints the Linux Lite restore commands and Plex configuration locations. |
| **4) Exit** | Closes the helper. |

### What the macOS Backup Includes

The script checks these standard macOS locations:

- `$HOME/Library/Application Support/Plex Media Server`
- `$HOME/Library/Preferences/com.plexapp.plexmediaserver.plist`
- `$HOME/Library/Caches/PlexMediaServer`

Option 2 creates a timestamped archive such as:

```text
Plex_Migration_20261207_153000.tar.gz
```

It also exports:

```text
macos_plex_preferences.xml
```

The archive contains the Plex database and metadata but excludes:

- `Plex Media Server/Cache`
- `Plex Media Server/Crash Reports`
- `Plex Media Server/Logs`

Choose the Desktop, enter a custom destination, or select a mounted external drive in `/Volumes` when prompted.

## Restoring the macOS Migration on Linux Lite

1. Install Plex Media Server with **Linux Lite post-install Option 4**.
2. Start Plex once, then stop it:

   ```bash
   sudo systemctl stop plexmediaserver
   ```

3. Transfer `Plex_Migration_*.tar.gz` and `macos_plex_preferences.xml` to the Linux Lite server.
4. From the directory containing the archive, replace the Linux Plex data folder:

   ```bash
   sudo rm -rf '/var/lib/plexmediaserver/Library/Application Support/Plex Media Server'
   sudo tar -xzf Plex_Migration_*.tar.gz -C '/var/lib/plexmediaserver/Library/Application Support/'
   ```

5. Open `macos_plex_preferences.xml` and copy the relevant values into:

   ```text
   /var/lib/plexmediaserver/Library/Application Support/Plex Media Server/Preferences.xml
   ```

   Identity values to review include:

   - `MachineIdentifier`
   - `ProcessedMachineIdentifier`
   - `PlexOnlineToken`

6. Restore ownership and start Plex:

   ```bash
   sudo chown -R plex:plex '/var/lib/plexmediaserver/Library/Application Support/Plex Media Server'
   sudo systemctl start plexmediaserver
   ```

7. Open `http://<macbook-ip>:32400/web`, edit each library, add the new Linux media path, scan it, and remove the old macOS path.

> The migration moves server data and metadata, not media files. Keep the existing media files accessible under `/srv/media` or another Linux location and update all library paths after the restore.

## Safety Notes

- Always stop Plex before a backup or restore.
- Verify that the backup destination has enough free disk space.
- Keep a copy of both the archive and `macos_plex_preferences.xml`.
- Restoring by deleting the existing Linux Plex data directory removes that server's existing database and settings.
- Mac and Linux Plex database compatibility can vary by Plex server version. Keeping both versions current before migration is strongly recommended.
