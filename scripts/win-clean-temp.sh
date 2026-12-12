#!/usr/bin/env bash
# Menu: Empty Windows and user temp folders
# Free space on an offline Windows: empties Windows\Temp, each user's AppData\Local\Temp,
# the Internet cache folders and Windows Error Reporting queues. Documents are never touched.
#@LIB@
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
