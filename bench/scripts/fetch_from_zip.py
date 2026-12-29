#!/usr/bin/env python3
"""Fetch single files out of a zip on a web server, without the rest of it.

  fetch_from_zip.py <url> <out-dir> <name-in-zip>...

Reads the zip's index and then only the parts wanted (HTTP ranges). Each file
is checked against the CRC in the index, and lands in <out-dir> under its last
name."""

import io
import os
import shutil
import sys
import urllib.request
import zipfile


class Remote(io.RawIOBase):
    def __init__(self, url):
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD")) as r:
            self.url, self.size, self.pos = r.url, int(r.headers["Content-Length"]), 0

    def readable(self):
        return True

    seekable = readable

    def tell(self):
        return self.pos

    def seek(self, offset, whence=0):
        self.pos = offset + (0, self.pos, self.size)[whence]
        return self.pos

    def readinto(self, buf):
        if self.pos >= self.size:
            return 0
        end = min(self.size, self.pos + len(buf)) - 1
        req = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})
        with urllib.request.urlopen(req) as r:
            if r.status != 206:
                raise OSError("the server sends whole files only")
            data = r.read()
        buf[:len(data)] = data
        self.pos += len(data)
        return len(data)


def main():
    url, out, names = sys.argv[1], sys.argv[2], sys.argv[3:]
    with zipfile.ZipFile(io.BufferedReader(Remote(url), 8 << 20)) as z:
        for name in names:
            path = os.path.join(out, os.path.basename(name))
            print(f"-- {name} ({z.getinfo(name).compress_size / 1e6:.1f} MB)", flush=True)
            with z.open(name) as src, open(path + ".part", "wb") as dst:
                shutil.copyfileobj(src, dst, 1 << 20)
            os.replace(path + ".part", path)


if __name__ == "__main__":
    main()
