# Detailed Walkthrough - Incremental Backup Script

## Understanding the Database "Memory"

Before we dive into each option, let's understand what the database is and how it works.

### What is the Database?

The database is a simple **text file** (not a SQL database) that contains one line for each file that has been backed up. Each line looks like this:

```
Movies/Die Hard (1988)/Die.Hard.1988.mkv|4294967296|1704067200|2024-01-15|Backup_Drive_1
```

Breaking this down:
- `Movies/Die Hard (1988)/Die.Hard.1988.mkv` - Path to the file (relative to your source directory)
- `4294967296` - File size in bytes (4GB in this example)
- `1704067200` - Last modified time (Unix timestamp)
- `2024-01-15` - Date it was backed up
- `Backup_Drive_1` - Which external drive it was copied to

### How the "Memory" Works

When you run a backup:
1. Script looks at each file in your media directory
2. Checks if that exact file (same path, size, and modified date) exists in the database
3. If YES → Skip it (already backed up)
4. If NO → Copy it to the external drive AND add a line to the database

This means the database is your "memory" of everything that's been backed up, regardless of which drive it went to.

---

## Menu Option 1: Initialize/Check Database

### What It Does

Creates the database file if it doesn't exist, or confirms it exists if you've already created it.

### When to Use It

- **First time ever**: Run this before anything else to create the empty database file
- **Checking**: Run it anytime to verify the database file exists and is accessible

### What Happens

```bash
Select option: 1

[2024-02-03 10:30:15] Initializing backup tracking database...
[2024-02-03 10:30:15] ✓ Created new database at /mnt/md0/backup_tracking.db
```

Behind the scenes:
```bash
if [ ! -f "$BACKUP_DB" ]; then
    touch "$BACKUP_DB"  # Creates an empty file
    log_success "Created new database"
else
    log_success "Using existing database"
fi
```

At this point, you have an empty text file sitting at the path you configured. It has zero lines in it because nothing has been backed up yet.

---

## Menu Option 2: Scan Existing Backup Drive

### What It Does

This is the **critical first step**. It reads all files on an existing backup drive and adds them to the database WITHOUT copying anything.

### When to Use It

- Any time you have an external drive with backups that aren't tracked in the database yet
- If you manually copied files and want to add them to the tracking

### Detailed Step-by-Step Process

Let's say you plug in your existing 2TB backup drive and it mounts to `/mnt/usb1`:

```bash
Select option: 2
Enter backup drive mount point: /mnt/usb1
Enter a label for this drive: Original_2TB_Backup_Dec2024
```

**What happens behind the scenes:**

1. **Script starts scanning** `/mnt/usb1` using the `find` command
   ```bash
   find /mnt/usb1 -type f -print0
   ```
   This finds every single file on the drive.

2. **For each file found**, the script:
   
   a. Gets the relative path (removes the `/mnt/usb1/` part)
   ```
   Full path: /mnt/usb1/Movies/Action/Die Hard.mkv
   Relative:  Movies/Die Hard (1988)/Die.Hard.1988.mkv
   ```
   
   b. Gets the file size (in bytes)
   ```bash
   stat -c%s "/mnt/usb1/Movies/Die Hard (1988)/Die.Hard.1988.mkv"
   # Returns: 4294967296
   ```
   
   c. Gets the last modified time (Unix timestamp)
   ```bash
   stat -c%Y "/mnt/usb1/Movies/Movies/Die Hard (1988)/Die.Hard.1988.mkv"
   # Returns: 1704067200
   ```
   
   d. Checks if this exact file is already in the database
   ```bash
   grep -q "^Movies/Die Hard (1988)/Die.Hard.1988.mkv|4294967296|1704067200|" backup_tracking.db
   ```
   
   e. If NOT in database, adds a line:
   ```bash
   echo "Movies/Die Hard (1988)/Die.Hard.1988.mkv|4294967296|1704067200|2024-02-03|Original_2TB_Backup_Dec2024" >> backup_tracking.db
   ```

