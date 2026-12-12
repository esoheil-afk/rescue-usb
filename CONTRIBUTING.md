# Contributing

Thanks for giving Rescue USB a try. The most useful things right now:

## 1. Hardware reports

Boot the stick, run **T Self-test** in the Rescue Toolkit, and open a
[hardware report](https://github.com/esoheil-afk/rescue-usb/issues/new?template=hardware-report.yml)
with the `selftest.txt` it saves (in `Rescue-Reports` on the stick, or
`/var/tmp/rescue-selftest-latest.txt`). The report leaves out serial numbers, MAC addresses and
Wi-Fi names, but read it before posting.

## 2. Bugs

Use the [bug report](https://github.com/esoheil-afk/rescue-usb/issues/new?template=bug-report.yml)
form. A photo of the screen is fine.

## 3. New online scripts

Scripts in [`scripts/`](scripts/README.md) reach every stick without a rebuild. A good script:

- works on an **offline** Windows or Linux (the PC booted from the stick);
- asks before changing anything (`confirm`), and backs up what it changes;
- has a `# Menu:` line under 50 characters.

Run `./scripts/make-index.sh`, then commit the script, `scripts/dist/` and `scripts/index.txt`
together in your pull request.

## 4. Tools for the image

Add the Ubuntu package name to [`linux/config/packages.list`](linux/config/packages.list) in the
matching section, or open a [feature request](https://github.com/esoheil-afk/rescue-usb/issues/new?template=feature-request.yml).
Tools from outside Ubuntu go in [`linux/config/extras.sh`](linux/config/extras.sh) with a checksum.

## Building and testing

```bash
sudo ./linux/build.sh                       # full build on Ubuntu/Debian, about an hour
sudo ./linux/build.sh overlay squash iso    # after changing linux/overlay only
linux/test/vm-selftest.sh linux/out/*.iso /tmp/vmtest   # QEMU boot + self-test, screenshots
```

Shell scripts should pass `bash -n` and `shellcheck -S warning`.

## License

By contributing, you agree that your contribution is released under the project's license,
the [GNU GPL v3.0 or later](LICENSE).
