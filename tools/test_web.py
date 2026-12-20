"""Smoke test a local export or a deployed Pages URL using real keyboard input."""
import io
import os
import sys
import time
from pathlib import Path

from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright

url = sys.argv[1] if len(sys.argv)>1 else "http://127.0.0.1:8614/"
out = Path("work/web")
out.mkdir(parents=True,exist_ok=True)
errors = []

def shot(name):
    data = canvas.screenshot(timeout=15000)
    (out / (name+".png")).write_bytes(data)
    return Image.open(io.BytesIO(data)).convert("RGB").resize((400,240),Image.Resampling.NEAREST)

def wait_for(name, predicate):
    deadline = time.monotonic()+18
    while time.monotonic()<deadline:
        frame = shot(name)
        if predicate(frame):
            return frame
        page.wait_for_timeout(200)
    raise AssertionError(f"Missing {name} screen. See {out} and {errors[:5]}")

def mint(image, rect):
    return sum(n for n,(r,g,b) in image.crop(rect).getcolors(100000)
               if r<170 and g>220 and b>175)

def playing(image):
    return mint(image,(280,22,390,36))>40 and mint(image,(0,40,400,195))>100

with sync_playwright() as p:
    browser=p.chromium.launch(executable_path=os.environ.get("CHROMIUM"),
                              args=["--enable-unsafe-swiftshader","--use-angle=swiftshader"])
    page=browser.new_page(viewport={"width":1250,"height":850})
    page.on("pageerror",lambda error: errors.append(str(error)))
    page.on("console",lambda m: errors.append(m.text) if m.type=="error" else None)
    page.on("response",lambda r: errors.append(f"{r.status} {r.url}") if r.status>=400 else None)
    page.goto(url,timeout=90000)
    assert page.title()=="Mosslight"
    page.wait_for_selector("#status",state="detached",timeout=90000)
    canvas=page.locator("canvas")
    canvas.focus()
    side=wait_for("platform",playing)
    page.keyboard.press("p")
    wait_for("pause",lambda img: mint(img,(140,19,260,36))>200)
    page.keyboard.press("p")
    wait_for("resume",playing)
    page.keyboard.press("v")
    region=(300,24,380,36)
    wait_for("overhead",lambda img: playing(img) and
             ImageChops.difference(side.crop(region),img.crop(region)).getbbox() is not None)
    page.keyboard.press("x")
    wait_for("fusion",lambda img: mint(img,(135,41,265,58))>200)
    assert not errors, errors[:10]
    browser.close()
    print("PASS browser load, play, pause, resume, view change and fusion",url)
