#!/bin/bash

################################################################################
# Incremental Backup Script with Persistent Tracking - MAC VERSION
# Compatible with macOS (BSD utilities)
################################################################################

# Configuration
SOURCE_DIR="/Volumes/YourDrive/Media"  # CHANGE THIS to your media directory
BACKUP_DB="$HOME/backup_tracking.db"  # CHANGE THIS to where you want the database
LOG_DIR="$HOME/backup_logs"  # CHANGE THIS to where you want logs

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Create log directory if it doesn't exist
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/backup_$(date +%Y%m%d_%H%M%S).log"

################################################################################
# Functions
################################################################################

log() {
    echo -e "${BLUE}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

log_success() {
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} ✓ $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} ✗ $1" | tee -a "$LOG_FILE"
}

log_warning() {
    echo -e "${YELLOW}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} ⚠ $1" | tee -a "$LOG_FILE"
}

# Initialize the tracking database
init_database() {
    log "Initializing backup tracking database..."
    
    if [ ! -f "$BACKUP_DB" ]; then
        touch "$BACKUP_DB"
        log_success "Created new database at $BACKUP_DB"
    else
        log_success "Using existing database at $BACKUP_DB"
    fi
}

# Get relative path from source directory
get_relative_path() {
    local file="$1"
    echo "${file#$SOURCE_DIR/}"
}

# Check if file is already backed up
is_backed_up() {
    local rel_path="$1"
    local file_size="$2"
    local file_mtime="$3"
    
    # Format: relative_path|size|mtime|backup_date|drive_label
    grep -q "^${rel_path}|${file_size}|${file_mtime}|" "$BACKUP_DB"
    return $?
}

# Add file to backup database
add_to_database() {
    local rel_path="$1"
    local file_size="$2"
    local file_mtime="$3"
    local drive_label="$4"
    
    echo "${rel_path}|${file_size}|${file_mtime}|$(date +%Y-%m-%d)|${drive_label}" >> "$BACKUP_DB"
}

# Scan existing backup drive to populate database (initial setup)
scan_backup_drive() {
    local backup_dir="$1"
    local drive_label="$2"
    
    log "Scanning backup drive: $drive_label at $backup_dir"
    
    local count=0
    while IFS= read -r -d '' file; do
        if [ -f "$file" ]; then
            local rel_path=$(get_relative_path "${file#$backup_dir/}")
            # MAC: Use -f for size and -m for mtime
            local file_size=$(stat -f%z "$file" 2>/dev/null)
            local file_mtime=$(stat -f%m "$file" 2>/dev/null)
            
            # Check if already in database
            if ! is_backed_up "$rel_path" "$file_size" "$file_mtime"; then
                add_to_database "$rel_path" "$file_size" "$file_mtime" "$drive_label"
                ((count++))
            fi
        fi
    done < <(find "$backup_dir" -type f -print0)
    
    log_success "Added $count files from $drive_label to database"
}

# Perform incremental backup
incremental_backup() {
    local dest_dir="$1"
    local drive_label="$2"
    
    log "Starting incremental backup to: $drive_label"
    log "Destination: $dest_dir"
    
    local total_files=0
    local copied_files=0
    local skipped_files=0
    local failed_files=0
    local total_size=0
    
    # Count total files first
    log "Scanning source directory..."
    total_files=$(find "$SOURCE_DIR" -type f | wc -l | tr -d ' ')
    log "Found $total_files files in source directory"
    
    local current=0
    
    while IFS= read -r -d '' file; do
        ((current++))
        
        if [ -f "$file" ]; then
            local rel_path=$(get_relative_path "$file")
            # MAC: Use -f for size and -m for mtime
            local file_size=$(stat -f%z "$file" 2>/dev/null)
            local file_mtime=$(stat -f%m "$file" 2>/dev/null)
            
            # Progress indicator
            if [ $((current % 100)) -eq 0 ]; then
                log "Progress: $current/$total_files files processed..."
            fi
            
            # Check if file is already backed up
            if is_backed_up "$rel_path" "$file_size" "$file_mtime"; then
                ((skipped_files++))
            else
                # File needs to be backed up
                local dest_file="$dest_dir/$rel_path"
                local dest_dir_path=$(dirname "$dest_file")
                
                # Create destination directory if needed
                mkdir -p "$dest_dir_path"
                
                # Copy file
                if cp -p "$file" "$dest_file" 2>/dev/null; then
                    # Verify the copy succeeded by checking file size
                    local dest_size=$(stat -f%z "$dest_file" 2>/dev/null)
                    
                    if [ "$dest_size" = "$file_size" ]; then
                        # Copy successful and complete
                        add_to_database "$rel_path" "$file_size" "$file_mtime" "$drive_label"
                        ((copied_files++))
                        total_size=$((total_size + file_size))
                        log_success "Copied: $rel_path"
                    else
                        # Partial copy - delete the incomplete file
                        rm -f "$dest_file"
                        ((failed_files++))
                        log_error "Partial copy detected and removed: $rel_path"
                    fi
                else
                    # Copy failed - clean up any partial file
                    if [ -f "$dest_file" ]; then
                        rm -f "$dest_file"
                        log_warning "Removed partial file: $rel_path"
                    fi
                    ((failed_files++))
                    log_error "Failed to copy: $rel_path"
                fi
            fi
        fi
    done < <(find "$SOURCE_DIR" -type f -print0)
    
    # Summary
    echo ""
    log "========================================"
    log "Backup Summary"
    log "========================================"
    log_success "Total files processed: $total_files"
    log_success "Files copied: $copied_files"
    log "Files skipped (already backed up): $skipped_files"
    if [ $failed_files -gt 0 ]; then
        log_error "Files failed: $failed_files"
    fi
    
    # Convert total size to human readable
    local size_gb=$(awk "BEGIN {printf \"%.2f\", $total_size / 1024 / 1024 / 1024}")
    log_success "Total data copied: ${size_gb} GB"
    log "========================================"
}

