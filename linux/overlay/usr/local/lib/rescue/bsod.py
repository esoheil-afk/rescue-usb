#!/usr/bin/env python3
"""Blue screen history of an offline Windows, like BlueScreenView: reads the crash dump headers in
Windows\\Minidump and Windows\\MEMORY.DMP and shows the stop code, its name and what usually causes it.

usage: bsod.py <windows-root>            full history
       bsod.py --brief <windows-root>    one line about the last 30 days (used by rescue-whynoboot)
"""
import datetime
import glob
import os
import struct
import sys

NAMES = {
    0x0A: ("IRQL_NOT_LESS_OR_EQUAL", "a driver touched memory it should not: update or remove recently added drivers"),
    0x1A: ("MEMORY_MANAGEMENT", "often faulty RAM: run the RAM test or burn-in test"),
    0x1E: ("KMODE_EXCEPTION_NOT_HANDLED", "a driver crashed"),
    0x3B: ("SYSTEM_SERVICE_EXCEPTION", "a driver or system file crashed; graphics drivers are common"),
    0x50: ("PAGE_FAULT_IN_NONPAGED_AREA", "faulty RAM, a bad driver or antivirus"),
    0x7A: ("KERNEL_DATA_INPAGE_ERROR", "the disk could not be read: check disk health and cables"),
    0x7B: ("INACCESSIBLE_BOOT_DEVICE", "Windows cannot see its disk: storage mode changed (if the BIOS was switched from RAID/VMD to AHCI, switch it back), or a storage driver problem"),
    0x7E: ("SYSTEM_THREAD_EXCEPTION_NOT_HANDLED", "a driver crashed"),
    0x7F: ("UNEXPECTED_KERNEL_MODE_TRAP", "hardware: RAM, overheating or overclocking"),
    0x9F: ("DRIVER_POWER_STATE_FAILURE", "a driver hung during sleep or shutdown"),
    0xA0: ("INTERNAL_POWER_ERROR", "power management or hibernation problem"),
    0xC2: ("BAD_POOL_CALLER", "a driver misused memory"),
    0xC5: ("DRIVER_CORRUPTED_EXPOOL", "a driver corrupted memory"),
    0xD1: ("DRIVER_IRQL_NOT_LESS_OR_EQUAL", "a driver (often network or graphics) touched bad memory"),
    0xEF: ("CRITICAL_PROCESS_DIED", "a core Windows process stopped: damaged system files or disk"),
    0xF4: ("CRITICAL_OBJECT_TERMINATION", "a core process ended: often a failing disk"),
    0x101: ("CLOCK_WATCHDOG_TIMEOUT", "a CPU core stopped responding: overheating, overclock or BIOS"),
    0x109: ("CRITICAL_STRUCTURE_CORRUPTION", "kernel memory changed: bad RAM, driver or rootkit"),
    0x116: ("VIDEO_TDR_FAILURE", "the graphics driver or card stopped responding"),
    0x117: ("VIDEO_TDR_TIMEOUT_DETECTED", "the graphics driver or card stopped responding"),
    0x119: ("VIDEO_SCHEDULER_INTERNAL_ERROR", "graphics driver problem"),
    0x124: ("WHEA_UNCORRECTABLE_ERROR", "a hardware error: CPU, RAM, overheating, overclock or power"),
    0x133: ("DPC_WATCHDOG_VIOLATION", "a driver hung, often storage (SSD firmware) or network"),
    0x139: ("KERNEL_SECURITY_CHECK_FAILURE", "a driver or memory corruption"),
    0x13A: ("KERNEL_MODE_HEAP_CORRUPTION", "a driver corrupted memory"),
    0x154: ("UNEXPECTED_STORE_EXCEPTION", "disk or storage driver problem"),
    0x15F: ("CONNECTED_STANDBY_WATCHDOG_TIMEOUT_LIVEDUMP", "a driver hung during sleep"),
    0x1D8: ("SYNTHETIC_WATCHDOG_TIMEOUT", "the system stopped responding"),
    0xC000021A: ("WINLOGON_FATAL_ERROR", "damaged system files or a bad update"),
}


def read_header(path):
    with open(path, "rb") as f:
        h = f.read(0x80)
    if len(h) < 0x60:
        return None
    if h[:8] == b"PAGEDU64":
        code = struct.unpack_from("<I", h, 0x38)[0]
        params = struct.unpack_from("<4Q", h, 0x40)
        return code, params
    if h[:8] == b"PAGEDUMP":
        code = struct.unpack_from("<I", h, 0x20)[0]
        params = struct.unpack_from("<4I", h, 0x24)
        return code, params
    return None


def find_ci(root, *parts):
    cur = root
    for p in parts:
        hit = next((n for n in os.listdir(cur) if n.lower() == p.lower()), None)
        if hit is None:
            return None
        cur = os.path.join(cur, hit)
    return cur


def dump_files(root):
    win = find_ci(root, "Windows")
    files = []
    if win:
        md = find_ci(win, "Minidump")
        if md:
            files += glob.glob(os.path.join(md, "*.[dD][mM][pP]"))
        full = find_ci(win, "MEMORY.DMP")
        if full:
            files.append(full)
    files.sort(key=os.path.getmtime, reverse=True)
    return files


def brief(root, days=30):
    """Print one line: how many crash dumps in the last `days` days and the newest one's stop code."""
    cutoff = datetime.datetime.now().timestamp() - days * 86400
    recent = [f for f in dump_files(root) if os.path.getmtime(f) >= cutoff]
    if not recent:
        print(f"no blue screens in the last {days} days")
        return
    hdr = read_header(recent[0])
    when = datetime.datetime.fromtimestamp(os.path.getmtime(recent[0])).strftime("%Y-%m-%d")
    what = "unreadable dump"
    if hdr:
        name, hint = NAMES.get(hdr[0], ("unknown stop code", ""))
        what = f"0x{hdr[0]:08X} {name}" + (f" ({hint})" if hint else "")
    print(f"{len(recent)} blue screen(s) in the last {days} days; newest {when}: {what}")


def main():
    if len(sys.argv) > 2 and sys.argv[1] == "--brief":
        brief(sys.argv[2])
        return
    root = sys.argv[1]
    files = dump_files(root)
    print("Blue screen history (newest first)")
    print("==================================")
    if not files:
        print("No crash dumps found. Either Windows has not crashed, or dumps are switched off or were")
        print("cleaned up (Disk Cleanup removes them).")
        return
    counts = {}
    for f in files:
        when = datetime.datetime.fromtimestamp(os.path.getmtime(f)).strftime("%Y-%m-%d %H:%M")
        hdr = read_header(f)
        if not hdr:
            print(f"{when}  {os.path.basename(f)}: not a readable crash dump")
            continue
        code, params = hdr
        name, hint = NAMES.get(code, ("", ""))
        counts[code] = counts.get(code, 0) + 1
        print(f"{when}  0x{code:08X} {name}")
        print(f"                  file {os.path.basename(f)}, parameters " + " ".join(f"{p:#x}" for p in params))
        if hint:
            print(f"                  usual cause: {hint}")
    print("\nSummary:")
    for code, n in sorted(counts.items(), key=lambda x: -x[1]):
        print(f"  {n} x 0x{code:08X} {NAMES.get(code, ('unknown stop code',))[0]}")
    print("\nThe same stop code again and again points at one cause; different codes every time point at")
    print("hardware (RAM, overheating, power). The driver name itself is inside the dump: open the dump")
    print("with WinDbg on a working Windows PC for the full analysis.")


if __name__ == "__main__":
    main()
