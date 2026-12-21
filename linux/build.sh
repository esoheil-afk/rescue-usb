#!/usr/bin/env bash
# Build the Linux rescue ISO (Ubuntu 26.04 LTS based, amd64, UEFI + BIOS, Secure Boot via Ubuntu's signed shim).
#
# Usage: sudo ./build.sh [stage...]
#   stages (default: all, in order): bootstrap packages extras overlay squash iso
#   Each stage can be rerun on its own, e.g. after editing overlay/: sudo ./build.sh overlay squash iso
#
# Env: WORK=<build dir> (default ./work), OUT=<iso dir> (default ./out), MIRROR=<ubuntu mirror>
#      EXTRAS="kubectl k9s ..." limits which config/extras.sh items are fetched (default: all)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE=resolute                       # Ubuntu 26.04 LTS
MIRROR="${MIRROR:-http://archive.ubuntu.com/ubuntu/}"
WORK="${WORK:-$HERE/work}"
OUT="${OUT:-$HERE/out}"
CHROOT="$WORK/chroot"
IMG="$WORK/image"
VERSION="${VERSION:-$(date +%Y.%m.%d)}"   # the workflow passes e.g. 1.0.1 or 1.0.1-monthly.2027.01.01
LABEL="RESCUE_LINUX"
ISO="$OUT/rescue-linux-$VERSION-amd64.iso"

log() { printf '\n=== %s: %s\n' "$(date +%H:%M:%S)" "$*"; }

mount_chroot() {
  for d in dev dev/pts proc sys run; do
    mountpoint -q "$CHROOT/$d" || mount --bind "/$d" "$CHROOT/$d"
  done
}
umount_chroot() {
  for d in run sys proc dev/pts dev; do
    mountpoint -q "$CHROOT/$d" && umount -l "$CHROOT/$d" || true
  done
}
trap umount_chroot EXIT

in_chroot() { mount_chroot; chroot "$CHROOT" /usr/bin/env -i HOME=/root PATH=/usr/sbin:/usr/bin:/sbin:/bin \
  DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8 bash -euo pipefail -c "$1"; }

stage_bootstrap() {
  log "bootstrap $SUITE"
  [ -e /usr/share/debootstrap/scripts/$SUITE ] || ln -s gutsy /usr/share/debootstrap/scripts/$SUITE
  if [ -x "$CHROOT/bin/bash" ]; then echo "chroot exists, skipping"; return; fi
  mkdir -p "$CHROOT"
  debootstrap --arch=amd64 --variant=minbase --components=main,restricted,universe,multiverse \
    "$SUITE" "$CHROOT" "$MIRROR"
  cat >"$CHROOT/etc/apt/sources.list" <<EOF
deb $MIRROR $SUITE main restricted universe multiverse
deb $MIRROR $SUITE-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu/ $SUITE-security main restricted universe multiverse
EOF
  echo rescue-linux >"$CHROOT/etc/hostname"
  # No services may start inside the build chroot.
  printf '#!/bin/sh\nexit 101\n' >"$CHROOT/usr/sbin/policy-rc.d"; chmod +x "$CHROOT/usr/sbin/policy-rc.d"
}

