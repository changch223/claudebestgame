"""App Store 用スクリーンショット合成（6.9インチ 1320x2868）。

使い方: python3 compose.py spec.json
spec.json: [{"src": "raw/01.png", "out": "out/ja/01.png", "lang": "ja",
             "eyebrow": "...", "title": "...", "sub": "..."}]
"""
import json, sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1320, 2868
PAPER = (238, 241, 246)
RULE = (214, 222, 234)
INK = (24, 32, 47)
INK2 = (75, 85, 105)
SHU = (207, 42, 31)

FONTS = {
    "ja": {"title": "/System/Library/Fonts/ヒラギノ角ゴシック W8.ttc",
           "sub": "/System/Library/Fonts/ヒラギノ角ゴシック W7.ttc"},
    "en": {"title": "/System/Library/Fonts/SFNS.ttf",
           "sub": "/System/Library/Fonts/SFNS.ttf"},
}


def font(lang, role, size):
    path = FONTS[lang][role]
    f = ImageFont.truetype(path, size)
    if path.endswith("SFNS.ttf"):
        try:
            f.set_variation_by_name("Black" if role == "title" else "Semibold")
        except Exception:
            pass
    return f


def wrap(draw, text, f, max_w):
    """改行(\n)は尊重。それ以外は幅に収まるよう折り返す（英語は単語単位、日本語は文字単位）。"""
    lines = []
    for para in text.split("\n"):
        tokens = para.split(" ") if " " in para else list(para)
        sep = " " if " " in para else ""
        cur = ""
        for t in tokens:
            cand = (cur + sep + t) if cur else t
            if draw.textlength(cand, font=f) <= max_w:
                cur = cand
            else:
                lines.append(cur)
                cur = t
        lines.append(cur)
    return lines


def compose(item):
    lang = item.get("lang", "ja")
    canvas = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(canvas)
    for y in range(40, H, 64):  # 調書の罫線
        d.line([(0, y), (W, y)], fill=RULE, width=2)

    # 見出しブロック
    y = 150
    if item.get("eyebrow"):
        f = font(lang, "sub", 46)
        d.text((W / 2, y), item["eyebrow"], font=f, fill=SHU, anchor="mt")
        y += 84
    ft = font(lang, "title", 112 if lang == "ja" else 104)
    for line in wrap(d, item["title"], ft, W - 160):
        # 「？」/ "?" だけ朱にする
        tw = d.textlength(line, font=ft)
        x = (W - tw) / 2
        for ch in line:
            d.text((x, y), ch, font=ft, fill=SHU if ch in "？?" else INK)
            x += d.textlength(ch, font=ft)
        y += 136
    if item.get("sub"):
        fs = font(lang, "sub", 54)
        y += 14
        for line in wrap(d, item["sub"], fs, W - 200):
            d.text((W / 2, y), line, font=fs, fill=INK2, anchor="mt")
            y += 74

    # 端末画面
    shot = Image.open(item["src"]).convert("RGB")
    sw = 1010
    sh = round(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    top = max(y + 60, 640)
    if top + sh > H - 40:
        top = H - 40 - sh
    left = (W - sw) // 2
    radius = 96
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, sh - 1], radius, fill=255)
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([left - 6, top + 24, left + sw + 6, top + sh + 30], radius, fill=(20, 30, 50, 80))
    shadow = shadow.filter(ImageFilter.GaussianBlur(36))
    canvas.paste(shadow, (0, 0), shadow)
    bezel = 18
    ImageDraw.Draw(canvas).rounded_rectangle([left - bezel, top - bezel, left + sw + bezel, top + sh + bezel], radius + bezel, fill=INK)
    canvas.paste(shot, (left, top), mask)

    os.makedirs(os.path.dirname(item["out"]), exist_ok=True)
    canvas.save(item["out"], "PNG")
    print("wrote", item["out"])


if __name__ == "__main__":
    for it in json.load(open(sys.argv[1], encoding="utf-8")):
        compose(it)
