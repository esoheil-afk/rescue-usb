#!/usr/bin/env bash
# Runs at desktop login (XDG autostart): put six launchers on the desktop, mark them trusted so XFCE
# does not ask before opening them, start the polkit agent, and open the Rescue Center.
desk="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"
mkdir -p "$desk"
# Six launchers only; every other tool is in the Rescue Center and the app menu. Copied in reverse:
# xfdesktop puts the newest file first, so the Rescue Center ends up at the top. "file:label".
for app in xfce4-terminal:Terminal thunar:Files rescue-reports:Reports \
           rescue-whynoboot:"Why won't Windows start?" rescue-selftest:Self-test rescue-center:"Rescue Center"; do
  f="/usr/share/applications/${app%%:*}.desktop"
  [ -f "$f" ] || continue
  # Short label: replace the first Name= and drop translated names, which would win over it.
  awk -v n="${app#*:}" '/^Name\[/ { next } /^Name=/ && !done { print "Name=" n; done = 1; next } { print }' "$f" \
    >"$desk/${app%%:*}.desktop"
  chmod +x "$desk/${app%%:*}.desktop"
  sleep 0.1
done
# No Home, File System, Trash or drive icons on the desktop: Files (Thunar) shows them all.
for k in show-home show-filesystem show-trash show-removable; do
  xfconf-query -c xfce4-desktop -p "/desktop-icons/file-icons/$k" -n -t bool -s false 2>/dev/null
done
# Mark them trusted so XFCE does not show "Untrusted application launcher". The mark is stored by the
# gvfs metadata service, which may not be up yet this early in the login: retry until it sticks.
for _ in 1 2 3 4 5 6 7 8 9 10; do
  left=0
  for f in "$desk"/*.desktop; do
    sum="$(sha256sum "$f" | cut -d' ' -f1)"
    gio info -a metadata::xfce-exe-checksum "$f" 2>/dev/null | grep -q "$sum" && continue
    gio set -t string "$f" metadata::xfce-exe-checksum "$sum" 2>/dev/null
    gio info -a metadata::xfce-exe-checksum "$f" 2>/dev/null | grep -q "$sum" || left=$((left+1))
  done
  [ $left -eq 0 ] && break
  sleep 2
done
pgrep -u "$USER" -x lxpolkit >/dev/null || (lxpolkit >/dev/null 2>&1 &)
nm-applet >/dev/null 2>&1 &
# Wallpaper on every monitor: xfdesktop keeps one setting per monitor name and workspace.
WP=/usr/share/backgrounds/rescue/rescue-wallpaper.png
sleep 2
{ xrandr --listmonitors 2>/dev/null | awk 'NR>1{print "/backdrop/screen0/monitor" $NF}'
  xfconf-query -c xfce4-desktop -l 2>/dev/null | sed -n 's|/workspace[0-9]*/last-image$||p'; } | sort -u |
while read -r m; do
  for ws in 0 1 2 3; do
    xfconf-query -c xfce4-desktop -p "$m/workspace$ws/last-image" -n -t string -s "$WP"
    xfconf-query -c xfce4-desktop -p "$m/workspace$ws/image-style" -n -t int -s 5     # zoomed
  done
done
# System information panel, top right.
command -v conky >/dev/null && ! pgrep -u "$USER" -x conky >/dev/null && conky -d -c /etc/conky/rescue.conf >/dev/null 2>&1
# The Rescue Center window; if it cannot start (it exits at once with an error), the text menu instead.
( started=$(date +%s)
  rescue-center >/dev/null 2>"/tmp/rescue-center-$USER.log" ||
    [ $(( $(date +%s) - started )) -gt 10 ] ||
    xfce4-terminal --geometry 100x34 --title "Rescue Toolkit" -x sudo rescue ) &
