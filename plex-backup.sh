#!/bin/sh

# Plex macOS to Linux Lite Migration Helper
# Set a private default for exported preferences, tokens, and backup archives.
umask 077

PLEX_APP_SUPPORT="$HOME/Library/Application Support/Plex Media Server"
PLEX_PLIST="$HOME/Library/Preferences/com.plexapp.plexmediaserver.plist"
PLEX_CACHES="$HOME/Library/Caches/PlexMediaServer"
PLEX_DATABASES="$PLEX_APP_SUPPORT/Plug-in Support/Databases"
# If the database directory is at least 2 GiB, use an uncompressed tar archive
# to avoid gzip CPU time. Override with PLEX_UNCOMPRESSED_THRESHOLD_GIB if desired.
PLEX_UNCOMPRESSED_THRESHOLD_GIB=${PLEX_UNCOMPRESSED_THRESHOLD_GIB:-2}
PARTIAL_FILE=""

print_header() {
    echo "======================================================="
    echo "       Plex macOS -> Linux Lite Migration Tool"
    echo "======================================================="
}

cleanup_partial() {
    if [ -n "$PARTIAL_FILE" ] && [ -f "$PARTIAL_FILE" ]; then
        rm -f "$PARTIAL_FILE"
        echo "[INFO] Removed incomplete file: $PARTIAL_FILE" >&2
    fi
}

handle_signal() {
    cleanup_partial
    exit 1
}
trap handle_signal HUP INT TERM

require_command() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "[ERROR] Required command not found: $1" >&2
        return 1
    fi
}

check_plex_running() {
    if pgrep -x "Plex Media Server" >/dev/null 2>&1; then
        echo "[WARNING] Plex Media Server is currently RUNNING!"
        echo "          Quit Plex completely before checking database size or backing up."
        echo "          A live database copy may be inconsistent or corrupt."
        echo ""
        return 1
    fi
    echo "[OK] Plex Media Server is stopped."
    echo ""
    return 0
}

get_source_path() {
    SELECTED_SOURCE="$PLEX_APP_SUPPORT"
    if [ -d "$SELECTED_SOURCE" ]; then
        return 0
    fi

    echo "[MISSING] Standard Plex folder not found:"
    echo "          $SELECTED_SOURCE"
    echo "Spotlight search results for possible custom folders:"
    if command -v mdfind >/dev/null 2>&1; then
        mdfind -name "Plex Media Server" 2>/dev/null | grep 'Application Support' | sed 's/^/  /'
    else
        echo "  (mdfind is unavailable)"
    fi
    printf "Enter the full Plex Media Server folder path, or leave blank to cancel: "
    if ! read -r CUSTOM_SOURCE; then
        return 1
    fi
    case "$CUSTOM_SOURCE" in
        '~') CUSTOM_SOURCE=$HOME ;;
        '~/'*) CUSTOM_SOURCE="$HOME/${CUSTOM_SOURCE#~/}" ;;
    esac
    if [ -d "$CUSTOM_SOURCE" ]; then
        SELECTED_SOURCE=$CUSTOM_SOURCE
        PLEX_DATABASES="$SELECTED_SOURCE/Plug-in Support/Databases"
        return 0
    fi
    echo "[ERROR] Plex data folder does not exist: $CUSTOM_SOURCE"
    return 1
}

