# Shared helpers for the rescue-* tools. Source this file; do not run it.
# shellcheck shell=bash

RESCUE_MNT=/mnt/rescue             # target partitions get mounted under here
RESCUE_TITLE="Rescue Linux $(cat /etc/rescue-version 2>/dev/null)"
# Dark whiptail dialogs with a green accent, to match the desktop (Arc-Dark) and the boot menu.
# Only the 16 console colours exist here; a NEWT_COLORS already set by the user wins.
: "${NEWT_COLORS:=root=lightgray,black roottext=green,black border=green,black window=lightgray,black
shadow=black,black title=brightgreen,black button=black,green actbutton=black,brightgreen
compactbutton=lightgray,black listbox=lightgray,black actlistbox=black,green sellistbox=lightgray,black
actsellistbox=black,green checkbox=lightgray,black actcheckbox=black,green entry=white,black
disentry=gray,black label=lightgray,black textbox=lightgray,black acttextbox=lightgray,black
helpline=gray,black emptyscale=,gray fullscale=,green}"
export NEWT_COLORS

need_root() {
  if [ "$(id -u)" -ne 0 ]; then exec sudo -E "$0" "$@"; fi
}

say()  { printf '\033[1;36m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mWARNING: %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }
pause() { read -rp "Press Enter to continue..." _; }

online() { curl -fsS --max-time 8 -o /dev/null https://www.google.com/generate_204 2>/dev/null \
           || curl -fsS --max-time 8 -o /dev/null http://archive.ubuntu.com/ 2>/dev/null; }

# --- The rescue stick and where to save reports ---------------------------------------------
# The rescue stick is marked by RESCUE-USB.tag in its root (same marker as the Windows kit).
# Looking for it can mean mounting partitions, so the answer is cached in /run for this boot
# (a "not found" answer for one minute only, in case the stick is plugged in later).
_find_stick() {
  local mp dev
  for mp in /media/*/* /mnt/stick /run/media/*/*; do
    [ -f "$mp/RESCUE-USB.tag" ] && { echo "$mp"; return; }
  done
  # Raw partitions and device-mapper devices (Ventoy 1.1 exposes its data partition as /dev/mapper/...),
  # from udev (lsblk) and from the disks themselves (blkid), since udev may not have caught up yet.
  for dev in $( { lsblk -rpno NAME,FSTYPE | awk '$2=="exfat"||$2=="vfat"||$2=="ntfs"{print $1}';
                  blkid -o device -t TYPE=exfat; blkid -o device -t TYPE=ntfs; } 2>/dev/null | awk '!seen[$0]++'); do
    [ "$(blkid -o value -s LABEL "$dev" 2>/dev/null)" = VTOYEFI ] && continue
    mkdir -p /mnt/stick
    mountpoint -q /mnt/stick && umount /mnt/stick 2>/dev/null
    # Read-only first: this loop also passes over the PC's own NTFS partitions, which must not be written.
    if mount -o ro "$dev" /mnt/stick 2>/dev/null; then
      if [ -f /mnt/stick/RESCUE-USB.tag ]; then
        mount -o remount,rw /mnt/stick 2>/dev/null; echo /mnt/stick; return
      fi
      umount /mnt/stick
    fi
  done
}

# stick_dir: the rescue stick's root folder, or nothing if it is not found.
stick_dir() {
  local c=/run/rescue-stick d
  if [ -f "$c" ]; then
    d="$(cat "$c")"
    if [ -n "$d" ] && [ -f "$d/RESCUE-USB.tag" ]; then echo "$d"; return; fi
    if [ -z "$d" ] && [ $(( $(date +%s) - $(stat -c %Y "$c") )) -lt 60 ]; then return; fi
  fi
  d="$(_find_stick)"
  echo "$d" >"$c" 2>/dev/null
  [ -n "$d" ] && echo "$d"
}

# report_dir: Rescue-Reports on the stick if it can be written, else /var/tmp/rescue-reports
# (lost at shutdown; the self-test says so).
report_dir() {
  local s d
  s="$(stick_dir)"
  if [ -n "$s" ]; then
    d="$s/Rescue-Reports"
    if mkdir -p "$d" 2>/dev/null && touch "$d/.w" 2>/dev/null; then rm -f "$d/.w"; echo "$d"; return; fi
  fi
  mkdir -p /var/tmp/rescue-reports
  echo /var/tmp/rescue-reports
}

# computer_name <root>: the name of the Windows or Linux installed under <root>, or nothing.
computer_name() {
  local r="$1" sys cur n=""
  if [ -d "$r/Windows" ] || [ -d "$r/WINDOWS" ]; then
    sys="$(ipath "$r" 'Windows\System32\config\SYSTEM')" || return 0
    cur="$(hivexget "$sys" Select Current 2>/dev/null)"; cur="${cur:-1}"
    n="$(hivexget "$sys" "$(printf 'ControlSet%03d' "$cur")\\Control\\ComputerName\\ComputerName" ComputerName 2>/dev/null)"
  elif [ -f "$r/etc/hostname" ]; then
    n="$(head -1 "$r/etc/hostname")"
  fi
  printf '%s' "$n" | tr -c 'A-Za-z0-9._-' '_' | cut -c1-40
}

# The PC's model from the firmware, used when no installed system has been opened yet.
_pc_model() {
  local v p
  v="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)"; p="$(cat /sys/class/dmi/id/product_name 2>/dev/null)"
  printf '%s %s' "${v%% *}" "$p" | tr -cs 'A-Za-z0-9._-' '-' | sed 's/^-*//; s/-*$//' | cut -c1-40
}

# new_report <file> [root] -> prints a path for a report file.
# All reports of one session (one boot) go into one folder, named after the date, the time and the
# PC: its Windows/Linux computer name when a tool passes the installed system's root, else its model.
new_report() {
  local name="$1" root="${2:-}" sess=/run/rescue-session named=/run/rescue-session-named dir pc base b
  pc=""; [ -n "$root" ] && pc="$(computer_name "$root")"
  base="$(report_dir)"; dir="$(cat "$sess" 2>/dev/null)"
  if [ -z "$dir" ] || [ "${dir%/*}" != "$base" ]; then
    rm -f "$named"
    dir="$base/$(date +%Y-%m-%d_%H%M)-${pc:-$(_pc_model)}"; dir="${dir%-}"
    [ -n "$pc" ] && : >"$named"
  elif [ -n "$pc" ] && [ ! -f "$named" ]; then
    # The real computer name is known for the first time: rename the session folder once.
    b="$(basename "$dir")"
    if mv "$dir" "$base/${b:0:15}-$pc" 2>/dev/null; then dir="$base/${b:0:15}-$pc"; fi
    : >"$named"
  fi
  mkdir -p "$dir"; echo "$dir" >"$sess" 2>/dev/null
  echo "$dir/$name"
}

# --- Which physical disk is a device on ---------------------------------------------------------
# base_disks <device>: the whole disk(s) under a partition, LUKS, LVM or RAID device.
base_disks() { lsblk -rsnpo NAME,TYPE "$1" 2>/dev/null | awk '$2=="disk"{print $1}' | sort -u; }
# same_disk <dev1> <dev2>: true if both sit on (at least one) common physical disk.
same_disk() { [ -n "$(comm -12 <(base_disks "$1") <(base_disks "$2"))" ]; }
# stick_disks: the disk(s) the rescue stick and the running live system are on.
stick_disks() {
  local d s
  s="$(stick_dir)"
  { for d in Ventoy VTOYEFI RESCUE_LINUX; do blkid -o device -t LABEL="$d"; done
    findmnt -rno SOURCE /cdrom; findmnt -rno SOURCE /run/live/medium; findmnt -rno SOURCE /isodevice
    [ -n "$s" ] && findmnt -rno SOURCE --target "$s"
  } 2>/dev/null | while read -r d; do [ -b "$d" ] && base_disks "$d"; done | sort -u
}
# on_stick <device>: true if the device is on the rescue stick's disk.
on_stick() { [ -n "$(comm -12 <(base_disks "$1") <(stick_disks))" ]; }
# esp_candidates <windows partition>: EFI system partitions, never on the rescue stick.
# One per line: "same <dev>" (on the same disk as Windows) or "other <dev>" (another disk).
esp_candidates() {
  local wdisks p t
  wdisks="$(base_disks "$1")"
  while read -r p t; do
    [ "${t,,}" = c12a7328-f81f-11d2-ba4b-00a0c93ec93b ] || continue
    on_stick "$p" && continue
    if [ -n "$(comm -12 <(base_disks "$p") <(echo "$wdisks"))" ]; then echo "same $p"; else echo "other $p"; fi
  done < <(lsblk -rpno NAME,PARTTYPE)
}
# smart_problems <disk>: one plain-English line per health problem; nothing if healthy.
# Prints "NO-SMART" if the disk gives no SMART data (USB adapters often hide it).
smart_problems() {
  local out n
  out="$(smartctl -H -A "$1" 2>&1)"
  [[ "$out" =~ (overall-health|SMART\ Health\ Status|SMART\ overall) ]] || { echo NO-SMART; return; }
  [[ "$out" =~ (FAILED|FAILING_NOW) ]] && echo "the disk's own self-assessment says FAILED"
  for a in Reallocated_Sector_Ct Current_Pending_Sector Offline_Uncorrectable Reported_Uncorrect; do
    n="$(awk -v a="$a" '$2==a{print $NF; exit}' <<<"$out")"
    [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -gt 0 ] && echo "$n ${a//_/ } (damaged areas on the disk)"
  done
  n="$(awk -F: '/^Media and Data Integrity Errors/{gsub(/[ ,]/,"",$2); print $2; exit}' <<<"$out")"
  [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -gt 0 ] && echo "$n NVMe media and data integrity errors"
  n="$(awk -F: '/^Critical Warning/{gsub(/ /,"",$2); print $2; exit}' <<<"$out")"
  [ -n "$n" ] && [ "$n" != 0x00 ] && echo "NVMe critical warning $n"
  n="$(awk -F: '/^Percentage Used/{gsub(/[ %]/,"",$2); print $2; exit}' <<<"$out")"
  [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 90 ] && echo "SSD worn out: $n% of its rated life used"
  return 0
}
# ntfs_state <device>: ok, hibernated (hibernation or Fast Startup), dirty (not shut down cleanly /
# needs chkdsk), inuse, or unknown-<code>. Uses ntfs-3g.probe; run it before mounting the partition.
ntfs_state() {
  local rc
  ntfs-3g.probe --readwrite "$1" >/dev/null 2>&1; rc=$?
  case $rc in 0) echo ok ;; 14) echo hibernated ;; 15) echo dirty ;; 16) echo inuse ;; *) echo "unknown-$rc" ;; esac
}

