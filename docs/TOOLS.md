# What's on the stick

Every tool in the Rescue Linux image, grouped by job. The last column names the Windows or
Hiren's BootCD PE tool you may already know for the same job. All of these are free and open
source, and all of them work on Windows disks (NTFS, FAT, exFAT, BitLocker) as well as Linux ones.

Comparing with Hiren's BootCD PE? See **[every Hiren's program next to its counterpart here](HIRENS-COMPARISON.md)**.

Tools marked ★ are in the **Rescue Toolkit** menu or on the desktop, so you never need to type a
command. The rest are one command away in the terminal.

## Recover deleted or lost files

| Tool | What it does | Like on Windows |
|---|---|---|
| ★ **TestDisk** | Finds lost partitions, repairs boot sectors, and **undeletes files with their names** on NTFS, FAT and exFAT | DiskGenius, Recuva |
| **ntfsundelete** | Lists deleted NTFS files with name, size, date and **% recoverable**, then restores them to another drive | Recuva |
| ★ **PhotoRec** | Recovers 300+ file types (photos, documents, videos, archives) even from formatted or damaged drives and memory cards; file names are lost | PhotoRec, Recoverit |
| **ext4magic**, **extundelete** | Undelete on Linux ext3/ext4 drives | n/a |
| **foremost**, **scalpel** | File carving: pull files out of raw disk images | |
| **The Sleuth Kit** (`fls`, `tsk_recover`) | Forensic file listing and recovery, including deleted entries | FTK Imager, Autopsy |
| ★ **ddrescue** + **ddrescueview** | Copies a **failing drive** to a healthy one or an image, skipping bad areas first and retrying later; ddrescueview shows the map | HDDSuperClone, Data Rescue clone |
| **safecopy** | Gets readable data off damaged media | |
| **Guymager**, **ewf-tools**, **dc3dd**, **dcfldd** | Forensic images (E01, raw) with hashes | FTK Imager |

Coming next ([roadmap](../ROADMAP.md)): an **Undelete files** menu entry that works like Recuva:
pick a drive, see deleted files with their recovery chances, tick and restore.

## Malware and security

| Tool | What it does | Like on Windows |
|---|---|---|
| ★ **ClamAV** + **ClamTk** | Virus scanner with daily signatures, command line and GUI | ESET Online Scanner, Malwarebytes |
| ★ **YARA** + Neo23x0 signature-base | 750+ rule files for hacking tools, webshells, APT malware | THOR Lite, Loki |
| ★ **rescue-winautoruns** | Offline report of everything that starts with Windows: Run keys, services, scheduled tasks, Startup folders, with suspicious entries flagged | Sysinternals Autoruns |
| ★ **rescue-hashcheck** | Looks up startup files online by hash (VirusTotal, CIRCL) | VirusTotal uploader |
| **osslsigncode** | Checks Authenticode signatures of Windows programs | Sysinternals Sigcheck |
| ★ **chkrootkit** (menu), **rkhunter**, **unhide**, **lynis** | Rootkit and persistence checks and a security audit for installed Linux systems | GMER, TDSSKiller |

## Windows repair

| Tool | What it does | Like on Windows |
|---|---|---|
| ★ **chntpw** | Reset or unlock a local Windows account, promote it to administrator | NTPWEdit, Lazesoft Recover My Password |
| ★ **dislocker** + cryptsetup | Open a **BitLocker** drive with its 48-digit recovery key | manage-bde |
| ★ **chntpw** registry editor (menu), **hivex** tools, **RegRipper** | Browse and edit the offline Windows registry; RegRipper writes forensic reports | Registry Editor (Load Hive), RegRipper |
| ★ **Why won't Windows start?** (`rescue-whynoboot`) | One read-only check: BitLocker, boot files, firmware entries, disk health, Fast Startup, stuck updates, blue screens, free space; worst problem first, with the tool that fixes it | Windows Startup Repair (report only) |
| ★ **rescue-winboot** | Checks and restores Windows UEFI boot files and firmware boot entries | bcdboot, EasyUEFI |
| **efibootmgr**, **mokutil** | Firmware boot menu and Secure Boot keys | bcdedit /enum firmware |
| **wimlib** (`wimtools`) | Read and apply Windows `.wim` / `.esd` images | DISM |
| ★ **Product key** (`rescue-winkey`) | The Windows key stored in the PC's firmware and the installed Windows key | ShowKeyPlus, ProduKey |
| ★ **Blue screen history** (`rescue-bsod`) | Stop codes from Windows crash dumps, newest first, with the usual cause | BlueScreenView |
| ★ **Driver backup** (`rescue-driverexport`) | Copies every third-party driver package to the stick, with the `pnputil` command to restore them | Driver Backup, DriverStore Explorer, Double Driver |
| ★ **Registry backup** (`rescue-regbackup`) | Copies all registry hives and each user's NTUSER.DAT to the stick | Registry Backup |
| ★ **rescue-backup** | Copies Desktop, Documents, Pictures, OneDrive, bookmarks of every browser profile... off a PC that won't boot; lists files that failed and OneDrive online-only files it could not copy | Windows Easy Transfer, manual copy |
| ★ Online scripts | Fix stuck updates, turn off Fast Startup, clean temp files, Windows inventory report ([list](../scripts/README.md)) | Hiren's utilities |

