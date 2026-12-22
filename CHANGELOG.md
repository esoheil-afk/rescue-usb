# Changelog

Version numbers: **MAJOR.MINOR.PATCH** (for example 1.0.1).

- **PATCH** (1.0.0 → 1.0.1): bug fixes only.
- **MINOR** (1.0.x → 1.1.0): new tools or features; nothing you rely on changes.
- **MAJOR** (1.x → 2.0.0): a big change, such as a new Ubuntu base.

Between versions, GitHub rebuilds the newest version every month with updated packages, drivers
and malware rules. Those builds are named like `1.0.0-monthly.2027.01.01`: same features, newer parts.
The version is shown in the Rescue Toolkit title bar, the boot menu and every report.

## Unreleased (planned 1.1.0)

Tools to match Hiren's BootCD PE v2.0.0 (see [docs/HIRENS-COMPARISON.md](docs/HIRENS-COMPARISON.md)):

- Windows menu: product key finder (firmware + installed, like ShowKeyPlus), blue screen history
  (like BlueScreenView), driver backup (like Driver Backup), registry backup
- Disks menu: read-only surface scan (like Victoria / HDDScan), FSearch file finder (like Everything)
- Hardware menu: monitor test (dead pixels, bleed) and keyboard test (like AquaKeyTest)
- Network menu: network device scan (netdiscover) and internet speed test
- Notepad Next, a free rebuild of Notepad++ for Linux: desktop icon, Rescue Toolkit entry E, and the
  default app for text files. It offers to download itself if a build could not include it.
- Brave browser as an optional download (menu 7), installed from Brave's signed repository on first use
- New programs: PuTTY, GHex, Geany, Meld, Zenmap, GNOME Firmware, gpart, iotop, evtest
- **Why won't Windows start?** (menu 3, desktop icon, `rescue-whynoboot`): one read-only check of
  BitLocker, the EFI partition and Windows boot files, firmware boot entries, disk health, an
  unclean or hibernated NTFS, stuck updates, recent blue screens and free space on C:, worst
  problem first, each with the menu tool that fixes it
- **Rescue Center**, a new start window (`rescue-center`): dark, categories on the left, a big tile
  with an icon and a one-line description for each tool, a search box (type, then Enter starts the
  first match). It opens at login; the Rescue Toolkit text menu stays for the text console and as a
  fallback, and opens from the Rescue Center (More > Text menu). Both run exactly the same commands.
  Tools that can erase data (Erase a disk, Partition editor, Disks, Clone, Recover partitions) have
  amber text; clicking one first asks "Are you sure?" in the Rescue Center and lists the PC's disks,
  and Enter in the search box only selects them, never starts them
- Erase a disk (nwipe) now asks before it opens, in both menus: nwipe itself starts with Shift+S
  and no further question
- A calmer desktop: six icons (Rescue Center, Self-test, Why won't Windows start?, Files, Reports,
  Terminal) instead of about twenty; everything else is in the Rescue Center and the app menu
- New look to match: dark boot menu with the logo and a green highlight bar (UEFI, Secure Boot and
  BIOS), dark text menus with green accents, green folder icons, and a charcoal wallpaper with a
  dark-green accent
- **Run Windows PE in a VM** (menu 3, `rescue-winpe-vm`): starts the PhoenixPE ISO from the stick
  in a window (QEMU/KVM with UEFI) with the PC's Windows disk attached, so SFC, DISM and `chkdsk /f`
  run without rebooting. Internet goes through Linux, so Windows PE needs no Wi-Fi driver. A Windows
  installer ISO on the stick can be attached as the source DISM /RestoreHealth needs. On-screen help
  gives the exact commands. Safety: it checks VT-x/AMD-V and memory, refuses the stick's own disk, a
  hibernated Windows and Fast Startup, unmounts the whole disk and hides it from the desktop while the
  VM runs, attaches the ISOs read-only, and says the work is done only after the VM shut down and
  everything is written. Adds QEMU and UEFI firmware for VMs (about 20 MB)
