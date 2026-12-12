#!/usr/bin/env python3
"""Read-only disk surface scan, like Victoria or HDDScan: reads the disk block by block (direct
I/O, no cache), times every read and counts slow and unreadable blocks. Never writes.

usage: surfacescan.py <device> <percent> <csv-out>
  percent 100 = whole disk; smaller = evenly spread sample (a quick check).
"""
import mmap
import os
import sys
import time

BLOCK = 1 << 20          # 1 MiB per read
SLOW_MS = (50, 150, 500)  # Victoria-style buckets: fine / slow / very slow / dead


def main():
    dev, pct, csv = sys.argv[1], float(sys.argv[2]), sys.argv[3]
    fd = os.open(dev, os.O_RDONLY | os.O_DIRECT)
    size = os.lseek(fd, 0, os.SEEK_END)
    nblocks = size // BLOCK
    step = max(1, round(100 / pct)) if pct < 100 else 1
    todo = range(0, nblocks, step)
    buf = mmap.mmap(-1, BLOCK)
    buckets = [0, 0, 0, 0]
    errors = []
    slowest = []
    start = time.time()
    last_print = 0
    with open(csv, "w") as out:
        out.write("offset_mb,ms,status\n")
        for i, b in enumerate(todo):
            t0 = time.perf_counter()
            try:
                n = os.preadv(fd, [buf], b * BLOCK)
                ok = n == BLOCK
            except OSError:
                ok = False
            ms = (time.perf_counter() - t0) * 1000
            if not ok:
                errors.append(b)
                out.write(f"{b},{ms:.0f},ERROR\n")
            else:
                k = 0 if ms < SLOW_MS[0] else 1 if ms < SLOW_MS[1] else 2 if ms < SLOW_MS[2] else 3
                buckets[k] += 1
                if k >= 2:
                    out.write(f"{b},{ms:.0f},slow\n")
                    slowest.append((ms, b))
            now = time.time()
            if now - last_print > 1 or i == len(todo) - 1:
                done = (i + 1) / len(todo)
                speed = (i + 1) * BLOCK / 1e6 / max(now - start, 0.001)
                eta = (now - start) / done - (now - start)
                print(f"\r  {done * 100:5.1f}%  {speed:6.0f} MB/s  ok {buckets[0]}  slow {buckets[1]}  "
                      f"very slow {buckets[2] + buckets[3]}  unreadable {len(errors)}  "
                      f"left {int(eta // 60)}:{int(eta % 60):02d}   ", end="", flush=True)
                last_print = now
    os.close(fd)
    print("\n")
    tested = len(todo)
    print(f"Tested {tested} MB of {size / 1e9:.1f} GB ({'whole disk' if step == 1 else f'every {step}th MB'}) "
          f"in {int((time.time() - start) // 60)} min, average {tested / max(time.time() - start, 0.001):.0f} MB/s")
    print(f"  under {SLOW_MS[0]} ms:      {buckets[0]}")
    print(f"  {SLOW_MS[0]}-{SLOW_MS[1]} ms:        {buckets[1]}")
    print(f"  {SLOW_MS[1]}-{SLOW_MS[2]} ms:       {buckets[2]}")
    print(f"  over {SLOW_MS[2]} ms:      {buckets[3]}")
    print(f"  unreadable:         {len(errors)}")
    if errors:
        print("  first unreadable at MB: " + ", ".join(str(e) for e in errors[:10]))
    if slowest:
        print("  slowest at MB: " + ", ".join(f"{b} ({ms:.0f} ms)" for ms, b in sorted(slowest, reverse=True)[:5]))
    if errors:
        verdict = "FAIL: unreadable areas. Copy important data off NOW (menu 5: ddrescue), then replace the disk."
    elif buckets[3] > 0 or buckets[2] > max(5, tested // 1000):
        verdict = "WARN: many slow areas; the disk is wearing out. Back up and check SMART (disk health)."
    else:
        verdict = "PASS: every block read without errors."
    print("\nRESULT: " + verdict)
    print("Note: SSDs rarely show slow areas until they fail; check their SMART 'Percentage Used' too.")
    sys.exit(2 if errors else 0)


if __name__ == "__main__":
    main()
