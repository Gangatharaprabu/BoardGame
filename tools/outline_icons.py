"""Adds the black sticker outline to the raw gear icons and shrinks them to 256 px.
Usage: python3 tools/outline_icons.py raw_dir out_dir"""
import sys, os
from PIL import Image, ImageFilter
raw, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
for f in sorted(os.listdir(raw)):
    if not f.startswith("g_") or not f.endswith(".png"):
        continue
    im = Image.open(os.path.join(raw, f)).convert("RGBA")
    bbox = im.getbbox()
    im = im.crop(bbox)
    s = 200 / max(im.size)
    im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS)
    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    canvas.paste(im, ((256 - im.width) // 2, (256 - im.height) // 2), im)
    a = canvas.split()[3].point(lambda v: 255 if v > 40 else 0)
    ol = a.filter(ImageFilter.MaxFilter(9))
    black = Image.new("RGBA", (256, 256), (14, 14, 18, 255))
    res = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    res.paste(black, (0, 0), ol)
    res.alpha_composite(canvas)
    res.save(os.path.join(out, f))
