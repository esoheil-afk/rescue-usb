#Requires -Version 5.1
<#
.SYNOPSIS
    Fill a Ventoy USB stick for the rescue kit, or refresh it before a job.

.DESCRIPTION
    Run on the build PC after Ventoy is installed on the stick (Ventoy2Disk does that, and wipes the stick).
    This script never formats or partitions anything. It:
      - marks the stick with RESCUE-USB.tag so Run-MSERT.cmd inside PhoenixPE can find it
      - creates Tools\ and Tools\logs\
      - downloads a fresh Microsoft Safety Scanner into Tools\ and checks its Microsoft signature
      - copies a new PhoenixPE ISO under a dated name, keeping the older ones (it deletes nothing)
      - copies the Rescue Linux ISO and any other rescue ISOs (-ExtraIso) if given
      - optionally (asked, default No) copies an official Windows 11 ISO that YOU downloaded from
        Microsoft's page, after checking it against the SHA256 Microsoft publishes there. The script
        never downloads Windows itself: Microsoft gives the link only on its web page, per visitor,
        valid for 24 hours, and blocks scripted requests.
      - writes <iso>.sha256 next to each ISO it copies, and Tools\stick-manifest.txt (files, sizes, SHA256, msert version)

.EXAMPLE
    # First fill, after a new PhoenixPE build:
    .\Prepare-RescueStick.ps1 -Drive E: -PhoenixIso C:\PhoenixPE\Workbench\PhoenixPE\ISO\PhoenixPE.iso -ExtraIso D:\Downloads\other-rescue.iso -LinuxIso D:\Downloads\rescue-linux-2026.12.10-amd64.iso

.EXAMPLE
    # Before each job: just refresh the Safety Scanner (it expires after 10 days)
    .\Prepare-RescueStick.ps1 -Drive E:

.EXAMPLE
    # Add a Windows 11 installer you downloaded from https://www.microsoft.com/software-download/windows11
    # (paste the SHA256 shown under "Verify your download" on that page):
    .\Prepare-RescueStick.ps1 -Drive E: -Windows11Iso $HOME\Downloads\Win11_25H2_English_x64.iso -Windows11Sha256 <hash from Microsoft's page>
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z]:?$')][string]$Drive,
    [string]$PhoenixIso,
    [Alias('EsetIso')][string[]]$ExtraIso,   # any other rescue ISOs to copy (ESET SysRescue Live was discontinued in 2023)
    [string]$LinuxIso,
    [string]$Windows11Iso,      # an official Windows 11 ISO already downloaded from Microsoft's page
    [string]$Windows11Sha256,   # the SHA256 Microsoft lists for it under "Verify your download"
    [switch]$SkipMsert,
    [switch]$Force   # skip the "is this really the Ventoy stick?" check
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is far faster without the progress bar
$letter = $Drive.TrimEnd(':').ToUpper()
$root = "${letter}:\"

# --- Check that this is the right stick -------------------------------------------------------------
$vol = Get-Volume -DriveLetter $letter -ErrorAction SilentlyContinue
if (-not $vol) { throw "Drive ${letter}: not found." }
if ($letter -eq $env:SystemDrive.TrimEnd(':')) { throw "${letter}: is the system drive." }
$disk = Get-Partition -DriveLetter $letter | Get-Disk
$isUsb = $disk.BusType -eq 'USB'
$looksVentoy = $vol.FileSystemLabel -eq 'Ventoy' -or (Test-Path (Join-Path $root 'ventoy')) -or (Test-Path (Join-Path $root 'RESCUE-USB.tag'))
Write-Host ("Drive {0}: label '{1}', {2:N1} GB, {3}, bus {4}" -f $letter, $vol.FileSystemLabel, ($vol.Size / 1GB), $vol.FileSystem, $disk.BusType)
if (-not $Force -and -not ($isUsb -and $looksVentoy)) {
    throw "${letter}: does not look like the Ventoy rescue stick (expected a USB disk labelled 'Ventoy'). Use -Force if you are sure."
}

