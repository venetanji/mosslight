"""Finish the generated Godot project before Xcode signs the app."""
from pathlib import Path
import re
import shutil
import subprocess

project = Path("work/ios/Mosslight.xcodeproj/project.pbxproj")
text = project.read_text().replace("DEVELOPMENT_TEAM = UNSIGNED00;", 'DEVELOPMENT_TEAM = "";')
# Add the licenses beside the game pack in the Resources phase. Copying
# files into the application after archiving would invalidate its seal.
pack_lines = [line for line in text.splitlines() if "/* Mosslight.pck" in line]
if len(pack_lines) != 4:
    raise RuntimeError("Unexpected Godot resource layout")
ids = sorted(set(re.findall(r"\b[0-9A-F]{24}\b", "\n".join(pack_lines))))
if len(ids) != 2:
    raise RuntimeError("Expected a pack file and build reference")
for line in pack_lines:
    lines = [line]
    for n, name in enumerate(["THIRD_PARTY_NOTICES.md", "godot-copyright.txt"]):
        extra = line.replace("Mosslight.pck", name)
        for i, ref in enumerate(ids):
            extra = extra.replace(ref, f"FACE000000000000000000{n}{i}")
        lines.append(extra)
    text = text.replace(line, "\n".join(lines))
project.write_text(text)

# The Godot icon is opaque, but its PNG includes an alpha channel.
icon = project.parent.parent / "Mosslight/Images.xcassets/AppIcon.appiconset/Icon-1024.png"
subprocess.run([shutil.which("magick") or "convert", str(icon), "-alpha", "off", "PNG24:" + str(icon)], check=True)
