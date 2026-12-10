#!/usr/bin/env bash
# Runs at desktop login (XDG autostart): put launchers on the desktop, mark them trusted so XFCE
# does not ask before opening them, start the polkit agent, and open the Rescue Toolkit.
desk="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"
mkdir -p "$desk"
for app in rescue-toolkit gparted clamtk org.gnome.DiskUtility xfce4-terminal org.kde.falkon nm-connection-editor; do
  f="/usr/share/applications/$app.desktop"
  [ -f "$f" ] || continue
  cp -f "$f" "$desk/"
  chmod +x "$desk/$app.desktop"
  gio set -t string "$desk/$app.desktop" metadata::xfce-exe-checksum "$(sha256sum "$desk/$app.desktop" | cut -d' ' -f1)" 2>/dev/null
done
pgrep -u "$USER" -x lxpolkit >/dev/null || (lxpolkit >/dev/null 2>&1 &)
nm-applet >/dev/null 2>&1 &
sleep 2
xfce4-terminal --maximize --title "Rescue Toolkit" -x sudo rescue &