- The self-test shows whether hardware virtualization (VT-x / AMD-V) is on
- Boot menu > More tools > **Check this stick for errors**: checks every file on the stick against
  its checksum list and says what to do if something is damaged. The self-test also shows the
  result of the background check casper runs after every boot
- **Battery health** in the self-test and the hardware report: design and current capacity, wear
  and charge cycles; over 40% wear is flagged
- Disk health shows a plain verdict per disk ("no problems found" or the list of problems)
- Prepare-RescueStick.ps1 can add an official Windows 11 installer ISO (asked, default No): you
  download it from Microsoft's page, and it is copied only if it matches Microsoft's SHA256
- RAID/Intel VMD advice: AHCI is fine for the rescue session, but switch back before starting Windows
- Smaller ISO (about 330 MB less), with nothing you'd notice: no kernel headers, no firmware for ARM
  phones/Snapdragon laptops or data-centre network switches, no unused icon theme, no stored package
  lists. All PC Wi-Fi, Bluetooth and graphics firmware stays, and the build test now checks it
- Intel laptop audio firmware (Sound Open Firmware) added: many newer Intel laptops had no sound

Safety fixes from a code review:

- Partitions opened read-only no longer block tools that need to write (they are reopened
  read-write), and the hibernation / Fast Startup message only appears when that is the cause
- Read-only really means read-only for Linux disks: ext3/ext4, XFS and btrfs journals are no
  longer replayed. The partition scan closes what it opened
- Quarantine: tick the files to move (Windows system folders start unticked); folders are kept in
  the archive, a list records where each file came from, and *Restore files from quarantine* puts
  them back
- Windows boot repair uses the EFI partition on the Windows disk (asks if there are several), never
  the rescue stick, checks free space first, and backs up the old boot files to the stick
- Backup reports files it could not copy, warns when the target is on the same disk, skips and
  lists OneDrive online-only files, and saves bookmarks of every Chrome and Edge profile
- ddrescue refuses to save the image on the failing disk itself
- Linux boot repair (BIOS) installs GRUB on the real disks under LVM, LUKS or RAID
- Password reset stops if the registry backup fails, and warns that the backup holds password hashes
- Online scripts: the script list is signed (minisign) and checked against a key in the ISO;
  sources you add without a key need an extra confirmation; scripts can require a minimum version.
  The *stuck updates* script also clears the COMPONENTS registry entries for pending.xml, and the
  *Fast Startup* script edits the control set Windows actually uses
- Downloaded tools: stern, kubectx, RustDesk and netboot.xyz are now checksum-checked;
  STATUS.txt records how each tool was checked
- PhoenixPE: the Safety Scanner launcher checks Microsoft's signature on msert.exe (when the PE
  has PowerShell); the docs say plainly what it can and cannot scan from PE
- One report folder per session, named after the repaired PC; the startup hash check lets you
  pick which PC's report to check
- CPU stress test stops when you press Ctrl+C; nwipe never lists the rescue stick
- BitLocker recovery key and VirusTotal key no longer appear on the command line
- Disk matching (stick, same-disk warnings, EFI partition choice) read lsblk's tree drawing as part
  of the disk name, so it could fail under LVM, LUKS or RAID; fixed
- Build: stops if a must-have package is missing; releases are published only after a boot
  smoke test passes. Prepare-RescueStick.ps1 warns about older Rescue Linux ISOs on the stick

Waiting for the first real-hardware test before 1.0.0.

## Before 1.0.0 (December 2026)

- Rescue Linux on Ubuntu 26.04 LTS with UEFI Secure Boot and legacy BIOS boot
- Rescue Toolkit menu: malware scan (ClamAV, YARA, offline autoruns, hash lookup), Windows
  recovery (BitLocker, password reset, registry, boot repair), Linux recovery, disks and data
  recovery, hardware tests, network and remote help, Kubernetes tools
- Self-test report, hash-checked online scripts, Wi-Fi and network drivers built in
- Burn-in test and benchmarks (CPU, RAM, disk, OpenGL/Vulkan)
- Monthly automatic rebuild on GitHub Actions
