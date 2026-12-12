#!/usr/bin/env bash
# Menu: Empty Windows and user temp folders
# Free space on an offline Windows: empties Windows\Temp, each user's AppData\Local\Temp,
# the Internet cache folders and Windows Error Reporting queues. Documents are never touched.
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
pick_windows rw
dirs=()
add() { local p; p="$(ipath "$WIN" "$1")" && [ -d "$p" ] && dirs+=("$p"); }
add 'Windows\Temp'
add 'ProgramData\Microsoft\Windows\WER\ReportQueue'
add 'ProgramData\Microsoft\Windows\WER\ReportArchive'
for u in "$(ipath "$WIN" Users)"/*/; do
  u="${u%/}"; n="$(basename "$u")"
  add "Users\\$n\\AppData\\Local\\Temp"
  add "Users\\$n\\AppData\\Local\\Microsoft\\Windows\\INetCache"
done
[ ${#dirs[@]} -gt 0 ] || die "No temp folders found."
total="$(du -sch "${dirs[@]}" 2>/dev/null | tail -1 | cut -f1)"
confirm "Empty ${#dirs[@]} temp folders on $WINDEV?\nTotal: $total\n\n$(printf '%s\n' "${dirs[@]#$WIN/}" | head -8)" || exit 0
for d in "${dirs[@]}"; do find "$d" -mindepth 1 -delete 2>/dev/null; done
sync
say "Freed about $total. Free space now: $(df -h --output=avail "$WIN" | tail -1)"
