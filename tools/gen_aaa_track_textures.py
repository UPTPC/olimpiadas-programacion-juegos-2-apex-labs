"""
Generates high-resolution 1024px photographic-style PBR textures for the AAA Blender Miami Circuit:
  1. palm_frond_alpha.png  (RGBA alpha-cutout feathered tropical palm frond with realistic leaflets & stem)
  2. palm_bark.jpg         (Ringed weathered royal palm bark albedo)
  3. fia_kerb_scuffed.jpg  (Weathered red/white FIA concrete kerb with black tire rubber scuff marks)
  4. fia_sponsor_banner.png (High-contrast carbon/gold/cyan APEX VELOCITY GRAND PRIX motorsport gantry & billboard banner)
  5. plaza_paver.jpg       (Dark urban granite/concrete city block paving tiles for downtown plazas)
"""

import os
import math
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_DIR = r"C:\Juegos\olimpiadas\assets_pro\tracks\textures"
os.makedirs(OUT_DIR, exist_ok=True)
random.seed(1337)


def gen_palm_frond_alpha():
    W, H = 512, 1024
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx = W // 2
    # Central woody-green rachis stem tapering from bottom (y=H-10) to tip (y=24)
    for y in range(24, H - 10):
        t = (y - 24) / float(H - 34)  # 0 at tip, 1 at base
        sw = max(2, int(2 + t * 9))
        r = int(42 + t * 38)
        g = int(76 + t * 24)
        b = int(26 + t * 14)
        draw.line([(cx - sw // 2, y), (cx + sw // 2, y)], fill=(r, g, b, 255))

    # Individual feathered leaflets along both sides of the stem (46 pairs!)
    n_pairs = 46
    for i in range(n_pairs):
        t = i / float(n_pairs - 1)  # 0 near base, 1 near tip
        y_base = int(H - 70 - t * (H - 115))
        # Envelope: widest in the middle, tapering at base and tip
        env = math.sin(math.pow(t, 0.85) * math.pi)
        leaf_len = int(48 + env * 195)
        leaf_w = max(5, int(7 + env * 10))
        angle_up = -0.35 - t * 0.55  # Points outward and slightly toward tip

        for side in (-1, 1):
            pts_top = []
            pts_bot = []
            segs = 10
            jitter = random.uniform(-0.07, 0.07)
            ang = angle_up + jitter
            for s in range(segs + 1):
                st = s / float(segs)
                # Natural graceful droop along each leaflet
                dx = side * st * leaf_len * math.cos(ang)
                dy = st * leaf_len * math.sin(ang) + (st * st) * 28.0
                w_here = leaf_w * math.sin(st * math.pi) * (1.0 - 0.25 * st)
                px = cx + dx
                py = y_base + dy
                pts_top.append((px, py - w_here * 0.55))
                pts_bot.append((px, py + w_here * 0.55))

            poly = pts_top + list(reversed(pts_bot))
            # Rich dark-tropical emerald green with subtle sunlit variation
            shade = random.uniform(0.82, 1.15)
            cr = max(12, min(95, int((24 + t * 14) * shade)))
            cg = max(36, min(145, int((68 + t * 22) * shade)))
            cb = max(10, min(55, int((18 + t * 8) * shade)))
            draw.polygon(poly, fill=(cr, cg, cb, 255))

            # Subtle central vein highlight along each leaflet
            vein = [(0.5 * (a[0] + b[0]), 0.5 * (a[1] + b[1])) for a, b in zip(pts_top, pts_bot)]
            draw.line(vein, fill=(min(255, cr + 18), min(255, cg + 26), min(255, cb + 10), 255), width=1)

    path = os.path.join(OUT_DIR, "palm_frond_alpha.png")
    img.save(path, "PNG")
    print("Generated:", path)


def gen_palm_bark():
    W, H = 512, 1024
    img = Image.new("RGB", (W, H), (58, 48, 38))
    draw = ImageDraw.Draw(img)

    # Horizontal growth rings + weathered vertical palm fibers
    y = 0
    while y < H:
        ring_h = random.randint(20, 34)
        base_v = random.randint(-10, 10)
        c1 = (max(25, 62 + base_v), max(20, 52 + base_v), max(16, 42 + base_v))
        draw.rectangle([0, y, W, y + ring_h], fill=c1)
        # Dark recessed ring scar
        draw.rectangle([0, y, W, y + 4], fill=(32, 26, 20))
        draw.rectangle([0, y + 4, W, y + 7], fill=(82, 70, 56))
        # Fibrous vertical streaks
        for _ in range(42):
            fx = random.randint(0, W - 1)
            fv = random.randint(-14, 14)
            fc = (max(18, c1[0] + fv), max(15, c1[1] + fv), max(12, c1[2] + fv))
            draw.line([(fx, y + 4), (fx + random.randint(-2, 2), y + ring_h)], fill=fc, width=2)
        y += ring_h

    img = img.filter(ImageFilter.GaussianBlur(radius=0.6))
    path = os.path.join(OUT_DIR, "palm_bark.jpg")
    img.save(path, "JPEG", quality=88)
    print("Generated:", path)


def gen_fia_kerb_scuffed():
    W, H = 512, 512
    img = Image.new("RGB", (W, H), (165, 168, 172))
    draw = ImageDraw.Draw(img)

    # Alternating painted FIA red & white concrete rumble blocks
    block_h = H // 2
    draw.rectangle([0, 0, W, block_h], fill=(158, 22, 22))
    draw.rectangle([0, block_h, W, H], fill=(195, 198, 202))

    # Expansion joint seams & concrete wear
    for yy in (0, block_h, H - 3):
        draw.rectangle([0, yy, W, yy + 4], fill=(36, 36, 38))

    # Concrete grit noise
    px = img.load()
    for y in range(H):
        for x in range(W):
            n = random.randint(-14, 14)
            r, g, b = px[x, y]
            px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)))

    # Realistic black rubber tire scuff streaks sweeping across the kerb
    scuff = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scuff)
    for _ in range(38):
        sx = random.randint(20, W - 40)
        sy = random.randint(0, H)
        sl = random.randint(60, 220)
        sw = random.randint(6, 18)
        alpha = random.randint(28, 75)
        sd.line([(sx, sy), (sx + random.randint(-28, 28), sy + sl)], fill=(18, 18, 20, alpha), width=sw)
    scuff = scuff.filter(ImageFilter.GaussianBlur(radius=2.2))
    img = Image.alpha_composite(img.convert("RGBA"), scuff).convert("RGB")

    path = os.path.join(OUT_DIR, "fia_kerb_scuffed.jpg")
    img.save(path, "JPEG", quality=88)
    print("Generated:", path)