# --- Desktop programs ----------------------------------------------------------------------
# Start a graphical program detached from this terminal, with its output in /tmp/rescue-gui-*.log.
# (Programs started with a plain "&" print their warnings over the text menus.)
#   gui <cmd...>       as the desktop user, with that user's session bus (needed by Falkon, Disks, ClamTk)
#   gui_root <cmd...>  as root on the same display (GParted)
# fast_startup <Windows root>: "on", "off" or "unknown" (HiberbootEnabled in the control set Windows
# uses). "on" means a normal shut-down leaves the disk hibernated, so changes made from elsewhere can
# be lost or corrupt the disk when Windows starts again.
fast_startup() {
  local sys cur hb
  sys="$(ipath "$1" 'Windows\System32\config\SYSTEM')" || { echo unknown; return; }
  cur="$(hivexget "$sys" Select Current 2>/dev/null)"; [[ "$cur" =~ ^[0-9]+$ ]] || cur=1
  hb="$(hivexget "$sys" "$(printf 'ControlSet%03d' "$cur")\\Control\\Session Manager\\Power" HiberbootEnabled 2>/dev/null)"
  case "$hb" in 1) echo on ;; 0) echo off ;; *) echo unknown ;; esac
}

# battery_health: one line per laptop battery, "<wear %>|<plain-English summary>" (wear -1 if unknown),
# from /sys/class/power_supply. Wear = how much of the design capacity is lost. No output: no battery.
battery_health() {
  local d=${POWER_SUPPLY_DIR:-/sys/class/power_supply} b n design full unit cyc wear txt
  for b in "$d"/*; do
    [ "$(cat "$b/type" 2>/dev/null)" = Battery ] || continue
    [ "$(cat "$b/scope" 2>/dev/null)" = Device ] && continue   # mouse or keyboard battery
    n="$(basename "$b")"; unit=Wh
    design="$(cat "$b/energy_full_design" 2>/dev/null)"; full="$(cat "$b/energy_full" 2>/dev/null)"
    if [ -z "$design" ]; then
      unit=Ah; design="$(cat "$b/charge_full_design" 2>/dev/null)"; full="$(cat "$b/charge_full" 2>/dev/null)"
    fi
    cyc="$(cat "$b/cycle_count" 2>/dev/null)"
    txt="$n ($(cat "$b/manufacturer" 2>/dev/null | xargs) $(cat "$b/model_name" 2>/dev/null | xargs))"
    txt="${txt/ ( )/}"
    if [[ "$design" =~ ^[0-9]+$ ]] && [[ "$full" =~ ^[0-9]+$ ]] && [ "$design" -gt 0 ]; then
      wear=$(( (design - full) * 100 / design )); [ "$wear" -lt 0 ] && wear=0
      txt+=": design $(awk -v x="$design" 'BEGIN{printf "%.1f", x/1e6}') $unit, now holds $(awk -v x="$full" 'BEGIN{printf "%.1f", x/1e6}') $unit when full, wear $wear%"
    else
      wear=-1; txt+=": capacity not reported"
    fi
    if [[ "$cyc" =~ ^[0-9]+$ ]] && [ "$cyc" -gt 0 ]; then txt+=", $cyc charge cycles"; else txt+=", cycle count not reported"; fi
    echo "$wear|$txt"
  done
}

_gui_log() { echo "/tmp/rescue-gui-$(basename "$1").log"; }
gui() {
  local u="${SUDO_USER:-rescue}" uid log; log="$(_gui_log "$1")"
  [ "$u" = root ] && u=rescue
  uid="$(id -u "$u" 2>/dev/null)" || { gui_root "$@"; return; }
  if [ "$(id -u)" -eq "$uid" ]; then
    QT_LOGGING_RULES="qt.qpa.*=false" setsid -f "$@" >"$log" 2>&1 </dev/null
  else
    setsid -f sudo -u "$u" env DISPLAY="${DISPLAY:-:0}" XAUTHORITY="${XAUTHORITY:-/home/$u/.Xauthority}" \
      XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="$(session_bus "$u")" \
      QT_LOGGING_RULES="qt.qpa.*=false" "$@" >"$log" 2>&1 </dev/null
  fi
}
# session_bus <user>: the desktop session's D-Bus address, read from the running session itself
# (a per-user bus at /run/user/<uid>/bus with dbus-user-session, else whatever dbus-launch made).
session_bus() {
  local u="$1" uid pid a; uid="$(id -u "$u")"
  for pid in $(pgrep -u "$u" -x xfce4-session) $(pgrep -u "$u" -x xfdesktop); do
    a="$(tr '\0' '\n' <"/proc/$pid/environ" 2>/dev/null | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')"
    [ -n "$a" ] && { echo "$a"; return; }
  done
  echo "unix:path=/run/user/$uid/bus"
}
# as_desktop <cmd...>: run a graphical program in the foreground as the desktop user and wait for it
# (for benchmarks whose output we need). Output goes to this terminal; redirect it yourself.
as_desktop() {
  local u="${SUDO_USER:-rescue}" uid; [ "$u" = root ] && u=rescue
  uid="$(id -u "$u" 2>/dev/null)" || { DISPLAY="${DISPLAY:-:0}" "$@"; return; }
  sudo -u "$u" env DISPLAY="${DISPLAY:-:0}" XAUTHORITY="${XAUTHORITY:-/home/$u/.Xauthority}" \
    XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="$(session_bus "$u")" "$@"
}
# Hottest CPU temperature in whole degrees C (coretemp, k10temp, zenpower, ARM), else any thermal zone.
cpu_temp() {
  local h n t max=0 f
  for h in /sys/class/hwmon/hwmon*; do
    n="$(cat "$h/name" 2>/dev/null)"
    case $n in coretemp|k10temp|zenpower|cpu_thermal|acpitz) ;; *) continue ;; esac
    for f in "$h"/temp*_input; do t=$(( $(cat "$f" 2>/dev/null || echo 0) / 1000 )); [ "$t" -gt "$max" ] && max=$t; done
  done
  if [ "$max" -eq 0 ]; then
    for f in /sys/class/thermal/thermal_zone*/temp; do t=$(( $(cat "$f" 2>/dev/null || echo 0) / 1000 )); [ "$t" -gt "$max" ] && max=$t; done
  fi
  echo "$max"
}
# Graphics card temperature (amdgpu, nouveau, i915/xe when exposed), empty if unknown.
gpu_temp() {
  local h n f t max=0
  for h in /sys/class/hwmon/hwmon*; do
    n="$(cat "$h/name" 2>/dev/null)"
    case $n in amdgpu|nouveau|radeon|i915|xe) ;; *) continue ;; esac
    for f in "$h"/temp*_input; do t=$(( $(cat "$f" 2>/dev/null || echo 0) / 1000 )); [ "$t" -gt "$max" ] && max=$t; done
  done
  [ "$max" -gt 0 ] && echo "$max"
}
# Average current CPU clock in MHz.
cpu_mhz() { awk -F: '/^cpu MHz/{s+=$2;n++} END{if(n) printf "%d", s/n}' /proc/cpuinfo; }
gui_root() {
  local log; log="$(_gui_log "$1")"
  DISPLAY="${DISPLAY:-:0}" XAUTHORITY="${XAUTHORITY:-/home/${SUDO_USER:-rescue}/.Xauthority}" setsid -f "$@" >"$log" 2>&1 </dev/null
}

