#!/usr/bin/env python3
"""Copy the third-party drivers of an offline Windows to a folder, like Driver Backup /
DriverStore Explorer. Third-party drivers are the Windows\\INF\\oem*.inf files; each one is a copy
of an .inf inside Windows\\System32\\DriverStore\\FileRepository\\<name>_<hash>\\, which holds the
whole driver package.

usage: driverexport.py <windows-root> <destination>
"""
import hashlib
import os
import re
import shutil
import sys


def find_ci(root, *parts):
    cur = root
    for p in parts:
        hit = next((n for n in os.listdir(cur) if n.lower() == p.lower()), None)
        if hit is None:
            return None
        cur = os.path.join(cur, hit)
    return cur


def inf_info(path):
    """Provider, Class and DriverVer from an .inf's [Version] section (UTF-16 or ANSI)."""
    raw = open(path, "rb").read()
    text = raw.decode("utf-16", "replace") if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else raw.decode("latin-1")
    strings = dict(re.findall(r"(?im)^\s*([\w.]+)\s*=\s*\"?([^\"\r\n;]*)\"?", text.split("[Strings]", 1)[-1])) if "[Strings]" in text else {}

    def get(key):
        m = re.search(rf"(?im)^\s*{key}\s*=\s*([^\r\n;]*)", text)
        if not m:
            return ""
        v = m.group(1).strip().strip('"')
        if v.startswith("%") and v.endswith("%"):
            v = strings.get(v.strip("%"), v)
        return v.strip()
    return get("Provider"), get("Class"), get("DriverVer")


def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def main():
    root, dest = sys.argv[1], sys.argv[2]
    infdir = find_ci(root, "Windows", "INF")
    repo = find_ci(root, "Windows", "System32", "DriverStore", "FileRepository")
    if not infdir or not repo:
        sys.exit("No Windows\\INF or DriverStore found: is this a Windows partition?")
    oems = sorted((f for f in os.listdir(infdir) if re.fullmatch(r"(?i)oem\d+\.inf", f)),
                  key=lambda f: int(re.sub(r"\D", "", f)))
    if not oems:
        print("No third-party drivers installed (only Microsoft's own).")
        return
    # Index every .inf in the driver store by (size, hash) to match oemNN.inf to its package folder.
    by_size = {}
    for pkg in os.listdir(repo):
        pdir = os.path.join(repo, pkg)
        if not os.path.isdir(pdir):
            continue
        for f in os.listdir(pdir):
            if f.lower().endswith(".inf"):
                p = os.path.join(pdir, f)
                by_size.setdefault(os.path.getsize(p), []).append(p)
    os.makedirs(dest, exist_ok=True)
    total, copied, rows = 0, 0, []
    for oem in oems:
        op = os.path.join(infdir, oem)
        prov, cls, ver = inf_info(op)
        h = sha(op)
        match = next((p for p in by_size.get(os.path.getsize(op), []) if sha(p) == h), None)
        if not match:
            rows.append(f"{oem:10} {cls[:14]:14} {prov[:28]:28} {ver[:24]:24} package not found")
            continue
        pkg = os.path.dirname(match)
        name = f"{cls or 'Other'}/{os.path.basename(pkg)}"
        target = os.path.join(dest, re.sub(r"[^\w./-]", "_", name))
        if not os.path.exists(target):
            shutil.copytree(pkg, target)
        size = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(target) for f in fs)
        total += size
        copied += 1
        rows.append(f"{oem:10} {cls[:14]:14} {prov[:28]:28} {ver[:24]:24} {size / 1e6:6.1f} MB")
    print(f"{'INF':10} {'Class':14} {'Provider':28} {'Date, version':24} Size")
    print("\n".join(rows))
    print(f"\nCopied {copied} of {len(oems)} driver packages ({total / 1e6:.1f} MB) to {dest}")


if __name__ == "__main__":
    main()
