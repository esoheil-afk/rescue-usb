#!/usr/bin/env bash
# Fetch tools that are not in the Ubuntu archive, from their upstream sites.
# Used twice: at build time (inside the chroot) and on the running stick as `rescue-get-extras`
# to fill in anything that could not be downloaded during the build.
# Each item is independent: one failure is recorded and the rest continue.
set -uo pipefail

DEST=/opt/rescue-extras
BIN=/usr/local/bin
STATUS="$DEST/STATUS.txt"
mkdir -p "$DEST"
: >"$STATUS.new"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
C="curl -fsSL --retry 2 --connect-timeout 20"

ok()   { echo "OK      $1 $2" | tee -a "$STATUS.new"; }   # $2 also says how the download was checked
fail() { echo "MISSING $1 ($2) - run rescue-get-extras when online" | tee -a "$STATUS.new"; }

# Tag of a GitHub repo's latest release, from the redirect of /releases/latest (no API token needed).
gh_latest() { $C -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest" | sed 's|.*/tag/||'; }

# gh_digest <owner/repo> <tag> <asset name>: the SHA256 GitHub itself computed when the file was
# uploaded (shown for every release asset since June 2025). Used where a project publishes no
# checksum file. It proves the download is the file the project uploaded, not that the upload was
# genuine. Prints nothing if GitHub has no digest for it.
gh_digest() {
  # A token (GitHub Actions passes its own) avoids the 60-requests-per-hour limit for anonymous calls.
  local auth=(); [ -n "${GITHUB_TOKEN:-}" ] && auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
  $C -H 'Accept: application/vnd.github+json' "${auth[@]}" "https://api.github.com/repos/$1/releases/tags/$2" 2>/dev/null |
    python3 -c 'import json,sys
try: rel = json.load(sys.stdin)
except ValueError: sys.exit(1)
for a in rel.get("assets", []):
    d = a.get("digest") or ""
    if a.get("name") == sys.argv[1] and d.startswith("sha256:"): print(d[7:])' "$3"
}
# check_sum <file> <sha256>: fails if the sum is empty or different.
check_sum() { [[ "$2" =~ ^[0-9a-f]{64}$ ]] && echo "$2  $1" | sha256sum -c --quiet; }

get_kubectl() {
  local v; v="$($C https://dl.k8s.io/release/stable.txt)" || return 1
  $C -o "$TMP/kubectl" "https://dl.k8s.io/release/$v/bin/linux/amd64/kubectl" || return 1
  echo "$($C "https://dl.k8s.io/release/$v/bin/linux/amd64/kubectl.sha256")  $TMP/kubectl" | sha256sum -c --quiet || return 1
  install -m755 "$TMP/kubectl" "$BIN/kubectl"; ok kubectl "$v (sha256 checked: kubectl.sha256 from dl.k8s.io)"
}

get_k9s() {
  local v; v="$(gh_latest derailed/k9s)" || return 1
  $C -o "$TMP/k9s.tgz" "https://github.com/derailed/k9s/releases/download/$v/k9s_Linux_amd64.tar.gz" || return 1
  $C -o "$TMP/k9s.sums" "https://github.com/derailed/k9s/releases/download/$v/checksums.sha256" || return 1
  (cd "$TMP" && grep ' k9s_Linux_amd64.tar.gz$' k9s.sums | sed 's|k9s_Linux_amd64.tar.gz|k9s.tgz|' | sha256sum -c --quiet) || return 1
  tar -xzf "$TMP/k9s.tgz" -C "$TMP" k9s && install -m755 "$TMP/k9s" "$BIN/k9s"; ok k9s "$v (sha256 checked: checksums.sha256)"
}

get_kubectx() {
  local v; v="$(gh_latest ahmetb/kubectx)" || return 1
  local sums="" how
  $C -o "$TMP/kubectx.sums" "https://github.com/ahmetb/kubectx/releases/download/$v/checksums.txt" 2>/dev/null && sums="$TMP/kubectx.sums"
  for t in kubectx kubens; do
    local a="${t}_${v}_linux_x86_64.tar.gz" sum
    $C -o "$TMP/$t.tgz" "https://github.com/ahmetb/kubectx/releases/download/$v/$a" || return 1
    if [ -n "$sums" ]; then sum="$(awk -v a="$a" '$2==a{print $1}' "$sums")"; how="checksums.txt"
    else sum="$(gh_digest ahmetb/kubectx "$v" "$a")"; how="GitHub asset digest"; fi
    check_sum "$TMP/$t.tgz" "$sum" || { echo "kubectx: $a does not match its $how"; return 1; }
    tar -xzf "$TMP/$t.tgz" -C "$TMP" "$t" && install -m755 "$TMP/$t" "$BIN/$t" || return 1
  done
  ok kubectx "$v (sha256 checked: $how)"
}

get_stern() {
  local v; v="$(gh_latest stern/stern)" || return 1
  local a="stern_${v#v}_linux_amd64.tar.gz" sum how="checksums.txt"
  $C -o "$TMP/stern.tgz" "https://github.com/stern/stern/releases/download/$v/$a" || return 1
  if $C -o "$TMP/stern.sums" "https://github.com/stern/stern/releases/download/$v/checksums.txt" 2>/dev/null; then
    sum="$(awk -v a="$a" '$2==a{print $1}' "$TMP/stern.sums")"
  else sum="$(gh_digest stern/stern "$v" "$a")"; how="GitHub asset digest"; fi
  check_sum "$TMP/stern.tgz" "$sum" || { echo "stern: $a does not match its $how"; return 1; }
  tar -xzf "$TMP/stern.tgz" -C "$TMP" stern && install -m755 "$TMP/stern" "$BIN/stern"; ok stern "$v (sha256 checked: $how)"
}

get_helm() {
  local v; v="$(gh_latest helm/helm)" || return 1
  $C -o "$TMP/helm.tgz" "https://get.helm.sh/helm-$v-linux-amd64.tar.gz" || return 1
  echo "$($C "https://get.helm.sh/helm-$v-linux-amd64.tar.gz.sha256sum" | cut -d' ' -f1)  $TMP/helm.tgz" | sha256sum -c --quiet || return 1
  tar -xzf "$TMP/helm.tgz" -C "$TMP" linux-amd64/helm && install -m755 "$TMP/linux-amd64/helm" "$BIN/helm"; ok helm "$v (sha256 checked: .sha256sum from get.helm.sh)"
}

get_rustdesk() {
  command -v dpkg >/dev/null || return 1
  local v; v="$(gh_latest rustdesk/rustdesk)" || return 1
  local a="rustdesk-$v-x86_64.deb"
  $C -o "$TMP/rustdesk.deb" "https://github.com/rustdesk/rustdesk/releases/download/$v/$a" || return 1
  # RustDesk publishes no checksum file or signature; GitHub's own digest of the asset is the check.
  check_sum "$TMP/rustdesk.deb" "$(gh_digest rustdesk/rustdesk "$v" "$a")" || { echo "rustdesk: no matching GitHub digest for $a"; return 1; }
  # The image ships without package lists; fetch them so apt can add RustDesk's dependencies.
  compgen -G '/var/lib/apt/lists/*_Packages' >/dev/null || apt-get update -qq >/dev/null 2>&1 || true
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$TMP/rustdesk.deb" >/dev/null || return 1
  ok rustdesk "$v (sha256 checked: GitHub asset digest; RustDesk publishes no checksums)"
}

get_notepadnext() {
  # Notepad Next: a free rebuild of Notepad++ for Linux (same Scintilla editing engine, same layout).
  # Published as an AppImage only; unpacked here so it runs without FUSE.
  local v url
  v="$(gh_latest dail8859/NotepadNext)" || return 1
  url="$($C "https://github.com/dail8859/NotepadNext/releases/expanded_assets/$v" |
         grep -oE "/dail8859/NotepadNext/releases/download/$v/[^\"]+\.AppImage" | grep -viE 'arm|aarch64' | head -1)"
  [ -n "$url" ] || return 1
  $C -o "$TMP/nn.AppImage" "https://github.com$url" || return 1
  # Notepad Next publishes no checksum file; GitHub's own digest of the release file is the check.
  check_sum "$TMP/nn.AppImage" "$(gh_digest dail8859/NotepadNext "$v" "${url##*/}")" ||
    { echo "notepadnext: ${url##*/} does not match its GitHub digest"; return 1; }
  chmod +x "$TMP/nn.AppImage"
  (cd "$TMP" && ./nn.AppImage --appimage-extract >/dev/null 2>&1) || return 1
  [ -x "$TMP/squashfs-root/AppRun" ] || return 1
  rm -rf "$DEST/notepadnext"; mv "$TMP/squashfs-root" "$DEST/notepadnext"
  chmod -R a+rX "$DEST/notepadnext"
  cp -L "$DEST/notepadnext/.DirIcon" /usr/share/pixmaps/notepadnext.png 2>/dev/null
  ok notepadnext "$v ($(du -sh "$DEST/notepadnext" | cut -f1) unpacked; sha256 checked: GitHub asset digest)"
}

get_brave() {
  # Brave browser, from Brave's own signed APT repository (about 120 MB). Never in the ISO (too big
  # for the 2 GiB release limit): menu 7 installs it into RAM on first use.
  command -v apt-get >/dev/null || return 1
  local k=/usr/share/keyrings/brave-browser-archive-keyring.gpg
  $C -o "$TMP/brave.gpg" https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg || return 1
  install -m644 "$TMP/brave.gpg" "$k"
  echo "deb [arch=amd64 signed-by=$k] https://brave-browser-apt-release.s3.brave.com/ stable main" \
    >/etc/apt/sources.list.d/brave-browser-release.list
  apt-get update -qq >/dev/null 2>&1 || return 1
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends brave-browser >/dev/null || return 1
  ok brave "$(dpkg-query -W -f '${Version}' brave-browser) (signed APT repository)"
}

get_yara_rules() {
  # Florian Roth's signature-base: YARA rules for malware, webshells and hack tools (Detection Rule License 1.1).
  rm -rf "$TMP/sb"
  if command -v git >/dev/null && git clone -q --depth 1 https://github.com/Neo23x0/signature-base.git "$TMP/sb" 2>/dev/null; then
    :
  else
    mkdir -p "$TMP/sb"
    $C -o "$TMP/sb.tgz" "https://github.com/Neo23x0/signature-base/archive/refs/heads/master.tar.gz" || return 1
    tar -xzf "$TMP/sb.tgz" -C "$TMP/sb" --strip-components=1 || return 1
  fi
  [ -d "$TMP/sb/yara" ] || return 1
  rm -rf "$DEST/signature-base"; mkdir -p "$DEST/signature-base"
  cp -r "$TMP/sb/yara" "$TMP/sb/LICENSE" "$DEST/signature-base/" 2>/dev/null || cp -r "$TMP/sb/yara" "$DEST/signature-base/"
  local commit=""; [ -d "$TMP/sb/.git" ] && commit=" commit $(git -C "$TMP/sb" rev-parse --short HEAD)"
  ok yara_rules "$(date +%Y-%m-%d)$commit ($(find "$DEST/signature-base/yara" -maxdepth 1 -type f | wc -l) rule files; no checksum published: fetched over HTTPS from GitHub only)"
}

get_netbootxyz() {
  $C -o "$TMP/nbx.efi" https://boot.netboot.xyz/ipxe/netboot.xyz.efi || return 1
  $C -o "$TMP/nbx.lkrn" https://boot.netboot.xyz/ipxe/netboot.xyz.lkrn || return 1
  # netboot.xyz publishes SHA256 sums of each build next to the files.
  $C -o "$TMP/nbx.sums" https://boot.netboot.xyz/ipxe/netboot.xyz-sha256-checksums.txt || { echo "netboot.xyz: no checksum file"; return 1; }
  local f sum
  for f in efi lkrn; do
    sum="$(awk -v a="netboot.xyz.$f" '{n=$2; sub(/^.*\//,"",n); sub(/^\*/,"",n)} n==a{print $1; exit}' "$TMP/nbx.sums")"
    check_sum "$TMP/nbx.$f" "$sum" || { echo "netboot.xyz.$f does not match the published checksum"; return 1; }
  done
  install -m644 "$TMP/nbx.efi" "$DEST/netboot.xyz.efi"; install -m644 "$TMP/nbx.lkrn" "$DEST/netboot.xyz.lkrn"
  # On the running stick the ISO's boot menu cannot change, so also put netboot.xyz.iso on the
  # Ventoy stick itself: Ventoy lists it next to the other ISOs.
  if [ -z "${RESCUE_BUILD:-}" ] && [ -f /usr/local/lib/rescue/common.sh ]; then
    local stick; stick="$(source /usr/local/lib/rescue/common.sh; stick_dir)"
    sum="$(awk '{n=$2; sub(/^.*\//,"",n); sub(/^\*/,"",n)} n=="netboot.xyz.iso"{print $1; exit}' "$TMP/nbx.sums")"
    if [ -f "$stick/RESCUE-USB.tag" ] && $C -o "$TMP/nbx.iso" https://boot.netboot.xyz/ipxe/netboot.xyz.iso && check_sum "$TMP/nbx.iso" "$sum"; then
      cp "$TMP/nbx.iso" "$stick/netboot.xyz.iso" && echo "Saved netboot.xyz.iso to the stick: pick it in the Ventoy menu."
    fi
  fi
  ok netbootxyz "$(date +%Y-%m-%d) (sha256 checked: netboot.xyz-sha256-checksums.txt)"
}

get_clamav_db() {
  command -v freshclam >/dev/null || return 1
  mkdir -p /var/lib/clamav && chown clamav:clamav /var/lib/clamav 2>/dev/null
  freshclam --quiet --stdout || return 1
  ok clamav_db "$(sigtool --info /var/lib/clamav/daily.c[lv]d 2>/dev/null | awk '/^Build time/{print $3,$4,$5}')"
}

# brave is left out of the default list: it is large and only installed when asked for (menu 7).
ITEMS="${*:-kubectl k9s kubectx stern helm rustdesk notepadnext yara_rules netbootxyz clamav_db}"
for i in $ITEMS; do
  echo "--- $i"
  "get_$i" || fail "$i" "download or checksum failed"
done
# Keep earlier OK lines for items not attempted this run.
if [ -f "$STATUS" ]; then
  while read -r st name rest; do
    grep -q " $name " "$STATUS.new" || echo "$st $name $rest" >>"$STATUS.new"
  done <"$STATUS"
fi
mv "$STATUS.new" "$STATUS"
echo; cat "$STATUS"
