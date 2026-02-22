# Brainiac

# Description

This project is designed for backing up media files efficiently.

## Overview

This script solves the problem of backing up large media libraries to multiple smaller external drives without needing all previous drives connected. It maintains a persistent database that tracks what has been backed up, allowing you to rotate through multiple drives intelligently.

## How It Works

1. **Database Tracking**: Maintains a text file database that records:
   - File path (relative to source)
   - File size
   - Last modified time
   - Backup date
   - Which drive it was backed up to

2. **Smart Incremental Backups**: Only copies files that:
   - Haven't been backed up before, OR
   - Have changed since last backup (different size or modification time)

3. **Multi-Drive Support**: You can backup to Drive A, then Drive B, then Drive C, etc., without needing previous drives plugged in.

## Initial Setup

### 1. Edit Configuration

Open the script and modify these lines at the top:

```bash
SOURCE_DIR="/path/to/your/media"  # Your media directory (e.g., /volume1/media)
BACKUP_DB="/path/to/backup_tracking.db"  # Database file (e.g., /volume1/backup_tracking.db)
LOG_DIR="/path/to/backup_logs"  # Log directory (e.g., /volume1/backup_logs)
```

### 2. Make Script Executable

```bash
chmod +x incremental_backup.sh
```

### 3. Initial Database Population (IMPORTANT - First Time Only)

If you already have backup drives and want to populate the database with this data to avoid backing them all up again, you need to scan it first:

```bash
# Mount your existing backup drive
# You may have to google the appropriate command to determine your drives mount point depending on your OS

# Run the script
./incremental_backup.sh

# Choose option 1: Initialize Database
# Then choose option 2: Scan Existing Backup Drive
# Enter the mount point (e.g., /mnt/usb1)
# Give it a name (e.g., "Backup_Drive_1_Original_2TB")
```

This will scan your existing backup and add all files to the database so they won't be copied again.

## Usage Workflow

### Regular Backup Process

1. **Plug in your external drive**

2. **Run the script:**
   ```bash
   ./incremental_backup.sh
   ```

3. **Choose option 3: Perform Incremental Backup**

4. **Enter the mount point** where your external drive is mounted (e.g., `/mnt/usb1`)

5. **Give the drive a label** (e.g., `Backup_Drive_2_New_2TB`)

6. **Wait for backup to complete**

The script will:
- Only copy files NOT in the database
- Update the database as it copies each file
- Show progress and summary statistics
- Log everything to a dated log file

### When Drive Gets Full

When a drive fills up:

1. Unplug the full drive
2. Plug in a new empty drive
3. Run the script again (option 3)
4. It will automatically only copy files not already backed up to previous drives

### Checking What's Not Backed Up

Before starting a backup, you can see what needs backing up:

```bash
./incremental_backup.sh
# Choose option 5: List Files Not Yet Backed Up
```

This shows you how much data is waiting to be backed up.

### Viewing Statistics

```bash
./incremental_backup.sh
# Choose option 4: Show Backup Statistics
```

Shows:
- Total files backed up
- Total data backed up
- Breakdown by drive

## Database Format

The database is a simple pipe-delimited text file:

```
relative/path/to/file.mkv|4294967296|1704067200|2024-01-15|Backup_Drive_1
another/movie.mp4|2147483648|1704153600|2024-01-16|Backup_Drive_2
```

Fields:
1. Relative file path
2. File size in bytes
3. Last modified timestamp
4. Date backed up
5. Drive label

## Important Notes

### File Change Detection

The script considers a file "new" or "changed" if:
- The file path doesn't exist in database, OR
- File size is different, OR
- Modification time is different

This means if you modify a file, it will be backed up again to the next drive.

### Database Backup

**IMPORTANT**: Back up your `backup_tracking.db` file! If you lose it, you'll lose track of what's been backed up. Consider:

```bash
# Backup the database periodically
cp /mnt/md0/backup_tracking.db /mnt/md0/backup_tracking.db.backup
```

Or include it in your backup rotations.

### Performance

For large libraries:
- Backups show progress every 100 files
- All operations are logged for troubleshooting

## Troubleshooting

### "Permission Denied" Errors

Run with sudo if needed:
```bash
sudo ./incremental_backup.sh
```

Or fix permissions on your media directory.

### Script Doesn't Find Files

Check that SOURCE_DIR is correct and accessible:
```bash
ls -la /mnt/md0/media  # Replace with your path
```

### Database Gets Corrupted

If the database file gets corrupted, you can:
1. Back it up: `cp backup_tracking.db backup_tracking.db.broken`
2. Try to fix it, or
3. Start fresh (but you'll need to rescan all drives)

### Find Mount Point of USB Drive

```bash
# Show all mounted drives
df -h

# Or
mount | grep usb

# Or
lsblk
```

## Advanced Usage

### Manual Database Editing

The database is plain text, so you can edit it manually if needed:

```bash
nano /mnt/md0/backup_tracking.db
```

### Searching Database

Find which drive has a specific file:

```bash
grep "movie_name.mkv" /mnt/md0/backup_tracking.db
```

Find all files on a specific drive:

```bash
grep "Backup_Drive_1" /mnt/md0/backup_tracking.db
```

## Example First-Time Setup Session

```bash
$ ./incremental_backup.sh

========================================
  Incremental Backup Manager
========================================
1) Initialize/Check Database
2) Scan Existing Backup Drive (add to database)
3) Perform Incremental Backup
4) Show Backup Statistics
5) List Files Not Yet Backed Up
6) Exit
========================================
Select option: 1

[2024-02-03 10:30:15] Initializing backup tracking database...
[2024-02-03 10:30:15] ✓ Created new database at /mnt/md0/backup_tracking.db

Select option: 2
Enter backup drive mount point (e.g., /mnt/backup1): /mnt/usb1
Enter a label for this drive (e.g., Backup_Drive_1): Original_2TB_Backup

[2024-02-03 10:30:30] Scanning backup drive: Original_2TB_Backup at /mnt/usb1
[2024-02-03 10:45:22] ✓ Added 3847 files from Original_2TB_Backup to database

Select option: 4

========================================
Backup Database Statistics
========================================
Total backed up files: 3847
Total backed up data: 1847.23 GB
Database location: /mnt/md0/backup_tracking.db

Breakdown by drive:
  Original_2TB_Backup: 3847 files
========================================

Select option: 5

[2024-02-03 10:46:01] Scanning for files not yet backed up...

[... list of files ...]

========================================
⚠ Files not yet backed up: 423
⚠ Total size: 198.47 GB
========================================

Select option: 3
Enter destination mount point (e.g., /mnt/backup2): /mnt/usb2
Enter a label for this drive (e.g., Backup_Drive_2): New_2TB_Drive_Feb2024

[2024-02-03 10:47:15] Starting incremental backup to: New_2TB_Drive_Feb2024
[... progress updates ...]

========================================
Backup Summary
========================================
✓ Total files processed: 4270
✓ Files copied: 423
Files skipped (already backed up): 3847
✓ Total data copied: 198.47 GB
========================================
```

# Contributing

If you would like to contribute, please fork the repository and submit a pull request.

# License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

# Questions or Concerns

If you have any questions or concerns, please open an issue in the repository.