# --- Choosing and mounting partitions -----------------------------------------------------
fstype() { local f; f="$(lsblk -no FSTYPE "$1" 2>/dev/null | head -1)"; [ -n "$f" ] || f="$(blkid -o value -s TYPE "$1" 2>/dev/null)"; echo "$f"; }
# List partitions the user may want: skip the live system's own loop/squashfs devices.
# Output: one line per partition, TAB-separated: NAME TYPE FSTYPE SIZE LABEL.
# FSTYPE/LABEL come from udev via lsblk; blkid (reads the disk itself) fills them in if udev has not.
list_parts() {
  local name type fs size label
  lsblk -Ppno NAME,TYPE,FSTYPE,SIZE,LABEL | sed -E 's/^NAME="//; s/" (TYPE|FSTYPE|SIZE|LABEL)="/\t/g; s/"$//' |
  while IFS= read -r line; do
    line="${line//$'\t'$'\t'/$'\t'-$'\t'}"; line="${line//$'\t'$'\t'/$'\t'-$'\t'}"   # keep empty fields
    IFS=$'\t' read -r name type fs size label <<<"$line"
    case "$type" in part|crypt|lvm|md|disk) ;; *) continue ;; esac
    [[ "$name" == *zram* ]] && continue
    [ "$fs" = - ] || [ -z "$fs" ] && fs="$(blkid -o value -s TYPE "$name" 2>/dev/null)"
    [ "$label" = - ] || [ -z "$label" ] && label="$(blkid -o value -s LABEL "$name" 2>/dev/null)"
    [ -n "$fs" ] && [ "$fs" != squashfs ] && [ "$fs" != iso9660 ] || continue
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$type" "$fs" "$size" "${label:--}"
  done
}

