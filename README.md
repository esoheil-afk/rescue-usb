# Rescue USB: a Linux-based alternative to Hiren's BootCD PE

[![Build Rescue Linux ISO](https://github.com/esoheil-afk/rescue-usb/actions/workflows/build-iso.yml/badge.svg)](https://github.com/esoheil-afk/rescue-usb/actions/workflows/build-iso.yml)
[![License: GPL v3](https://img.shields.io/badge/license-GPL--3.0-blue)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/esoheil-afk/rescue-usb?label=download)](https://github.com/esoheil-afk/rescue-usb/releases/latest)

![Rescue Linux desktop](docs/screenshots/social-preview.png)

**One USB stick to scan, repair and recover Windows and Linux PCs that won't start or can't be
trusted.** It works like Hiren's BootCD PE: boot the broken PC from the stick, pick a tool from a
menu, and fix the installed system while it is switched off. The difference is underneath: instead
of a Windows PE image, it runs a full, current Linux.

Free, no ads, no tracking, no paid version.

- **Light.** The desktop uses about 0.7 GB of RAM after boot (measured in a VM) and the ISO is about 1.8 GB.
  No Windows PE licensing or driver injection to deal with.
- **Keeps itself up to date.** GitHub rebuilds it on the 1st of every month from Ubuntu 26.04 LTS, so
  the kernel, drivers, scanners and tools are never years old.
- **Wi-Fi and network drivers built in.** No hunting for drivers, no injecting them into a PE image:
  the Linux kernel and linux-firmware already support nearly every Wi-Fi chip and network card
  (Intel, Realtek, MediaTek, Qualcomm Atheros, Broadcom wired, USB adapters, phone tethering).
- **Fixes Linux too:** GRUB repair, chroot, LUKS, LVM and RAID, not only Windows.
- **Open and checkable.** Every tool is open source, the whole build is the script in this
  repository. Online repair scripts come from a signed index and must match its SHA256 hashes;
  tools downloaded at build time are checked against the checksums their projects publish (or
  GitHub's own checksum where a project publishes none). The YARA rules have no published checksum
  and are only fetched over HTTPS; `/opt/rescue-extras/STATUS.txt` on the stick says which check
  each tool got.

## Why this one

There are good rescue disks already (see [Similar projects](#similar-projects)). This one is built
around a single idea: **a technician should be able to fix a Windows PC from a light, current Linux
stick without knowing Linux.** As far as we know, no other free rescue stick puts all of this together:

1. **Guided Windows repair from Linux.** Menu entries, not commands: turn off Fast Startup so the disk
   can be written, unstick Windows Update, reset a local password, unlock BitLocker, list everything
   that starts at boot, inventory an offline Windows. Every change asks first, and registry edits keep a backup copy.
2. **Gets online on almost any PC, out of the box.** Getting a Windows PE stick onto Wi-Fi often means
   finding the right driver and adding it to the image first. Here the drivers are already in the
   kernel, updated every month: on the maintainer's Asus laptop, Wi-Fi connected on the first boot
   with nothing installed. If a brand-new or unusual chip isn't supported yet, plug in a USB
   network adapter or share a phone's connection over USB (USB tethering): both work without drivers.
   The network menu shows which card has no driver, so you know at once.
3. **It tells you what works on *this* PC.** One self-test checks boot mode, drivers, network, disks,
   scanners and the stick, then saves a plain-text report with serial numbers and Wi-Fi names removed.
   Attach it to an issue and the problem can be fixed for everyone.
4. **New fixes without a new ISO.** Repair scripts download from this repository on demand. The
   list of scripts is signed, each script must match its SHA256 hash, and you see it before it runs.
5. **Never years out of date.** Rebuilt automatically every month with the latest kernel, drivers,
   security fixes and malware rules, and it boots with Secure Boot on.
6. **A report for every job.** Malware scans, disk health, burn-in tests, benchmarks and hardware
   inventories are saved to the stick, ready to hand to the PC's owner.
7. **Works alongside Windows PE, not against it.** SFC, DISM and `chkdsk /f` run without rebooting:
   **Windows PE in a VM** (menu 3) starts PhoenixPE, or another Windows PE ISO on the stick, in a
   QEMU/KVM window with the PC's Windows disk attached. It needs VT-x/AMD-V switched on in the BIOS,
   about 6 GB of RAM, and a Windows PE ISO on the stick (PhoenixPE; Hiren's BootCD PE should also work
   but hasn't been tried). If one of those is missing, boot Windows PE directly from the same Ventoy
   stick (Hiren's or PhoenixPE sit next to Rescue Linux). Everything else boots in seconds into
   Linux. *Not yet tested on real hardware.*

## What it can do

| Job | Tools |
|---|---|
| Malware scan of an offline Windows or Linux | ClamAV, YARA (Neo23x0 signature-base), offline Autoruns-style startup report, hash lookup (VirusTotal, CIRCL), rootkit checks, quarantine to a password-protected archive (with restore) |
| Windows recovery | BitLocker unlock with the recovery key, local password reset (chntpw), product key finder, blue screen history, driver and registry backup, offline registry editing, UEFI boot repair, copying user files off a dead PC |
| Linux recovery | chroot into the installed system, GRUB reinstall, fsck, LUKS unlock, RAID assembly, LVM activation |
| Disks and data | GParted (resize and extend partitions, including Windows C:), GNOME Disks, SMART/NVMe health, Clonezilla, ddrescue, TestDisk, PhotoRec, secure erase (nwipe) |
| Hardware | Burn-in test (CPU + RAM + GPU, PASS/FAIL report), benchmarks (CPU, RAM, disk, OpenGL/Vulkan), disk surface scan, monitor and keyboard tests, sensors, system report, Memtest86+ at boot |
| Network and remote help | Wi-Fi, wired and mobile setup; SSH and VNC for remote help; RustDesk, Remmina, nmap, mtr, iperf3, Wireshark; Falkon browser, Brave on demand |
| Cloud and Kubernetes | kubectl, k9s, helm, kubectx/kubens, stern, ansible, rclone |
| Online scripts | Repair scripts downloaded from this repository on demand, SHA256-checked and shown to you before they run ([list](scripts/README.md)) |
| Text and code editing | **Notepad Next**, a free rebuild of Notepad++ with its look, tabs, syntax colours, regex search and replace, macros and encodings; Geany, Mousepad, Meld (compare), GHex (hex) |
| Self-test | Checks the PC and the stick in one go and saves a report you can attach to a bug report |

Everything sits behind one text menu (the **Rescue Toolkit**) and desktop icons, so you don't need to
know Linux to use it.

### Familiar jobs, free tools

If you know the Windows tools, here is what does the same job on the stick. All free, no file-size
caps, and all of them work on NTFS. **[Full list of 100+ tools →](docs/TOOLS.md)**

| You'd normally use | On the stick |
|---|---|
| Recuva, Disk Drill (undelete) | **TestDisk** undelete and **ntfsundelete**: deleted files with their names and % recoverable |
| PhotoRec, Recoverit (formatted drives, memory cards) | **PhotoRec**: 300+ file types, no limits |
| DiskGenius (lost partitions) | **TestDisk** |
| Data Rescue, HDDSuperClone (failing drive) | **ddrescue** + ddrescueview |
| Macrium Reflect, Acronis (imaging) | **Clonezilla**, partclone |
| Disk Management, diskpart, MiniTool Partition Wizard | **GParted**: resize, extend, move partitions, NTFS included ([extend C: when Windows won't](docs/guides/extend-windows-c-drive.md)) |
| CrystalDiskInfo | **GSmartControl**, smartctl, nvme-cli |
| WinDirStat, TreeSize | **qdirstat** |
| Autoruns | **rescue-winautoruns** (offline, suspicious entries flagged) |
| NTPWEdit, Lazesoft password reset | **chntpw** |
| HWiNFO, CPU-Z, HWMonitor | **HardInfo2**, CPU-X, lm-sensors |
| Victoria, HDDScan | **Surface scan** (read-only, slow and bad areas) |
| Everything | **FSearch** |
| Startup Repair (finding the cause) | **Why won't Windows start?** (menu 3): one read-only check, worst problem first |
| SFC, DISM, chkdsk /f (needs Windows) | **Windows PE in a VM** (menu 3): PhoenixPE from the stick runs in a window, with the PC's Windows disk attached; no reboot (not yet tested on real hardware) |
| ShowKeyPlus, BlueScreenView, Driver Backup | **Product key**, **Blue screen history**, **Driver backup** (menu 3) |
| Notepad++ | **Notepad++ look-alike: Notepad Next** (same Scintilla engine and layout; opens text files by default) |
| WinMerge, HxD, PuTTY | **Meld**, **GHex**, **PuTTY** |
| MemTest86 | **Memtest86+** at boot, memtester |
| TeamViewer, AnyDesk | **RustDesk**, VNC, SSH |
| Advanced IP Scanner, WinMTR | **nmap**, **mtr** |
| DBAN | **nwipe** |

### Notepad++ on the stick

Editing `hosts`, a `.reg` export, an `.ini` or a log file on a dead PC is one of the most common
rescue jobs, and most technicians reach for Notepad++. Notepad++ itself is Windows-only, so the stick
ships **[Notepad Next](https://github.com/dail8859/NotepadNext)**, a free, open-source rebuild of
Notepad++ for Linux. It uses the same Scintilla editing engine and the same layout:
tabs, syntax colours for dozens of languages, find and replace with regular expressions across open
files, macros, bookmarks, a document map, and conversion between encodings and line endings
(Windows CRLF / Unix LF).

Open it from the desktop icon, from the Rescue Toolkit (entry **E**), or by double-clicking any text
file. Notepad++ plugins are Windows-only and do not load. If a build could not download Notepad Next,
the icon offers to fetch it (needs internet) or opens Geany instead.

## Screenshots

| Desktop | Rescue Toolkit menu | Self-test |
|---|---|---|
| ![Desktop](docs/screenshots/desktop.png) | ![Toolkit menu](docs/screenshots/toolkit-menu.png) | ![Self-test](docs/screenshots/self-test.png) |

## Quick start

1. **Download** the ISO from [Releases](https://github.com/esoheil-afk/rescue-usb/releases/latest) and
   check it against its `.sha256` file.
   If the release has `.part0`, `.part1` files instead of one ISO, join them first (the command is in
   the release notes).
2. **Install [Ventoy](https://www.ventoy.net)** on a USB stick (16 GB or more, with Secure Boot support
   ticked in Ventoy's options) and copy the ISO onto it. Optionally add a Windows PE image such as
   Hiren's BootCD PE for the Windows-only jobs.
3. **Boot** the PC from the stick (usually F12, F11, F8 or Esc at power-on) and pick
   `rescue-linux-...iso`. Secure Boot can stay on. The first time on each PC with Secure Boot,
   Ventoy shows a blue "Verification failed" screen: choose **Enroll key from disk**, open
   `VTOYEFI`, pick `ENROLL_THIS_KEY_IN_MOKMANAGER.cer`, confirm, and reboot. This is a one-time step.
4. The **Rescue Toolkit** opens by itself. Start with **T Self-test** to see what works on that PC.
5. **Once online, update the virus signatures** (menu 2, Update). The ClamAV database (a few
   hundred MB) is not inside the ISO; it is saved on the stick and reused after that.

**Requirements:** a 64-bit Intel or AMD PC (UEFI or legacy BIOS). ARM PCs and Apple Silicon Macs
can't boot it. Menus are in English with a US keyboard layout.

**Updating the stick:** download the new ISO from Releases, copy it onto the stick and delete the old
one. Reports, virus signatures and settings on the stick are kept.
Sticks made from build-2026.12.12-4 or an older ISO do not check the signature of the online scripts
(only their SHA256 hashes): download the new ISO to get the signature check.

To keep reports and virus signatures on the stick, create an empty file named `RESCUE-USB.tag` in
the stick's root, or run [`windows/Prepare-RescueStick.ps1`](windows/README.md), which does it for you.

## Compared with Hiren's BootCD PE

Hiren's BootCD PE is excellent, actively maintained, and this project borrows its idea. Rescue Linux
is not meant to replace it: it is another option, built on Linux, that is lighter on memory and
does not have to load a whole Windows image before the desktop appears. Pick whichever suits the job: one stick can hold both.

| | Hiren's BootCD PE | Rescue Linux |
|---|---|---|
| Base | Windows 11 PE (v2.0.0, released 10 December 2026; [changelog](https://www.hirensbootcd.org/changelog/)) | Ubuntu 26.04 LTS |
| ISO size and memory | 3.86 GB; 4 GB RAM or more | About 2.1 GB; about 0.7 GB RAM in use at the desktop |
| Updates | New releases from the Hiren's team ([download page](https://www.hirensbootcd.org/download/)) | Rebuilt automatically every month from the latest Ubuntu packages |
| Startup | Windows PE copies its whole system image into RAM before the desktop appears | Reads from the stick as needed |
| Network and Wi-Fi drivers | Large built-in driver set (storage incl. NVMe, RAID and Intel RST, network, Wi-Fi, graphics, sound); your own drivers go in the CustomDrivers folder on the stick | Built into the Linux kernel and linux-firmware, updated monthly; phone USB tethering works too |
| Windows-only tools (SFC, DISM, chkdsk) | Yes | No: use a Windows PE image from the same stick ([`windows/`](windows/README.md)) |
| Repairs Linux installs | Limited | Yes |
| Kubernetes and cloud CLIs | No | Yes |
| Build | Free download | Open source build script: rebuild or change it yourself |

**Tool by tool:** every program on Hiren's BootCD PE v2.0.0 next to its Rescue USB counterpart, with
what is the same, what is only partly covered and what needs Windows PE:
**[Hiren's BootCD PE and Rescue USB, tool by tool →](docs/HIRENS-COMPARISON.md)**

## Similar projects

Rescue disks are an old and friendly field, and these projects are all worth knowing. Pick the one
that fits the job:

| Project | Best at | Pick it when |
|---|---|---|
| [Hiren's BootCD PE](https://www.hirensbootcd.org/) | A familiar Windows PE desktop with Windows tools | You need SFC, DISM, chkdsk or Windows-only programs |
| [SystemRescue](https://www.system-rescue.org/) | A lean, well-maintained Linux toolkit for administrators | You are comfortable on the command line and want a small, proven system |
| [MediCat USB](https://medicatusb.com/) | A large Ventoy collection of many rescue images | You want many separate tools and images on one stick |
| [Rescatux](https://www.supergrubdisk.org/rescatux/) | Simple wizards for boot and password problems | The only problem is GRUB, the boot loader or a lost password |
| [Clonezilla](https://clonezilla.org/), [GParted Live](https://gparted.org/livecd.php) | One job each: imaging, partitioning | You need only that one job (both are included here too) |
| [Parted Magic](https://partedmagic.com/) | A polished, paid disk toolkit with support | You want a commercial product with support |
| **Rescue USB** (this) | Guided Windows and Linux repair from a current Linux, with reports | You fix other people's PCs and want one up-to-date stick that explains itself |

## Project status

Early and actively tested. It boots in UEFI with Secure Boot and in legacy BIOS, and runs on a real
laptop (Wi-Fi included). Some tools have only been checked in a VM so far:
[ROADMAP.md](ROADMAP.md) lists what is verified, what isn't, and what comes next. Reports from
real hardware help most: run the self-test and attach `selftest.txt` to an
[issue](https://github.com/esoheil-afk/rescue-usb/issues/new/choose).

**Be careful:** some tools change or erase disks (partitioning, password reset, secure erase).
Each of them asks first, but back up anything important before repairing a disk.

## Repository

| Path | What |
|---|---|
| [`linux/`](linux/README.md) | The Rescue Linux ISO build (`sudo ./linux/build.sh` on Ubuntu/Debian) |
| [`windows/`](windows/README.md) | Add-ons for a PhoenixPE (Windows PE) build, and the stick preparation script |
| [`scripts/`](scripts/README.md) | Online repair scripts and their hash index |
| [`.github/workflows/build-iso.yml`](.github/workflows/build-iso.yml) | The monthly build and release |
| [`docs/TOOLS.md`](docs/TOOLS.md) | Every tool on the stick, with its Windows equivalent |
| [`ROADMAP.md`](ROADMAP.md) | Planned tools and features |

## FAQ

**Is it safe to run scripts from the internet?** The stick only lists scripts from this repository
(or sources you add yourself). It refuses the list if its signature does not match the key built
into the ISO, refuses any script whose SHA256 differs from the list, shows you the script, and asks
before running it. A source you add without a signing key is marked UNSIGNED and needs an extra
confirmation.

**Does it work on Macs?** Apple Silicon Macs can't boot it. Intel Macs may; that hasn't been tested.

**It doesn't see the PC's internal disk.** Many new laptops ship with Intel RST / VMD ("RAID On")
switched on in the BIOS, which hides NVMe disks from Linux (the self-test warns about it). It is fine
to switch it to AHCI (or turn VMD off) for the rescue session, but **switch it back to RAID/VMD before
booting Windows again**: Windows installed in RAID/VMD mode fails to start in AHCI mode
(INACCESSIBLE_BOOT_DEVICE). Ask before changing it on someone else's PC.

**Is it updated automatically?** Yes. GitHub rebuilds and publishes a new ISO on the 1st of every
month with the latest Ubuntu packages, security fixes, tools and malware rules. Online scripts update
as soon as they change here. Your stick only changes when you copy a new ISO onto it.

**How was it made?** It was designed and tested with [Claude Code](https://claude.com/claude-code),
Anthropic's AI coding tool, and is tried on real hardware by its maintainer. All of the code is here
to read.

**Can I help?** Yes, see [CONTRIBUTING.md](CONTRIBUTING.md). Hardware reports, new online scripts and
tool suggestions are all welcome.

## Versions

Releases are numbered like **1.0.1** (fixes) and **1.1.0** (new features); see the
[CHANGELOG](CHANGELOG.md) for what changed. Between versions, the newest one is rebuilt every month
with updated packages and malware rules (`1.0.1-monthly.2027.01.01`). The version is shown in the
Toolkit's title bar and in every report, so please include it when you report a problem.

## Getting help

- **Something doesn't work on your PC:** run the self-test (menu **T**) and open a
  [hardware report](https://github.com/esoheil-afk/rescue-usb/issues/new/choose) with `selftest.txt`
  attached. It is the fastest way to get a fix.
- **A bug or an idea:** [open an issue](https://github.com/esoheil-afk/rescue-usb/issues/new/choose)
  and pick the form that fits.
- **A security problem:** report it privately, see [SECURITY.md](SECURITY.md).

## License

The code in this repository (build scripts, menus, tools, online scripts and docs) is free software
under the [GNU General Public License v3.0 or later](LICENSE): use it, change it and share it, and if
you share a changed version, share its source under the same license.

The ISO also contains Ubuntu packages and downloaded tools (ClamAV, YARA rules, kubectl, helm and
others). Each keeps its own license; the YARA rules from Neo23x0 signature-base are under the
Detection Rule License 1.1.

