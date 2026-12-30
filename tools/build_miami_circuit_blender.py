"""
APEX VELOCITY: GRAND PRIX — True AAA Blender Circuit Builder (Option B)
Generates a production-grade, artist-structured 3D coastal Miami Grand Prix circuit
('Costa Dorada · Avenida', Track 0) in Blender 5.x and exports a single optimized GLB
aligned 100.0% to RaceTrack's exact Curve3D spline and physics colliders.

Run headless:
    blender --background --python build_miami_circuit_blender.py
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix, Euler

# ==============================================================================
# CONFIGURATION & PATHS
# ==============================================================================
PROJ_ROOT = r"C:\Juegos\olimpiadas"
ASSETS_PRO = os.path.join(PROJ_ROOT, "assets_pro")
OUT_DIR = os.path.join(ASSETS_PRO, "tracks")
OUT_GLB = os.path.join(OUT_DIR, "miami_blender_aaa.glb")
os.makedirs(OUT_DIR, exist_ok=True)

ROAD_WIDTH = 19.0
HALF_W = ROAD_WIDTH * 0.5
SAMPLES = 280  # Smooth high-resolution ring extrusion along the spline

random.seed(42)

# Exact Track 0 control points from race_track.gd (Godot Y-up coordinates)
GODOT_PTS = [
    (   0.0, 0.0,    0.0),
    (   0.0, 0.0, -145.0),
    (  65.0, 1.5, -205.0),
    ( 175.0, 3.5, -195.0),
    ( 235.0, 3.5, -105.0),
    ( 215.0, 2.0,   25.0),
    ( 140.0, 0.5,  105.0),
    ( 185.0, 1.5,  195.0),
    (  95.0, 0.5,  235.0),
    (   5.0, 0.0,  175.0),
    ( -22.0, 0.0,   85.0),
]


def g2b(gx, gy, gz):
    """Convert Godot (X, Y-up, Z) -> Blender (X, Y=-Z, Z-up=Y).
    Matches glTF 2.0 exporter with export_yup=True."""
    return Vector((gx, -gz, gy))


def gvec(v):
    return g2b(v[0], v[1], v[2])


# ==============================================================================
# EXACT CUBIC BEZIER SPLINE (MATCHING GODOT Curve3D IN race_track.gd)
# ==============================================================================
def build_track_spline():
    n = len(GODOT_PTS)
    pts_g = [Vector(p) for p in GODOT_PTS]
    handles_in = []
    handles_out = []
    for i in range(n):
        p_prev = pts_g[(i - 1 + n) % n]
        p_curr = pts_g[i]
        p_next = pts_g[(i + 1) % n]
        tangent = (p_next - p_prev).normalized()
        hlen = min((p_curr - p_prev).length, (p_curr - p_next).length) * 0.34
        handles_in.append(-tangent * hlen)
        handles_out.append(tangent * hlen)

    # Dense oversampling to re-parameterize uniformly by arc length
    dense = []
    steps_per_seg = 48
    for i in range(n):
        j = (i + 1) % n
        p0 = pts_g[i]
        p1 = p0 + handles_out[i]
        p2 = pts_g[j] + handles_in[j]
        p3 = pts_g[j]
        for s in range(steps_per_seg):
            t = s / float(steps_per_seg)
            omt = 1.0 - t
            pt = (omt**3) * p0 + 3 * (omt**2) * t * p1 + 3 * omt * (t**2) * p2 + (t**3) * p3
            dense.append(pt)

    # Cumulative arc lengths
    cum = [0.0]
    for i in range(1, len(dense)):
        cum.append(cum[-1] + (dense[i] - dense[i - 1]).length)
    total_len = cum[-1] + (dense[0] - dense[-1]).length

    # Uniformly resample to SAMPLES points (in Blender Z-up space!)
    b_pts = []
    b_fwds = []
    b_rights = []
    b_dists = []

    def sample_at_dist(d):
        d = d % total_len
        # Binary search in cum
        lo, hi = 0, len(dense) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if cum[mid] <= d:
                lo = mid
            else:
                hi = mid - 1
        i0 = lo
        i1 = (i0 + 1) % len(dense)
        seg_len = (dense[i1] - dense[i0]).length
        frac = (d - cum[i0]) / seg_len if seg_len > 1e-6 else 0.0
        g_pt = dense[i0].lerp(dense[i1], max(0.0, min(1.0, frac)))
        return g2b(g_pt.x, g_pt.y, g_pt.z)

    for i in range(SAMPLES):
        d = (i / float(SAMPLES)) * total_len
        p = sample_at_dist(d)
        p_next = sample_at_dist(d + 1.5)
        fwd = (p_next - p).normalized()
        up = Vector((0.0, 0.0, 1.0))
        right = fwd.cross(up).normalized()
        b_pts.append(p)
        b_fwds.append(fwd)
        b_rights.append(right)
        b_dists.append(d)

    return b_pts, b_fwds, b_rights, b_dists, total_len


# ==============================================================================
# SCENE CLEANUP & PBR MATERIAL HELPERS
# ==============================================================================
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


_IMG_CACHE = {}


def load_image(rel_path, colorspace="sRGB"):
    full = os.path.join(ASSETS_PRO, rel_path)
    if not os.path.exists(full):
        print(f"[WARN] Missing texture: {full}")
        return None
    key = (full, colorspace)
    if key in _IMG_CACHE:
        return _IMG_CACHE[key]
    img = bpy.data.images.load(full, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    _IMG_CACHE[key] = img
    return img


def make_pbr_mat(
    name,
    base_color=(0.5, 0.5, 0.5, 1.0),
    roughness=0.6,
    metallic=0.0,
    albedo_tex=None,
    normal_tex=None,
    rough_tex=None,
    uv_scale=(1.0, 1.0),
    tint_color=None,
    use_vcol=False,
    emission_color=None,
    emission_strength=0.0,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Mapping node if any texture is used
    mapping = None
    if albedo_tex or normal_tex or rough_tex:
        tc = nodes.new("ShaderNodeTexCoord")
        mapping = nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        links.new(tc.outputs["UV"], mapping.inputs["Vector"])

    color_out = None
    if albedo_tex:
        img = load_image(albedo_tex, "sRGB")
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = img
            links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
            color_out = tex.outputs["Color"]

    if tint_color is not None and color_out is not None:
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["B"].default_value = tint_color
        links.new(color_out, mix.inputs["A"])
        color_out = mix.outputs["Result"]

    if use_vcol:
        vcol = nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Col"
        if color_out is not None:
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            links.new(color_out, mix.inputs["A"])
            links.new(vcol.outputs["Color"], mix.inputs["B"])
            color_out = mix.outputs["Result"]
        else:
            color_out = vcol.outputs["Color"]

    if color_out is not None:
        links.new(color_out, bsdf.inputs["Base Color"])

    if rough_tex:
        img = load_image(rough_tex, "Non-Color")
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = img
            links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
            links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_tex:
        img = load_image(normal_tex, "Non-Color")
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = img
            links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
            nrm = nodes.new("ShaderNodeNormalMap")
            nrm.inputs["Strength"].default_value = 0.85
            links.new(tex.outputs["Color"], nrm.inputs["Color"])
            links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_color and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def create_mesh_obj(name, bm, mat, smooth=True):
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


def add_quad(bm, uv_layer, col_layer, v0, v1, v2, v3, uv0, uv1, uv2, uv3, c0=None, c1=None, c2=None, c3=None):
    verts = [bm.verts.new(v0), bm.verts.new(v1), bm.verts.new(v2), bm.verts.new(v3)]
    try:
        face = bm.faces.new(verts)
    except ValueError:
        return None
    uvs = [uv0, uv1, uv2, uv3]
    cols = [c0, c1, c2, c3]
    for loop, uv, col in zip(face.loops, uvs, cols):
        loop[uv_layer].uv = uv
        if col_layer is not None and col is not None:
            loop[col_layer] = col
    return face


def add_box(bm, uv_layer, center, size, rot_z=0.0, rot_x=0.0, rot_y=0.0, uv_tile=1.0):
    mat = (
        Matrix.Translation(center)
        @ Euler((rot_x, rot_y, rot_z), "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            n = f.normal
            for loop in f.loops:
                co = loop.vert.co
                if abs(n.z) > 0.7:
                    loop[uv_layer].uv = (co.x / uv_tile, co.y / uv_tile)
                elif abs(n.x) > 0.7:
                    loop[uv_layer].uv = (co.y / uv_tile, co.z / uv_tile)
                else:
                    loop[uv_layer].uv = (co.x / uv_tile, co.z / uv_tile)


def is_in_tunnel(frac):
    return 0.345 <= frac <= 0.455


def min_dist_to_road(xy, b_pts, step=3):
    best_d2 = 1e12
    best_z = 0.0
    for i in range(0, len(b_pts), step):
        p = b_pts[i]
        dx = xy[0] - p.x
        dy = xy[1] - p.y
        d2 = dx * dx + dy * dy
        if d2 < best_d2:
            best_d2 = d2
            best_z = p.z
    return math.sqrt(best_d2), best_z


# ==============================================================================
# 1. SCULPTED AAA ROAD, SIDEWALKS, EMBANKMENTS, KERBS & GUARDRAILS
# ==============================================================================
def build_road_architecture(b_pts, b_fwds, b_rights, b_dists, total_len):
    mat_asphalt = make_pbr_mat(
        "AAA_Asphalt",
        base_color=(0.09, 0.095, 0.105, 1.0),
        roughness=0.62,
        albedo_tex=r"asphalt\Asphalt025C_1K-JPG_Color.jpg",
        normal_tex=r"asphalt\Asphalt025C_1K-JPG_NormalGL.jpg",
        rough_tex=r"asphalt\Asphalt025C_1K-JPG_Roughness.jpg",
        uv_scale=(1.0, 1.0),
        tint_color=(0.28, 0.29, 0.32, 1.0),
        use_vcol=True,
    )
    mat_sidewalk = make_pbr_mat(
        "AAA_Sidewalk",
        base_color=(0.34, 0.34, 0.33, 1.0),
        roughness=0.86,
        albedo_tex=r"street\sidewalk\Concrete034_1K-JPG_Color.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        rough_tex=r"street\sidewalk\Concrete034_1K-JPG_Roughness.jpg",
        tint_color=(0.44, 0.43, 0.42, 1.0),
        use_vcol=True,
    )
    mat_paint_white = make_pbr_mat("AAA_RoadPaint_White", base_color=(0.76, 0.77, 0.78, 1.0), roughness=0.48)
    mat_paint_yellow = make_pbr_mat("AAA_RoadPaint_Yellow", base_color=(0.82, 0.58, 0.08, 1.0), roughness=0.48)
    mat_kerb_red = make_pbr_mat("AAA_Kerb_Red", base_color=(0.58, 0.07, 0.07, 1.0), roughness=0.55)
    mat_kerb_white = make_pbr_mat("AAA_Kerb_White", base_color=(0.72, 0.73, 0.75, 1.0), roughness=0.55)
    mat_steel = make_pbr_mat("AAA_Armco_Steel", base_color=(0.36, 0.38, 0.42, 1.0), roughness=0.35, metallic=0.85)
    mat_concrete_dark = make_pbr_mat("AAA_Concrete_Wall", base_color=(0.24, 0.24, 0.25, 1.0), roughness=0.88)

    # A) Multi-strip cambered asphalt with vertex-color tire groove & curb AO
    bm_road = bmesh.new()
    uv_r = bm_road.loops.layers.uv.new("UVMap")
    col_r = bm_road.loops.layers.color.new("Col")

    # Cross-section offsets (meters from center) and AO/rubber darkening
    # Slight realistic 0.05m center crown for water drainage!
    lanes = [
        (-HALF_W,       0.04, (0.62, 0.62, 0.64, 1.0)),  # Left curb AO shadow
        (-HALF_W + 1.4, 0.06, (0.94, 0.94, 0.95, 1.0)),
        (-4.5,          0.075, (0.78, 0.78, 0.80, 1.0)), # Left tire groove
        ( 0.0,          0.085, (0.96, 0.96, 0.97, 1.0)), # Center crown
        ( 4.5,          0.075, (0.78, 0.78, 0.80, 1.0)), # Right tire groove
        ( HALF_W - 1.4, 0.06, (0.94, 0.94, 0.95, 1.0)),
        ( HALF_W,       0.04, (0.62, 0.62, 0.64, 1.0)),  # Right curb AO shadow
    ]

    for i in range(SAMPLES):
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        d0 = b_dists[i]
        d1 = total_len if j == 0 else b_dists[j]
        v0_uv = d0 / 10.0
        v1_uv = d1 / 10.0
        for k in range(len(lanes) - 1):
            xA, zA, cA = lanes[k]
            xB, zB, cB = lanes[k + 1]
            uA = (xA + HALF_W) / 9.5
            uB = (xB + HALF_W) / 9.5
            a0 = p0 + r0 * xA + Vector((0, 0, zA))
            b0 = p0 + r0 * xB + Vector((0, 0, zB))
            a1 = p1 + r1 * xA + Vector((0, 0, zA))
            b1 = p1 + r1 * xB + Vector((0, 0, zB))
            add_quad(bm_road, uv_r, col_r, a0, b0, b1, a1, (uA, v0_uv), (uB, v0_uv), (uB, v1_uv), (uA, v1_uv), cA, cB, cB, cA)

    create_mesh_obj("Road_Asphalt", bm_road, mat_asphalt, smooth=True)

    # B) Crisp Road Markings (Solid white shoulder lines + center dashed boulevard line + Start/Finish grid)
    bm_white = bmesh.new()
    uv_w = bm_white.loops.layers.uv.new("UVMap")
    bm_yellow = bmesh.new()
    uv_y = bm_yellow.loops.layers.uv.new("UVMap")

    for i in range(SAMPLES):
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        # Outer white FIA track-limit lines (both sides)
        for side in (-1.0, 1.0):
            lat_in = side * (HALF_W - 0.92)
            lat_out = side * (HALF_W - 0.62)
            a0 = p0 + r0 * min(lat_in, lat_out) + Vector((0, 0, 0.088))
            b0 = p0 + r0 * max(lat_in, lat_out) + Vector((0, 0, 0.088))
            a1 = p1 + r1 * min(lat_in, lat_out) + Vector((0, 0, 0.088))
            b1 = p1 + r1 * max(lat_in, lat_out) + Vector((0, 0, 0.088))
            add_quad(bm_white, uv_w, None, a0, b0, b1, a1, (0, 0), (1, 0), (1, 1), (0, 1))

        # Double yellow Miami boulevard center dashed stripes (skip start/finish straight)
        if i > 6 and i < SAMPLES - 6 and (i % 3 != 0):
            for offs in (-0.24, 0.24):
                a0 = p0 + r0 * (offs - 0.09) + Vector((0, 0, 0.095))
                b0 = p0 + r0 * (offs + 0.09) + Vector((0, 0, 0.095))
                a1 = p1 + r1 * (offs - 0.09) + Vector((0, 0, 0.095))
                b1 = p1 + r1 * (offs + 0.09) + Vector((0, 0, 0.095))
                add_quad(bm_yellow, uv_y, None, a0, b0, b1, a1, (0, 0), (1, 0), (1, 1), (0, 1))

    # Checkered Start/Finish Line at s = 0
    p_sf = b_pts[0]
    f_sf = b_fwds[0]
    r_sf = b_rights[0]
    sq_w = ROAD_WIDTH / 16.0
    for row in range(2):
        for col_i in range(16):
            if (row + col_i) % 2 == 0:
                x0 = -HALF_W + col_i * sq_w
                x1 = x0 + sq_w
                y0 = -1.2 + row * 1.2
                y1 = y0 + 1.2
                v0 = p_sf + r_sf * x0 + f_sf * y0 + Vector((0, 0, 0.10))
                v1 = p_sf + r_sf * x1 + f_sf * y0 + Vector((0, 0, 0.10))
                v2 = p_sf + r_sf * x1 + f_sf * y1 + Vector((0, 0, 0.10))
                v3 = p_sf + r_sf * x0 + f_sf * y1 + Vector((0, 0, 0.10))
                add_quad(bm_white, uv_w, None, v0, v1, v2, v3, (0, 0), (1, 0), (1, 1), (0, 1))

    create_mesh_obj("Road_Markings_White", bm_white, mat_paint_white, smooth=False)
    create_mesh_obj("Road_Markings_Yellow", bm_yellow, mat_paint_yellow, smooth=False)

    # C) Raised Concrete Sidewalks + Beveled Curb + Solid Sub-Road Embankment Skirt
    bm_sw = bmesh.new()
    uv_sw = bm_sw.loops.layers.uv.new("UVMap")
    col_sw = bm_sw.loops.layers.color.new("Col")

    # Sidewalk profile from road edge outward: curb face -> beveled curb top -> 3.4m concrete walk -> embankment down to -4m
    sw_prof = [
        (0.00,  0.02, (0.52, 0.52, 0.54, 1.0)),  # Gutter AO
        (0.14,  0.22, (0.86, 0.86, 0.88, 1.0)),  # Curb lip
        (0.45,  0.23, (0.95, 0.95, 0.96, 1.0)),  # Curb top
        (3.60,  0.21, (0.90, 0.90, 0.92, 1.0)),  # Outer sidewalk
        (4.20, -0.35, (0.68, 0.68, 0.70, 1.0)),  # Concrete slope
        (4.60, -4.20, (0.45, 0.45, 0.48, 1.0)),  # Grounded skirt (zero floating!)
    ]

    for side in (-1.0, 1.0):
        for i in range(SAMPLES):
            j = (i + 1) % SAMPLES
            p0, p1 = b_pts[i], b_pts[j]
            r0, r1 = b_rights[i], b_rights[j]
            d0 = b_dists[i]
            d1 = total_len if j == 0 else b_dists[j]
            for k in range(len(sw_prof) - 1):
                oA, zA, cA = sw_prof[k]
                oB, zB, cB = sw_prof[k + 1]
                a0 = p0 + r0 * (side * (HALF_W + oA)) + Vector((0, 0, zA))
                b0 = p0 + r0 * (side * (HALF_W + oB)) + Vector((0, 0, zB))
                a1 = p1 + r1 * (side * (HALF_W + oA)) + Vector((0, 0, zA))
                b1 = p1 + r1 * (side * (HALF_W + oB)) + Vector((0, 0, zB))
                if side > 0:
                    add_quad(bm_sw, uv_sw, col_sw, a0, b0, b1, a1, (oA / 3.0, d0 / 4.0), (oB / 3.0, d0 / 4.0), (oB / 3.0, d1 / 4.0), (oA / 3.0, d1 / 4.0), cA, cB, cB, cA)
                else:
                    add_quad(bm_sw, uv_sw, col_sw, b0, a0, a1, b1, (oB / 3.0, d0 / 4.0), (oA / 3.0, d0 / 4.0), (oA / 3.0, d1 / 4.0), (oB / 3.0, d1 / 4.0), cB, cA, cA, cB)

    create_mesh_obj("Road_Sidewalks_Embankment", bm_sw, mat_sidewalk, smooth=False)

    # D) Sculpted 3D Red/White FIA Apex Kerbs on every curve!
    bm_kr = bmesh.new()
    uv_kr = bm_kr.loops.layers.uv.new("UVMap")
    bm_kw = bmesh.new()
    uv_kw = bm_kw.loops.layers.uv.new("UVMap")

    for i in range(SAMPLES):
        frac = i / float(SAMPLES)
        if is_in_tunnel(frac):
            continue
        f_prev = b_fwds[(i - 2) % SAMPLES]
        f_next = b_fwds[(i + 2) % SAMPLES]
        turn = Vector((f_prev.x, f_prev.y, 0.0)).normalized().cross(Vector((f_next.x, f_next.y, 0.0)).normalized()).z
        if abs(turn) < 0.045:
            continue
        # Place FIA apex kerb on BOTH inside apex & outside exit!
        sides = [-1.0 if turn > 0 else 1.0]
        if abs(turn) > 0.085:
            sides.append(-sides[0])
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        target_bm = bm_kr if (i % 2 == 0) else bm_kw
        target_uv = uv_kr if (i % 2 == 0) else uv_kw
        for side in sides:
            # 3D beveled rumble strip (1.15m wide, 0.14m tall)
            prof = [(HALF_W - 1.15, 0.06), (HALF_W - 0.95, 0.18), (HALF_W - 0.12, 0.21), (HALF_W + 0.05, 0.06)]
            for k in range(len(prof) - 1):
                oA, zA = prof[k]
                oB, zB = prof[k + 1]
                a0 = p0 + r0 * (side * oA) + Vector((0, 0, zA))
                b0 = p0 + r0 * (side * oB) + Vector((0, 0, zB))
                a1 = p1 + r1 * (side * oA) + Vector((0, 0, zA))
                b1 = p1 + r1 * (side * oB) + Vector((0, 0, zB))
                if side > 0:
                    add_quad(target_bm, target_uv, None, a0, b0, b1, a1, (0, 0), (1, 0), (1, 1), (0, 1))
                else:
                    add_quad(target_bm, target_uv, None, b0, a0, a1, b1, (0, 0), (1, 0), (1, 1), (0, 1))

    create_mesh_obj("Road_Kerbs_Red", bm_kr, mat_kerb_red, smooth=False)
    create_mesh_obj("Road_Kerbs_White", bm_kw, mat_kerb_white, smooth=False)

    # E) Metallic W-Beam Armco Guardrails & Concrete Low Safety Walls along curves & coastal edge
    bm_armco = bmesh.new()
    uv_armco = bm_armco.loops.layers.uv.new("UVMap")
    bm_posts = bmesh.new()
    uv_posts = bm_posts.loops.layers.uv.new("UVMap")

    for i in range(SAMPLES):
        frac = i / float(SAMPLES)
        if is_in_tunnel(frac):
            continue
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        for side in (-1.0, 1.0):
            # Continuous double-tier galvanized Armco rail along outer sidewalk edge (+0.85m from road edge)
            lat = side * (HALF_W + 0.85)
            # W-beam cross section
            rail_p = [(0.0, 0.42), (-0.08 * side, 0.56), (0.0, 0.70), (-0.08 * side, 0.84), (0.0, 0.96)]
            for k in range(len(rail_p) - 1):
                oxA, zA = rail_p[k]
                oxB, zB = rail_p[k + 1]
                a0 = p0 + r0 * (lat + oxA) + Vector((0, 0, zA))
                b0 = p0 + r0 * (lat + oxB) + Vector((0, 0, zB))
                a1 = p1 + r1 * (lat + oxA) + Vector((0, 0, zA))
                b1 = p1 + r1 * (lat + oxB) + Vector((0, 0, zB))
                if side > 0:
                    add_quad(bm_armco, uv_armco, None, b0, a0, a1, b1, (0, 0), (1, 0), (1, 1), (0, 1))
                else:
                    add_quad(bm_armco, uv_armco, None, a0, b0, b1, a1, (0, 0), (1, 0), (1, 1), (0, 1))

            # Steel support I-posts every 2 segments (~8m)
            if i % 2 == 0:
                yaw = math.atan2(b_fwds[i].y, b_fwds[i].x)
                post_c = p0 + r0 * (lat + 0.10 * side) + Vector((0, 0, 0.55))
                add_box(bm_posts, uv_posts, post_c, (0.12, 0.12, 0.92), rot_z=yaw)

    create_mesh_obj("Road_Armco_Rails", bm_armco, mat_steel, smooth=False)
    create_mesh_obj("Road_Armco_Posts", bm_posts, mat_concrete_dark, smooth=False)


# ==============================================================================
# 2. SCULPTED MIAMI COASTAL TERRAIN (BEACH, BOARDWALK & HILLS)
# ==============================================================================
def build_coastal_terrain(b_pts):
    mat_terrain = make_pbr_mat(
        "AAA_Coastal_Terrain",
        base_color=(0.50, 0.54, 0.44, 1.0),
        roughness=0.92,
        albedo_tex=r"street\grass\Grass004_1K-JPG_Color.jpg",
        normal_tex=r"street\grass\Grass004_1K-JPG_NormalGL.jpg",
        rough_tex=r"street\grass\Grass004_1K-JPG_Roughness.jpg",
        use_vcol=True,
    )

    gx_n, gy_n = 110, 110
    x_min, x_max = -425.0, 620.0
    y_min, y_max = -480.0, 480.0

    def smoothstep(e0, e1, x):
        t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
        return t * t * (3.0 - 2.0 * t)

    verts = []
    cols = []
    uvs = []
    for iy in range(gy_n + 1):
        fy = iy / float(gy_n)
        wy = y_min + (y_max - y_min) * fy
        for ix in range(gx_n + 1):
            fx = ix / float(gx_n)
            wx = x_min + (x_max - x_min) * fx

            min_d, near_z = min_dist_to_road((wx, wy), b_pts, step=2)

            # Organic multi-octave coastal hills on inland east (+X) & golden beach slope on west (-X)
            n1 = math.sin(wx * 0.011 + wy * 0.008) * 0.55 + math.cos(wx * 0.022 - wy * 0.017) * 0.45
            n2 = math.sin(wx * 0.045 - wy * 0.038) * 0.30
            inland = smoothstep(235.0, 560.0, wx)
            beach = smoothstep(-90.0, -340.0, wx)

            raw_z = -0.35 + inland * (8.0 + (n1 + n2) * 18.0) + max(0.0, n1) * 1.6 - beach * 1.85
            # Smoothly conform around roadbed so terrain hugs sidewalks without ever poking through!
            road_blend = smoothstep(14.5, 42.0, min_d)
            z = (near_z - 0.55) * (1.0 - road_blend) + raw_z * road_blend
            if min_d < 19.0:
                z = min(z, near_z - 0.48)

            # Biome vertex color + urban concrete city blocks inside downtown + deep contact AO!
            c_urban = Vector((0.20, 0.21, 0.23))  # Realistic dark urban concrete/asphalt plazas between skyscrapers
            c_grass = Vector((0.18, 0.28, 0.14))  # Deep lush tropical Miami park grass
            c_hill = Vector((0.14, 0.22, 0.12))
            c_sand = Vector((0.68, 0.58, 0.40))   # Warm natural golden Miami beach sand
            c_rock = Vector((0.30, 0.29, 0.27))

            in_downtown = smoothstep(-60.0, 20.0, wx) * (1.0 - smoothstep(245.0, 315.0, wx)) * (1.0 - smoothstep(235.0, 310.0, abs(wy)))
            vc = c_grass.lerp(c_urban, in_downtown * 0.82)
            vc = vc.lerp(c_hill, inland * 0.80)
            vc = vc.lerp(c_rock, max(0.0, (z - 12.0) / 16.0) * 0.65)
            vc = vc.lerp(c_sand, beach)

            # Deep baked contact AO under the road embankment
            ao = 0.44 + 0.56 * smoothstep(10.0, 28.0, min_d)
            vc *= ao

            verts.append(Vector((wx, wy, z)))
            cols.append((vc.x, vc.y, vc.z, 1.0))
            uvs.append((fx * 64.0, fy * 64.0))

    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.new("UVMap")
    col_l = bm.loops.layers.color.new("Col")
    bm_verts = [bm.verts.new(v) for v in verts]

    for iy in range(gy_n):
        for ix in range(gx_n):
            i00 = iy * (gx_n + 1) + ix
            i10 = i00 + 1
            i01 = i00 + (gx_n + 1)
            i11 = i01 + 1
            f = bm.faces.new((bm_verts[i00], bm_verts[i10], bm_verts[i11], bm_verts[i01]))
            for loop, idx in zip(f.loops, (i00, i10, i11, i01)):
                loop[uv_l].uv = uvs[idx]
                loop[col_l] = cols[idx]

    create_mesh_obj("Terrain_Coastal_Miami", bm, mat_terrain, smooth=True)


# ==============================================================================
# 3. ARCHITECTURAL RACE LANDMARKS (GANTRY, RACE CONTROL, TUNNEL, GRANDSTANDS)
# ==============================================================================
def build_start_gantry_and_grandstands(b_pts, b_fwds, b_rights):
    mat_truss = make_pbr_mat("AAA_Gantry_Steel", base_color=(0.14, 0.16, 0.20, 1.0), roughness=0.35, metallic=0.85)
    mat_fascia = make_pbr_mat("AAA_Gantry_Fascia", base_color=(0.06, 0.08, 0.12, 1.0), roughness=0.25, metallic=0.45)
    mat_neon_gold = make_pbr_mat(
        "AAA_Gantry_Accent_Gold",
        base_color=(1.0, 0.72, 0.10, 1.0),
        roughness=0.2,
        emission_color=(1.0, 0.68, 0.08, 1.0),
        emission_strength=3.5,
    )
    mat_neon_cyan = make_pbr_mat(
        "AAA_Gantry_Accent_Cyan",
        base_color=(0.10, 0.85, 1.0, 1.0),
        roughness=0.2,
        emission_color=(0.08, 0.82, 1.0, 1.0),
        emission_strength=3.2,
    )
    mat_glass = make_pbr_mat("AAA_Arch_Glass", base_color=(0.06, 0.14, 0.22, 1.0), roughness=0.06, metallic=0.78)
    mat_conc = make_pbr_mat(
        "AAA_Arch_Concrete",
        base_color=(0.36, 0.36, 0.35, 1.0),
        roughness=0.84,
        albedo_tex=r"street\sidewalk\Concrete034_1K-JPG_Color.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        tint_color=(0.45, 0.45, 0.44, 1.0),
    )
    mat_seats = make_pbr_mat("AAA_Grandstand_Seats", base_color=(0.08, 0.20, 0.44, 1.0), roughness=0.62)

    bm_steel = bmesh.new(); uv_s = bm_steel.loops.layers.uv.new("UVMap")
    bm_fascia = bmesh.new(); uv_f = bm_fascia.loops.layers.uv.new("UVMap")
    bm_gold = bmesh.new(); uv_g = bm_gold.loops.layers.uv.new("UVMap")
    bm_cyan = bmesh.new(); uv_c = bm_cyan.loops.layers.uv.new("UVMap")
    bm_glass = bmesh.new(); uv_gl = bm_glass.loops.layers.uv.new("UVMap")
    bm_conc = bmesh.new(); uv_co = bm_conc.loops.layers.uv.new("UVMap")
    bm_seats = bmesh.new(); uv_se = bm_seats.loops.layers.uv.new("UVMap")

    # A) FIA Start/Finish Space-Frame Truss Gantry at index 0
    p0 = b_pts[0]
    f0 = b_fwds[0]
    r0 = b_rights[0]
    yaw0 = math.atan2(f0.y, f0.x)
    span = ROAD_WIDTH + 6.4

    # Twin architectural concrete & steel tower piers
    for side in (-1.0, 1.0):
        pier_xy = p0 + r0 * (side * (HALF_W + 3.2))
        add_box(bm_conc, uv_co, pier_xy + Vector((0, 0, 1.2)), (2.4, 2.8, 5.2), rot_z=yaw0, uv_tile=3.0)
        add_box(bm_steel, uv_s, pier_xy + Vector((0, 0, 6.2)), (1.4, 1.8, 8.8), rot_z=yaw0)
        # Vertical accent LED strip on each pier
        add_box(bm_cyan, uv_c, pier_xy - f0 * 0.95 + Vector((0, 0, 6.0)), (0.18, 0.18, 7.6), rot_z=yaw0)

    # Overhead bridge deck + space-frame chords
    bridge_c = p0 + Vector((0, 0, 9.6))
    add_box(bm_fascia, uv_f, bridge_c, (2.6, span + 1.6, 2.2), rot_z=yaw0)
    add_box(bm_gold, uv_g, bridge_c - f0 * 1.35 + Vector((0, 0, 0.85)), (0.16, span + 1.2, 0.24), rot_z=yaw0)
    add_box(bm_gold, uv_g, bridge_c - f0 * 1.35 + Vector((0, 0, -0.85)), (0.16, span + 1.2, 0.24), rot_z=yaw0)
    add_box(bm_cyan, uv_c, bridge_c + f0 * 1.35, (0.16, span + 1.0, 0.30), rot_z=yaw0)

    # 5 FIA Start Light Pods hanging beneath the bridge
    for li in range(-2, 3):
        pod_c = p0 + r0 * (li * 2.1) - f0 * 0.8 + Vector((0, 0, 7.85))
        add_box(bm_steel, uv_s, pod_c, (0.45, 0.95, 1.25), rot_z=yaw0)

    # B) Glass Race Control Tower & Pit Garage Building on the right of Start Straight
    rc_base = p0 + r0 * (HALF_W + 13.5) + f0 * 12.0
    add_box(bm_conc, uv_co, rc_base + Vector((0, 0, 3.0)), (44.0, 12.0, 8.5), rot_z=yaw0, uv_tile=5.0)
    # 5 Pit Garage recessed bays
    for gi in range(-2, 3):
        bay_p = rc_base + f0 * (gi * 8.2) - r0 * 5.8 + Vector((0, 0, 2.4))
        add_box(bm_fascia, uv_f, bay_p, (6.2, 0.8, 4.4), rot_z=yaw0)
        add_box(bm_gold, uv_g, bay_p + Vector((0, 0, 2.5)), (6.6, 0.3, 0.22), rot_z=yaw0)
    # Cantilevered Glass Race Control Tower on top
    tower_c = rc_base + f0 * 4.0 + Vector((0, 0, 12.5))
    add_box(bm_glass, uv_gl, tower_c, (16.0, 9.5, 9.0), rot_z=yaw0)
    add_box(bm_conc, uv_co, tower_c + Vector((0, 0, 4.8)), (18.5, 11.5, 0.9), rot_z=yaw0, uv_tile=4.0)
    add_box(bm_cyan, uv_c, tower_c - r0 * 4.85 + Vector((0, 0, 4.2)), (18.0, 0.2, 0.28), rot_z=yaw0)

    # C) 2 Architectural Spectator Grandstands (Start Straight Left & Fast Hairpin Exit)
    gs_spots = [(12, -1.0, 42.0), (240, 1.0, 36.0)]
    for idx, side, length in gs_spots:
        gp = b_pts[idx]
        gf = b_fwds[idx]
        gr = b_rights[idx]
        gyaw = math.atan2(gf.y, gf.x)
        base = gp + gr * (side * (HALF_W + 13.0))
        # Concrete substructure seated deep (-3.0m)
        add_box(bm_conc, uv_co, base + Vector((0, 0, 1.0)), (length, 13.0, 8.0), rot_z=gyaw, uv_tile=4.0)
        # 6 stepped seating tiers
        for tier in range(6):
            t_off = side * (-4.5 + tier * 1.65)
            t_z = 3.2 + tier * 1.15
            add_box(bm_seats, uv_se, base + gr * t_off + Vector((0, 0, t_z)), (length - 1.5, 1.45, 0.85), rot_z=gyaw)
        # Steel cantilever roof canopy + columns
        roof_c = base + Vector((0, 0, 12.6))
        add_box(bm_fascia, uv_f, roof_c, (length + 2.0, 15.0, 0.65), rot_z=gyaw)
        add_box(bm_gold, uv_g, roof_c - gr * (side * 7.55), (length + 2.0, 0.25, 0.35), rot_z=gyaw)
        for ci in range(-2, 3):
            col_p = base + gf * (ci * (length * 0.22)) + gr * (side * 5.8) + Vector((0, 0, 7.5))
            add_box(bm_steel, uv_s, col_p, (0.55, 0.55, 10.5), rot_z=gyaw)

    create_mesh_obj("Arch_Gantry_Steel", bm_steel, mat_truss, smooth=False)
    create_mesh_obj("Arch_Gantry_Fascia", bm_fascia, mat_fascia, smooth=False)
    create_mesh_obj("Arch_Accent_Gold", bm_gold, mat_neon_gold, smooth=False)
    create_mesh_obj("Arch_Accent_Cyan", bm_cyan, mat_neon_cyan, smooth=False)
    create_mesh_obj("Arch_Glass", bm_glass, mat_glass, smooth=False)
    create_mesh_obj("Arch_Concrete", bm_conc, mat_conc, smooth=False)
    create_mesh_obj("Arch_Grandstand_Seats", bm_seats, mat_seats, smooth=False)


def build_coastal_tunnel(b_pts, b_fwds, b_rights, b_dists):
    mat_tun_conc = make_pbr_mat(
        "AAA_Tunnel_Concrete",
        base_color=(0.30, 0.31, 0.33, 1.0),
        roughness=0.86,
        albedo_tex=r"street\sidewalk\Concrete034_1K-JPG_Color.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        tint_color=(0.45, 0.46, 0.50, 1.0),
    )
    mat_tun_led = make_pbr_mat(
        "AAA_Tunnel_LED",
        base_color=(1.0, 0.86, 0.58, 1.0),
        roughness=0.15,
        emission_color=(1.0, 0.82, 0.50, 1.0),
        emission_strength=5.0,
    )

    bm_tun = bmesh.new()
    uv_t = bm_tun.loops.layers.uv.new("UVMap")
    bm_led = bmesh.new()
    uv_l = bm_led.loops.layers.uv.new("UVMap")

    # Arch cross section (11 segments forming a real thick concrete vault)
    arch_r_in = HALF_W + 1.6
    arch_r_out = HALF_W + 3.4
    arch_h_in = 8.4
    arch_h_out = 10.2
    n_arc = 10

    tun_indices = [i for i in range(SAMPLES) if is_in_tunnel(i / float(SAMPLES))]
    for idx_pos in range(len(tun_indices) - 1):
        i = tun_indices[idx_pos]
        j = tun_indices[idx_pos + 1]
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        d0, d1 = b_dists[i], b_dists[j]

        for a in range(n_arc):
            th0 = math.pi * (a / float(n_arc))
            th1 = math.pi * ((a + 1) / float(n_arc))
            # Inner vault (faces inward toward road!)
            ix0 = -math.cos(th0) * arch_r_in
            iz0 = math.sin(th0) * arch_h_in
            ix1 = -math.cos(th1) * arch_r_in
            iz1 = math.sin(th1) * arch_h_in
            add_quad(
                bm_tun, uv_t, None,
                p0 + r0 * ix0 + Vector((0, 0, iz0)),
                p1 + r1 * ix0 + Vector((0, 0, iz0)),
                p1 + r1 * ix1 + Vector((0, 0, iz1)),
                p0 + r0 * ix1 + Vector((0, 0, iz1)),
                (a, d0 / 6.0), (a, d1 / 6.0), (a + 1, d1 / 6.0), (a + 1, d0 / 6.0),
            )
            # Outer concrete shell (faces outward!)
            ox0 = -math.cos(th0) * arch_r_out
            oz0 = math.sin(th0) * arch_h_out
            ox1 = -math.cos(th1) * arch_r_out
            oz1 = math.sin(th1) * arch_h_out
            add_quad(
                bm_tun, uv_t, None,
                p0 + r0 * ox0 + Vector((0, 0, oz0)),
                p0 + r0 * ox1 + Vector((0, 0, oz1)),
                p1 + r1 * ox1 + Vector((0, 0, oz1)),
                p1 + r1 * ox0 + Vector((0, 0, oz0)),
                (a, d0 / 6.0), (a + 1, d0 / 6.0), (a + 1, d1 / 6.0), (a, d1 / 6.0),
            )

        # Warm LED strip panels along ceiling every 2 segments
        if idx_pos % 2 == 0:
            for side in (-4.8, 4.8):
                a0 = p0 + r0 * (side - 0.35) + Vector((0, 0, arch_h_in - 0.65))
                b0 = p0 + r0 * (side + 0.35) + Vector((0, 0, arch_h_in - 0.65))
                a1 = p1 + r1 * (side - 0.35) + Vector((0, 0, arch_h_in - 0.65))
                b1 = p1 + r1 * (side + 0.35) + Vector((0, 0, arch_h_in - 0.65))
                add_quad(bm_led, uv_l, None, a0, a1, b1, b0, (0, 0), (0, 1), (1, 1), (1, 0))

    # Entrance & Exit concrete portal headers
    for end_i in (tun_indices[0], tun_indices[-1]):
        ep = b_pts[end_i]
        ef = b_fwds[end_i]
        er = b_rights[end_i]
        eyaw = math.atan2(ef.y, ef.x)
        add_box(bm_tun, uv_t, ep + Vector((0, 0, arch_h_out + 1.2)), (3.2, arch_r_out * 2.15, 3.4), rot_z=eyaw, uv_tile=4.0)
        for side in (-1.0, 1.0):
            add_box(bm_tun, uv_t, ep + er * (side * (arch_r_out + 1.5)) + Vector((0, 0, 4.5)), (4.0, 3.5, 13.0), rot_z=eyaw, uv_tile=4.0)

    create_mesh_obj("Tunnel_Concrete_Vault", bm_tun, mat_tun_conc, smooth=True)
    create_mesh_obj("Tunnel_LED_Strips", bm_led, mat_tun_led, smooth=False)


# ==============================================================================
# 4. REAL ARTIST-MODELED CITY SKYLINE (IMPORTING THE 5 REAL .GLB SKYSCRAPERS!)
# ==============================================================================
def import_glb_as_single_template(filepath, target_height=None, decimate_ratio=None):
    """Imports a .glb/.gltf file, joins all its meshes cleanly, normalizes its base to Z=0,
    optionally decimates, and returns the template mesh object (unlinked from scene)."""
    if not os.path.exists(filepath):
        print(f"[WARN] Missing GLB/GLTF: {filepath}")
        return None

    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=filepath)
    imported = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in imported if o.type == "MESH"]
    if not meshes:
        for o in imported:
            bpy.data.objects.remove(o, do_unlink=True)
        return None

    # Apply world transforms to all meshes and join them into one clean template
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active

    # Remove leftover empties/lights from the GLTF hierarchy
    for o in imported:
        if o != obj and o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)

    # Normalize pivot: center XY, ground Z_min = 0
    bbox = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    min_x = min(v.x for v in bbox); max_x = max(v.x for v in bbox)
    min_y = min(v.y for v in bbox); max_y = max(v.y for v in bbox)
    min_z = min(v.z for v in bbox); max_z = max(v.z for v in bbox)
    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    h = max(0.01, max_z - min_z)

    for v in obj.data.vertices:
        v.co.x -= cx
        v.co.y -= cy
        v.co.z -= min_z

    if target_height is not None:
        sc = target_height / h
        for v in obj.data.vertices:
            v.co *= sc

    if decimate_ratio is not None and decimate_ratio < 0.99:
        mod = obj.modifiers.new("Dec", "DECIMATE")
        mod.ratio = decimate_ratio
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)

    obj.data.update()
    # Unlink template from scene (we'll spawn linked instances or joined copies)
    bpy.context.collection.objects.unlink(obj)
    return obj


def build_real_city_skyline(b_pts, b_fwds, b_rights):
    city_defs = [
        ("modern-office-skyscraper.glb", 72.0, 0.72),
        ("modern-office-building.glb",   48.0, 0.72),
        ("city-block-corner-building.glb", 36.0, 0.72),
        ("brick-apartment-building.glb", 30.0, 0.72),
        ("new-york-city-building.glb",   56.0, 0.72),
    ]
    templates = []
    for fname, tgt_h, dec in city_defs:
        path = os.path.join(ASSETS_PRO, "city_glbs", fname)
        tmpl = import_glb_as_single_template(path, target_height=tgt_h, decimate_ratio=dec)
        if tmpl:
            templates.append(tmpl)
            print(f"[INFO] Loaded city GLB: {fname} ({len(tmpl.data.polygons)} tris)")

    if not templates:
        return

    # Place real artist-modeled buildings framing the Miami boulevard (zero overlap, 100% grounded!)
    placed = []  # (x, y, radius)
    mat_podium = make_pbr_mat(
        "AAA_City_Podium",
        base_color=(0.24, 0.24, 0.25, 1.0),
        roughness=0.86,
        albedo_tex=r"street\sidewalk\Concrete034_1K-JPG_Color.jpg",
        tint_color=(0.38, 0.38, 0.40, 1.0),
    )
    bm_podium = bmesh.new()
    uv_pod = bm_podium.loops.layers.uv.new("UVMap")

    # Group spawned instances per template so glTF exports shared mesh instancing (= 5 draw calls total!)
    count = 0
    for i in range(0, SAMPLES, 6):
        frac = i / float(SAMPLES)
        if is_in_tunnel(frac):
            continue
        p = b_pts[i]
        r = b_rights[i]
        f = b_fwds[i]
        yaw = math.atan2(f.y, f.x)

        for side in (-1.0, 1.0):
            # Keep ocean view open on the far west beachfront (x < -30 and side < 0)
            cand_dist = HALF_W + 28.0 + (i % 3) * 8.0
            pos = p + r * (side * cand_dist)
            if pos.x < -75.0:
                continue  # Leave Miami Beach open to the ocean!

            d_road, near_z = min_dist_to_road((pos.x, pos.y), b_pts, step=2)
            if d_road < HALF_W + 20.0:
                continue
            # Check overlap with previously placed buildings
            rad = 17.5
            if any((pos.x - px) ** 2 + (pos.y - py) ** 2 < (rad + pr) ** 2 for (px, py, pr) in placed):
                continue

            tmpl = templates[count % len(templates)]
            sc_z = 0.85 + (count % 4) * 0.16
            sc_xy = 0.90 + (count % 3) * 0.10

            inst = bpy.data.objects.new(f"Skyscraper_{count:02d}", tmpl.data)
            inst.location = Vector((pos.x, pos.y, near_z - 0.50))
            inst.rotation_euler = Euler((0.0, 0.0, yaw + (0.0 if side > 0 else math.pi)), "XYZ")
            inst.scale = Vector((sc_xy, sc_xy, sc_z))
            bpy.context.collection.objects.link(inst)

            # Grounded architectural concrete plaza podium under every building (-4m deep)
            add_box(bm_podium, uv_pod, Vector((pos.x, pos.y, near_z - 2.3)), (24.0 * sc_xy, 24.0 * sc_xy, 3.8), rot_z=yaw, uv_tile=5.0)
            placed.append((pos.x, pos.y, rad))
            count += 1

    # Second-row distant Miami Downtown skyline towers on the inland east side (+X) for epic horizon!
    skyline_spots = [
        (110.0, -40.0, 1.35), (145.0, 15.0, 1.50), (90.0, 45.0, 1.25),
        (305.0, -140.0, 1.45), (320.0, -50.0, 1.60), (295.0, 60.0, 1.40),
        (270.0, 170.0, 1.35), (170.0, 290.0, 1.40), (65.0, -280.0, 1.45),
        (185.0, -275.0, 1.55), (270.0, -230.0, 1.30),
    ]
    for sx, sy, ssc in skyline_spots:
        d_road, near_z = min_dist_to_road((sx, sy), b_pts, step=2)
        if d_road < HALF_W + 24.0:
            continue
        if any((sx - px) ** 2 + (sy - py) ** 2 < 28.0 ** 2 for (px, py, _) in placed):
            continue
        tmpl = templates[count % 2]  # Tallest modern glass skyscrapers
        inst = bpy.data.objects.new(f"SkylineTower_{count:02d}", tmpl.data)
        inst.location = Vector((sx, sy, near_z - 1.2))
        inst.rotation_euler = Euler((0.0, 0.0, (count * 0.7) % math.tau), "XYZ")
        inst.scale = Vector((ssc * 1.15, ssc * 1.15, ssc * 1.25))
        bpy.context.collection.objects.link(inst)
        placed.append((sx, sy, 22.0))
        count += 1

    create_mesh_obj("City_Building_Podiums", bm_podium, mat_podium, smooth=False)
    print(f"[INFO] Placed {count} real artist-modeled city buildings (instanced meshes!)")


# ==============================================================================
# 5. REAL POLYHAVEN PHOTOGRAMMETRIC TRACKSIDE PROPS & SCULPTED MIAMI PALMS
# ==============================================================================
def build_real_props_and_palms(b_pts, b_fwds, b_rights):
    # A) Import PolyHaven street_lamp_01 & concrete_road_barrier (instanced = 2 draw calls!)
    lamp_path = os.path.join(ASSETS_PRO, "props", "street_lamp_01", "street_lamp_01_1k.gltf")
    lamp_tmpl = import_glb_as_single_template(lamp_path, target_height=8.2, decimate_ratio=0.35)

    barrier_path = os.path.join(ASSETS_PRO, "props", "concrete_road_barrier", "concrete_road_barrier_1k.gltf")
    barrier_tmpl = import_glb_as_single_template(barrier_path, target_height=1.05, decimate_ratio=0.40)

    lamp_count = 0
    if lamp_tmpl:
        for i in range(4, SAMPLES, 9):
            if is_in_tunnel(i / float(SAMPLES)):
                continue
            p = b_pts[i]
            r = b_rights[i]
            f = b_fwds[i]
            yaw = math.atan2(f.y, f.x)
            for side in (-1.0, 1.0):
                pos = p + r * (side * (HALF_W + 2.4)) + Vector((0, 0, 0.18))
                inst = bpy.data.objects.new(f"StreetLamp_{lamp_count:03d}", lamp_tmpl.data)
                inst.location = pos
                # Face lamp arm inward over the boulevard
                inst.rotation_euler = Euler((0.0, 0.0, yaw + (math.pi * 0.5 if side > 0 else -math.pi * 0.5)), "XYZ")
                bpy.context.collection.objects.link(inst)
                lamp_count += 1

    bar_count = 0
    if barrier_tmpl:
        for i in range(0, SAMPLES, 4):
            if is_in_tunnel(i / float(SAMPLES)):
                continue
            f_prev = b_fwds[(i - 2) % SAMPLES]
            f_next = b_fwds[(i + 2) % SAMPLES]
            turn = Vector((f_prev.x, f_prev.y, 0.0)).normalized().cross(Vector((f_next.x, f_next.y, 0.0)).normalized()).z
            if abs(turn) < 0.075:
                continue
            out_side = 1.0 if turn > 0 else -1.0
            p = b_pts[i]
            r = b_rights[i]
            f = b_fwds[i]
            yaw = math.atan2(f.y, f.x)
            pos = p + r * (out_side * (HALF_W + 1.85)) + Vector((0, 0, 0.18))
            inst = bpy.data.objects.new(f"RoadBarrier_{bar_count:03d}", barrier_tmpl.data)
            inst.location = pos
            inst.rotation_euler = Euler((0.0, 0.0, yaw), "XYZ")
            inst.scale = Vector((1.25, 1.25, 1.10))
            bpy.context.collection.objects.link(inst)
            bar_count += 1

    print(f"[INFO] Placed {lamp_count} real PolyHaven streetlamps & {bar_count} real concrete barriers")

    # B) Sculpted Curved-Trunk Miami Royal Palm Trees (2 single joined meshes: trunks + fronds!)
    mat_trunk = make_pbr_mat("AAA_Palm_Trunk", base_color=(0.18, 0.14, 0.10, 1.0), roughness=0.92)
    mat_frond = make_pbr_mat("AAA_Palm_Fronds", base_color=(0.06, 0.18, 0.05, 1.0), roughness=0.62)
    mat_frond.use_backface_culling = False

    bm_trunks = bmesh.new(); uv_tr = bm_trunks.loops.layers.uv.new("UVMap")
    bm_fronds = bmesh.new(); uv_fr = bm_fronds.loops.layers.uv.new("UVMap")

    def add_palm(base_pos, height, lean_angle, lean_mag):
        segs = 8
        rings = 7
        prev_ring = None
        top_pos = base_pos
        for s in range(segs + 1):
            t = s / float(segs)
            z = t * height
            curve_off = (t * t) * lean_mag
            cx = base_pos.x + math.cos(lean_angle) * curve_off
            cy = base_pos.y + math.sin(lean_angle) * curve_off
            cz = base_pos.z + z
            top_pos = Vector((cx, cy, cz))
            rad = 0.36 * (1.0 - t * 0.56)
            ring = []
            for k in range(rings):
                ang = (k / float(rings)) * math.tau
                v = bm_trunks.verts.new(Vector((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad, cz)))
                ring.append(v)
            if prev_ring is not None:
                for k in range(rings):
                    kn = (k + 1) % rings
                    f = bm_trunks.faces.new((prev_ring[k], prev_ring[kn], ring[kn], ring[k]))
                    for loop in f.loops:
                        loop[uv_tr].uv = (k / float(rings), t)
            prev_ring = ring

        # 14 lush double-tier arching palm fronds (upper crown + drooping lower tier!)
        for tier, (n_fronds, lift, droop, scale_l) in enumerate([(8, 1.75, 1.65, 0.34), (6, 0.85, 2.35, 0.39)]):
            for fi in range(n_fronds):
                fang = (fi / float(n_fronds)) * math.tau + tier * 0.42 + (lean_angle * 0.3)
                dir_xy = Vector((math.cos(fang), math.sin(fang), 0.0))
                side_xy = Vector((-dir_xy.y, dir_xy.x, 0.0))
                f_len = height * scale_l
                p_prev_l = top_pos
                p_prev_r = top_pos
                for fs in range(1, 6):
                    ft = fs / 5.0
                    dist_out = ft * f_len
                    dz = math.sin(ft * math.pi * 0.72) * lift - (ft * ft) * droop
                    width = math.sin(ft * math.pi) * 0.72
                    center = top_pos + dir_xy * dist_out + Vector((0, 0, dz))
                    cur_l = center - side_xy * width - Vector((0, 0, 0.14 * ft))
                    cur_r = center + side_xy * width - Vector((0, 0, 0.14 * ft))
                    if fs > 1:
                        add_quad(bm_fronds, uv_fr, None, p_prev_l, p_prev_r, cur_r, cur_l, (0, 0), (1, 0), (1, 1), (0, 1))
                    else:
                        add_quad(bm_fronds, uv_fr, None, top_pos - side_xy * 0.10, top_pos + side_xy * 0.10, cur_r, cur_l, (0, 0), (1, 0), (1, 1), (0, 1))
                    p_prev_l, p_prev_r = cur_l, cur_r

    palm_count = 0
    for i in range(2, SAMPLES, 5):
        if is_in_tunnel(i / float(SAMPLES)):
            continue
        p = b_pts[i]
        r = b_rights[i]
        for side in (-1.0, 1.0):
            pos = p + r * (side * (HALF_W + 6.2 + (i % 3) * 1.8))
            d_road, near_z = min_dist_to_road((pos.x, pos.y), b_pts, step=2)
            if d_road < HALF_W + 4.8:
                continue
            pos.z = near_z - 0.55
            h = 9.5 + ((i * 7 + int(side + 2)) % 5) * 1.4
            lean_a = (i * 1.3 + side) % math.tau
            add_palm(pos, h, lean_a, 1.45)
            palm_count += 1

    create_mesh_obj("Nature_Miami_Palm_Trunks", bm_trunks, mat_trunk, smooth=True)
    create_mesh_obj("Nature_Miami_Palm_Fronds", bm_fronds, mat_frond, smooth=True)
    print(f"[INFO] Sculpted {palm_count} arched Miami royal palm trees (2 draw calls total!)")


# ==============================================================================
# MAIN BUILD & GLB EXPORT
# ==============================================================================
def main():
    print("=== APEX VELOCITY: BLENDER AAA MIAMI CIRCUIT BUILDER ===")
    clear_scene()
    b_pts, b_fwds, b_rights, b_dists, total_len = build_track_spline()
    print(f"[INFO] Spline built: {SAMPLES} rings, length={total_len:.1f}m")

    build_road_architecture(b_pts, b_fwds, b_rights, b_dists, total_len)
    build_coastal_terrain(b_pts)
    build_start_gantry_and_grandstands(b_pts, b_fwds, b_rights)
    build_coastal_tunnel(b_pts, b_fwds, b_rights, b_dists)
    build_real_city_skyline(b_pts, b_fwds, b_rights)
    build_real_props_and_palms(b_pts, b_fwds, b_rights)

    # Optimize VRAM & file size for 60 FPS on Android/Web/PC (cap textures to 1024px max!)
    for img in bpy.data.images:
        try:
            w, h = img.size[0], img.size[1]
            if w > 1024 or h > 1024:
                scale = 1024.0 / float(max(w, h))
                nw = max(256, int(w * scale))
                nh = max(256, int(h * scale))
                img.scale(nw, nh)
                print(f"[OPT] Resized texture {img.name}: {w}x{h} -> {nw}x{nh}")
        except Exception:
            pass

    # Export clean GLB (Y-up for Godot 4, JPEG textures for crisp size & fast GPU upload!)
    print(f"[INFO] Exporting GLB -> {OUT_GLB}")
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_jpeg_quality=76,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_attributes=True,
    )
    size_mb = os.path.getsize(OUT_GLB) / (1024.0 * 1024.0)
    print(f"=== SUCCESS! Exported {OUT_GLB} ({size_mb:.2f} MB) ===")


if __name__ == "__main__":
    main()
