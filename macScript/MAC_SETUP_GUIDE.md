# Mac Setup Guide - Incremental Backup Script

## Differences from Linux Version

The Mac version uses BSD commands instead of GNU commands:
- `stat -f%z` instead of `stat -c%s` (file size)
- `stat -f%m` instead of `stat -c%Y` (modification time)
- `awk` for calculations instead of `bc`

Everything else works the same way!

## Setup for Mac

### Step 1: Download the Script

Save `incremental_backup_mac.sh` to your Mac, for example:
```
/Users/yourusername/Documents/incremental_backup_mac.sh
```

### Step 2: Edit Configuration

Open the script in a text editor (TextEdit, nano, or VS Code):

```bash
nano ~/Documents/incremental_backup_mac.sh
```

**Change these lines at the top:**

```bash
SOURCE_DIR="/Volumes/YourDrive/Media"  # Your media location
BACKUP_DB="$HOME/backup_tracking.db"   # Database file location
LOG_DIR="$HOME/backup_logs"            # Where to store logs
```

**Example configurations:**

**If media is on an external drive:**
```bash
SOURCE_DIR="/Volumes/MyMediaDrive/Movies"
BACKUP_DB="/Users/stepdad/backup_tracking.db"
LOG_DIR="/Users/stepdad/backup_logs"
```

**If media is on internal drive:**
```bash
SOURCE_DIR="/Users/stepdad/Media"
BACKUP_DB="/Users/stepdad/backup_tracking.db"
LOG_DIR="/Users/stepdad/backup_logs"
```

### Step 3: Make it Executable

Open Terminal and run:

```bash
chmod +x ~/Documents/incremental_backup_mac.sh
```

### Step 4: Run the Script

```bash
cd ~/Documents
./incremental_backup_mac.sh
```

## Finding Drive Mount Points on Mac

Mac automatically mounts external drives under `/Volumes/`

To see mounted drives:

**Option 1: Finder**
- Open Finder
- Look in the sidebar under "Locations"
- The drive name shown is what you use

**Option 2: Terminal**
```bash
ls /Volumes/
```

**Example output:**
```
Macintosh HD
Backup_Drive_1
MyPassport
```

So you'd use:
- `/Volumes/Backup_Drive_1`
- `/Volumes/MyPassport`

## Complete Workflow Example for Mac

### First Time Setup

1. **Open Terminal** (Applications → Utilities → Terminal)

2. **Navigate to script location:**
   ```bash
   cd ~/Documents
   ```

3. **Run the script:**
   ```bash
   ./incremental_backup_mac.sh
   ```

4. **Initialize database:**
   ```
   Select option: 1
   ```

5. **Plug in your existing backup drive**
   - It will appear in Finder
   - Note the name (e.g., "OldBackup")

6. **Scan the existing backup:**
   ```
   Select option: 2
   Enter backup drive mount point: /Volumes/OldBackup
   Enter a label for this drive: Original_Backup_Jan2024
   ```
   
   Wait for it to finish scanning (could take 15-30 minutes)

7. **Check what needs backing up:**
   ```
   Select option: 5
   ```

8. **Plug in a new backup drive** (e.g., "NewBackup")

9. **Run the backup:**
   ```
   Select option: 3
   Enter destination mount point: /Volumes/NewBackup
   Enter a label for this drive: Backup_Feb2024
   ```

### Regular Backups (After Initial Setup)

1. **Plug in backup drive**
2. **Run script:**
   ```bash
   cd ~/Documents
   ./incremental_backup_mac.sh
   ```
3. **Choose option 3**
4. **Enter drive location** (e.g., `/Volumes/BackupDrive`)
5. **Give it a label**
6. **Wait for completion**

## Tips for Mac Users

### Creating a Shortcut

Create an alias to run the script from anywhere:

```bash
# Add to your ~/.zshrc or ~/.bash_profile
echo 'alias backup="~/Documents/incremental_backup_mac.sh"' >> ~/.zshrc

# Reload
source ~/.zshrc

# Now you can just type:
backup
```

