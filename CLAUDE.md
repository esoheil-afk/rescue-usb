# CLAUDE.md: briefing for working on this repository

Rescue USB is a Ventoy stick that repairs and cleans Windows and Linux PCs while their own OS is
offline: a Linux alternative to Hiren's BootCD PE. The owner uses it hands-on and reports back with photos
of the screen and self-test reports. They are not a Linux developer: explain in plain language,
give Windows commands for PowerShell (not cmd syntax), and put steps in numbered lists.

## Layout

| Path | What |
|---|---|
| `linux/` | **Rescue Linux** ISO: Ubuntu 26.04 LTS (resolute) live image, XFCE, casper boot |
| `linux/build.sh` | Builder. Stages: `bootstrap packages extras overlay squash iso`; each can be rerun alone (`sudo ./build.sh overlay squash iso`). Env: `WORK`, `OUT`, `MIRROR`, `EXTRAS` |
| `linux/config/packages.list` | Ubuntu packages. Missing names are skipped and listed in `BUILD-NOTES.txt` |
| `linux/config/must-have.list` | Packages the menus depend on: the build fails if one is missing. Add a package here when a menu entry needs it |
| `linux/config/extras.sh` | Non-archive tools (kubectl k9s kubectx stern helm rustdesk notepadnext yara_rules netbootxyz clamav_db; brave only on request). Runs at build time and on the stick as `rescue-get-extras` |
| `linux/config/grub.cfg`, `grub-bios-stub.cfg` | Boot menu. UEFI uses Ubuntu's signed shim+GRUB (Secure Boot works); BIOS uses a grub-mkstandalone core image |
| `linux/overlay/` | Files copied over the image: `usr/local/bin/rescue*` tools, `usr/local/lib/rescue/common.sh` helpers, desktop files, conky panel, NetworkManager/xfconf overrides |
| `linux/test/` | QEMU test harnesses (see Testing) |
| `linux/art/make-wallpaper.py` | Draws the wallpaper (Pillow) |
| `windows/` | PhoenixPE (WinPE) add-ons: Microsoft Safety Scanner script, BitLocker CLI, `Prepare-RescueStick.ps1` (fills the Ventoy stick) |
| `scripts/` | Online scripts the stick downloads on demand. Edit `win-*.sh`, run `scripts/make-index.sh`, commit `dist/` + `index.txt` + `index.txt.minisig`. The index is signed with the owner's minisign key, which only the owner has: Claude cannot sign it, so ask the owner to (steps in `scripts/README.md`). `scripts/check-signature.sh` must pass: the workflow runs it first and builds nothing otherwise |
| `docs/screenshots/` | README images, GitHub social preview, logo |
| `.github/workflows/build-iso.yml` | Builds the ISO on GitHub Actions, publishes a Release. Triggers: Run workflow button, `v*` tags, monthly cron (1st, 06:17 UTC). Pushing to `main` does NOT build. Keeps the 3 newest `build-*` releases and re-enables itself so the schedule survives 60 quiet days |
| `ROADMAP.md` | Feature ideas and known gaps, in priority order |

## How the pieces fit

- `rescue` is the whiptail main menu (the "Rescue Toolkit"); every entry is also a standalone
  `rescue-*` command. Each submenu's entries live in an `act_<menu>` function, and
  `rescue --run <menu> <entry>` runs one entry and returns.
- `rescue-center` (Python + GTK 3, already in the image) is the graphical start window, opened at
  login by `session-setup.sh` (XDG autostart); if it fails at once, the text menu opens instead. Its
  tiles are listed in `usr/local/lib/rescue/center-tiles.tsv`, and each one runs `rescue --run`
  (in `rescue-term` for terminal tools), so the two menus never run different commands. Add a tool
  to the text menu first, then give it a tile; `linux/test/check-menus.sh` checks they agree, and the
  smoke test checks every tile and app launcher has its icon. Tiles of tools that can erase data
  carry risk `erase` (8th column): amber, a confirmation in the window, and Enter in the search box
  never starts them; `check-menus.sh` has the list of such entries and fails if one is not marked.
