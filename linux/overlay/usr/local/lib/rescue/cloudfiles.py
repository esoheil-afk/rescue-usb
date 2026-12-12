#!/usr/bin/env python3
"""List cloud "online-only" files (OneDrive Files On-Demand, iCloud, Dropbox...) on an NTFS mount.

Such files are placeholders: their content is not on the disk. Windows downloads it when the file is
opened, which cannot happen from Linux. ntfs-3g refuses to open them ("unsupported reparse point");
the ntfs3 driver may return empty or zero-filled data. Both drivers expose the NTFS file attributes as
the extended attribute system.ntfs_attrib, which is how they are recognised here.

usage: cloudfiles.py <path>...   prints one path per line, relative to each path's parent folder
"""
import errno
import os
import struct
import sys

RECALL_ON_OPEN = 0x00040000
RECALL_ON_DATA_ACCESS = 0x00400000
OFFLINE = 0x00001000
CLOUD = RECALL_ON_OPEN | RECALL_ON_DATA_ACCESS | OFFLINE


def is_placeholder(path):
    try:
        raw = os.getxattr(path, "system.ntfs_attrib", follow_symlinks=False)
    except OSError as e:
        # The file cannot even be examined: ntfs-3g does this for cloud placeholders.
        return e.errno in (errno.EOPNOTSUPP, errno.EIO, errno.EINVAL) and not os.path.isdir(path)
    if len(raw) < 4:
        return False
    return bool(struct.unpack("<I", raw[:4])[0] & CLOUD)


def supported(path):
    """True if the file system exposes system.ntfs_attrib at all (only NTFS drivers do)."""
    try:
        os.getxattr(path, "system.ntfs_attrib", follow_symlinks=False)
        return True
    except OSError:
        return False


def main():
    for top in sys.argv[1:]:
        if not supported(top):
            continue
        base = os.path.dirname(top.rstrip("/"))
        if os.path.isfile(top):
            if is_placeholder(top):
                print(os.path.relpath(top, base))
            continue
        for d, dirs, files in os.walk(top, onerror=lambda e: None):
            for name in files:
                p = os.path.join(d, name)
                if is_placeholder(p):
                    print(os.path.relpath(p, base))


if __name__ == "__main__":
    main()
