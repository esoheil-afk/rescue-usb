#!/usr/bin/env python3
"""Offline "Autoruns" for a mounted Windows volume.

Lists what starts automatically: registry Run keys (machine and every user), Winlogon,
AppInit_DLLs, Image File Execution Options debuggers, services and drivers, scheduled
tasks and Startup folders. For each item it finds the file on the mounted volume, hashes it,
reads its Authenticode signer and flags things worth a look.

Usage: winautoruns.py <windows-root> [--csv out.csv] [--files-only]
"""
import argparse
import csv
import hashlib
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

try:
    import hivex
except ImportError:
    sys.exit("python3-hivex is not installed")

ROOT = ""


# ---------------------------------------------------------------- paths ---------------------------
def ipath(*parts):
    """Case-insensitive join under ROOT. Returns the real path or None."""
    cur = ROOT
    for part in "\\".join(parts).replace("/", "\\").split("\\"):
        if not part or part == ".":
            continue
        try:
            names = os.listdir(cur)
        except OSError:
            return None
        hit = next((n for n in names if n.lower() == part.lower()), None)
        if hit is None:
            return None
        cur = os.path.join(cur, hit)
    return cur


ENV = {
    "systemroot": "Windows", "windir": "Windows", "systemdrive": "",
    "programfiles": "Program Files", "programfiles(x86)": "Program Files (x86)",
    "programw6432": "Program Files", "commonprogramfiles": "Program Files\\Common Files",
    "commonprogramfiles(x86)": "Program Files (x86)\\Common Files",
    "programdata": "ProgramData", "allusersprofile": "ProgramData", "public": "Users\\Public",
}


def split_command(cmd, user=None):
    """Turn a Windows command line into (windows_path, args)."""
    c = cmd.strip()
    if not c:
        return "", ""
    if c.startswith('"'):
        end = c.find('"', 1)
        exe, args = (c[1:end], c[end + 1:].strip()) if end > 0 else (c[1:], "")
    else:
        # Unquoted paths with spaces: take the longest prefix ending in a known extension.
        m = re.match(r"(.+?\.(?:exe|dll|sys|bat|cmd|com|ps1|vbs|js|scr|cpl|msc))(?:\s|$)(.*)", c, re.I)
        exe, args = (m.group(1), m.group(2)) if m else (c.split(" ", 1)[0], c.split(" ", 1)[1] if " " in c else "")
    return exe, args


def to_volume_path(winpath, user=None):
    """Map a Windows path to a path on the mounted volume (None if not found)."""
    p = winpath.strip().strip('"')
    if not p:
        return None
    def env(m):
        k = m.group(1).lower()
        if k in ("userprofile",) and user:
            return "Users\\" + user
        if k in ("appdata",) and user:
            return "Users\\" + user + "\\AppData\\Roaming"
        if k in ("localappdata", "temp", "tmp") and user:
            return "Users\\" + user + ("\\AppData\\Local" if k == "localappdata" else "\\AppData\\Local\\Temp")
        return ENV.get(k, m.group(0))
    p = re.sub(r"%([^%]+)%", env, p)
    p = re.sub(r"^\\\?\?\\", "", p)                 # \??\C:\...
    p = re.sub(r"^\\SystemRoot\\", lambda m: "Windows\\", p, flags=re.I)
    p = re.sub(r"^[A-Za-z]:\\", "", p)              # assume the scanned volume is C:
    if re.match(r"^system32\\", p, re.I):
        p = "Windows\\" + p
    if "\\" not in p:                                # bare name: look in System32, then Windows
        for d in ("Windows\\System32", "Windows"):
            for cand in (p, p + ".exe"):
                r = ipath(d, cand)
                if r:
                    return r
        return None
    r = ipath(p)
    if r is None and not os.path.splitext(p)[1]:
        r = ipath(p + ".exe")
    return r


# ---------------------------------------------------------------- file checks --------------------
_sig_cache = {}


