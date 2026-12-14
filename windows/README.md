# Rescue USB: build kit

Companion files for the *Custom WinPE Rescue USB Build Plan* (Dec 10, 2026). This kit covers the
Claude items from the plan's Next steps, plus a script to set up the stick. Everything here
still has to be run and tested on a Windows build PC.

| File | What it is | Where it goes |
|---|---|---|
| `MyApps/Applications/Malware Removal/MicrosoftSafetyScanner.script` | PEBakery script: Safety Scanner launcher inside PE | `C:\PhoenixPE\Projects\MyApps\...` (same subfolders) |
| `MyApps/Components/BitLockerCLI.script` | PEBakery script: adds `manage-bde.exe` | `C:\PhoenixPE\Projects\MyApps\Components\` |
| `Prepare-RescueStick.ps1` | Fills or refreshes the Ventoy stick | Run from anywhere on the build PC |
| `src/`, `build/gen_script.py` | Sources for the Safety Scanner script | Only needed to change it |

PhoenixPE's `folder.project` already includes `Projects\MyApps`, so after copying the scripts,
restart PEBakery and they show up in the tree next to the built-in apps.

## Findings (update the plan's Risks table)

**Issue #165 is not a 26H2 boot problem.** Its title is "Visual C++ Runtime error": the VC++ 11, 12 and 14
runtime downloads failed to extract. The maintainer fixed it in December 2025 (extract path)
and January 2026 (broken Microsoft link for VC++ 12), and closed it on April 10, 2026. That's
before the 2026.10.25 release, so our builder already has the fix. The Source Compatibility wiki
page (edited Oct 26, 2026) lists 26H2 (26300.9457) as **Stable, Recommended**. It links #165 only
as history. 23H2v1 is still listed as Stable, Preferred/Recommended, so the fallback stands.
→ Status: **Closed.** Keep 26H2. If the build log shows VC++ runtime errors, check that
Microsoft's download links still work before switching sources.

**The PhoenixPE Security page doesn't give us much.** It's a generic "Anti-Virus False
Positives" section (last edited Aug 2023). It names no tools and doesn't mention Defender
or any exclusion folders. It says to report false positives to the antivirus vendor, never to
PhoenixPE. It also says to check downloads against the author's hashes or signatures, and that
building needs admin rights.
→ Our call, not the project's: if Defender quarantines files during a build, exclude only the
build folder, from an elevated PowerShell:
`Add-MpPreference -ExclusionPath 'C:\PhoenixPE'`. Remove it afterwards if you don't want it
permanent: `Remove-MpPreference -ExclusionPath 'C:\PhoenixPE'`. Status: **Plan set, untested.**

**manage-bde.** PhoenixPE adds the Explorer "Unlock drive" dialog (`bdeunlock.exe`, in
`Shell/001-Explorer.script`), but no script adds `manage-bde.exe`. It may already be in WinRE.wim;
it probably isn't in Boot.wim. `BitLockerCLI.script` adds it either way. Status: **Fix written, untested.**

## Microsoft Safety Scanner script: how it works

The scanner (`msert.exe`) stops working 10 days after Microsoft releases it. A copy built into
the image is only useful just after a build, so the script mainly installs a launcher.
Desktop and Start Menu → *Microsoft Safety Scanner* runs `Run-MSERT.cmd`, which:

1. finds the rescue stick by the `RESCUE-USB.tag` file in its root (`Prepare-RescueStick.ps1` creates it)
2. downloads the latest `msert.exe` with `curl.exe` (the script adds curl to the image) into the stick's `Tools\` folder, so the stick gets refreshed too
3. if there's no network, uses the existing `Tools\msert.exe`, then the copy built into the image
4. checks that `msert.exe` carries a valid Authenticode signature from Microsoft Corporation, using
   PowerShell's `Get-AuthenticodeSignature`. A wrong or missing signature: the file is deleted and
   not run. If PE cannot check the certificate chain, you are asked. If the PE image has no
   PowerShell (an optional PhoenixPE component), the check is skipped and the launcher says so
5. after the scan, copies `msert.log` to `Tools\logs\msert-last.log` and appends it to `msert-history.log`

Script options: *Include built-in copy* (on, about 200 MB) and *Always download latest version*
(on, so each build bakes in the newest copy). Untick *Include built-in copy* to keep the ISO smaller.

To change the launcher, edit `src/Run-MSERT.cmd` (no commas: PEBakery splits arguments on
them), then regenerate:

```
python build/gen_script.py --icons "C:\PhoenixPE\Projects\PhoenixPE\Applications\Malware Removal\McAfee Stinger.script"
```

## Using Prepare-RescueStick.ps1

Install Ventoy 1.1.19 on the stick first with Ventoy2Disk. That step wipes the stick; this
script never formats anything. It refuses to run unless the drive is a USB disk that looks like Ventoy.

```powershell
# After a new build: copy the ISOs and refresh the scanner
.\Prepare-RescueStick.ps1 -Drive E: -PhoenixIso "C:\PhoenixPE\Workbench\PhoenixPE\ISO\PhoenixPE.iso" -LinuxIso "D:\rescue-linux-2026.12.10-amd64.iso"

