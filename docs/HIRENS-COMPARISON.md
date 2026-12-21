# Hiren's BootCD PE and Rescue USB, tool by tool

Every program in **Hiren's BootCD PE x64 v2.0.0** (a complete rebuild on a Windows 11 PE base,
released 10 December 2026; [official list](https://www.hirensbootcd.org/download/),
[changelog](https://www.hirensbootcd.org/changelog/)) next to what Rescue USB offers for the same
job. Use it to decide which stick to boot, or to keep both on one Ventoy stick and pick per job.

**How to read the Status column**

| Mark | Meaning |
|---|---|
| ✅ | Same program, or a direct equivalent that does the job |
| 🆕 | Added in Rescue USB 1.1 to match Hiren's |
| ➗ | Partly covered: the main job works, but not everything the Windows program does |
| ❌ | Not on the stick; the reason is given. Boot Windows PE for these |

Program names on the left belong to their owners and are listed only for comparison. Hiren's
BootCD PE is a separate project; this table is our reading of its public program list.

## At a glance

| | Hiren's BootCD PE v2.0.0 | Rescue USB |
|---|---|---|
| Based on | Windows 11 PE | Ubuntu 26.04 LTS Linux |
| ISO size | 3.86 GB | about 2.1 GB |
| Memory | 4 GB RAM or more (their requirement) | Tested with 4 GB; about 0.7 GB in use at the desktop |
| Updates | New versions from the Hiren's team | Rebuilt automatically every month |
| Wi-Fi and network drivers | Large built-in driver set (storage, network, Wi-Fi, graphics, sound) plus a CustomDrivers folder for your own | Built into the Linux kernel; phone USB tethering works |
| Secure Boot | Yes | Yes |
| Best at | Anything that needs Windows itself: SFC, DISM, chkdsk, Windows-only programs | Offline repair and cleanup of Windows **and** Linux, hardware testing, reports |

## Backup and imaging

| Hiren's | Rescue USB | Status |
|---|---|---|
| AOMEI Backupper, Macrium Reflect | **Clonezilla** (image or clone whole disks and partitions), partclone | ✅ |
| Runtime DriveImage XML | **Clonezilla**, partclone | ✅ |
| Lazesoft Recovery Suite | Split across Clonezilla, TestDisk, PhotoRec and chntpw | ✅ |

## Boot tools

| Hiren's | Rescue USB | Status |
|---|---|---|
| EasyBCD | **Windows boot repair** (menu 3): checks and restores the Windows UEFI boot files | ➗ no BCD editor with a window; `hivexregedit` can edit a BCD store from the terminal |
| BOOTICE | **efibootmgr** (UEFI boot entries), TestDisk (boot sectors), GRUB repair for Linux | ➗ |
| WinNTSetup | `wimlib` (`wimapply`) can apply a Windows image from the terminal | ➗ use Windows PE or the Windows installer |

## Browsers

| Hiren's | Rescue USB | Status |
|---|---|---|
| Google Chrome, Mozilla Firefox ESR | **Falkon** (Chromium engine) | ✅ Firefox is planned as a download-on-first-use |

## Burning and USB

| Hiren's | Rescue USB | Status |
|---|---|---|
| Rufus, ImageUSB | **GNOME Disks**: "Restore Disk Image" writes an ISO or image to a USB drive; "Create Disk Image" saves one | ✅ |
| CDBurnerXP | `xorriso` from the terminal | ➗ no disc-burning window |

## Data recovery

| Hiren's | Rescue USB | Status |
|---|---|---|
| TestDisk | **TestDisk** | ✅ same program |
| PhotoRec | **PhotoRec** | ✅ same program |
| Recuva, Puran File Recovery | **ntfsundelete** (lists deleted NTFS files with % recoverable), TestDisk undelete, ext4magic for Linux disks | ✅ |
| Puran Data Recovery, Unstoppable Copier | **ddrescue** (with ddrescueview map), safecopy | ✅ |
| ReclaiMe Free RAID Recovery | **mdadm** for Linux software RAID; foremost and scalpel carve files from any disk | ➗ no automatic hardware-RAID parameter detection |
| DMDE | not included | ❌ its licence does not allow bundling; TestDisk and PhotoRec cover most of it |

## File tools

| Hiren's | Rescue USB | Status |
|---|---|---|
| 7-Zip | **7-Zip** | ✅ same program |
| Everything | **FSearch** (menu 5: Find files) | 🆕 |
| HxD | **GHex** | 🆕 |
| Notepad, Notepad++ | **Notepad Next** (a rebuild of Notepad++ with the same engine and layout), **Mousepad**, **Geany** | 🆕 Notepad Next, Geany |
| Total Commander | **Midnight Commander** (two panels, in the terminal), **Thunar** (press F3 for a split view) | ✅ |
| TreeSize Free | **QDirStat**, Baobab, ncdu | ✅ |
| WinMerge | **Meld** | 🆕 |
| Attribute Changer | Thunar file properties, `touch` | ➗ dates yes; NTFS attribute flags from the terminal only |

## Hard disk tools

| Hiren's | Rescue USB | Status |
|---|---|---|
| CrystalDiskInfo | **GSmartControl**, **Disk health** report (menu 5), smartctl, nvme-cli | ✅ |
| CrystalDiskMark, HD Tune | **Benchmark** (menu 6: read speed, never writes), GNOME Disks benchmark | ✅ |
| Victoria, HDDScan | **Surface scan** (menu 5): reads every block, times it, reports slow and unreadable areas | 🆕 |
| HDD Low Level Format Tool | **nwipe**, `hdparm` ATA secure erase, `nvme format` | ✅ |
| CheckDisk GUI | **File system check** (menu 4) for Linux disks; `ntfsfix` for basic NTFS fixes | ➗ a full `chkdsk /f` needs Windows PE: menu 3 > Windows PE in a VM runs it without a reboot |
| Defraggler | not included | ❌ not useful from a rescue stick; SSDs should not be defragmented |
| ImDisk RAM Disk, ImDisk Virtual Disk | Built into Linux: `/tmp` is in RAM; GNOME Disks and `losetup` attach disk images | ✅ |

## Network

| Hiren's | Rescue USB | Status |
|---|---|---|
| Network Manager | **NetworkManager** (Wi-Fi, wired, mobile broadband, menu 1) | ✅ |
| PuTTY | **PuTTY** | 🆕 same program |
| WinSCP | **FileZilla** (SFTP and FTP), `scp`/`sftp` | ✅ |
| Wireless Network Watcher | **Network scan** (menu 1: netdiscover), arp-scan, nmap, **Zenmap** | 🆕 |
| TCPView | `ss`, nethogs, iftop | ➗ terminal only; shows this stick's own connections |

## Office and documents

| Hiren's | Rescue USB | Status |
|---|---|---|
| SumatraPDF | **Evince** | ✅ |
| IrfanView | **Ristretto** | ✅ |
| FreeOffice TextMaker, PlanMaker, Presentations | not included | ❌ an office suite would take up most of the remaining space; documents copied off the PC open on another computer |
| MPC-HC | not included | ❌ not needed for repairs |

## Partition tools

| Hiren's | Rescue USB | Status |
|---|---|---|
| AOMEI Partition Assistant, Macrorit Partition Expert, Disk Management | **GParted** (resize, move, extend, NTFS included), **GNOME Disks** | ✅ [guide: extend C:](guides/extend-windows-c-drive.md) |
| DiskPart | `parted`, `fdisk`, `gdisk` | ✅ |
| DiskGenius | **GParted** + **TestDisk** (lost partitions) + **gpart** | ✅ 🆕 gpart |

## Passwords and keys

| Hiren's | Rescue USB | Status |
|---|---|---|
| BitLocker Unlock | **BitLocker unlock** with the recovery key (menu 3: dislocker, cryptsetup) | ✅ |
| NTPWEdit, Windows Login Unlocker | **Password reset** (menu 3: chntpw): clear, unlock, promote to administrator | ✅ |
| ShowKeyPlus | **Product key** (menu 3): the key in the PC's firmware and the installed Windows key | 🆕 |

## Registry

| Hiren's | Rescue USB | Status |
|---|---|---|
| Registry Editor | **Registry editor** (menu 3: chntpw, text mode), `hivexregedit`, RegRipper reports | ➗ no point-and-click editor |
| Registry Backup | **Registry backup** (menu 3): copies all hives and every user's NTUSER.DAT to the stick | 🆕 |
| Regshot | `hivexregedit --export` twice and compare with Meld | ➗ |

## Remote control

| Hiren's | Rescue USB | Status |
|---|---|---|
| AnyDesk, AeroAdmin | **RustDesk** (downloads on first use), **x11vnc** screen sharing, SSH | ✅ |
| Remote Desktop Connection | **Remmina** (RDP and VNC) | ✅ |

## Security

| Hiren's | Rescue USB | Status |
|---|---|---|
| ESET Online Scanner, McAfee Stinger | **ClamAV** + **YARA** rules + rootkit checks + offline startup report and hash lookup (menu 2) | ✅ different engines; for a second opinion from a commercial engine, boot Windows PE |
| Eraser | **nwipe**, `shred` | ✅ |
| VeraCrypt | `cryptsetup` opens VeraCrypt and TrueCrypt volumes from the terminal | ➗ no VeraCrypt window; planned as a download-on-first-use |

## Settings and accessibility

| Hiren's | Rescue USB | Status |
|---|---|---|
| Control Panel, Display Settings, Region & Keyboard, Volume | **XFCE Settings Manager** | ✅ |
| On-Screen Keyboard | **Onboard** | ✅ |
| Narrator, NVDA Screen Reader | not included | ❌ the Orca screen reader needs about 20 MB more; on the roadmap |

## System information and testing

| Hiren's | Rescue USB | Status |
|---|---|---|
| HWiNFO, CPU-Z, System Information | **HardInfo2**, **CPU-X**, inxi, **Hardware report** (menu 6) | ✅ |
| GPU-Z | HardInfo2, `glxinfo`, the Benchmark's graphics section | ✅ |
| Hardware Report | **Hardware report** and **Self-test** reports, saved to the stick | ✅ |
| HeavyLoad | **Burn-in test** (CPU + RAM + GPU, PASS/FAIL report), stress-ng, s-tui | ✅ |
| Monitor Test | **Monitor test** (menu 6): solid colours, gradient and grid | 🆕 |
| AquaKeyTest | **Keyboard test** (menu 6): every key lights up on a drawing | 🆕 |

## System tools

| Hiren's | Rescue USB | Status |
|---|---|---|
| Autoruns | **Startup report** (menu 2): Autoruns-style list of an offline Windows, suspicious entries flagged | ✅ |
| BlueScreenView | **Blue screen history** (menu 3): stop codes from the crash dumps, with likely causes | 🆕 |
| Driver Backup, DriverStore Explorer | **Driver backup** (menu 3): copies every third-party driver package to the stick, ready for `pnputil` | 🆕 export only |
| Task Manager, Process Explorer, RAMMap | **htop**, **btop**, iotop for the running rescue system | ✅ |
| Process Monitor | not included | ❌ it watches a running Windows, which is not running here |
| Services, Computer Management, Device Manager | Startup report (services of the offline Windows), lspci/lsusb, HardInfo2 | ➗ |
| Dism++ | **Clean temp files** (online script) and Windows Update unstick | ➗ component store and Windows image repair (DISM) need Windows PE: menu 3 > Windows PE in a VM |
| Command Prompt, PowerShell, PowerShell ISE | **Terminal** (bash) | ➗ Windows commands need Windows PE |
| Snipping Tool, Calculator | **Screenshot**, **Galculator** | ✅ |

## Only on Rescue USB

These have no counterpart on Hiren's BootCD PE:

- **Repairs Linux** installs: chroot, GRUB reinstall, LUKS, LVM, RAID, fsck
- **Self-test** report of what works on this PC, to attach to a bug report
- **Hash-checked online scripts**: new fixes without a new ISO (Fast Startup off, stuck updates,
  temp cleanup, Windows inventory)
- **YARA** malware rules and an offline hash lookup (VirusTotal, CIRCL) of startup files
- **Burn-in report** with PASS/FAIL, temperatures and throttling, saved to the stick
- **Kubernetes and cloud tools**: kubectl, k9s, helm, stern, ansible, rclone
- **Rebuilt every month** with the latest drivers, fixes and malware rules

## When to boot which

| Job | Boot |
|---|---|
| Scan, clean, back up files, reset a password, unlock BitLocker, find the product key | Either; Rescue USB starts with less memory and keeps a report |
| Repair Windows system files (SFC, DISM), a full `chkdsk /f`, run a Windows-only program | **Hiren's BootCD PE** (or another Windows PE); or, without rebooting, Rescue USB menu 3 > **Windows PE in a VM** (needs VT-x/AMD-V and about 6 GB of RAM) |
| Repair a Linux install, test hardware with a report, get online on unusual Wi-Fi | **Rescue USB** |