# --- Layout ------------------------------------------------------------------------------------------
$tools = Join-Path $root 'Tools'
$logs  = Join-Path $tools 'logs'
foreach ($d in $tools, $logs) { if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d | Out-Null } }
$tag = Join-Path $root 'RESCUE-USB.tag'
if (-not (Test-Path $tag)) {
    Set-Content -Path $tag -Encoding ASCII -Value "Rescue USB marker. Run-MSERT.cmd in PhoenixPE looks for this file. Do not delete."
}

# --- Microsoft Safety Scanner ------------------------------------------------------------------------
$msertVersion = 'not refreshed'
if (-not $SkipMsert) {
    $url = 'https://go.microsoft.com/fwlink/?LinkId=212732'   # x64
    $tmp = Join-Path $tools 'msert.new'
    $dst = Join-Path $tools 'msert.exe'
    Write-Host 'Downloading Microsoft Safety Scanner (about 200 MB)...'
    Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
    $sig = Get-AuthenticodeSignature -FilePath $tmp
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
        Remove-Item $tmp -Force
        throw "Downloaded msert.exe failed the signature check ($($sig.Status), $($sig.SignerCertificate.Subject))."
    }
    Move-Item -Path $tmp -Destination $dst -Force
    $msertVersion = (Get-Item $dst).VersionInfo.FileVersion
    Write-Host "msert.exe $msertVersion, signed by Microsoft. Good for 10 days from Microsoft's release."
}

# --- ISOs --------------------------------------------------------------------------------------------
function Copy-Iso([string]$Source, [string]$TargetName) {
    if (-not (Test-Path $Source)) { throw "ISO not found: $Source" }
    $target = Join-Path $root $TargetName
    $free = (Get-Volume -DriveLetter $letter).SizeRemaining
    $size = (Get-Item $Source).Length
    if ($vol.FileSystem -eq 'FAT32' -and $size -ge 4GB) { throw "$TargetName is 4 GB or more and ${letter}: is FAT32, which cannot hold it. Reinstall Ventoy with exFAT (its default)." }
    if ($size -gt $free) { throw ("Not enough space on {0}: for {1}: need {2:N1} GB, have {3:N1} GB." -f $letter, $TargetName, ($size/1GB), ($free/1GB)) }
    Write-Host "Copying $TargetName ..."
    Copy-Item -Path $Source -Destination $target -Force
    $a = (Get-FileHash $Source -Algorithm SHA256).Hash
    $b = (Get-FileHash $target -Algorithm SHA256).Hash
    if ($a -ne $b) { throw "Copy of $TargetName does not match the source (SHA256 differs). Try another USB port or stick." }
    Set-Content -Path "$target.sha256" -Value "$b  $TargetName" -Encoding ASCII
}

if ($PhoenixIso) {
    $name = 'PhoenixPE-{0:yyyy-MM-dd}.iso' -f (Get-Item $PhoenixIso).LastWriteTime
    Copy-Iso $PhoenixIso $name
    $all = Get-ChildItem -Path $root -Filter 'PhoenixPE-*.iso' | Sort-Object Name
    if ($all.Count -gt 2) {
        Write-Warning ("{0} PhoenixPE ISOs on the stick. Once {1} passes a real-hardware boot, delete all but it and the previous one:" -f $all.Count, $name)
        $all | ForEach-Object { Write-Warning "  $($_.Name)" }
    }
}
foreach ($x in $ExtraIso) { if ($x) { Copy-Iso $x (Split-Path $x -Leaf) } }
if ($LinuxIso) {
    $name = Split-Path $LinuxIso -Leaf   # rescue-linux-<version>-amd64.iso keeps its versioned name
    Copy-Iso $LinuxIso $name
    # Older Rescue Linux ISOs stay on the stick and show up in the Ventoy menu next to the new one.
    # Newest first by date: version names like 1.1.0 and 2026.12.12 do not sort by name.
    $old = Get-ChildItem -Path $root -Filter 'rescue-linux-*.iso' | Where-Object { $_.Name -ne $name } |
        Sort-Object LastWriteTime -Descending
    if ($old) {
        Write-Warning ("{0} older Rescue Linux ISO(s) are still on the stick. Ventoy lists them next to {1}, so it is easy to boot an old one. Once {1} works on real hardware, delete these (and their .sha256 files):" -f @($old).Count, $name)
        $old | ForEach-Object { Write-Warning "  $($_.Name)" }
    }
}

