#!/usr/bin/env bash
# check-menus.sh: every Rescue Center tile must run an entry that exists in the text menu, and every
# text-menu entry should have a tile. No root, no ISO; reads the repository's files only.
set -uo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
menu="$here/overlay/usr/local/bin/rescue"
tiles="$here/overlay/usr/local/lib/rescue/center-tiles.tsv"
center="$here/overlay/usr/local/bin/rescue-center"
fail=0

# Entries of each act_<menu> function: lines like "    tag) ..." or "    8|tag) ...".
entries="$(awk '/^act_[a-z]+\(\)/ { m = substr($1, 5); sub(/\(\)$/, "", m); next }
                /^}/ { m = "" }
                m && /^    [A-Za-z0-9|]+\)/ { t = $1; sub(/\).*/, "", t); n = split(t, a, "|"); for (i = 1; i <= n; i++) print m, a[i] }' "$menu")"
plain="$(sed -n 's/^    "\([a-z]*\)": \[.*/\1/p' "$center")"

while IFS=$'\t' read -r cat m e kind icon title desc; do
  [[ -z "$cat" || "$cat" == \#* ]] && continue
  [[ -n "$desc" && -n "$title" && -n "$icon" ]] || { echo "FAIL: tile $m/$e has empty fields"; fail=1; }
  [[ "$kind" == term || "$kind" == gui ]] || { echo "FAIL: tile $m/$e: kind '$kind'"; fail=1; }
  grep -q "(\"$cat\"," "$center" || { echo "FAIL: tile $m/$e: unknown category $cat"; fail=1; }
  if [ "$m" = - ]; then
    grep -qx "$e" <<<"$plain" || { echo "FAIL: plain tile '$e' has no command in rescue-center"; fail=1; }
  elif ! grep -qx "$m $e" <<<"$entries"; then
    echo "FAIL: tile '$title' runs '$m $e', which the text menu does not have"; fail=1
  fi
done <"$tiles"

# Text-menu entries without a tile (numbers in the main menu are the same entries by name).
while read -r m e; do
  [[ "$m" == main && "$e" =~ ^[0-9A-Z]$ ]] && continue
  awk -F'\t' -v m="$m" -v e="$e" '$2 == m && $3 == e { f = 1 } END { exit !f }' "$tiles" ||
    echo "note: text-menu entry '$m $e' has no Rescue Center tile"
done <<<"$entries"

[ $fail -eq 0 ] && echo "ok: $(grep -vc '^#' "$tiles") tiles, all run existing text-menu entries"
exit $fail