3. **Progress**: Every file processed increments a counter

4. **Final output**:
   ```
   [2024-02-03 10:45:22] ✓ Added 3847 files from Original_2TB_Backup_Dec2024 to database
   ```

**What you end up with:**

Your database file now has 3,847 lines in it - one for each file that was on your 2TB backup drive. These files are now "remembered" and won't be copied again in future backups.

### Example Database After Scanning

After scanning your 2TB drive, `backup_tracking.db` might look like:

```
Movies/Die Hard (1988)/Die.Hard.1988.mkv|4294967296|1704067200|2024-02-03|Original_2TB_Backup_Dec2024
Movies/Mad Max/Mad.Max.mkv|3221225472|1704153600|2024-02-03|Original_2TB_Backup_Dec2024
TV Shows/Breaking Bad/S01E01.mkv|2147483648|1703980800|2024-02-03|Original_2TB_Backup_Dec2024
... 3,844 more lines ...
```

---

## Menu Option 3: Perform Incremental Backup

### What It Does

This is where the **actual backup happens**. It copies files from your source media directory to an external drive, but ONLY copies files that aren't already in the database.

### When to Use It

- After you've scanned your existing backup (Option 2)
- Any time you want to backup new media to a new or existing external drive
- When a drive gets full and you need to start using a new one

### Detailed Step-by-Step Process

Let's say you've added new movies since your last backup and you're plugging in a fresh 2TB drive:

```bash
Select option: 3
Enter destination mount point: /mnt/usb2
Enter a label for this drive: New_2TB_Drive_Feb2024
```

**What happens behind the scenes:**

#### Phase 1: Counting Files

```
[2024-02-03 11:00:00] Starting incremental backup to: New_2TB_Drive_Feb2024
[2024-02-03 11:00:00] Destination: /mnt/usb2
[2024-02-03 11:00:00] Scanning source directory...
```

The script counts all files in your source:
```bash
find /mnt/md0/media -type f | wc -l
# Returns: 4270
```

This helps show progress later.

#### Phase 2: Processing Each File

The script now goes through EVERY file in your source media directory:

```bash
find /mnt/md0/media -type f -print0
```

