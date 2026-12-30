"""
APEX VELOCITY: GRAND PRIX — TRUE TRIPLE-A Blender 5.3 Circuit Builder (v12.1.0)
Builds a photorealistic, high-density Miami Grand Prix street circuit ('Costa Dorada · Avenida'):
  - Crisp 3.6m-tiled PBR Race Asphalt (Color + Normal 1.45 + Roughness + tire groove & braking zone skidmarks)
  - Scuffed 3D FIA Apex Kerbs (fia_kerb_scuffed.jpg), crosswalks, FIA start grid boxes
  - Raised PBR Concrete Sidewalks + Armco double-beam galvanized guardrails + red/white corner chevrons
  - True Space-Frame Steel Truss FIA Start/Finish Gantry + 2 Sector Bridges with carbon/gold sponsor banners
  - Architectural Glass & Steel Grandstands with VIP skyboxes, aluminum mullions, and Stadium Floodlight Towers
  - Dense Downtown Miami Street Canyon (65+ real .glb buildings + reflective glass high-rises on paved urban plazas)
  - Real PolyHaven photogrammetric props (streetlamps, concrete barriers, lush shrub_02 planters, coastal boulders, parked cars)
  - Photorealistic Feathered Tropical Palm Trees (ringed palm_bark.jpg + alpha-cutout palm_frond_alpha.png leaflets!)
  - Coastal Mountain Tunnel with chamfered concrete portals & warm recessed LED strips

Run headless:
    blender --background --python build_miami_circuit_blender.py
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix, Euler

PROJ_ROOT = r"C:\Juegos\olimpiadas"
ASSETS_PRO = os.path.join(PROJ_ROOT, "assets_pro")
OUT_DIR = os.path.join(ASSETS_PRO, "tracks")
OUT_GLB = os.path.join(OUT_DIR, "miami_blender_aaa.glb")
os.makedirs(OUT_DIR, exist_ok=True)

ROAD_WIDTH = 19.0
HALF_W = ROAD_WIDTH * 0.5
SAMPLES = 280

random.seed(42)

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
    return Vector((gx, -gz, gy))


def build_track_spline():
    n = len(GODOT_PTS)
    pts_g = [Vector(p) for p in GODOT_PTS]
    handles_in, handles_out = [], []
    for i in range(n):
        p_prev = pts_g[(i - 1 + n) % n]
        p_curr = pts_g[i]
        p_next = pts_g[(i + 1) % n]
        tangent = (p_next - p_prev).normalized()
        hlen = min((p_curr - p_prev).length, (p_curr - p_next).length) * 0.34
        handles_in.append(-tangent * hlen)
        handles_out.append(tangent * hlen)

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

    cum = [0.0]
    for i in range(1, len(dense)):
        cum.append(cum[-1] + (dense[i] - dense[i - 1]).length)
    total_len = cum[-1] + (dense[0] - dense[-1]).length

    def sample_at_dist(d):
        d = d % total_len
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

    b_pts, b_fwds, b_rights, b_dists = [], [], [], []
    for i in range(SAMPLES):
        d = (i / float(SAMPLES)) * total_len
        p = sample_at_dist(d)
        p_next = sample_at_dist(d + 1.5)
        fwd = (p_next - p).normalized()
        right = fwd.cross(Vector((0.0, 0.0, 1.0))).normalized()
        b_pts.append(p)
        b_fwds.append(fwd)
        b_rights.append(right)
        b_dists.append(d)

    return b_pts, b_fwds, b_rights, b_dists, total_len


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
    normal_strength=1.0,
    rough_tex=None,
    uv_scale=(1.0, 1.0),
    tint_color=None,
    use_vcol=False,
    alpha_cutout=False,
    double_sided=False,
    emission_color=None,
    emission_strength=0.0,
    emission_tex=None,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    if double_sided:
        mat.use_backface_culling = False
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

    mapping = None
    if albedo_tex or normal_tex or rough_tex or emission_tex:
        tc = nodes.new("ShaderNodeTexCoord")
        mapping = nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        links.new(tc.outputs["UV"], mapping.inputs["Vector"])

    color_out = None
    albedo_node = None
    if albedo_tex:
        img = load_image(albedo_tex, "sRGB")
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = img
            links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
            color_out = tex.outputs["Color"]
            albedo_node = tex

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

    if alpha_cutout and albedo_node is not None:
        links.new(albedo_node.outputs["Alpha"], bsdf.inputs["Alpha"])
        try:
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.45
        except Exception:
            pass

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
            nrm.inputs["Strength"].default_value = normal_strength
            links.new(tex.outputs["Color"], nrm.inputs["Color"])
            links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_tex and emission_strength > 0.0:
        img = load_image(emission_tex, "sRGB")
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = img
            links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
            links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    elif emission_color and emission_strength > 0.0:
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
    for loop, uv, col in zip(face.loops, (uv0, uv1, uv2, uv3), (c0, c1, c2, c3)):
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


def add_strut(bm, uv_layer, p_a, p_b, thickness=0.18):
    """Adds a real 3D steel beam/strut connecting any two 3D points p_a -> p_b."""
    diff = p_b - p_a
    length = diff.length
    if length < 1e-4:
        return
    mid = 0.5 * (p_a + p_b)
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    mat = Matrix.Translation(mid) @ quat.to_matrix().to_4x4() @ Matrix.Diagonal((thickness, thickness, length, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            for loop in f.loops:
                loop[uv_layer].uv = (0.5, 0.5)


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
# 1. HYPER-DETAILED PBR RACE ASPHALT, SCUFFED FIA KERBS & ARMCO GUARDRAILS
# ==============================================================================
def build_road_architecture(b_pts, b_fwds, b_rights, b_dists, total_len):
    mat_asphalt = make_pbr_mat(
        "AAA_Asphalt",
        base_color=(0.075, 0.078, 0.085, 1.0),
        roughness=0.58,
        albedo_tex=r"asphalt\Asphalt025C_1K-JPG_Color.jpg",
        normal_tex=r"asphalt\Asphalt025C_1K-JPG_NormalGL.jpg",
        normal_strength=1.55,
        rough_tex=r"asphalt\Asphalt025C_1K-JPG_Roughness.jpg",
        tint_color=(0.24, 0.245, 0.26, 1.0),
        use_vcol=True,
    )
    mat_sidewalk = make_pbr_mat(
        "AAA_Sidewalk",
        base_color=(0.30, 0.30, 0.30, 1.0),
        roughness=0.86,
        albedo_tex=r"street\sidewalk\Concrete034_1K-JPG_Color.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        normal_strength=1.15,
        rough_tex=r"street\sidewalk\Concrete034_1K-JPG_Roughness.jpg",
        tint_color=(0.40, 0.39, 0.38, 1.0),
        use_vcol=True,
    )
    mat_paint_white = make_pbr_mat("AAA_RoadPaint_White", base_color=(0.74, 0.75, 0.76, 1.0), roughness=0.50)
    mat_paint_yellow = make_pbr_mat("AAA_RoadPaint_Yellow", base_color=(0.82, 0.56, 0.06, 1.0), roughness=0.50)
    mat_kerb = make_pbr_mat(
        "AAA_FIA_Kerb_Scuffed",
        base_color=(0.85, 0.85, 0.85, 1.0),
        roughness=0.62,
        albedo_tex=r"tracks\textures\fia_kerb_scuffed.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        normal_strength=0.90,
    )
    mat_steel = make_pbr_mat("AAA_Armco_Steel", base_color=(0.40, 0.42, 0.46, 1.0), roughness=0.32, metallic=0.88)
    mat_concrete_dark = make_pbr_mat("AAA_Concrete_Wall", base_color=(0.20, 0.20, 0.22, 1.0), roughness=0.88)
    mat_chevron_red = make_pbr_mat("AAA_Chevron_Red", base_color=(0.72, 0.08, 0.08, 1.0), roughness=0.40, emission_color=(0.6, 0.05, 0.05, 1.0), emission_strength=0.4)

    # Precompute curvature for dark rubber braking zones before corners!
    curvatures = []
    for i in range(SAMPLES):
        f_prev = b_fwds[(i - 2) % SAMPLES]
        f_next = b_fwds[(i + 2) % SAMPLES]
        turn = Vector((f_prev.x, f_prev.y, 0.0)).normalized().cross(Vector((f_next.x, f_next.y, 0.0)).normalized()).z
        curvatures.append(turn)

    # A) Multi-strip cambered asphalt with crisp 3.6m UV tiling + dark rubber braking zones + curb AO
    bm_road = bmesh.new()
    uv_r = bm_road.loops.layers.uv.new("UVMap")
    col_r = bm_road.loops.layers.color.new("Col")

    lanes = [
        (-HALF_W,       0.04, 0.50),  # Deep curb gutter AO
        (-HALF_W + 1.3, 0.06, 0.92),
        (-4.5,          0.075, 0.72), # Left rubberized tire groove
        ( 0.0,          0.085, 0.94), # Crown
        ( 4.5,          0.075, 0.72), # Right rubberized tire groove
        ( HALF_W - 1.3, 0.06, 0.92),
        ( HALF_W,       0.04, 0.50),  # Deep curb gutter AO
    ]

    for i in range(SAMPLES):
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        d0 = b_dists[i]
        d1 = total_len if j == 0 else b_dists[j]
        # Crisp 3.8m real-world asphalt grain tiling!
        v0_uv = d0 / 3.8
        v1_uv = d1 / 3.8
        # Braking zone rubber darkening just before sharp turns
        brake0 = 0.72 if abs(curvatures[(i + 4) % SAMPLES]) > 0.065 else 1.0
        brake1 = 0.72 if abs(curvatures[(j + 4) % SAMPLES]) > 0.065 else 1.0

        for k in range(len(lanes) - 1):
            xA, zA, aoA = lanes[k]
            xB, zB, aoB = lanes[k + 1]
            uA = (xA + HALF_W) / 3.8
            uB = (xB + HALF_W) / 3.8
            cA0 = (aoA * brake0, aoA * brake0, aoA * brake0, 1.0)
            cB0 = (aoB * brake0, aoB * brake0, aoB * brake0, 1.0)
            cA1 = (aoA * brake1, aoA * brake1, aoA * brake1, 1.0)
            cB1 = (aoB * brake1, aoB * brake1, aoB * brake1, 1.0)
            a0 = p0 + r0 * xA + Vector((0, 0, zA))
            b0 = p0 + r0 * xB + Vector((0, 0, zB))
            a1 = p1 + r1 * xA + Vector((0, 0, zA))
            b1 = p1 + r1 * xB + Vector((0, 0, zB))
            add_quad(bm_road, uv_r, col_r, a0, b0, b1, a1, (uA, v0_uv), (uB, v0_uv), (uB, v1_uv), (uA, v1_uv), cA0, cB0, cB1, cA1)

    create_mesh_obj("Road_Asphalt", bm_road, mat_asphalt, smooth=True)

    # B) FIA Track Lines, Double Yellow Center, Checkered Start Line, Starting Grid Boxes & Crosswalks
    bm_white = bmesh.new(); uv_w = bm_white.loops.layers.uv.new("UVMap")
    bm_yellow = bmesh.new(); uv_y = bm_yellow.loops.layers.uv.new("UVMap")

    for i in range(SAMPLES):
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        for side in (-1.0, 1.0):
            lat_in = side * (HALF_W - 0.90)
            lat_out = side * (HALF_W - 0.62)
            a0 = p0 + r0 * min(lat_in, lat_out) + Vector((0, 0, 0.088))
            b0 = p0 + r0 * max(lat_in, lat_out) + Vector((0, 0, 0.088))
            a1 = p1 + r1 * min(lat_in, lat_out) + Vector((0, 0, 0.088))
            b1 = p1 + r1 * max(lat_in, lat_out) + Vector((0, 0, 0.088))
            add_quad(bm_white, uv_w, None, a0, b0, b1, a1, (0, 0), (1, 0), (1, 1), (0, 1))

        if i > 8 and i < SAMPLES - 8 and (i % 3 != 0):
            for offs in (-0.22, 0.22):
                a0 = p0 + r0 * (offs - 0.08) + Vector((0, 0, 0.095))
                b0 = p0 + r0 * (offs + 0.08) + Vector((0, 0, 0.095))
                a1 = p1 + r1 * (offs - 0.08) + Vector((0, 0, 0.095))
                b1 = p1 + r1 * (offs + 0.08) + Vector((0, 0, 0.095))
                add_quad(bm_yellow, uv_y, None, a0, b0, b1, a1, (0, 0), (1, 0), (1, 1), (0, 1))

        # Urban Pedestrian Zebra Crosswalks at iconic boulevard spots
        if i in (24, 145, 225):
            f_cw = b_fwds[i]
            for bar in range(-7, 8):
                bx = bar * 1.15
                v0 = p0 + r0 * (bx - 0.28) - f_cw * 1.8 + Vector((0, 0, 0.098))
                v1 = p0 + r0 * (bx + 0.28) - f_cw * 1.8 + Vector((0, 0, 0.098))
                v2 = p0 + r0 * (bx + 0.28) + f_cw * 1.8 + Vector((0, 0, 0.098))
                v3 = p0 + r0 * (bx - 0.28) + f_cw * 1.8 + Vector((0, 0, 0.098))
                add_quad(bm_white, uv_w, None, v0, v1, v2, v3, (0, 0), (1, 0), (1, 1), (0, 1))

    # Checkered Start/Finish Line + 6 FIA Pole Grid Boxes behind s = 0
    p_sf, f_sf, r_sf = b_pts[0], b_fwds[0], b_rights[0]
    sq_w = ROAD_WIDTH / 16.0
    for row in range(2):
        for col_i in range(16):
            if (row + col_i) % 2 == 0:
                x0 = -HALF_W + col_i * sq_w
                x1 = x0 + sq_w
                y0 = -1.2 + row * 1.2
                y1 = y0 + 1.2
                add_quad(
                    bm_white, uv_w, None,
                    p_sf + r_sf * x0 + f_sf * y0 + Vector((0, 0, 0.10)),
                    p_sf + r_sf * x1 + f_sf * y0 + Vector((0, 0, 0.10)),
                    p_sf + r_sf * x1 + f_sf * y1 + Vector((0, 0, 0.10)),
                    p_sf + r_sf * x0 + f_sf * y1 + Vector((0, 0, 0.10)),
                    (0, 0), (1, 0), (1, 1), (0, 1),
                )
    for slot in range(6):
        sx = -3.4 if (slot % 2 == 0) else 3.4
        sy = -7.5 - slot * 5.2
        c_slot = p_sf + r_sf * sx + f_sf * sy + Vector((0, 0, 0.098))
        # Front bar + side wings of FIA starting grid bracket
        add_quad(bm_white, uv_w, None, c_slot - r_sf * 1.6, c_slot + r_sf * 1.6, c_slot + r_sf * 1.6 + f_sf * 0.28, c_slot - r_sf * 1.6 + f_sf * 0.28, (0, 0), (1, 0), (1, 1), (0, 1))
        for ws in (-1.5, 1.5):
            add_quad(bm_white, uv_w, None, c_slot + r_sf * (ws - 0.12) - f_sf * 1.6, c_slot + r_sf * (ws + 0.12) - f_sf * 1.6, c_slot + r_sf * (ws + 0.12), c_slot + r_sf * (ws - 0.12), (0, 0), (1, 0), (1, 1), (0, 1))

    create_mesh_obj("Road_Markings_White", bm_white, mat_paint_white, smooth=False)
    create_mesh_obj("Road_Markings_Yellow", bm_yellow, mat_paint_yellow, smooth=False)

    # C) Raised PBR Concrete Sidewalks + Grounded Embankment Skirt
    bm_sw = bmesh.new(); uv_sw = bm_sw.loops.layers.uv.new("UVMap"); col_sw = bm_sw.loops.layers.color.new("Col")
    sw_prof = [
        (0.00,  0.02, (0.42, 0.42, 0.44, 1.0)),
        (0.14,  0.22, (0.82, 0.82, 0.84, 1.0)),
        (0.45,  0.23, (0.90, 0.90, 0.92, 1.0)),
        (4.00,  0.21, (0.82, 0.82, 0.84, 1.0)),
        (4.60, -0.35, (0.60, 0.60, 0.62, 1.0)),
        (5.00, -4.50, (0.38, 0.38, 0.40, 1.0)),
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
                    add_quad(bm_sw, uv_sw, col_sw, a0, b0, b1, a1, (oA / 2.5, d0 / 3.5), (oB / 2.5, d0 / 3.5), (oB / 2.5, d1 / 3.5), (oA / 2.5, d1 / 3.5), cA, cB, cB, cA)
                else:
                    add_quad(bm_sw, uv_sw, col_sw, b0, a0, a1, b1, (oB / 2.5, d0 / 3.5), (oA / 2.5, d0 / 3.5), (oA / 2.5, d1 / 3.5), (oB / 2.5, d1 / 3.5), cB, cA, cA, cB)
    create_mesh_obj("Road_Sidewalks_Embankment", bm_sw, mat_sidewalk, smooth=False)

    # D) Scuffed 3D FIA Apex Kerbs (single textured mesh!)
    bm_k = bmesh.new(); uv_k = bm_k.loops.layers.uv.new("UVMap")
    for i in range(SAMPLES):
        if is_in_tunnel(i / float(SAMPLES)):
            continue
        turn = curvatures[i]
        if abs(turn) < 0.042:
            continue
        sides = [-1.0 if turn > 0 else 1.0]
        if abs(turn) > 0.08:
            sides.append(-sides[0])
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        d0 = b_dists[i]
        d1 = total_len if j == 0 else b_dists[j]
        for side in sides:
            prof = [(HALF_W - 1.20, 0.06), (HALF_W - 0.96, 0.19), (HALF_W - 0.12, 0.22), (HALF_W + 0.05, 0.06)]
            for k in range(len(prof) - 1):
                oA, zA = prof[k]
                oB, zB = prof[k + 1]
                a0 = p0 + r0 * (side * oA) + Vector((0, 0, zA))
                b0 = p0 + r0 * (side * oB) + Vector((0, 0, zB))
                a1 = p1 + r1 * (side * oA) + Vector((0, 0, zA))
                b1 = p1 + r1 * (side * oB) + Vector((0, 0, zB))
                uA = k / 3.0; uB = (k + 1) / 3.0
                if side > 0:
                    add_quad(bm_k, uv_k, None, a0, b0, b1, a1, (uA, d0 / 4.2), (uB, d0 / 4.2), (uB, d1 / 4.2), (uA, d1 / 4.2))
                else:
                    add_quad(bm_k, uv_k, None, b0, a0, a1, b1, (uB, d0 / 4.2), (uA, d0 / 4.2), (uA, d1 / 4.2), (uB, d1 / 4.2))
    create_mesh_obj("Road_Kerbs_FIA", bm_k, mat_kerb, smooth=False)

    # E) Metallic W-Beam Armco Guardrails + Corner Red/White Reflective Chevrons
    bm_armco = bmesh.new(); uv_armco = bm_armco.loops.layers.uv.new("UVMap")
    bm_posts = bmesh.new(); uv_posts = bm_posts.loops.layers.uv.new("UVMap")
    bm_chev = bmesh.new(); uv_chev = bm_chev.loops.layers.uv.new("UVMap")

    for i in range(SAMPLES):
        if is_in_tunnel(i / float(SAMPLES)):
            continue
        j = (i + 1) % SAMPLES
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        yaw = math.atan2(b_fwds[i].y, b_fwds[i].x)
        for side in (-1.0, 1.0):
            lat = side * (HALF_W + 0.85)
            rail_p = [(0.0, 0.42), (-0.09 * side, 0.56), (0.0, 0.70), (-0.09 * side, 0.84), (0.0, 0.96)]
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
            if i % 2 == 0:
                add_box(bm_posts, uv_posts, p0 + r0 * (lat + 0.10 * side) + Vector((0, 0, 0.55)), (0.12, 0.12, 0.95), rot_z=yaw)

        # High-visibility corner chevron marker boards on outside of sharp turns
        if abs(curvatures[i]) > 0.085 and (i % 3 == 0):
            out_s = 1.0 if curvatures[i] > 0 else -1.0
            cp = p0 + r0 * (out_s * (HALF_W + 1.45)) + Vector((0, 0, 1.55))
            add_box(bm_posts, uv_posts, cp - Vector((0, 0, 0.75)), (0.12, 0.12, 1.6), rot_z=yaw)
            add_box(bm_chev, uv_chev, cp, (1.4, 0.10, 0.85), rot_z=yaw)

    create_mesh_obj("Road_Armco_Rails", bm_armco, mat_steel, smooth=False)
    create_mesh_obj("Road_Armco_Posts", bm_posts, mat_concrete_dark, smooth=False)
    create_mesh_obj("Road_Corner_Chevrons", bm_chev, mat_chevron_red, smooth=False)


# ==============================================================================
# 2. CONTINUOUS PAVED URBAN PLAZA + SCULPTED MIAMI BEACH & HILLS TERRAIN
# ==============================================================================
def build_coastal_terrain_and_plaza(b_pts):
    # A) Continuous Dark Urban Granite/Concrete Downtown Plaza Deck (kills the "buildings on green lawn" toy look!)
    mat_plaza = make_pbr_mat(
        "AAA_Urban_Plaza",
        base_color=(0.30, 0.31, 0.34, 1.0),
        roughness=0.82,
        albedo_tex=r"tracks\textures\plaza_paver.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        normal_strength=0.95,
        use_vcol=True,
    )
    mat_terrain = make_pbr_mat(
        "AAA_Coastal_Terrain",
        base_color=(0.42, 0.46, 0.36, 1.0),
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

    verts, cols, uvs = [], [], []
    for iy in range(gy_n + 1):
        fy = iy / float(gy_n)
        wy = y_min + (y_max - y_min) * fy
        for ix in range(gx_n + 1):
            fx = ix / float(gx_n)
            wx = x_min + (x_max - x_min) * fx
            min_d, near_z = min_dist_to_road((wx, wy), b_pts, step=2)

            n1 = math.sin(wx * 0.011 + wy * 0.008) * 0.55 + math.cos(wx * 0.022 - wy * 0.017) * 0.45
            n2 = math.sin(wx * 0.045 - wy * 0.038) * 0.30
            inland = smoothstep(255.0, 560.0, wx)
            beach = smoothstep(-85.0, -330.0, wx)

            raw_z = -0.32 + inland * (10.0 + (n1 + n2) * 20.0) + max(0.0, n1) * 1.4 - beach * 1.85
            road_blend = smoothstep(14.0, 40.0, min_d)
            z = (near_z - 0.52) * (1.0 - road_blend) + raw_z * road_blend
            if min_d < 19.5:
                z = min(z, near_z - 0.48)

            c_grass = Vector((0.16, 0.25, 0.12))
            c_hill = Vector((0.12, 0.19, 0.10))
            c_sand = Vector((0.64, 0.54, 0.36))
            c_rock = Vector((0.26, 0.25, 0.24))
            vc = c_grass.lerp(c_hill, inland * 0.85)
            vc = vc.lerp(c_rock, max(0.0, (z - 12.0) / 16.0) * 0.65)
            vc = vc.lerp(c_sand, beach)
            ao = 0.40 + 0.60 * smoothstep(10.0, 30.0, min_d)
            vc *= ao

            verts.append(Vector((wx, wy, z)))
            cols.append((vc.x, vc.y, vc.z, 1.0))
            uvs.append((fx * 64.0, fy * 64.0))

    bm_ter = bmesh.new(); uv_t = bm_ter.loops.layers.uv.new("UVMap"); col_t = bm_ter.loops.layers.color.new("Col")
    bm_plz = bmesh.new(); uv_p = bm_plz.loops.layers.uv.new("UVMap"); col_p = bm_plz.loops.layers.color.new("Col")
    v_ter = [bm_ter.verts.new(v) for v in verts]
    v_plz = [bm_plz.verts.new(v + Vector((0, 0, 0.04))) for v in verts]

    for iy in range(gy_n):
        for ix in range(gx_n):
            i00 = iy * (gx_n + 1) + ix
            i10 = i00 + 1
            i01 = i00 + (gx_n + 1)
            i11 = i01 + 1
            cx = verts[i00].x
            cy = verts[i00].y
            # Downtown urban zone gets real paved concrete/granite city plazas!
            if -65.0 <= cx <= 275.0 and -260.0 <= cy <= 260.0:
                f = bm_plz.faces.new((v_plz[i00], v_plz[i10], v_plz[i11], v_plz[i01]))
                for loop, idx in zip(f.loops, (i00, i10, i11, i01)):
                    loop[uv_p].uv = (verts[idx].x / 8.0, verts[idx].y / 8.0)
                    # Darker urban AO near road edges
                    d_r, _ = min_dist_to_road((verts[idx].x, verts[idx].y), b_pts, step=4)
                    ao_u = 0.55 + 0.45 * smoothstep(11.0, 26.0, d_r)
                    loop[col_p] = (ao_u, ao_u, ao_u, 1.0)
            else:
                f = bm_ter.faces.new((v_ter[i00], v_ter[i10], v_ter[i11], v_ter[i01]))
                for loop, idx in zip(f.loops, (i00, i10, i11, i01)):
                    loop[uv_t].uv = uvs[idx]
                    loop[col_t] = cols[idx]

    create_mesh_obj("Terrain_Coastal_Miami", bm_ter, mat_terrain, smooth=True)
    create_mesh_obj("Terrain_Urban_Plaza", bm_plz, mat_plaza, smooth=True)


# ==============================================================================
# 3. TRUE ARCHITECTURAL SPACE-FRAME GANTRIES, VIP GRANDSTANDS & FLOODLIGHTS
# ==============================================================================
def build_aaa_race_architecture(b_pts, b_fwds, b_rights):
    mat_steel = make_pbr_mat("AAA_Truss_Steel", base_color=(0.12, 0.13, 0.16, 1.0), roughness=0.32, metallic=0.88)
    mat_banner = make_pbr_mat(
        "AAA_Sponsor_Banner",
        base_color=(0.95, 0.95, 0.95, 1.0),
        roughness=0.32,
        albedo_tex=r"tracks\textures\fia_sponsor_banner.png",
        emission_tex=r"tracks\textures\fia_sponsor_banner.png",
        emission_strength=0.45,
    )
    mat_led_warm = make_pbr_mat("AAA_Floodlight_LED", base_color=(1.0, 0.96, 0.88, 1.0), roughness=0.1, emission_color=(1.0, 0.94, 0.82, 1.0), emission_strength=6.5)
    mat_led_gold = make_pbr_mat("AAA_Accent_Gold", base_color=(1.0, 0.72, 0.10, 1.0), roughness=0.2, emission_color=(1.0, 0.68, 0.08, 1.0), emission_strength=3.8)
    mat_glass = make_pbr_mat("AAA_VIP_Glass", base_color=(0.04, 0.09, 0.15, 1.0), roughness=0.05, metallic=0.88)
    mat_conc = make_pbr_mat(
        "AAA_Arch_Concrete",
        base_color=(0.30, 0.30, 0.30, 1.0),
        roughness=0.86,
        albedo_tex=r"street\sidewalk\Concrete034_1K-JPG_Color.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        normal_strength=1.1,
        tint_color=(0.42, 0.42, 0.42, 1.0),
    )
    mat_seats = make_pbr_mat("AAA_Grandstand_Seats", base_color=(0.34, 0.06, 0.08, 1.0), roughness=0.58)

    bm_steel = bmesh.new(); uv_s = bm_steel.loops.layers.uv.new("UVMap")
    bm_ban = bmesh.new(); uv_b = bm_ban.loops.layers.uv.new("UVMap")
    bm_led = bmesh.new(); uv_l = bm_led.loops.layers.uv.new("UVMap")
    bm_gold = bmesh.new(); uv_g = bm_gold.loops.layers.uv.new("UVMap")
    bm_glass = bmesh.new(); uv_gl = bm_glass.loops.layers.uv.new("UVMap")
    bm_conc = bmesh.new(); uv_co = bm_conc.loops.layers.uv.new("UVMap")
    bm_seats = bmesh.new(); uv_se = bm_seats.loops.layers.uv.new("UVMap")

    def add_banner_quad(center, right_v, normal_v, width, height):
        hw = width * 0.5
        hh = height * 0.5
        up_v = Vector((0, 0, 1))
        v0 = center - right_v * hw - up_v * hh
        v1 = center + right_v * hw - up_v * hh
        v2 = center + right_v * hw + up_v * hh
        v3 = center - right_v * hw + up_v * hh
        add_quad(bm_ban, uv_b, None, v0, v1, v2, v3, (0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))

    # A) REAL SPACE-FRAME STEEL TRUSS FIA START/FINISH GANTRY + 2 SECTOR OVERHEAD BRIDGES!
    for g_idx in (0, 82, 196):
        p0, f0, r0 = b_pts[g_idx], b_fwds[g_idx], b_rights[g_idx]
        yaw0 = math.atan2(f0.y, f0.x)
        half_span = HALF_W + 3.0

        # Twin latticed steel tower piers seated in concrete footings
        for side in (-1.0, 1.0):
            base = p0 + r0 * (side * half_span)
            add_box(bm_conc, uv_co, base + Vector((0, 0, 0.4)), (2.6, 2.2, 4.4), rot_z=yaw0, uv_tile=3.0)
            # 4 vertical corner columns + diagonal X-bracing per pier!
            corners = [(-0.8, -0.7), (0.8, -0.7), (0.8, 0.7), (-0.8, 0.7)]
            for cx, cy in corners:
                c_bot = base + f0 * cx + r0 * cy + Vector((0, 0, 2.2))
                c_top = base + f0 * cx + r0 * cy + Vector((0, 0, 11.4))
                add_strut(bm_steel, uv_s, c_bot, c_top, 0.22)
            for lvl in range(3):
                z0 = 2.6 + lvl * 2.8
                z1 = z0 + 2.8
                p_fl0 = base - f0 * 0.8 - r0 * 0.7 + Vector((0, 0, z0))
                p_fr1 = base - f0 * 0.8 + r0 * 0.7 + Vector((0, 0, z1))
                p_fr0 = base - f0 * 0.8 + r0 * 0.7 + Vector((0, 0, z0))
                p_fl1 = base - f0 * 0.8 - r0 * 0.7 + Vector((0, 0, z1))
                add_strut(bm_steel, uv_s, p_fl0, p_fr1, 0.14)
                add_strut(bm_steel, uv_s, p_fr0, p_fl1, 0.14)

        # Overhead 3D space-frame steel truss spanning the road!
        n_bays = 10
        z_bot, z_top = 8.4, 11.2
        for bi in range(n_bays):
            t0 = -1.0 + 2.0 * (bi / float(n_bays))
            t1 = -1.0 + 2.0 * ((bi + 1) / float(n_bays))
            for f_off in (-1.0, 1.0):
                a_bot = p0 + r0 * (t0 * half_span) + f0 * f_off + Vector((0, 0, z_bot))
                b_bot = p0 + r0 * (t1 * half_span) + f0 * f_off + Vector((0, 0, z_bot))
                a_top = p0 + r0 * (t0 * half_span) + f0 * f_off + Vector((0, 0, z_top))
                b_top = p0 + r0 * (t1 * half_span) + f0 * f_off + Vector((0, 0, z_top))
                add_strut(bm_steel, uv_s, a_bot, b_bot, 0.20)
                add_strut(bm_steel, uv_s, a_top, b_top, 0.20)
                add_strut(bm_steel, uv_s, a_bot, a_top, 0.15)
                add_strut(bm_steel, uv_s, a_bot, b_top, 0.14)

        # High-contrast APEX VELOCITY carbon/gold banner panels mounted on front & rear of truss
        add_banner_quad(p0 - f0 * 1.15 + Vector((0, 0, 9.8)), r0, -f0, half_span * 1.92, 2.55)
        add_banner_quad(p0 + f0 * 1.15 + Vector((0, 0, 9.8)), -r0, f0, half_span * 1.92, 2.55)

        if g_idx == 0:
            # 4 FIA Start Light Pods hanging cleanly under start gantry
            for li in range(4):
                pod = p0 + r0 * ((li - 1.5) * 2.1) - f0 * 0.9 + Vector((0, 0, 7.85))
                add_box(bm_steel, uv_s, pod, (0.45, 0.85, 1.15), rot_z=yaw0)

    # B) ARCHITECTURAL GLASS & STEEL HOSPITALITY GRANDSTANDS (ZERO flat boxes!)
    gs_spots = [(11, -1.0, 44.0), (242, 1.0, 38.0)]
    for idx, side, length in gs_spots:
        gp, gf, gr = b_pts[idx], b_fwds[idx], b_rights[idx]
        gyaw = math.atan2(gf.y, gf.x)
        base = gp + gr * (side * (HALF_W + 13.5))
        # Dark textured concrete substructure + trackside sponsor banner wall
        add_box(bm_conc, uv_co, base + Vector((0, 0, 0.6)), (length, 13.5, 6.2), rot_z=gyaw, uv_tile=3.5)
        add_banner_quad(base - gr * (side * 6.9) + Vector((0, 0, 2.1)), -gf if side > 0 else gf, -gr * side, length - 1.0, 2.4)

        # 7 dark-crimson stepped contoured spectator tiers
        for tier in range(7):
            t_off = side * (-5.2 + tier * 1.55)
            t_z = 3.2 + tier * 1.05
            add_box(bm_conc, uv_co, base + gr * t_off + Vector((0, 0, t_z - 0.25)), (length - 0.8, 1.50, 0.45), rot_z=gyaw, uv_tile=3.0)
            add_box(bm_seats, uv_se, base + gr * (t_off + side * 0.15) + Vector((0, 0, t_z + 0.18)), (length - 1.6, 0.95, 0.48), rot_z=gyaw)

        # Elevated Glass VIP Hospitality Skybox at the rear of the grandstand with aluminum mullions!
        vip_c = base + gr * (side * 5.4) + Vector((0, 0, 12.2))
        add_box(bm_glass, uv_gl, vip_c, (length - 2.0, 4.2, 3.8), rot_z=gyaw)
        for mi in range(-5, 6):
            mp = vip_c + gf * (mi * (length * 0.088)) - gr * (side * 2.15)
            add_box(bm_steel, uv_s, mp, (0.22, 0.22, 4.0), rot_z=gyaw)

        # Cantilevered Curved Steel Roof Trusses + Slim Metallic Canopy + Under-Canopy LED Strip
        roof_c = base + Vector((0, 0, 15.0))
        add_box(bm_steel, uv_s, roof_c, (length + 2.4, 16.0, 0.45), rot_z=gyaw)
        add_box(bm_gold, uv_g, roof_c - gr * (side * 8.05), (length + 2.4, 0.20, 0.28), rot_z=gyaw)
        for ci in range(-3, 4):
            cx_off = ci * (length * 0.15)
            col_bot = base + gf * cx_off + gr * (side * 6.4) + Vector((0, 0, 3.0))
            col_top = base + gf * cx_off + gr * (side * 6.4) + Vector((0, 0, 14.8))
            cant_tip = base + gf * cx_off - gr * (side * 7.6) + Vector((0, 0, 14.7))
            add_strut(bm_steel, uv_s, col_bot, col_top, 0.42)
            add_strut(bm_steel, uv_s, col_top, cant_tip, 0.32)
            add_strut(bm_steel, uv_s, col_top - Vector((0, 0, 2.2)), cant_tip + gr * (side * 3.5), 0.22)

    # C) 6 TALL STADIUM FLOODLIGHT TOWERS AROUND THE CIRCUIT (iconic AAA night/sunset motorsport silhouettes!)
    for f_idx, f_side in [(18, 1.0), (54, -1.0), (128, 1.0), (172, -1.0), (218, 1.0), (258, -1.0)]:
        fp, ff, fr = b_pts[f_idx], b_fwds[f_idx], b_rights[f_idx]
        fyaw = math.atan2(ff.y, ff.x)
        t_base = fp + fr * (f_side * (HALF_W + 9.5))
        t_top = t_base + Vector((0, 0, 26.0))
        add_box(bm_conc, uv_co, t_base + Vector((0, 0, 0.4)), (1.8, 1.8, 3.6), rot_z=fyaw)
        add_strut(bm_steel, uv_s, t_base, t_top, 0.52)
        # Angled steel floodlight bank head facing the track
        head_c = t_top - fr * (f_side * 1.4) + Vector((0, 0, 0.4))
        add_box(bm_steel, uv_s, head_c, (5.2, 0.65, 2.4), rot_z=fyaw)
        add_box(bm_led, uv_l, head_c - fr * (f_side * 0.38), (4.6, 0.16, 1.9), rot_z=fyaw)

    create_mesh_obj("Arch_Truss_Steel", bm_steel, mat_steel, smooth=False)
    create_mesh_obj("Arch_Sponsor_Banners", bm_ban, mat_banner, smooth=False)
    create_mesh_obj("Arch_Floodlight_LEDs", bm_led, mat_led_warm, smooth=False)
    create_mesh_obj("Arch_Accent_Gold", bm_gold, mat_led_gold, smooth=False)
    create_mesh_obj("Arch_VIP_Glass", bm_glass, mat_glass, smooth=False)
    create_mesh_obj("Arch_Concrete", bm_conc, mat_conc, smooth=False)
    create_mesh_obj("Arch_Grandstand_Seats", bm_seats, mat_seats, smooth=False)


def build_coastal_tunnel(b_pts, b_fwds, b_rights, b_dists):
    mat_tun_conc = make_pbr_mat(
        "AAA_Tunnel_Concrete",
        base_color=(0.24, 0.25, 0.27, 1.0),
        roughness=0.86,
        albedo_tex=r"street\sidewalk\Concrete034_1K-JPG_Color.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        normal_strength=1.2,
        tint_color=(0.38, 0.39, 0.42, 1.0),
    )
    mat_tun_led = make_pbr_mat("AAA_Tunnel_LED", base_color=(1.0, 0.86, 0.58, 1.0), roughness=0.15, emission_color=(1.0, 0.80, 0.46, 1.0), emission_strength=6.0)

    bm_tun = bmesh.new(); uv_t = bm_tun.loops.layers.uv.new("UVMap")
    bm_led = bmesh.new(); uv_l = bm_led.loops.layers.uv.new("UVMap")
    arch_r_in, arch_r_out = HALF_W + 1.6, HALF_W + 3.4
    arch_h_in, arch_h_out = 8.4, 10.2
    n_arc = 10

    tun_indices = [i for i in range(SAMPLES) if is_in_tunnel(i / float(SAMPLES))]
    for idx_pos in range(len(tun_indices) - 1):
        i, j = tun_indices[idx_pos], tun_indices[idx_pos + 1]
        p0, p1 = b_pts[i], b_pts[j]
        r0, r1 = b_rights[i], b_rights[j]
        d0, d1 = b_dists[i], b_dists[j]
        for a in range(n_arc):
            th0 = math.pi * (a / float(n_arc))
            th1 = math.pi * ((a + 1) / float(n_arc))
            ix0, iz0 = -math.cos(th0) * arch_r_in, math.sin(th0) * arch_h_in
            ix1, iz1 = -math.cos(th1) * arch_r_in, math.sin(th1) * arch_h_in
            add_quad(bm_tun, uv_t, None, p0 + r0 * ix0 + Vector((0, 0, iz0)), p1 + r1 * ix0 + Vector((0, 0, iz0)), p1 + r1 * ix1 + Vector((0, 0, iz1)), p0 + r0 * ix1 + Vector((0, 0, iz1)), (a, d0 / 5.0), (a, d1 / 5.0), (a + 1, d1 / 5.0), (a + 1, d0 / 5.0))
            ox0, oz0 = -math.cos(th0) * arch_r_out, math.sin(th0) * arch_h_out
            ox1, oz1 = -math.cos(th1) * arch_r_out, math.sin(th1) * arch_h_out
            add_quad(bm_tun, uv_t, None, p0 + r0 * ox0 + Vector((0, 0, oz0)), p0 + r0 * ox1 + Vector((0, 0, oz1)), p1 + r1 * ox1 + Vector((0, 0, oz1)), p1 + r1 * ox0 + Vector((0, 0, oz0)), (a, d0 / 5.0), (a + 1, d0 / 5.0), (a + 1, d1 / 5.0), (a, d1 / 5.0))
        if idx_pos % 2 == 0:
            for side in (-4.8, 4.8):
                add_quad(bm_led, uv_l, None, p0 + r0 * (side - 0.35) + Vector((0, 0, arch_h_in - 0.62)), p1 + r1 * (side - 0.35) + Vector((0, 0, arch_h_in - 0.62)), p1 + r1 * (side + 0.35) + Vector((0, 0, arch_h_in - 0.62)), p0 + r0 * (side + 0.35) + Vector((0, 0, arch_h_in - 0.62)), (0, 0), (0, 1), (1, 1), (1, 0))

    for end_i in (tun_indices[0], tun_indices[-1]):
        ep, ef, er = b_pts[end_i], b_fwds[end_i], b_rights[end_i]
        eyaw = math.atan2(ef.y, ef.x)
        add_box(bm_tun, uv_t, ep + Vector((0, 0, arch_h_out + 1.2)), (3.2, arch_r_out * 2.15, 3.4), rot_z=eyaw, uv_tile=4.0)
        for side in (-1.0, 1.0):
            add_box(bm_tun, uv_t, ep + er * (side * (arch_r_out + 1.5)) + Vector((0, 0, 4.5)), (4.0, 3.5, 13.0), rot_z=eyaw, uv_tile=4.0)

    create_mesh_obj("Tunnel_Concrete_Vault", bm_tun, mat_tun_conc, smooth=True)
    create_mesh_obj("Tunnel_LED_Strips", bm_led, mat_tun_led, smooth=False)


# ==============================================================================
# 4. DENSE PHOTOREALISTIC DOWNTOWN MIAMI SKYLINE (REAL .GLBs + GLASS TOWERS)
# ==============================================================================
def import_glb_as_single_template(filepath, target_height=None, decimate_ratio=None):
    if not os.path.exists(filepath):
        return None
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=filepath)
    imported = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in imported if o.type == "MESH"]
    if not meshes:
        for o in imported:
            bpy.data.objects.remove(o, do_unlink=True)
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    for o in list(bpy.data.objects):
        if o not in before and o != obj:
            bpy.data.objects.remove(o, do_unlink=True)

    bbox = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    min_x = min(v.x for v in bbox); max_x = max(v.x for v in bbox)
    min_y = min(v.y for v in bbox); max_y = max(v.y for v in bbox)
    min_z = min(v.z for v in bbox); max_z = max(v.z for v in bbox)
    cx, cy, h = 0.5 * (min_x + max_x), 0.5 * (min_y + max_y), max(0.01, max_z - min_z)
    for v in obj.data.vertices:
        v.co.x -= cx; v.co.y -= cy; v.co.z -= min_z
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
    bpy.context.collection.objects.unlink(obj)
    return obj


def build_real_city_skyline(b_pts, b_fwds, b_rights):
    # A) 5 Tall Glass & Brick Skyscrapers (mid-row & skyline backdrop)
    city_defs = [
        ("modern-office-skyscraper.glb", 78.0, 0.70),
        ("modern-office-building.glb",   52.0, 0.70),
        ("city-block-corner-building.glb", 38.0, 0.70),
        ("brick-apartment-building.glb", 32.0, 0.70),
        ("new-york-city-building.glb",   58.0, 0.70),
    ]
    templates = []
    for fname, tgt_h, dec in city_defs:
        tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "city_glbs", fname), target_height=tgt_h, decimate_ratio=dec)
        if tmpl:
            templates.append(tmpl)

    # B) 3 Ultra-Detailed Artist-Modeled SourceCityToolkit Blocks (storefronts, balconies, blinds, rooftop bar!)
    sc_dir = r"C:\Juegos\packs\source_city"
    sc_defs = [
        ("Apartment_3.glb",             26.0, 0.36),
        ("Apartment_6_Rooftop_Bar.glb", 28.0, 0.42),
        ("Market_Day.glb",              22.0, 0.24),
    ]
    hero_blocks = []
    for fname, tgt_h, dec in sc_defs:
        fpath = os.path.join(sc_dir, fname)
        if os.path.exists(fpath):
            tmpl = import_glb_as_single_template(fpath, target_height=tgt_h, decimate_ratio=dec)
            if tmpl:
                hero_blocks.append(tmpl)
                print(f"[INFO] Loaded ARTIST HERO BLOCK: {fname} ({len(tmpl.data.polygons)} tris)")

    if not templates and not hero_blocks:
        return

    placed = []
    mat_podium = make_pbr_mat(
        "AAA_City_Podium",
        base_color=(0.20, 0.20, 0.22, 1.0),
        roughness=0.86,
        albedo_tex=r"tracks\textures\plaza_paver.jpg",
    )
    bm_podium = bmesh.new(); uv_pod = bm_podium.loops.layers.uv.new("UVMap")

    count = 0
    # Dense first-row downtown boulevard street canyon: alternate ARTIST HERO BLOCKS + tall glass skyscrapers!
    for i in range(0, SAMPLES, 5):
        if is_in_tunnel(i / float(SAMPLES)):
            continue
        p, r, f = b_pts[i], b_rights[i], b_fwds[i]
        yaw = math.atan2(f.y, f.x)
        for side in (-1.0, 1.0):
            # Keep grandstand footprints clear
            if (side < 0 and 4 <= i <= 20) or (side > 0 and 234 <= i <= 252):
                continue
            use_hero = bool(hero_blocks) and (count % 2 == 0)
            cand_dist = HALF_W + (38.0 if use_hero else 26.0) + (i % 3) * 5.0
            pos = p + r * (side * cand_dist)
            if pos.x < -78.0:
                continue
            d_road, near_z = min_dist_to_road((pos.x, pos.y), b_pts, step=2)
            if d_road < HALF_W + (28.0 if use_hero else 18.0):
                continue
            rad = 26.0 if use_hero else 15.5
            if any((pos.x - px) ** 2 + (pos.y - py) ** 2 < (rad + pr) ** 2 for (px, py, pr) in placed):
                continue
            if use_hero:
                tmpl = hero_blocks[(count // 2) % len(hero_blocks)]
                sc_xy, sc_z = 0.56, 0.85
                inst = bpy.data.objects.new(f"Skyscraper_Hero_{count:02d}", tmpl.data)
                inst.location = Vector((pos.x, pos.y, near_z - 4.2))
            else:
                tmpl = templates[count % len(templates)]
                sc_z = 0.90 + (count % 4) * 0.16
                sc_xy = 0.92 + (count % 3) * 0.10
                inst = bpy.data.objects.new(f"Skyscraper_{count:02d}", tmpl.data)
                inst.location = Vector((pos.x, pos.y, near_z - 0.50))
            inst.rotation_euler = Euler((0.0, 0.0, yaw + (0.0 if side > 0 else math.pi)), "XYZ")
            inst.scale = Vector((sc_xy, sc_xy, sc_z))
            bpy.context.collection.objects.link(inst)
            add_box(bm_podium, uv_pod, Vector((pos.x, pos.y, near_z - 2.3)), (24.0 * sc_xy, 24.0 * sc_xy, 3.8), rot_z=yaw, uv_tile=5.0)
            placed.append((pos.x, pos.y, rad))
            count += 1

    # Second-row dramatic Miami Brickell Downtown skyline towers (fills horizon completely!)
    skyline_spots = [
        (85.0, -55.0, 1.35), (125.0, -15.0, 1.55), (155.0, 35.0, 1.45), (85.0, 55.0, 1.30),
        (55.0, -110.0, 1.40), (135.0, -120.0, 1.60), (185.0, -70.0, 1.45),
        (305.0, -165.0, 1.50), (318.0, -85.0, 1.70), (310.0, 15.0, 1.55), (295.0, 105.0, 1.45),
        (265.0, 195.0, 1.40), (175.0, 295.0, 1.45), (65.0, -280.0, 1.50),
        (185.0, -275.0, 1.65), (270.0, -235.0, 1.35), (115.0, 165.0, 1.30),
    ]
    for sx, sy, ssc in skyline_spots:
        d_road, near_z = min_dist_to_road((sx, sy), b_pts, step=2)
        if d_road < HALF_W + 22.0:
            continue
        if any((sx - px) ** 2 + (sy - py) ** 2 < 24.0 ** 2 for (px, py, _) in placed):
            continue
        tmpl = templates[count % 2]
        inst = bpy.data.objects.new(f"SkylineTower_{count:02d}", tmpl.data)
        inst.location = Vector((sx, sy, near_z - 1.2))
        inst.rotation_euler = Euler((0.0, 0.0, (count * 0.7) % math.tau), "XYZ")
        inst.scale = Vector((ssc * 1.15, ssc * 1.15, ssc * 1.30))
        bpy.context.collection.objects.link(inst)
        placed.append((sx, sy, 20.0))
        count += 1

    create_mesh_obj("City_Building_Podiums", bm_podium, mat_podium, smooth=False)
    print(f"[INFO] Placed {count} real artist-modeled city skyscrapers (instanced!)")


# ==============================================================================
# 5. POLYHAVEN PHOTOGRAMMETRIC PROPS + PHOTOREALISTIC FEATHERED PALM TREES!
# ==============================================================================
def build_real_props_and_palms(b_pts, b_fwds, b_rights):
    lamp_tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "props", "street_lamp_01", "street_lamp_01_1k.gltf"), target_height=8.4, decimate_ratio=0.35)
    barrier_tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "props", "concrete_road_barrier", "concrete_road_barrier_1k.gltf"), target_height=1.05, decimate_ratio=0.40)
    shrub_tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "props", "shrub_02", "shrub_02_1k.gltf"), target_height=1.75, decimate_ratio=0.22)
    boulder_tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "props", "boulder_01", "boulder_01_1k.gltf"), target_height=2.2, decimate_ratio=0.30)
    car_tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "props", "covered_car", "covered_car_1k.gltf"), target_height=1.48, decimate_ratio=0.32)
    hydrant_tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "props", "fire_hydrant", "fire_hydrant_1k.gltf"), target_height=0.92, decimate_ratio=0.35)
    ubox_tmpl = import_glb_as_single_template(os.path.join(ASSETS_PRO, "props", "utility_box_01", "utility_box_01_1k.gltf"), target_height=1.65, decimate_ratio=0.35)

    # Parked paddock/boulevard cars & realistic urban sidewalk micro-details (hydrants, utility boxes!)
    if car_tmpl:
        for ci, idx in enumerate([6, 14, 34, 62, 138, 178, 214, 248]):
            p, r, f = b_pts[idx], b_rights[idx], b_fwds[idx]
            side = 1.0 if (ci % 2 == 0) else -1.0
            pos = p + r * (side * (HALF_W + 7.5))
            d_r, near_z = min_dist_to_road((pos.x, pos.y), b_pts, step=2)
            if d_r < HALF_W + 5.5:
                continue
            inst = bpy.data.objects.new(f"ParkedCar_{ci:02d}", car_tmpl.data)
            inst.location = Vector((pos.x, pos.y, near_z - 0.30))
            inst.rotation_euler = Euler((0.0, 0.0, math.atan2(f.y, f.x)), "XYZ")
            bpy.context.collection.objects.link(inst)

    if hydrant_tmpl:
        for hi, idx in enumerate(range(8, SAMPLES, 24)):
            if is_in_tunnel(idx / float(SAMPLES)):
                continue
            p, r, f = b_pts[idx], b_rights[idx], b_fwds[idx]
            side = 1.0 if (hi % 2 == 0) else -1.0
            inst = bpy.data.objects.new(f"FireHydrant_{hi:02d}", hydrant_tmpl.data)
            inst.location = p + r * (side * (HALF_W + 2.8)) + Vector((0, 0, 0.20))
            inst.rotation_euler = Euler((0.0, 0.0, math.atan2(f.y, f.x)), "XYZ")
            bpy.context.collection.objects.link(inst)

    if ubox_tmpl:
        for ui, idx in enumerate(range(16, SAMPLES, 30)):
            if is_in_tunnel(idx / float(SAMPLES)):
                continue
            p, r, f = b_pts[idx], b_rights[idx], b_fwds[idx]
            side = -1.0 if (ui % 2 == 0) else 1.0
            inst = bpy.data.objects.new(f"UtilityBox_{ui:02d}", ubox_tmpl.data)
            inst.location = p + r * (side * (HALF_W + 3.4)) + Vector((0, 0, 0.20))
            inst.rotation_euler = Euler((0.0, 0.0, math.atan2(f.y, f.x)), "XYZ")
            bpy.context.collection.objects.link(inst)

    if lamp_tmpl:
        lc = 0
        for i in range(4, SAMPLES, 9):
            if is_in_tunnel(i / float(SAMPLES)):
                continue
            p, r, f = b_pts[i], b_rights[i], b_fwds[i]
            yaw = math.atan2(f.y, f.x)
            for side in (-1.0, 1.0):
                inst = bpy.data.objects.new(f"StreetLamp_{lc:03d}", lamp_tmpl.data)
                inst.location = p + r * (side * (HALF_W + 2.3)) + Vector((0, 0, 0.18))
                inst.rotation_euler = Euler((0.0, 0.0, yaw + (math.pi * 0.5 if side > 0 else -math.pi * 0.5)), "XYZ")
                bpy.context.collection.objects.link(inst)
                lc += 1

    if barrier_tmpl:
        bc = 0
        for i in range(0, SAMPLES, 4):
            if is_in_tunnel(i / float(SAMPLES)):
                continue
            f_prev, f_next = b_fwds[(i - 2) % SAMPLES], b_fwds[(i + 2) % SAMPLES]
            turn = Vector((f_prev.x, f_prev.y, 0.0)).normalized().cross(Vector((f_next.x, f_next.y, 0.0)).normalized()).z
            if abs(turn) < 0.072:
                continue
            out_side = 1.0 if turn > 0 else -1.0
            p, r, f = b_pts[i], b_rights[i], b_fwds[i]
            inst = bpy.data.objects.new(f"RoadBarrier_{bc:03d}", barrier_tmpl.data)
            inst.location = p + r * (out_side * (HALF_W + 1.85)) + Vector((0, 0, 0.18))
            inst.rotation_euler = Euler((0.0, 0.0, math.atan2(f.y, f.x)), "XYZ")
            inst.scale = Vector((1.25, 1.25, 1.10))
            bpy.context.collection.objects.link(inst)
            bc += 1

    # Lush PolyHaven photogrammetric tropical hedges lining sidewalks & palm bases!
    if shrub_tmpl:
        sc = 0
        for i in range(3, SAMPLES, 7):
            if is_in_tunnel(i / float(SAMPLES)):
                continue
            p, r = b_pts[i], b_rights[i]
            for side in (-1.0, 1.0):
                pos = p + r * (side * (HALF_W + 5.2))
                d_r, near_z = min_dist_to_road((pos.x, pos.y), b_pts, step=2)
                if d_r < HALF_W + 4.2:
                    continue
                inst = bpy.data.objects.new(f"TropicalShrub_{sc:03d}", shrub_tmpl.data)
                inst.location = Vector((pos.x, pos.y, near_z - 0.35))
                inst.rotation_euler = Euler((0.0, 0.0, (i * 1.7 + side) % math.tau), "XYZ")
                s_val = 0.85 + (sc % 4) * 0.18
                inst.scale = Vector((s_val * 1.2, s_val * 1.2, s_val * 0.9))
                bpy.context.collection.objects.link(inst)
                sc += 1

    # Coastal shoreline boulders along the Miami beach edge
    if boulder_tmpl:
        for bi in range(18):
            bx = -135.0 - (bi % 4) * 28.0
            by = -360.0 + bi * 42.0
            inst = bpy.data.objects.new(f"CoastalBoulder_{bi:02d}", boulder_tmpl.data)
            inst.location = Vector((bx, by, -1.2))
            inst.rotation_euler = Euler((0.0, 0.0, bi * 0.9), "XYZ")
            s_val = 1.4 + (bi % 3) * 0.8
            inst.scale = Vector((s_val, s_val, s_val * 0.75))
            bpy.context.collection.objects.link(inst)

    # PHOTOREALISTIC FEATHERED MIAMI ROYAL PALM TREES (Ringed Bark + Alpha-Cutout Feathered Leaflets!)
    mat_trunk = make_pbr_mat(
        "AAA_Palm_Trunk",
        base_color=(0.75, 0.72, 0.68, 1.0),
        roughness=0.90,
        albedo_tex=r"tracks\textures\palm_bark.jpg",
        normal_tex=r"street\sidewalk\Concrete034_1K-JPG_NormalGL.jpg",
        normal_strength=0.65,
    )
    mat_frond = make_pbr_mat(
        "AAA_Palm_Fronds",
        base_color=(0.90, 0.92, 0.88, 1.0),
        roughness=0.58,
        albedo_tex=r"tracks\textures\palm_frond_alpha.png",
        alpha_cutout=True,
        double_sided=True,
    )

    bm_trunks = bmesh.new(); uv_tr = bm_trunks.loops.layers.uv.new("UVMap")
    bm_fronds = bmesh.new(); uv_fr = bm_fronds.loops.layers.uv.new("UVMap")

    def add_photoreal_palm(base_pos, height, lean_angle, lean_mag):
        segs, rings = 9, 8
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
            # Natural swollen base tapering cleanly to the crownshaft
            rad = (0.44 if s == 0 else 0.34) * (1.0 - t * 0.54)
            ring = []
            for k in range(rings):
                ang = (k / float(rings)) * math.tau
                ring.append(bm_trunks.verts.new(Vector((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad, cz))))
            if prev_ring is not None:
                for k in range(rings):
                    kn = (k + 1) % rings
                    f = bm_trunks.faces.new((prev_ring[k], prev_ring[kn], ring[kn], ring[k]))
                    for loop, (u, v) in zip(f.loops, ((k / float(rings), (s - 1) * 0.6), ((k + 1) / float(rings), (s - 1) * 0.6), ((k + 1) / float(rings), s * 0.6), (k / float(rings), s * 0.6))):
                        loop[uv_tr].uv = (u, v)
            prev_ring = ring

        # 16 gracefully arched alpha-cutout feathered palm fronds (2 tiers!) mapped 0..1 to palm_frond_alpha.png
        for tier, (n_f, lift, droop, scale_l) in enumerate([(9, 2.0, 1.8, 0.38), (7, 0.9, 2.6, 0.43)]):
            for fi in range(n_f):
                fang = (fi / float(n_f)) * math.tau + tier * 0.38 + (lean_angle * 0.4)
                dir_xy = Vector((math.cos(fang), math.sin(fang), 0.0))
                side_xy = Vector((-dir_xy.y, dir_xy.x, 0.0))
                f_len = height * scale_l
                f_half_w = f_len * 0.30
                prev_l = top_pos - side_xy * (f_half_w * 0.25)
                prev_r = top_pos + side_xy * (f_half_w * 0.25)
                for fs in range(1, 6):
                    ft0 = (fs - 1) / 5.0
                    ft1 = fs / 5.0
                    dz = math.sin(ft1 * math.pi * 0.72) * lift - (ft1 * ft1) * droop
                    center = top_pos + dir_xy * (ft1 * f_len) + Vector((0, 0, dz))
                    # V-shaped cross-section droop for realistic 3D volume
                    cur_l = center - side_xy * f_half_w - Vector((0, 0, 0.22))
                    cur_r = center + side_xy * f_half_w - Vector((0, 0, 0.22))
                    add_quad(bm_fronds, uv_fr, None, prev_l, prev_r, cur_r, cur_l, (0.0, ft0), (1.0, ft0), (1.0, ft1), (0.0, ft1))
                    prev_l, prev_r = cur_l, cur_r

    palm_count = 0
    for i in range(2, SAMPLES, 5):
        if is_in_tunnel(i / float(SAMPLES)):
            continue
        p, r = b_pts[i], b_rights[i]
        for side in (-1.0, 1.0):
            # Keep grandstand footprints 100% clear of palm trees
            if (side < 0 and 6 <= i <= 18) or (side > 0 and 235 <= i <= 250):
                continue
            pos = p + r * (side * (HALF_W + 6.2 + (i % 3) * 1.6))
            d_road, near_z = min_dist_to_road((pos.x, pos.y), b_pts, step=2)
            if d_road < HALF_W + 4.8:
                continue
            pos.z = near_z - 0.55
            h = 10.0 + ((i * 7 + int(side + 2)) % 5) * 1.5
            add_photoreal_palm(pos, h, (i * 1.3 + side) % math.tau, 1.55)
            palm_count += 1

    create_mesh_obj("Nature_Miami_Palm_Trunks", bm_trunks, mat_trunk, smooth=True)
    create_mesh_obj("Nature_Miami_Palm_Fronds", bm_fronds, mat_frond, smooth=True)
    print(f"[INFO] Built {palm_count} photorealistic alpha-feathered Miami palm trees!")


def main():
    print("=== APEX VELOCITY v12.1.0: TRUE TRIPLE-A BLENDER MIAMI CIRCUIT ===")
    clear_scene()
    b_pts, b_fwds, b_rights, b_dists, total_len = build_track_spline()
    print(f"[INFO] Spline: {SAMPLES} rings, {total_len:.1f}m")

    build_road_architecture(b_pts, b_fwds, b_rights, b_dists, total_len)
    build_coastal_terrain_and_plaza(b_pts)
    build_aaa_race_architecture(b_pts, b_fwds, b_rights)
    build_coastal_tunnel(b_pts, b_fwds, b_rights, b_dists)
    build_real_city_skyline(b_pts, b_fwds, b_rights)
    build_real_props_and_palms(b_pts, b_fwds, b_rights)

    # Keep VRAM lean for locked 60 FPS on Android/PC: cap large building/prop textures to 512px (hero road/foliage stay 1024px!)
    for img in bpy.data.images:
        try:
            w, h = img.size[0], img.size[1]
            nm = img.name.lower()
            cap = 1024 if any(k in nm for k in ("asphalt", "palm", "fia_", "concrete034", "plaza_paver")) else 512
            if w > cap or h > cap:
                scale = float(cap) / float(max(w, h))
                img.scale(max(128, int(w * scale)), max(128, int(h * scale)))
        except Exception:
            pass

    print(f"[INFO] Exporting GLB -> {OUT_GLB}")
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_jpeg_quality=78,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_attributes=True,
    )
    size_mb = os.path.getsize(OUT_GLB) / (1024.0 * 1024.0)
    print(f"=== SUCCESS! Exported {OUT_GLB} ({size_mb:.2f} MB) ===")


if __name__ == "__main__":
    main()