| ★ **Windows PE in a VM** (`rescue-winpe-vm`) | Starts the PhoenixPE ISO from the stick in a virtual machine (QEMU/KVM, UEFI) with this PC's Windows disk attached, so SFC, DISM and `chkdsk /f` run without rebooting. Internet through Linux. Refuses a hibernated Windows or one with Fast Startup on, hides the disk from Linux while the VM runs, and writes nothing until the VM has shut down cleanly | Booting Windows PE |

For SFC, DISM and chkdsk you can also boot the Windows PE image from the same stick ([windows/](../windows/README.md)).

## Linux repair

| Tool | What it does |
|---|---|
| ★ **rescue-chroot** | Opens a shell inside the installed Linux to fix packages, passwords and GRUB; can reinstall GRUB automatically |
| ★ **fsck** (ext4, XFS, Btrfs, F2FS, FAT, exFAT, NTFS via ntfsfix) | Check and repair file systems |
| ★ **cryptsetup**, **LVM**, **mdadm**, **ZFS** | Unlock LUKS, activate LVM, assemble software RAID, import ZFS pools |
| **os-prober**, GRUB (EFI and BIOS) | Find installed systems, rebuild boot menus |

## Disks and partitions

| Tool | What it does | Like on Windows |
|---|---|---|
| ★ **GParted** | Resize, **extend**, move, create, format and copy partitions, NTFS included. Can move the Recovery partition that stops Windows extending C: ([guide](guides/extend-windows-c-drive.md)) | Disk Management, MiniTool Partition Wizard, AOMEI |
| **parted**, **fdisk**, **gdisk** | Command-line partitioning (MBR and GPT) | diskpart |
| ★ **GNOME Disks** | Disk overview, SMART, benchmark, disk images | Disk Management, CrystalDiskMark |
| ★ **Surface scan** (`rescue-surfacescan`) | Reads the whole disk (or a sample) without writing, times every block, reports slow and unreadable areas | Victoria, HDDScan, HD Tune error scan |
| **gpart** | Guesses lost partition tables (a second opinion next to TestDisk) | DiskGenius partition recovery |
| ★ **GSmartControl**, **smartctl**, **nvme-cli** | Drive health, error logs, self-tests for HDD, SSD and NVMe | CrystalDiskInfo, HD Tune |
| ★ **Clonezilla**, **partclone**, **fsarchiver** | Image or clone whole disks and partitions | Macrium Reflect, Acronis |
| ★ **qdirstat**, **Baobab**, **ncdu** | What is filling the disk | WinDirStat, TreeSize |
| ★ **nwipe** | Securely erase a disk (DESTROYS DATA) | DBAN |
| **hdparm**, **sdparm** | Drive settings, ATA secure erase | |

## Hardware

