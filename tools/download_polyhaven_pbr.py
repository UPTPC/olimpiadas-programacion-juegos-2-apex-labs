import os
import json
import urllib.request

OUT_DIR = r"C:\Juegos\olimpiadas\assets_pro\pbr_textures"
os.makedirs(OUT_DIR, exist_ok=True)

ASSETS = {
    "concrete": "concrete_wall_008",
    "metal": "metal_plate",
}

HEADERS = {"User-Agent": "ApexVelocityPBRFetcher/1.0"}


def fetch_json(url):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read().decode("utf-8"))


def download_file(url, dest):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=30) as r:
        data = r.read()
    with open(dest, "wb") as f:
        f.write(data)
    print(f"Downloaded {os.path.basename(dest)} ({len(data)//1024} KB)")


for prefix, asset_id in ASSETS.items():
    meta = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
    for map_key, out_suffix in [("Diffuse", "albedo"), ("nor_gl", "normal"), ("Rough", "rough")]:
        node = meta.get(map_key, {}).get("1k", {})
        fmt_node = node.get("jpg") or node.get("png")
        if not fmt_node or "url" not in fmt_node:
            print(f"WARN: Missing {map_key} 1k for {asset_id}")
            continue
        ext = "jpg" if "jpg" in node else "png"
        dest = os.path.join(OUT_DIR, f"{prefix}_{out_suffix}.{ext}")
        download_file(fmt_node["url"], dest)
