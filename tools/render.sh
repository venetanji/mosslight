#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work/render
timeout 360 xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 godot --fixed-fps 60 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/test_mosslight.gd -- "$@" |& tee work/render/test.log
grep -q 'PASS Mosslight' work/render/test.log
if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' work/render/test.log; then exit 1; fi
if [[ "${1:-}" == movie ]]; then
  count=$(awk '/PASS Mosslight/{print $NF}' work/render/test.log)
  ffmpeg -v error -y -framerate 15 -i work/render/movie/%05d.png -frames:v "$count" \
    -vf 'scale=1920:1080:flags=neighbor' -c:v libx264 -pix_fmt yuv420p -threads 4 \
    -preset veryfast -crf 18 -movflags +faststart preview/mosslight.mp4
fi