- The stick is found by the marker file `RESCUE-USB.tag` in its root (`report_dir` in `common.sh`).
  Reports go to `<stick>/Rescue-Reports/<date_HHMM>-<PC name>/` (one per session), else `/var/tmp/rescue-reports`.
- `rescue-selftest` checks everything and writes `selftest.txt`: ask the owner for it first when
  something misbehaves on their hardware. It scrubs serials, MACs and SSIDs.
- Online scripts: `rescue-online` reads sources from `<stick>/online-sources.conf`, else
  `/etc/rescue/online-sources.conf` (points at this repo's `scripts/index.txt`). The index must carry
  a valid minisign signature for the source's key (this repo's key: `/etc/rescue/online-scripts.pub`);
  a source without a key is UNSIGNED and needs an extra confirmation. Scripts must match the SHA256
  in the index and its optional minimum version, are shown to the user, and run as root only after
  confirmation.
- Stick and reports: `stick_dir` (cached in `/run/rescue-stick`) is the stick root; `new_report <file>
  [<Windows or Linux root>]` gives one folder per session, named after the PC. Never use `report_dir/..`.
- Disks: `base_disks`, `same_disk`, `on_stick` in `common.sh` follow LVM/LUKS/RAID down to the real
  disks (`lsblk -r`: without it lsblk draws tree characters into the names). `esp_candidates`,
  `smart_problems`, `ntfs_state`, `fast_startup` and `battery_health` are shared by winboot, diskhealth,
  whynoboot, winpe-vm and the self-test: reuse them rather than parse smartctl or sysfs again. Any tool that writes must refuse the stick, and warn or refuse when source and target share a disk.

## Rules and gotchas learned the hard way

- **Graphical programs from the text menu:** start them with `gui <cmd>` (as the desktop user) or
  `gui_root <cmd>` from `common.sh`, never `cmd &`. Their output otherwise prints over the whiptail
  menu, and `sudo -u` alone loses the session bus.
- **whiptail menu items** must fit the box: keep `tag + description` under about 62 characters for a
  78-wide menu, or whiptail draws the list outside its frame. Use the `wt` wrapper in `rescue`
  (clears the screen first).
- **NetworkManager:** Ubuntu's `/usr/lib/NetworkManager/conf.d/10-globally-managed-devices.conf`
  leaves wired Ethernet unmanaged; the overlay shadows it with an empty file. Keep that.
- **Session bus** needs `dbus-user-session` (without it there is no `/run/user/<uid>/bus`).
- **xfdesktop's default wallpaper** path is `/usr/share/xfce4/backdrops/xubuntu-wallpaper.png`; the
  overlay symlinks it to ours. Desktop icons are marked trusted by `gio set ... metadata::xfce-exe-checksum`.
- **Read-only mounts:** `mount_part dev ro` uses `noload`/`norecovery`/`nologreplay` so Linux
  journals are not replayed; asking for `rw` on a partition already mounted read-only remounts it.
  Tools that only look must unmount what they mounted (see `rescue-detect`).
- **NTFS:** mount read-only unless writing is the point (`mount_part dev ro`). Fast Startup or
  hibernation makes NTFS read-only; `scripts/win-fast-startup-off.sh` clears it (with consent).
- **Ventoy** may hold the stick's data partition; `report_dir` also tries `/dev/mapper` devices.
- **Package checks under `pipefail`:** do not use `cmd | grep -q` (SIGPIPE makes it fail). Capture to
  a variable and test with `[[ =~ ]]`, as `build.sh` does.
- **Shell scripts:** `bash -n` and `shellcheck -S warning` before committing.
- **Boot menu theme** (`config/grub-theme`, images from `art/make-grub-theme.py`, fonts made by
  `build.sh` from DejaVu): with Secure Boot on, Ubuntu's signed GRUB refuses font files ("prohibited
  by secure boot policy"), so `grub.cfg` loads them only when `$lockdown` is not `y`; the theme then
  uses GRUB's built-in font. The signed UEFI GRUB has gfxterm/gfxmenu/png built in but no module
  folder (`insmod all_video` only works in BIOS mode). GRUB script has no `&&`: a line with it is a
  syntax error that silently drops the whole block. The BIOS image needs `gfxmenu png font` in
  `--install-modules`. Test all three modes with `boot-test.sh` after any change.
