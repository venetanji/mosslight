"""Smoke test a local export or a deployed Pages URL using real keyboard input."""
import io
import os
import sys
import time
from pathlib import Path

from PIL import Image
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
    hearts=image.crop((10,9,70,19)).getcolors(1024)
    return sum(n for n,(r,g,b) in hearts if r>210 and g<135 and b<155)>65

def slime(image, rect):
    return sum(n for n,(r,g,b) in image.crop(rect).getcolors(10000)
               if r<130 and g>200 and 72<b<170)>30

def move_prompt(image):
    # The first tutorial speech bubble has a dark plate above the player.
    area=image.crop((36,138,92,151))
    return sum(n for n,(r,g,b) in area.getcolors(2048)
               if r>210 and g>205 and b>145)>25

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
    wait_for("platform",lambda img: playing(img) and slime(img,(48,150,80,186)) and move_prompt(img))
    page.keyboard.press("p")
    wait_for("pause",lambda img: mint(img,(140,19,260,36))>200)
    page.keyboard.press("v")  # Skip basics from pause.
    wait_for("resume",lambda img: playing(img) and not move_prompt(img))
    page.keyboard.press("v")
    wait_for("overhead",lambda img: playing(img) and slime(img,(80,90,128,132)))
    page.keyboard.press("x")
    wait_for("fusion",lambda img: mint(img,(135,41,265,58))>200)
    page.reload(timeout=90000)
    page.wait_for_selector("#status",state="detached",timeout=90000)
    wait_for("returning",lambda img: playing(img) and slime(img,(48,150,80,186)) and not move_prompt(img))
    assert not errors, errors[:10]
    browser.close()
    print("PASS browser intro, pause, skip, view change, fusion and returning player",url)
