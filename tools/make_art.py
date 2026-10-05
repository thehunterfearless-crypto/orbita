"""Genera icono (512 y 1024 adaptativo) y gráfico destacado de Play Store para Órbita."""
import math, sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
S = 4  # supersampling

def gradient(w, h, top, bot):
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / max(1, h - 1)
        d.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    return im

def glow(base, xy, r, color, strength=1.0, blur=0.6):
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x, y = xy
    d.ellipse([x - r, y - r, x + r, y + r], fill=color + (int(255 * strength),))
    layer = layer.filter(ImageFilter.GaussianBlur(r * blur))
    base.alpha_composite(layer)

def scene(w, h, cx, cy, R, stars=True, planet2=True):
    im = gradient(w, h, (8, 12, 34), (14, 34, 66)).convert("RGBA")
    d = ImageDraw.Draw(im)
    import random
    random.seed(7)
    if stars:
        for _ in range(int(w * h / (60000 * S))):
            x, y = random.random() * w, random.random() * h
            s = random.random() * 1.6 * S + 0.6 * S
            a = int(60 + random.random() * 140)
            d.ellipse([x - s, y - s, x + s, y + s], fill=(255, 255, 255, a))
    accent = (90, 190, 255)
    # órbita punteada
    n = 30
    ow = max(3, int(R * 0.035))
    for k in range(n):
        a0 = k * 360 / n
        d.arc([cx - R, cy - R, cx + R, cy + R], a0, a0 + 360 / n * 0.55, fill=accent + (200,), width=ow)
    # planeta
    pr = R * 0.36
    glow(im, (cx, cy), pr * 1.5, (120, 200, 255), 0.6)
    d = ImageDraw.Draw(im)
    d.ellipse([cx - pr, cy - pr, cx + pr, cy + pr], fill=(110, 185, 240, 255))
    hr = pr * 0.55
    hx, hy = cx - pr * 0.25, cy - pr * 0.25
    d.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=(190, 230, 255, 255))
    if planet2:
        p2 = (cx + R * 1.5, cy + R * 0.95)
        glow(im, p2, R * 0.25, (200, 150, 255), 0.5)
        d = ImageDraw.Draw(im)
        r2 = R * 0.17
        d.ellipse([p2[0] - r2, p2[1] - r2, p2[0] + r2, p2[1] + r2], fill=(190, 140, 255, 255))
    # estela + chispa
    ang = math.radians(-40)
    sx, sy = cx + math.cos(ang) * R, cy + math.sin(ang) * R
    for k in range(40, 0, -1):
        a = ang - k * 0.018
        tx, ty = cx + math.cos(a) * R, cy + math.sin(a) * R
        rr = R * 0.07 * (1 - k / 44)
        d.ellipse([tx - rr, ty - rr, tx + rr, ty + rr], fill=(255, 240, 190, int(180 * (1 - k / 40))))
    glow(im, (sx, sy), R * 0.28, (255, 235, 170), 0.9)
    d = ImageDraw.Draw(im)
    sr = R * 0.085
    d.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=(255, 245, 200, 255))
    d.ellipse([sx - sr / 2, sy - sr / 2, sx + sr / 2, sy + sr / 2], fill=(255, 255, 255, 255))
    return im

def font(size):
    for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()

os.makedirs(OUT, exist_ok=True)
# Icono 512 (Play Store) y icon.png del proyecto
w = 512 * S
ic = scene(w, w, w * 0.5, w * 0.52, w * 0.3, planet2=False)
ic.resize((512, 512), Image.LANCZOS).convert("RGB").save(f"{OUT}/icon-512.png")
# Icono adaptativo Android: primer plano (transparente) y fondo
fg = Image.new("RGBA", (w, w), (0, 0, 0, 0))
full = scene(w, w, w * 0.5, w * 0.5, w * 0.2, stars=False, planet2=False)
bg = gradient(w, w, (8, 12, 34), (14, 34, 66)).convert("RGBA")
# primer plano = escena menos fondo (aproximación: recortar círculo central de la escena)
mask = Image.new("L", (w, w), 0)
ImageDraw.Draw(mask).ellipse([w * 0.22, w * 0.22, w * 0.78, w * 0.78], fill=255)
mask = mask.filter(ImageFilter.GaussianBlur(w * 0.02))
fg.paste(full, (0, 0), mask)
fg.resize((432, 432), Image.LANCZOS).save(f"{OUT}/icon-foreground-432.png")
bg.resize((432, 432), Image.LANCZOS).convert("RGB").save(f"{OUT}/icon-background-432.png")
# Gráfico destacado 1024x500
fw, fh = 1024 * S, 500 * S
fe = scene(fw, fh, fw * 0.24, fh * 0.55, fh * 0.32)
d = ImageDraw.Draw(fe)
f1 = font(110 * S)
f2 = font(34 * S)
d.text((fw * 0.46, fh * 0.26), "ÓRBITA", font=f1, fill=(255, 255, 255, 255))
d.text((fw * 0.465, fh * 0.6), "Un toque. Un salto. Sin fin.", font=f2, fill=(200, 225, 255, 255))
fe.resize((1024, 500), Image.LANCZOS).convert("RGB").save(f"{OUT}/feature-graphic-1024x500.png")
print("ok")
