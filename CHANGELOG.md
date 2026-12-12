# Changelog

Version numbers: **MAJOR.MINOR.PATCH** (for example 1.0.1).

- **PATCH** (1.0.0 → 1.0.1): bug fixes only.
- **MINOR** (1.0.x → 1.1.0): new tools or features; nothing you rely on changes.
- **MAJOR** (1.x → 2.0.0): a big change, such as a new Ubuntu base.

Between versions, GitHub rebuilds the newest version every month with updated packages, drivers
and malware rules. Those builds are named like `1.0.0-monthly.2027.01.01`: same features, newer parts.
The version is shown in the Rescue Toolkit title bar, the boot menu and every report.

## Unreleased (planned 1.1.0)

Tools to match Hiren's BootCD PE v2.0.0 (see [docs/HIRENS-COMPARISON.md](docs/HIRENS-COMPARISON.md)):

- Windows menu: product key finder (firmware + installed, like ShowKeyPlus), blue screen history
  (like BlueScreenView), driver backup (like Driver Backup), registry backup
- Disks menu: read-only surface scan (like Victoria / HDDScan), FSearch file finder (like Everything)
- Hardware menu: monitor test (dead pixels, bleed) and keyboard test (like AquaKeyTest)
- Network menu: network device scan (netdiscover) and internet speed test
- Notepad Next, a free rebuild of Notepad++ for Linux: desktop icon, Rescue Toolkit entry E, and the
  default app for text files. It offers to download itself if a build could not include it.
- Brave browser as an optional download (menu 7), installed from Brave's signed repository on first use
- New programs: PuTTY, GHex, Geany, Meld, Zenmap, GNOME Firmware, gpart, iotop, evtest

Waiting for the first real-hardware test before 1.0.0.

## Before 1.0.0 (December 2026)

- Rescue Linux on Ubuntu 26.04 LTS with UEFI Secure Boot and legacy BIOS boot
- Rescue Toolkit menu: malware scan (ClamAV, YARA, offline autoruns, hash lookup), Windows
  recovery (BitLocker, password reset, registry, boot repair), Linux recovery, disks and data
  recovery, hardware tests, network and remote help, Kubernetes tools
- Self-test report, hash-checked online scripts, Wi-Fi and network drivers built in
- Burn-in test and benchmarks (CPU, RAM, disk, OpenGL/Vulkan)
- Monthly automatic rebuild on GitHub Actions
