"""Eko Okur uygulama simgeleri ve yerel açılış görselleri üreticisi (2026-11-28).

Kaynak: açılış animasyonunda kullanılan ORİJİNAL logo `app/assets/branding/eko_okur_logo_transparent.png` (değiştirilmez)
ve açılış ekranının zemin rengi #07140F (`splash_screen.dart`). Yeni logo TASARLANMAZ; logo yalnızca kırpılır, ölçeklenir ve
zemin üzerine ortalanır.

Kullanım (proje kökünden):  python -I scripts/generate_app_icons.py
Gerekli: Pillow. Çıktılar (üzerine yazar): Android mipmap/drawable/values, iOS AppIcon + LaunchImage, docs/store.
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "app"
LOGO = APP / "assets/branding/eko_okur_logo_transparent.png"
BG = (7, 20, 15)  # #07140F — splash_screen.dart ile aynı

src = Image.open(LOGO).convert("RGBA")
logo = src.crop(src.getchannel("A").getbbox())  # yalnızca görünen logo alanı (oran korunur)


def fit(canvas: int, fill: float, bg=BG, alpha=False) -> Image.Image:
    """canvas×canvas kare; logo, uzun kenarı canvas*fill olacak şekilde ortalanır."""
    w, h = logo.size
    scale = canvas * fill / max(w, h)
    lw, lh = max(1, round(w * scale)), max(1, round(h * scale))
    im = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0) if alpha else bg + (255,))
    im.alpha_composite(logo.resize((lw, lh), Image.LANCZOS), ((canvas - lw) // 2, (canvas - lh) // 2))
    return im if alpha else im.convert("RGB")  # iOS/Play: şeffaflık YOK


def logo_only(height: int) -> Image.Image:
    w, h = logo.size
    return logo.resize((max(1, round(w * height / h)), height), Image.LANCZOS)


out = []
# ---------------- Android ----------------
res = APP / "android/app/src/main/res"
dens = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
for d, k in dens.items():
    # Eski tip (API < 26) simge: tam kare, marka zemini
    p = res / f"mipmap-{d}/ic_launcher.png"
    fit(round(48 * k), 0.80).save(p, optimize=True)
    out.append(p)
    # Uyarlanabilir simge ön katmanı (108dp; görünür güvenli alan merkezdeki 66dp) — logo yüksekliği %58
    p = res / f"mipmap-{d}/ic_launcher_foreground.png"
    fit(round(108 * k), 0.58, alpha=True).save(p, optimize=True)
    out.append(p)
    # Yerel açılış ekranı logosu (~200dp; Flutter açılış animasyonundaki boyuta yakın)
    (res / f"drawable-{d}").mkdir(exist_ok=True)
    p = res / f"drawable-{d}/launch_logo.png"
    logo_only(round(200 * k)).save(p, optimize=True)
    out.append(p)

(res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
(res / "mipmap-anydpi-v26/ic_launcher.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    "<!-- Uyarlanabilir simge (Android 8+): marka zemini + ortalanmış Eko Okur logosu (generate_app_icons.py) -->\n"
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
    "</adaptive-icon>\n",
    encoding="utf-8",
)
(res / "values/colors.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
    "    <!-- Eko Okur marka zemini — Flutter açılış ekranıyla (splash_screen.dart) aynı -->\n"
    '    <color name="ic_launcher_background">#07140F</color>\n'
    '    <color name="eko_splash_background">#07140F</color>\n'
    "</resources>\n",
    encoding="utf-8",
)
launch_xml = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    "<!-- Yerel açılış ekranı: Flutter açılış animasyonuyla aynı zemin ve logo (geçişte renk/şekil sıçraması olmaz) -->\n"
    '<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <item android:drawable="@color/eko_splash_background" />\n'
    "    <item>\n"
    '        <bitmap android:gravity="center" android:src="@drawable/launch_logo" />\n'
    "    </item>\n"
    "</layer-list>\n"
)
for d in ("drawable", "drawable-v21"):
    (res / d / "launch_background.xml").write_text(launch_xml, encoding="utf-8")
# Android 12+ sistem açılış ekranı: zemin rengi (simge = uygulamanın uyarlanabilir simgesi)
for folder, parent in (("values-v31", "@android:style/Theme.Light.NoTitleBar"), ("values-night-v31", "@android:style/Theme.Black.NoTitleBar")):
    (res / folder).mkdir(exist_ok=True)
    (res / folder / "styles.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        "    <!-- Android 12+ açılış ekranı: marka zemini (generate_app_icons.py). NormalTheme values/ ile aynı. -->\n"
        f'    <style name="LaunchTheme" parent="{parent}">\n'
        '        <item name="android:windowBackground">@drawable/launch_background</item>\n'
        '        <item name="android:windowSplashScreenBackground">@color/eko_splash_background</item>\n'
        "    </style>\n"
        f'    <style name="NormalTheme" parent="{parent}">\n'
        '        <item name="android:windowBackground">?android:colorBackground</item>\n'
        "    </style>\n</resources>\n",
        encoding="utf-8",
    )

# ---------------- iOS ----------------
icons = APP / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
for img in json.loads((icons / "Contents.json").read_text(encoding="utf-8"))["images"]:
    pt = float(img["size"].split("x")[0])
    px = round(pt * int(img["scale"][0]))
    p = icons / img["filename"]
    fit(px, 0.72).save(p, optimize=True)  # RGB — şeffaflık yok (App Store gereği)
    out.append(p)
launch = APP / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
for name, k in (("LaunchImage.png", 1), ("LaunchImage@2x.png", 2), ("LaunchImage@3x.png", 3)):
    p = launch / name
    logo_only(round(185 * k)).save(p, optimize=True)
    out.append(p)

# ---------------- Mağaza ----------------
store = ROOT / "docs/store"
store.mkdir(parents=True, exist_ok=True)
fit(512, 0.72).save(store / "play_store_icon_512.png", optimize=True)
fit(1024, 0.72).save(store / "app_store_icon_1024.png", optimize=True)
out += [store / "play_store_icon_512.png", store / "app_store_icon_1024.png"]
print(f"{len(out)} görsel üretildi; logo {logo.size} (kaynak {src.size})")
