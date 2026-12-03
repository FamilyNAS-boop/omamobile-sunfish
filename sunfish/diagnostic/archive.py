# SPDX-License-Identifier: MIT
"""Create a deterministic Linux newc ramdisk, including its early console."""
from pathlib import Path
import gzip
import stat
import struct
import sys


def entry(inode, name, mode, data=b"", device=(0, 0)):
    path = name.encode() + b"\0"
    fields = (inode, mode, 0, 0, 1, 0, len(data), 0, 0, *device, len(path), 0)
    header = b"070701" + b"".join(b"%08x" % field for field in fields) + path
    return header + bytes(-len(header) % 4) + data + bytes(-len(data) % 4)


def main(init_path, output):
    init = Path(init_path).read_bytes()
    if init[:6] != b"\x7fELF\x02\x01" or struct.unpack_from("<H", init, 18)[0] != 183:
        sys.exit("expected an AArch64 ELF64 little-endian init")
    archive = b"".join((
        entry(1, "dev", stat.S_IFDIR | 0o755),
        entry(2, "dev/console", stat.S_IFCHR | 0o600, device=(5, 1)),
        entry(3, "sys", stat.S_IFDIR | 0o755),
        entry(4, "init", stat.S_IFREG | 0o755, init),
        entry(0, "TRAILER!!!", 0),
    ))
    with open(output, "wb") as stream:
        with gzip.GzipFile(filename="", fileobj=stream, mode="wb", mtime=0) as gz:
            gz.write(archive + bytes(-len(archive) % 512))


if __name__ == "__main__":
    main(*sys.argv[1:])