| Tool | What it does | Like on Windows |
|---|---|---|
| ★ **HardInfo2**, **CPU-X** | System information and benchmarks | HWiNFO, CPU-Z |
| ★ **inxi**, **lshw**, **hwinfo**, **dmidecode** | Full hardware report, saved to the stick | Speccy |
| ★ **lm-sensors** | Temperatures, fans, voltages | HWMonitor |
| ★ **Burn-in test** (`rescue-burnin`) | CPU + RAM + graphics card at full load for 10-120 minutes; logs temperatures, clock speed, throttling and hardware errors; PASS/WARN/FAIL report on the stick | OCCT, AIDA64 stability test |
| ★ **Benchmark** (`rescue-benchmark`) | Speed scores: CPU single/all cores, memory, disk read (never writes), OpenGL and Vulkan | Cinebench, CrystalDiskMark, 3DMark |
| ★ **s-tui** | Live terminal graphs of CPU load, clock, temperature and power | HWiNFO sensors + Prime95 |
| ★ **stress-ng** | CPU stress test that checks its own results (`--verify`) | Prime95, OCCT |
| **stressapptest** | Google's memory stress test, catches RAM that fails only under load | MemTest under Windows load |
| **glmark2**, **vkmark** | OpenGL and Vulkan graphics benchmarks and load | 3DMark, FurMark (lighter) |
| **sysbench**, **fio** | CPU/memory scores; disk speed tests | Cinebench, CrystalDiskMark |
| ★ **memtester**, **Memtest86+** (boot menu) | RAM tests | MemTest86 |
| ★ **Monitor test**, **Keyboard test** (`rescue-screentest`) | Full-screen colours, gradient and grid for dead pixels and backlight bleed; every key lights up on a keyboard drawing | Monitor Test, AquaKeyTest |
| **fwupd** | Firmware updates from LVFS for supported devices | Vendor update tools |

## Network and remote help

| Tool | What it does | Like on Windows |
|---|---|---|
| ★ **NetworkManager** | Wired, Wi-Fi and mobile broadband; drivers from the Linux kernel and linux-firmware | |
| ★ **SSH server**, **x11vnc**, **RustDesk** (downloads on first use) | Let someone help remotely | TeamViewer, AnyDesk |
| **Remmina** | RDP and VNC client | Remote Desktop Connection |
| ★ **netdiscover**, **nmap**, **Zenmap**, **arp-scan** | Find devices and open ports (network scan in menu 1) | Wireless Network Watcher, Advanced IP Scanner |
| ★ **speedtest-cli** | Internet speed test | Speedtest |
| **PuTTY** | SSH, Telnet and serial console | PuTTY |
| **Wireshark**, **tcpdump** | Capture and inspect traffic | Wireshark |
| **mtr**, **traceroute**, **iperf3**, **iftop**, **nethogs** | Path, latency, throughput, who is using the network | WinMTR, PingPlotter, iperf |
| **FileZilla**, **rclone**, **smbclient**, **sshfs** | FTP/SFTP, cloud drives, Windows shares | FileZilla, WinSCP |
| ★ **Falkon** | Web browser | |

## Cloud and Kubernetes

kubectl ★, k9s, helm, kubectx/kubens, stern, ansible, rclone, git, jq.
(The non-Ubuntu ones, and Notepad Next, are downloaded at build time, or later with `rescue-get-extras`.)

## Everyday tools

7-Zip, unar, xarchiver (archives) · KeePassXC (passwords) · ★ **Notepad Next** (a rebuild of Notepad++, opens text files by default), Mousepad, **Geany**, vim, nano (text) ·
★ **FSearch** (instant file search, like Everything) · **Meld** (compare files and folders, like WinMerge) ·
**GHex** (hex editor, like HxD) · **GNOME Firmware** (firmware updates) · iotop (disk activity) ·
Midnight Commander (two-pane file manager, like Total Commander) · htop, btop, Task Manager ·
Evince (PDF) · Ristretto (images) · Galculator · on-screen keyboard · screenshots.

## Built for this stick

| Command | What it does |
|---|---|
| `rescue` | The Rescue Toolkit menu |
| `rescue-selftest` | Checks the PC and the stick, saves a report |
| `rescue-detect` | Finds disks, encryption and installed Windows/Linux |
| `rescue-scan` | ClamAV + YARA scan (quick or full), quarantine of the files you tick (Windows system folders unticked), `--restore` puts them back |
| `rescue-winautoruns`, `rescue-hashcheck`, `rescue-linuxcheck` | Startup and persistence checks |
| `rescue-winpass`, `rescue-bitlocker`, `rescue-winboot` | Windows passwords, BitLocker, boot |
| `rescue-chroot`, `rescue-fsck` | Linux repair |
| `rescue-backup`, `rescue-ddrescue`, `rescue-diskhealth` | Data and disks |
| `rescue-netdrivers` | Network cards without a working driver, and what to do |
| `rescue-online`, `rescue-get-extras` | Online scripts, extra tool downloads |