# --- Optional: official Windows 11 installer ISO ------------------------------------------------------
# Never downloaded or bundled by this script (see .DESCRIPTION): you download it from Microsoft's
# page, and it is copied only if it matches the SHA256 Microsoft publishes on that same page.
$winPage = 'https://www.microsoft.com/software-download/windows11'
$haveWin = Get-ChildItem -Path $root -Filter 'Win11*.iso' -ErrorAction SilentlyContinue
if (-not $Windows11Iso -and -not $haveWin -and [Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
    $answer = Read-Host "`nAlso put an official Windows 11 installer ISO on the stick (about 7 GB)? [y/N]"
    if ($answer -match '^(y|yes)$') {
        Write-Host @"

Microsoft gives the download link only on its own web page (one per visitor, valid 24 hours), so
this script cannot fetch it for you. Opening the page now:
  1. Under "Download Windows 11 Disk Image (ISO) for x64 devices", choose Windows 11 and click Download Now / Confirm.
  2. Pick the language, click Confirm, then "64-bit Download". Save the file (Win11_..._x64.iso).
  3. On the same page, open "Verify your download" and copy the SHA256 for your language.
  4. Come back here.
"@
        Start-Process $winPage
        $guess = Get-ChildItem -Path (Join-Path $HOME 'Downloads') -Filter 'Win11*.iso' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        $prompt = 'Path of the downloaded ISO' + $(if ($guess) { " [Enter = $($guess.FullName)]" } else { '' })
        $Windows11Iso = Read-Host $prompt
        if (-not $Windows11Iso -and $guess) { $Windows11Iso = $guess.FullName }
        $Windows11Sha256 = Read-Host 'SHA256 from "Verify your download" on Microsoft''s page'
    }
}
if ($Windows11Iso) {
    $Windows11Iso = $Windows11Iso.Trim('"', ' ')
    if (-not (Test-Path $Windows11Iso)) { throw "Windows 11 ISO not found: $Windows11Iso" }
    $want = ($Windows11Sha256 -replace '\s', '').ToUpper()
    if ($want -notmatch '^[0-9A-F]{64}$') {
        throw "No valid SHA256 given for the Windows 11 ISO. Copy it from 'Verify your download' on $winPage and run again with -Windows11Sha256."
    }
    Write-Host 'Checking the Windows 11 ISO against Microsoft''s SHA256 (takes a minute)...'
    $got = (Get-FileHash $Windows11Iso -Algorithm SHA256).Hash
    if ($got -ne $want) {
        throw "The Windows 11 ISO does NOT match Microsoft's SHA256 (file: $got, Microsoft: $want). Not copied. Check that you copied the hash for the same language, or download it again."
    }
    Write-Host 'SHA256 matches Microsoft''s published value.'
    Copy-Iso $Windows11Iso (Split-Path $Windows11Iso -Leaf)
}

# --- Manifest ----------------------------------------------------------------------------------------
$manifest = Join-Path $tools 'stick-manifest.txt'
$lines = @(
    ("Rescue stick manifest - written {0:yyyy-MM-dd HH:mm} on {1}" -f (Get-Date), $env:COMPUTERNAME),
    "Microsoft Safety Scanner: $msertVersion",
    ""
)
$lines += Get-ChildItem -Path $root -Recurse -File -Include *.iso, *.exe |
    Where-Object { $_.FullName -notmatch '\\ventoy\\' } |
    ForEach-Object {
        # ISO hashes come from the .sha256 file written at copy time; re-hashing GBs on each refresh is slow on USB.
        $side = "$($_.FullName).sha256"
        $h = if ($_.Extension -eq '.exe') { (Get-FileHash $_.FullName -Algorithm SHA256).Hash }
             elseif (Test-Path $side) { ((Get-Content $side -TotalCount 1) -split '\s+')[0] }
             else { '(not copied by this script; no hash)' }
        "{0,-45} {1,8:N0} MB  {2:yyyy-MM-dd}  {3}" -f $_.FullName.Substring(3), ($_.Length/1MB), $_.LastWriteTime, $h }
Set-Content -Path $manifest -Value $lines -Encoding UTF8
Write-Host "`nDone. Manifest: $manifest"
Get-Content $manifest | Write-Host
