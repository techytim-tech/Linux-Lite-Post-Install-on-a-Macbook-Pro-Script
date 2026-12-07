#!/bin/sh

# Plex macOS to Linux Lite Migration Helper

PLEX_APP_SUPPORT="$HOME/Library/Application Support/Plex Media Server"
PLEX_PLIST="$HOME/Library/Preferences/com.plexapp.plexmediaserver.plist"
PLEX_CACHES="$HOME/Library/Caches/PlexMediaServer"

print_header() {
    echo "======================================================="
    echo "       Plex macOS -> Linux Lite Migration Tool"
    echo "======================================================="
}

check_plex_running() {
    if pgrep -x "Plex Media Server" >/dev/null 2>&1; then
        echo "[WARNING] Plex Media Server is currently RUNNING!"
        echo "          Quit Plex from the top menu bar before backing up"
        echo "          to prevent database corruption."
        echo ""
        return 1
    else
        echo "[OK] Plex Media Server is stopped."
        echo ""
        return 0
    fi
}

# OPTION 1: Check Locations
check_locations() {
    echo "--- Option 1: Scanning Plex Locations on this Mac ---"
    check_plex_running

    if [ -d "$PLEX_APP_SUPPORT" ]; then
        TOTAL_SIZE=$(du -sh "$PLEX_APP_SUPPORT" 2>/dev/null | cut -f1)
        echo "[FOUND] Plex Application Data ($TOTAL_SIZE total):"
        echo "        $PLEX_APP_SUPPORT"

        if [ -d "$PLEX_APP_SUPPORT/Cache" ]; then
            CACHE_SIZE=$(du -sh "$PLEX_APP_SUPPORT/Cache" 2>/dev/null | cut -f1)
            echo "        -> Includes Cache folder ($CACHE_SIZE) [Skipped during backup]"
        fi
    else
        echo "[MISSING] Standard folder not found at:"
        echo "          $PLEX_APP_SUPPORT"
        echo "          Searching Mac for custom Plex folders..."
        mdfind -name "Plex Media Server" 2>/dev/null | grep "Application Support" | sed 's/^/          Found: /'
    fi

    echo ""
    if [ -f "$PLEX_PLIST" ]; then
        echo "[FOUND] macOS Server Settings & Tokens (.plist):"
        echo "        $PLEX_PLIST"
    else
        echo "[MISSING] Preferences file not found at $PLEX_PLIST"
    fi

    echo ""
    if [ -d "$PLEX_CACHES" ]; then
        SYS_CACHE=$(du -sh "$PLEX_CACHES" 2>/dev/null | cut -f1)
        echo "[INFO]  macOS System Cache ($SYS_CACHE) [Not needed for Linux]:"
        echo "        $PLEX_CACHES"
    fi
    echo ""
}