**For each file** (let's use an example):

**File:** `/mnt/md0/media/Movies/Barbie/Barbie.(2023).mkv`

**Step 1: Get file information**
```bash
rel_path="Movies/Barbie/Barbie.(2023).mkv"
file_size=5368709120  # 5GB
file_mtime=1706918400  # Feb 2, 2024
```

**Step 2: Check if already backed up**

The script searches the database:
```bash
grep -q "^Movies/Barbie/Barbie.(2023).mkv|5368709120|1706918400|" backup_tracking.db
```

This looks for an EXACT match:
- Same path
- Same size
- Same modification time

**Scenario A: File IS in database (already backed up)**

```
grep returns: 0 (found)
→ Skip this file
→ Increment skipped_files counter
→ Move to next file
```

**Scenario B: File is NOT in database (needs backup)**

```
grep returns: 1 (not found)
→ This file needs to be copied!
```

**Step 3: Copy the file** (for Scenario B)

a. Figure out destination path:
```bash
dest_file="/mnt/usb2/Movies/Barbie/Barbie.(2023).mkv"
dest_dir="/mnt/usb2/Movies/New"
```

b. Create directory structure if needed:
```bash
mkdir -p "/mnt/usb2/Movies/New"
```

c. Copy the file (preserving timestamps):
```bash
cp -p "/mnt/md0/media/Movies/Barbie/Barbie.(2023).mkv" "/mnt/usb2/Movies/Barbie/Barbie.(2023).mkv"
```

The `-p` flag preserves:
- Modification time
- Access time
- Permissions

d. If copy succeeds, add to database:
```bash
echo "Movies/Barbie/Barbie.(2023).mkv|5368709120|1706918400|2024-02-03|New_2TB_Drive_Feb2024" >> backup_tracking.db
```

e. Show progress:
```
[2024-02-03 11:03:45] ✓ Copied: Movies/Barbie/Barbie.(2023).mkv
```

f. Update counters:
```bash
copied_files++
total_size += 5368709120
```

**Step 4: Progress updates**

Every 100 files, you see:
```
[2024-02-03 11:05:00] Progress: 1200/4270 files processed...
```

This continues for ALL 4,270 files in your media directory.

#### Phase 3: Summary

After all files are processed:

```
========================================
Backup Summary
========================================
✓ Total files processed: 4270
✓ Files copied: 423
Files skipped (already backed up): 3847
✓ Total data copied: 198.47 GB
========================================
```

Breaking this down:
- **4270 total files**: Everything in your source media directory
- **423 copied**: New files added since your last backup
- **3847 skipped**: Files that were on your original 2TB backup (in database)
- **198.47 GB**: Only this much data was actually copied

### Visual Example

**Before backup:**

Database has 3,847 entries (from your original 2TB drive scan)

Your source has 4,270 files total:
- 3,847 old files (already in database)
- 423 new files (not in database)

**During backup:**

Files 1-3847: Check database → Found → Skip ⏭️
Files 3848-4270: Check database → Not found → Copy ✓

**After backup:**

Database now has 4,270 entries (original 3,847 + newly copied 423)

Your new 2TB drive has 423 files (just the new stuff)

---

## Menu Option 4: Show Backup Statistics

### What It Does

Reads through the database and gives you a summary of what's been backed up.

### When to Use It

- After scanning or backing up to see results
- Any time you want to check total backed up data
- To see which drives have what

### What Happens

```bash
Select option: 4
```

The script:

1. **Counts total entries** in the database:
   ```bash
   wc -l < backup_tracking.db
   # Returns: 4270
   ```

2. **Calculates total size** by reading each line:
   ```bash
   while IFS='|' read -r path size mtime date drive; do
       total_size=$((total_size + size))
   done < backup_tracking.db
   ```
   
   This goes through each line like:
   ```
   Movies/Die Hard (1988)/Die.Hard.1988.mkv|4294967296|1704067200|2024-01-15|Backup_Drive_1
   ```
   
   Extracts the size (4294967296), adds it to running total.

3. **Converts to GB**:
   ```bash
   size_gb=$(echo "scale=2; 2046747852800 / 1024 / 1024 / 1024" | bc)
   # Returns: 1906.15
   ```

4. **Groups by drive**:
   ```bash
   awk -F'|' '{print $5}' backup_tracking.db | sort | uniq -c
   ```
   
   This:
   - Extracts the 5th field (drive label) from each line
   - Sorts them
   - Counts duplicates
   
   Output:
   ```
   3847 Original_2TB_Backup_Dec2024
   423 New_2TB_Drive_Feb2024
   ```

**Final output:**

```
========================================
Backup Database Statistics
========================================
Total backed up files: 4270
Total backed up data: 1906.15 GB
Database location: /mnt/md0/backup_tracking.db

Breakdown by drive:
  Original_2TB_Backup_Dec2024: 3847 files
  New_2TB_Drive_Feb2024: 423 files
========================================
```

This tells you:
- How many files have been backed up ever
- How much data is protected
- Which drives have what

---

## Menu Option 5: List Files Not Yet Backed Up

### What It Does

Shows you exactly which files in your source directory have NOT been backed up yet.

### When to Use It

- Before doing a backup to see how much data is waiting
- To verify specific files are or aren't backed up
- To estimate if a new drive will be big enough

### Detailed Process

```bash
Select option: 5
```

**Step-by-step:**

1. **Scan source directory**:
   ```bash
   find /mnt/md0/media -type f -print0
   ```

2. **For each file found**, check if it's in the database:

   Example file: `/mnt/md0/media/Movies/Oppenheimer (2023)/Oppenheimer.2023.mkv`
   
   a. Get file info:
   ```bash
   rel_path="Movies/Oppenheimer (2023)/Oppenheimer.2023.mkv"
   file_size=7516192768  # 7GB
   file_mtime=1706918400
   ```
   
   b. Search database:
   ```bash
   grep -q "^Movies/Oppenheimer (2023)/Oppenheimer.2023.mkv|7516192768|1706918400|" backup_tracking.db
   ```
   
   c. If NOT found:
   ```bash
   echo "Movies/Oppenheimer (2023)/Oppenheimer.2023.mkv (7.0 GB)"
   count++
   total_size += 7516192768
   ```

3. **Output each unbacked-up file**:
   ```
   Movies/Oppenheimer (2023)/Oppenheimer.2023.mkv (7.0 GB)
   Movies/Barbie/Barbie.(2023).mkv (5.0 GB)
   Movies/Spiderman/Spider-Man.(2023).mkv (6.2 GB)
   ... etc ...
   ```

4. **Final summary**:
   ```
   ========================================
   ⚠ Files not yet backed up: 87
   ⚠ Total size: 312.45 GB
   ========================================
   ```

This helps you:
- Know if you have enough space on your next drive
- See exactly what's waiting to be backed up
- Verify specific files are protected

---

## Key Concepts Summary

### 1. The Database is Your Memory

- Simple text file
- One line per backed-up file
- Never needs the actual drives connected to remember what's on them

### 2. Incremental = Only New/Changed

- Script checks EVERY file every time
- Only copies if not in database OR if file changed
- Very efficient for large libraries

### 3. Drive Labels are Important

- Help you identify physical drives later
- Stored in database for each file
- Use descriptive names like "Backup_1_Dec2024"

### 4. The Database Must Be Protected

- If you lose it, you lose the "memory"
- Back it up regularly
- It's small (usually just a few MB)

### 5. Workflow is Always the Same

1. Check what needs backing up (Option 5)
2. Plug in drive
3. Run backup (Option 3)
4. Repeat with new drives as needed

---

## Understanding File Matching

### What Makes Files "The Same"?

A file is considered "already backed up" if ALL three match:

1. **Path**: Exactly the same relative path
2. **Size**: Exactly the same number of bytes
3. **Modified time**: Exactly the same timestamp

### Examples

**Example 1: File hasn't changed**
```
Database: Movies/Die Hard.mkv|4294967296|1704067200|...
Source:   Movies/Die Hard.mkv|4294967296|1704067200

→ MATCH → Skip
```

**Example 2: File was edited**
```
Database: Movies/Die Hard.mkv|4294967296|1704067200|...
Source:   Movies/Die Hard.mkv|4294967296|1706918400

→ NO MATCH (different time) → Copy again
```

**Example 3: File was renamed**
```
Database: Movies/Die Hard.mkv|4294967296|1704067200|...
Source:   Movies/Die Hard (1988).mkv|4294967296|1704067200

→ NO MATCH (different path) → Copy again
```

This means:
- If you rename files, they'll be backed up again
- If you edit files, they'll be backed up again
- If you move files, they'll be backed up again

---

## Common Questions

**Q: Do I need to keep all my backup drives?**

A: Yes! The database only tracks WHAT was backed up and WHERE. You need the actual drives to restore files. Think of it like a library catalog - it tells you which book is in which shelf, but you still need the shelves.

**Q: Can I delete the database and start over?**

A: Yes, but you'll need to rescan all your backup drives to rebuild it (Option 2 for each drive).

**Q: What if I add files manually to a backup drive?**

A: Run Option 2 to scan that drive and add the files to the database.

**Q: What if a backup drive fails?**

A: Those files are "lost" from backups. The database will still list them, but they're only on the failed drive. Run Option 5 to see what's not backed up, then re-backup those files to a new drive.

**Q: Can I run backups while the NAS is being used?**

A: Yes, but files being actively written might get skipped or partially copied. Best to run during low-usage times.

---