def gen_fia_sponsor_banner():
    W, H = 1024, 256
    img = Image.new("RGB", (W, H), (14, 17, 24))
    draw = ImageDraw.Draw(img)

    # Carbon-fiber diagonal weave background
    for y in range(0, H, 6):
        for x in range(0, W, 12):
            c = (22, 26, 34) if ((x // 12 + y // 6) % 2 == 0) else (12, 15, 22)
            draw.rectangle([x, y, x + 10, y + 4], fill=c)

    # Motorsport racing stripes (Gold + Cyan + Crimson accents)
    draw.rectangle([0, 0, W, 14], fill=(235, 168, 22))
    draw.rectangle([0, H - 14, W, H], fill=(18, 198, 238))
    # Dynamic slanted speed chevrons on left & right
    for i in range(3):
        ox = 26 + i * 38
        draw.polygon([(ox, 28), (ox + 22, 28), (ox - 12, H - 28), (ox - 34, H - 28)], fill=(215, 32, 38))
        rx = W - 26 - i * 38
        draw.polygon([(rx, 28), (rx - 22, 28), (rx + 12, H - 28), (rx + 34, H - 28)], fill=(235, 168, 22))

    # Crisp typography
    font_big = None
    font_sub = None
    for fpath in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeuib.ttf"):
        if os.path.exists(fpath):
            font_big = ImageFont.truetype(fpath, 64)
            font_sub = ImageFont.truetype(fpath, 28)
            break
    if font_big is None:
        font_big = ImageFont.load_default()
        font_sub = font_big

    title = "APEX VELOCITY · MIAMI GP"
    sub = "CHAMPIONSHIP CIRCUIT  |  SECTOR 01  |  APEX LABS MOTORSPORT"
    tb = draw.textbbox((0, 0), title, font=font_big)
    tw = tb[2] - tb[0]
    draw.text(((W - tw) // 2, 54), title, font=font_big, fill=(246, 248, 252))

    sb = draw.textbbox((0, 0), sub, font=font_sub)
    sw = sb[2] - sb[0]
    draw.text(((W - sw) // 2, 146), sub, font=font_sub, fill=(240, 186, 46))

    path = os.path.join(OUT_DIR, "fia_sponsor_banner.png")
    img.save(path, "PNG")
    print("Generated:", path)


def gen_plaza_paver():
    W, H = 512, 512
    img = Image.new("RGB", (W, H), (54, 56, 60))
    draw = ImageDraw.Draw(img)
    tile = 64
    for ty in range(0, H, tile):
        for tx in range(0, W, tile):
            v = random.randint(-7, 7)
            c = (56 + v, 58 + v, 62 + v)
            draw.rectangle([tx + 2, ty + 2, tx + tile - 2, ty + tile - 2], fill=c)
            draw.rectangle([tx, ty, tx + tile, ty + 2], fill=(32, 34, 38))
            draw.rectangle([tx, ty, tx + 2, ty + tile], fill=(32, 34, 38))
    px = img.load()
    for y in range(H):
        for x in range(W):
            n = random.randint(-6, 6)
            r, g, b = px[x, y]
            px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)))
    path = os.path.join(OUT_DIR, "plaza_paver.jpg")
    img.save(path, "JPEG", quality=86)
    print("Generated:", path)


if __name__ == "__main__":
    gen_palm_frond_alpha()
    gen_palm_bark()
    gen_fia_kerb_scuffed()
    gen_fia_sponsor_banner()
    gen_plaza_paver()
    print("=== ALL AAA PBR TEXTURES GENERATED ===")
