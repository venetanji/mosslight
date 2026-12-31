"""Fetch a verified member of Godot 4.8's official export archive."""
from hashlib import sha256
from pathlib import Path
import argparse
import struct
import subprocess
import tempfile
from zipfile import ZipFile
import zlib

URL = ("https://github.com/godotengine/godot/releases/download/"
       "4.8-stable/Godot_v4.8-stable_export_templates.tpz")
ARCHIVE = "b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78"
# Inclusive ranges start at local ZIP headers. Pin the range AND the member.
PINS = {
    "android": ("android_release.apk", 120123576, 222186133,
                "b7405ef4c47048c8c5e6aeded8c9edbfc4cd6bba4374573acbad34ccd8b4dbdb",
                "6318a9e7dc145a42da13f5223402efc3012dac2bafab33844ffcf4b876e34e48"),
    "ios": ("ios.zip", 433034746, 626015089,
            "12ccb41590faef4cf2b7399c6bba68fc3d32f1eda3fdb620664200f2d1b4ad02",
            "03c70ecf0ae27885ca93ce942e74dd4c0d5f7354370f7fa2152ba68c24174d1e"),
    "windows": ("windows_release_x86_64.exe", 1313683665, 1351034594,
                "16307045b848bc485dacb6c953d06495a82cc72ce11f2c198fdad231a2cfd769",
                "582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb"),
    "macos": ("macos.zip", 848789084, 967003618,
              "7dfa23422254bf96821306ad1eb8043a6069ab3e42aab128103cd2d474452de7",
              "f96640cbbf5c126cd32f021459a08635e184aa04a7d98aabf10cbaec97946197"),
    "web": ("web_nothreads_release.zip", 1123487494, 1133176437,
            "b04da20d8173b4ceceed7bd3b67dc09410d8ff967a49073af3f73baca8909a3f",
            "db4f4b1b66353f7e33e0f190dc2e608e50970a1995e8ad9628e8d2852e57105a"),
    "linux": ("linux_release.x86_64", 818517690, 848789083,
              "d389835bd34c3f22631355f6df367fd05fa881efb22c65b3d3e01f68860227a6",
              "b82e14a8372e07ac58abf333459175bbe2c156e2c66258390dcc7adb4900a535"),
}


def download(name, start, end, compressed):
    curl = ["curl", "-fsSL", "--retry", "3", "--connect-timeout", "15"]
    try:
        data = subprocess.check_output(curl + ["--max-filesize", str(end-start+1),
                                              "--range", f"{start}-{end}", URL])
        if sha256(data).hexdigest() == compressed:
            name_len, extra_len = struct.unpack_from("<HH", data, 26)
            return zlib.decompress(data[30+name_len+extra_len:], -zlib.MAX_WBITS)
    except subprocess.CalledProcessError:
        pass
    # Some proxies ignore byte ranges. Verify the whole file before extracting.
    with tempfile.NamedTemporaryFile(dir="work") as archive:
        subprocess.run(curl + ["-o", archive.name, URL], check=True)
        digest = sha256()
        for block in iter(lambda: archive.read(1024*1024), b""):
            digest.update(block)
        if digest.hexdigest() != ARCHIVE:
            raise SystemExit("Unexpected Godot archive")
        with ZipFile(archive.name) as source:
            return source.read("templates/" + name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=PINS)
    platform = parser.parse_args().platform
    name, start, end, compressed, digest = PINS[platform]
    path = Path("work", name)
    path.parent.mkdir(exist_ok=True)
    data = path.read_bytes() if path.exists() else download(name, start, end, compressed)
    if sha256(data).hexdigest() != digest:
        raise SystemExit(f"Unexpected Godot template. Remove {path} and try again.")
    if not path.exists():
        path.write_bytes(data)
    if platform == "linux":
        path.chmod(0o755)
    print(f"Verified Godot 4.8 {name}")