- **papirus-folders under sudo** (build.sh) looks up `$SUDO_USER` inside the image; on GitHub that is
  `runner`, who does not exist there, and the script stops silently. build.sh unsets `SUDO_*` for it.
  A build in the sandbox runs as root without sudo and does not show this.
- **whiptail colours** come from `NEWT_COLORS` in `common.sh` (dark, green accent); only the 16
  console colour names work.
- **casper 26.04 has no `integrity-check` boot option.** `casper-md5check.service` checks
  `/cdrom/md5sum.txt` after every boot in the background and writes `/run/casper-md5check.json`
  (`fsck.mode=skip` turns it off). The boot entry "Check this stick for errors" masks it and runs
  the same checker on tty2 (`rescue-stickcheck.service`, `rescue.checkstick` on the kernel line).
- ISO size: 1,805,877,248 bytes in release build-2026.12.14-8 (14 Dec 2026, after the firmware,
  headers, icon and apt-list trim, with firmware-sof-signed; Notepad Next kept), about 342 MB under
  the 2 GiB asset cap. With QEMU + OVMF for rescue-winpe-vm: 1,824,985,088 bytes (branch build
  50726692201, 21 Dec 2026; +19.1 MB), about 323 MB under the cap.
  Before the trim: 2,128,435,200 bytes (build-2026.12.13-6). Check the size before adding anything; a
  bigger ISO gets split into parts the owner has to join.
- **rescue-winpe-vm and OVMF boot order:** the Windows disk has no `bootindex`, only the PE CD
  has `bootindex=0`, with `-boot strict=on` and a fresh copy of `OVMF_VARS_4M.fd` per run. Tested:
  OVMF then never falls through to the Windows disk (it stops in its UEFI shell instead), so Windows
  itself can never boot inside the VM. Use `ovmf-generic`, not `ovmf` (that pulls AMD SEV and Intel
  TDX builds). The build deletes `qemu-system-i386`. Keep the safety order in `main()`: unmount all,
  NTFS state, Fast Startup, udev hide rule, recheck nothing is mounted, then QEMU; sync before "done".
- **Firmware and kernel are listed part by part** in `packages.list`: `linux-image-generic` (no
  headers) and `linux-firmware-minimal` plus the PC firmware packages, leaving out qualcomm-misc,
  mellanox-spectrum and marvell-prestera. Do not put back `linux-generic` or `linux-firmware`: they
  pull those in again (about 290 MB in the ISO). `must-have.list` and the smoke test guard the PC Wi-Fi,
  Bluetooth and graphics firmware; `firmware-sof-signed` (Intel laptop audio) is a must-have too. The image has no apt package lists: anything that installs on
  the stick runs `apt-get update` first.
- Release assets are capped at 2 GiB; the workflow splits a bigger ISO. The ClamAV database is
  left out of the image for that reason; the stick downloads it (menu 2 > Update).

## Releasing a version

- Versions are `vMAJOR.MINOR.PATCH` git tags (fix = PATCH, new tool/feature = MINOR). Add the changes
  under a new heading in `CHANGELOG.md`, commit, then `git tag v1.0.1 && git push origin v1.0.1`.
  The tag push builds the ISO and publishes release `v1.0.1`; tagged releases are never pruned.
- Monthly/manual builds take the newest tag plus `-monthly.<date>` and are released as
  `build-<version>-<run>` (only the 3 newest are kept). `VERSION` reaches `build.sh` from the
  workflow and ends up in `/etc/rescue-version`, the menu title, GRUB and all reports.

## Testing

- `linux/test/vm-selftest.sh <iso> <outdir>`: boots with Secure Boot plus a fake stick, opens
  Falkon from the Rescue Center (type-to-search + Enter), runs the self-test, and pulls `Rescue-Reports` off the stick image. Read the
  screenshots in `<outdir>`. About 25 minutes without KVM.
