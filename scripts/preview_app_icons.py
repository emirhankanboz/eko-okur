"""Üretilen simgelerin önizleme sayfası (docs/store/icon_preview.png) — yalnızca inceleme içindir, uygulamaya girmez."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "app"
ios = Image.open(APP / "ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png").convert("RGBA")
fg = Image.open(APP / "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png").convert("RGBA")
legacy = Image.open(APP / "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png").convert("RGBA")
launch = Image.open(APP / "android/app/src/main/res/drawable-xxxhdpi/launch_logo.png").convert("RGBA")
BG = (7, 20, 15, 255)


def masked(im: Image.Image, size: int, shape: str) -> Image.Image:
    im = im.resize((size, size), Image.LANCZOS)
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    if shape == "circle":
        d.ellipse((0, 0, size - 1, size - 1), fill=255)
    else:  # yuvarlatılmış kare (iOS / Android squircle yaklaşık)
        d.rounded_rectangle((0, 0, size - 1, size - 1), radius=int(size * 0.2237), fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(im, (0, 0), m)
    return out


def adaptive(size: int, shape: str) -> Image.Image:
    # 108dp katmanın ortadaki 72dp'si görünür (dış %16,7 kırpılır), sonra maske
    full = Image.new("RGBA", fg.size, BG)
    full.alpha_composite(fg)
    c = fg.size[0]
    inset = round(c * 18 / 108)
    return masked(full.crop((inset, inset, c - inset, c - inset)), size, shape)


W, H = 1500, 900
sheet = Image.new("RGBA", (W, H), (245, 243, 238, 255))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arial.ttf", 22)
    small = ImageFont.truetype("arial.ttf", 17)
except OSError:
    font = small = ImageFont.load_default()

d.text((40, 24), "Eko Okur — uygulama simgesi ve yerel açılış ekranı önizlemesi (orijinal logo, zemin #07140F)", fill=(29, 35, 33), font=font)
items = [
    (masked(ios, 220, "squircle"), "iOS (App Store 1024 → maske)"),
    (adaptive(220, "circle"), "Android uyarlanabilir — daire"),
    (adaptive(220, "squircle"), "Android uyarlanabilir — kare"),
    (masked(legacy, 220, "squircle"), "Android eski tip (API<26)"),
]
x = 40
for im, label in items:
    sheet.alpha_composite(im, (x, 90))
    d.text((x, 325), label, fill=(94, 104, 100), font=small)
    x += 300
# küçük boyutlar
x = 40
for s in (120, 87, 60, 40, 29):
    sheet.alpha_composite(masked(ios, s, "squircle"), (x, 380))
    d.text((x, 380 + s + 6), f"{s}px", fill=(94, 104, 100), font=small)
    x += s + 40
# telefon: yerel açılış ekranı (Flutter animasyonuyla aynı zemin + logo)
for i, label in enumerate(["Android açılış (yerel)", "iOS açılış (yerel)"]):
    px, py, pw, ph = 900 + i * 300, 380, 250, 480
    phone = Image.new("RGBA", (pw, ph), BG)
    lg = launch.resize((round(launch.width * 140 / launch.height), 140), Image.LANCZOS)
    phone.alpha_composite(lg, ((pw - lg.width) // 2, (ph - lg.height) // 2))
    mm = Image.new("L", (pw, ph), 0)
    ImageDraw.Draw(mm).rounded_rectangle((0, 0, pw - 1, ph - 1), radius=32, fill=255)
    sheet.paste(phone, (px, py), mm)
    d.text((px, py + ph + 8), label, fill=(94, 104, 100), font=small)
d.text((40, 560), "Not: Android 12+ sistem açılışı uyarlanabilir simgeyi aynı zeminde gösterir.\nGerçek cihaz/simülatörde görsel kontrol gerekir (bu sayfa yaklaşık maske önizlemesidir).",
       fill=(94, 104, 100), font=small)
out = ROOT / "docs/store/icon_preview.png"
sheet.convert("RGB").save(out, optimize=True)
print(out)