# pick_part <prompt> [fstype-regex] -> prints chosen device or returns 1
pick_part() {
  local prompt="$1" filter="${2:-.}" args=() name type fs size label
  while IFS=$'\t' read -r name type fs size label; do
    [[ "$fs" =~ $filter ]] || continue
    args+=("$name" "$(printf '%-12s %8s  %s' "$fs" "$size" "$label")")
  done < <(list_parts)
  [ ${#args[@]} -gt 0 ] || { whiptail --title "$RESCUE_TITLE" --msgbox "No matching partitions found." 8 60; return 1; }
  whiptail --title "$RESCUE_TITLE" --menu "$prompt" 22 78 12 "${args[@]}" 3>&1 1>&2 2>&3
}

# mount_part <device> [ro|rw] -> prints mount point
# "ro" really means read-only: journalled Linux file systems are mounted without replaying their
# journal or log (ext3/ext4 noload, XFS norecovery, btrfs nologreplay), so a failing or dirty disk
# is not written to. Tools that need a normal mount (fsck, chroot) mount the disk themselves.
# If the partition is already mounted read-only and "rw" is asked for, it is unmounted and mounted
# again read-write.
mount_part() {
  local dev="$1" mode="${2:-ro}" fs mp opts rc
  fs="$(fstype "$dev")"
  mp="$RESCUE_MNT/$(basename "$dev")"
  mkdir -p "$mp"
  if mountpoint -q "$mp"; then
    opts="$(findmnt -rno OPTIONS "$mp" | head -1)"
    if [ "$mode" = rw ] && [[ ",$opts," == *,ro,* ]]; then
      umount "$mp" 2>/dev/null || { warn "$dev is mounted read-only and in use (close any window or shell open in $mp)."; return 1; }
    else
      echo "$mp"; return
    fi
  fi
  case "$fs" in
    ntfs)
      # ntfs3 refuses a volume left "dirty" by Windows Fast Startup / hibernation; ntfs-3g can mount it read-only.
      if mount -t ntfs3 -o "$mode" "$dev" "$mp" 2>/dev/null || mount -t ntfs-3g -o "$mode" "$dev" "$mp" 2>/dev/null; then
        :
      elif [ "$mode" = rw ]; then
        # Say why only when that really is the reason (ntfs-3g.probe: 14 hibernated, 15 unclean/Fast Startup).
        rc="$(ntfs_state "$dev")"
        case $rc in
          hibernated|dirty) warn "$dev: Windows is hibernated or was shut down with Fast Startup, so it can only be opened read-only. In Windows, hold Shift while clicking Shut down (or run the 'Turn off Fast Startup' online script), then try again." ;;
          *) warn "$dev could not be mounted read-write (ntfs-3g.probe: $rc). It may be damaged: run 'chkdsk /f' from Windows or Windows PE." ;;
        esac
        return 1
      else
        mount -t ntfs-3g -o ro "$dev" "$mp" || return 1
      fi ;;
    BitLocker) die "$dev is BitLocker-encrypted. Unlock it first: rescue-bitlocker" ;;
    crypto_LUKS) die "$dev is LUKS-encrypted. Unlock it first: cryptsetup open $dev cryptroot" ;;
    *)
      opts="$mode"
      if [ "$mode" = ro ]; then
        case "$fs" in
          ext3|ext4) opts="ro,noload" ;;
          xfs) opts="ro,norecovery" ;;
          btrfs) opts="ro,rescue=nologreplay" ;;
        esac
      fi
      if ! mount -o "$opts" "$dev" "$mp" 2>/dev/null; then
        # Older kernels spell the btrfs option "nologreplay".
        [ "$fs" = btrfs ] && [ "$mode" = ro ] && mount -o ro,nologreplay "$dev" "$mp" 2>/dev/null || \
          { mount -o "$opts" "$dev" "$mp" || return 1; }
      fi ;;
  esac
  echo "$mp"
}

