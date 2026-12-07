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

1. Install Plex Media Server with **Linux Lite post-install Option 4**.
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
