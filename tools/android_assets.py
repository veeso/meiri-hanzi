# SPDX-License-Identifier: MPL-2.0

"""Capture the Android app on the two Pixel emulators and compose the Google Play assets.

Usage: PIXEL_SERIAL=emulator-5554 TABLET_SERIAL=emulator-5556 python3 -m tools.android_assets

The emulators must already be running. See docs/android-assets.md.
"""
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
import zipfile
import zoneinfo
from dataclasses import dataclass
from html import escape
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
OUT = ASSETS / "Android"
# Review sheets and the archive stay outside assets/.
BUILD = ROOT / "android/build/assets"
APP = "dev.veeso.meirihanzi"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
RED = "#DE2910"

# The lesson every capture uses: 行 on March 14, 2027, as in the Apple set, with daily words off.
ZONE = "Europe/Rome"
MOMENT = datetime.datetime(2027, 3, 14, 9, 41, tzinfo=zoneinfo.ZoneInfo(ZONE))
CHARACTER = "行"
WORD = "银行"


@dataclass(frozen=True)
class Device:
    prefix: str
    avd: str
    variable: str
    size: tuple[int, int]
    density: int
    canvas: tuple[int, int]


DEVICES = (
    Device("Pixel10", "Pixel_10", "PIXEL_SERIAL", (1080, 2424), 420, (1440, 2560)),
    Device("PixelTablet", "Pixel_Tablet", "TABLET_SERIAL", (2560, 1600), 320, (2560, 1440)),
)

# Upload order, headline and caption, worded as in the Apple set.
STORE = (
    ("Lesson", "One Hanzi a day", "Hear how to say it in Mandarin"),
    ("Widgets", "Today’s Hanzi at a glance", "Tap either widget to open the lesson"),
    ("Strokes", "Follow each stroke", "Replay it or step through at your pace"),
    ("Writing", "Practice writing Hanzi", "Trace each stroke or write from memory"),
    ("WordLesson", "Learn whole words", "Hear the word and explore each character"),
    ("History", "Revisit the last 30 days", "Tap a date to review its lesson"),
    ("Search", "Search by sound or character", "Enter Hanzi or pinyin with or without tones"),
    ("Saved", "Keep your favorites", "Bookmark a character or word to revisit it"),
)


def run(*command, **options):
    return subprocess.run(command, check=True, capture_output=True, **options).stdout


