# Credits and thanks

Rescue USB is mostly other people's work. This repository adds menus, guided scripts, reports and a
build that ties everything together; the tools that actually scan, repair and recover were written
by the projects below, most of them by volunteers, over many years. Thank you.

If you find one of these tools useful, the best thanks is to support it directly: report bugs to it,
contribute to it, or donate if it takes donations.

Each tool keeps its own license. On the running stick, `/usr/share/doc/<package>/copyright` has the
details for every Ubuntu package.

## The idea

| Project | Thanks for |
|---|---|
| [Hiren's BootCD PE](https://www.hirensbootcd.org/) | The idea of one stick with a menu of rescue tools, and two decades of showing how useful that is. See [how the two compare](docs/HIRENS-COMPARISON.md) |
| [SystemRescue](https://www.system-rescue.org/), [Rescatux](https://www.supergrubdisk.org/rescatux/), [MediCat USB](https://medicatusb.com/), [Parted Magic](https://partedmagic.com/) | Showing how a Linux rescue disk can be done well |
| [Notepad++](https://notepad-plus-plus.org/) | The editor that Notepad Next brings to Linux |

## The foundation

| Project | What it does here |
|---|---|
| [Ubuntu](https://ubuntu.com/) and [Debian](https://www.debian.org/) | The whole base system and almost every package, rebuilt monthly from their archives |
| [Linux kernel](https://www.kernel.org/) and linux-firmware | Drivers for nearly every Wi-Fi chip, network card and disk controller |
| [Ventoy](https://www.ventoy.net/) | Boots this ISO, and others next to it, from one stick |
| [GRUB](https://www.gnu.org/software/grub/), shim, [Memtest86+](https://www.memtest.org/) | Boot menu, Secure Boot, memory test |
| [Xfce](https://www.xfce.org/), [Conky](https://github.com/brndnmtthws/conky), newt (`whiptail`) | Desktop, status panel, and the text menus of the Rescue Toolkit |

## Malware scanning

| Project | What it does here |
|---|---|
| [ClamAV](https://www.clamav.net/) | Virus scanner and its signature database |
| [YARA](https://virustotal.github.io/yara/) | Pattern-matching engine for malware rules |
| [signature-base](https://github.com/Neo23x0/signature-base) by Florian Roth | The YARA rules the stick scans with (Detection Rule License 1.1) |
| [CIRCL hashlookup](https://www.circl.lu/services/hashlookup/), [VirusTotal](https://www.virustotal.com/) | Online lookup of file hashes (files never leave the PC) |
| chkrootkit, [rkhunter](https://rkhunter.sourceforge.net/), unhide, [Lynis](https://cisofy.com/lynis/) | Rootkit checks and audits for installed Linux systems |
| ClamTk | The graphical ClamAV front end |

## Windows recovery

| Project | What it does here |
|---|---|
| chntpw by Petter Nordahl-Hagen | Offline Windows password reset and registry editing |
| [hivex](https://libguestfs.org/hivex.3.html) (libguestfs) | Reading the offline Windows registry, used by most of the Windows menu |
| [RegRipper](https://github.com/keydet89/RegRipper3.0) by Harlan Carvey | Registry reports |
| [dislocker](https://github.com/Aorimn/dislocker), [cryptsetup](https://gitlab.com/cryptsetup/cryptsetup) | BitLocker unlock with the recovery key |
| [ntfs-3g](https://github.com/tuxera/ntfs-3g) | Reading and writing NTFS |
| [pefile](https://github.com/erocarrera/pefile), osslsigncode | Reading Windows program files and their signatures |

## Disks and data recovery

| Project | What it does here |
|---|---|
| [TestDisk and PhotoRec](https://www.cgsecurity.org/) by Christophe Grenier | Lost partitions, undelete, file carving |
| [GNU ddrescue](https://www.gnu.org/software/ddrescue/) | Copying failing disks |
| [Clonezilla](https://clonezilla.org/) and partclone | Disk imaging and cloning |
| [GParted](https://gparted.org/), GNOME Disks | Partitioning |
| [smartmontools](https://www.smartmontools.org/), nvme-cli, GSmartControl | Disk health |
| [nwipe](https://github.com/martijnvanbrummelen/nwipe) | Secure erase |
| [FSearch](https://github.com/cboxdoerfer/fsearch), QDirStat, ncdu, Sleuth Kit, foremost, scalpel, ext4magic | Finding files, disk usage, forensics |

## Hardware testing

| Project | What it does here |
|---|---|
| [stress-ng](https://github.com/ColinIanKing/stress-ng), stressapptest, memtester | CPU and memory load for the burn-in test |
| [s-tui](https://github.com/amanusk/s-tui), lm-sensors, inxi, lshw, HardInfo2, CPU-X | Temperatures, clocks and hardware reports |
| [glmark2](https://github.com/glmark2/glmark2), vkmark, sysbench, [fio](https://github.com/axboe/fio) | Benchmarks |

## Network, remote help and everyday tools

| Project | What it does here |
|---|---|
| [NetworkManager](https://networkmanager.dev/) | Wi-Fi, wired and mobile connections |
| [Nmap](https://nmap.org/), [Wireshark](https://www.wireshark.org/), mtr, iperf3, netdiscover | Network tools |
| [RustDesk](https://rustdesk.com/), x11vnc, Remmina, OpenSSH | Remote help |
| [Falkon](https://www.falkon.org/) (KDE), [Brave](https://brave.com/) | Web browsers |
| [Notepad Next](https://github.com/dail8859/NotepadNext) by Justin Dailey, built on [Scintilla](https://www.scintilla.org/) | The Notepad++ look-alike editor |
| Geany, Mousepad, Meld, GHex, [PuTTY](https://www.chiark.greenend.org.uk/~sgtatham/putty/), 7-Zip, KeePassXC | Everyday editing, comparing, terminals, archives and passwords |
| [netboot.xyz](https://netboot.xyz/) | Booting more tools from the internet |
| [kubectl](https://kubernetes.io/), [Helm](https://helm.sh/), [k9s](https://k9scli.io/), [kubectx](https://github.com/ahmetb/kubectx), [stern](https://github.com/stern/stern), Ansible, rclone | Cloud and Kubernetes shell |

## The Windows side

| Project | What it does here |
|---|---|
| [PhoenixPE](https://github.com/PhoenixPE/PhoenixPE) and [PEBakery](https://github.com/pebakery/pebakery) | Building the Windows PE image that shares the stick |
| Microsoft Safety Scanner | The Windows-engine scanner in the PhoenixPE add-ons |

## Building this project

The menus, scripts and docs were designed and tested with
[Claude Code](https://claude.com/claude-code), Anthropic's AI coding tool, and tried on real
hardware by the maintainer. Builds run on [GitHub Actions](https://github.com/features/actions).

Missing someone? Please [open an issue](https://github.com/esoheil-afk/rescue-usb/issues/new/choose)
or a pull request: we would like every project here to get its due.
