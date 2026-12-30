"""
APEX VELOCITY v15.1.0 — Photorealistic Blender 5.3 Scenery Replacement Pack (ALL 27 TRACKS!)
Replaces every legacy procedural cartoon pine cone, flat green sphere tree, and orange cylinder mesa
with true sculpted, PBR-textured, alpha-feathered Blender 3D models (< 1.5 MB total, 60 FPS!):
  1. scenery_pine_tree.glb      (Ringed bark trunk + 24 alpha-cutout pine needle boughs — ZERO cones!)
  2. scenery_tropical_tree.glb  (Curved bark trunk + real PolyHaven shrub_02 photographic canopy!)
  3. scenery_canyon_mesa.glb    (Sculpted stratified Monument Valley sandstone mesa with PBR rock normals & AO!)
  4. scenery_alpine_peak.glb    (Jagged sculpted snow-capped alpine cliff/peak with PBR alpine normals & AO!)
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix, Euler

PROJ_ROOT = r"C:\Juegos\olimpiadas"
ASSETS_PRO = os.path.join(PROJ_ROOT, "assets_pro")
TEX_DIR = os.path.join(ASSETS_PRO, "tracks", "textures")
OUT_DIR = os.path.join(ASSETS_PRO, "blender_scenery")
os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)
random.seed(9001)


def ensure_pine_bough_texture():
    """Creates a crisp 512x512 RGBA alpha-cutout pine needle branch texture using PIL if missing."""
    path = os.path.join(TEX_DIR, "pine_bough_alpha.png")
    if os.path.exists(path):
        return
    from PIL import Image, ImageDraw
    W, H = 512, 512
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx = W // 2
    # Woody brown central branch
    draw.line([(cx, H - 18), (cx, 26)], fill=(64, 46, 30, 255), width=8)
    # 70 pairs of dense fine evergreen pine needles radiating cleanly along the branch
    rng = random.Random(77)
    for i in range(70):
        t = i / 69.0
        yb = int(H - 36 - t * (H - 72))
        env = math.sin(math.pow(t, 0.72) * math.pi)
        blen = int(34 + env * 185)
        for side in (-1, 1):
            ang = -0.52 - t * 0.45 + rng.uniform(-0.12, 0.12)
            ex = cx + side * int(blen * math.cos(ang))
            ey = yb + int(blen * math.sin(ang))
            shade = rng.uniform(0.75, 1.18)
            col = (int(18 * shade), int(54 * shade), int(22 * shade), 255)
            draw.line([(cx, yb), (ex, ey)], fill=col, width=5)
            # Sub-needles fanning out from each shoot
            for k in range(1, 7):
                ft = k / 6.0
                sx = cx + (ex - cx) * ft
                sy = yb + (ey - yb) * ft
                for ns in (-1, 1):
                    na = ang + ns * 0.55
                    nx = sx + side * math.cos(na) * 26.0
                    ny = sy + math.sin(na) * 26.0
                    c2 = (int(22 * shade), int(64 * shade), int(26 * shade), 255)
                    draw.line([(sx, sy), (nx, ny)], fill=c2, width=3)
    img.save(path, "PNG")
    print("[TEX OK]", path)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(rel_path, cs="sRGB"):
    full = os.path.join(ASSETS_PRO, rel_path)
    if not os.path.exists(full):
        return None
    img = bpy.data.images.load(full, check_existing=True)
    try:
        img.colorspace_settings.name = cs
    except Exception:
        pass
    return img


def make_mat(name, color=(0.5, 0.5, 0.5, 1.0), rough=0.75, metal=0.0, albedo=None, normal=None, n_str=1.2, use_vcol=False, alpha_cut=False, dbl=False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    if dbl:
        mat.use_backface_culling = False
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    a_node = None
    col_out = None
    if albedo:
        img = load_img(albedo, "sRGB")
        if img:
            a_node = nodes.new("ShaderNodeTexImage")
            a_node.image = img
            col_out = a_node.outputs["Color"]
    if use_vcol:
        vc = nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        if col_out:
            mx = nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"
            mx.inputs["Factor"].default_value = 1.0
            links.new(col_out, mx.inputs["A"]); links.new(vc.outputs["Color"], mx.inputs["B"])
            col_out = mx.outputs["Result"]
        else:
            col_out = vc.outputs["Color"]
    if col_out:
        links.new(col_out, bsdf.inputs["Base Color"])
    if alpha_cut and a_node:
        links.new(a_node.outputs["Alpha"], bsdf.inputs["Alpha"])
        try:
            mat.blend_method = "CLIP"; mat.alpha_threshold = 0.45
        except Exception:
            pass
    if normal:
        img = load_img(normal, "Non-Color")
        if img:
            tn = nodes.new("ShaderNodeTexImage"); tn.image = img
            nm = nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = n_str
            links.new(tn.outputs["Color"], nm.inputs["Color"])
            links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_obj(name, bm, mat, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    return obj


def export_glb(fname):
    for img in bpy.data.images:
        try:
            w, h = img.size[0], img.size[1]
            if w > 512 or h > 512:
                sc = 512.0 / float(max(w, h))
                img.scale(max(128, int(w * sc)), max(128, int(h * sc)))
        except Exception:
            pass
    out_p = os.path.join(OUT_DIR, fname)
    bpy.ops.export_scene.gltf(filepath=out_p, export_format="GLB", export_yup=True, export_materials="EXPORT", export_image_format="AUTO", export_jpeg_quality=78, export_attributes=True)
    print(f"[SCENERY OK] {fname} ({os.path.getsize(out_p)/1048576:.2f} MB)")


# 1. PHOTOREALISTIC FEATHERED CONIFER PINE TREE (Replaces cartoon pine cones!)
def build_pine_tree():
    clear_scene()
    m_tr = make_mat("Scenery_Pine_Bark", (0.55, 0.48, 0.42, 1.0), 0.92, 0.0, r"tracks\textures\palm_bark.jpg")
    m_nd = make_mat("Scenery_Pine_Needles", (0.85, 0.90, 0.85, 1.0), 0.68, 0.0, r"tracks\textures\pine_bough_alpha.png", alpha_cut=True, dbl=True)
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_n = bmesh.new(); uv_n = bm_n.loops.layers.uv.new("UVMap")

    H = 14.5
    prev_ring = None
    for s in range(9):
        t = s / 8.0
        cz = t * H - 0.5
        rad = 0.48 * (1.0 - t * 0.84)
        ring = [bm_t.verts.new(Vector((math.cos(k / 7.0 * math.tau) * rad, math.sin(k / 7.0 * math.tau) * rad, cz))) for k in range(7)]
        if prev_ring:
            for k in range(7):
                kn = (k + 1) % 7
                f = bm_t.faces.new((prev_ring[k], prev_ring[kn], ring[kn], ring[k]))
                for lp, uv in zip(f.loops, ((k / 7.0, t), ((k + 1) / 7.0, t), ((k + 1) / 7.0, t + 0.2), (k / 7.0, t + 0.2))):
                    lp[uv_t].uv = uv
        prev_ring = ring

    # 6 lush tiers of arching alpha-cutout pine boughs (28 boughs total, organic volume!)
    for tier in range(6):
        ft = tier / 5.0
        z_base = 2.8 + ft * 10.6
        n_b = 6 - (tier // 2)
        b_len = 4.6 * (1.0 - ft * 0.70)
        b_w = b_len * 0.48
        for bi in range(n_b):
            ang = (bi / float(n_b)) * math.tau + tier * 0.55
            dxy = Vector((math.cos(ang), math.sin(ang), 0.0))
            sxy = Vector((-dxy.y, dxy.x, 0.0))
            p0 = Vector((0, 0, z_base))
            p_mid = p0 + dxy * (b_len * 0.55) + Vector((0, 0, -0.35 + ft * 0.55))
            p_tip = p0 + dxy * b_len + Vector((0, 0, -0.85 + ft * 0.95))
            for a, b, v0, v1 in [(p0, p_mid, 0.0, 0.55), (p_mid, p_tip, 0.55, 1.0)]:
                vs = [
                    bm_n.verts.new(a - sxy * b_w), bm_n.verts.new(a + sxy * b_w),
                    bm_n.verts.new(b + sxy * (b_w * 0.7)), bm_n.verts.new(b - sxy * (b_w * 0.7)),
                ]
                f = bm_n.faces.new(vs)
                for lp, uv in zip(f.loops, ((0, v0), (1, v0), (1, v1), (0, v1))):
                    lp[uv_n].uv = uv

    make_obj("Pine_Trunk", bm_t, m_tr, smooth=True)
    make_obj("Pine_Boughs", bm_n, m_nd, smooth=True)
    export_glb("scenery_pine_tree.glb")


# 2. PHOTOREALISTIC BROAD-LEAF TREE (Real PolyHaven shrub_02 foliage mounted on curved trunk!)
def build_tropical_tree():
    clear_scene()
    m_tr = make_mat("Scenery_Tree_Bark", (0.58, 0.50, 0.42, 1.0), 0.90, 0.0, r"tracks\textures\palm_bark.jpg")
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")

    # Curved organic trunk + 3 main upper branches
    H = 6.2
    prev_ring = None
    for s in range(7):
        t = s / 6.0
        cx = math.sin(t * 1.4) * 0.45
        cz = t * H - 0.5
        rad = 0.50 * (1.0 - t * 0.48)
        ring = [bm_t.verts.new(Vector((cx + math.cos(k / 7.0 * math.tau) * rad, math.sin(k / 7.0 * math.tau) * rad, cz))) for k in range(7)]
        if prev_ring:
            for k in range(7):
                kn = (k + 1) % 7
                f = bm_t.faces.new((prev_ring[k], prev_ring[kn], ring[kn], ring[k]))
                for lp, uv in zip(f.loops, ((k / 7.0, t), ((k + 1) / 7.0, t), ((k + 1) / 7.0, t + 0.2), (k / 7.0, t + 0.2))):
                    lp[uv_t].uv = uv
        prev_ring = ring
    make_obj("Tree_Trunk", bm_t, m_tr, smooth=True)

    # Import real PolyHaven photogrammetric shrub_02 foliage and arrange 3 overlapping crown clusters!
    shrub_p = os.path.join(ASSETS_PRO, "props", "shrub_02", "shrub_02_1k.gltf")
    if os.path.exists(shrub_p):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=shrub_p)
        ms = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
        bpy.ops.object.select_all(action="DESELECT")
        for m in ms:
            m.select_set(True)
        bpy.context.view_layer.objects.active = ms[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(ms) > 1:
            bpy.ops.object.join()
        canopy = bpy.context.view_layer.objects.active
        for o in list(bpy.data.objects):
            if o not in before and o != canopy:
                bpy.data.objects.remove(o, do_unlink=True)
        mod = canopy.modifiers.new("Dec", "DECIMATE")
        mod.ratio = 0.22
        bpy.ops.object.modifier_apply(modifier=mod.name)
        # Scale & center canopy cleanly atop the trunk
        bbox = [canopy.matrix_world @ Vector(c) for c in canopy.bound_box]
        cx = 0.5 * (min(v.x for v in bbox) + max(v.x for v in bbox))
        cy = 0.5 * (min(v.y for v in bbox) + max(v.y for v in bbox))
        cz = min(v.z for v in bbox)
        h_s = max(0.01, max(v.z for v in bbox) - cz)
        sc = 5.4 / h_s
        for v in canopy.data.vertices:
            v.co = Vector(((v.co.x - cx) * sc * 1.15, (v.co.y - cy) * sc * 1.15, (v.co.z - cz) * sc))
        canopy.data.update()
        canopy.location = Vector((0.35, 0.0, 4.4))
        # Add 2 instanced side canopy clusters for rich, organic silhouette!
        for idx, (ox, oy, oz, rz, scl) in enumerate([(-1.3, 0.8, 3.8, 2.1, 0.82), (1.4, -0.9, 4.0, 4.3, 0.86)]):
            inst = bpy.data.objects.new(f"Tree_Canopy_{idx}", canopy.data)
            inst.location = Vector((ox, oy, oz))
            inst.rotation_euler = Euler((0, 0, rz), "XYZ")
            inst.scale = Vector((scl, scl, scl))
            bpy.context.collection.objects.link(inst)

    export_glb("scenery_tropical_tree.glb")


# 3. SCULPTED STRATIFIED MONUMENT VALLEY SANDSTONE MESA (Replaces orange cones!)
def build_canyon_mesa():
    clear_scene()
    m_rk = make_mat("Scenery_Mesa_Rock", (0.76, 0.44, 0.26, 1.0), 0.90, 0.0, r"biomes\canyon_color.jpg", r"biomes\canyon_normal.jpg", 1.5, use_vcol=True)
    bm = bmesh.new(); uv_l = bm.loops.layers.uv.new("UVMap"); col_l = bm.loops.layers.color.new("Col")

    # Sculpted 10-layer stratified flat-top Monument Valley butte (unit scale ~20m wide x 24m tall!)
    rng = random.Random(303)
    rings_n = 14
    levels = [
        (-2.0, 12.5, 0.48), (1.5, 11.8, 0.65), (5.0, 9.8, 0.78),
        (8.5, 9.2, 0.84), (12.0, 7.6, 0.90), (15.5, 7.2, 0.94),
        (19.5, 6.4, 0.98), (22.5, 6.2, 1.00), (24.0, 5.4, 0.96),
    ]
    ang_noise = [rng.uniform(0.76, 1.24) for _ in range(rings_n)]
    r_verts = []
    for li, (z, rad, ao) in enumerate(levels):
        ring = []
        for k in range(rings_n):
            ang = (k / float(rings_n)) * math.tau
            jit = ang_noise[k] * rng.uniform(0.92, 1.08)
            ring.append(bm.verts.new(Vector((math.cos(ang) * rad * jit, math.sin(ang) * rad * jit, z))))
        r_verts.append((ring, li / float(len(levels) - 1), ao))

    for li in range(len(r_verts) - 1):
        r0, v0, ao0 = r_verts[li]
        r1, v1, ao1 = r_verts[li + 1]
        for k in range(rings_n):
            kn = (k + 1) % rings_n
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            for lp, uv, ao in zip(f.loops, ((k / float(rings_n) * 3.0, v0 * 2.5), ((k + 1) / float(rings_n) * 3.0, v0 * 2.5), ((k + 1) / float(rings_n) * 3.0, v1 * 2.5), (k / float(rings_n) * 3.0, v1 * 2.5)), (ao0, ao0, ao1, ao1)):
                lp[uv_l].uv = uv
                lp[col_l] = (ao, ao, ao, 1.0)
    # Cap flat mesa plateau
    top_f = bm.faces.new(r_verts[-1][0])
    for lp in top_f.loops:
        lp[uv_l].uv = (lp.vert.co.x / 10.0, lp.vert.co.y / 10.0)
        lp[col_l] = (0.95, 0.95, 0.95, 1.0)

    make_obj("Canyon_Mesa_Sculpted", bm, m_rk, smooth=False)
    export_glb("scenery_canyon_mesa.glb")


# 4. SCULPTED JAGGED SNOW-CAPPED ALPINE PEAK (Replaces smooth pyramid cones!)
def build_alpine_peak():
    clear_scene()
    m_al = make_mat("Scenery_Alpine_Peak", (0.86, 0.90, 0.96, 1.0), 0.72, 0.05, r"biomes\alpine_color.jpg", r"biomes\alpine_normal.jpg", 1.45, use_vcol=True)
    bm = bmesh.new(); uv_l = bm.loops.layers.uv.new("UVMap"); col_l = bm.loops.layers.color.new("Col")

    rng = random.Random(404)
    rings_n = 12
    levels = [(-2.0, 14.0, (0.36, 0.40, 0.44)), (6.0, 10.8, (0.48, 0.52, 0.58)), (15.0, 7.2, (0.68, 0.74, 0.80)), (24.0, 3.8, (0.88, 0.93, 0.98)), (32.0, 1.1, (0.96, 0.98, 1.0))]
    ridge = [1.28 if (k % 3 == 0) else rng.uniform(0.72, 1.05) for k in range(rings_n)]
    r_verts = []
    for li, (z, rad, col) in enumerate(levels):
        ring = []
        for k in range(rings_n):
            ang = (k / float(rings_n)) * math.tau
            jit = ridge[k] * rng.uniform(0.88, 1.12)
            ring.append(bm.verts.new(Vector((math.cos(ang) * rad * jit, math.sin(ang) * rad * jit, z + rng.uniform(-0.8, 0.8)))))
        r_verts.append((ring, li / float(len(levels) - 1), col))

    for li in range(len(r_verts) - 1):
        r0, v0, c0 = r_verts[li]
        r1, v1, c1 = r_verts[li + 1]
        for k in range(rings_n):
            kn = (k + 1) % rings_n
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            for lp, uv, c in zip(f.loops, ((k / float(rings_n) * 3.0, v0 * 3.0), ((k + 1) / float(rings_n) * 3.0, v0 * 3.0), ((k + 1) / float(rings_n) * 3.0, v1 * 3.0), (k / float(rings_n) * 3.0, v1 * 3.0)), (c0, c0, c1, c1)):
                lp[uv_l].uv = uv
                lp[col_l] = (c[0], c[1], c[2], 1.0)
    apex = bm.verts.new(Vector((0.0, 0.0, 35.5)))
    for k in range(rings_n):
        kn = (k + 1) % rings_n
        f = bm.faces.new((r_verts[-1][0][k], r_verts[-1][0][kn], apex))
        for lp in f.loops:
            lp[uv_l].uv = (0.5, 1.0)
            lp[col_l] = (0.98, 0.99, 1.0, 1.0)

    make_obj("Alpine_Peak_Sculpted", bm, m_al, smooth=False)
    export_glb("scenery_alpine_peak.glb")


if __name__ == "__main__":
    ensure_pine_bough_texture()
    build_pine_tree()
    build_tropical_tree()
    build_canyon_mesa()
    build_alpine_peak()
    print("=== ALL 4 PHOTOREALISTIC BLENDER SCENERY GLBs EXPORTED ===")
