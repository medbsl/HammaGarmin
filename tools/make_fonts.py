"""Generate the watch face's bitmap fonts (BMFont text format + grayscale PNG).

Usage:  python3 tools/make_fonts.py tools/fonts/RussoOne-Regular.ttf resources/fonts
Needs:  Pillow  (pip install Pillow)
"""
import sys
from PIL import Image, ImageDraw, ImageFont

TEXT = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:%°-. "

# name -> (cap height in px on the 454 px screen, characters)
FONTS = {
    "time":  (68, "0123456789:"),
    "value": (26, TEXT),
    "mid":   (17, TEXT),
    "label": (11, TEXT),
}
PAGE_W = 512
PAD = 2


def size_for_cap(ttf, cap):
    probe = ImageFont.truetype(ttf, 100)
    cap100 = -probe.getbbox("H", anchor="ls")[1]
    return round(100 * cap / cap100)


def make(ttf, outdir, name, cap, chars):
    size = size_for_cap(ttf, cap)
    font = ImageFont.truetype(ttf, size)
    boxes = {c: font.getbbox(c, anchor="ls") for c in chars}
    top = min(b[1] for c, b in boxes.items() if c != " ")
    bottom = max(b[3] for c, b in boxes.items() if c != " ")

    # simple row packing
    x = y = row_h = 0
    places = {}
    for c in chars:
        l, t, r, b = boxes[c]
        w, h = (0, 0) if c == " " else (r - l, b - t)
        if x + w + PAD > PAGE_W:
            x, y, row_h = 0, y + row_h + PAD, 0
        places[c] = (x, y, w, h)
        x += w + PAD
        row_h = max(row_h, h)
    page_h = 1
    while page_h < y + row_h + PAD:
        page_h *= 2

    img = Image.new("L", (PAGE_W, page_h), 0)
    draw = ImageDraw.Draw(img)
    lines = []
    for c in chars:
        l, t, r, b = boxes[c]
        px, py, w, h = places[c]
        if c != " ":
            draw.text((px - l, py - t), c, font=font, anchor="ls", fill=255)
        lines.append(
            f"char id={ord(c)} x={px} y={py} width={w} height={h} "
            f"xoffset={l if c != ' ' else 0} yoffset={t - top if c != ' ' else 0} "
            f"xadvance={round(font.getlength(c))} page=0 chnl=15"
        )

    png = f"{name}_0.png"
    img.save(f"{outdir}/{png}")
    header = [
        f'info face="{name}" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 '
        f"smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0",
        f"common lineHeight={bottom - top} base={-top} scaleW={PAGE_W} scaleH={page_h} "
        f"pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{png}"',
        f"chars count={len(chars)}",
    ]
    with open(f"{outdir}/{name}.fnt", "w", encoding="utf-8") as f:
        f.write("\n".join(header + lines) + "\n")
    print(f"{name}: size {size}px, line height {bottom - top}px, page {PAGE_W}x{page_h}")


if __name__ == "__main__":
    ttf, outdir = sys.argv[1], sys.argv[2]
    for name, (cap, chars) in FONTS.items():
        make(ttf, outdir, name, cap, chars)
