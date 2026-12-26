# Linux Lite × Plex Post-Install Suite (Generic Linux & Intel Mac)

Created for **Techys.cc**

A modular post-install and server configuration script for running **Linux Lite Xfce** as a Plex media server. It supports both a **generic Linux PC** and an **Intel Mac running Linux Lite/Ubuntu** (reference hardware: Late 2013 MacBook Pro with `Intel Core i7-4850HQ`, `16GB RAM`, `Intel Iris Pro 5200` + `NVIDIA GT 750M`). It includes optional Mac hardware tuning, system tuning, remote access setup, static network migration, and Plex backup/restore tools.

The script starts with a platform menu, and each platform has its own specific sub-menu:

1. **Linux Lite (generic Linux PC)** — no Mac-only hardware steps.
2. **Intel Mac running Linux Lite/Ubuntu** — adds the MacBook hardware, Intel iGPU, and closed-lid option.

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

## Platform Menu

| Option | Description |
| :--- | :--- |
| **1) Linux Lite (Generic Linux PC)** | Opens the sub-menu for a generic Linux Lite/Ubuntu machine. Mac-only hardware steps are not shown. |
| **2) Intel Mac running Linux Lite/Ubuntu** | Opens the sub-menu for an Intel Mac (e.g. MacBook Pro), including MacBook hardware and closed-lid settings. |
| **0) Exit script** | Quits the script. |

### Linux Lite (Generic Linux PC) Sub-menu

| Option | Description |
| :--- | :--- |
| **1) Apps Overhaul & System Tuning** | Removes Firefox, Thunderbird, and LibreOffice; installs Chrome and CLI tools; tunes swap, inotify, networking, journald, and SSD trimming. |
| **2) SSH, UFW, Samba & VNC Server** | Configures SSH, firewall rules, Samba `/srv/media`, and x11vnc remote desktop access. |
| **3) Install Plex Media Server** | Downloads the latest Plex Media Server `.deb` from Plex for the machine's architecture, installs it with `dpkg -i`, starts Plex, detects the GPU with `inxi`, and sets up/tests hardware transcoding (Intel Quick Sync, AMD VA-API, or NVIDIA NVENC). |
| **4) Remote Tunnel Guidance** | Displays guidance for Twingate and Cloudflare Tunnel setup. |
| **5) Hostname & Static IP Migration** | Changes the hostname and can switch NetworkManager from DHCP to a static IP, gateway, and DNS configuration. |
| **6) Plex Database Backup & Restore** | Safely stops Plex to back up or restore `.tar.gz` database/metadata archives in `/srv/media/plex-backups` and fixes `plex:plex` permissions. |
| **7) Toggle Desktop GUI / Headless Boot** | Switches the systemd default boot target between `graphical.target` and `multi-user.target`. |
| **8) Run Base Setup (Steps 1–3)** | Runs the tuning, services, and Plex options in sequence. |
| **0) Back to Platform Menu** | Returns to the platform selection menu. |

### Intel Mac (Ubuntu / Linux Lite) Sub-menu

| Option | Description |
| :--- | :--- |
| **1) MacBook Hardware & Closed-Lid Mode** | Installs Intel graphics, `mbpfan`, and `thermald` tools; disables the NVIDIA GPU; and configures closed-lid behavior. |
| **2) Apps Overhaul & System Tuning** | Same tuning as the Linux sub-menu option 1. |
| **3) SSH, UFW, Samba & VNC Server** | Same remote access setup as the Linux sub-menu option 2. |
| **4) Install Plex Media Server** | Same `.deb` install and `inxi`-based GPU detection/transcoding test as the Linux sub-menu option 3, using the Intel iHD/i965 Quick Sync drivers. |
| **5) Remote Tunnel Guidance** | Same tunnel guidance as the Linux sub-menu option 4. |
| **6) Hostname & Static IP Migration** | Same network migration as the Linux sub-menu option 5. |
| **7) Plex Database Backup & Restore** | Same Plex backup/restore helper as the Linux sub-menu option 6. |
| **8) Toggle Desktop GUI / Headless Boot** | Same boot mode toggle as the Linux sub-menu option 7. |
| **9) Run Base Setup (Steps 1–4)** | Runs the Mac hardware, tuning, services, and Plex options in sequence. |
| **0) Back to Platform Menu** | Returns to the platform selection menu. |

## Recommended Linux Lite Workflow

1. Install **Linux Lite 8.2** using the [official ISO](https://repo.linuxliteos.com/linuxlite/isos/8.2/linux-lite-8.2-64bit.iso).
2. Run the script and choose the platform that matches the machine (Linux Lite or Intel Mac).
3. Run the sub-menu's **Run Base Setup** option (option 8 on Linux Lite, option 9 on Intel Mac) and reboot when prompted.
4. Open `http://<server-ip>:32400/web` to verify Plex and hardware transcoding.
5. Use the **Plex Database Backup & Restore** option (option 6 on Linux Lite, option 7 on Intel Mac) if migrating from an existing server.
6. Use the **Hostname & Static IP** option (option 5 on Linux Lite, option 6 on Intel Mac) when ready to assign the final static IP and hostname.
7. Optionally use the **Toggle Desktop GUI / Headless Boot** option (option 7 on Linux Lite, option 8 on Intel Mac) to switch to headless mode (`multi-user.target`) for daily operation.

## Migrating Plex from macOS

`plex-backup.sh` is an interactive macOS helper for exporting Plex server data before moving it to Linux Lite.

### Run it on the Mac

```bash
chmod +x plex-backup.sh
./plex-backup.sh
```

Quit Plex Media Server completely before continuing. The script refuses to create a backup while Plex is running because copying a live database may produce an inconsistent or corrupt backup.

### macOS Menu Options

| Option | Description |
| :--- | :--- |
| **1) Check Plex locations and sizes** | Finds the standard Plex folder, preferences plist, database folder, and macOS cache locations. |
| **2) Check Plex database size** | Displays the database size and recommends `.tar.gz` compression or an uncompressed `.tar` archive. |
| **3) Back up Plex** | Finds a standard or custom Plex folder, checks destination space, creates a verified archive, and exports the preferences XML. |
| **4) Show Linux Lite restore instructions** | Prints the restore commands for compressed and uncompressed archives. |
| **5) Exit** | Closes the helper. |

