@rem
@echo off
rem Microsoft Safety Scanner launcher for the PhoenixPE rescue USB.
rem Generated into the image by MicrosoftSafetyScanner.script. Edit this file and
rem run build/gen_script.py; never edit the TXTAddLine block in the script by hand.
rem Rules for this file: no commas (PEBakery argument separator) and no ")" inside
rem echo text within a parenthesised block.
setlocal EnableExtensions
title Microsoft Safety Scanner launcher

set "URL=https://go.microsoft.com/fwlink/?LinkId=212732"
if /i "%PROCESSOR_ARCHITECTURE%"=="x86" set "URL=https://go.microsoft.com/fwlink/?LinkId=212733"
set "BUILTIN=%~dp0msert.exe"

rem Find the rescue stick: Prepare-RescueStick.ps1 puts RESCUE-USB.tag in its root.
set "STICK="
for %%d in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do if exist "%%d:\RESCUE-USB.tag" set "STICK=%%d:"

set "WORK=%TEMP%\MSERT"
if defined STICK set "WORK=%STICK%\Tools"
if not exist "%WORK%" mkdir "%WORK%"

echo.
if defined STICK (echo Rescue stick found at %STICK%) else (echo Rescue stick not found. Downloads go to %WORK%)
echo.

if not exist "%SystemRoot%\System32\curl.exe" goto nodownload
echo Downloading the latest Microsoft Safety Scanner - about 200 MB...
curl.exe -L --fail --retry 2 --connect-timeout 15 -o "%WORK%\msert.new" "%URL%"
if errorlevel 1 goto downloadfailed
move /y "%WORK%\msert.new" "%WORK%\msert.exe" >nul
set "EXE=%WORK%\msert.exe"
set "SRC=downloaded just now"
goto run

:downloadfailed
if exist "%WORK%\msert.new" del /q "%WORK%\msert.new"
:nodownload
echo.
echo Could not download a fresh copy. Is the network up?
if exist "%WORK%\msert.exe" (
  set "EXE=%WORK%\msert.exe"
  set "SRC=older copy in %WORK% - it stops working 10 days after Microsoft released it"
  goto run
)
if exist "%BUILTIN%" (
  set "EXE=%BUILTIN%"
  set "SRC=copy built into this image - it stops working about 10 days after the build"
  goto run
)
echo No copy of msert.exe found. Connect to the internet and run this again.
pause
exit /b 1

:run
rem Authenticode check: msert.exe must carry a valid signature from Microsoft Corporation.
rem Needs PowerShell in the PE image. HashMismatch or NotSigned = refuse. Any other result
rem usually means this PE cannot check the certificate chain: ask before running.
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" goto nosigcheck
"%PS%" -NoProfile -NonInteractive -Command "$s = Get-AuthenticodeSignature -LiteralPath $env:EXE; $c = $s.SignerCertificate; if ($s.Status -eq 'Valid' -and $c -and $c.Subject -match 'O=Microsoft Corporation') {exit 0}; Write-Host ('Signature status: ' + $s.Status + '  signer: ' + $c.Subject); if ($s.Status -eq 'HashMismatch' -or $s.Status -eq 'NotSigned' -or $s.Status -eq 'Valid') {exit 2}; exit 3"
if errorlevel 3 goto sigunknown
if errorlevel 2 goto sigbad
echo Signature OK: signed by Microsoft Corporation.
goto runit

:sigbad
echo.
echo REFUSED: %EXE% is not correctly signed by Microsoft. It may be damaged or tampered with.
echo Deleting it. Connect to the internet and run this again.
del /q "%EXE%"
pause
exit /b 1

:sigunknown
echo.
echo This PE could not fully check the Microsoft signature - often because it lacks the
echo certificate store. The file is not proven bad.
choice /c YN /m "Run it anyway"
if errorlevel 2 exit /b 1
goto runit

:nosigcheck
echo Note: this PE has no PowerShell - the Microsoft signature of msert.exe is NOT checked.
echo Add PowerShell to the PhoenixPE build to enable the check.

:runit
echo.
echo Using %EXE%
echo Source: %SRC%
echo If the scanner says it has expired: connect to the internet and run this again.
echo Choose Full scan. It reads every file on all fixed and removable drives - including the
echo PC's own Windows drive. Its memory and startup checks only see this PE - not the installed
echo Windows. Results are saved to the stick under Tools\logs.
echo.
start "" /wait "%EXE%"

if not defined STICK goto done
if not exist "%SystemRoot%\debug\msert.log" goto done
if not exist "%STICK%\Tools\logs" mkdir "%STICK%\Tools\logs"
copy /y "%SystemRoot%\debug\msert.log" "%STICK%\Tools\logs\msert-last.log" >nul
>>"%STICK%\Tools\logs\msert-history.log" echo ===== %DATE% %TIME% =====
type "%SystemRoot%\debug\msert.log" >>"%STICK%\Tools\logs\msert-history.log"
echo Log saved to %STICK%\Tools\logs\msert-last.log

:done
echo.
pause
endlocal