def signer(path):
    if path in _sig_cache:
        return _sig_cache[path]
    out = ""
    try:
        r = subprocess.run(["osslsigncode", "verify", "-in", path], capture_output=True, text=True, timeout=30)
        text = r.stdout + r.stderr
        if "No signature found" in text:
            out = "UNSIGNED"
        else:
            m = re.search(r"Signer's certificate:.*?Subject:\s*(.+)", text, re.S)
            if m:
                cn = re.search(r"CN\s*=\s*([^,/\n]+)", m.group(1))
                out = (cn.group(1) if cn else m.group(1).splitlines()[0]).strip()
            else:
                out = "?"
    except Exception:
        out = "?"
    _sig_cache[path] = out
    return out


def sha256(path):
    h = hashlib.sha256()
    try:
        with open(path, "rb") as f:
            for b in iter(lambda: f.read(1 << 20), b""):
                h.update(b)
        return h.hexdigest()
    except OSError:
        return ""


SUSPICIOUS_DIRS = re.compile(r"\\(appdata|temp|users\\public|programdata|\$recycle\.bin|downloads)\\", re.I)
LOLBINS = re.compile(r"(powershell|pwsh|wscript|cscript|mshta|rundll32|regsvr32|cmd\.exe|certutil|bitsadmin|wmic)", re.I)
BADARGS = re.compile(r"(-enc|-encodedcommand|frombase64|downloadstring|iex\b|invoke-expression|http[s]?://|javascript:|vbscript:|-w(indowstyle)? h)", re.I)


def assess(entry):
    flags = []
    win = entry["command"]
    path = entry["file"]
    if not path:
        flags.append("file not found")
    else:
        sig = entry["signer"]
        if sig == "UNSIGNED":
            # Most Windows system files are catalog-signed, which this check cannot see.
            if not re.search(r"/windows/(system32|syswow64)/", path, re.I):
                flags.append("unsigned")
        if SUSPICIOUS_DIRS.search("\\" + os.path.relpath(path, ROOT).replace("/", "\\") + "\\"):
            flags.append("runs from user/temp/programdata folder")
    if LOLBINS.search(os.path.basename(entry["windows_path"] or "")) and BADARGS.search(win):
        flags.append("script host with download/encoded command")
    elif BADARGS.search(win):
        flags.append("suspicious arguments")
    entry["flags"] = "; ".join(flags)
    return entry


# ---------------------------------------------------------------- registry -----------------------
def open_hive(path):
    try:
        return hivex.Hivex(path) if path else None
    except Exception as e:
        print(f"cannot open hive {path}: {e}", file=sys.stderr)
        return None


def node(h, keypath):
    n = h.root()
    for part in keypath.split("\\"):
        if not part:
            continue
        n = h.node_get_child(n, part)
        if n is None:
            return None
    return n


def values(h, n):
    out = {}
    for v in h.node_values(n):
        name = h.value_key(v) or "(Default)"
        t, raw = h.value_value(v)
        try:
            if t in (1, 2):          # REG_SZ, REG_EXPAND_SZ
                val = raw.decode("utf-16le", "replace").rstrip("\x00")
            elif t == 7:             # REG_MULTI_SZ
                val = " ".join(s for s in raw.decode("utf-16le", "replace").split("\x00") if s)
            elif t == 4:             # REG_DWORD
                val = int.from_bytes(raw[:4], "little")
            else:
                val = raw
        except Exception:
            val = raw
        out[name] = val
    return out