# Helper function to select destination folder
select_destination() {
    echo "--- Select Backup Destination ---"
    echo "1) Desktop ($HOME/Desktop/Plex_Backup)"
    echo "2) Enter a custom path manually"

    # Detect mounted external drives in /Volumes
    VOL_COUNT=2
    VOL_LIST=""
    for vol in /Volumes/*; do
        if [ -d "$vol" ] && [ "$vol" != "/Volumes/Macintosh HD" ] && [ ! -L "$vol" ]; then
            VOL_COUNT=$((VOL_COUNT + 1))
            echo "$VOL_COUNT) External Drive: $vol/Plex_Backup"
            VOL_LIST="$VOL_LIST|$VOL_COUNT:$vol/Plex_Backup"
        fi
    done

    echo ""
    printf "Choose destination [1-%d]: " "$VOL_COUNT"
    read -r DEST_CHOICE

    case "$DEST_CHOICE" in
        1)
            SELECTED_DEST="$HOME/Desktop/Plex_Backup"
            ;;
        2)
            printf "Enter full path (e.g. /Users/name/Backups): "
            read -r CUSTOM_PATH
            SELECTED_DEST="$CUSTOM_PATH"
            ;;
        *)
            # Match external volume choice
            MATCH=$(echo "$VOL_LIST" | tr '|' '\n' | grep "^$DEST_CHOICE:" | cut -d':' -f2-)
            if [ -n "$MATCH" ]; then
                SELECTED_DEST="$MATCH"
            else
                echo "[INVALID] Defaulting to Desktop."
                SELECTED_DEST="$HOME/Desktop/Plex_Backup"
            fi
            ;;
    esac
}

# OPTION 2: Backup Plex
backup_plex() {
    echo "--- Option 2: Backup Plex Data ---"
    check_plex_running

    if [ ! -d "$PLEX_APP_SUPPORT" ]; then
        echo "[ERROR] Cannot find Plex Media Server folder at:"
        echo "        $PLEX_APP_SUPPORT"
        return 1
    fi

    select_destination

    if [ -z "$SELECTED_DEST" ]; then
        echo "[ERROR] No destination provided. Cancelling backup."
        return 1
    fi

    mkdir -p "$SELECTED_DEST" || { echo "[ERROR] Could not create folder: $SELECTED_DEST"; return 1; }

    # Export readable XML of macOS plist
    if [ -f "$PLEX_PLIST" ]; then
        plutil -convert xml1 -o "$SELECTED_DEST/macos_plex_preferences.xml" "$PLEX_PLIST"
        echo "[OK] Exported Mac server settings to: $SELECTED_DEST/macos_plex_preferences.xml"
    fi

    ARCHIVE_FILE="$SELECTED_DEST/Plex_Migration_$(date +%Y%m%d_%H%M%S).tar.gz"
    echo "[WORKING] Compressing Plex database & metadata (skipping Cache & Logs)..."
    echo "          Saving to: $ARCHIVE_FILE"
    echo "          Please wait, this can take several minutes..."

    tar -czf "$ARCHIVE_FILE" \
        --exclude="Plex Media Server/Cache" \
        --exclude="Plex Media Server/Crash Reports" \
        --exclude="Plex Media Server/Logs" \
        -C "$HOME/Library/Application Support" "Plex Media Server"

    if [ $? -eq 0 ]; then
        FINAL_SIZE=$(du -sh "$ARCHIVE_FILE" | cut -f1)
        echo ""
        echo "[SUCCESS] Backup complete! ($FINAL_SIZE)"
        echo "          Backup File: $ARCHIVE_FILE"
        echo "          Settings:    $SELECTED_DEST/macos_plex_preferences.xml"
    else
        echo "[ERROR] Backup failed. Check available disk space at $SELECTED_DEST."
    fi
    echo ""
}

# OPTION 3: Instructions for Linux Lite
show_linux_instructions() {
    echo "======================================================="
    echo "   Option 3: How & Where to Restore on Linux Lite"
    echo "======================================================="
    echo ""
    echo "1. INSTALL PLEX ON LINUX LITE FIRST"
    echo "   Install Plex Media Server on Linux Lite, start it once,"
    echo "   and then stop it before restoring your backup:"
    echo "   $ sudo systemctl stop plexmediaserver"
    echo ""
    echo "2. TARGET FOLDER LOCATION ON LINUX LITE"
    echo "   Linux Lite stores Plex data here:"
    echo "   /var/lib/plexmediaserver/Library/Application Support/"
    echo ""
    echo "3. EXTRACT YOUR BACKUP FILE"
    echo "   Move your .tar.gz file to Linux Lite, open Terminal in"
    echo "   that folder, and run:"
    echo "   $ sudo rm -rf \"/var/lib/plexmediaserver/Library/Application Support/Plex Media Server\""
    echo "   $ sudo tar -xzf Plex_Migration_*.tar.gz -C \"/var/lib/plexmediaserver/Library/Application Support/\""
    echo ""
    echo "4. COPY SERVER IDENTITY (FROM macos_plex_preferences.xml)"
    echo "   Open 'macos_plex_preferences.xml' from your backup and copy"
    echo "   the values for these keys into the Linux Preferences.xml file:"
    echo "   - MachineIdentifier"
    echo "   - ProcessedMachineIdentifier"
    echo "   - PlexOnlineToken"
    echo "   Linux file path:"
    echo "   /var/lib/plexmediaserver/Library/Application Support/Plex Media Server/Preferences.xml"
    echo ""
    echo "5. FIX PERMISSIONS & START PLEX"
    echo "   Run these two commands on Linux Lite:"
    echo "   $ sudo chown -R plex:plex \"/var/lib/plexmediaserver/Library/Application Support/Plex Media Server\""
    echo "   $ sudo systemctl start plexmediaserver"
    echo ""
    echo "6. UPDATE MEDIA FOLDER PATHS"
    echo "   Open Plex Web UI -> Edit each Library -> Add your new Linux"
    echo "   media folder path -> Scan Library -> Remove old Mac folder path."
    echo "======================================================="
    echo ""
}

# Main Menu Loop
while true; do
    print_header
    echo "1) Check Plex locations & sizes on this Mac"
    echo "2) Backup Plex (Choose destination folder/drive)"
    echo "3) Show how and where to put backup on Linux Lite"
    echo "4) Exit"
    echo ""
    printf "Select an option [1-4]: "
    read -r CHOICE
    echo ""

    case "$CHOICE" in
        1) check_locations ;;
        2) backup_plex ;;
        3) show_linux_instructions ;;
        4) echo "Goodbye!"; exit 0 ;;
        *) echo "Invalid choice. Please enter 1, 2, 3, or 4."; echo "" ;;
    esac
done

