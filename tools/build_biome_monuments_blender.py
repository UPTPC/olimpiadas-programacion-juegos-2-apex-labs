"""
APEX VELOCITY v15.0.0 — 8 Biome-Unique Jaw-Dropping AAA Blender 5.3 Monuments
Creates iconic, sculpted, high-visual-impact 3D landmark monuments so EVERY ONE of the 27 tracks
has an unforgettable signature silhouette while staying ultra-light for 60 FPS on Android, PC, and Web!
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix, Euler

PROJ_ROOT = r"C:\Juegos\olimpiadas"
ASSETS_PRO = os.path.join(PROJ_ROOT, "assets_pro")
OUT_DIR = os.path.join(ASSETS_PRO, "blender_biomes")
os.makedirs(OUT_DIR, exist_ok=True)
random.seed(2026)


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


def make_mat(name, color=(0.5, 0.5, 0.5, 1.0), rough=0.6, metal=0.0, albedo=None, normal=None, n_str=1.1, tint=None, use_vcol=False, emit_col=None, emit_str=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    col_out = None
    if albedo:
        img = load_img(albedo, "sRGB")
        if img:
            t = nodes.new("ShaderNodeTexImage")
            t.image = img
            col_out = t.outputs["Color"]
    if tint and col_out:
        mx = nodes.new("ShaderNodeMix")
        mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"
        mx.inputs["Factor"].default_value = 1.0; mx.inputs["B"].default_value = tint
        links.new(col_out, mx.inputs["A"])
        col_out = mx.outputs["Result"]
    if use_vcol:
        vc = nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        if col_out:
            mx = nodes.new("ShaderNodeMix")
            mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"
            mx.inputs["Factor"].default_value = 1.0
            links.new(col_out, mx.inputs["A"]); links.new(vc.outputs["Color"], mx.inputs["B"])
            col_out = mx.outputs["Result"]
        else:
            col_out = vc.outputs["Color"]
    if col_out:
        links.new(col_out, bsdf.inputs["Base Color"])
    if normal:
        img = load_img(normal, "Non-Color")
        if img:
            tn = nodes.new("ShaderNodeTexImage"); tn.image = img
            nm = nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = n_str
            links.new(tn.outputs["Color"], nm.inputs["Color"])
            links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if emit_col and emit_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = emit_col
        bsdf.inputs["Emission Strength"].default_value = emit_str
    return mat


def make_obj(name, bm, mat, smooth=False):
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


def add_box(bm, uv_l, center, size, rot=(0, 0, 0), uv_tile=3.0):
    mat = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vs = set(ret["verts"])
    for f in bm.faces:
        if all(v in vs for v in f.verts):
            n = f.normal
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_l].uv = (co.x / uv_tile, co.y / uv_tile) if abs(n.z) > 0.7 else ((co.y / uv_tile, co.z / uv_tile) if abs(n.x) > 0.7 else (co.x / uv_tile, co.z / uv_tile))


def add_strut(bm, uv_l, pa, pb, th=0.24):
    d = pb - pa
    L = d.length
    if L < 1e-4:
        return
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    mat = Matrix.Translation(0.5 * (pa + pb)) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((th, th, L, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vs = set(ret["verts"])
    for f in bm.faces:
        if all(v in vs for v in f.verts):
            for lp in f.loops:
                lp[uv_l].uv = (0.5, 0.5)


def add_sculpted_arch_tube(bm, uv_l, col_l, radius_x, height_z, tube_r, segs=22, rings=10, rock_noise=0.0, seed=1):
    """Sculpts a continuous organic or faceted 3D arch spanning X = -radius_x .. +radius_x with ground skirts."""
    rng = random.Random(seed)
    ring_verts = []
    for s in range(segs + 1):
        t = s / float(segs)
        ang = math.pi * t  # 0 (right) -> pi (left)
        cx = math.cos(ang) * radius_x
        cz = math.sin(ang) * height_z - 1.5
        if s == 0 or s == segs:
            cz = -3.0  # Anchor deep into ground!
        # Tangent along arch
        tx = -math.sin(ang) * radius_x
        tz = math.cos(ang) * height_z
        tan = Vector((tx, 0.0, tz)).normalized()
        rad_dir = Vector((-tan.z, 0.0, tan.x)).normalized()
        fwd_dir = Vector((0.0, 1.0, 0.0))

        # Taper thicker at base, sleeker at crown
        r_here = tube_r * (1.35 - 0.45 * math.sin(ang))
        ring = []
        for k in range(rings):
            phi = (k / float(rings)) * math.tau
            n_val = 1.0 + (rng.uniform(-rock_noise, rock_noise) if rock_noise > 0.0 else 0.0)
            off = (rad_dir * math.cos(phi) + fwd_dir * math.sin(phi)) * (r_here * n_val)
            ring.append(bm.verts.new(Vector((cx, 0.0, cz)) + off))
        ring_verts.append((ring, t))

    for s in range(segs):
        r0, t0 = ring_verts[s]
        r1, t1 = ring_verts[s + 1]
        # Darker contact AO near ground bases
        ao0 = 0.55 + 0.45 * math.sin(t0 * math.pi)
        ao1 = 0.55 + 0.45 * math.sin(t1 * math.pi)
        for k in range(rings):
            kn = (k + 1) % rings
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            for lp, uv, ao in zip(f.loops, ((k / float(rings) * 2.0, t0 * 4.0), ((k + 1) / float(rings) * 2.0, t0 * 4.0), ((k + 1) / float(rings) * 2.0, t1 * 4.0), (k / float(rings) * 2.0, t1 * 4.0)), (ao0, ao0, ao1, ao1)):
                lp[uv_l].uv = uv
                if col_l:
                    lp[col_l] = (ao, ao, ao, 1.0)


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
    bpy.ops.export_scene.gltf(filepath=out_p, export_format="GLB", export_yup=True, export_materials="EXPORT", export_image_format="JPEG", export_jpeg_quality=78, export_attributes=True)
    print(f"[BIOME OK] {fname} ({os.path.getsize(out_p)/1048576:.2f} MB)")


# 1. CYBERPUNK NEON TORII MEGAGATE (Tokyo 1 & Cyber 2099 14)
def build_cyber_torii():
    clear_scene()
    m_ti = make_mat("Cyber_Titanium", (0.09, 0.10, 0.14, 1.0), 0.28, 0.90)
    m_cy = make_mat("Cyber_Neon_Cyan", (0.08, 0.92, 1.0, 1.0), 0.12, 0.0, emit_col=(0.06, 0.90, 1.0, 1.0), emit_str=4.2)
    m_mg = make_mat("Cyber_Neon_Magenta", (1.0, 0.12, 0.62, 1.0), 0.12, 0.0, emit_col=(1.0, 0.10, 0.58, 1.0), emit_str=4.2)
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new(); uv_c = bm_c.loops.layers.uv.new("UVMap")
    bm_m = bmesh.new(); uv_m = bm_m.loops.layers.uv.new("UVMap")

    # Twin angled cyberpunk mega-pylons (16.5m tall)
    for s in (-1.0, 1.0):
        add_strut(bm_t, uv_t, Vector((s * 14.5, 0, -2.0)), Vector((s * 12.2, 0, 16.5)), 1.6)
        add_strut(bm_t, uv_t, Vector((s * 16.2, 0, -2.0)), Vector((s * 13.8, 0, 13.0)), 0.75)
        add_strut(bm_c, uv_c, Vector((s * 13.4, -0.9, 1.0)), Vector((s * 11.4, -0.9, 15.8)), 0.24)
        add_strut(bm_m, uv_m, Vector((s * 15.2, -0.6, 0.5)), Vector((s * 13.1, -0.6, 12.5)), 0.22)
    # Curved upturned Torii upper beam (Kasagi) + lower tie beam (Nuki)
    for i in range(-8, 9):
        x0 = i * 2.0
        z_curve = 16.2 + (abs(x0) / 16.0) ** 2 * 2.4
        add_box(bm_t, uv_t, Vector((x0, 0, z_curve)), (2.2, 2.2, 1.25), rot=(0, -x0 * 0.015, 0))
        add_box(bm_c, uv_c, Vector((x0, -1.16, z_curve - 0.35)), (2.05, 0.14, 0.26), rot=(0, -x0 * 0.015, 0))
    add_box(bm_t, uv_t, Vector((0, 0, 12.6)), (28.0, 1.3, 1.1))
    add_box(bm_m, uv_m, Vector((0, -0.72, 12.6)), (26.5, 0.14, 0.36))
    # Central holographic diamond emblem
    add_box(bm_m, uv_m, Vector((0, 0, 14.5)), (2.4, 0.8, 2.4), rot=(0, math.pi * 0.25, 0))
    make_obj("Cyber_Frame", bm_t, m_ti)
    make_obj("Cyber_Cyan", bm_c, m_cy)
    make_obj("Cyber_Magenta", bm_m, m_mg)
    export_glb("biome_cyber_torii_arch.glb")


# 2. ICONIC F1 CABLE-STAYED SUSPENSION BRIDGE (Monaco 2, Oval 8, Monza 10, Fénix 18, Solar 22, Apex Finale 24)
def build_f1_suspension_bridge():
    clear_scene()
    m_st = make_mat("F1_Bridge_Steel", (0.76, 0.78, 0.82, 1.0), 0.30, 0.86)
    m_dk = make_mat("F1_Bridge_Dark", (0.12, 0.14, 0.18, 1.0), 0.36, 0.82)
    m_gd = make_mat("F1_Bridge_Gold", (1.0, 0.76, 0.14, 1.0), 0.2, 0.0, emit_col=(1.0, 0.72, 0.12, 1.0), emit_str=3.2)
    bm_s = bmesh.new(); uv_s = bm_s.loops.layers.uv.new("UVMap")
    bm_d = bmesh.new(); uv_d = bm_d.loops.layers.uv.new("UVMap")
    bm_g = bmesh.new(); uv_g = bm_g.loops.layers.uv.new("UVMap")

    # Twin 32m sculpted A-frame architectural steel pylons!
    for s in (-1.0, 1.0):
        add_strut(bm_s, uv_s, Vector((s * 14.8, -3.5, -2.0)), Vector((s * 13.5, 0, 32.0)), 1.45)
        add_strut(bm_s, uv_s, Vector((s * 14.8,  3.5, -2.0)), Vector((s * 13.5, 0, 32.0)), 1.45)
        add_strut(bm_g, uv_g, Vector((s * 14.2, -2.2, 4.0)), Vector((s * 13.5, -0.5, 31.5)), 0.22)
        # 7 fan-array tension cables sweeping forward & back from the 32m pylon apex!
        for ci in range(1, 8):
            for dir_y in (-1.0, 1.0):
                add_strut(bm_d, uv_d, Vector((s * 13.5, 0, 31.2 - ci * 1.1)), Vector((s * 13.6, dir_y * (ci * 5.2), 1.5)), 0.14)
    # Cross-beams connecting the twin 32m towers
    add_box(bm_s, uv_s, Vector((0, 0, 27.0)), (27.5, 1.8, 1.8))
    add_box(bm_d, uv_d, Vector((0, 0, 11.8)), (28.5, 2.2, 1.2))
    add_box(bm_g, uv_g, Vector((0, -1.16, 11.8)), (26.0, 0.14, 0.34))
    make_obj("F1_Steel", bm_s, m_st)
    make_obj("F1_Cables", bm_d, m_dk)
    make_obj("F1_GoldLED", bm_g, m_gd)
    export_glb("biome_f1_suspension_bridge.glb")


# 3. MONUMENT VALLEY SCULPTED SANDSTONE ROCK ARCH (Canyon 3, Sahara 6, Cañón Nocturno 11, Giza 20)
def build_canyon_rock_arch():
    clear_scene()
    m_rk = make_mat("Canyon_Sandstone", (0.76, 0.44, 0.26, 1.0), 0.90, 0.0, r"biomes\canyon_color.jpg", r"biomes\canyon_normal.jpg", 1.45, use_vcol=True)
    bm = bmesh.new(); uv_l = bm.loops.layers.uv.new("UVMap"); col_l = bm.loops.layers.color.new("Col")
    add_sculpted_arch_tube(bm, uv_l, col_l, radius_x=17.5, height_z=17.0, tube_r=4.2, segs=24, rings=10, rock_noise=0.26, seed=11)
    make_obj("Canyon_Rock_Arch", bm, m_rk, smooth=True)
    export_glb("biome_canyon_rock_arch.glb")


# 4. ALPINE GLACIAL ICE & ROCK PASS ARCH (Monte Apex 4, Glaciar 9, Salar 16, Tundra 19, Cumbre 23)
def build_alpine_glacier_arch():
    clear_scene()
    m_al = make_mat("Alpine_Glacier_Rock", (0.78, 0.86, 0.94, 1.0), 0.62, 0.12, r"biomes\alpine_color.jpg", r"biomes\alpine_normal.jpg", 1.35, use_vcol=True)
    m_ic = make_mat("Alpine_Ice_Crystal", (0.52, 0.84, 1.0, 1.0), 0.14, 0.35, emit_col=(0.18, 0.54, 0.88, 1.0), emit_str=0.45)
    bm = bmesh.new(); uv_l = bm.loops.layers.uv.new("UVMap"); col_l = bm.loops.layers.color.new("Col")
    add_sculpted_arch_tube(bm, uv_l, col_l, radius_x=16.5, height_z=15.5, tube_r=3.6, segs=20, rings=8, rock_noise=0.30, seed=22)
    # Jagged faceted glacial ice spires rising from both flanks
    bm_i = bmesh.new(); uv_i = bm_i.loops.layers.uv.new("UVMap")
    for s in (-1.0, 1.0):
        for k in range(3):
            add_strut(bm_i, uv_i, Vector((s * (15.0 + k * 2.2), (k - 1) * 2.4, -2.0)), Vector((s * (13.5 + k * 2.8), (k - 1) * 2.0, 12.0 + k * 4.5)), 1.6 - k * 0.25)
    make_obj("Alpine_Rock_Arch", bm, m_al, smooth=False)
    make_obj("Alpine_Ice_Spires", bm_i, m_ic, smooth=False)
    export_glb("biome_alpine_glacier_arch.glb")


# 5. VOLCANIC OBSIDIAN ARCH WITH GLOWING MAGMA VEINS (Volcán Inferno 5)
def build_volcano_arch():
    clear_scene()
    m_ob = make_mat("Volcano_Obsidian", (0.10, 0.09, 0.10, 1.0), 0.72, 0.18, r"mountains\rock\Rock030_2K-JPG_Color.jpg", r"mountains\rock\Rock030_2K-JPG_NormalGL.jpg", 1.5, tint=(0.24, 0.20, 0.20, 1.0), use_vcol=True)
    m_lv = make_mat("Volcano_Magma", (1.0, 0.30, 0.04, 1.0), 0.18, 0.0, emit_col=(1.0, 0.28, 0.02, 1.0), emit_str=5.5)
    bm = bmesh.new(); uv_l = bm.loops.layers.uv.new("UVMap"); col_l = bm.loops.layers.color.new("Col")
    add_sculpted_arch_tube(bm, uv_l, col_l, radius_x=17.0, height_z=16.5, tube_r=3.8, segs=22, rings=9, rock_noise=0.34, seed=55)
    bm_m = bmesh.new(); uv_m = bm_m.loops.layers.uv.new("UVMap")
    add_sculpted_arch_tube(bm_m, uv_m, None, radius_x=15.0, height_z=14.6, tube_r=0.45, segs=18, rings=6, rock_noise=0.15, seed=56)
    make_obj("Volcano_Obsidian_Arch", bm, m_ob, smooth=False)
    make_obj("Volcano_Magma_Vein", bm_m, m_lv, smooth=True)
    export_glb("biome_volcano_obsidian_gate.glb")


# 6. CARVED MAYAN STEPPED TEMPLE ARCHWAY (Selva 7, Amazonas 25, Templo Maya 26)
def build_mayan_temple_gate():
    clear_scene()
    m_st = make_mat("Mayan_Stone", (0.44, 0.46, 0.36, 1.0), 0.88, 0.0, r"street\sidewalk\Concrete034_1K-JPG_Color.jpg", r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg", 1.4, tint=(0.56, 0.58, 0.44, 1.0))
    m_gd = make_mat("Mayan_Fire_Gold", (1.0, 0.52, 0.08, 1.0), 0.2, 0.0, emit_col=(1.0, 0.48, 0.06, 1.0), emit_str=4.8)
    bm = bmesh.new(); uv_l = bm.loops.layers.uv.new("UVMap")
    bm_f = bmesh.new(); uv_f = bm_f.loops.layers.uv.new("UVMap")

    # Twin stepped Mayan pyramid towers flanking the road!
    for s in (-1.0, 1.0):
        for step in range(5):
            w = 8.4 - step * 1.15
            z = step * 2.4 - 0.5
            add_box(bm, uv_l, Vector((s * 16.0, 0, z)), (w, w, 2.5), uv_tile=3.0)
        # Blazing golden temple brazier on top of each pyramid
        add_box(bm_f, uv_f, Vector((s * 16.0, 0, 11.4)), (1.6, 1.6, 1.8))
    # Massive carved stone corbel lintel bridge spanning over the jungle track
    add_box(bm, uv_l, Vector((0, 0, 10.6)), (32.0, 4.4, 2.6), uv_tile=3.5)
    add_box(bm, uv_l, Vector((0, 0, 12.6)), (26.0, 3.2, 1.6), uv_tile=3.5)
    add_box(bm_f, uv_f, Vector((0, -2.25, 10.6)), (22.0, 0.16, 0.42))
    make_obj("Mayan_Temple_Stone", bm, m_st)
    make_obj("Mayan_Temple_Fire", bm_f, m_gd)
    export_glb("biome_mayan_temple_gate.glb")


# 7. TRADITIONAL CURVED SAKURA SHRINE TORII (Valle de Sakura 13, Bosque Rojo 15)
def build_sakura_torii():
    clear_scene()
    m_rd = make_mat("Sakura_Vermilion", (0.68, 0.10, 0.08, 1.0), 0.48, 0.05)
    m_sl = make_mat("Sakura_SlateCap", (0.12, 0.12, 0.14, 1.0), 0.62, 0.10)
    m_pk = make_mat("Sakura_Blossom", (0.98, 0.62, 0.76, 1.0), 0.70, 0.0, emit_col=(0.95, 0.55, 0.70, 1.0), emit_str=0.4)
    bm_r = bmesh.new(); uv_r = bm_r.loops.layers.uv.new("UVMap")
    bm_s = bmesh.new(); uv_s = bm_s.loops.layers.uv.new("UVMap")
    bm_p = bmesh.new(); uv_p = bm_p.loops.layers.uv.new("UVMap")

    for s in (-1.0, 1.0):
        add_box(bm_s, uv_s, Vector((s * 13.5, 0, 0.2)), (2.4, 2.4, 4.0))
        add_strut(bm_r, uv_r, Vector((s * 13.5, 0, 1.5)), Vector((s * 12.6, 0, 14.5)), 1.35)
    # Gracefully upturned traditional Torii top beam + black slate cap
    for i in range(-8, 9):
        x0 = i * 2.0
        zc = 14.2 + (abs(x0) / 16.0) ** 2 * 2.2
        add_box(bm_r, uv_r, Vector((x0, 0, zc)), (2.15, 1.6, 1.05), rot=(0, -x0 * 0.014, 0))
        add_box(bm_s, uv_s, Vector((x0, 0, zc + 0.70)), (2.25, 2.0, 0.45), rot=(0, -x0 * 0.014, 0))
    add_box(bm_r, uv_r, Vector((0, 0, 11.4)), (29.0, 1.0, 0.95))
    add_box(bm_s, uv_s, Vector((0, 0, 12.8)), (2.2, 1.2, 2.4))
    # Subtle sakura lantern accents
    for s in (-1.0, 1.0):
        add_box(bm_p, uv_p, Vector((s * 11.2, -0.8, 10.6)), (0.7, 0.7, 1.2))
    make_obj("Sakura_Torii_Red", bm_r, m_rd)
    make_obj("Sakura_Torii_Slate", bm_s, m_sl)
    make_obj("Sakura_Lanterns", bm_p, m_pk)
    export_glb("biome_sakura_shrine_gate.glb")


# 8. INDUSTRIAL HARBOR CONTAINER GANTRY CRANE (Puerto Industrial 12, Santorini 17, Isla Esmeralda 21)
def build_harbor_crane():
    clear_scene()
    m_yl = make_mat("Harbor_Crane_Yellow", (0.82, 0.56, 0.08, 1.0), 0.42, 0.65)
    m_st = make_mat("Harbor_Steel_Dark", (0.16, 0.18, 0.22, 1.0), 0.48, 0.80)
    m_ct = make_mat("Harbor_Container_Red", (0.58, 0.12, 0.10, 1.0), 0.58, 0.35)
    bm_y = bmesh.new(); uv_y = bm_y.loops.layers.uv.new("UVMap")
    bm_s = bmesh.new(); uv_s = bm_s.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new(); uv_c = bm_c.loops.layers.uv.new("UVMap")

    # Massive 24m yellow steel port gantry crane straddling the entire highway!
    for s in (-1.0, 1.0):
        add_strut(bm_y, uv_y, Vector((s * 15.2, -4.5, -2.0)), Vector((s * 13.8, -1.8, 22.0)), 1.15)
        add_strut(bm_y, uv_y, Vector((s * 15.2,  4.5, -2.0)), Vector((s * 13.8,  1.8, 22.0)), 1.15)
        add_strut(bm_s, uv_s, Vector((s * 14.8, -4.0, 4.0)), Vector((s * 14.1, 3.2, 14.0)), 0.35)
        add_strut(bm_s, uv_s, Vector((s * 14.8,  4.0, 4.0)), Vector((s * 14.1, -3.2, 14.0)), 0.35)
    # 44m cantilevered crane boom spanning across the road!
    add_box(bm_y, uv_y, Vector((0, 0, 21.5)), (44.0, 4.2, 1.8))
    add_box(bm_s, uv_s, Vector((0, 0, 23.2)), (36.0, 1.2, 1.2))
    # Suspended shipping container high above the track (13m clearance!)
    add_box(bm_c, uv_c, Vector((4.5, 0, 15.2)), (9.5, 2.8, 2.8))
    for cx in (0.5, 8.5):
        add_strut(bm_s, uv_s, Vector((cx, 0, 21.0)), Vector((cx, 0, 16.5)), 0.16)
    make_obj("Harbor_Crane_Yellow", bm_y, m_yl)
    make_obj("Harbor_Crane_Steel", bm_s, m_st)
    make_obj("Harbor_Container", bm_c, m_ct)
    export_glb("biome_harbor_crane_arch.glb")


if __name__ == "__main__":
    build_cyber_torii()
    build_f1_suspension_bridge()
    build_canyon_rock_arch()
    build_alpine_glacier_arch()
    build_volcano_arch()
    build_mayan_temple_gate()
    build_sakura_torii()
    build_harbor_crane()
    print("=== ALL 8 BIOME-UNIQUE AAA BLENDER MONUMENTS EXPORTED ===")
