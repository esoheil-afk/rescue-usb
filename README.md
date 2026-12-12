# Rescue USB

![Rescue Linux desktop](docs/screenshots/social-preview.png)

One Ventoy USB stick that repairs and cleans Windows and Linux PCs while their own system is offline.
It replaces Hiren's BootCD PE (no release since March 2024) with two images built here.

| Folder | What it builds | Use it for |
|---|---|---|
| [`linux/`](linux/README.md) | **Rescue Linux**: an Ubuntu 26.04 LTS live ISO with a Hiren's-style menu | Malware scanning (ClamAV, YARA, offline startup report, online hash lookup), BitLocker unlock, password reset, Windows and Linux boot repair, backup, disk health, data recovery, networking, kubectl |
| [`windows/`](windows/README.md) | Add-ons for a **PhoenixPE** (WinPE) build, plus `Prepare-RescueStick.ps1` | Windows-native repair: SFC/DISM, chkdsk, bcdboot, Autoruns, Windows malware scanners |

## Screenshots

| Desktop | Rescue Toolkit menu | Self-test |
|---|---|---|
| ![Desktop](docs/screenshots/desktop.png) | ![Toolkit menu](docs/screenshots/toolkit-menu.png) | ![Self-test](docs/screenshots/self-test.png) |

## Online scripts

[`scripts/`](scripts/README.md) holds repair scripts the stick downloads on demand (Rescue Toolkit
→ 7 Online tools → Run a script). Each one is checked against the SHA256 in
[`scripts/index.txt`](scripts/index.txt) and shown to you before it runs, so fixes can be added here
without rebuilding the ISO.

## Roadmap

Planned tools and features are in [`ROADMAP.md`](ROADMAP.md).

## Get the ISO

Download it from **Releases**. GitHub Actions builds it with
[`.github/workflows/build-iso.yml`](.github/workflows/build-iso.yml) on the 1st of each month, on
every `v*` tag, and when you run the workflow by hand (Actions → Build Rescue Linux ISO → Run workflow).
Check the download against its `.sha256` file.

To build it yourself on Ubuntu/Debian: `sudo ./linux/build.sh` (see [linux/README.md](linux/README.md)).

## Fill the stick

1. Install [Ventoy](https://www.ventoy.net) on a 32 GB+ USB stick.
2. On Windows: `windows\Prepare-RescueStick.ps1 -Drive E: -LinuxIso <rescue-linux ISO> -PhoenixIso <PhoenixPE ISO> -EsetIso <ESET SysRescue ISO>`
3. Boot a PC from the stick and pick an image from the Ventoy menu.

## Status

- Rescue Linux boots in a VM in UEFI with Secure Boot and in BIOS mode. It hasn't been tested on real hardware yet.
- The Windows add-ons have not run in PEBakery yet.

Both READMEs list what is tested and what isn't.
