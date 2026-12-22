# Extend the Windows C: drive when "Extend Volume" is greyed out

**The problem:** Disk Management only extends a partition into free space **directly to its right**.
On most PCs a small **Recovery** partition sits right after C:, so the free space (from a bigger
disk, or a deleted partition) is out of reach and **Extend Volume** is greyed out. Windows can't move
partitions. GParted on the rescue stick can.

## Before you start

1. **Back up** anything important. Resizing is normally safe, but a power cut halfway through can
   lose data. Plug laptops into power.
2. **BitLocker:** GParted can't resize an encrypted partition. In Windows, open
   *Manage BitLocker* and choose **Turn off BitLocker** (wait until decryption finishes), or resize
   from Windows tools instead. *Suspend* is not enough.
3. **Shut Windows down fully:** hold **Shift** and click **Shut down**. After a normal shutdown with
   Fast Startup, or with hibernation, the disk is locked and GParted will refuse to touch it.
   The online script **win-fast-startup-off** (Rescue Toolkit → 7 → Run a script) clears that.

## Steps

1. Boot the PC from the rescue stick and open **GParted** (Rescue Center > Disks and files > Partition editor).
2. Pick the Windows disk in the top-right drop-down. You'll see something like:
   `EFI | MSR | C: (ntfs) | Recovery (ntfs) | unallocated`
3. **Move the Recovery partition to the end:** right-click it → **Resize/Move**, drag it all the
   way to the right (or set *Free space following* to 0), click **Resize/Move**.
4. **Grow C::** right-click the C: partition → **Resize/Move**, drag its right edge to fill the
   free space (or set *Free space following* to 0), click **Resize/Move**.
5. Click **Apply** (green tick) and wait. Moving a partition can take a few minutes.
6. Reboot into Windows. It may run a quick disk check first; let it finish. C: is now bigger.

## Other partition jobs

| Job | How |
|---|---|
| Shrink a partition to make room | GParted → Resize/Move, then Apply |
| Create, delete or format partitions (NTFS, FAT32, exFAT, ext4...) | GParted |
| Copy a partition to another disk | GParted → Copy, then Paste on the other disk |
| Whole-disk clone to a new SSD | Clonezilla (Rescue Toolkit → 5 → Clonezilla) |
| Command line, like diskpart | `parted`, `fdisk`, `gdisk` in the terminal |
| diskpart itself | Boot the Windows PE image from the same stick |

Planned: a guided **Extend Windows C:** helper that checks BitLocker, hibernation and power for you,
then opens GParted on the right disk ([roadmap](../../ROADMAP.md)).