class Emulator:
    def __init__(self, device: Device):
        self.device = device
        self.serial = os.environ.get(device.variable)
        if not self.serial:
            raise SystemExit(f"Set {device.variable} to the serial of a running {device.avd} emulator")

    def adb(self, *arguments) -> bytes:
        return run("adb", "-s", self.serial, *arguments)

    def shell(self, *arguments) -> str:
        return self.adb("shell", *arguments).decode().strip()

    def verify(self):
        """Refuse any other profile, so that no substitute ends up in the store."""
        name = self.adb("emu", "avd", "name").decode().split()[0]
        size = self.shell("wm", "size").split()[-1]
        density = self.shell("wm", "density").split()[-1]
        expected = (self.device.avd, "x".join(map(str, self.device.size)), str(self.device.density))
        # A tablet reports its natural orientation, which may be either way round.
        turned = (expected[0], "x".join(map(str, self.device.size[::-1])), expected[2])
        if (name, size, density) not in (expected, turned):
            raise SystemExit(f"{self.serial} is {name} {size} at {density} dpi, expected {expected}")
        locale = self.shell("settings", "get", "system", "system_locales")
        if locale not in ("null", "") and not locale.startswith("en"):
            raise SystemExit(f"{self.serial} must use English, not {locale}")

    def prepare(self):
        self.shell("settings", "put", "system", "font_scale", "1.0")
        self.shell("cmd", "uimode", "night", "no")
        self.shell("cmd", "alarm", "set-timezone", ZONE)
        self.shell("settings", "put", "global", "auto_time", "0")
        self.shell("cmd", "alarm", "set-time", str(int(MOMENT.timestamp() * 1000)))
        self.shell("settings", "put", "global", "sysui_demo_allowed", "1")
        for command in (
            "enter",
            "clock -e hhmm 0941",
            "battery -e level 100 -e plugged false",
            "network -e wifi show -e level 4 -e fully true",
            "network -e mobile hide",
            "notifications -e visible false",
        ):
            self.demo(command)

    def demo(self, command: str):
        self.shell(f"am broadcast -a com.android.systemui.demo -e command {command}")

    def restore(self):
        self.demo("exit")
        self.shell("settings", "put", "global", "auto_time", "1")
        subprocess.run(["adb", "-s", self.serial, "uninstall", APP], capture_output=True)

    def install(self):
        """A clean state: no saved choices, bookmarks or pinned widgets."""
        subprocess.run(["adb", "-s", self.serial, "uninstall", APP], capture_output=True)
        run(
            str(ROOT / "android/gradlew"), "-p", str(ROOT / "android"), "-q", ":app:installDebug",
            env={**os.environ, "ANDROID_SERIAL": self.serial},
        )

    def nodes(self) -> list[ET.Element]:
        self.shell("uiautomator", "dump", "/sdcard/ui.xml")
        return list(ET.fromstring(self.adb("exec-out", "cat", "/sdcard/ui.xml")).iter("node"))

    def find(self, label: str, attempts: int = 8) -> ET.Element | None:
        """The last node whose text or description is `label`, waiting for it to appear."""
        for _ in range(attempts):
            found = [n for n in self.nodes() if label in (n.get("text"), n.get("content-desc"))]
            if found:
                return found[-1]
            time.sleep(1)
        return None

    def center(self, label: str) -> tuple[str, str]:
        node = self.find(label)
        if node is None:
            raise SystemExit(f"{self.serial}: nothing labeled {label!r} on screen")
        left, top, right, bottom = bounds(node)
        return str((left + right) // 2), str((top + bottom) // 2)

    def tap(self, label: str):
        self.shell("input", "tap", *self.center(label))
        time.sleep(1)

    def hide_keyboard(self):
        """Back closes an open keyboard; without one it would leave the screen."""
        if "mInputShown=true" in self.shell("dumpsys", "input_method"):
            self.shell("input", "keyevent", "KEYCODE_BACK")
            time.sleep(1)

    def scroll_to(self, label: str) -> bool:
        """Bring `label` into view. Returns whether that took any scrolling."""
        width, height = self.screen
        for attempt in range(8):
            node = self.find(label, attempts=1)
            # Clear of the bars at the bottom.
            if node is not None and bounds(node)[3] < height * 0.85:
                return attempt > 0
            # The right half is the details column in landscape.
            x = str(width * 3 // 4)
            self.shell("input", "swipe", x, str(height * 7 // 10), x, str(height * 4 // 10), "600")
            time.sleep(1)
        raise SystemExit(f"{self.serial}: could not scroll to {label!r}")

    @property
    def screen(self) -> tuple[int, int]:
        return self.device.size

    def capture(self, screen: str) -> Path:
        time.sleep(2)
        path = OUT / "Application" / f"{self.device.prefix}-{screen}.png"
        path.write_bytes(self.adb("exec-out", "screencap", "-p"))
        return path

    def write(self, character: str, strokes: int):
        """Draw the first strokes along their medians in the practice square."""
        medians = json.loads((ROOT / "data/runtime/strokes.json").read_text(encoding="utf-8"))["medians"]
        square = max(
            (n for n in self.nodes() if n.get("text") == character),
            key=lambda n: (bounds(n)[2] - bounds(n)[0]),
        )
        left, top, right, bottom = bounds(square)

        def at(point):
            x, y = point
            return str(round(left + x * (right - left) / 1024)), str(round(top + (900 - y) * (bottom - top) / 1024))

        for median in medians[character][:strokes]:
            # One swipe per segment would lift the finger, so long bends are approximated end to end.
            self.shell("input", "swipe", *at(median[0]), *at(median[-1]), "300")
            time.sleep(0.6)


def bounds(node: ET.Element) -> tuple[int, int, int, int]:
    return tuple(map(int, re.findall(r"\d+", node.get("bounds"))))


def capture(emulator: Emulator) -> list[Path]:
    """Drive the app through every screen and return the captures."""
    emulator.shell("am", "start", "-n", f"{APP}/.MainActivity")
    emulator.tap("Allow")
    emulator.tap("Settings")
    shots = [emulator.capture("Collections")]
    emulator.tap("Include words in daily lessons")
    emulator.tap("Close settings")
    if emulator.find("March 14, 2027") is None:
        raise SystemExit(f"{emulator.serial}: the app does not show the controlled date")
    emulator.tap("Save lesson")
    width, height = emulator.screen
    if width > height:
        # Scroll the tablet's left column until the practice controls clear the bottom bar.
        x = str(width // 4)
        emulator.shell("input", "swipe", x, str(height // 2), x, str(height // 3), "500")
    shots.append(emulator.capture("Lesson"))

    # Reading the screen takes longer than a stroke, so the same button is tapped again by position.
    button = emulator.center("Replay stroke order")
    emulator.shell("input", "tap", *button)
    time.sleep(1.5)
    emulator.shell("input", "tap", *button)
    shots.append(emulator.capture("Strokes"))

    emulator.tap("Practice writing")
    emulator.write(CHARACTER, 2)
    shots.append(emulator.capture("Writing"))
    emulator.tap("Done")

    # Where the words are already on screen, the Lesson capture shows them.
    if emulator.scroll_to(WORD):
        shots.append(emulator.capture("Words"))
    emulator.tap(WORD)
    emulator.tap("Save lesson")
    shots.append(emulator.capture("WordLesson"))
    emulator.tap("Back")

    emulator.tap("History")
    shots.append(emulator.capture("History"))
    emulator.tap("Search")
    emulator.tap("Hanzi or pinyin")
    emulator.shell("input", "text", "hang")
    emulator.hide_keyboard()
    shots.append(emulator.capture("Search"))
    emulator.tap("Saved")
    shots.append(emulator.capture("Saved"))
    return shots


def widgets(emulator: Emulator) -> list[Path]:
    """Pin both Glance widgets and crop them out of the Home Screen."""
    emulator.shell("input", "keyevent", "KEYCODE_HOME")
    for name in ("Square", "Rectangle"):
        emulator.shell("am", "start", "-n", f"{APP}/.widget.PinWidgetActivity", "--es", "widget", name)
        emulator.tap("Add to home screen")
        time.sleep(3)
    emulator.shell("input", "keyevent", "KEYCODE_HOME")
    time.sleep(5)
    crops = []
    width = emulator.screen[0]
    for _ in range(3):
        placed = {
            n.get("content-desc"): bounds(n)
            for n in emulator.nodes()
            if n.get("content-desc") in ("Hanzi of the day", "Hanzi of the day, wide")
        }
        if len(placed) == 2:
            break
        # The launcher may have put them on the next page.
        emulator.shell("input", "swipe", str(width * 4 // 5), "600", str(width // 5), "600", "200")
        time.sleep(3)
    else:
        raise SystemExit(f"{emulator.serial}: the widgets are not on the Home Screen")
    home = emulator.adb("exec-out", "screencap", "-p")
    for name, label in (("Square", "Hanzi of the day"), ("Rectangle", "Hanzi of the day, wide")):
        left, top, right, bottom = placed[label]
        path = OUT / "Widgets" / f"{emulator.device.prefix}-{name}.png"
        width, height = right - left, bottom - top
        # The corners of the widget's paper, 22 dp, so that no wallpaper comes along.
        radius = 22 * emulator.device.density // 160
        run("magick", "png:-", "-crop", f"{width}x{height}+{left}+{top}", "+repage",
            "(", "-size", f"{width}x{height}", "xc:black", "-fill", "white",
            "-draw", f"roundrectangle 1,1 {width - 2},{height - 2} {radius},{radius}", ")",
            "-alpha", "off", "-compose", "CopyOpacity", "-composite", str(path),
            input=home)
        crops.append(path)
    return crops


def check(paths: list[Path], size: tuple[int, int] | None):
    """Reject empty, repeated or wrongly sized captures."""
    seen = {}
    for path in paths:
        data = path.read_bytes()
        if len(data) < 10_000:
            raise SystemExit(f"{path.name} is empty")
        digest = hashlib.sha256(data).hexdigest()
        if digest in seen:
            raise SystemExit(f"{path.name} repeats {seen[digest]}")
        seen[digest] = path.name
        if size and dimensions(path) not in (size, size[::-1]):
            raise SystemExit(f"{path.name} is {dimensions(path)}, expected {size}")


def dimensions(path: Path) -> tuple[int, int]:
    return tuple(map(int, run("magick", "identify", "-format", "%w %h", str(path)).split()))


def page(device: Device, headline: str, caption: str, body: str) -> str:
    width, height = device.canvas
    unit = min(width, height) / 100
    return f"""<!doctype html><meta charset="utf-8"><style>
* {{ margin: 0; padding: 0; box-sizing: border-box; }}
body {{ width: {width}px; height: {height}px; overflow: hidden; background: {RED}; color: white;
  font-family: "Avenir Next"; display: flex; flex-direction: column; align-items: center;
  padding: {3 * unit}px {4 * unit}px {4 * unit}px; }}
.wordmark {{ height: {7 * unit}px; }}
h1 {{ font-size: {6.2 * unit}px; font-weight: 700; margin: {2 * unit}px 0 {3 * unit}px; text-align: center; }}
main {{ flex: 1; min-height: 0; width: 100%; display: flex; align-items: center; justify-content: center;
  gap: {5 * unit}px; flex-direction: {"column" if height > width else "row"}; position: relative; }}
p {{ font-size: {3.6 * unit}px; margin-top: {3 * unit}px; text-align: center; }}
.device {{ height: 100%; background: #17130f; padding: {1.3 * unit}px;
  border-radius: {7 * unit if height > width else 4.5 * unit}px;
  box-shadow: 0 {2 * unit}px {5 * unit}px rgba(60, 0, 0, .45); display: flex; }}
.device img {{ height: 100%; border-radius: {5.8 * unit if height > width else 3.2 * unit}px; }}
.landscape {{ position: absolute; inset: 0; background-size: cover; background-position: center;
  mix-blend-mode: multiply; opacity: .28; }}
figure {{ display: flex; flex-direction: column; align-items: center; gap: {2 * unit}px; z-index: 1;
  font-size: {3 * unit}px; }}
figure img {{ filter: drop-shadow(0 {1.5 * unit}px {2 * unit}px rgba(60, 0, 0, .4)); }}
</style>
<img class="wordmark" src="{(ROOT / "site/assets/logotype.png").as_uri()}">
<h1>{escape(headline)}</h1>
<main>{body}</main>
<p>{escape(caption)}</p>
"""


def store(device: Device, screen: str, headline: str, caption: str, number: int, scratch: Path) -> Path:
    if screen == "Widgets":
        art = (ASSETS / "Creative/Universal.png").as_uri()
        square, rectangle = ((OUT / "Widgets" / f"{device.prefix}-{n}.png").as_uri() for n in ("Square", "Rectangle"))
        portrait = device.canvas[1] > device.canvas[0]
        body = (
            f'<div class="landscape" style="background-image:url({art})"></div>'
            f'<figure><figcaption>Square widget</figcaption>'
            f'<img src="{square}" style="width:{"60vw" if portrait else "22vw"}"></figure>'
            f'<figure><figcaption>Wide widget</figcaption>'
            f'<img src="{rectangle}" style="width:{"86vw" if portrait else "44vw"}"></figure>'
        )
    else:
        shot = (OUT / "Application" / f"{device.prefix}-{screen}.png").as_uri()
        body = f'<div class="device"><img src="{shot}"></div>'
    source = scratch / f"{device.prefix}-{screen}.html"
    source.write_text(page(device, headline, caption, body), encoding="utf-8")
    rendered = source.with_suffix(".png")
    run(CHROME, "--headless", "--hide-scrollbars", "--force-device-scale-factor=1",
        "--allow-file-access-from-files", f"--window-size={device.canvas[0]},{device.canvas[1]}",
        f"--screenshot={rendered}", source.as_uri())
    path = OUT / "Store" / f"{device.prefix}-{number:02}-{screen}.png"
    opaque(rendered, path)
    if dimensions(path) != device.canvas:
        raise SystemExit(f"{path.name} is {dimensions(path)}, expected {device.canvas}")
    return path


def opaque(source: Path, target: Path, *operations: str):
    """A 24-bit sRGB PNG without alpha, as Play requires."""
    run("magick", str(source), *operations, "-background", RED, "-alpha", "remove", "-alpha", "off",
        "-colorspace", "sRGB", "-depth", "8", "-strip", f"PNG24:{target}")


def creative():
    # The approved icon and landscape artwork; neither is generated again.
    run("magick", str(ASSETS / "AppIcon.png"), "-resize", "512x512", "-strip", f"PNG32:{OUT / 'Creative/PlayIcon.png'}")
    opaque(ASSETS / "Creative/Universal.png", OUT / "Creative/FeatureGraphic.png",
           "-resize", "1024x", "-gravity", "center", "-crop", "1024x500+0+0", "+repage")


def package():
    """Contact sheets for review, and the whole assets directory zipped outside it."""
    BUILD.mkdir(parents=True, exist_ok=True)
    for device in DEVICES:
        shots = sorted((OUT / "Store").glob(f"{device.prefix}-*.png"))
        run("magick", *map(str, shots), "-resize", "600x600", "-bordercolor", "white", "-border", "12",
            "+append", str(BUILD / f"{device.prefix}-contact.png"))
    with zipfile.ZipFile(BUILD / "meiri-hanzi-assets.zip", "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(ASSETS.rglob("*")):
            if path.is_file() and not path.name.startswith("."):
                archive.write(path, path.relative_to(ROOT))


def main():
    for tool in ("adb", "magick", CHROME):
        if not shutil.which(tool):
            raise SystemExit(f"{tool} is required")
    emulators = [Emulator(device) for device in DEVICES]
    for emulator in emulators:
        emulator.verify()
    for directory in ("Application", "Widgets", "Store", "Creative"):
        shutil.rmtree(OUT / directory, ignore_errors=True)
        (OUT / directory).mkdir(parents=True)
    for emulator in emulators:
        try:
            emulator.install()
            emulator.prepare()
            check(capture(emulator), emulator.device.size)
            check(widgets(emulator), None)
        finally:
            emulator.restore()
    with tempfile.TemporaryDirectory() as scratch:
        for device in DEVICES:
            check([store(device, screen, headline, caption, number, Path(scratch))
                   for number, (screen, headline, caption) in enumerate(STORE, start=1)], None)
    creative()
    package()
    print(f"Assets in {OUT.relative_to(ROOT)}; review sheets and archive in {BUILD.relative_to(ROOT)}")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(f"{' '.join(map(str, error.cmd))}\n{(error.stderr or b'').decode(errors='replace')}")
