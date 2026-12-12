#!/usr/bin/env bash
# Menu: Fix stuck Windows updates / update boot loop
# Fix Windows stuck on "Working on updates" / "Undoing changes" / update boot loops (Windows offline).
#  - renames Windows\WinSxS\pending.xml (the queued update actions) to pending.xml.rescue-<date>
#  - empties Windows\SoftwareDistribution\Download (Windows downloads updates again)
# Nothing is deleted except downloaded update files. Undo: rename pending.xml.rescue-* back.
#@LIB@
pick_windows rw
stamp="$(date +%Y%m%d-%H%M)"
px="$(ipath "$WIN" 'Windows\WinSxS\pending.xml')"
dl="$(ipath "$WIN" 'Windows\SoftwareDistribution\Download')"
msg="Windows on $WINDEV:\n\n"
[ -n "$px" ] && msg+="- pending.xml found: will be renamed (stops the update loop)\n" || msg+="- no pending.xml (no queued update actions)\n"
[ -n "$dl" ] && msg+="- update downloads: $(du -sh "$dl" 2>/dev/null | cut -f1), will be emptied\n"
confirm "$msg\nContinue?" || exit 0
[ -n "$px" ] && mv -v "$px" "$px.rescue-$stamp"
[ -n "$dl" ] && find "$dl" -mindepth 1 -delete && echo "Emptied $dl"
sync
say "Done. Boot Windows; if updates still fail, run Windows Update again so it downloads fresh files."