# Report the complete Plex data size, the data excluded by the backup, and the
# automatic archive format. The included-data size is an uncompressed estimate;
# gzip archives may be smaller and tar metadata can cause small differences.
check_database_size() {
    echo "--- Plex Backup Size and Archive Method ---"
    check_plex_running || return 1
    get_source_path || return 1

    SOURCE_KB=$(du -sk "$SELECTED_SOURCE" 2>/dev/null | awk 'NR == 1 {print $1}')
    if [ -z "$SOURCE_KB" ]; then
        echo "[ERROR] Could not calculate Plex data folder size."
        return 1
    fi

    # Keep these exclusions in sync with the tar commands in backup_plex().
    EXCLUDED_KB=0
    for EXCLUDED_DIR in \
        "$SELECTED_SOURCE/Cache" \
        "$SELECTED_SOURCE/Crash Reports" \
        "$SELECTED_SOURCE/Logs" \
        "$SELECTED_SOURCE/Codecs" \
        "$SELECTED_SOURCE/Transcode"; do
        if [ -e "$EXCLUDED_DIR" ]; then
            DIR_KB=$(du -sk "$EXCLUDED_DIR" 2>/dev/null | awk 'NR == 1 {print $1}')
            if [ -n "$DIR_KB" ]; then
                EXCLUDED_KB=$((EXCLUDED_KB + DIR_KB))
            fi
        fi
    done
    BACKUP_KB=$((SOURCE_KB - EXCLUDED_KB))
    if [ "$BACKUP_KB" -lt 0 ]; then
        BACKUP_KB=0
    fi

    SOURCE_SIZE=$(du -sh "$SELECTED_SOURCE" 2>/dev/null | awk 'NR == 1 {print $1}')
    EXCLUDED_SIZE=$(awk -v kb="$EXCLUDED_KB" 'BEGIN { printf "%.1f GiB", kb / 1024 / 1024 }')
    BACKUP_SIZE=$(awk -v kb="$BACKUP_KB" 'BEGIN { printf "%.1f GiB", kb / 1024 / 1024 }')
    echo "Plex data folder:               $SELECTED_SOURCE"
    echo "Whole Plex data folder:         $SOURCE_SIZE"
    echo "Excluded cache/logs/etc.:       $EXCLUDED_SIZE"
    echo "Estimated data included:        $BACKUP_SIZE (before compression)"

    DATABASE_DIR="$SELECTED_SOURCE/Plug-in Support/Databases"
    THRESHOLD_KB=$((PLEX_UNCOMPRESSED_THRESHOLD_GIB * 1024 * 1024))
    if [ ! -d "$DATABASE_DIR" ]; then
        echo "[MISSING] Database folder not found: $DATABASE_DIR"
        echo "Recommended method: compressed .tar.gz (no database folder found)."
        echo "The database size threshold selects the archive format; it does not limit backup contents."
        echo ""
        return 0
    fi

    DATABASE_KB=$(du -sk "$DATABASE_DIR" 2>/dev/null | awk 'NR == 1 {print $1}')
    if [ -z "$DATABASE_KB" ]; then
        echo "[ERROR] Could not calculate database folder size."
        return 1
    fi
    DATABASE_SIZE=$(du -sh "$DATABASE_DIR" 2>/dev/null | awk 'NR == 1 {print $1}')
    echo "Database folder:                $DATABASE_SIZE"
    echo "Format threshold:               ${PLEX_UNCOMPRESSED_THRESHOLD_GIB} GiB (database size)"
    if [ "$DATABASE_KB" -ge "$THRESHOLD_KB" ]; then
        echo "Recommended method: uncompressed .tar (database meets/exceeds threshold)."
        echo "This avoids gzip CPU time but needs more destination space."
    else
        echo "Recommended method: compressed .tar.gz (database is below threshold)."
    fi
    echo "The archive includes the Plex data folder above, not just the database."
    echo ""
}

# OPTION 1: Check locations and sizes.
check_locations() {
    echo "--- Plex Locations on this Mac ---"
    if pgrep -x "Plex Media Server" >/dev/null 2>&1; then
        echo "[WARNING] Plex Media Server is running; stop it before making a backup."
    else
        echo "[OK] Plex Media Server is stopped."
    fi

    if [ -d "$PLEX_APP_SUPPORT" ]; then
        TOTAL_SIZE=$(du -sh "$PLEX_APP_SUPPORT" 2>/dev/null | awk 'NR == 1 {print $1}')
        echo "[FOUND] Plex Application Data ($TOTAL_SIZE total):"
        echo "        $PLEX_APP_SUPPORT"
        if [ -d "$PLEX_APP_SUPPORT/Cache" ]; then
            CACHE_SIZE=$(du -sh "$PLEX_APP_SUPPORT/Cache" 2>/dev/null | awk 'NR == 1 {print $1}')
            echo "        -> Cache folder ($CACHE_SIZE) [excluded from backup]"
        fi
        if [ -d "$PLEX_DATABASES" ]; then
            DATABASE_SIZE=$(du -sh "$PLEX_DATABASES" 2>/dev/null | awk 'NR == 1 {print $1}')
            echo "        -> Database folder ($DATABASE_SIZE)"
        fi
    else
        echo "[MISSING] Standard folder not found at: $PLEX_APP_SUPPORT"
        if command -v mdfind >/dev/null 2>&1; then
            echo "Spotlight search results for possible custom folders:"
            mdfind -name "Plex Media Server" 2>/dev/null | grep 'Application Support' | sed 's/^/  /'
        fi
    fi

    if [ -f "$PLEX_PLIST" ]; then
        echo "[FOUND] macOS preferences plist: $PLEX_PLIST"
    else
        echo "[MISSING] Preferences file: $PLEX_PLIST"
    fi
    if [ -d "$PLEX_CACHES" ]; then
        SYS_CACHE=$(du -sh "$PLEX_CACHES" 2>/dev/null | awk 'NR == 1 {print $1}')
        echo "[INFO] macOS system cache ($SYS_CACHE), not needed on Linux: $PLEX_CACHES"
    fi
    echo ""
}