- `linux/test/boot-test.sh <iso> sb|uefi|bios <outdir> <seconds> [interval]`: boot screenshots only.
- `linux/test/check-menus.sh`: every Rescue Center tile runs an entry the text menu has (and lists
  text-menu entries with no tile). No ISO needed; the smoke test runs it too.
- `linux/test/smoke-test.sh <iso> [minutes]`: pass/fail. El Torito entries, boot files, key programs
  in the squashfs (read in place, nothing mounted), then the ISO's kernel boots in QEMU to the
  graphical target on a serial console. It also reads `/etc/rescue/online-scripts.pub` out of the ISO
  and checks that the repository's `scripts/index.txt` verifies with it. The workflow runs it (with
  KVM) before publishing.
- Claude Code cloud sandboxes have no KVM (slow TCG emulation) and block many download hosts
  (go.microsoft.com, database.clamav.net, get.helm.sh, GitHub release assets...). GitHub Actions
  can reach them, so judge `extras` from a real build's `BUILD-NOTES.txt` (in the Release notes),
  not from a sandbox build.
- QtWebEngine (Falkon) does not show a window within 5 minutes under TCG; that is not proof of a bug.

## Verified vs not yet verified (update this list)

Verified in QEMU: UEFI Secure Boot and BIOS boot, desktop/icons/conky/wallpaper, wired DHCP,
session bus, self-test writing to a FAT stick, YARA rules compile and catch EICAR, winautoruns on a
fake tree, rescue-detect on an NTFS image, script index download + hash check.
Verified in the sandbox (Dec 2026 review fixes): mount_part ro/rw switching and `ro,noload` on an
ext4 image; quarantine + restore with paths and odd file names (7z); session report folder renamed
after the PC; rsync exclusion of odd names and the error code; hivexregedit `--prefix` merge really
writes (on a built SYSTEM hive) and deleting COMPONENTS root values; minisign sign/verify/tamper
and the version comparison; Ctrl+C now stops the stress test; Prepare-RescueStick old-ISO warning
logic (pwsh on Linux); smoke-test.sh on a December ISO (all checks, desktop target in 140 s under TCG).
Verified in GitHub Actions (build-2026.12.13-6, 13 Dec 2026): the signature check passes with the
owner's key (3F0FF72711D2CBEF, minisign 0.12 signature verified by 0.11 on the runner and 0.12 as
in the ISO); smoke test with KVM: all checks, the ISO's key verifies the index, desktop target in 20 s;
extras checksums: kubectx and stern (checksums.txt), Notepad Next (GitHub digest), netboot.xyz
(published sums) all OK; YARA rules have no published checksum (recorded); no package missing.
Verified in the sandbox (round 2, Dec 2026): rescue-whynoboot on a loop-device GPT disk with an
NTFS Windows tree (missing BCD, pending.xml, low space, ESP on the same disk, unmounts only what it
mounted); smart_problems on recorded healthy/failing SATA and NVMe smartctl output; battery_health
on a fake /sys/class/power_supply (Wh and Ah batteries, mouse battery skipped, 45% wear flagged);
casper-md5check's real binary and JSON on a folder with damaged files (stickcheck result text);
Prepare-RescueStick.ps1 Windows 11 block in pwsh (match, mismatch, missing hash).
Verified in QEMU (UEFI, round 2): the published ISO remastered with this branch's overlay: GRUB
More tools > "Check this stick for errors" boots, runs the check on tty2, names the damaged file,
saves stickcheck.txt and offers desktop/restart/power off. The published ISO's own md5sum.txt
matches all 13 listed files (a real build passes).
Verified in GitHub Actions (branch build 49184598150, 14 Dec 2026): the trimmed image builds with
no package missing, ISO 1,794,416,640 bytes; smoke test with KVM: boot entries, key programs,
Wi-Fi/Bluetooth firmware folders, index key, desktop target in 20 s; extras checksums all OK.
Verified by the owner on a real laptop (Dec 2026): boots, Wi-Fi driver works, menu runs.
Verified in the sandbox (rescue-winpe-vm, Dec 2026; TCG, no KVM; loop-device GPT disk with an ESP
and an NTFS Windows tree; a test "PE" ISO running the UEFI shell; lsblk shimmed because the sandbox
kernel has no partition tables): refusals for no PE ISO, a busy mount (lists the process), a
hibernated NTFS, Fast Startup on, Fast Startup unknown, Windows on the stick's disk, each leaving no
mount and no udev rule; `fast_startup` on real hives (ControlSet002 via Select\Current, on/off/missing);
virt and RAM messages with faked cpuinfo/meminfo; a full run: udev hide rule present while QEMU runs,
the disk opened read-write with O_DIRECT (cache=none), both ISOs opened read-only, the guest wrote a
file to the disk's ESP and got a DHCP lease through NAT (10.0.2.15), guest shutdown reported as
normal, rule removed, report saved; TERM, Ctrl+C twice and QEMU killed from outside: VM stopped
(power button, then switched off after 30 s), sync, plain "did NOT shut down normally" message,
exit code 1 or 143, rule and temp folder removed.
Verified in GitHub Actions (branch build 50726692201, 21 Dec 2026): builds with QEMU/OVMF as
must-haves, ISO 1,824,985,088 bytes; smoke test with KVM: the new tool, qemu-system-x86_64 and the
OVMF files present, all other checks, desktop target in 20 s.

