#!/usr/bin/env python3
"""Install only the single-threaded Web export templates for a Godot release.

The official export template package (.tpz) is a ~1.3 GB zip with every platform.
A zip can be read in pieces, so this script uses HTTP range requests to download
only the parts it needs (~30 MB): web_nothreads_release.zip,
web_nothreads_debug.zip and version.txt.

Usage:
    python3 fetch_web_templates.py <godot_version> <templates_dir>

    <godot_version>  release tag without "-stable", e.g. 4.8
    <templates_dir>  Godot's export template folder for that version, e.g.
                     Linux:   ~/.local/share/godot/export_templates/4.8.stable
                     Windows: %APPDATA%\\Godot\\export_templates\\4.8.stable
                     macOS:   ~/Library/Application Support/Godot/export_templates/4.8.stable
"""

import io
import os
import sys
import urllib.request
import zipfile

WANTED = ("web_nothreads_release.zip", "web_nothreads_debug.zip", "version.txt")


class HttpRangeFile(io.RawIOBase):
    """Read-only, seekable file object backed by HTTP range requests."""

    def __init__(self, url: str) -> None:
        self.url = url
        self.pos = 0
        request = urllib.request.Request(url, method="HEAD")
        with urllib.request.urlopen(request) as response:
            self.url = response.geturl()  # follow the GitHub redirect once
            self.size = int(response.headers["Content-Length"])

    def readable(self) -> bool:
        return True

    def seekable(self) -> bool:
        return True

    def tell(self) -> int:
        return self.pos

    def seek(self, offset: int, whence: int = io.SEEK_SET) -> int:
        if whence == io.SEEK_SET:
            self.pos = offset
        elif whence == io.SEEK_CUR:
            self.pos += offset
        else:
            self.pos = self.size + offset
        return self.pos

    def readinto(self, buffer) -> int:
        if self.pos >= self.size or len(buffer) == 0:
            return 0
        end = min(self.pos + len(buffer), self.size) - 1
        request = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})
        with urllib.request.urlopen(request) as response:
            data = response.read()
        buffer[: len(data)] = data
        self.pos += len(data)
        return len(data)


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    version, dest = sys.argv[1], os.path.expanduser(sys.argv[2])
    url = (
        "https://github.com/godotengine/godot/releases/download/"
        f"{version}-stable/Godot_v{version}-stable_export_templates.tpz"
    )
    os.makedirs(dest, exist_ok=True)
    remote = io.BufferedReader(HttpRangeFile(url), buffer_size=1 << 20)
    with zipfile.ZipFile(remote) as tpz:
        for info in tpz.infolist():
            name = os.path.basename(info.filename)
            if name not in WANTED:
                continue
            target = os.path.join(dest, name)
            with tpz.open(info) as src, open(target, "wb") as out:
                while chunk := src.read(1 << 20):
                    out.write(chunk)
            print(f"installed {name} ({info.file_size // 1024} KiB) -> {target}")
    missing = [n for n in WANTED if not os.path.exists(os.path.join(dest, n))]
    if missing:
        print(f"error: not found in {url}: {', '.join(missing)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
