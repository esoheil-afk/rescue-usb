# Shared by the Windows scripts in this folder. Each script includes a copy of this file's
# functions (the stick downloads one file per script), so keep it short; make-index.sh inlines it.
# shellcheck shell=bash
source /usr/local/lib/rescue/common.sh
need_root "$@"

# pick_windows [rw|ro] -> sets WIN (mount point) and WINDEV, or exits.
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
