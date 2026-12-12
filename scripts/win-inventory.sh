#!/usr/bin/env bash
# Menu: Report: Windows version, programs, drivers
# Read-only report of an offline Windows: version, computer name, local accounts, installed programs,
# drivers and services set to start automatically. Saved to the stick's Rescue-Reports folder.
#@LIB@
pick_windows ro
out="$(new_report windows-inventory.txt "$WIN")"
sw="$(ipath "$WIN" 'Windows\System32\config\SOFTWARE')"
sy="$(ipath "$WIN" 'Windows\System32\config\SYSTEM')"
sam="$(ipath "$WIN" 'Windows\System32\config\SAM')"
python3 -I - "$sw" "$sy" "$sam" >"$out" <<'PY'
import sys, hivex
sw, sy, sam = sys.argv[1:4]
def node(h, path):
    n = h.root()
    for p in path.split("\\"):
        n = h.node_get_child(n, p)
        if n is None: return None
    return n
def val(h, n, name):
    try:
        v = h.node_get_value(n, name)
        t, data = h.value_value(v)
        if t in (1, 2): return data.decode("utf-16-le", "replace").rstrip("\x00")
        if t == 4: return str(int.from_bytes(data[:4], "little"))
        return data.hex()
    except Exception: return ""
s = hivex.Hivex(sw); y = hivex.Hivex(sy)
cv = node(s, r"Microsoft\Windows NT\CurrentVersion")
build = val(s, cv, "CurrentBuild"); name = val(s, cv, "ProductName")
if build.isdigit() and int(build) >= 22000: name = name.replace("Windows 10", "Windows 11")
print("WINDOWS"); print(f"  {name} {val(s, cv, 'DisplayVersion')} build {build}.{val(s, cv, 'UBR')}")
print(f"  Edition: {val(s, cv, 'EditionID')}   Owner: {val(s, cv, 'RegisteredOwner')}")
sel = node(y, "Select"); cs = "ControlSet%03d" % int(val(y, sel, "Current") or 1)
print(f"  Computer name: {val(y, node(y, cs + r'\Control\ComputerName\ComputerName'), 'ComputerName')}")
print("\nLOCAL ACCOUNTS")
try:
    a = hivex.Hivex(sam); names = node(a, r"SAM\Domains\Account\Users\Names")
    for c in a.node_children(names): print("  " + a.node_name(c))
except Exception as e: print(f"  (could not read SAM: {e})")
print("\nINSTALLED PROGRAMS")
progs = set()
for key in (r"Microsoft\Windows\CurrentVersion\Uninstall", r"WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"):
    n = node(s, key)
    if n is None: continue
    for c in s.node_children(n):
        dn = val(s, c, "DisplayName")
        if dn and val(s, c, "SystemComponent") != "1":
            progs.add(f"{dn}  {val(s, c, 'DisplayVersion')}  ({val(s, c, 'Publisher')})")
for p in sorted(progs, key=str.lower): print("  " + p)
print(f"  -- {len(progs)} programs (per-user installs are not listed)")
print("\nDRIVERS AND SERVICES THAT START AUTOMATICALLY")
start = {"0": "boot", "1": "system", "2": "auto"}
svc = node(y, cs + r"\Services")
rows = []
for c in y.node_children(svc):
    st = val(y, c, "Start"); typ = val(y, c, "Type")
    if st not in start or not typ: continue
    kind = "driver" if typ in ("1", "2") else "service"
    rows.append(f"  {kind:7} {start[st]:6} {y.node_name(c):30} {val(y, c, 'ImagePath')}")
print("\n".join(sorted(rows)))
PY
chmod a+r "$out"
say "Saved: $out"; echo "($(wc -l <"$out") lines)"
