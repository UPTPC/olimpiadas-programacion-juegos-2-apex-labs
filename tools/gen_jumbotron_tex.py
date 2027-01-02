import os
from PIL import Image, ImageDraw, ImageFont

OUT = r"C:\Juegos\olimpiadas\assets_pro\blender_kit\fia_jumbotron_screen.jpg"
os.makedirs(os.path.dirname(OUT), exist_ok=True)

W, H = 1024, 512
img = Image.new("RGB", (W, H), (8, 12, 20))
draw = ImageDraw.Draw(img)

# Subtle dark scanline/LED grid background
for y in range(0, H, 6):
    draw.line([(0, y), (W, y)], fill=(12, 18, 30), width=1)

# Top FIA Crimson & Gold Broadcast Header Bar
draw.rectangle([0, 0, W, 86], fill=(185, 16, 22))
draw.rectangle([0, 86, W, 94], fill=(245, 192, 32))

try:
    f_big = ImageFont.truetype("arialbd.ttf", 44)
    f_med = ImageFont.truetype("arialbd.ttf", 30)
    f_sm = ImageFont.truetype("arial.ttf", 24)
except Exception:
    f_big = ImageFont.load_default()
    f_med = ImageFont.load_default()
    f_sm = ImageFont.load_default()

draw.text((32, 18), "APEX VELOCITY GRAND PRIX", fill=(255, 255, 255), font=f_big)
draw.text((710, 26), "LIVE TIMING  ●", fill=(255, 230, 120), font=f_med)

# Left Panel: Live Leaderboard P1..P6
draw.rectangle([28, 114, 560, 484], fill=(14, 20, 34), outline=(45, 195, 240), width=3)
draw.rectangle([28, 114, 560, 158], fill=(24, 36, 58))
draw.text((46, 122), "POS   PILOTO               INTERVALO", fill=(110, 225, 255), font=f_sm)

rows = [
    ("1", "APEX-01", "LEADER", (245, 192, 32)),
    ("2", "VALKYRIE-GT", "+0.342s", (235, 240, 248)),
    ("3", "STRADALE-RS", "+0.891s", (235, 240, 248)),
    ("4", "LEMANS-PRO", "+1.415s", (200, 212, 228)),
    ("5", "MIAMI-X", "+2.108s", (200, 212, 228)),
    ("6", "TOKYO-DRIFT", "+3.024s", (180, 194, 212)),
]
for idx, (pos, drv, gap, col) in enumerate(rows):
    ry = 172 + idx * 50
    bg = (20, 30, 48) if idx % 2 == 0 else (15, 22, 38)
    draw.rectangle([38, ry - 4, 550, ry + 38], fill=bg)
    draw.rectangle([38, ry - 4, 46, ry + 38], fill=(220, 24, 32) if idx == 0 else (38, 170, 220))
    draw.text((62, ry + 2), pos, fill=col, font=f_med)
    draw.text((130, ry + 2), drv, fill=(245, 248, 255), font=f_med)
    draw.text((410, ry + 4), gap, fill=(100, 245, 170) if idx == 0 else (210, 225, 240), font=f_sm)

# Right Panel: Telemetry + Fastest Lap + Track Status
draw.rectangle([588, 114, 996, 286], fill=(14, 20, 34), outline=(245, 192, 32), width=3)
draw.text((612, 130), "VUELTA RÁPIDA", fill=(245, 192, 32), font=f_sm)
draw.text((612, 168), "01:18.420", fill=(255, 255, 255), font=f_big)
draw.text((612, 232), "VELOCIDAD PUNTA: 342 KM/H", fill=(110, 230, 255), font=f_sm)

draw.rectangle([588, 306, 996, 484], fill=(14, 20, 34), outline=(45, 220, 130), width=3)
draw.text((612, 322), "ESTADO DE PISTA", fill=(120, 245, 165), font=f_sm)
draw.rectangle([612, 362, 972, 418], fill=(18, 165, 76))
draw.text((654, 374), "BANDERA VERDE · DRY", fill=(255, 255, 255), font=f_med)
draw.text((612, 434), "APEX LABS TELEMETRY v24", fill=(160, 180, 205), font=f_sm)

img.save(OUT, "JPEG", quality=90)
print(f"SAVED {OUT} ({os.path.getsize(OUT)//1024} KB)")
