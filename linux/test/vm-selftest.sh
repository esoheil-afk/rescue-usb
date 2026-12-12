#!/usr/bin/env bash
# Boot the ISO with Secure Boot (QEMU/OVMF), plus a FAT "rescue stick" (RESCUE-USB.tag) as a USB disk.
# Takes screenshots, opens Online tools > Web browser (checks Falkon starts without spilling output over
# the menu), runs the self-test (T), then copies Rescue-Reports off the stick image into <outdir>/stickfiles.
# Usage: vm-selftest.sh <iso> <outdir>      (about 25 minutes without KVM; needs qemu-system-x86_64, ovmf,
#                                           dosfstools, mtools, python3; screenshots are PNG in <outdir>)
# Keys go in through QMP send-key. Software emulation is slow: wait for a menu to load before sending keys,
# and navigate with arrow keys (whiptail ignored digit hotkeys here).
set -u
ISO="$1"; OUT="$2"; mkdir -p "$OUT"
find "$OUT" -maxdepth 1 \( -name '*.ppm' -o -name '*.png' -o -name 'stick.img' -o -name 'qmp.sock' \) -delete
SOCK="$OUT/qmp.sock"
truncate -s 256M "$OUT/stick.img"; mkfs.vfat -n RESCUESTICK "$OUT/stick.img" >/dev/null
echo tag >"$OUT/RESCUE-USB.tag"; mcopy -i "$OUT/stick.img" "$OUT/RESCUE-USB.tag" ::/
cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd "$OUT/vars.fd"
qemu-system-x86_64 -machine q35,smm=on -global driver=cfi.pflash01,property=secure,value=on \
  -drive if=pflash,format=raw,unit=0,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.ms.fd \
  -drive if=pflash,format=raw,unit=1,file="$OUT/vars.fd" \
  -m 6144 -smp 4 -cpu max -accel tcg,thread=multi \
  -drive file="$ISO",media=cdrom,readonly=on,if=none,id=cd -device ide-cd,drive=cd,bootindex=0 \
  -device qemu-xhci -drive file="$OUT/stick.img",format=raw,if=none,id=st -device usb-storage,drive=st \
  -netdev user,id=n0 -device e1000,netdev=n0 -vga std -display none \
  -qmp unix:"$SOCK",server,nowait -serial file:"$OUT/serial.log" &
QPID=$!
sleep 3
q() { python3 - "$SOCK" "$@" <<'PY'
import json, socket, sys
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); f = s.makefile("rw")
def cmd(c, a=None):
    f.write(json.dumps({"execute": c, "arguments": a} if a else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r: return r
f.readline(); cmd("qmp_capabilities")
op = sys.argv[2]
if op == "shot": print(cmd("screendump", {"filename": sys.argv[3]}))
elif op == "key": print(cmd("send-key", {"keys": [{"type": "qcode", "data": k} for k in sys.argv[3].split("+")]}))
PY
}
shot() { q shot "$OUT/$1.ppm" >/dev/null; }
alive() { kill -0 $QPID 2>/dev/null; }
# Boot: software emulation is slow; screenshot every 2 minutes until 12 minutes.
for t in 240 480 600; do sleep 200; alive || break; shot "boot-$t"; done
# Online tools > Web browser: Falkon must open without its messages spilling over the menu.
for i in 1 2 3 4 5 6 7; do q key down; sleep 3; done; shot menu7; q key ret; sleep 45; q key down; sleep 4; q key down; sleep 4; shot menu-browser; q key ret
sleep 300; shot falkon
# Back to the toolkit (click its taskbar button area is unreliable; alt+tab), leave the submenu, run the self-test (T is first).
q key alt+tab; sleep 10; q key esc; sleep 20; shot main-again; q key ret
for t in 120 240; do sleep 120; alive || break; shot "selftest-$t"; done
kill $QPID 2>/dev/null; wait $QPID 2>/dev/null
python3 - "$OUT" <<'PY'
import glob, struct, sys, zlib
for p in sorted(glob.glob(sys.argv[1] + "/*.ppm")):
    d = open(p, "rb").read(); parts = d.split(maxsplit=4); w, h = int(parts[1]), int(parts[2]); px = parts[4]
    raw = b"".join(b"\x00" + px[y*w*3:(y+1)*w*3] for y in range(h))
    def chunk(t, b): return struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b) & 0xffffffff)
    open(p[:-4] + ".png", "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
PY
find "$OUT" -maxdepth 1 -name '*.ppm' -delete
mdir -/ -i "$OUT/stick.img" ::/ 2>&1 | tail -20
mkdir -p "$OUT/stickfiles"; mcopy -s -n -i "$OUT/stick.img" ::/Rescue-Reports "$OUT/stickfiles/" 2>&1 | tail -3
ls -R "$OUT/stickfiles" | head
