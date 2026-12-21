# Rescue Linux: a Linux-based alternative to Hiren's BootCD PE

Hiren's BootCD PE (v2.0.0, released 10 December 2026, on a Windows 11 PE base) is the Windows PE
choice; this is the Linux one, and one Ventoy stick can hold both. It is built
on **Ubuntu 26.04 LTS** (Linux kernel 7.0). It boots on any x64 PC, UEFI or BIOS, with Secure
Boot on (using Ubuntu's Microsoft-signed shim). It repairs and scans both **Windows and Linux**
installs while they are offline.

- **Desktop:** XFCE with auto-login. The **Rescue Center** window opens on its own (dark, categories, tiles, search). Each tile runs an entry of the **Rescue Toolkit** text menu (`sudo rescue`), and each entry is also a `rescue-*` command.
- **Drivers:** the kernel plus `linux-firmware` cover almost every wired, Wi-Fi and USB network adapter and phone USB tethering, with nothing to load by hand. The main gap is Broadcom BCM43xx Wi-Fi, which needs a proprietary driver.
- **Rebuilding:** run one script, `build.sh`, whenever the tools go stale.

## What replaces what

| Hiren's category | In Rescue Linux | Command / menu |
|---|---|---|
| Antivirus | ClamAV (updates at boot when online, copy kept on the stick for offline PCs), YARA with ~750 signature-base rule files, ClamTk | `rescue-scan --quick/--full`, menu 2 |
| Antivirus (online scanners like Trend Micro HouseCall) | Hash lookup of every startup file: CIRCL hashlookup (no key) and VirusTotal (free key). Files never leave the PC | `rescue-hashcheck` |
| Security: Autoruns | Offline startup report: Run keys (machine and each user), Winlogon, AppInit_DLLs, IFEO debuggers, services and drivers, scheduled tasks, Startup folders, with hash, signer and red flags | `rescue-winautoruns` |
| Linux rootkits | chkrootkit offline, preload, UID 0 users, SSH keys, cron, unpackaged systemd units, changed binaries, debsums | `rescue-linuxcheck` |
| BitLocker | Unlock with the recovery key (cryptsetup, dislocker fallback) | `rescue-bitlocker` |
| Password | Clear, unlock, or make admin a local Windows account (chntpw); Linux `passwd` via chroot | `rescue-winpass`, `rescue-chroot` |
| Registry | Offline registry editor (chntpw), hivex tools, RegRipper | `rescue-winpass --registry` |
| Windows PE in a VM | Starts PhoenixPE from the stick in QEMU/KVM with the Windows disk attached, for SFC, DISM and chkdsk without a reboot | `rescue-winpe-vm` |
| Windows Recovery: boot | Restore Windows UEFI boot files and the firmware entry | `rescue-winboot` |
| Linux boot | Chroot with LUKS/RAID/LVM/ZFS/Btrfs handled, GRUB and initramfs rebuilt automatically | `rescue-chroot --repair-boot` |
| Backup | User folders and browser profiles to an external disk; Clonezilla / partclone / fsarchiver images | `rescue-backup`, menu 5 |
| Hard disk tools | SMART/NVMe health, GParted, GNOME Disks, ddrescue for failing disks, fsck for every FS, nwipe | `rescue-diskhealth`, `rescue-ddrescue`, `rescue-fsck` |
| Recovery | TestDisk, PhotoRec, foremost, scalpel, ext4magic, Sleuth Kit, Guymager | menu 5 |
| Testing | Memtest86+ (boot menu), memtester, stress-ng, sensors, HardInfo2, CPU-X, inxi | menu 6 |
| Network | NetworkManager (Wi-Fi/wired/mobile), Falkon browser, Brave (menu 7, downloads on first use), nmap, Wireshark, mtr, iperf3, FileZilla, rclone, SMB | menu 1 |
| Text editing | Notepad Next (Notepad++ rebuild, fetched at build time; default for text files), Geany, Mousepad, Meld, GHex | menu E, desktop icon, `notepadnext` |
| Remote | SSH server, x11vnc screen sharing, Remmina RDP/VNC client, RustDesk (fetched online) | menu 1 |
| Utility launcher from the web | netboot.xyz (boots dozens of tools from the internet): `rescue-get-extras` saves `netboot.xyz.iso` on the stick for the Ventoy menu. Plus **your own script toolbox** with SHA256 checking | `rescue-online`, menu 7 |
| New: Kubernetes / cloud | kubectl, k9s, kubectx/kubens, stern, helm included in GitHub releases (`rescue-get-extras` fetches any that are missing); ansible, ssh, rclone | menu 9, `rescue-get-extras` |

**What still needs PhoenixPE (Windows-native):** SFC/DISM, a real `chkdsk /f`, `bcdboot` to rebuild
a missing BCD store, and the Windows-engine scanners (Emsisoft, Microsoft Safety Scanner). Keep both
ISOs on the same Ventoy stick.

## The stick

Everything goes on one Ventoy stick:

```
<Ventoy stick>
├── rescue-linux-YYYY.MM.DD-amd64.iso   this image
├── PhoenixPE-YYYY-MM-DD.iso            Windows-native repair (earlier kit)
├── netboot.xyz.iso                     optional: saved by rescue-get-extras when online
├── RESCUE-USB.tag                      marker: tools find the stick by this file
├── online-sources.conf                 optional: your script toolbox indexes
├── clamav-db/                          filled automatically after the first online update
├── Rescue-Reports/                     every scan and report, one folder per job
└── Tools/                              Windows kit (Safety Scanner etc.)
```

`Prepare-RescueStick.ps1` from the Windows kit creates `RESCUE-USB.tag` and `Tools/`, and copies
this ISO with `-LinuxIso <path>` (or just copy it onto the stick). If the tools can't write to the stick, reports go to
`/var/tmp/rescue-reports`, and the menu shows where.

## The desktop

- **Look:** dark Arc-Dark theme, Papirus-Dark icons with green folders, a charcoal wallpaper with a
  dark-green accent, and a matching dark boot menu (green highlight bar) and dark text menus.

- **Desktop icons** for the common jobs: Rescue Center, Rescue Toolkit (the text menu), Self-Test, Malware Scan,
  Windows Startup Items, Windows Password, BitLocker Unlock, Disk Health, Rescue Reports, GParted,
  Disks, ClamTk, Falkon, network settings, terminal, Kubernetes shell. Each tool icon opens in its
  own terminal window and stays open until you press Enter.
- **System info panel** at the top right (conky, like BGInfo on Hiren's): model, boot mode and
  Secure Boot, CPU and temperature, memory, each network card with its address and Wi-Fi network,
  internet status, and the disks.
- Dark theme (Arc-Dark, Papirus icons) and the Rescue Linux wallpaper (`art/make-wallpaper.py`).
- Graphical programs started from the text menus run detached, with their messages in
  `/tmp/rescue-gui-<program>.log` instead of on top of the menu.

## Self-test: finding what doesn't work on a PC

`rescue-selftest` (Self-Test icon, or **T** in the menu) checks boot mode, graphics driver,
network cards and missing firmware, Wi-Fi, internet and the download sites the tools use, disks
(including Intel RST/VMD mode hiding NVMe drives: switching to AHCI is fine for the rescue session,
but switch back to RAID/VMD before booting Windows, or it fails with INACCESSIBLE_BOOT_DEVICE), SMART health, installed Windows/Linux,
whether the stick is writable, every tool, ClamAV (with an EICAR test) and YARA, failed services,
and this boot's errors. It prints PASS/WARN/FAIL lines and saves one report:
`Rescue-Reports/<date>-<host>/selftest.txt` on the stick, and always
`/var/tmp/rescue-selftest-latest.txt`. Serial numbers, MAC addresses and Wi-Fi names are removed.
It changes nothing on the PC's disks. If the stick is read-only, `rescue-selftest-copy` copies the
reports to a second USB drive, or open Falkon and attach the file wherever it needs to go.

## A malware job, start to finish

1. Boot Rescue Linux from Ventoy. In menu 1, connect to Wi-Fi or plug in a cable.
2. Menu 8 lists disks and installed systems. If the drive is BitLocker-encrypted, run Menu 3 → BitLocker first.
3. Menu 5 → back up user files to an external disk if the data matters.
4. Menu 2 → **update**, then **autoruns** (startup items), **hashes** (online lookup), then **quick** scan. Do a **full** scan if anything turns up.
5. ClamAV hits can go to `quarantine.7z` (password `infected`) in the report folder. YARA hits and flagged startup items need a person to look at them. YARA also flags admin and hacking tools, which aren't always malicious.
6. For Windows: finish in PhoenixPE (Autoruns to disable entries, SFC/DISM), then boot Windows and run Defender.

## Online script toolbox

`rescue-online` runs scripts from indexes you host, for example in a GitHub repo you control. It
only lists indexes named in `online-sources.conf` on the stick (or `/etc/rescue/online-sources.conf`
in the image). None are enabled by default. Each index line is `name|url|sha256|description`.
A script whose hash doesn't match is refused, and you read it before it runs as root. Update a
script by committing it and its new hash; no rebuild is needed.

## Building

On any Ubuntu/Debian x64 machine with about 25 GB free (as root):

```
apt-get install debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools dosfstools
sudo ./build.sh                      # everything: about 30-60 minutes
sudo ./build.sh overlay squash iso   # after changing only the toolkit scripts
```

- `config/packages.list` holds the Ubuntu packages. A name that's no longer in the archive is reported and skipped.
- `config/extras.sh` fetches the tools that aren't in Ubuntu. It also ships in the image as `rescue-get-extras`.
- `overlay/` holds the toolkit and desktop settings, copied into the image.

The ISO and its `.sha256` file go to `out/`.

## Status of this build

See `out/BUILD-NOTES.txt` for what was included, what couldn't be fetched, and what was tested.
