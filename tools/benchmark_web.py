"""Time the exported practice rooms in a fresh Chromium profile."""

import math
import os
from pathlib import Path
from statistics import median
import time

from playwright.sync_api import sync_playwright


def benchmark(url: str, out: Path) -> dict:
    errors = []
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=os.environ.get("CHROMIUM"),
                                     args=["--enable-unsafe-swiftshader", "--use-angle=swiftshader"])
        page = browser.new_page(viewport={"width": 1280, "height": 800})
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.add_init_script('Object.defineProperty(navigator, "getGamepads", {value: () => []});')
        start = time.monotonic()
        page.goto(url + "?demo=room", timeout=90000)
        page.wait_for_selector("#status", state="detached", timeout=90000)
        slot = "localStorage.getItem('pixel-demo-run')"
        page.wait_for_function("() => !!" + slot)
        cold = time.monotonic() - start
        page.locator("canvas").focus()
        page.wait_for_timeout(500)
        before = page.evaluate(slot)
        start = time.monotonic()
        page.keyboard.press("Enter")
        page.wait_for_function(f"old => !!{slot} && {slot} !== old", arg=before, timeout=10000)
        shift = time.monotonic() - start

        # No foes or random menu choices in this fixed overhead practice room.
        page.goto(url + "?demo=jump", timeout=90000)
        page.wait_for_selector("#status", state="detached", timeout=90000)
        page.wait_for_timeout(1000)
        size = page.locator("canvas").evaluate("""node => {
            const gl = node.getContext("webgl2");
            return [gl.drawingBufferWidth, gl.drawingBufferHeight];
        }""")
        if size != [1280, 720]:
            raise RuntimeError(f"Unexpected drawing buffer {size}")
        intervals = page.evaluate("""() => new Promise((resolve, reject) => {
            const timeout = setTimeout(() => reject(Error('Frame sample timed out')), 120000);
            const times = [];
            function frame(now) {
                times.push(now);
                if (times.length <= 180) requestAnimationFrame(frame);
                else {
                    clearTimeout(timeout);
                    resolve(times.slice(1).map((t, i) => t - times[i]));
                }
            }
            requestAnimationFrame(frame);
        })""")
        page.screenshot(path=out / "jump.png")
        version = browser.version
        browser.close()
    if errors:
        raise RuntimeError(errors[:10])
    return dict(browser=version, renderer="SwiftShader", buffer=size,
                room_cold_to_checkpoint_ms=round(1000 * cold, 2),
                enter_to_checkpoint_change_ms=round(1000 * shift, 2),
                jump_raf_median_ms=round(median(intervals), 2),
                jump_raf_p95_ms=round(sorted(intervals)[math.ceil(.95 * len(intervals)) - 1], 2),
                jump_raf_intervals_ms=[round(t, 3) for t in intervals])
