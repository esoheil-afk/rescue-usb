#!/usr/bin/env bash
# Boot the ISO in QEMU (no KVM here, so software emulation) and take screenshots over time.
# Usage: boot-test.sh <iso> <mode: sb|uefi|bios> <outdir> <seconds> [interval]
set -u
ISO="$1"; MODE="$2"; OUT="$3"; DUR="$4"; INT="${5:-60}"
mkdir -p "$OUT"; rm -f "$OUT"/*.ppm "$OUT"/*.png
SOCK="$OUT/qmp.sock"; rm -f "$SOCK"
fw=()
# shellcheck disable=SC2054  # the commas belong to QEMU option values
case "$MODE" in
  sb)   cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd "$OUT/vars.fd"
        fw=(-machine q35,smm=on -global driver=cfi.pflash01,property=secure,value=on
            -drive if=pflash,format=raw,unit=0,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.ms.fd
            -drive if=pflash,format=raw,unit=1,file="$OUT/vars.fd") ;;
  uefi) cp /usr/share/OVMF/OVMF_VARS_4M.fd "$OUT/vars.fd"
        fw=(-machine q35 -drive if=pflash,format=raw,unit=0,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
            -drive if=pflash,format=raw,unit=1,file="$OUT/vars.fd") ;;
  bios) fw=(-machine pc) ;;
esac
qemu-system-x86_64 "${fw[@]}" -m 4096 -smp 4 -cpu max -accel tcg,thread=multi \
  -drive file="$ISO",media=cdrom,readonly=on,if=none,id=cd -device ide-cd,drive=cd,bootindex=0 \
  -netdev user,id=n0 -device e1000,netdev=n0 -vga std -display none \
  -qmp unix:"$SOCK",server,nowait -serial file:"$OUT/serial.log" &
QPID=$!
sleep 3
shot() {
  python3 - "$SOCK" "$1" <<'EOF'
import json, socket, sys
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); f = s.makefile("rw")
def cmd(c, **a):
    f.write(json.dumps({"execute": c, "arguments": a} if a else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r: return r
f.readline(); cmd("qmp_capabilities"); print(cmd("screendump", filename=sys.argv[2]))
EOF
}
t=0
while [ $t -le "$DUR" ] && kill -0 $QPID 2>/dev/null; do
  shot "$OUT/t$(printf %04d $t).ppm" >/dev/null
  sleep "$INT"; t=$((t+INT))
done
kill $QPID 2>/dev/null; wait $QPID 2>/dev/null
# PPM -> PNG without extra libraries
python3 - "$OUT" <<'EOF'
import glob, struct, sys, zlib
for p in sorted(glob.glob(sys.argv[1] + "/*.ppm")):
    d = open(p, "rb").read()
    parts = d.split(maxsplit=4); w, h = int(parts[1]), int(parts[2]); px = parts[4]
    raw = b"".join(b"\x00" + px[y*w*3:(y+1)*w*3] for y in range(h))
    def chunk(t, b): return struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    open(p[:-4] + ".png", "wb").write(png)
EOF
rm -f "$OUT"/*.ppm
ls "$OUT"