def run_keys(h, prefix, hive_label, user, entries):
    keys = [
        "Microsoft\\Windows\\CurrentVersion\\Run",
        "Microsoft\\Windows\\CurrentVersion\\RunOnce",
        "Microsoft\\Windows\\CurrentVersion\\RunOnceEx",
        "Microsoft\\Windows\\CurrentVersion\\Policies\\Explorer\\Run",
        "Wow6432Node\\Microsoft\\Windows\\CurrentVersion\\Run",
        "Wow6432Node\\Microsoft\\Windows\\CurrentVersion\\RunOnce",
    ]
    for k in keys:
        n = node(h, prefix + k)
        if n is None:
            continue
        for name, val in values(h, n).items():
            if isinstance(val, str) and val:
                add(entries, f"{hive_label}\\{k}", name, val, user)


def winlogon_etc(sw, entries):
    n = node(sw, "Microsoft\\Windows NT\\CurrentVersion\\Winlogon")
    if n:
        v = values(sw, n)
        for name, normal in (("Userinit", r"c:\windows\system32\userinit.exe,"), ("Shell", "explorer.exe")):
            val = str(v.get(name, ""))
            if val and val.strip().lower() != normal:
                for part in [p for p in val.split(",") if p.strip()]:
                    add(entries, "HKLM\\...\\Winlogon", name, part.strip(), None)
    n = node(sw, "Microsoft\\Windows NT\\CurrentVersion\\Windows")
    if n:
        v = values(sw, n)
        if str(v.get("AppInit_DLLs", "")).strip():
            for part in re.split(r"[ ,]", str(v["AppInit_DLLs"])):
                if part:
                    add(entries, "HKLM\\...\\Windows\\AppInit_DLLs", "AppInit_DLLs", part, None)
    n = node(sw, "Microsoft\\Windows NT\\CurrentVersion\\Image File Execution Options")
    if n:
        for c in sw.node_children(n):
            v = values(sw, c)
            if "Debugger" in v and str(v["Debugger"]).strip():
                add(entries, "HKLM\\...\\Image File Execution Options", sw.node_name(c) + " Debugger", str(v["Debugger"]), None)


def services(sy, entries):
    sel = node(sy, "Select")
    cur = values(sy, sel).get("Current", 1) if sel else 1
    base = node(sy, f"ControlSet{int(cur):03d}\\Services")
    if base is None:
        return
    start_names = {0: "boot", 1: "system", 2: "auto"}
    for s in sy.node_children(base):
        v = values(sy, s)
        start = v.get("Start")
        if start not in start_names or "ImagePath" not in v:
            continue
        name = sy.node_name(s)
        img = str(v["ImagePath"])
        kind = "driver" if isinstance(v.get("Type"), int) and v["Type"] in (1, 2) else "service"
        add(entries, f"Services ({kind}, {start_names[start]})", name, img, None)
        p = sy.node_get_child(s, "Parameters")
        if p is not None:
            dll = values(sy, p).get("ServiceDll")
            if dll:
                add(entries, f"Services ServiceDll ({start_names[start]})", name, str(dll), None)


def tasks(entries):
    tdir = ipath("Windows", "System32", "Tasks")
    if not tdir:
        return
    for dp, _, files in os.walk(tdir):
        for f in files:
            full = os.path.join(dp, f)
            try:
                data = open(full, "rb").read()
                text = data.decode("utf-16") if data[:2] in (b"\xff\xfe", b"\xfe\xff") else data.decode("utf-8", "replace")
                text = re.sub(r'\sxmlns="[^"]+"', "", text, count=1)
                t = ET.fromstring(text.split("?>", 1)[-1] if text.lstrip().startswith("<?") else text)
            except Exception:
                continue
            enabled = (t.findtext(".//Settings/Enabled") or "true").lower() != "false"
            for ex in t.iter("Exec"):
                cmd = (ex.findtext("Command") or "").strip()
                args = (ex.findtext("Arguments") or "").strip()
                if cmd:
                    name = os.path.relpath(full, tdir) + ("" if enabled else " (disabled)")
                    add(entries, "Scheduled task", name, f'"{cmd}" {args}' if " " in cmd and not cmd.startswith('"') else f"{cmd} {args}", None)


