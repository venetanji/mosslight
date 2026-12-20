"""Fetch the pinned web member of the 1.35 GB official Godot 4.8 ZIP archive."""
from hashlib import sha256
from pathlib import Path
import struct
import subprocess
import zlib

# Byte offsets from the archive's central directory, inclusive of the local header.
# Pin both the compressed range and the extracted template before using either.
url = ("https://github.com/godotengine/godot/releases/download/"
       "4.8-stable/Godot_v4.8-stable_export_templates.tpz")
data = subprocess.check_output(["curl", "-fsSL", "--retry", "3", "--max-filesize", "10000000",
                                "--range", "1123487494-1133176437", url])
if sha256(data).hexdigest() != "b04da20d8173b4ceceed7bd3b67dc09410d8ff967a49073af3f73baca8909a3f":
    raise SystemExit("Unexpected Godot archive range")
name_len, extra_len = struct.unpack_from("<HH", data, 26)
content = zlib.decompress(data[30+name_len+extra_len:], -zlib.MAX_WBITS)
if sha256(content).hexdigest() != "db4f4b1b66353f7e33e0f190dc2e608e50970a1995e8ad9628e8d2852e57105a":
    raise SystemExit("Unexpected Godot web template")
Path("work/web_nothreads_release.zip").write_bytes(content)
