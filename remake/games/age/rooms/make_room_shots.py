"""Screenshots of every AGE 2D room in both looks, plus a contact sheet:
    python games/age/rooms/make_room_shots.py [--size=1280x800]
Writes remake/art/screenshots/age_room_<level>_{remake,classic}.png and age_rooms_sheet.png. Each shot is a
background (off-screen, --sandbox) run of games/age/rooms/age_room.tscn with --room=<level>: the room's entry
event runs through the stand-in VM (animations and hotspots as the entry script sets them with all globals 0),
and the remake shot puts the keyboard focus on the first reachable hotspot (its outline shows).
"""
import os
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
REMAKE = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REMAKE, "art", "screenshots")
GODOT = os.environ.get("GODOT") or os.path.join(
    os.environ["LOCALAPPDATA"], "Microsoft", "WinGet", "Packages",
    "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe", "Godot_v4.7.2-stable_win64.exe")  # GUI build: no console window (README "Run")
BASH = os.environ.get("BASH_EXE") or r"C:\Program Files\Git\bin\bash.exe"  # godot_bg.sh: GUI exe, window behind the others
LEVELS = ["M3_00", "M6_00", "M6_01", "M6_02", "M6_03", "M6_04", "M5_00", "M2_01", "M9_00"]


def shot(level, look, size):
    path = os.path.join(OUT, "age_room_%s_%s.png" % (level, look))
    hud = "classic" if look == "classic" else "modern"
    args = [BASH, os.path.join(REMAKE, "godot_bg.sh"), "--path", REMAKE, "--quit-after", "600", "--resolution", size,
            "res://games/age/rooms/age_room.tscn", "--", "--game=age", "--sandbox", "--room=" + level,
            "--hud=" + hud, "--shot-frames=150", "--screenshot=" + path.replace("\\", "/")]
    if look == "remake":
        args.append("--focus=first")
    subprocess.run(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=180)
    if not os.path.exists(path):
        raise SystemExit("no screenshot for %s %s" % (level, look))
    return path


def main():
    size = "1280x800"
    for a in sys.argv[1:]:
        if a.startswith("--size="):
            size = a[7:]
    os.makedirs(OUT, exist_ok=True)
    tw, th = 480, 300
    sheet = Image.new("RGB", (tw * 2 + 30, (th + 26) * len(LEVELS) + 10), (24, 24, 28))
    d = ImageDraw.Draw(sheet)
    for row, lv in enumerate(LEVELS):
        for col, look in enumerate(["remake", "classic"]):
            im = Image.open(shot(lv, look, size)).convert("RGB").resize((tw, th), Image.LANCZOS)
            x, y = 10 + col * (tw + 10), 10 + row * (th + 26)
            sheet.paste(im, (x, y + 16))
            d.text((x, y + 2), "%s  %s" % (lv, look), fill=(230, 230, 230))
            print(lv, look)
    sheet.save(os.path.join(OUT, "age_rooms_sheet.png"))


if __name__ == "__main__":
    main()
