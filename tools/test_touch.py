"""Exercise the exported game with Chromium touch events and no keyboard."""
import io
import os
import sys
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

url = sys.argv[1] if len(sys.argv) > 1 else "http://127.0.0.1:8614/"
out = Path("work/touch")
out.mkdir(parents=True, exist_ok=True)
errors = []


def screen(name):
    page.wait_for_selector(f'aside[data-page="{name}"]', timeout=90000)
    page.wait_for_timeout(400)  # Wait out the title's input lock.


def tap(key):
    page.locator(f'[data-key="{key}"]').tap(timeout=8000)


def fit(width, height):
    page.set_viewport_size({"width": width, "height": height})
    page.wait_for_timeout(250)
    clipped = page.evaluate("""() => [...document.querySelectorAll('canvas,#stick,button')]
        .filter(node => {
          const r = node.getBoundingClientRect();
          return r.width && (r.x < -1 || r.y < -1 || r.right > innerWidth+1 ||
            r.bottom > innerHeight+1 || r.height < 43 || r.width < 43);
        }).map(node => node.outerHTML.slice(0,120))""")
    assert not clipped, (width, height, clipped)


def check_mixer(wait_for_label=True):
    canvas = page.locator("canvas")

    def capture():
        return Image.open(io.BytesIO(canvas.screenshot())).convert("RGB")

    # The HTML controls switch to pause on the physics tick. Wait for
    # the canvas to paint the mint Mix label before sending a single tap.
    if wait_for_label:
        for _ in range(12):
            frame = capture()
            label = frame.crop((round(frame.width * 304 / 400), round(frame.height * 27 / 360),
                                round(frame.width * 340 / 400), round(frame.height * 43 / 360)))
            if any(g > 210 and b > 165 and r < 170 for r, g, b in label.get_flattened_data()):
                break
            page.wait_for_timeout(150)
        else:
            raise AssertionError("Mix button did not appear after closing Settings")

    def press(x, y):
        box = canvas.bounding_box()
        page.touchscreen.tap(box["x"] + box["width"] * x / 400,
                             box["y"] + box["height"] * y / 360)

    def check_bar(full):
        # Sample the right end of the mint music meter on the 400x360 grid.
        for _ in range(12):
            page.wait_for_timeout(150)
            frame = capture()
            r, g, b = frame.getpixel((round(frame.width * .72), round(frame.height * 100 / 360)))
            if (g > 210 and b > 165 if full else 65 < g < 105 and b > g > r):
                return
        raise AssertionError(f"Unexpected touch mixer bar {(r,g,b)}, full={full}")

    before = page.evaluate("localStorage.getItem('mosslight-settings')")
    assert before
    press(322, 35)
    check_bar(True)
    press(61, 80)
    check_bar(False)
    assert page.evaluate("localStorage.getItem('mosslight-settings')") != before
    press(339, 80)
    check_bar(True)
    assert page.evaluate("localStorage.getItem('mosslight-settings')") == before
    press(322, 35)
    print("PASS touch mixer volume")


def save():
    return page.evaluate("localStorage.getItem('mosslight-run')")


def point(selector, finger, dx=0.5):
    r = page.locator(selector).bounding_box()
    return {"id": finger, "x": r["x"]+r["width"]*dx, "y": r["y"]+r["height"]*.5}


def dispatch(kind, *points):
    cdp.send("Input.dispatchTouchEvent", {"type": kind, "touchPoints": list(points)})


