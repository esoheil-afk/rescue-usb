# Online scripts

The rescue stick lists these under **Rescue Toolkit → 7 Online tools → Run a script**. It downloads
`index.txt` and its signature `index.txt.minisig`, refuses the index if the signature does not match
the public key built into the ISO (`/etc/rescue/online-scripts.pub`), downloads the chosen script from
`dist/`, refuses it if its SHA256 differs from the index or it needs a newer stick, shows it to you,
and runs it as root only after you confirm. New scripts here reach every stick
without rebuilding the ISO.

| Script | What it does | Changes the disk? |
|---|---|---|
| `win-update-unstick` | Stuck "Working on updates" / "Undoing changes" loop: renames `WinSxS\pending.xml`, removes its three entries from the COMPONENTS hive (backed up first), empties `SoftwareDistribution\Download`. Microsoft's `DISM /Image:C:\ /Cleanup-Image /RevertPendingActions` from PhoenixPE is the safer first try | Yes (reversible; update downloads deleted) |
| `win-fast-startup-off` | Clears hibernation and sets `HiberbootEnabled=0` in the control set Windows uses, so other tools can write to the disk. Backs up the SYSTEM hive first | Yes |
| `win-clean-temp` | Empties Windows, user and Internet cache temp folders and Error Reporting queues | Yes (temp files only) |
| `win-inventory` | Report: Windows version, computer name, local accounts, installed programs, automatic drivers and services | No (read-only) |

All of them ask before changing anything.

## Adding or changing a script

1. Write `win-something.sh` here. Line 2 must be `# Menu: <text under 50 characters>`.
   Put `#@LIB@` where the shared helpers from `lib-windows.sh` go (`pick_windows`, `confirm`, plus
   everything in the stick's `common.sh`).
   Optional: `# MinVersion: 1.1.0` makes older sticks refuse the script.
2. Run `./scripts/make-index.sh`. It builds `dist/` and rewrites `index.txt` with the new hashes, and
   signs it if the secret key is on that computer (see below).
3. If it says NOT SIGNED, sign `scripts/index.txt` on the PC that holds the secret key.
4. Commit `win-something.sh`, `dist/`, `index.txt` and `index.txt.minisig` together, and push.

## Signing key

The secret key signs the index; the public key goes into the ISO. The secret key must never be
committed or uploaded anywhere: whoever has it can make every stick run their scripts as root.

- Secret key: on the owner's own PC only (and an offline backup), protected by a password.
- Public key: `linux/overlay/etc/rescue/online-scripts.pub`, committed, built into the ISO.

Until that public key file exists, sticks treat the project's own source as unsigned and ask for an
extra confirmation. Once it is in a released ISO, every index change must be signed.

A stick uses this index unless an `online-sources.conf` in the root of the stick lists other sources.
