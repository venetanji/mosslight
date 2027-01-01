"""Smoke test a local export or a deployed Pages URL using real keyboard input."""
import hashlib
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
    # The entire canvas is visible. Capture its viewport rectangle directly.
    # Locator screenshots wait for stable layout across extra frames, which
    # can take longer than the test budget at 4K on a software renderer.
    rect = canvas.bounding_box()
    assert rect is not None, f"Hidden canvas on {name}"
    data = page.screenshot(clip=rect)
    (out / (name+".png")).write_bytes(data)
    return Image.open(io.BytesIO(data)).convert("RGB").resize((640,360),Image.Resampling.NEAREST)

def wait_for(name, predicate, timeout=18):
    deadline = time.monotonic()+timeout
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
    # Dewfall's shrine light lifts blue above 170 even on a stationary
    # slime. Require green dominance and a substantial patch of the body.
    return sum(n for n,(r,g,b) in image.crop(rect).getcolors(10000)
               if r<130 and g>200 and 72<b<g-24)>60

# Side cameras expose two 16px bedrock cells before the first bank.
# The shrine returns the player twelve pixels to the right of spawn.
starts = [(x+32,y) for x,y in [(96,200), (112,280), (160,280), (84,232), (178,200), (112,280)]]

def starter(image, offset=0):
    return any(slime(image,(x+offset-16,y-34,x+offset+16,y+2)) for x,y in starts)

def move_prompt(image):
    # Check the fixed Basics label and the bubble above the active spawn.
    if mint(image,(252,8,388,24))<40:
        return False
    for x,y in starts:
        area=image.crop((x-28,y-46,x+28,y-33))
        if sum(n for n,(r,g,b) in area.getcolors(2048)
               if r>210 and g>205 and b>145)>25:
            return True
    return False

