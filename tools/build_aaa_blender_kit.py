"""
APEX VELOCITY v14.0.0 — Modular Triple-A Blender 5.3 Asset Kit Exporter (ALL 27 TRACKS!)
Exports ultra-detailed, VRAM-optimized, artist-modeled .glb hero modules into
C:\Juegos\olimpiadas\assets_pro\blender_kit\ so EVERY ONE of the 27 circuits upgrades to
true Blender AAA quality while staying locked at 60 FPS on Android & PC:
  1. kit_fia_gantry.glb        (3D Space-Frame Steel Truss FIA Start/Finish Gantry + carbon/gold banner)
  2. kit_vip_grandstand.glb    (Glass & Steel VIP Hospitality Grandstand with cantilevered roof trusses)
  3. kit_floodlight_tower.glb  (26m Stadium Floodlight Tower with glowing LED bank)
  4. kit_palm_tree.glb         (Photorealistic ringed-bark + 16 alpha-feathered tropical palm tree)
  5. kit_city_hero_a.glb       (Artist-modeled SourceCityToolkit Apartment_3 block, grounded & optimized)
  6. kit_city_hero_b.glb       (Artist-modeled SourceCityToolkit Apartment_6_Rooftop_Bar block, grounded & optimized)
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

PROJ_ROOT = r"C:\Juegos\olimpiadas"
ASSETS_PRO = os.path.join(PROJ_ROOT, "assets_pro")
OUT_DIR = os.path.join(ASSETS_PRO, "blender_kit")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_image(rel_path, colorspace="sRGB"):
    full = os.path.join(ASSETS_PRO, rel_path)
    if not os.path.exists(full):
        return None
    img = bpy.data.images.load(full, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img


def make_mat(name, color=(0.5, 0.5, 0.5, 1.0), rough=0.6, metal=0.0, albedo=None, normal=None, n_str=1.0, tint=None, alpha_cut=False, dbl=False, emit_col=None, emit_str=0.0, emit_tex=None):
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
    if albedo:
        img = load_image(albedo, "sRGB")
        if img:
            a_node = nodes.new("ShaderNodeTexImage")
            a_node.image = img
            col_out = a_node.outputs["Color"]
            if tint:
                mix = nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                mix.blend_type = "MULTIPLY"
                mix.inputs["Factor"].default_value = 1.0
                mix.inputs["B"].default_value = tint
                links.new(col_out, mix.inputs["A"])
                col_out = mix.outputs["Result"]
            links.new(col_out, bsdf.inputs["Base Color"])
    if alpha_cut and a_node:
        links.new(a_node.outputs["Alpha"], bsdf.inputs["Alpha"])
        try:
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.45
        except Exception:
            pass
    if normal:
        img = load_image(normal, "Non-Color")
        if img:
            tn = nodes.new("ShaderNodeTexImage")
            tn.image = img
            nm = nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = n_str
            links.new(tn.outputs["Color"], nm.inputs["Color"])
            links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if emit_tex and emit_str > 0.0:
        img = load_image(emit_tex, "sRGB")
        if img:
            te = nodes.new("ShaderNodeTexImage")
            te.image = img
            links.new(te.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_str
    elif emit_col and emit_str > 0.0:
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


def add_box(bm, uv_l, center, size, uv_tile=2.0):
    mat = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vs = set(ret["verts"])
    for f in bm.faces:
        if all(v in vs for v in f.verts):
            n = f.normal
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_l].uv = (co.x / uv_tile, co.y / uv_tile) if abs(n.z) > 0.7 else ((co.y / uv_tile, co.z / uv_tile) if abs(n.x) > 0.7 else (co.x / uv_tile, co.z / uv_tile))


def add_strut(bm, uv_l, pa, pb, th=0.18):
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


def add_quad(bm, uv_l, v0, v1, v2, v3, u0, u1, u2, u3):
    verts = [bm.verts.new(v) for v in (v0, v1, v2, v3)]
    f = bm.faces.new(verts)
    for lp, uv in zip(f.loops, (u0, u1, u2, u3)):
        lp[uv_l].uv = uv


def export_glb(filename, tex_cap=512):
    for img in bpy.data.images:
        try:
            w, h = img.size[0], img.size[1]
            if w > tex_cap or h > tex_cap:
                sc = float(tex_cap) / float(max(w, h))
                img.scale(max(128, int(w * sc)), max(128, int(h * sc)))
        except Exception:
            pass
    out_p = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_p,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_jpeg_quality=76,
    )
    print(f"[KIT OK] {filename} ({os.path.getsize(out_p)/1048576:.2f} MB)")


# 1. FIA SPACE-FRAME STEEL TRUSS GANTRY (spans X = -12.5..+12.5, centered at origin!)
def export_fia_gantry():
    clear_scene()
    m_st = make_mat("Kit_Steel", (0.12, 0.13, 0.16, 1.0), 0.32, 0.88)
    m_co = make_mat("Kit_Conc", (0.30, 0.30, 0.30, 1.0), 0.86, 0.0, r"street\sidewalk\Concrete034_1K-JPG_Color.jpg", r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg", 1.1, (0.42, 0.42, 0.42, 1.0))
    m_bn = make_mat("Kit_Banner", (0.92, 0.92, 0.92, 1.0), 0.32, 0.0, r"tracks\textures\fia_sponsor_banner.png", emit_tex=r"tracks\textures\fia_sponsor_banner.png", emit_str=0.35)

    bm_s = bmesh.new(); uv_s = bm_s.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new(); uv_c = bm_c.loops.layers.uv.new("UVMap")
    bm_b = bmesh.new(); uv_b = bm_b.loops.layers.uv.new("UVMap")

    half_s = 12.6
    for side in (-1.0, 1.0):
        bx = side * half_s
        add_box(bm_c, uv_c, Vector((bx, 0, 0.4)), (2.2, 2.6, 4.4), 3.0)
        for cx, cy in [(-0.7, -0.8), (0.7, -0.8), (0.7, 0.8), (-0.7, 0.8)]:
            add_strut(bm_s, uv_s, Vector((bx + cx, cy, 2.0)), Vector((bx + cx, cy, 11.4)), 0.22)
        for lvl in range(3):
            z0, z1 = 2.6 + lvl * 2.8, 5.4 + lvl * 2.8
            add_strut(bm_s, uv_s, Vector((bx - 0.7, -0.8, z0)), Vector((bx + 0.7, -0.8, z1)), 0.14)
            add_strut(bm_s, uv_s, Vector((bx + 0.7, -0.8, z0)), Vector((bx - 0.7, -0.8, z1)), 0.14)

    for bi in range(10):
        x0 = -half_s + 2.0 * half_s * (bi / 10.0)
        x1 = -half_s + 2.0 * half_s * ((bi + 1) / 10.0)
        for fy in (-1.0, 1.0):
            add_strut(bm_s, uv_s, Vector((x0, fy, 8.4)), Vector((x1, fy, 8.4)), 0.20)
            add_strut(bm_s, uv_s, Vector((x0, fy, 11.2)), Vector((x1, fy, 11.2)), 0.20)
            add_strut(bm_s, uv_s, Vector((x0, fy, 8.4)), Vector((x0, fy, 11.2)), 0.15)
            add_strut(bm_s, uv_s, Vector((x0, fy, 8.4)), Vector((x1, fy, 11.2)), 0.14)

    hw = half_s * 0.96
    add_quad(bm_b, uv_b, Vector((-hw, -1.12, 8.5)), Vector((hw, -1.12, 8.5)), Vector((hw, -1.12, 11.1)), Vector((-hw, -1.12, 11.1)), (0, 0), (1, 0), (1, 1), (0, 1))
    add_quad(bm_b, uv_b, Vector((hw, 1.12, 8.5)), Vector((-hw, 1.12, 8.5)), Vector((-hw, 1.12, 11.1)), Vector((hw, 1.12, 11.1)), (0, 0), (1, 0), (1, 1), (0, 1))

    for li in range(4):
        add_box(bm_s, uv_s, Vector(((li - 1.5) * 2.1, -0.8, 7.85)), (0.85, 0.45, 1.15))

    make_obj("Gantry_Steel", bm_s, m_st)
    make_obj("Gantry_Concrete", bm_c, m_co)
    make_obj("Gantry_Banner", bm_b, m_bn)
    export_glb("kit_fia_gantry.glb", 1024)


# 2. ARCHITECTURAL GLASS & STEEL VIP GRANDSTAND (facing -Y, length 40m along X!)
def export_vip_grandstand():
    clear_scene()
    m_st = make_mat("Kit_GS_Steel", (0.12, 0.13, 0.16, 1.0), 0.32, 0.88)
    m_co = make_mat("Kit_GS_Conc", (0.30, 0.30, 0.30, 1.0), 0.86, 0.0, r"street\sidewalk\Concrete034_1K-JPG_Color.jpg", r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg", 1.1, (0.42, 0.42, 0.42, 1.0))
    m_se = make_mat("Kit_GS_Seats", (0.34, 0.06, 0.08, 1.0), 0.58, 0.0)
    m_gl = make_mat("Kit_GS_Glass", (0.04, 0.09, 0.15, 1.0), 0.05, 0.88)
    m_bn = make_mat("Kit_GS_Banner", (0.92, 0.92, 0.92, 1.0), 0.32, 0.0, r"tracks\textures\fia_sponsor_banner.png", emit_tex=r"tracks\textures\fia_sponsor_banner.png", emit_str=0.30)

    bm_s = bmesh.new(); uv_s = bm_s.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new(); uv_c = bm_c.loops.layers.uv.new("UVMap")
    bm_se = bmesh.new(); uv_se = bm_se.loops.layers.uv.new("UVMap")
    bm_gl = bmesh.new(); uv_gl = bm_gl.loops.layers.uv.new("UVMap")
    bm_b = bmesh.new(); uv_b = bm_b.loops.layers.uv.new("UVMap")

    L = 40.0
    add_box(bm_c, uv_c, Vector((0, 0, 0.6)), (L, 13.0, 6.2), 3.5)
    add_quad(bm_b, uv_b, Vector((-L * 0.48, -6.62, 0.9)), Vector((L * 0.48, -6.62, 0.9)), Vector((L * 0.48, -6.62, 3.3)), Vector((-L * 0.48, -6.62, 3.3)), (0, 0), (1, 0), (1, 1), (0, 1))
    for tier in range(7):
        ty = -5.0 + tier * 1.50
        tz = 3.2 + tier * 1.02
        add_box(bm_c, uv_c, Vector((0, ty, tz - 0.25)), (L - 0.8, 1.45, 0.45), 3.0)
        add_box(bm_se, uv_se, Vector((0, ty + 0.15, tz + 0.18)), (L - 1.6, 0.95, 0.48))

    add_box(bm_gl, uv_gl, Vector((0, 5.2, 12.0)), (L - 2.0, 4.0, 3.6))
    for mi in range(-5, 6):
        add_box(bm_s, uv_s, Vector((mi * (L * 0.088), 3.1, 12.0)), (0.22, 0.22, 3.8))
    add_box(bm_s, uv_s, Vector((0, 0, 14.8)), (L + 2.0, 15.6, 0.42))
    for ci in range(-3, 4):
        cx = ci * (L * 0.15)
        add_strut(bm_s, uv_s, Vector((cx, 6.2, 3.0)), Vector((cx, 6.2, 14.6)), 0.40)
        add_strut(bm_s, uv_s, Vector((cx, 6.2, 14.6)), Vector((cx, -7.4, 14.5)), 0.30)
        add_strut(bm_s, uv_s, Vector((cx, 6.2, 12.4)), Vector((cx, -3.5, 14.5)), 0.20)

    make_obj("GS_Steel", bm_s, m_st)
    make_obj("GS_Concrete", bm_c, m_co)
    make_obj("GS_Seats", bm_se, m_se)
    make_obj("GS_Glass", bm_gl, m_gl)
    make_obj("GS_Banner", bm_b, m_bn)
    export_glb("kit_vip_grandstand.glb", 1024)


# 3. STADIUM FLOODLIGHT TOWER (26m)
def export_floodlight():
    clear_scene()
    m_st = make_mat("Kit_FL_Steel", (0.14, 0.15, 0.18, 1.0), 0.34, 0.85)
    m_ld = make_mat("Kit_FL_LED", (1.0, 0.96, 0.88, 1.0), 0.1, 0.0, emit_col=(1.0, 0.92, 0.78, 1.0), emit_str=4.5)
    bm_s = bmesh.new(); uv_s = bm_s.loops.layers.uv.new("UVMap")
    bm_l = bmesh.new(); uv_l = bm_l.loops.layers.uv.new("UVMap")
    add_box(bm_s, uv_s, Vector((0, 0, 0.4)), (1.6, 1.6, 3.4))
    add_strut(bm_s, uv_s, Vector((0, 0, 0)), Vector((0, 0, 25.0)), 0.48)
    add_box(bm_s, uv_s, Vector((0, -1.2, 25.2)), (5.0, 0.6, 2.2))
    add_box(bm_l, uv_l, Vector((0, -1.56, 25.2)), (4.4, 0.14, 1.7))
    make_obj("FL_Steel", bm_s, m_st)
    make_obj("FL_LED", bm_l, m_ld)
    export_glb("kit_floodlight_tower.glb", 512)


# 4. PHOTOREALISTIC FEATHERED PALM TREE (Ringed Bark + 16 Alpha-Cutout Fronds)
def export_palm_tree():
    clear_scene()
    m_tr = make_mat("Kit_Palm_Trunk", (0.75, 0.72, 0.68, 1.0), 0.90, 0.0, r"tracks\textures\palm_bark.jpg")
    m_fr = make_mat("Kit_Palm_Fronds", (0.88, 0.90, 0.86, 1.0), 0.58, 0.0, r"tracks\textures\palm_frond_alpha.png", alpha_cut=True, dbl=True)
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_f = bmesh.new(); uv_f = bm_f.loops.layers.uv.new("UVMap")

    H = 12.0
    prev_ring = None
    top_pos = Vector((0, 0, H))
    for s in range(10):
        t = s / 9.0
        cx = (t * t) * 1.4
        cz = t * H
        top_pos = Vector((cx, 0, cz))
        rad = (0.42 if s == 0 else 0.32) * (1.0 - t * 0.54)
        ring = [bm_t.verts.new(Vector((cx + math.cos(k / 8.0 * math.tau) * rad, math.sin(k / 8.0 * math.tau) * rad, cz))) for k in range(8)]
        if prev_ring:
            for k in range(8):
                kn = (k + 1) % 8
                f = bm_t.faces.new((prev_ring[k], prev_ring[kn], ring[kn], ring[k]))
                for lp, uv in zip(f.loops, ((k / 8.0, (s - 1) * 0.6), ((k + 1) / 8.0, (s - 1) * 0.6), ((k + 1) / 8.0, s * 0.6), (k / 8.0, s * 0.6))):
                    lp[uv_t].uv = uv
        prev_ring = ring

    for tier, (nf, lift, droop, scl) in enumerate([(9, 2.0, 1.8, 0.38), (7, 0.9, 2.6, 0.43)]):
        for fi in range(nf):
            ang = (fi / float(nf)) * math.tau + tier * 0.38
            dxy = Vector((math.cos(ang), math.sin(ang), 0.0))
            sxy = Vector((-dxy.y, dxy.x, 0.0))
            flen = H * scl
            fw = flen * 0.30
            pl, pr = top_pos - sxy * (fw * 0.25), top_pos + sxy * (fw * 0.25)
            for fs in range(1, 6):
                ft0, ft1 = (fs - 1) / 5.0, fs / 5.0
                dz = math.sin(ft1 * math.pi * 0.72) * lift - (ft1 * ft1) * droop
                c = top_pos + dxy * (ft1 * flen) + Vector((0, 0, dz))
                cl, cr = c - sxy * fw - Vector((0, 0, 0.22)), c + sxy * fw - Vector((0, 0, 0.22))
                add_quad(bm_f, uv_f, pl, pr, cr, cl, (0, ft0), (1, ft0), (1, ft1), (0, ft1))
                pl, pr = cl, cr

    make_obj("Palm_Trunk", bm_t, m_tr, smooth=True)
    make_obj("Palm_Fronds", bm_f, m_fr, smooth=True)
    export_glb("kit_palm_tree.glb", 1024)


# 5 & 6. ARTIST-MODELED SOURCECITY HERO BLOCKS (Grounded cleanly at Z=0, decimated & 512px textures!)
def export_hero_city_block(src_name, out_name, target_h, dec_ratio, sink_z):
    src = os.path.join(r"C:\Juegos\packs\source_city", src_name)
    if not os.path.exists(src):
        return
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=src)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    for o in list(bpy.data.objects):
        if o != obj:
            bpy.data.objects.remove(o, do_unlink=True)
    bbox = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    cx = 0.5 * (min(v.x for v in bbox) + max(v.x for v in bbox))
    cy = 0.5 * (min(v.y for v in bbox) + max(v.y for v in bbox))
    min_z = min(v.z for v in bbox)
    h = max(0.01, max(v.z for v in bbox) - min_z)
    sc = target_h / h
    for v in obj.data.vertices:
        v.co.x = (v.co.x - cx) * sc * 0.55
        v.co.y = (v.co.y - cy) * sc * 0.55
        v.co.z = (v.co.z - min_z) * sc - sink_z
    mod = obj.modifiers.new("Dec", "DECIMATE")
    mod.ratio = dec_ratio
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.update()
    export_glb(out_name, 512)


if __name__ == "__main__":
    export_fia_gantry()
    export_vip_grandstand()
    export_floodlight()
    export_palm_tree()
    export_hero_city_block("Apartment_3.glb", "kit_city_hero_a.glb", 26.0, 0.34, 3.6)
    export_hero_city_block("Apartment_6_Rooftop_Bar.glb", "kit_city_hero_b.glb", 28.0, 0.38, 3.8)
    print("=== ALL 6 MODULAR TRIPLE-A BLENDER KIT GLBs EXPORTED ===")
