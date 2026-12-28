"""Cross-export unsigned test archives. Invoked by accept.py in a clean tree."""

import plistlib
from pathlib import Path
import struct
import sys
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile


def desktop(out, revision, run) -> list[Path]:
    for platform in ("windows", "macos"):
        run(platform + "-template", sys.executable, "tools/export_template.py", platform)
    run("desktop-import", "godot", "--headless", "--path", "godot", "--import")

    with tempfile.TemporaryDirectory(dir="work") as tmp:
        stage = Path(tmp).resolve()
        windows = out / "Mosslight-windows-x86_64-unsigned.zip"
        mac = out / "Mosslight-macos-universal-unsigned.zip"
        exe = stage / "Mosslight.exe"
        for preset, target in [("Windows", exe), ("macOS", mac.resolve())]:
            run(preset, "godot", "--headless", "--path", "godot", "--export-release",
                preset, str(target))

        with ZipFile(windows, "w", ZIP_DEFLATED) as archive:
            for file in (exe, exe.with_suffix(".pck")):
                archive.write(file, file.name)
        for target in (windows, mac):
            with ZipFile(target, "a", ZIP_DEFLATED) as archive:
                archive.write("THIRD_PARTY_NOTICES.md")
                archive.write("docs/godot-copyright.txt", "godot-copyright.txt")
                archive.writestr("build.txt", f"Unsigned CI test build\nCommit {revision}\n")

            with ZipFile(target) as archive:
                bad = archive.testzip()
                if bad:
                    raise RuntimeError(f"Corrupt ZIP member {bad}")
                if target == windows:
                    with archive.open("Mosslight.exe") as binary:
                        header = binary.read(4096)
                    offset = struct.unpack_from("<I", header, 60)[0]
                    if header[:2] != b"MZ" or header[offset:offset+6] != b"PE\0\0\x64\x86":
                        raise RuntimeError("Expected Windows x86-64 PE")
                    pack = "Mosslight.pck"
                else:
                    root = "Mosslight.app/Contents/"
                    info = plistlib.loads(archive.read(root + "Info.plist"))
                    binary = archive.getinfo(root + "MacOS/" + info["CFBundleExecutable"])
                    with archive.open(binary) as stream:
                        header = stream.read(48)
                    # Universal Mach-O with two fat_arch entries (20 bytes each).
                    cpus = {struct.unpack_from(">I", header, i)[0] for i in (8, 28)}
                    if (header[:8] != bytes.fromhex("cafebabe00000002")
                            or cpus != {0x1000007, 0x100000C}
                            or not (binary.external_attr >> 16) & 0o111):
                        raise RuntimeError("Expected executable universal macOS binary")
                    pack = root + "Resources/Mosslight.pck"
                # Load the actual archived resources in Linux Godot. This does
                # not test the target OS loader, GPU driver or signing policy.
                payload = archive.extract(pack, stage / target.stem)
                # Check the platform entry scene. Forcing a seeded run to quit mid-song
                # can leave active Ogg playback resources during engine shutdown.
                log = run(target.stem, "godot", "--verbose", "--headless", "--main-pack",
                          payload, "--quit-after", "60" if target == windows else "5")
                scene = "native/launcher" if target == windows else "game/mosslight"
                if f"Completed load for: 'res://{scene}.tscn'" not in log:
                    raise RuntimeError(f"Missing game entry scene in {target}")
    return [windows, mac]