# Before each job: refresh the scanner only (about 200 MB download)
.\Prepare-RescueStick.ps1 -Drive E:
```

### Optional: a Windows 11 installer on the same stick

The script asks once whether to add an official Windows 11 ISO (press Enter for **No**). It never
downloads or ships Windows itself: Microsoft hands out the download link only on its own page, one
per visitor and valid for 24 hours, and blocks scripted requests. If you answer **y**:

1. The script opens <https://www.microsoft.com/software-download/windows11>.
2. Under *Download Windows 11 Disk Image (ISO) for x64 devices*, choose Windows 11, your language, then *64-bit Download*.
3. On the same page, open *Verify your download* and copy the SHA256 for your language.
4. Back in PowerShell, give the ISO's path (it suggests the newest `Win11*.iso` in Downloads) and paste the SHA256.

The ISO is copied only if it matches Microsoft's SHA256. Without the questions:

```powershell
.\Prepare-RescueStick.ps1 -Drive E: -Windows11Iso "$HOME\Downloads\Win11_25H2_English_x64.iso" -Windows11Sha256 "<SHA256 from Microsoft's page>"
```

The stick needs exFAT (Ventoy's default): the ISO is bigger than FAT32's 4 GB limit.

Check where your build writes the ISO (the *Create ISO* script) and adjust `-PhoenixIso`. The
PhoenixPE ISO is saved as `PhoenixPE-<build date>.iso`. Older ones are kept (the plan's
"keep the last working ISO"), and the script warns once there are more than two. It checks
the scanner's Microsoft signature, checks each ISO copy against its SHA256, and writes
`Tools\stick-manifest.txt`. If PowerShell blocks the script, run
`Set-ExecutionPolicy -Scope Process Bypass` in that window first.

## Test checklist (adds to plan step 8 and the real-hardware boot)

In the VM (UEFI, Secure Boot on):
- [ ] Build log: no errors from *Microsoft Safety Scanner* or *BitLocker command line*. Note any WimExtract warnings (a missing DLL is only a warning)
- [ ] Build log: no Visual C++ runtime extraction errors (the #165 symptom)
- [ ] Desktop loads, network comes up, internal disks show, every enabled app opens
- [ ] `X:\Windows\System32\curl.exe` and `manage-bde.exe` exist; `manage-bde -status` runs
- [ ] *Microsoft Safety Scanner* shortcut: download works, scanner starts, a quick scan finishes
- [ ] Unplug the network: the launcher falls back to `Tools\msert.exe` and then to the built-in copy
- [ ] Autoruns: *File → Analyze Offline System* against the VM's Windows folder works (open item in the plan)

On real hardware (Secure Boot on, through Ventoy):
- [ ] Boots with the UEFI CA 2023 boot manager on a PC that has the latest Secure Boot updates
- [ ] Launcher finds the stick (says "Rescue stick found at X:") and saves the log to `Tools\logs`
- [ ] `manage-bde -unlock C: -RecoveryPassword <key>` on a test BitLocker drive
- [ ] Full Safety Scanner scan covers the internal Windows drive (check `msert-last.log`)
- [ ] An extra rescue ISO given with `-ExtraIso` boots from the same stick

## Not verified here

- Nothing has run on Windows: no PEBakery build, no PE boot, no PowerShell run. The scripts follow
  the conventions of the PhoenixPE repo as of its Dec 3, 2026 commit (`57c4700`), and the
  launcher's escaping was checked to round-trip exactly.
- Couldn't reach `go.microsoft.com` from this environment, so the Safety Scanner links
  (fwlink 212732 x64 / 212733 x86) weren't tested. If they break, the build stops with a clear message.
- What the Safety Scanner covers from PE. Microsoft documents it only for a running Windows:
  a *Full scan* reads all files on all fixed and removable drives (not network drives), so from PE
  it does read the PC's Windows drive as files. Its memory, running-program and startup/registry
  checks look at the PE system (X:) itself, not at the installed Windows, so malware that only
  shows up through those checks can be missed, and leftover autostart entries are not cleaned.
  Microsoft's supported offline scanner is *Microsoft Defender Offline*. Use the Linux stick's
  `rescue-winautoruns` to review the installed Windows' autostart entries.
  Microsoft does not say whether msert.exe works in WinPE at all: test it (checklist below).

## Build log

| Date | Source build | PhoenixPE version | Result | Notes |
|---|---|---|---|---|
| | | | | |