# Find an installed Windows or Linux root among mounted rescue partitions.
is_windows_root() { [ -d "$1/Windows/System32/config" ]; }
is_linux_root()   { [ -f "$1/etc/os-release" ] && [ -d "$1/usr/bin" ]; }

# pick_windows [ro|rw] -> asks for the Windows partition, mounts it, prints the mount point
pick_windows() {
  local dev mp
  dev="$(pick_part "Which partition holds Windows (usually the largest NTFS one)?" 'ntfs')" || return 1
  mp="$(mount_part "$dev" "${1:-ro}")" || { warn "Could not mount $dev"; return 1; }
  is_windows_root "$mp" || { warn "$dev does not contain a Windows installation."; return 1; }
  echo "$mp"
}

# Case-insensitive path inside a Windows volume (NTFS via ntfs3 is case sensitive on Linux).
ipath() {  # ipath <root> <Windows\Style\Path> -> prints real path or nothing
  local cur="$1" part next
  # shellcheck disable=SC2141  # a literal backslash is the separator in Windows paths
  IFS='\' read -ra parts <<<"$2"
  for part in "${parts[@]}"; do
    [ -z "$part" ] && continue
    next="$(find "$cur" -maxdepth 1 -iname "$part" -print -quit 2>/dev/null)"
    [ -n "$next" ] || return 1
    cur="$next"
  done
  echo "$cur"
}