stage_packages() {
  log "packages"
  local list must; list="$(grep -vE '^\s*(#|$)' "$HERE/config/packages.list" | sed 's/#.*//' | tr '\n' ' ')"
  must="$(grep -vE '^\s*(#|$)' "$HERE/config/must-have.list" | sed 's/#.*//' | tr '\n' ' ')"
  local p; for p in $must; do [[ " $list " == *" $p "* ]] || { echo "must-have.list names $p, which is not in packages.list" >&2; exit 1; }; done
  in_chroot "
    # falkon 25.12 postinst links into /usr/share/qt5, which no longer exists on 26.04.
    mkdir -p /usr/share/qt5
    apt-get update
    dpkg --configure -a
    apt-get -y upgrade
    # Ask for packages that exist; report the ones that do not instead of failing the whole build.
    missing=''; ok=''; rm -f /root/missing-packages.txt
    for p in $list; do
      pol=\"\$(apt-cache policy \"\$p\" 2>/dev/null)\"
      if [[ \"\$pol\" =~ Candidate:\ [^\(] ]]; then ok=\"\$ok \$p\"; else missing=\"\$missing \$p\"; fi
    done
    [ -n \"\$missing\" ] && echo \"NOT IN ARCHIVE:\$missing\" | tee /root/missing-packages.txt
    apt-get install -y --no-install-recommends \$ok
    dpkg --configure -a
    # Must-have packages (config/must-have.list): stop the build if one did not get installed.
    bad=''
    for p in $must; do
      st=\"\$(dpkg-query -W -f='\${db:Status-Status}' \"\$p\" 2>/dev/null || true)\"
      [ \"\$st\" = installed ] || bad=\"\$bad \$p\"
    done
    if [ -n \"\$bad\" ]; then echo \"MUST-HAVE PACKAGES MISSING:\$bad\" >&2; exit 1; fi
    apt-get -y autoremove --purge
    apt-get clean
  "
}

stage_extras() {
  log "extras (upstream binaries)"
  in_chroot "mkdir -p /opt/rescue-extras"
  cp "$HERE/config/extras.sh" "$CHROOT/root/extras.sh"
  # Pass the build host's HTTPS proxy and its CA bundle through, if it has them; neither is kept in the image.
  local penv=()
  if [ -n "${HTTPS_PROXY:-${https_proxy:-}}" ]; then
    penv+=(HTTPS_PROXY="${HTTPS_PROXY:-$https_proxy}" https_proxy="${HTTPS_PROXY:-$https_proxy}")
  fi
  # GitHub token from the workflow: only for checksum lookups in the GitHub API during the build.
  [ -n "${GITHUB_TOKEN:-}" ] && penv+=(GITHUB_TOKEN="$GITHUB_TOKEN")
  local ca="${CURL_CA_BUNDLE:-${SSL_CERT_FILE:-}}"
  if [ -n "$ca" ] && [ -f "$ca" ]; then
    cp "$ca" "$CHROOT/tmp/build-ca.crt"
    penv+=(CURL_CA_BUNDLE=/tmp/build-ca.crt SSL_CERT_FILE=/tmp/build-ca.crt GIT_SSL_CAINFO=/tmp/build-ca.crt)
  fi
  mount_chroot
  chroot "$CHROOT" /usr/bin/env -i HOME=/root PATH=/usr/sbin:/usr/bin:/sbin:/bin DEBIAN_FRONTEND=noninteractive \
    LC_ALL=C.UTF-8 RESCUE_BUILD=1 "${penv[@]}" bash /root/extras.sh ${EXTRAS:-} || true
  rm -f "$CHROOT/tmp/build-ca.crt" "$CHROOT/root/extras.sh"
  install -m755 "$HERE/config/extras.sh" "$CHROOT/usr/local/bin/rescue-get-extras"
}

stage_overlay() {
  log "overlay"
  cp -a "$HERE/overlay/." "$CHROOT/"
  chmod +x "$CHROOT"/usr/local/bin/* "$CHROOT"/usr/local/lib/rescue/* 2>/dev/null || true
  chmod -x "$CHROOT"/usr/local/lib/rescue/common.sh
  # Slim the image (keeps the ISO under GitHub's 2 GiB release limit): drop icon sets the desktop
  # does not use, program translations other than English, and documentation except licences.
  rm -rf "$CHROOT"/usr/share/icons/Papirus-Light "$CHROOT"/usr/share/icons/elementary-xfce-hidpi
  find "$CHROOT"/usr/share/locale -mindepth 1 -maxdepth 1 ! -name 'en*' ! -name locale.alias -exec rm -rf {} +
  find "$CHROOT"/usr/share/doc -type f ! -name copyright ! -iname '*licen[cs]e*' -delete
  # Downloaded package lists (about 35 MB in the ISO): apt-get update fetches fresh ones when a
  # tool is installed on the stick (extras.sh does that first).
  find "$CHROOT"/var/lib/apt/lists -maxdepth 1 -type f ! -name lock -delete
  # Green folder icons (papirus-folders v1.14.0, MIT, kept in config/papirus-folders), and fresh icon
  # caches so the Rescue Center's own icon is found.
  cp "$HERE/config/papirus-folders/papirus-folders" "$CHROOT/tmp/papirus-folders"
  # Without the builder's SUDO_* variables: under sudo it looks up SUDO_USER (e.g. "runner" on GitHub)
  # inside the image, finds no such user and stops with no message.
  chroot "$CHROOT" env -u SUDO_USER -u SUDO_UID -u SUDO_GID -u SUDO_COMMAND HOME=/root \
    bash /tmp/papirus-folders -C green --theme Papirus-Dark || { echo "papirus-folders failed" >&2; exit 1; }
  rm -f "$CHROOT/tmp/papirus-folders"
  for t in hicolor Papirus Papirus-Dark; do chroot "$CHROOT" gtk-update-icon-cache -f -q "/usr/share/icons/$t"; done
  # 32-bit PC emulator from qemu-system-x86: rescue-winpe-vm only uses qemu-system-x86_64.
  rm -f "$CHROOT"/usr/bin/qemu-system-i386
  echo "$VERSION" >"$CHROOT/etc/rescue-version"
  # Dark theme and icons (only if those packages made it in).
  local xs="$CHROOT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
  [ -d "$CHROOT/usr/share/themes/Arc-Dark" ] && sed -i 's/name="ThemeName" type="string" value="[^"]*"/name="ThemeName" type="string" value="Arc-Dark"/' "$xs"
  [ -d "$CHROOT/usr/share/icons/Papirus-Dark" ] && sed -i 's/name="IconThemeName" type="string" value="[^"]*"/name="IconThemeName" type="string" value="Papirus-Dark"/' "$xs"
  in_chroot "
    # Live user setup is done by casper at boot (user 'rescue', autologin).
    systemctl enable NetworkManager.service 2>/dev/null || true
    systemctl disable clamav-freshclam.service 2>/dev/null || true   # run on demand, not at boot
    systemctl disable ssh.service 2>/dev/null || true                 # opt-in from the menu
    update-initramfs -u -k all
  "
}

stage_squash() {
  log "squashfs"
  rm -rf "$IMG"; mkdir -p "$IMG"/{casper,boot/grub,EFI/boot,.disk}
  local kver; kver="$(ls "$CHROOT"/boot/vmlinuz-* | sort -V | tail -1 | sed 's|.*/vmlinuz-||')"
  cp "$CHROOT/boot/vmlinuz-$kver" "$IMG/casper/vmlinuz"
  cp "$CHROOT/boot/initrd.img-$kver" "$IMG/casper/initrd"
  # memtest86+ 7.x on Ubuntu installs /boot/mt86+x64 (EFI + BIOS image) and /boot/mt86+ia32
  [ -f "$CHROOT/boot/mt86+x64" ] && cp "$CHROOT/boot/mt86+x64" "$IMG/boot/memtest.efi"
  [ -f "$CHROOT/opt/rescue-extras/netboot.xyz.efi" ] && cp "$CHROOT/opt/rescue-extras/netboot.xyz.efi" "$IMG/boot/netboot.xyz.efi"
  [ -f "$CHROOT/opt/rescue-extras/netboot.xyz.lkrn" ] && cp "$CHROOT/opt/rescue-extras/netboot.xyz.lkrn" "$IMG/boot/netboot.xyz.lkrn"
  umount_chroot
  rm -f "$CHROOT/tmp/build-ca.crt"
  mksquashfs "$CHROOT" "$IMG/casper/filesystem.squashfs" -noappend -comp zstd -Xcompression-level 19 \
    -e boot -wildcards -e 'var/cache/apt/archives/*.deb' -e 'tmp/*' -e 'root/.cache'
  printf '%s' "$(du -sx --block-size=1 "$CHROOT" | cut -f1)" >"$IMG/casper/filesystem.size"
  echo "Rescue Linux $VERSION - Ubuntu 26.04 LTS amd64" >"$IMG/.disk/info"
  touch "$IMG/ubuntu"   # GRUB searches for this file to find the boot device
}

stage_iso() {
  log "iso"
  mkdir -p "$OUT"
  sed "s/@VERSION@/$VERSION/g" "$HERE/config/grub.cfg" >"$IMG/boot/grub/grub.cfg"
  # Boot menu theme: images from config/grub-theme, fonts made from the image's DejaVu (only the
  # characters a menu needs, to keep them small).
  local th="$IMG/boot/grub/themes/rescue" ttf=/usr/share/fonts/truetype/dejavu
  rm -rf "$th"; mkdir -p "$th"
  cp "$HERE"/config/grub-theme/*.png "$th/"
  sed "s/@VERSION@/$VERSION/g" "$HERE/config/grub-theme/theme.txt" >"$th/theme.txt"
  local ranges="0x20-0x7E,0xA0-0x17F,0x2010-0x2027,0x2190-0x2193"
  for f in "DejaVuSans 16 dejavu-sans-16" "DejaVuSans-Bold 16 dejavu-sans-bold-16" "DejaVuSans 12 dejavu-sans-12" \
           "DejaVuSans 14 dejavu-sans-14" "DejaVuSansMono 14 dejavu-sans-mono-14"; do
    set -- $f
    chroot "$CHROOT" grub-mkfont -s "$2" -r "$ranges" -o "/tmp/$3.pf2" "$ttf/$1.ttf"
    mv "$CHROOT/tmp/$3.pf2" "$th/"
  done
  # UEFI: Ubuntu's signed shim + signed grub (the cd variant finds /boot/grub/grub.cfg on the ISO).
  cp "$CHROOT/usr/lib/shim/shimx64.efi.signed.latest" "$IMG/EFI/boot/bootx64.efi" 2>/dev/null \
    || cp "$CHROOT/usr/lib/shim/shimx64.efi.signed" "$IMG/EFI/boot/bootx64.efi"
  cp "$CHROOT/usr/lib/shim/mmx64.efi" "$IMG/EFI/boot/mmx64.efi"
  cp "$CHROOT/usr/lib/grub/x86_64-efi-signed/gcdx64.efi.signed" "$IMG/EFI/boot/grubx64.efi"
  # EFI system partition image for El Torito
  local efi="$WORK/efiboot.img"
  rm -f "$efi"; mkfs.msdos -C -n ESP "$efi" 10240 >/dev/null
  mmd -i "$efi" ::/EFI ::/EFI/boot
  mcopy -i "$efi" "$IMG/EFI/boot/bootx64.efi" "$IMG/EFI/boot/mmx64.efi" "$IMG/EFI/boot/grubx64.efi" ::/EFI/boot/
  # BIOS: grub core image for El Torito + hybrid MBR, built with the image's own GRUB (same version as UEFI).
  mkdir -p "$CHROOT/tmp/biosbuild"
  cp "$HERE/config/grub-bios-stub.cfg" "$CHROOT/tmp/biosbuild/stub.cfg"
  mount_chroot
  chroot "$CHROOT" grub-mkstandalone --format=i386-pc --output=/tmp/biosbuild/core.img \
    --install-modules="linux16 linux normal iso9660 biosdisk memdisk search search_fs_file tar ls configfile test all_video gfxterm gfxmenu gfxterm_background png font loopback chain echo halt reboot" \
    --modules="linux16 linux normal iso9660 biosdisk search search_fs_file configfile test" --locales="" --fonts="" \
    "boot/grub/grub.cfg=/tmp/biosbuild/stub.cfg"
  cat "$CHROOT/usr/lib/grub/i386-pc/cdboot.img" "$CHROOT/tmp/biosbuild/core.img" >"$IMG/boot/grub/bios.img"
  cp "$CHROOT/usr/lib/grub/i386-pc/boot_hybrid.img" "$WORK/boot_hybrid.img"
  rm -rf "$CHROOT/tmp/biosbuild"
  umount_chroot
  (cd "$IMG" && find . -type f ! -name md5sum.txt ! -path './boot/grub/bios.img' -print0 | xargs -0 md5sum >md5sum.txt)
  xorriso -as mkisofs -iso-level 3 -full-iso9660-filenames -volid "$LABEL" \
    -eltorito-boot boot/grub/bios.img -no-emul-boot -boot-load-size 4 -boot-info-table --eltorito-catalog boot/grub/boot.cat \
    --grub2-boot-info --grub2-mbr "$WORK/boot_hybrid.img" \
    -eltorito-alt-boot -e --interval:appended_partition_2:all:: -no-emul-boot \
    -append_partition 2 0xef "$efi" -appended_part_as_gpt \
    -output "$ISO" "$IMG"
  (cd "$OUT" && sha256sum "$(basename "$ISO")" >"$(basename "$ISO").sha256")
  {
    echo "Rescue Linux $VERSION - built $(date -u '+%Y-%m-%d %H:%M UTC')"
    echo "Base: Ubuntu 26.04 LTS ($SUITE), kernel $(ls "$CHROOT"/boot/vmlinuz-* | sort -V | tail -1 | sed 's|.*/vmlinuz-||')"
    echo "Packages installed: $(chroot "$CHROOT" dpkg-query -W -f '.\n' | wc -l)"
    echo "ISO: $(basename "$ISO")  $(du -h "$ISO" | cut -f1)  sha256 $(cut -d' ' -f1 "$ISO.sha256")"
    echo
    echo "Packages from config/packages.list not in the archive:"
    cat "$CHROOT/root/missing-packages.txt" 2>/dev/null || echo "  none"
    echo
    echo "Extra tools (config/extras.sh). MISSING ones are fetched on the stick with: rescue-get-extras"
    cat "$CHROOT/opt/rescue-extras/STATUS.txt" 2>/dev/null
  } >"$OUT/BUILD-NOTES.txt"
  ls -lh "$ISO"
}

STAGES=("$@"); [ ${#STAGES[@]} -eq 0 ] && STAGES=(bootstrap packages extras overlay squash iso)
[ "$(id -u)" -eq 0 ] || { echo "Run as root (sudo)."; exit 1; }
for s in "${STAGES[@]}"; do "stage_$s"; done
log "done"
