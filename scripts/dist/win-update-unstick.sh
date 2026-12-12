#!/usr/bin/env bash
# Menu: Fix stuck Windows updates / update boot loop
# Fix Windows stuck on "Working on updates" / "Undoing changes" / update boot loops (Windows offline).
#
# The cleaner fix is Microsoft's own: boot PhoenixPE and run
#     DISM /Image:C:\ /Cleanup-Image /RevertPendingActions
# (C: being the Windows drive as PhoenixPE sees it). Use this script when that is not possible.
#
# What it does, after backing up the COMPONENTS registry hive:
#  - renames Windows\WinSxS\pending.xml (the queued update actions) to pending.xml.rescue-<date>
#  - removes the values PendingXmlIdentifier, NextQueueEntryIndex and AdvancedInstallersNeedResolving
#    from the COMPONENTS hive. They point at pending.xml; renaming the file but leaving them can make
#    Windows fail to boot (0xc0000034) or retry the same update.
#  - empties Windows\SoftwareDistribution\Download (Windows downloads updates again)
# Undo: rename pending.xml.rescue-* back and copy COMPONENTS.rescue-<date>.bak over COMPONENTS.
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
stamp="$(date +%Y%m%d-%H%M)"
px="$(ipath "$WIN" 'Windows\WinSxS\pending.xml')"
comp="$(ipath "$WIN" 'Windows\System32\config\COMPONENTS')"
dl="$(ipath "$WIN" 'Windows\SoftwareDistribution\Download')"
msg="Windows on $WINDEV:\n\n"
msg+="Microsoft's own fix (from PhoenixPE) is safer when it works:\n  DISM /Image:C:\\ /Cleanup-Image /RevertPendingActions\n\n"
[ -n "$px" ] && msg+="- pending.xml found: will be renamed and its COMPONENTS registry entries removed (hive backed up first)\n" \
             || msg+="- no pending.xml (no queued update actions)\n"
[ -n "$dl" ] && msg+="- update downloads: $(du -sh "$dl" 2>/dev/null | cut -f1), will be emptied\n"
confirm "$msg\nContinue?" || exit 0
if [ -n "$px" ]; then
  [ -n "$comp" ] || die "The COMPONENTS hive was not found; pending.xml was left alone. Use DISM from PhoenixPE."
  cp -p "$comp" "$comp.rescue-$stamp.bak" || die "Could not back up the COMPONENTS hive; nothing was changed."
  # Deleting a value that is not there is harmless, so always run it.
  printf 'Windows Registry Editor Version 5.00\n\n[\\]\n"PendingXmlIdentifier"=-\n"NextQueueEntryIndex"=-\n"AdvancedInstallersNeedResolving"=-\n' \
    | hivexregedit --merge "$comp" || die "Editing COMPONENTS failed; pending.xml was left alone (backup: $comp.rescue-$stamp.bak)."
  echo "Removed the pending-update entries from COMPONENTS (backup: $comp.rescue-$stamp.bak)"
  mv -v "$px" "$px.rescue-$stamp"
fi
[ -n "$dl" ] && find "$dl" -mindepth 1 -delete && echo "Emptied $dl"
sync
say "Done. Boot Windows; if updates still fail, run Windows Update again so it downloads fresh files."
