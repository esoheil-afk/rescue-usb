#!/usr/bin/env python3
"""Build MyApps/Applications/Malware Removal/MicrosoftSafetyScanner.script.

Inputs:
  src/MicrosoftSafetyScanner.template.script  script body, with @@LAUNCHER@@ marker
  src/Run-MSERT.cmd                            launcher written into the PE image
  --icons <PhoenixPE McAfee Stinger.script>    source of the standard interface icons

The launcher is turned into PEBakery TXTAddLine lines. Escapes: % -> #$p, " -> #$q, # -> ##.
Commas are rejected because PEBakery splits arguments on them.
"""
import argparse
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "src" / "MicrosoftSafetyScanner.template.script"
LAUNCHER = ROOT / "src" / "Run-MSERT.cmd"
OUT = ROOT / "MyApps" / "Applications" / "Malware Removal" / "MicrosoftSafetyScanner.script"
ICONS = ["play-hot.png", "Trash.ico", "SetDefaults_16.png", "Help_16.png",
         "VistalcoDownload_16.png", "Advanced_Disabled_16.png"]


def escape(line: str) -> str:
    return line.replace("#", "##").replace("%", "#$p").replace('"', "#$q")


def launcher_lines() -> list[str]:
    out = []
    for n, raw in enumerate(LAUNCHER.read_text().splitlines(), 1):
        if "," in raw:
            sys.exit(f"Run-MSERT.cmd line {n} has a comma; PEBakery would split it: {raw!r}")
        if raw.strip() == "":
            raw = ""
        out.append(f'TXTAddLine,"%Launcher%","{escape(raw)}",Append')
    return out


def icon_sections(stinger: pathlib.Path) -> tuple[str, str]:
    text = stinger.read_text(encoding="utf-8-sig").replace("\r\n", "\n")
    m = re.search(r"^\[InterfaceEncoded\]\n(.*?)(?=^\[)", text, re.M | re.S)
    if not m:
        sys.exit("No [InterfaceEncoded] section in the icon source")
    index = {}
    for line in m.group(1).strip().splitlines():
        k, v = line.split("=", 1)
        index[k] = v
    blocks = []
    for name in ICONS:
        b = re.search(rf"^\[EncodedFile-InterfaceEncoded-{re.escape(name)}\]\n(.*?)(?=^\[|\Z)", text, re.M | re.S)
        if name not in index or not b:
            sys.exit(f"Icon {name} missing from the icon source")
        blocks.append(f"[EncodedFile-InterfaceEncoded-{name}]\n{b.group(1).rstrip()}\n")
    header = "[InterfaceEncoded]\n" + "\n".join(f"{n}={index[n]}" for n in ICONS) + "\n"
    return header, "\n".join(blocks)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--icons", required=True, type=pathlib.Path,
                    help="PhoenixPE 'Applications/Malware Removal/McAfee Stinger.script'")
    args = ap.parse_args()

    body = TEMPLATE.read_text()
    if body.count("@@LAUNCHER@@") != 1:
        sys.exit("Template needs exactly one @@LAUNCHER@@ marker")
    body = body.replace("@@LAUNCHER@@", "\n".join(launcher_lines()))
    header, blocks = icon_sections(args.icons)
    script = body.rstrip() + "\n\n" + header + "\n" + blocks
    OUT.parent.mkdir(parents=True, exist_ok=True)
    # Match the shipped PhoenixPE scripts: plain ASCII, LF line endings, no BOM.
    OUT.write_bytes(script.encode("ascii"))
    print(f"Wrote {OUT}")


if __name__ == "__main__":
    main()