with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"),
                                args=["--enable-unsafe-swiftshader", "--use-angle=swiftshader"])
    page = browser.new_page(viewport={"width": 390, "height": 844}, has_touch=True, is_mobile=True)
    cdp = page.context.new_cdp_session(page)
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    page.on("response", lambda r: errors.append(r.url) if r.status >= 400 else None)
    page.add_init_script("""
        Object.defineProperty(navigator, 'getGamepads', {value: () => []});
        window.AudioContext = class extends AudioContext {
            constructor(...args) { super(...args); window.gameAudio = this; }
        };
    """)
    page.goto(url, timeout=90000)
    screen("home")
    assert "Mosslight" not in page.locator("#bar").inner_text()
    for width, height in [(568, 320), (844, 390)]:
        fit(width, height)
        art = page.locator("section").bounding_box()
        board = page.locator("aside").bounding_box()
        assert abs(art["y"]-board["y"]) < 1 and abs(art["height"]-board["height"]) < 1
    fit(390, 844)
    assert page.locator("canvas").evaluate("n => [n.width,n.height]") == [800, 720]
    tap("row2")
    screen("journal")
    tap("back")
    screen("home")
    tap("row3")
    screen("settings")
    fit(320, 568)
    tap("row2")
    page.wait_for_selector('[data-key="row2"]:has-text("Shake / Off")')
    tap("back")
    screen("home")
    tap("row1")
    screen("difficulty")
    fit(320, 568)
    tap("row0")
    screen("pool")
    page.wait_for_selector('[data-key="confirm"]:has-text("Enter portal")')
    assert not save()
    tap("confirm")
    screen("play")
    first = save()
    assert first
    for size in [(320, 568), (360, 740), (430, 932), (390, 844)]:
        fit(*size)
    assert page.locator("#stick").bounding_box()["width"] < 135
    assert page.locator("#stick i").evaluate("el => getComputedStyle(el).backgroundImage.includes('thumbstick.png')")
    assert page.locator("#actions button span").evaluate_all(
        "labels => labels.length === 5 && labels.every(el => getComputedStyle(el).clipPath !== 'none')")
    assert page.locator('[data-key="forge"]').is_hidden()
    assert page.locator('[data-key="cast"]').is_disabled()
    assert page.locator('[data-key="cast"] b').text_content() == "0"
    assert page.locator("#stick svg").count() == 0
    assert page.locator("button[data-key]:visible").evaluate_all("""buttons => buttons.every(btn => {
        const icon = btn.querySelector(".emblem");
        return icon && getComputedStyle(icon).backgroundImage.includes("emblems.png") &&
            getComputedStyle(btn,"::before").borderImageSource.includes("moss-key.png");
    })""")
    assert page.locator("#art").count() == 0
    page.screenshot(path=out/"play.png")
    page.wait_for_function("window.gameAudio?.state === 'running'", timeout=5000)
    tap("pause")
    screen("pause")
    fit(320, 568)
    tap("fx")
    page.wait_for_selector('[data-key="fx"]:has-text("Full FX")')
    tap("fx")
    page.wait_for_selector('[data-key="fx"]:has-text("Reduce FX")')
    fit(390, 844)
    assert page.locator('[data-key="sound"]').text_content() == "Mute"
    tap("sound")
    page.wait_for_selector('[data-key="sound"]:has-text("Unmute")')
    tap("sound")
    fit(320, 568)
    tap("confirm")
    screen("atlas")
    for size in [(320, 568), (568, 320), (390, 844)]:
        fit(*size)
    tap("weapon")
    page.wait_for_selector('[data-key="weapon"]:has-text("Zoom 2")')
    tap("confirm")
    page.wait_for_selector('[data-key="confirm"]:has-text("Unpin")')
    tap("attack")
    page.wait_for_selector('[data-key="attack"]:has-text("Boss")')
    tap("form")
    page.wait_for_selector('[data-key="attack"]:has-text("Pin 1")')
    page.screenshot(path=out/"atlas-pin.png")
    tap("back")
    screen("pause")
    assert save()==first
    assert page.locator('[data-key="sound"]').text_content()=="Mute"
    print("PASS phone atlas zoom, hints, pin and return without a checkpoint change")
    tap("pause")
    screen("play")

    # Each tutorial prompt advances only after the simulation performs that
    # action. Keep the first finger down while jumping and attacking.
    page.wait_for_selector("#stick.hint")
    # Walk toward the near wall, away from the first encounter. Center
    # as soon as movement registers, before the next hint fades in.
    dispatch("touchStart", point("#stick", 1, .2))
    page.wait_for_selector("#stick.hint", state="detached", timeout=5000)
    center = point("#stick", 1)
    dispatch("touchMove", center)
    page.wait_for_selector('[data-key="jump"].hint', timeout=5000)
    box = page.locator("#stick").bounding_box()
    jump = dict(center, y=box["y"] + box["height"]*.03)
    dispatch("touchMove", jump)
    page.wait_for_selector('#stick[data-rim="jump"]')
    page.wait_for_selector('[data-key="attack"].hint', timeout=5000)
    # Roll into a down-cut without lifting the steering finger.
    down = dict(center, y=box["y"] + box["height"]*.89)
    dispatch("touchMove", down)
    page.wait_for_selector('#stick[data-rim=""]')
    dispatch("touchStart", down, point('[data-key="attack"]', 2))
    page.wait_for_selector('[data-key="attack"].pressed')
    assert page.locator(".pressed").count() == 2
    dispatch("touchCancel")
    page.wait_for_selector(".pressed", state="detached")
    page.wait_for_selector('[data-key="attack"].hint', state="detached", timeout=5000)
    tap("pause")
    screen("pause")
    assert page.locator('[data-key="swap"]').text_content() == "Replay basics"
    tap("settings")
    screen("settings")
    assert page.locator('[data-key="row3"]').text_content()=="Basics / Off"
    assert page.locator('[data-key="row5"]').count()==0
    tap("row4")
    page.wait_for_selector('[data-key="row4"]:has-text("Minimap / Off")')
    tap("back")
    screen("pause")
    check_mixer()
    # Return from Settings again and press as soon as the touch menu is
    # ready, without waiting for the next canvas paint.
    tap("settings")
    screen("settings")
    tap("back")
    page.wait_for_selector('aside[data-page="pause"]')
    check_mixer(wait_for_label=False)
    tap("checkpoint")
    screen("play")
    page.wait_for_selector('[data-key="door"].hint')
    tap("door")
    page.wait_for_function("s => localStorage.getItem('mosslight-run') !== s", arg=first, timeout=5000)
    shifted = save()
    assert page.locator('[data-key="forge"]').is_hidden()
    screen("play")
    assert save() == shifted
    fit(844, 390)
    screen("pause")
    tap("pause")
    screen("play")
    fit(568, 320)
    fit(390, 844)
    screen("pause")
    page.reload(timeout=90000)
    screen("home")
    notes = page.evaluate("localStorage.getItem('mosslight-camp')")
    assert notes
    tap("row2")
    screen("journal")
    fit(320, 568)
    tap("form")
    page.wait_for_selector('[data-key="form"]:has-text("Recipes")')
    page.screenshot(path=out/"camp-bestiary.png")
    tap("form")
    page.wait_for_selector('[data-key="form"]:has-text("Lore")')
    tap("form")
    page.wait_for_selector('[data-key="form"]:has-text("Runs")')
    tap("back")
    screen("home")
    fit(390, 844)
    assert save()==shifted and page.evaluate("localStorage.getItem('mosslight-camp')")==notes
    print("PASS touch camp bestiary and recipes after reload without changing Continue")
    tap("row1")
    screen("difficulty")
    tap("row2")
    screen("replace")
    tap("row0")
    screen("home")
    assert shifted == save()
    tap("row3")
    screen("settings")
    page.wait_for_selector('[data-key="row2"]:has-text("Shake / Off")')
    page.wait_for_selector('[data-key="row4"]:has-text("Minimap / Off")')
    with page.expect_download(timeout=15000) as exported:
        tap("row5")
    backup = out / "Mosslight.moss"
    exported.value.save_as(backup)
    assert backup.stat().st_size > 130
    for action in ("row0", "row1"):
        with page.expect_file_chooser(timeout=15000) as picker:
            tap("row6")
        picker.value.set_files(backup)
        screen("restore")
        assert save() == shifted
        tap(action)
        screen("settings")
        if action == "row0":
            assert save() == shifted
    # Confirm wrote a checkpoint that the game can read, even after reload.
    page.reload(timeout=90000)
    screen("home")
    tap("row3")
    screen("settings")
    print("PASS mobile settings, download, cancelled and confirmed save import")
    shifted = save()
    tap("back")
    screen("home")
    tap("row0")
    screen("play")
    page.wait_for_selector('[data-key="door"].hint')
    page.screenshot(path=out/"overhead.png")
    tap("door")
    page.wait_for_function("s => localStorage.getItem('mosslight-run') !== s", arg=shifted, timeout=5000)
    campaign = save()
    page.goto(url.split("?")[0]+"?demo=market&mobile=1", timeout=90000)
    screen("play")
    tap("forge")
    screen("forge")
    tap("3")
    page.wait_for_selector('[data-key="3"].primary')
    fit(320, 568)
    page.screenshot(path=out/"forge.png")
    tap("form")
    page.wait_for_selector('button:has-text("Gale twins")')
    tap("back")
    screen("play")
    fit(390, 844)
    assert save() == campaign
    page.goto(url.split("?")[0]+"?demo=stone&top=1&mobile=1", timeout=90000)
    screen("play")
    # Push is only available in the green window. Under software rendering
    # a tap can arrive a frame late. Retry on the next pass of the needle.
    pushes = 0
    stick = point("#stick", 1, .85)
    button = point('[data-key="door"]', 2)
    for _ in range(12):
        dispatch("touchStart", stick)
        label = page.wait_for_function("""() => {
            const button = document.querySelector('[data-key="door"].hint');
            if (!button) return false;
            return ["Push","Gather"].find(label => button.textContent.includes(label));
        }""", polling="raf", timeout=10000).json_value()
        if label == "Gather":
            dispatch("touchEnd")
            assert pushes >= 3
            page.wait_for_timeout(2000)
            page.locator('[data-key="door"].hint', has_text="Gather").tap(timeout=5000)
        else:
            # Reach over with a second finger while still against the press.
            dispatch("touchStart", stick, button)
            dispatch("touchEnd")
            pushes += 1
        page.wait_for_selector('[data-key="door"]:has-text("Use")', timeout=5000)
        if label == "Gather":
            break
    else:
        raise AssertionError("Three timed pushes did not open the bloom gate")
    assert save() == campaign
    print("PASS touch pushes, bloom and isolated grove practice")
    assert not errors, errors[:10]
    browser.close()
    print("PASS touch menus, small phones, audio, movement, jump, strike, cancellation, pause, rotation, shrine, forge and Continue", url)
