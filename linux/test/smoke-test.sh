#!/usr/bin/env bash
# Quick pass/fail check of a built ISO. The release workflow runs it before publishing.
#   1. The ISO has a BIOS and a UEFI El Torito boot entry and the boot files they need.
#   2. The live file system contains the Rescue Toolkit and the key tools, and the public key for
#      the online scripts (/etc/rescue/online-scripts.pub). When run from the repository, the
#      repository's signed scripts/index.txt must verify with the key read out of the ISO.
#   3. The ISO's own kernel and initrd boot in QEMU, BIOS machine, up to the graphical desktop
#      target (seen on a serial console). Uses KVM when /dev/kvm is usable, else slow emulation.
# It does not show the GRUB menu working: boot-test.sh takes screenshots for that.
# Usage: smoke-test.sh <iso> [minutes to wait for the boot, default 20]
# Needs xorriso, squashfs-tools (4.4 or newer) and qemu-system-x86; no root, nothing is mounted.
set -euo pipefail
ISO="$(realpath "$1")"; MIN="${2:-20}"
T="$(mktemp -d)"; Q=""
cleanup() { [ -n "$Q" ] && kill "$Q" 2>/dev/null; rm -rf "$T"; }
trap cleanup EXIT
fail() { echo "SMOKE TEST FAILED: $*" >&2; [ -f "$T/serial.log" ] && { echo "--- last serial output:"; tail -40 "$T/serial.log"; } >&2; exit 1; }
pass() { echo "ok: $*"; }

# 1. Boot records and files
et="$(xorriso -indev "$ISO" -report_el_torito plain 2>/dev/null)"
[[ "$et" =~ El\ Torito\ boot\ img\ :\ +1\ +BIOS ]] || fail "no BIOS El Torito boot entry"
[[ "$et" =~ El\ Torito\ boot\ img\ :\ +2\ +UEFI ]] || fail "no UEFI El Torito boot entry"
pass "BIOS and UEFI boot entries"
lsiso="$(xorriso -indev "$ISO" -find / -type f 2>/dev/null)"
for f in casper/vmlinuz casper/initrd casper/filesystem.squashfs boot/grub/grub.cfg boot/grub/bios.img \
         EFI/boot/bootx64.efi EFI/boot/grubx64.efi; do
  [[ "$lsiso" == *"'/$f'"* ]] || fail "missing /$f"
done
mkdir -p "$T/iso/casper"
xorriso -osirrox on -indev "$ISO" -extract /casper/vmlinuz "$T/iso/casper/vmlinuz" \
        -extract /casper/initrd "$T/iso/casper/initrd" >/dev/null 2>&1 || fail "could not read the kernel and initrd"
pass "boot files"

# 2. Live file system contents, read in place: the squashfs starts at its block (LBA) in the ISO.
lba="$(xorriso -indev "$ISO" -find /casper/filesystem.squashfs -exec report_lba -- 2>/dev/null |
       awk -F' *, *' '/^File data lba/{print $2; exit}')"
[[ "$lba" =~ ^[0-9]+$ ]] || fail "could not locate the live file system in the ISO"
ls="$(unsquashfs -o $((lba * 2048)) -l "$ISO" 2>/dev/null)"
for f in usr/local/bin/rescue usr/local/lib/rescue/common.sh usr/local/bin/rescue-scan usr/bin/clamscan \
         usr/bin/minisign usr/sbin/chntpw usr/bin/ddrescue usr/bin/testdisk usr/sbin/gparted usr/sbin/nwipe \
         usr/bin/hivexregedit usr/bin/dislocker usr/sbin/cryptsetup usr/bin/7z etc/rescue-version \
         etc/rescue/online-scripts.pub usr/local/bin/rescue-whynoboot usr/local/bin/rescue-center usr/lib/casper/casper-md5check \
         usr/local/bin/rescue-winpe-vm usr/bin/qemu-system-x86_64 usr/share/OVMF/OVMF_CODE_4M.fd \
         usr/share/OVMF/OVMF_VARS_4M.fd \
         etc/systemd/system/multi-user.target.wants/rescue-stickcheck.service; do
  [[ "$ls" == *"squashfs-root/$f"$'\n'* ]] || fail "live system lacks /$f"
done
pass "key programs present"
# PC Wi-Fi and Bluetooth firmware must survive any size trim (Qualcomm ath10k/11k/12k and qca
# Bluetooth, Intel iwlwifi, Realtek rtw88/rtw89, MediaTek).
for d in ath10k ath11k ath12k qca intel/iwlwifi rtw88 rtw89 mediatek; do
  [[ "$ls" == *"squashfs-root/usr/lib/firmware/$d/"* ]] || fail "live system lacks Wi-Fi/Bluetooth firmware /usr/lib/firmware/$d"
done
pass "Wi-Fi and Bluetooth firmware present"

# The online-scripts public key inside the ISO must be the key the published index is signed with,
# or every stick made from this ISO refuses the online scripts.
unsquashfs -o $((lba * 2048)) -cat "$ISO" etc/rescue/online-scripts.pub >"$T/iso.pub" 2>/dev/null && [ -s "$T/iso.pub" ] ||
  fail "could not read /etc/rescue/online-scripts.pub from the ISO"