### Running from Finder

You can double-click the script to run it, but you need to:

1. Right-click the script → Get Info
2. Change "Open with" to Terminal
3. Double-click will now open it in Terminal

### Notifications When Complete

Add this to the end of the `incremental_backup` function (optional):

```bash
# At the very end of the incremental_backup function, add:
osascript -e 'display notification "Backup completed!" with title "Incremental Backup"'
```

### Scheduling Automatic Backups

**Using launchd (if drive is always connected):**

Create a plist file at `~/Library/LaunchAgents/com.backup.incremental.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.backup.incremental</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Users/stepdad/Documents/incremental_backup_mac.sh</string>
    </array>
    <key>StartCalendarInterval</key>
    <dict>
        <key>Hour</key>
        <integer>2</integer>
        <key>Minute</key>
        <integer>0</integer>
    </dict>
</dict>
</plist>
```

Note: This requires modifying the script to run non-interactively.

## Troubleshooting Mac-Specific Issues

### "Permission Denied" Error

Mac has strict security. You may need to:

1. **System Preferences → Security & Privacy → Full Disk Access**
2. Add Terminal to the list
3. Or run with sudo: `sudo ./incremental_backup_mac.sh`

### "Developer Cannot Be Verified"

If you downloaded the script from the internet:

1. Right-click the script
2. Choose "Open"
3. Click "Open" in the dialog

Or remove quarantine:
```bash
xattr -d com.apple.quarantine ~/Documents/incremental_backup_mac.sh
```

### External Drive Not Showing

If a drive doesn't appear in `/Volumes/`:

1. Check Disk Utility (Applications → Utilities → Disk Utility)
2. Make sure it's mounted
3. Click "Mount" if needed

### Script Says "Directory Not Found"

Make sure you're using the exact path shown in Finder:

```bash
# Check exact path
ls /Volumes/

# Use tab completion in Terminal
# Type: /Volumes/ then press TAB to see options
```

## Viewing Logs

All operations are logged to `~/backup_logs/`

To view the latest log:

```bash
ls -t ~/backup_logs/ | head -1  # Show newest log filename
tail -f ~/backup_logs/backup_*.log  # Follow the latest log
```

## Database Location

Your database is stored at:
```
/Users/yourusername/backup_tracking.db
```

**IMPORTANT:** Back this up regularly! You can:

```bash
# Backup the database
cp ~/backup_tracking.db ~/backup_tracking.db.backup

# Or to iCloud
cp ~/backup_tracking.db ~/Library/Mobile\ Documents/com~apple~CloudDocs/backup_tracking.db
```

## Differences from TerraMAster Version

1. **Mount points:**
   - TerraMAster: `/mnt/usb1`, `/mnt/usb2`
   - Mac: `/Volumes/DriveName`

2. **Database location:**
   - TerraMAster: Usually on internal drive `/Volume1/`
   - Mac: In your home directory `~/`

3. **Performance:**
   - Mac might be slower for very large libraries
   - Consider running overnight for 1000+ files

4. **File systems:**
   - Mac can read NTFS drives but might be slow
   - ExFAT or HFS+ recommended for backup drives

## Quick Reference Card

```
COMMON COMMANDS:

Run script:          ./incremental_backup_mac.sh
Make executable:     chmod +x incremental_backup_mac.sh
List drives:         ls /Volumes/
View database:       cat ~/backup_tracking.db
Count backups:       wc -l ~/backup_tracking.db
Search database:     grep "moviename" ~/backup_tracking.db
View latest log:     tail ~/backup_logs/backup_*.log

TYPICAL WORKFLOW:

1. Plug in drive
2. Run script
3. Option 3 (Backup)
4. Enter: /Volumes/DriveName
5. Enter: Backup_Feb2024
6. Wait for completion
7. Eject drive
```

## Need Help?

The script works exactly the same as the Linux version, just with different paths. Refer to the main README.md and DETAILED_WALKTHROUGH.md for complete information on how the backup process works.
