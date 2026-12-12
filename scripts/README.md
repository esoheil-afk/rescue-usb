# Online scripts

The rescue stick lists these under **Rescue Toolkit → 7 Online tools → Run a script**. It downloads
`index.txt`, then the chosen script from `dist/`, refuses it if its SHA256 differs from the index,
shows it to you, and runs it as root only after you confirm. New scripts here reach every stick
without rebuilding the ISO.

| Script | What it does | Changes the disk? |
|---|---|---|
| `win-update-unstick` | Stuck "Working on updates" / "Undoing changes" loop: renames `WinSxS\pending.xml`, empties `SoftwareDistribution\Download` | Yes (reversible rename; update downloads deleted) |
| `win-fast-startup-off` | Clears hibernation and sets `HiberbootEnabled=0`, so other tools can write to the disk. Backs up the SYSTEM hive first | Yes |
| `win-clean-temp` | Empties Windows, user and Internet cache temp folders and Error Reporting queues | Yes (temp files only) |
| `win-inventory` | Report: Windows version, computer name, local accounts, installed programs, automatic drivers and services | No (read-only) |

All of them ask before changing anything.

## Adding or changing a script

1. Write `win-something.sh` here. Line 2 must be `# Menu: <text under 50 characters>`.
   Put `#@LIB@` where the shared helpers from `lib-windows.sh` go (`pick_windows`, `confirm`, plus
   everything in the stick's `common.sh`).
2. Run `./scripts/make-index.sh`. It builds `dist/` and rewrites `index.txt` with the new hashes.
3. Commit `win-something.sh`, `dist/` and `index.txt` together, and push.

A stick uses this index unless an `online-sources.conf` in the root of the stick lists other sources.
