# Roadmap

Ideas for making Rescue USB more useful, roughly in priority order. Tick items off as they land and
note how they were tested. Suggestions welcome as GitHub Issues.

## 1. Verify what exists (real hardware first)

- [ ] Self-test report from the owner's laptop on the 2026.12.11+ image; fix what it flags
- [ ] Falkon opens from the menu and the desktop icon on real hardware
- [ ] ClamAV: menu 2 > Update downloads signatures and saves them to the stick; a scan finds EICAR
- [ ] `rescue-get-extras` with real internet (k9s, helm, kubectx, stern, RustDesk, Notepad Next, netboot.xyz)
- [ ] BitLocker unlock with a recovery key; password reset with chntpw on a test Windows
- [ ] Online scripts (`scripts/win-*.sh`) on a test Windows disk
- [ ] `Prepare-RescueStick.ps1` on a real stick; PhoenixPE add-ons in PEBakery
- [ ] Windows PE in a VM (`rescue-winpe-vm`) on a real PC: the 12 checks in CLAUDE.md's hardware test checklist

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

## 2d. Burn-in and benchmark: done (Dec 2026), needs a real-hardware check

`rescue-burnin`, `rescue-benchmark`, s-tui, stressapptest, glmark2, vkmark, sysbench, fio are in the image
(menu 6). Still to do: verify on real hardware (temperature sensors, GPU load with a real driver,
NVIDIA proprietary-driver temperatures are not read). Optional later: Unigine Superposition as an
on-demand download (proprietary, large, never bundled).

## 2e. Remaining gaps against Hiren's BootCD PE (see docs/HIRENS-COMPARISON.md)

- Orca screen reader (about 20 MB; Hiren's has NVDA and Narrator)
- Point-and-click offline registry editor (today: chntpw text mode, hivexregedit)
- BCD store viewer/editor for the Windows boot menu (like EasyBCD/BOOTICE)
- Mac (APFS) disks: Ubuntu 26.04 does not package apfs-fuse, so it is not included. Packaged
  options to weigh: `libfsapfs-utils` (`fsapfsmount`, read-only FUSE, about 3 MB, also opens
  encrypted volumes with the password) or `apfs-dkms` (kernel module; needs DKMS and kernel headers
  on the image). rescue-detect and rescue-backup would then list APFS volumes
- VeraCrypt and Firefox as downloads on first use (Brave done the same way, menu 7); optional DMDE download (licence forbids bundling)

## 2f. Security tools pipeline (proposed Dec 2026)

Already in the image: ClamAV, YARA + signature-base, offline Autoruns report, hash lookup, chkrootkit,
rkhunter, unhide, lynis, Wireshark, nmap. Next, in priority order:

- [ ] **Windows event log hunting: Hayabusa and/or Chainsaw** (Rust, GitHub releases, extras.sh).
  Scan the offline PC's `.evtx` logs with Sigma rules: new admin accounts, cleared logs, remote
  logons, PowerShell abuse, Defender turned off. Answers "was this PC hacked, and when?". `rescue-evtx`
  wraps it and writes an HTML/CSV timeline to the report folder. About 10-20 MB each.
- [ ] **Browser and network hijack check** (`rescue-winhijack`, our own script): offline listing of
  Chrome/Edge/Firefox extensions with their permissions, changed home pages and search engines,
  the `hosts` file, proxy and DNS settings in the registry, rogue root certificates. The classic
  "my browser is full of ads" job. Pairs with the planned `win-hosts-reset` script.
- [ ] **Vulnerable and malicious drivers** (LOLDrivers list, loldrivers.io): hash every driver in
  `System32\drivers` and flag known-bad ones. Adds a check to `rescue-winautoruns`.
- [ ] **Loki-RS IOC scanner** (Neo23x0, GitHub release): file-name, hash and YARA IOC scan with the
  signature-base we already ship, plus a cleaner report than raw YARA output.
- [ ] **Triage collection** (`rescue-triage`, like KAPE): copy event logs, registry hives, prefetch,
  scheduled tasks, browser histories and the autoruns report to the stick in one zip, for a
  second opinion or a professional.
- [ ] **Ransomware helper**: identify the family from a ransom note and a sample encrypted file's
  extension, then point to the matching free decryptor on No More Ransom (decryptors themselves
  are Windows programs: run them from PhoenixPE).
- [ ] **Second-opinion scanner ISOs** on the Ventoy stick: `Prepare-RescueStick.ps1` offers to
  download Kaspersky Rescue Disk / ESET SysRescue (free, the user's own download, not bundled).
- Later: Volatility 3 (memory images), Plaso timelines. Heavy and expert-only.

## 3. Online scripts to write (`scripts/`, no ISO rebuild needed)

- [x] ~~`win-product-key`~~: built in as `rescue-winkey` (menu 3)
- [x] ~~`win-driver-export`~~: built in as `rescue-driverexport` (menu 3)
- [ ] `win-safe-mode`: make the next Windows boot go into Safe Mode (offline BCD edit)
- [ ] `win-disable-startup-item`: turn off one entry from the `rescue-winautoruns` report
- [ ] `win-hosts-reset`: restore a clean Windows `hosts` file (malware often redirects sites there)
- [ ] `linux-reset-password`: reset a user's password on an installed Linux (chroot)

## 4. Bigger features

- [x] Windows PE in a VM (`rescue-winpe-vm`, Dec 2026): SFC/DISM/chkdsk without a reboot. Needs the
  real-hardware checks in CLAUDE.md's hardware test checklist

- [ ] Ventoy persistence file, so Wi-Fi passwords and settings survive a reboot
- [ ] Graphical launcher (yad) alongside the text menu, for people who prefer clicking
- [ ] "Send report" button: upload the self-test report as a GitHub Issue (needs a token; opt-in)
- [ ] Keyboard layout and language picker at boot
- [ ] Smaller "lite" ISO without Kubernetes and forensics tools, for 4 GB sticks
