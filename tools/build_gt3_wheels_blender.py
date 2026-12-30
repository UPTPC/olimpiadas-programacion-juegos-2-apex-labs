import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

OUT_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_cars"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.0, roughness=0.5, clearcoat=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs and clearcoat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = clearcoat
        bsdf.inputs["Coat Roughness"].default_value = 0.03
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_lathe_mesh(name, profile_xr, segments, mat):
    """
    profile_xr: list of (x, r) pairs where X is the wheel axle (outer face = +X) and r is radius in YZ plane.
    """
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    for x, r in profile_xr:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            y = math.cos(ang) * r
            z = math.sin(ang) * r
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    n_rings = len(rings)
    for ri in range(n_rings - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_forged_gt3_wheel():
    clear_scene()

    mat_rubber = make_mat("MAT_TireRubber", (0.042, 0.044, 0.048), metallic=0.0, roughness=0.74)
    mat_sidewall_stripe = make_mat("MAT_TireStripe", (0.94, 0.72, 0.12), metallic=0.15, roughness=0.32)
    mat_rim_gunmetal = make_mat("MAT_RimGunmetal", (0.09, 0.095, 0.105), metallic=0.90, roughness=0.22, clearcoat=0.6)
    mat_rim_lip = make_mat("MAT_RimDiamondCut", (0.82, 0.84, 0.87), metallic=0.98, roughness=0.12, clearcoat=0.5)
    mat_centerlock = make_mat("MAT_CenterLockRed", (0.85, 0.08, 0.08), metallic=0.88, roughness=0.18, clearcoat=0.9)
    mat_rotor = make_mat("MAT_CeramicRotor", (0.34, 0.36, 0.39), metallic=0.82, roughness=0.30)
    mat_rotor_hat = make_mat("MAT_RotorHat", (0.16, 0.17, 0.19), metallic=0.88, roughness=0.26)
    mat_slot = make_mat("MAT_RotorSlot", (0.05, 0.055, 0.06), metallic=0.4, roughness=0.65)

    # Dimensions: Outer radius = 0.34m, Rim radius = 0.238m, Width = 0.28m (-0.14 .. +0.14)
    # Axle is X; +X is the outer (visible) wheel face!
    R_OUT = 0.340
    R_RIM = 0.238
    HW = 0.140

    # 1. Sculpted Semi-Slick Motorsport Tire (smooth curved shoulders)
    tire_profile = [
        (-HW * 0.90, R_RIM - 0.004),
        (-HW * 0.98, R_RIM + 0.025),
        (-HW * 1.02, R_RIM + 0.058),
        (-HW * 0.99, R_OUT - 0.018),
        (-HW * 0.90, R_OUT - 0.003),
        (-HW * 0.55, R_OUT),
        ( 0.00,      R_OUT + 0.002),
        ( HW * 0.55, R_OUT),
        ( HW * 0.90, R_OUT - 0.003),
        ( HW * 0.99, R_OUT - 0.018),
        ( HW * 1.02, R_RIM + 0.058),
        ( HW * 0.98, R_RIM + 0.025),
        ( HW * 0.90, R_RIM - 0.004),
    ]
    create_lathe_mesh("Tire_SemiSlick", tire_profile, 36, mat_rubber)

    # 1b. Motorsport Sidewall Gold Stripe (outer +X sidewall)
    stripe_profile = [
        (HW * 1.015, R_RIM + 0.036),
        (HW * 1.023, R_RIM + 0.044),
        (HW * 1.023, R_RIM + 0.054),
        (HW * 1.015, R_RIM + 0.062),
    ]
    create_lathe_mesh("Tire_RacingStripe", stripe_profile, 36, mat_sidewall_stripe)

    # 2. Forged Deep-Dish Inner Barrel + Stepped Outer Lip
    barrel_profile = [
        (-HW * 0.88, R_RIM - 0.020),
        (-HW * 0.88, R_RIM),
        ( HW * 0.72, R_RIM),
        ( HW * 0.82, R_RIM - 0.010),
        ( HW * 0.82, R_RIM - 0.024),
        ( HW * 0.62, R_RIM - 0.028),
        (-HW * 0.88, R_RIM - 0.020),
    ]
    create_lathe_mesh("Rim_ForgedBarrel", barrel_profile, 36, mat_rim_gunmetal)

    # 2b. Diamond-Cut Machined Outer Rim Lip Ring
    lip_profile = [
        (HW * 0.74, R_RIM - 0.012),
        (HW * 0.86, R_RIM - 0.002),
        (HW * 0.92, R_RIM + 0.005),
        (HW * 0.92, R_RIM - 0.008),
        (HW * 0.84, R_RIM - 0.018),
        (HW * 0.74, R_RIM - 0.012),
    ]
    create_lathe_mesh("Rim_DiamondLip", lip_profile, 36, mat_rim_lip)

    # 3. Center Hub Boss + Anodized Center-Lock Hex Nut
    hub_profile = [
        (HW * 0.02, 0.072),
        (HW * 0.36, 0.070),
        (HW * 0.44, 0.060),
        (HW * 0.44, 0.042),
        (HW * 0.02, 0.042),
    ]
    create_lathe_mesh("Rim_CenterHub", hub_profile, 24, mat_rim_gunmetal)

    # Anodized Red Center-Lock Hex Nut (6-sided!)
    nut_profile = [
        (HW * 0.36, 0.046),
        (HW * 0.56, 0.044),
        (HW * 0.62, 0.036),
        (HW * 0.62, 0.001),
    ]
    nut_obj = create_lathe_mesh("Rim_CenterLockNut", nut_profile, 6, mat_centerlock)
    for p in nut_obj.data.polygons:
        p.use_smooth = False

    # 4. Sculpted Concave 5x2 Y-Spokes (10 forged motorsport spokes)
    spokes_mesh = bpy.data.meshes.new("Rim_ForgedYSpokes")
    bm = bmesh.new()
    num_y = 5
    r_inner = 0.056
    r_mid = 0.135
    r_outer = R_RIM - 0.014
    x_inner = HW * 0.34
    x_mid = HW * 0.52
    x_outer = HW * 0.76

    for yi in range(num_y):
        base_ang = 2.0 * math.pi * yi / num_y
        # Each Y-spoke has a stem from r_inner..r_mid and 2 angled branches from r_mid..r_outer
        for branch_sign in (-1.0, 1.0):
            a0 = base_ang + branch_sign * 0.085
            a1 = base_ang + branch_sign * 0.255
            # Build a clean tapered quadrilateral prism spoke from (r_inner, a0) to (r_outer, a1)
            pts = [
                (x_inner, r_inner, a0, 0.013, 0.018),
                (x_mid,   r_mid,   (a0 + a1) * 0.48, 0.010, 0.016),
                (x_outer, r_outer, a1, 0.0085, 0.015),
            ]
            sec_verts = []
            for px, pr, pa, half_w, depth in pts:
                ca, sa = math.cos(pa), math.sin(pa)
                # Tangent vector in YZ plane
                ty, tz = -sa, ca
                cy, cz = ca * pr, sa * pr
                v0 = bm.verts.new((px + depth * 0.45, cy + ty * half_w, cz + tz * half_w))
                v1 = bm.verts.new((px + depth * 0.45, cy - ty * half_w, cz - tz * half_w))
                v2 = bm.verts.new((px - depth * 0.75, cy - ty * half_w * 0.78, cz - tz * half_w * 0.78))
                v3 = bm.verts.new((px - depth * 0.75, cy + ty * half_w * 0.78, cz + tz * half_w * 0.78))
                sec_verts.append((v0, v1, v2, v3))

            for si in range(len(sec_verts) - 1):
                s0 = sec_verts[si]
                s1 = sec_verts[si + 1]
                for k in range(4):
                    nk = (k + 1) % 4
                    bm.faces.new((s0[k], s0[nk], s1[nk], s1[k]))
            # Cap ends
            bm.faces.new((sec_verts[0][3], sec_verts[0][2], sec_verts[0][1], sec_verts[0][0]))
            bm.faces.new((sec_verts[-1][0], sec_verts[-1][1], sec_verts[-1][2], sec_verts[-1][3]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(spokes_mesh)
    bm.free()
    spokes_obj = bpy.data.objects.new("Rim_ForgedYSpokes", spokes_mesh)
    bpy.context.collection.objects.link(spokes_obj)
    spokes_obj.data.materials.append(mat_rim_gunmetal)

    # 5. Cross-Drilled Carbon-Ceramic Brake Rotor + Aluminum Hat
    rotor_x = -0.015
    rotor_profile = [
        (rotor_x - 0.014, 0.112),
        (rotor_x - 0.014, 0.196),
        (rotor_x + 0.014, 0.196),
        (rotor_x + 0.014, 0.112),
        (rotor_x - 0.014, 0.112),
    ]
    create_lathe_mesh("Brake_CeramicRotor", rotor_profile, 32, mat_rotor)

    hat_profile = [
        (rotor_x - 0.020, 0.045),
        (rotor_x - 0.020, 0.114),
        (rotor_x + 0.032, 0.114),
        (rotor_x + 0.032, 0.045),
    ]
    create_lathe_mesh("Brake_AluminumHat", hat_profile, 24, mat_rotor_hat)

    # 8 radial cooling slots on outer rotor face for unmistakable ceramic brake look
    slots_mesh = bpy.data.meshes.new("Brake_RotorSlots")
    bm_s = bmesh.new()
    for si in range(8):
        ang = 2.0 * math.pi * si / 8.0
        a_in = ang
        a_out = ang + 0.18
        for w_off in (-0.003, 0.003):
            pass
        ca0, sa0 = math.cos(a_in), math.sin(a_in)
        ca1, sa1 = math.cos(a_out), math.sin(a_out)
        p0 = Vector((rotor_x + 0.0152, ca0 * 0.125, sa0 * 0.125))
        p1 = Vector((rotor_x + 0.0152, ca1 * 0.188, sa1 * 0.188))
        d = (p1 - p0).normalized()
        perp = Vector((0.0, -d.z, d.y)) * 0.0038
        v0 = bm_s.verts.new(p0 - perp)
        v1 = bm_s.verts.new(p0 + perp)
        v2 = bm_s.verts.new(p1 + perp)
        v3 = bm_s.verts.new(p1 - perp)
        bm_s.faces.new((v0, v1, v2, v3))
    bmesh.ops.recalc_face_normals(bm_s, faces=bm_s.faces)
    bm_s.to_mesh(slots_mesh)
    bm_s.free()
    slots_obj = bpy.data.objects.new("Brake_RotorSlots", slots_mesh)
    bpy.context.collection.objects.link(slots_obj)
    slots_obj.data.materials.append(mat_slot)

    out_wheel = os.path.join(OUT_DIR, "car_gt3_wheel.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_wheel,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {out_wheel}")


def build_brembo_caliper():
    clear_scene()
    mat_caliper = make_mat("MAT_BREMBO_CALIPER", (0.86, 0.08, 0.08), metallic=0.85, roughness=0.14, clearcoat=1.0)
    mat_logo = make_mat("MAT_BremboTrim", (0.94, 0.95, 0.97), metallic=0.92, roughness=0.16)

    # Curved 6-piston Brembo caliper wrapping the brake rotor at R = 0.155..0.218, X = -0.015
    mesh = bpy.data.meshes.new("Brembo_6PistonCaliper")
    bm = bmesh.new()
    rotor_x = -0.015
    n_arc = 10
    ang_start = -0.58  # radians in YZ plane (positioned toward rear-top)
    ang_end = 0.58
    r_in = 0.148
    r_out = 0.216
    x_in = rotor_x - 0.042
    x_out = rotor_x + 0.048

    rings = []
    for i in range(n_arc + 1):
        t = i / n_arc
        ang = ang_start + (ang_end - ang_start) * t
        # Taper slightly at top/bottom tips for aerodynamic sculpted Brembo silhouette
        taper = 1.0 - 0.22 * ((t * 2.0 - 1.0) ** 2)
        ro = r_in + (r_out - r_in) * taper
        xo = rotor_x + (x_out - rotor_x) * (0.82 + 0.18 * taper)
        xi = rotor_x + (x_in - rotor_x) * (0.82 + 0.18 * taper)
        ca, sa = math.cos(ang), math.sin(ang)
        # Note: in Blender, Y is forward/back, Z is up -> wait: in glTF export (export_yup=True),
        # Blender (X, Y, Z) -> Godot (X, Z, -Y). In wheel lathe above, wheel revolves in YZ plane (X=axle).
        # Placing caliper around +Y (which maps to -Z in Godot) puts it cleanly at the front/back of the rotor!
        v0 = bm.verts.new((xo, ca * r_in, sa * r_in))
        v1 = bm.verts.new((xo, ca * ro,   sa * ro))
        v2 = bm.verts.new((xi, ca * ro,   sa * ro))
        v3 = bm.verts.new((xi, ca * r_in, sa * r_in))
        rings.append((v0, v1, v2, v3))

    for i in range(n_arc):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(4):
            nk = (k + 1) % 4
            bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
    bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0]))
    bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    cal_obj = bpy.data.objects.new("Brembo_6PistonCaliper", mesh)
    bpy.context.collection.objects.link(cal_obj)
    cal_obj.data.materials.append(mat_caliper)
    # Apply subtle 3D bevel for showroom highlight edges
    bev = cal_obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.006
    bev.segments = 2
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(32)

    # Silver machined racing emblem bar on outer face of caliper
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_out + 0.002, 0.184, 0.0))
    bar = bpy.context.active_object
    bar.name = "Brembo_MachinedBar"
    bar.scale = (0.004, 0.016, 0.088)
    bar.data.materials.append(mat_logo)

    out_cal = os.path.join(OUT_DIR, "car_gt3_caliper.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_cal,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {out_cal}")


if __name__ == "__main__":
    build_forged_gt3_wheel()
    build_brembo_caliper()
