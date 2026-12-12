#!/usr/bin/env python3
"""Windows product keys, like ShowKeyPlus: the key stored in the PC's firmware (ACPI MSDM table,
on PCs sold with Windows 8 or newer) and the key of an installed, offline Windows (registry).

usage: winkey.py [<windows-root>]
"""
import os
import sys

CHARS = "BCDFGHJKMPQRTVWXY2346789"


def firmware_key():
    p = "/sys/firmware/acpi/tables/MSDM"
    try:
        data = open(p, "rb").read()
    except OSError:
        return None
    key = data[56:85].decode("ascii", "replace").strip("\0 ")
    return key if len(key) == 29 else None


def decode_dpid(dpid):
    """DigitalProductId (registry) -> product key. Handles Windows 8+ keys with the 'N' marker."""
    if not dpid or len(dpid) < 67:
        return None
    k = bytearray(dpid[52:67])
    win8 = (k[14] // 6) & 1
    k[14] = (k[14] & 0xF7) | ((win8 & 2) * 4)
    out = ""
    last = 0
    for _ in range(25):
        cur = 0
        for j in range(14, -1, -1):
            cur = cur * 256 + k[j]
            k[j] = cur // 24
            cur %= 24
        out = CHARS[cur] + out
        last = cur
    if win8:
        out = out[1:last + 1] + "N" + out[last + 1:]
    key = "-".join(out[i:i + 5] for i in range(0, 25, 5))
    return None if key == "BBBBB-BBBBB-BBBBB-BBBBB-BBBBB" else key


def registry(root):
    import hivex
    sw = None
    for name in os.listdir(os.path.join(root, *find_ci(root, "Windows/System32/config"))):
        if name.upper() == "SOFTWARE":
            sw = os.path.join(root, *find_ci(root, "Windows/System32/config"), name)
    if not sw:
        return {}
    h = hivex.Hivex(sw)
    node = h.root()
    for part in ["Microsoft", "Windows NT", "CurrentVersion"]:
        node = next((c for c in h.node_children(node) if h.node_name(c).lower() == part.lower()), None)
        if node is None:
            return {}
    vals = {h.value_key(v): v for v in h.node_values(node)}

    def s(name):
        v = vals.get(name)
        if v is None:
            return ""
        t, raw = h.value_value(v)
        if t in (1, 2):
            return raw.decode("utf-16-le", "replace").rstrip("\0")
        if t == 4:
            return str(int.from_bytes(raw[:4], "little"))
        return raw

    info = {k: s(k) for k in ("ProductName", "EditionID", "DisplayVersion", "CurrentBuild", "RegisteredOwner")}
    dp = vals.get("DigitalProductId")
    info["Key"] = decode_dpid(h.value_value(dp)[1]) if dp is not None else None
    build = int(info["CurrentBuild"] or 0)
    if build >= 22000 and "Windows 10" in info["ProductName"]:
        info["ProductName"] = info["ProductName"].replace("Windows 10", "Windows 11")  # the registry never says 11
    return info


def find_ci(root, path):
    parts, cur = [], root
    for p in path.split("/"):
        hit = next((n for n in os.listdir(cur) if n.lower() == p.lower()), None)
        if hit is None:
            raise FileNotFoundError(path)
        parts.append(hit)
        cur = os.path.join(cur, hit)
    return parts


def main():
    print("Windows product keys")
    print("====================")
    fk = firmware_key()
    print("Key in this PC's firmware (OEM, used automatically when Windows is reinstalled):")
    print("  " + (fk or "none (PC sold without Windows, or a retail/volume licence)"))
    if len(sys.argv) > 1:
        try:
            info = registry(sys.argv[1])
        except Exception as e:  # unreadable hive, not a Windows root
            info = {}
            print(f"\nCould not read the Windows registry: {e}")
        if info:
            print("\nInstalled Windows:")
            print(f"  Edition:  {info['ProductName']} ({info['EditionID']}) {info['DisplayVersion']}, build {info['CurrentBuild']}")
            if info.get("RegisteredOwner"):
                print(f"  Owner:    {info['RegisteredOwner']}")
            k = info.get("Key")
            print(f"  Key:      {k or 'not stored (digital licence or removed)'}")
            if k and k.startswith(("VK7JG", "W269N", "TX9XD", "YTMG3", "NPPR9")):
                print("            (a generic Microsoft key: the real licence is a digital licence tied to")
                print("             this PC or a Microsoft account, and reactivates by itself after a reinstall)")
    print("\nWindows 10/11 on the same PC usually reactivates by itself after a clean install (digital licence).")


if __name__ == "__main__":
    main()