def startup_folders(entries):
    dirs = []
    d = ipath("ProgramData", "Microsoft", "Windows", "Start Menu", "Programs", "Startup")
    if d:
        dirs.append((d, None))
    users = ipath("Users")
    for u in sorted(os.listdir(users)) if users else []:
        d = ipath("Users", u, "AppData", "Roaming", "Microsoft", "Windows", "Start Menu", "Programs", "Startup")
        if d:
            dirs.append((d, u))
    for d, u in dirs:
        for f in sorted(os.listdir(d)):
            if f.lower() == "desktop.ini":
                continue
            rel = os.path.relpath(os.path.join(d, f), ROOT).replace("/", "\\")
            add(entries, "Startup folder" + (f" ({u})" if u else ""), f, f'"{rel}"', u)


def add(entries, location, name, command, user):
    wp, args = split_command(command, user)
    path = to_volume_path(wp, user) if wp else None
    if path and os.path.isdir(path):
        path = None
    e = {"location": location, "name": name, "user": user or "", "command": command,
         "windows_path": wp, "file": path or "", "sha256": sha256(path) if path else "",
         "signer": signer(path) if path else ""}
    entries.append(assess(e))


# ---------------------------------------------------------------- main ---------------------------
def main():
    global ROOT
    ap = argparse.ArgumentParser()
    ap.add_argument("root")
    ap.add_argument("--csv")
    ap.add_argument("--files-only", action="store_true", help="print resolved file paths only")
    ap.add_argument("--all", action="store_true", help="also list Microsoft-signed items")
    a = ap.parse_args()
    ROOT = os.path.abspath(a.root)

    entries = []
    sw = open_hive(ipath("Windows", "System32", "config", "SOFTWARE"))
    sy = open_hive(ipath("Windows", "System32", "config", "SYSTEM"))
    if sw:
        run_keys(sw, "", "HKLM\\SOFTWARE", None, entries)
        winlogon_etc(sw, entries)
    if sy:
        services(sy, entries)
    users = ipath("Users")
    for u in sorted(os.listdir(users)) if users else []:
        nt = ipath("Users", u, "NTUSER.DAT")
        h = open_hive(nt) if nt else None
        if h:
            run_keys(h, "Software\\", f"HKCU({u})\\Software", u, entries)
    tasks(entries)
    startup_folders(entries)

    if a.files_only:
        for p in sorted({e["file"] for e in entries if e["file"]}):
            print(p)
        return

    if a.csv:
        with open(a.csv, "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(entries[0].keys()) if entries else ["location"])
            w.writeheader()
            w.writerows(entries)

    def is_ms(e):
        return e["signer"].startswith("Microsoft") and not e["flags"]
    flagged = [e for e in entries if e["flags"]]
    other = [e for e in entries if not e["flags"] and (a.all or not is_ms(e))]
    hidden = len(entries) - len(flagged) - len(other)

    print(f"Windows startup items on {ROOT}: {len(entries)} total, {len(flagged)} flagged, "
          f"{hidden} Microsoft-signed items hidden (use --all to show)\n")
    for title, group in (("FLAGGED - look at these first", flagged), ("Other non-Microsoft items", other)):
        print("=" * 100)
        print(title)
        print("=" * 100)
        for e in group:
            print(f"[{e['location']}] {e['name']}" + (f"  user={e['user']}" if e['user'] else ""))
            print(f"    command: {e['command']}")
            print(f"    file:    {e['file'] or '(not found)'}")
            if e["file"]:
                print(f"    signer:  {e['signer']}    sha256: {e['sha256']}")
            if e["flags"]:
                print(f"    FLAGS:   {e['flags']}")
            print()
    print("Notes: 'unsigned' is not checked for files in System32/SysWOW64 because most of them are")
    print("catalog-signed. Signer names are read from the file and the chain is not verified.")
    print("WMI event subscriptions and browser extensions are not covered.")


if __name__ == "__main__":
    main()