R="$(cd "$(dirname "$0")/../.." && pwd)"
if [ -s "$R/scripts/index.txt" ] && [ -s "$R/scripts/index.txt.minisig" ] && command -v minisign >/dev/null; then
  minisign -Vq -p "$T/iso.pub" -m "$R/scripts/index.txt" -x "$R/scripts/index.txt.minisig" ||
    fail "scripts/index.txt does not verify with the public key inside the ISO: sticks would refuse the online scripts"
  pass "online-scripts key present; the repository's index verifies with it"
else
  pass "online-scripts key present (index not checked: run from the repository with minisign installed)"
fi

# Boot menu theme files (config/grub-theme, fonts made by build.sh).
for f in theme.txt background.png logo.png select_c.png menu_c.png dejavu-sans-16.pf2 dejavu-sans-mono-14.pf2; do
  [[ "$lsiso" == *"'/boot/grub/themes/rescue/$f'"* ]] || fail "boot menu theme lacks /boot/grub/themes/rescue/$f"
done
pass "boot menu theme present"

# No missing icons: every Rescue Center tile and every launcher in the app menu (the desktop icons
# are copies of these) must name an icon the desktop can find: Papirus-Dark, Papirus, hicolor,
# Adwaita or /usr/share/pixmaps, or an absolute path inside the image.
icons="$(sed -nE 's#^squashfs-root/usr/share/icons/(Papirus|Papirus-Dark|hicolor|Adwaita)/[^/]+/[^/]+/([^/]+)\.(svg|png)$#\2#p;
                  s#^squashfs-root/usr/share/pixmaps/([^/]+)\.(svg|png|xpm)$#\1#p' <<<"$ls" | sort -u)"
has_icon() {  # a name, an absolute path, or a file name with extension in /usr/share/pixmaps
  [[ "$1" == /* ]] && { [[ "$ls" == *"squashfs-root$1"$'\n'* ]]; return; }
  [[ "$1" == *.* ]] && [[ "$ls" == *"squashfs-root/usr/share/pixmaps/$1"$'\n'* ]] && return 0
  grep -qxF "$1" <<<"$icons"
}
unsquashfs -o $((lba * 2048)) -q -n -d "$T/apps" "$ISO" usr/share/applications usr/local/lib/rescue/center-tiles.tsv \
  usr/local/bin/rescue-center >/dev/null 2>&1 || fail "could not read the app launchers from the ISO"
missing=()
for d in "$T"/apps/usr/share/applications/*.desktop; do
  i="$(sed -n 's/^Icon=//p' "$d" | head -1)"
  [ -n "$i" ] && ! has_icon "$i" && missing+=("$(basename "$d"): $i")
done
while IFS=$'\t' read -r cat _ _ _ i _; do
  [[ -z "$cat" || "$cat" == \#* ]] && continue
  has_icon "$i" || missing+=("Rescue Center tile: $i")
done <"$T/apps/usr/local/lib/rescue/center-tiles.tsv"
for i in $(sed -nE 's/^    \("[a-z]+", "[^"]+", "([^"]+)".*/\1/p' "$T/apps/usr/local/bin/rescue-center") rescue-center; do
  has_icon "$i" || missing+=("Rescue Center sidebar: $i")
done
[ ${#missing[@]} -eq 0 ] || fail "icons not found: ${missing[*]}"
pass "every launcher and Rescue Center tile has its icon ($(ls "$T"/apps/usr/share/applications/*.desktop | wc -l) launchers)"
# Every tile runs an entry the text menu has (repository check, no ISO needed).
if [ -x "$(dirname "$0")/check-menus.sh" ]; then
  "$(dirname "$0")/check-menus.sh" >/dev/null || fail "Rescue Center tiles and text menu disagree: run linux/test/check-menus.sh"
  pass "Rescue Center tiles match the text menu"
fi

# 3. Kernel boot to the graphical target
accel=tcg; [ -w /dev/kvm ] && accel=kvm
echo "Booting with $accel (up to $MIN minutes)..."
: >"$T/serial.log"
qemu-system-x86_64 -machine pc -accel "$accel" -m 4096 -smp 2 -display none -no-reboot \
  -kernel "$T/iso/casper/vmlinuz" -initrd "$T/iso/casper/initrd" \
  -append "boot=casper console=ttyS0,115200 systemd.show_status=1 panic=10 ---" \
  -drive file="$ISO",media=cdrom,readonly=on -netdev user,id=n0 -device e1000,netdev=n0 \
  -serial file:"$T/serial.log" &
Q=$!
end=$(( $(date +%s) + MIN * 60 ))
while [ "$(date +%s)" -lt "$end" ]; do
  kill -0 "$Q" 2>/dev/null || fail "QEMU stopped (kernel panic or reboot)"
  log="$(tr -d '\r' <"$T/serial.log" 2>/dev/null || true)"
  [[ "$log" == *"Kernel panic"* ]] && fail "kernel panic"
  [[ "$log" == *"(initramfs)"* ]] && fail "dropped to the initramfs shell: the live system was not found"
  if [[ "$log" =~ Reached\ target.*[Gg]raphical ]]; then
    pass "booted to the graphical target in $(( MIN * 60 - (end - $(date +%s)) )) s"
    exit 0
  fi
  sleep 10
done
fail "no graphical target within $MIN minutes"