# Show database statistics
show_stats() {
    if [ ! -f "$BACKUP_DB" ]; then
        log_error "Database not found. Run initialization first."
        return 1
    fi
    
    local total_entries=$(wc -l < "$BACKUP_DB" | tr -d ' ')
    local total_size=0
    
    while IFS='|' read -r path size mtime date drive; do
        total_size=$((total_size + size))
    done < "$BACKUP_DB"
    
    local size_gb=$(awk "BEGIN {printf \"%.2f\", $total_size / 1024 / 1024 / 1024}")
    
    echo ""
    log "========================================"
    log "Backup Database Statistics"
    log "========================================"
    log "Total backed up files: $total_entries"
    log "Total backed up data: ${size_gb} GB"
    log "Database location: $BACKUP_DB"
    
    # Show breakdown by drive
    echo ""
    log "Breakdown by drive:"
    awk -F'|' '{print $5}' "$BACKUP_DB" | sort | uniq -c | while read count drive; do
        log "  $drive: $count files"
    done
    log "========================================"
}

# List files not yet backed up
list_unbackedup() {
    log "Scanning for files not yet backed up..."
    
    local count=0
    local total_size=0
    
    while IFS= read -r -d '' file; do
        if [ -f "$file" ]; then
            local rel_path=$(get_relative_path "$file")
            # MAC: Use -f for size and -m for mtime
            local file_size=$(stat -f%z "$file" 2>/dev/null)
            local file_mtime=$(stat -f%m "$file" 2>/dev/null)
            
            if ! is_backed_up "$rel_path" "$file_size" "$file_mtime"; then
                # Convert size to human readable on Mac
                local size_human=$(awk "BEGIN {printf \"%.2f GB\", $file_size / 1024 / 1024 / 1024}")
                echo "$rel_path ($size_human)"
                ((count++))
                total_size=$((total_size + file_size))
            fi
        fi
    done < <(find "$SOURCE_DIR" -type f -print0)
    
    local size_gb=$(awk "BEGIN {printf \"%.2f\", $total_size / 1024 / 1024 / 1024}")
    
    echo ""
    log "========================================"
    log_warning "Files not yet backed up: $count"
    log_warning "Total size: ${size_gb} GB"
    log "========================================"
}

################################################################################
# Main Menu
################################################################################

show_menu() {
    echo ""
    echo "========================================"
    echo "  Incremental Backup Manager (Mac)"
    echo "========================================"
    echo "1) Initialize/Check Database"
    echo "2) Scan Existing Backup Drive (add to database)"
    echo "3) Perform Incremental Backup"
    echo "4) Show Backup Statistics"
    echo "5) List Files Not Yet Backed Up"
    echo "6) Exit"
    echo "========================================"
    echo -n "Select option: "
}

main() {
    log "Incremental Backup Manager Started (Mac Version)"
    log "Source Directory: $SOURCE_DIR"
    log "Database: $BACKUP_DB"
    
    while true; do
        show_menu
        read choice
        
        case $choice in
            1)
                init_database
                ;;
            2)
                echo -n "Enter backup drive mount point (e.g., /Volumes/Backup1): "
                read backup_mount
                echo -n "Enter a label for this drive (e.g., Backup_Drive_1): "
                read drive_label
                
                if [ -d "$backup_mount" ]; then
                    scan_backup_drive "$backup_mount" "$drive_label"
                else
                    log_error "Directory not found: $backup_mount"
                fi
                ;;
            3)
                echo -n "Enter destination mount point (e.g., /Volumes/Backup2): "
                read dest_mount
                echo -n "Enter a label for this drive (e.g., Backup_Drive_2): "
                read drive_label
                
                if [ -d "$dest_mount" ]; then
                    incremental_backup "$dest_mount" "$drive_label"
                else
                    log_error "Directory not found: $dest_mount"
                fi
                ;;
            4)
                show_stats
                ;;
            5)
                list_unbackedup
                ;;
            6)
                log "Exiting. Goodbye!"
                exit 0
                ;;
            *)
                log_error "Invalid option"
                ;;
        esac
    done
}

# Run main function
main
