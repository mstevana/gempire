"""Builds the app icon from the FORMEC01 render of tools/icon_render.tscn.

Usage (from remake/): python tools/make_icon.py C:/path/formec.png
Writes icon.png (256 px, project icon) and icon.ico (16..256 px, Windows export) in remake/.
The pod sits on a dark rounded badge with an amber hover glow under it (the game's hover field).
"""
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

S = 1024          # working size
RADIUS = 190      # badge corner radius
MARGIN = 24
HERE = Path(__file__).resolve().parent.parent


def badge() -> tuple:
    bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # vertical gradient: deep blue-violet sky to near black
    grad = Image.new("RGBA", (S, S))
    px = grad.load()
    for y in range(S):
        t = y / (S - 1)
        c = (int(28 * (1 - t) + 8 * t), int(30 * (1 - t) + 8 * t), int(62 * (1 - t) + 14 * t), 255)
        for x in range(S):
            px[x, y] = c
    # a few stars in the upper half
    rnd = random.Random(7)
    d = ImageDraw.Draw(grad)
    for _ in range(70):
        x, y = rnd.randrange(MARGIN, S - MARGIN), rnd.randrange(MARGIN, S // 2)
        r = rnd.choice((1, 1, 2, 2, 3))
        a = rnd.randrange(110, 230)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(220, 225, 255, a))
    # amber hover glow on the ground under the pod
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((170, 700, 900, 960), fill=(255, 120, 30, 200))
    glow = glow.filter(ImageFilter.GaussianBlur(70))
    grad = Image.alpha_composite(grad, glow)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((MARGIN, MARGIN, S - MARGIN, S - MARGIN), RADIUS, fill=255)
    bg.paste(grad, (0, 0), mask)
    # thin worn-metal rim
    ImageDraw.Draw(bg).rounded_rectangle((MARGIN, MARGIN, S - MARGIN, S - MARGIN), RADIUS,
                                         outline=(150, 140, 120, 255), width=10)
    return bg, mask


def main(src: str) -> None:
    pod = Image.open(src).convert("RGBA")
    pod = pod.crop(pod.getchannel("A").getbbox())
    # fit the pod inside the badge, a little low (room for the antenna, glow under the skids)
    box = S - 2 * MARGIN - 70
    k = box / max(pod.size)
    pod = pod.resize((round(pod.width * k), round(pod.height * k)), Image.LANCZOS)
    bg, mask = badge()
    # soft contact shadow
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse((230, 820, 860, 930), fill=(0, 0, 0, 150))
    bg = Image.alpha_composite(bg, shadow.filter(ImageFilter.GaussianBlur(30)))
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.paste(pod, ((S - pod.width) // 2, S - MARGIN - 40 - pod.height), pod)
    # clip the pod to the badge
    layer.putalpha(Image.composite(layer.getchannel("A"), Image.new("L", (S, S), 0), mask))
    out = Image.alpha_composite(bg, layer)
    out.resize((256, 256), Image.LANCZOS).save(HERE / "icon.png")
    out.save(HERE / "icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("wrote", HERE / "icon.png", HERE / "icon.ico")


if __name__ == "__main__":
    main(sys.argv[1])
