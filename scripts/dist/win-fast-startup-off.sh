#!/usr/bin/env bash
# Menu: Turn off Fast Startup, clear hibernation
# Turn off Windows Fast Startup / clear hibernation so the rescue tools can write to the disk.
# WARNING: anything left open in a hibernated Windows session is lost (like pulling the plug).
# Sets HKLM\SYSTEM\...\Session Manager\Power\HiberbootEnabled = 0 in the control set Windows
# uses (Select\Current) and in ControlSet001/002, so it stays off.
source /usr/local/lib/rescue/common.sh
need_root "$@"

pick_windows() {
  local mode="${1:-ro}" dev mp
  dev="$(pick_part "Which partition holds Windows? (the large NTFS one)" 'ntfs')" || exit 0
  mp="$RESCUE_MNT/$(basename "$dev")"
  mountpoint -q "$mp" && umount "$mp" 2>/dev/null   # may be mounted read-only by another tool
  mp="$(mount_part "$dev" "$mode")" || die "Could not mount $dev."
  is_windows_root "$mp" || { umount "$mp"; die "$dev does not contain Windows (no Windows\\System32\\config)."; }
  if [ "$mode" = rw ] && ! touch "$mp/.rescue-write-test" 2>/dev/null; then
    umount "$mp"
    die "Windows is hibernated or used Fast Startup, so its disk is read-only. Run the script 'win-fast-startup-off' first, or shut Windows down with Shift + Shut down."
  fi
  rm -f "$mp/.rescue-write-test"
  # shellcheck disable=SC2034  # not every script uses both
  WIN="$mp" WINDEV="$dev"
}

confirm() { whiptail --title "$RESCUE_TITLE" --yesno "$1" 14 72; }
dev="$(pick_part "Which partition holds Windows? (the large NTFS one)" 'ntfs')" || exit 0
mp="$RESCUE_MNT/$(basename "$dev")"
mountpoint -q "$mp" && umount "$mp"
mkdir -p "$mp"
confirm "Clear hibernation on $dev and turn off Fast Startup?\n\nIf Windows was hibernated (not shut down), unsaved work in open programs is lost. A normal Fast Startup shutdown loses nothing." || exit 0
ntfs-3g -o remove_hiberfile,rw "$dev" "$mp" || die "Could not mount $dev read-write (BitLocker? Unlock it first with rescue-bitlocker)."
is_windows_root "$mp" || { umount "$mp"; die "$dev does not contain Windows."; }
sys="$(ipath "$mp" 'Windows\System32\config\SYSTEM')"
cp -p "$sys" "$sys.rescue-$(date +%Y%m%d-%H%M).bak" || { umount "$mp"; die "Could not back up the SYSTEM hive."; }
cur="$(hivexget "$sys" Select Current 2>/dev/null)"
sets=(); [[ "$cur" =~ ^[0-9]+$ ]] && sets+=("$(printf 'ControlSet%03d' "$cur")")
for cs in ControlSet001 ControlSet002; do [[ " ${sets[*]} " == *" $cs "* ]] || sets+=("$cs"); done
n=0
for cs in "${sets[@]}"; do
  hivexget "$sys" "$cs\\Control\\Session Manager\\Power" >/dev/null 2>&1 || continue
  printf 'Windows Registry Editor Version 5.00\n\n[\\%s\\Control\\Session Manager\\Power]\n"HiberbootEnabled"=dword:00000000\n' "$cs" \
    | hivexregedit --merge "$sys" --prefix 'HKEY_LOCAL_MACHINE\SYSTEM' || continue
  # Read it back: count it only if the value really is 0 now.
  [ "$(hivexget "$sys" "$cs\\Control\\Session Manager\\Power" HiberbootEnabled 2>/dev/null)" = 0 ] && n=$((n+1)) && echo "HiberbootEnabled=0 in $cs"
done
sync; umount "$mp"
[ $n -gt 0 ] && say "Fast Startup is off and hibernation cleared. The disk can now be repaired and written to." \
             || warn "Hibernation cleared, but the Power key was not found; Fast Startup may turn on again."
