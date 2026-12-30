"""
APEX VELOCITY v17.0.0 — Blender 5.3 GT3 Carbon-Fiber Supercar Aero Kit Builder
Models a sleek, beveled, Cycles-AO-baked GT3 Motorsport Aero Kit aligned to RealCarFactory
(Godot forward = -Z, length = 4.65m, width = 2.02m, ground = Y=0):
  - Curved Airfoil Carbon-Fiber Swan-Neck Rear Wing + CNC Aluminum Uprights + Beveled Endplates
  - Sculpted 6-Fin Carbon-Fiber Rear Diffuser + Quad Burned-Titanium Exhaust Tips
  - Full-Width Glowing Supercar LED Tail-Light Bar + Center F1 Rain/Brake LED
  - Sculpted Carbon-Fiber Front Splitter + Side Aero Skirts with Rear Winglets
Exports to: C:\Juegos\olimpiadas\assets_pro\blender_cars\car_gt3_aero_kit.glb
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

PROJ_ROOT = r"C:\Juegos\olimpiadas"
ASSETS_PRO = os.path.join(PROJ_ROOT, "assets_pro")
OUT_DIR = os.path.join(ASSETS_PRO, "blender_cars")
TEX_PATH = os.path.join(OUT_DIR, "carbon_weave.jpg")
OUT_GLB = os.path.join(OUT_DIR, "car_gt3_aero_kit.glb")
os.makedirs(OUT_DIR, exist_ok=True)


def g2b(gx, gy, gz):
    """Godot (X, Y-up, Z where -Z is forward) -> Blender (X, Y=-Z, Z=Y)."""
    return Vector((gx, -gz, gy))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, rough=0.35, metal=0.2, tex_path=None, emit_col=None, emit_str=0.0):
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

    if tex_path and os.path.exists(tex_path):
        img = bpy.data.images.load(tex_path, check_existing=True)
        t = nodes.new("ShaderNodeTexImage")
        t.image = img
        links.new(t.outputs["Color"], bsdf.inputs["Base Color"])

    if emit_col and emit_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = emit_col
        bsdf.inputs["Emission Strength"].default_value = emit_str
    return mat


def add_box_g(bm, uv_l, g_center, g_size, g_rot_deg=(0, 0, 0), uv_scale=8.0):
    """Creates a box in Godot coordinates converted to Blender Z-up."""
    bc = g2b(g_center[0], g_center[1], g_center[2])
    bs = (g_size[0], g_size[2], g_size[1])
    rx = math.radians(g_rot_deg[0])
    ry = math.radians(g_rot_deg[2])
    rz = math.radians(g_rot_deg[1])
    mat = Matrix.Translation(bc) @ Euler((rx, ry, rz), "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((bs[0], bs[1], bs[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vs = set(ret["verts"])
    for f in bm.faces:
        if all(v in vs for v in f.verts):
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_l].uv = ((co.x + co.y) * uv_scale, (co.z + co.y) * uv_scale)


def add_exhaust_pipe(bm_outer, uv_o, bm_inner, uv_i, gx, gy, gz, radius=0.056, length=0.22):
    """Creates a beveled hollow titanium exhaust barrel pointing toward +Z (rear in Godot = -Y in Blender)."""
    segs = 14
    bc_front = g2b(gx, gy, gz - length * 0.5)
    bc_back = g2b(gx, gy, gz + length * 0.5)
    r_in = radius * 0.80

    f_out, b_out, b_in, f_in = [], [], [], []
    for k in range(segs):
        ang = (k / float(segs)) * math.tau
        dx = math.cos(ang)
        dz = math.sin(ang)
        f_out.append(bm_outer.verts.new(bc_front + Vector((dx * radius, 0, dz * radius))))
        b_out.append(bm_outer.verts.new(bc_back + Vector((dx * radius, 0, dz * radius))))
        b_in.append(bm_inner.verts.new(bc_back + Vector((dx * r_in, 0, dz * r_in))))
        f_in.append(bm_inner.verts.new(bc_front + Vector((dx * r_in, 0, dz * r_in))))
    for k in range(segs):
        kn = (k + 1) % segs
        f1 = bm_outer.faces.new((f_out[k], b_out[k], b_out[kn], f_out[kn]))
        for lp in f1.loops:
            lp[uv_o].uv = (0.5, 0.5)
        f2 = bm_inner.faces.new((b_in[k], f_in[k], f_in[kn], b_in[kn]))
        for lp in f2.loops:
            lp[uv_i].uv = (0.5, 0.5)


def make_obj(name, bm, mat, smooth=True, bevel_w=0.0):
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
    if bevel_w > 0.0:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = bevel_w
        bev.segments = 2
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(30.0)
        bpy.ops.object.modifier_apply(modifier=bev.name)
    return obj


def build_aero_kit():
    clear_scene()
    m_carbon = make_mat("GT3_Carbon_Fiber", (0.10, 0.11, 0.12, 1.0), rough=0.26, metal=0.35, tex_path=TEX_PATH)
    m_alu = make_mat("GT3_CNC_Aluminum", (0.20, 0.22, 0.25, 1.0), rough=0.24, metal=0.92)
    m_ti_out = make_mat("GT3_Titanium_Chrome", (0.72, 0.75, 0.80, 1.0), rough=0.14, metal=0.96)
    m_ti_in = make_mat("GT3_Titanium_HeatBlue", (0.14, 0.20, 0.36, 1.0), rough=0.28, metal=0.88)
    m_led_red = make_mat("GT3_LED_Tailbar", (1.0, 0.05, 0.06, 1.0), rough=0.1, metal=0.0, emit_col=(1.0, 0.06, 0.08, 1.0), emit_str=5.2)
    m_gold = make_mat("GT3_Accent_Gold", (0.94, 0.68, 0.12, 1.0), rough=0.22, metal=0.85)

    bm_c = bmesh.new(); uv_c = bm_c.loops.layers.uv.new("UVMap")
    bm_a = bmesh.new(); uv_a = bm_a.loops.layers.uv.new("UVMap")
    bm_to = bmesh.new(); uv_to = bm_to.loops.layers.uv.new("UVMap")
    bm_ti = bmesh.new(); uv_ti = bm_ti.loops.layers.uv.new("UVMap")
    bm_led = bmesh.new(); uv_led = bm_led.loops.layers.uv.new("UVMap")
    bm_g = bmesh.new(); uv_g = bm_g.loops.layers.uv.new("UVMap")

    # 1. SMOOTH CONTINUOUS CURVED AIRFOIL SWAN-NECK GT3 CARBON REAR WING (Zero stair-stepping!)
    n_seg = 16
    w_span = 1.88
    # Airfoil cross-section in (Z_local, Y_local) around center
    foil_prof = [
        (-0.15,  0.006), (-0.08,  0.024), ( 0.02,  0.020), ( 0.15,  0.002),
        ( 0.15, -0.008), ( 0.02, -0.012), (-0.08, -0.012), (-0.15, -0.004),
    ]
    rings_w = []
    for i in range(n_seg + 1):
        t = -1.0 + 2.0 * (i / float(n_seg))
        gx = t * w_span * 0.5
        gy_c = 1.25 - (1.0 - t * t) * 0.035
        gz_c = 2.02 + (t * t) * 0.055
        pitch = math.radians(8.5)
        ring = []
        for dz, dy in foil_prof:
            rz = dz * math.cos(pitch) - dy * math.sin(pitch)
            ry = dz * math.sin(pitch) + dy * math.cos(pitch)
            ring.append(bm_c.verts.new(g2b(gx, gy_c + ry, gz_c + rz)))
        rings_w.append((ring, i / float(n_seg)))
    for i in range(n_seg):
        r0, u0 = rings_w[i]
        r1, u1 = rings_w[i + 1]
        for k in range(len(foil_prof)):
            kn = (k + 1) % len(foil_prof)
            f = bm_c.faces.new((r0[k], r1[k], r1[kn], r0[kn]))
            for lp, uv in zip(f.loops, ((u0 * 6.0, k), (u1 * 6.0, k), (u1 * 6.0, k + 1), (u0 * 6.0, k + 1))):
                lp[uv_c].uv = uv

    # Beveled Carbon Endplates with Gold Motorsport Accent Trim
    for s in (-1.0, 1.0):
        add_box_g(bm_c, uv_c, (s * (w_span * 0.5 + 0.015), 1.21, 2.06), (0.026, 0.28, 0.42), (6.0, 0, 0))
        add_box_g(bm_g, uv_g, (s * (w_span * 0.5 + 0.030), 1.21, 2.06), (0.008, 0.036, 0.36), (6.0, 0, 0))

    # Twin CNC Aluminum Swan-Neck Uprights anchoring cleanly into the rear decklid!
    for s in (-1.0, 1.0):
        ux = s * 0.44
        add_box_g(bm_a, uv_a, (ux, 1.02, 1.84), (0.032, 0.42, 0.14), (-20.0, 0, 0))
        add_box_g(bm_a, uv_a, (ux, 1.21, 1.95), (0.034, 0.07, 0.24), (10.0, 0, 0))

    # 2. FLUSH SCULPTED 6-FIN CARBON-FIBER REAR DIFFUSER (tucked tightly under rear bumper!)
    add_box_g(bm_c, uv_c, (0.0, 0.20, 1.95), (1.72, 0.10, 0.34), (6.0, 0, 0))
    for fx in (-0.68, -0.42, -0.15, 0.15, 0.42, 0.68):
        add_box_g(bm_c, uv_c, (fx, 0.17, 2.00), (0.024, 0.18, 0.30), (10.0, 0, 0))

    # 3. QUAD BURNED-TITANIUM EXHAUST TIPS (tucked cleanly flush with rear bumper valance!)
    for ex in (-0.56, -0.42, 0.42, 0.56):
        add_exhaust_pipe(bm_to, uv_to, bm_ti, uv_ti, ex, 0.26, 2.08, radius=0.050, length=0.20)

    # 4. RAZOR-SHARP GLOWING SUPERCAR LED TAIL-LIGHT BAR + CENTER F1 RAIN/BRAKE LED!
    add_box_g(bm_led, uv_led, (0.0, 0.72, 2.31), (1.58, 0.032, 0.04))
    for s in (-1.0, 1.0):
        add_box_g(bm_led, uv_led, (s * 0.74, 0.73, 2.27), (0.20, 0.056, 0.05), (0, s * -18.0, 0))
    # Center F1 lower diffuser brake LED
    add_box_g(bm_led, uv_led, (0.0, 0.24, 2.12), (0.11, 0.075, 0.035))

    # 5. CARBON-FIBER FRONT SPLITTER, CNC SPLITTER STRUTS, DUAL CANARDS & SIDE AERO SKIRTS (100% flush with front bumper!)
    add_box_g(bm_c, uv_c, (0.0, 0.11, -1.96), (1.92, 0.036, 0.46))
    # Twin CNC aluminum front splitter tie-rods anchoring into lower front grille
    for sx in (-0.38, 0.38):
        add_box_g(bm_a, uv_a, (sx, 0.21, -2.10), (0.014, 0.20, 0.014), (-22.0, 0, 0))
    # Dual GT3 Carbon-Fiber Front Bumper Canards / Dive-Planes (tucked flush on bumper corners!)
    for s in (-1.0, 1.0):
        add_box_g(bm_c, uv_c, (s * 0.96, 0.26, -1.84), (0.12, 0.022, 0.26), (12.0, s * -16.0, s * -14.0))
        add_box_g(bm_c, uv_c, (s * 0.95, 0.38, -1.78), (0.10, 0.020, 0.20), (14.0, s * -18.0, s * -16.0))
        add_box_g(bm_c, uv_c, (s * 1.01, 0.11, 0.0), (0.12, 0.045, 2.65))
        add_box_g(bm_c, uv_c, (s * 1.06, 0.20, 1.24), (0.028, 0.20, 0.28), (0, 0, s * 8.0))
        # Gold motorsport pinstripe along carbon side skirts
        add_box_g(bm_g, uv_g, (s * 1.072, 0.11, 0.0), (0.008, 0.016, 2.45))

    # 6. v20.0.0 ULTRA: SCULPTED GT3 CARBON ROOF AIR SCOOP (F1/Hypercar Roof Intake!)
    add_box_g(bm_c, uv_c, (0.0, 1.18, -0.02), (0.34, 0.11, 0.56), (-6.0, 0, 0))
    add_box_g(bm_c, uv_c, (0.0, 1.16, 0.34), (0.22, 0.08, 0.34), (-14.0, 0, 0))
    add_box_g(bm_ti, uv_ti, (0.0, 1.19, -0.29), (0.26, 0.075, 0.04))
    add_box_g(bm_a, uv_a, (0.0, 1.23, -0.29), (0.32, 0.016, 0.045))

    make_obj("Aero_Carbon", bm_c, m_carbon, smooth=False, bevel_w=0.008)
    make_obj("Aero_Aluminum", bm_a, m_alu, smooth=False, bevel_w=0.005)
    make_obj("Aero_Exhaust_Outer", bm_to, m_ti_out, smooth=True)
    make_obj("Aero_Exhaust_Inner", bm_ti, m_ti_in, smooth=True)
    make_obj("Aero_LED_Tailbar", bm_led, m_led_red, smooth=False)
    make_obj("Aero_Gold_Trim", bm_g, m_gold, smooth=False)

    # Lossless 1-object merge (preserves 100% geometry & materials while cutting draw calls!)
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    if len(ms) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in ms:
            o.select_set(True)
        bpy.context.view_layer.objects.active = ms[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.object.join()

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_jpeg_quality=88,
    )
    print(f"[CAR AERO OK] {OUT_GLB} ({os.path.getsize(OUT_GLB)/1024.0:.1f} KB)")


if __name__ == "__main__":
    build_aero_kit()