select_destination() {
    echo "--- Select Backup Destination ---"
    echo "1) Desktop ($HOME/Desktop/Plex_Backup)"
    echo "2) Enter a custom path manually"

    VOL_COUNT=2
    for vol in /Volumes/*; do
        if [ -d "$vol" ] && [ "$vol" != "/Volumes/Macintosh HD" ]; then
            VOL_COUNT=$((VOL_COUNT + 1))
            echo "$VOL_COUNT) Mounted volume: $vol/Plex_Backup"
        fi
    done

    echo ""
    printf "Choose destination [1-%d]: " "$VOL_COUNT"
    if ! read -r DEST_CHOICE; then
        SELECTED_DEST=""
        return 1
    fi

    case "$DEST_CHOICE" in
        1) SELECTED_DEST="$HOME/Desktop/Plex_Backup" ;;
        2)
            printf "Enter destination path: "
            if ! read -r CUSTOM_PATH; then SELECTED_DEST=""; return 1; fi
            case "$CUSTOM_PATH" in
                '~') CUSTOM_PATH=$HOME ;;
                '~/'*) CUSTOM_PATH="$HOME/${CUSTOM_PATH#~/}" ;;
            esac
            SELECTED_DEST=$CUSTOM_PATH
            ;;
        *)
            SELECTED_DEST=""
            VOL_INDEX=2
            for vol in /Volumes/*; do
                if [ -d "$vol" ] && [ "$vol" != "/Volumes/Macintosh HD" ]; then
                    VOL_INDEX=$((VOL_INDEX + 1))
                    if [ "$VOL_INDEX" = "$DEST_CHOICE" ]; then
                        SELECTED_DEST="$vol/Plex_Backup"
                        break
                    fi
                fi
            done
            if [ -z "$SELECTED_DEST" ]; then
                echo "[INVALID] Please choose one of the displayed destinations."
                return 1
            fi
            ;;
    esac
    [ -n "$SELECTED_DEST" ] || return 1
}

backup_plex() {
    echo "--- Backup Plex Data ---"
    check_plex_running || return 1
    get_source_path || return 1
    SOURCE_PATH=$SELECTED_SOURCE

    select_destination || { echo "[ERROR] No valid destination selected."; return 1; }
    mkdir -p "$SELECTED_DEST" || { echo "[ERROR] Could not create destination: $SELECTED_DEST"; return 1; }

    SOURCE_REAL=$(cd "$SOURCE_PATH" 2>/dev/null && pwd -P) || {
        echo "[ERROR] Cannot resolve source folder: $SOURCE_PATH"; return 1;
    }
    DEST_REAL=$(cd "$SELECTED_DEST" 2>/dev/null && pwd -P) || {
        echo "[ERROR] Cannot resolve destination folder: $SELECTED_DEST"; return 1;
    }
    case "$DEST_REAL/" in
        "$SOURCE_REAL/"*)
            echo "[ERROR] Destination is inside the Plex source folder. Choose a different location."
            return 1
            ;;
    esac

    require_command tar || return 1
    require_command du || return 1
    require_command df || return 1
    require_command plutil || return 1
    require_command shasum || return 1

    # A conservative estimate includes excluded data, to reduce the chance of a full destination.
    SOURCE_KB=$(du -sk "$SOURCE_PATH" 2>/dev/null | awk 'NR == 1 {print $1}')
    AVAILABLE_KB=$(df -Pk "$DEST_REAL" 2>/dev/null | awk 'NR == 2 {print $4}')
    if [ -z "$SOURCE_KB" ] || [ -z "$AVAILABLE_KB" ]; then
        echo "[ERROR] Could not determine source size or free destination space."
        return 1
    fi
    REQUIRED_KB=$((SOURCE_KB + SOURCE_KB / 10 + 1024))
    if [ "$AVAILABLE_KB" -lt "$REQUIRED_KB" ]; then
        echo "[ERROR] Not enough free space. Available: ${AVAILABLE_KB} KB; conservative estimate: ${REQUIRED_KB} KB."
        return 1
    fi

    DATABASE_DIR="$SOURCE_PATH/Plug-in Support/Databases"
    USE_UNCOMPRESSED=0
    if [ -d "$DATABASE_DIR" ]; then
        DATABASE_KB=$(du -sk "$DATABASE_DIR" 2>/dev/null | awk 'NR == 1 {print $1}')
        THRESHOLD_KB=$((PLEX_UNCOMPRESSED_THRESHOLD_GIB * 1024 * 1024))
        if [ -n "$DATABASE_KB" ] && [ "$DATABASE_KB" -ge "$THRESHOLD_KB" ]; then
            USE_UNCOMPRESSED=1
        fi
    fi

    if [ -f "$PLEX_PLIST" ]; then
        PLIST_TMP="$SELECTED_DEST/macos_plex_preferences.xml.part"
        PARTIAL_FILE=$PLIST_TMP
        if plutil -convert xml1 -o "$PLIST_TMP" "$PLEX_PLIST" && mv -f "$PLIST_TMP" "$SELECTED_DEST/macos_plex_preferences.xml"; then
            PARTIAL_FILE=""
            echo "[OK] Exported macOS preferences XML. It contains sensitive server identity/token data; keep it private."
        else
            echo "[ERROR] Could not export macOS preferences with plutil. Backup cancelled."
            cleanup_partial
            PARTIAL_FILE=""
            return 1
        fi
    else
        echo "[WARNING] Preferences plist was not found; continuing without its XML export."
    fi

    STAMP=$(date +%Y%m%d_%H%M%S)
    SOURCE_NAME=$(basename "$SOURCE_PATH")
    if [ "$USE_UNCOMPRESSED" -eq 1 ]; then
        ARCHIVE_FILE="$DEST_REAL/Plex_Migration_${STAMP}.tar"
        echo "[WORKING] Database is at least ${PLEX_UNCOMPRESSED_THRESHOLD_GIB} GiB; creating an uncompressed tar for faster CPU-bound backups."
        TAR_ARGS="plain"
    else
        ARCHIVE_FILE="$DEST_REAL/Plex_Migration_${STAMP}.tar.gz"
        echo "[WORKING] Database is below ${PLEX_UNCOMPRESSED_THRESHOLD_GIB} GiB; creating a compressed tar.gz archive."
        TAR_ARGS="gzip"
    fi
    if [ -e "$ARCHIVE_FILE" ] || [ -e "$ARCHIVE_FILE.sha256" ]; then
        echo "[ERROR] Backup filename already exists: $ARCHIVE_FILE"
        return 1
    fi
    PARTIAL_FILE="$ARCHIVE_FILE.part"
    echo "          Estimated source size: $(du -sh "$SOURCE_PATH" 2>/dev/null | awk 'NR == 1 {print $1}') (includes excluded folders)"
    echo "          Writing to: $ARCHIVE_FILE"
    echo "          This may take a while for large libraries; do not interrupt it."

    if [ "$TAR_ARGS" = "gzip" ]; then
        if tar -czf "$PARTIAL_FILE" \
            --exclude="$SOURCE_NAME/Cache" \
            --exclude="$SOURCE_NAME/Crash Reports" \
            --exclude="$SOURCE_NAME/Logs" \
            --exclude="$SOURCE_NAME/Codecs" \
            --exclude="$SOURCE_NAME/Transcode" \
            -C "$(dirname "$SOURCE_PATH")" "$SOURCE_NAME"; then
            :
        else
            echo "[ERROR] Archive creation failed. Check destination space and permissions."
            cleanup_partial
            PARTIAL_FILE=""
            return 1
        fi
        if ! tar -tzf "$PARTIAL_FILE" >/dev/null 2>&1; then
            echo "[ERROR] Archive verification failed."
            cleanup_partial
            PARTIAL_FILE=""
            return 1
        fi
    else
        if tar -cf "$PARTIAL_FILE" \
            --exclude="$SOURCE_NAME/Cache" \
            --exclude="$SOURCE_NAME/Crash Reports" \
            --exclude="$SOURCE_NAME/Logs" \
            --exclude="$SOURCE_NAME/Codecs" \
            --exclude="$SOURCE_NAME/Transcode" \
            -C "$(dirname "$SOURCE_PATH")" "$SOURCE_NAME"; then
            :
        else
            echo "[ERROR] Archive creation failed. Check destination space and permissions."
            cleanup_partial
            PARTIAL_FILE=""
            return 1
        fi
        if ! tar -tf "$PARTIAL_FILE" >/dev/null 2>&1; then
            echo "[ERROR] Archive verification failed."
            cleanup_partial
            PARTIAL_FILE=""
            return 1
        fi
    fi

    if ! mv "$PARTIAL_FILE" "$ARCHIVE_FILE"; then
        echo "[ERROR] Could not finalize archive: $ARCHIVE_FILE"
        cleanup_partial
        PARTIAL_FILE=""
        return 1
    fi
    PARTIAL_FILE=""

    CHECKSUM_TMP="$ARCHIVE_FILE.sha256.part"
    PARTIAL_FILE=$CHECKSUM_TMP
    if ! shasum -a 256 "$ARCHIVE_FILE" > "$CHECKSUM_TMP" || ! mv "$CHECKSUM_TMP" "$ARCHIVE_FILE.sha256"; then
        echo "[ERROR] Archive was created but checksum generation failed."
        cleanup_partial
        PARTIAL_FILE=""
        return 1
    fi
    PARTIAL_FILE=""

    FINAL_SIZE=$(du -sh "$ARCHIVE_FILE" 2>/dev/null | awk 'NR == 1 {print $1}')
    echo ""
    echo "[SUCCESS] Backup complete and archive verified ($FINAL_SIZE)."
    echo "          Archive:  $ARCHIVE_FILE"
    echo "          SHA-256:  $ARCHIVE_FILE.sha256"
    if [ -f "$SELECTED_DEST/macos_plex_preferences.xml" ]; then
        echo "          Settings: $SELECTED_DEST/macos_plex_preferences.xml"
    fi
    echo ""
}

show_linux_instructions() {
    echo "======================================================="
    echo "   Restore on Linux Lite"
    echo "======================================================="
    echo "1. Install Plex, start it once, then stop it:"
    echo "   sudo systemctl stop plexmediaserver"
    echo "2. The target directory is:"
    echo "   /var/lib/plexmediaserver/Library/Application Support/"
    echo "3. Replace the existing Plex data directory only after confirming you have a backup."
    echo "   For a .tar.gz archive:"
    echo "   sudo tar -xzf '/path/to/Plex_Migration_TIMESTAMP.tar.gz' -C '/var/lib/plexmediaserver/Library/Application Support/'"
    echo "   For an uncompressed .tar archive:"
    echo "   sudo tar -xf '/path/to/Plex_Migration_TIMESTAMP.tar' -C '/var/lib/plexmediaserver/Library/Application Support/'"
    echo "   Check the archive first with tar -tzf (gzip) or tar -tf (plain tar)."
    echo "4. Review macos_plex_preferences.xml and transfer the required identity values"
    echo "   (MachineIdentifier, ProcessedMachineIdentifier, PlexOnlineToken) into Linux Preferences.xml."
    echo "   Treat the XML file and token as secrets; do not share or publish them."
    echo "5. Fix ownership and start Plex:"
    echo "   sudo chown -R plex:plex '/var/lib/plexmediaserver/Library/Application Support/Plex Media Server'"
    echo "   sudo systemctl start plexmediaserver"
    echo "6. Update each library to use the new Linux media folder paths. This backup does not include media files."
    echo "======================================================="
    echo ""
}

while true; do
    print_header
    echo "1) Check Plex locations and sizes"
    echo "2) Check Plex backup size and recommended archive method"
    echo "3) Back up Plex (method selected automatically by database size)"
    echo "4) Show Linux Lite restore instructions"
    echo "5) Exit"
    echo ""
    printf "Select an option [1-5]: "
    if ! read -r CHOICE; then
        echo ""
        exit 0
    fi
    echo ""

    case "$CHOICE" in
        1) check_locations ;;
        2) check_database_size ;;
        3) backup_plex ;;
        4) show_linux_instructions ;;
        5) echo "Goodbye!"; exit 0 ;;
        *) echo "Invalid choice. Please enter 1, 2, 3, 4, or 5."; echo "" ;;
    esac
done
