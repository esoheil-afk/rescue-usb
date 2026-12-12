#!/usr/bin/env bash
# Menu: Turn off Fast Startup, clear hibernation
# Turn off Windows Fast Startup / clear hibernation so the rescue tools can write to the disk.
# WARNING: anything left open in a hibernated Windows session is lost (like pulling the plug).
# Sets HKLM\SYSTEM\...\Session Manager\Power\HiberbootEnabled = 0 so it stays off.
#@LIB@
dev="$(pick_part "Which partition holds Windows? (the large NTFS one)" 'ntfs')" || exit 0
mp="$RESCUE_MNT/$(basename "$dev")"
mountpoint -q "$mp" && umount "$mp"
mkdir -p "$mp"
confirm "Clear hibernation on $dev and turn off Fast Startup?\n\nIf Windows was hibernated (not shut down), unsaved work in open programs is lost. A normal Fast Startup shutdown loses nothing." || exit 0
ntfs-3g -o remove_hiberfile,rw "$dev" "$mp" || die "Could not mount $dev read-write (BitLocker? Unlock it first with rescue-bitlocker)."
is_windows_root "$mp" || { umount "$mp"; die "$dev does not contain Windows."; }
sys="$(ipath "$mp" 'Windows\System32\config\SYSTEM')"
cp -p "$sys" "$sys.rescue-$(date +%Y%m%d-%H%M).bak"
n=0
for cs in ControlSet001 ControlSet002; do
  hivexget "$sys" "$cs\\Control\\Session Manager\\Power" >/dev/null 2>&1 || continue
  printf 'Windows Registry Editor Version 5.00\n\n[\\%s\\Control\\Session Manager\\Power]\n"HiberbootEnabled"=dword:00000000\n' "$cs" \
    | hivexregedit --merge "$sys" --prefix 'HKEY_LOCAL_MACHINE\SYSTEM' && n=$((n+1))
done
sync; umount "$mp"
[ $n -gt 0 ] && say "Fast Startup is off and hibernation cleared. The disk can now be repaired and written to." \
             || warn "Hibernation cleared, but the Power key was not found; Fast Startup may turn on again."
