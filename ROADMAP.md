# Roadmap

Ideas for making Rescue USB more useful, roughly in priority order. Tick items off as they land and
note how they were tested. Suggestions welcome as GitHub Issues.

## 1. Verify what exists (real hardware first)

- [ ] Self-test report from the owner's laptop on the 2026.12.11+ image; fix what it flags
- [ ] Falkon opens from the menu and the desktop icon on real hardware
- [ ] ClamAV: menu 2 > Update downloads signatures and saves them to the stick; a scan finds EICAR
- [ ] `rescue-get-extras` with real internet (k9s, helm, kubectx, stern, RustDesk, netboot.xyz)
- [ ] BitLocker unlock with a recovery key; password reset with chntpw on a test Windows
- [ ] Online scripts (`scripts/win-*.sh`) on a test Windows disk
- [ ] `Prepare-RescueStick.ps1` on a real stick; PhoenixPE add-ons in PEBakery

## 2. Well-known utilities to add (Ubuntu packages unless noted)

People reach for these by name; each is a one-line change to `linux/config/packages.list` plus a
menu entry or desktop icon where it helps.

| Tool | Why | Source |
|---|---|---|
| Firefox | The browser everyone knows; Falkon is lighter but less familiar | Mozilla's APT repo (`packages.mozilla.org`), not the snap |
| BleachBit | Cleanup of caches and temp files, familiar to CCleaner users | `bleachbit` |
| FSearch | Instant file-name search, like "Everything" on Windows | `fsearch` |
| speedtest-cli | Quick internet speed check | `speedtest-cli` |
| FreeRDP | Command-line RDP client (Remmina with RDP is already in) | `freerdp3-x11` |
| Flameshot | Annotated screenshots to send back with problem reports | `flameshot` |
| Boot-Repair | One-click GRUB/Linux boot repair GUI | Launchpad PPA `yannubuntu/boot-repair` (extras.sh) |
| VeraCrypt | Open VeraCrypt/TrueCrypt volumes | veracrypt.fr .deb, signature-checked (extras.sh) |
| Rescuezilla | Point-and-click disk imaging (Clonezilla compatible) | GitHub release .deb (extras.sh) |

Already included and worth advertising in the menus: nmap, mtr, iperf3, Wireshark, tcpdump,
Remmina (RDP/VNC), GParted, GNOME Disks, GSmartControl, TestDisk/PhotoRec, ddrescue, Clonezilla,
qdirstat, KeePassXC, HardInfo2, CPU-X, stress-ng, Memtest86+.

## 2b. "Recuva-style" undelete (requested)

Recuva is Windows-only freeware whose licence does not allow bundling, so it can't go in the Linux
image. Plan:

- [ ] **`rescue-undelete`** (menu + desktop icon): pick an NTFS partition, list deleted files **with their
  names, folders and a recoverable %** (ntfsundelete, already in the image; the % plays the part of
  Recuva's colours), filter by name/type/date, restore the chosen ones to *another* drive.
  Fall back to TestDisk's NTFS/FAT/exFAT undelete, then PhotoRec for formatted disks.
- [ ] **QPhotoRec** (PhotoRec with a GUI): not packaged by Ubuntu; fetch CGSecurity's static build in
  `extras.sh` with a checksum.
- [ ] **Recuva on the Windows side:** `Prepare-RescueStick.ps1` downloads the official portable
  Recuva into `Tools\` on the stick (the user's own download, not redistributed by us); a PhoenixPE
  shortcut runs it.
- [ ] Optional download: **DMDE** free edition (Linux GUI, NTFS, RAID; free for non-commercial use,
  4,000 files per folder per run). User-initiated via `rescue-get-extras dmde`, never bundled.
- Not planned: Disk Drill, R-Studio, Recoverit, Stellar, DiskGenius, Data Rescue (paid or
  Windows/Mac only; free tiers capped at 100 MB to 1 GB).

Already in the image for this job: TestDisk, PhotoRec, ntfsundelete, Sleuth Kit (`fls`,
`tsk_recover`), foremost, scalpel, ext4magic.

## 2c. Guided "Extend Windows C:" helper

- [ ] Menu entry that checks the PC first (BitLocker off, no hibernation/Fast Startup, laptop on
  power, a recent backup reminder), shows the current layout, then opens GParted on that disk.
  Guide for doing it by hand: [docs/guides/extend-windows-c-drive.md](docs/guides/extend-windows-c-drive.md)

## 2d. Burn-in and benchmark ("gamer" stress test, requested)

Already on the stick: stress-ng (CPU), memtester (RAM), hardinfo2 / CPU-X (info), lm-sensors.
Add (all in Ubuntu 26.04, small; watch the 2 GiB ISO limit):

- **s-tui**: terminal graphs of CPU load, clock, temperature and power while stressing (like HWiNFO + Prime95 together).
- **glmark2-x11** and **vkmark**: OpenGL and Vulkan GPU benchmarks with a score (like 3DMark / FurMark, lighter).
- **sysbench**: CPU and RAM speed scores.
- **fio**: disk read/write speed (like CrystalDiskMark).
- **stressapptest**: Google's RAM stress test, catches flaky memory under load.
- **`rescue-burnin`**: one menu entry. Pick 10 / 30 / 60 minutes; runs CPU + RAM + GPU stress together, logs
  temperatures and clock throttling every few seconds, then writes `burnin.txt` to the stick with PASS/FAIL
  (errors, max temperature, throttling) and the benchmark scores.
- Optional download only (proprietary, large, never bundled): Unigine Superposition / Heaven.
- Not available for Linux live use: Geekbench (paid), Prime95/mprime (not in Ubuntu), Phoronix Test Suite (not in 26.04).

## 3. Online scripts to write (`scripts/`, no ISO rebuild needed)

- [ ] `win-product-key`: show the Windows product key from the firmware (MSDM table) and the registry
- [ ] `win-driver-export`: copy third-party drivers from the offline DriverStore to the stick
- [ ] `win-safe-mode`: make the next Windows boot go into Safe Mode (offline BCD edit)
- [ ] `win-disable-startup-item`: turn off one entry from the `rescue-winautoruns` report
- [ ] `win-hosts-reset`: restore a clean Windows `hosts` file (malware often redirects sites there)
- [ ] `linux-reset-password`: reset a user's password on an installed Linux (chroot)

## 4. Bigger features

- [ ] Ventoy persistence file, so Wi-Fi passwords and settings survive a reboot
- [ ] Graphical launcher (yad) alongside the text menu, for people who prefer clicking
- [ ] "Send report" button: upload the self-test report as a GitHub Issue (needs a token; opt-in)
- [ ] Keyboard layout and language picker at boot
- [ ] Smaller "lite" ISO without Kubernetes and forensics tools, for 4 GB sticks
