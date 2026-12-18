"""Generate iOS AppIcon (1024, opaque) and launch splash images."""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "ios", "App", "App", "Assets.xcassets")
ICON_DIR = os.path.join(ASSETS, "AppIcon.appiconset")
SPLASH_DIR = os.path.join(ASSETS, "Splash.imageset")
S = 1024


def mark(size=S, rounded=True):
    """App icon artwork (opaque dark square with brand bag + note)."""
    im = Image.new("RGBA", (size, size), (14, 16, 21, 255))
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((size * 0.48, -size * 0.28, size * 1.32, size * 0.62), fill=(254, 44, 85, 155))
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.13))
    im.alpha_composite(glow)

    # subtle bottom-left teal accent
    glow2 = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(glow2).ellipse((-size * 0.3, size * 0.62, size * 0.5, size * 1.3), fill=(37, 244, 238, 42))
    glow2 = glow2.filter(ImageFilter.GaussianBlur(size * 0.16))
    im.alpha_composite(glow2)

    d = ImageDraw.Draw(im)

    def sc(v):
        return int(size * v)

    # bag handle
    d.arc((sc(0.365), sc(0.19), sc(0.635), sc(0.52)), 180, 360, fill="white", width=sc(0.047))
    d.rectangle((sc(0.365), sc(0.355), sc(0.365) + sc(0.047), sc(0.44)), fill="white")
    d.rectangle((sc(0.635) - sc(0.047), sc(0.355), sc(0.635), sc(0.44)), fill="white")
    # bag body
    d.rounded_rectangle((sc(0.255), sc(0.375), sc(0.745), sc(0.745)), radius=sc(0.07), fill="white")
    # musical note
    pink = (254, 44, 85, 255)
    w = max(2, sc(0.034))
    d.line([(sc(0.45), sc(0.62)), (sc(0.45), sc(0.475)), (sc(0.605), sc(0.445)), (sc(0.605), sc(0.59))],
           fill=pink, width=w, joint="curve")
    d.ellipse((sc(0.377), sc(0.585), sc(0.377) + sc(0.087), sc(0.585) + sc(0.072)), fill=pink)
    d.ellipse((sc(0.532), sc(0.548), sc(0.532) + sc(0.087), sc(0.548) + sc(0.072)), fill=pink)

    if not rounded:
        return im.convert("RGB")
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=int(size * 0.225), fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out


def make_splash(px):
    # square canvas; aspectFill on phones keeps the centred logo/text inside the crop
    bg = Image.new("RGBA", (px, px), (14, 16, 21, 255))
    glow = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((px * 0.42, -px * 0.3, px * 1.25, px * 0.58), fill=(254, 44, 85, 135))
    glow = glow.filter(ImageFilter.GaussianBlur(px * 0.14))
    bg.alpha_composite(glow)

    logo_px = int(px * 0.16)
    logo = mark(logo_px, rounded=True)
    # soft shadow under logo
    sh = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        ((px - logo_px) // 2, int(px * 0.405) + 26, (px + logo_px) // 2, int(px * 0.405) + logo_px + 26),
        radius=int(logo_px * 0.225), fill=(0, 0, 0, 110))
    sh = sh.filter(ImageFilter.GaussianBlur(30))
    bg.alpha_composite(sh)
    bg.alpha_composite(logo, ((px - logo_px) // 2, int(px * 0.405)))

    d = ImageDraw.Draw(bg)
    text = "TikTok Shop"
    font_file = None
    for cand in (
        "C:/Windows/Fonts/segoeuib.ttf",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    ):
        if os.path.exists(cand):
            font_file = cand
            break
    font = ImageFont.truetype(font_file, int(px * 0.052)) if font_file else ImageFont.load_default()
    bbox = d.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    d.text(((px - tw) / 2, int(px * 0.405) + logo_px + int(px * 0.038)), text, font=font, fill=(255, 255, 255, 255))

    sub = "Compras globales · Reembolsos"
    subfont = None
    for cand in ("C:/Windows/Fonts/segoeui.ttf", "/System/Library/Fonts/Supplemental/Arial.ttf"):
        if os.path.exists(cand):
            subfont = cand
            break
    sfont = ImageFont.truetype(subfont, int(px * 0.024)) if subfont else ImageFont.load_default()
    sb = d.textbbox((0, 0), sub, font=sfont)
    d.text(((px - (sb[2] - sb[0])) / 2, int(px * 0.405) + logo_px + int(px * 0.118)), sub, font=sfont, fill=(255, 255, 255, 150))
    return bg.convert("RGB")


def main():
    os.makedirs(ICON_DIR, exist_ok=True)
    os.makedirs(SPLASH_DIR, exist_ok=True)
    icon = mark(S, rounded=False)
    icon.save(os.path.join(ICON_DIR, "AppIcon-1024.png"), "PNG", optimize=True)
    old = os.path.join(ICON_DIR, "AppIcon-512@2x.png")
    if os.path.exists(old):
        os.remove(old)
    with open(os.path.join(ICON_DIR, "Contents.json"), "w", encoding="utf-8") as f:
        f.write('''{
  "images" : [
    {
      "filename" : "AppIcon-1024.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
''')
    big = make_splash(2732)
    big.save(os.path.join(SPLASH_DIR, "splash-2732x2732.png"), "PNG", optimize=True)
    big.save(os.path.join(SPLASH_DIR, "splash-2732x2732-1.png"), "PNG", optimize=True)
    make_splash(1366).save(os.path.join(SPLASH_DIR, "splash-2732x2732-2.png"), "PNG", optimize=True)
    print("iOS icon + splash generated")


if __name__ == "__main__":
    main()