with sync_playwright() as p:
    browser=p.chromium.launch(executable_path=os.environ.get("CHROMIUM"),
                              args=["--enable-unsafe-swiftshader","--use-angle=swiftshader"])
    page=browser.new_page(viewport={"width":1920,"height":1080})
    page.on("pageerror",lambda error: errors.append(str(error)))
    page.on("console",lambda m: errors.append(m.text) if m.type=="error" else None)
    page.on("response",lambda r: errors.append(f"{r.status} {r.url}") if r.status>=400 else None)
    # Meter the final Web Audio signal, including the browser's autoplay policy.
    page.add_init_script("""
        // Keep a connected physical pad from moving the slime in this keyboard test.
        Object.defineProperty(navigator, "getGamepads", {value: () => []});
        const connect = AudioNode.prototype.connect;
        const meters = [];
        // Under software rendering a single frame can outlast the default
        // 2048-sample window (43 ms at 48 kHz). Read the last ~680 ms
        // so a poll between audio buffers still sees the previous mix.
        // Mute checks must also clear the full window before we resume.
        const samples = new Float32Array(32768);
        AudioNode.prototype.connect = function(target, ...rest) {
            if (target === this.context.destination) {
                const meter = this.context.createAnalyser();
                meter.fftSize = samples.length;
                connect.call(this, meter);
                meters.push(meter);
            }
            return connect.call(this, target, ...rest);
        };
        window.audioPeak = () => {
            let peak = 0;
            for (const meter of meters) {
                meter.getFloatTimeDomainData(samples);
                for (const x of samples) peak = Math.max(peak, Math.abs(x));
            }
            return peak;
        };
    """)
    # A cached pack from a previous release can run successfully with the wrong assets.
    # Check the bytes in transit. The expanded game pack exceeds Chromium's
    # per-response inspection cache and can be evicted before the first frame.
    checked=[]
    def verify_pack(route):
        response=route.fetch(timeout=90000)
        version=hashlib.sha256(response.body()).hexdigest()[:16]
        checked.append((response.status,route.request.url,version))
        route.fulfill(response=response)
    page.route("**/index.pck*",verify_pack,times=1)
    page.goto(url,timeout=90000)
    assert page.title()=="Mosslight"
    beta = page.locator("nav #ios-beta")
    assert beta.is_visible() and beta.get_attribute("href").startswith("https://testflight.apple.com/join/")
    page.wait_for_selector("#status",state="detached",timeout=90000)
    assert len(checked)==1, checked
    status,pack_url,version=checked[0]
    assert status==200 and pack_url.endswith("index.pck?v="+version), checked
    canvas=page.locator("canvas")
    def backing_size():
        return canvas.evaluate("""node => {
            const gl=node.getContext('webgl2');
            return [gl.drawingBufferWidth,gl.drawingBufferHeight];
        }""")
    assert backing_size()==[1920,1080]

    canvas.focus()
    def title_menu(name):
        wait_for(name,lambda img: mint(img,(180,59,465,105))>900 and mint(img,(220,135,420,226))>100)
        page.wait_for_timeout(450)

    title_menu("title")
    canvas.click()
    page.keyboard.press("ArrowDown")
    page.keyboard.press("Enter")
    wait_for("journal",lambda img: mint(img,(220,135,420,226))<30)
    page.keyboard.press("x")
    title_menu("home")
    page.keyboard.press("ArrowUp")
    page.keyboard.press("Enter")
    wait_for("settings",lambda img: mint(img,(150,122,235,144))>100)
    page.keyboard.press("x")
    title_menu("after-settings")
    page.keyboard.press("Enter")
    wait_for("difficulty",lambda img: mint(img,(277,174,363,192))>100 and mint(img,(265,174,275,192))<10)
    page.wait_for_timeout(450)
    page.keyboard.press("Enter")
    # The seed fades in before the portal accepts input. Until the Enter
    # label appears, confirm only skips the rest of the birth animation.
    def pool_ready(img):
        prompt = img.crop((454,129,485,139))
        letters = sum(n for n,(r,g,b) in prompt.getcolors(400)
                      if r>225 and g>215 and b>157)
        return (letters>30 and not playing(img) and slime(img,(295,191,345,246)) and
                sum(n for n,(r,g,b) in img.crop((450,191,467,221)).getcolors(600)
                    if r>230 and g>180 and b<195)>45)
    wait_for("pool",pool_ready)
    page.keyboard.press("Enter")
    wait_for("platform",lambda img: playing(img) and starter(img) and move_prompt(img))
    assert page.locator("#art").count()==0
    page.keyboard.press("c")
    # The pixel-grid assertion below proves C is still used after the old shortcut.
    page.locator("#full").click()
    page.wait_for_function("document.fullscreenElement !== null")
    wait_for("fullscreen",lambda img: playing(img) and move_prompt(img))
    full=Image.open(out / "fullscreen.png").convert("RGB")
    assert full.size==(1920,1080)
    # At 3x every landscape, actor and effect pixel should fill the same grid.
    logical=full.resize((640,360),Image.Resampling.NEAREST)
    assert ImageChops.difference(full,logical.resize(full.size,Image.Resampling.NEAREST)).getbbox() is None
    # The analyser can briefly read zero between buffers under software
    # rendering. Observe the HUD's coral speaker cross on a rendered frame
    # before accepting silence or sending the second toggle.
    def muted(image):
        def coral(x,y):
            r,g,b=image.getpixel((x,y))
            return r>244 and 126<=g<=145 and 95<=b<=111
        return any(all(coral(x+i,12+i) and coral(x+i,16-i) for i in range(5))
                   for x in range(70,156))
    page.evaluate("document.exitFullscreen()")
    page.wait_for_function("document.fullscreenElement === null")
    canvas.click()
    page.wait_for_function("audioPeak() > 0.001", timeout=15000)
    page.keyboard.press("m")
    wait_for("muted", muted)
    page.wait_for_function("audioPeak() < 0.00001", timeout=5000)
    page.keyboard.press("m")
    wait_for("unmuted", lambda img: not muted(img))
    page.wait_for_function("audioPeak() > 0.001", timeout=10000)
    page.keyboard.press("p")
    wait_for("pause",lambda img: mint(img,(158,46,238,65))>200)
    # With no ambient cue in this paused opening, the music slider alone
    # must silence the final Web Audio signal and restore the looping track.
    # Wait for each input to reach the game before sending the next.
    # An empty Web Audio buffer alone cannot confirm a slider position.
    def sweep_music(key):
        for _ in range(10):
            previous = page.evaluate("localStorage.getItem('mosslight-settings')")
            page.keyboard.press(key)
            page.wait_for_function("p => localStorage.getItem('mosslight-settings') !== p",
                                   arg=previous, timeout=5000)

    sweep_music("ArrowLeft")
    wait_for("music-off", lambda img: img.getpixel((32,121)) == (51,73,100))
    page.wait_for_function("audioPeak() < 0.00001", timeout=8000)
    sweep_music("ArrowRight")
    wait_for("music-full", lambda img: mint(img,(30,120,118,123)) == 88*3)
    page.wait_for_function("audioPeak() > 0.001", timeout=15000)
    print("PASS pause mixer Web Audio output and recovery")
    pause_rect=canvas.bounding_box()
    for height in (720,360,2160,1080):
        print(f"Checking paused game at {height}p",flush=True)
        page.select_option("#resolution",str(height))
        assert backing_size()==[height*16//9,height], backing_size()
        wait_for("pause-%dp"%height,lambda img: mint(img,(158,46,238,65))>200,timeout=45)
        assert canvas.bounding_box()==pause_rect, "Resolution changed the on-screen layout"
    page.keyboard.press("Enter")
    wait_for("atlas",lambda img: mint(img,(18,15,120,35))>110)
    page.keyboard.press("q")
    page.keyboard.press("Enter")
    def pin_visible(img):
        return sum(n for n,(r,g,b) in img.crop((228,131,260,152)).getcolors(1024)
                   if r>225 and 120<g<180 and 145<b<205)>20
    wait_for("atlas-pin",pin_visible)
    page.keyboard.press("j")
    page.keyboard.press("e")
    page.keyboard.press("Escape")
    wait_for("atlas-back",lambda img: mint(img,(158,46,238,65))>200)
    print("PASS keyboard atlas pin and return to pause")
    page.keyboard.press("v")  # Skip basics from pause.
    wait_for("resume",lambda img: playing(img) and not move_prompt(img))
    # The title and first room should already be safe to close. The next
    # shrine must commit a new run record without rewriting the journal.
    def saves():
        return page.evaluate("['run','journal'].map(key => localStorage.getItem('mosslight-'+key))")
    assert page.evaluate("localStorage.getItem('mosslight-camp')")
    first, journal = saves()
    assert first and journal, "Missing new run or journal"
    page.keyboard.press("Enter")
    wait_for("overhead",lambda img: playing(img) and slime(img,(143,145,179,180)))
    shifted, current_journal = saves()
    assert shifted and shifted != first and current_journal == journal, "Shrine checkpoint wasn't committed"
    page.keyboard.press("x")
    page.wait_for_timeout(450)
    wait_for("field",playing)
    page.reload(timeout=90000)
    page.wait_for_selector("#status",state="detached",timeout=90000)
    page.set_viewport_size({"width":720,"height":475})
    canvas.focus()
    title_menu("compact")
    assert saves()==[shifted,journal]
    page.keyboard.press("Enter")
    wait_for("continued",lambda img: playing(img) and slime(img,(143,145,179,180)))
    page.wait_for_timeout(1300)
    page.keyboard.press("Enter")
    wait_for("returning",lambda img: playing(img) and starter(img,12) and not move_prompt(img))
    returned = saves()
    assert returned[0] != shifted and returned[1] == journal
    page.set_viewport_size({"width":1920,"height":1080})
    page.goto(url.split("?")[0]+"?demo=market",timeout=90000)
    page.wait_for_selector("#status",state="detached",timeout=90000)
    canvas.focus()
    wait_for("market",playing)
    page.keyboard.press("x")
    wait_for("fusion",lambda img: mint(img,(70,56,150,84))>200)
    assert saves()==returned
    assert not errors, errors[:10]
    browser.close()
    print("PASS versioned pack, title, journal, difficulty, 360p through 4K, 1080p fullscreen, audio, mute, pause, tutorial, view change, fusion and compact Continue after reload",url)