Not yet verified anywhere: rescue-whynoboot on a real Windows disk (BitLocker-locked path,
efibootmgr entries, hibernated/dirty NTFS, Fast Startup hive value), battery readings on real laptops,
the Windows 11 ISO steps on Microsoft's real page (microsoft.com is blocked in the sandbox), XFS/btrfs read-only options and whether ntfs3 replays its log on a
read-only mount, rescue-winboot ESP choice and space check, rescue-chroot GRUB on LVM/LUKS/RAID (no
device-mapper in the sandbox), OneDrive placeholder detection on a real NTFS disk, rescue-backup and
rescue-ddrescue same-disk checks on real disks, the extras checksums (GitHub API and boot.netboot.xyz
are blocked in the sandbox: read STATUS.txt in a real build), the signed index on a real stick ("Index
signature OK" in menu 7), the MSERT signature check in PE, Falkon window on real hardware after the D-Bus fix, ClamAV update and
scanning, `rescue-get-extras` on real internet, BitLocker unlock, chntpw password reset, registry
hive parsing on a real Windows, `win-*` online scripts on a real Windows disk, rescue-winboot,
rescue-chroot, rescue-burnin and rescue-benchmark (tested only in a chroot without sensors, GPU or disk access), the 1.1 tools rescue-winkey, rescue-bsod, rescue-driverexport, rescue-regbackup, rescue-surfacescan (tested on fake Windows trees, generated crash dumps and an image file; the screen/keyboard test rendered on Xvfb), Prepare-RescueStick.ps1, the PhoenixPE add-ons in PEBakery,
Brave on demand (`get_brave`, brave-browser-apt-release.s3.brave.com is blocked in the sandbox), Notepad Next
(`get_notepadnext` in extras.sh: the AppImage asset name and `--appimage-extract` in the chroot were
never run, because the sandbox cannot reach other GitHub projects; check BUILD-NOTES.txt and the ISO size after the first build),
rescue-winpe-vm on real hardware (see the checklist below).

## Hardware test checklist

Ask the owner to try these on a real PC and send photos or the report. Tick them off in the
verified list above once done.

**Run Windows PE in a VM (`rescue-winpe-vm`)**, on a PC with VT-x/AMD-V and 6 GB RAM or more:

1. Self-test shows "Hardware virtualization is on"; with it switched off in the firmware settings,
   the tool shows the BIOS steps (Intel and AMD wording, "More tools > UEFI firmware settings").
2. Real KVM: the VM starts in a window under the real XFCE desktop (QEMU run as root with
   DISPLAY/XAUTHORITY), with the Ubuntu 26.04 QEMU version (tested only on QEMU 8.2).
3. The real PhoenixPE ISO boots under OVMF (and whether it shows a "Press any key to boot from
   CD" prompt that times out to the OVMF shell; the shell must never boot the Windows disk).
4. Windows PE sees the disk on the AHCI controller and gets internet through the e1000e network card.
5. `sfc /scannow /offbootdir=W:\ /offwindir=W:\Windows`, `DISM /Image:W:\ /Cleanup-Image /ScanHealth`,
   and `/RestoreHealth` with a Windows 11 ISO attached as the second DVD, on a real Windows; `chkdsk W: /f`.
6. Windows starts normally afterwards, and the report says "shut down normally".
7. The tool refuses a hibernated Windows, and one with Fast Startup on (real hive), and the
   online script win-fast-startup-off clears it.
8. Desktop auto-mount stays off while the VM runs (udisks honours `UDISKS_IGNORE`; plug in another
   USB disk to compare) and comes back afterwards; no partition of that disk shows in Thunar.
9. BitLocker: unlock in menu 3 > BitLocker, the tool checks it and locks it again, then
   `manage-bde -unlock W: -RecoveryPassword ...` works in PE.
10. Stop paths: Ctrl+C twice sends the power button (does WinPE shut down on it?), and the VM is
    switched off after 30 s if not.
11. Real partition devices (`nvme0n1p3`, `sda2`): the udev rule names and the "only one disk" check
    (the sandbox kernel has no partition tables, so lsblk was faked).
12. The writethrough fallback, on a disk that refuses O_DIRECT (could not be triggered in the sandbox).

**Release build-2026.12.21-10** (21 Dec 2026, first release with rescue-winpe-vm; ISO 1,824,980,992
bytes, SHA256 9638b86e9de4a0f5a598e6c63cdbbccc96c7f0be03833c40524be799856747cb, smoke test passed
with KVM, desktop in 20 s): the owner tests the items above with this ISO.

**Menu redesign (branch `claude/rescue-center`, not merged)**, once the look is approved:

1. The Rescue Center opens by itself at login on a real PC (and the text menu opens instead if it
   cannot start), at the PC's own screen size; tiles and text stay readable on a small laptop
   screen (1366x768) and on a 4K screen with scaling.
2. A terminal tile (e.g. Disk health) opens its terminal window and asks for no password; a window
   tile (GParted, ClamTk, Notepad Next) opens without a terminal.
3. Type-to-search and Enter; the mouse; Tab between tiles. The amber tiles (Erase a disk, Partition
   editor, Disks, Clone, Recover partitions): Enter in the search box only selects them; a click
   shows "Are you sure?" with the PC's real disks (and marks the stick), where Enter and Escape
   cancel. Erase a disk asks once more in the terminal before nwipe opens.
4. The boot menu theme on real firmware, UEFI with Secure Boot (built-in font), UEFI without it and
   BIOS/CSM (DejaVu fonts): logo, green bar, countdown; and through Ventoy (which starts the
   ISO's own GRUB).
5. Green folders in Thunar; exactly six desktop icons (Rescue Center, Self-test, Why won't Windows
   start?, Files, Reports, Terminal) with their short names; no blank icons in the app menu.
6. The dark whiptail colours on the real text console (boot menu > text console only), where the
   console font and colours differ from a terminal window.

## Working with the owner

- **Hold on main (since 21 Dec 2026):** no new features go into `main` until the owner has tested
  release build-2026.12.21-10 on real hardware (hardware test checklist above). Work on branches; do not merge.
  The menu redesign (branch `claude/rescue-center`) also waits for the owner's approval of the look.
- Commits: plain, descriptive messages. GitHub `esoheil-afk/rescue-usb` is public.
- Large files cannot be sent in chat above about 400 MiB: point the owner at GitHub Releases
  instead of splitting ISOs by hand.
- Never put the owner's personal details (name, email) in commits, issues or files.