### Database Size and Automatic Copy Method

Before creating an archive, the script measures:

```text
Plug-in Support/Databases
```

The default threshold is **2 GiB**:

- Databases smaller than 2 GiB use a compressed `.tar.gz` archive.
- Databases of 2 GiB or larger use an uncompressed `.tar` archive to avoid CPU-heavy gzip compression and finish faster.

The threshold can be changed before running the script:

```bash
PLEX_UNCOMPRESSED_THRESHOLD_GIB=5 ./plex-backup.sh
```

The script also estimates destination requirements and refuses to start if the selected destination is too full. A large database can still make a backup take several minutes or longer, especially on older Macs or slower external drives.

### What the macOS Backup Includes

The script normally uses:

- `$HOME/Library/Application Support/Plex Media Server`
- `$HOME/Library/Preferences/com.plexapp.plexmediaserver.plist`
- `$PLEX_APP_SUPPORT/Plug-in Support/Databases`

If the standard Plex folder cannot be found, the script can accept a custom full path to `Plex Media Server`.

A small database backup has a timestamped name such as:

```text
Plex_Migration_20261207_153000.tar.gz
```

A large database may use:

```text
Plex_Migration_20261207_153000.tar
```

The script exports a private preferences file:

```text
macos_plex_preferences.xml
```

The archive contains the Plex database and metadata but excludes:

- `Plex Media Server/Cache`
- `Plex Media Server/Crash Reports`
- `Plex Media Server/Logs`
- `Plex Media Server/Codecs`
- `Plex Media Server/Transcode`

Choose the Desktop, enter a custom destination, or select a mounted external volume in `/Volumes` when prompted.

### Backup Safety Features

- Checks that Plex is stopped before starting.
- Supports custom Plex data paths.
- Prevents the destination from being inside the Plex source folder.
- Estimates free disk space before creating the archive.
- Uses a `.part` temporary filename and renames the archive only after verification.
- Tests compressed archives with `tar -tzf` or plain archives with `tar -tf`.
- Creates a matching `.sha256` checksum file.
- Removes partial files after interruptions or failed operations.
- Uses private file permissions for exported preferences and backup files.

If the backup appears to be taking a long time, leave the Terminal window open and allow it to finish. This is normal for a large Plex database or when writing to a slow external drive.

## Restoring the macOS Migration on Linux Lite

1. Install Plex Media Server with the post-install Plex option (option 3 on the Linux Lite sub-menu, or option 4 on the Intel Mac sub-menu).
2. Start Plex once, then stop it:

   ```bash
   sudo systemctl stop plexmediaserver
   ```

3. Transfer the archive, `.sha256` checksum, and `macos_plex_preferences.xml` to the Linux Lite server.
4. Verify the archive if desired:

   ```bash
   shasum -a 256 -c Plex_Migration_20261207_153000.tar.gz.sha256
   tar -tzf Plex_Migration_20261207_153000.tar.gz
   # Or, for an uncompressed archive:
   tar -tf Plex_Migration_20261207_153000.tar
   ```

5. Replace the Linux Plex data folder only after confirming the backup:

   ```bash
   sudo rm -rf '/var/lib/plexmediaserver/Library/Application Support/Plex Media Server'
   sudo tar -xzf '/path/to/Plex_Migration_20261207_153000.tar.gz' -C '/var/lib/plexmediaserver/Library/Application Support/'
   # Or, for an uncompressed archive:
   sudo tar -xf '/path/to/Plex_Migration_20261207_153000.tar' -C '/var/lib/plexmediaserver/Library/Application Support/'
   ```

6. Open `macos_plex_preferences.xml` and copy only the relevant values into:

   ```text
   /var/lib/plexmediaserver/Library/Application Support/Plex Media Server/Preferences.xml
   ```

   Identity values to review include:

   - `MachineIdentifier`
   - `ProcessedMachineIdentifier`
   - `PlexOnlineToken`

   The exported XML contains sensitive Plex server identity and token data. Keep it private and remove the exported copy after migration if it is no longer needed.

7. Restore ownership and start Plex:

   ```bash
   sudo chown -R plex:plex '/var/lib/plexmediaserver/Library/Application Support/Plex Media Server'
   sudo systemctl start plexmediaserver
   ```

8. Open `http://<macbook-ip>:32400/web`, edit each library, add the new Linux media path, scan it, and remove the old macOS path.

> The migration moves server data and metadata, not media files. Keep the existing media files accessible under `/srv/media` or another Linux location and update all library paths after the restore.

## Safety Notes

- Always stop Plex before a backup or restore.
- Verify that the backup destination has enough free disk space.
- Keep copies of the archive, `.sha256` checksum, and `macos_plex_preferences.xml`.
- Never share `macos_plex_preferences.xml`; it may contain Plex authentication tokens.
- Restoring by deleting the existing Linux Plex data directory removes that server's existing database and settings.
- Mac and Linux Plex database compatibility can vary by Plex server version. Keeping both Plex servers on compatible, preferably current, versions is strongly recommended.
