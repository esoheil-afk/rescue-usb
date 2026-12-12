# Shared helpers for the rescue-* tools. Source this file; do not run it.
# shellcheck shell=bash

RESCUE_MNT=/mnt/rescue             # target partitions get mounted under here
RESCUE_TITLE="Rescue Linux $(cat /etc/rescue-version 2>/dev/null)"

need_root() {
  if [ "$(id -u)" -ne 0 ]; then exec sudo -E "$0" "$@"; fi
}

say()  { printf '\033[1;36m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mWARNING: %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }
pause() { read -rp "Press Enter to continue..." _; }

online() { curl -fsS --max-time 8 -o /dev/null https://www.google.com/generate_204 2>/dev/null \
           || curl -fsS --max-time 8 -o /dev/null http://archive.ubuntu.com/ 2>/dev/null; }

# --- Where to save reports ----------------------------------------------------------------
# The rescue stick is marked by RESCUE-USB.tag in its root (same marker as the Windows kit).
# Writing to the Ventoy partition we booted from is not always possible, so fall back to
# /var/tmp and tell the user.
report_dir() {
  local d dev mp
  for mp in /media/*/* /mnt/stick /run/media/*/*; do
    [ -f "$mp/RESCUE-USB.tag" ] && { d="$mp/Rescue-Reports"; break; }
  done
  if [ -z "${d:-}" ]; then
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
          mount -o remount,rw /mnt/stick 2>/dev/null; d=/mnt/stick/Rescue-Reports; break
        fi
        umount /mnt/stick
      fi
    done
  fi
  if [ -n "${d:-}" ] && mkdir -p "$d" 2>/dev/null && touch "$d/.w" 2>/dev/null; then
    rm -f "$d/.w"; echo "$d"; return
  fi
  mkdir -p /var/tmp/rescue-reports
  echo /var/tmp/rescue-reports
}

new_report() {   # new_report <name> -> prints a file path for this run
  local dir; dir="$(report_dir)/$(date +%Y-%m-%d_%H%M)-$(hostname -s)"
  mkdir -p "$dir"; echo "$dir/$1"
}

# --- Desktop programs ----------------------------------------------------------------------
# Start a graphical program detached from this terminal, with its output in /tmp/rescue-gui-*.log.
# (Programs started with a plain "&" print their warnings over the text menus.)
#   gui <cmd...>       as the desktop user, with that user's session bus (needed by Falkon, Disks, ClamTk)
#   gui_root <cmd...>  as root on the same display (GParted)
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
mount_part() {
  local dev="$1" mode="${2:-ro}" fs mp
  fs="$(fstype "$dev")"
  mp="$RESCUE_MNT/$(basename "$dev")"
  mkdir -p "$mp"
  if mountpoint -q "$mp"; then echo "$mp"; return; fi
  case "$fs" in
    ntfs)
      # ntfs3 refuses a volume left "dirty" by Windows Fast Startup / hibernation; ntfs-3g can mount it read-only.
      mount -t ntfs3 -o "$mode" "$dev" "$mp" 2>/dev/null \
        || mount -t ntfs-3g -o "$mode" "$dev" "$mp" 2>/dev/null \
        || { [ "$mode" = rw ] && warn "Windows is hibernated or used Fast Startup; only read-only mounting is safe. Shut Windows down fully (shift+Shut down) or run 'chkdsk' from PhoenixPE." ;
             mount -t ntfs-3g -o ro "$dev" "$mp"; } || return 1 ;;
    BitLocker) die "$dev is BitLocker-encrypted. Unlock it first: rescue-bitlocker" ;;
    crypto_LUKS) die "$dev is LUKS-encrypted. Unlock it first: cryptsetup open $dev cryptroot" ;;
    *) mount -o "$mode" "$dev" "$mp" || return 1 ;;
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
  IFS='\' read -ra parts <<<"$2"
  for part in "${parts[@]}"; do
    [ -z "$part" ] && continue
    next="$(find "$cur" -maxdepth 1 -iname "$part" -print -quit 2>/dev/null)"
    [ -n "$next" ] || return 1
    cur="$next"
  done
  echo "$cur"
}
