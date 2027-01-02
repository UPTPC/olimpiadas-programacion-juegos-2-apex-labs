import bpy
import bmesh
import math
import os
from mathutils import Vector

CAR_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_cars"
KIT_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_kit"
PBR_DIR = r"C:\Juegos\olimpiadas\assets_pro\pbr_textures"
os.makedirs(CAR_DIR, exist_ok=True)
os.makedirs(KIT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _find_pbr(prefix, kind):
    for ext in ("jpg", "png"):
        p = os.path.join(PBR_DIR, f"{prefix}_{kind}.{ext}")
        if os.path.exists(p):
            return p
    return None


def make_mat(name, tint, tex_path=None, pbr_prefix=None, uv_scale=1.4, metallic=0.0, roughness=0.5, clearcoat=0.0, emission=None, emission_strength=0.0, emit_from_tex=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs and clearcoat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = clearcoat
        bsdf.inputs["Coat Roughness"].default_value = 0.03
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
        return mat

    if tex_path and os.path.exists(tex_path):
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = bpy.data.images.load(tex_path, check_existing=True)
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
        if emit_from_tex > 0.0:
            nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_from_tex
    elif pbr_prefix:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        alb = _find_pbr(pbr_prefix, "albedo")
        if alb:
            tx = nt.nodes.new("ShaderNodeTexImage")
            tx.image = bpy.data.images.load(alb, check_existing=True)
            nt.links.new(mp.outputs["Vector"], tx.inputs["Vector"])
            mx = nt.nodes.new("ShaderNodeMix")
            mx.data_type = "RGBA"
            mx.blend_type = "MULTIPLY"
            mx.inputs["Factor"].default_value = 0.85
            mx.inputs["B"].default_value = (*tint, 1.0)
            nt.links.new(tx.outputs["Color"], mx.inputs["A"])
            nt.links.new(mx.outputs["Result"], bsdf.inputs["Base Color"])
        nor = _find_pbr(pbr_prefix, "normal")
        if nor:
            img_n = bpy.data.images.load(nor, check_existing=True)
            img_n.colorspace_settings.name = "Non-Color"
            tx = nt.nodes.new("ShaderNodeTexImage")
            tx.image = img_n
            nt.links.new(mp.outputs["Vector"], tx.inputs["Vector"])
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = 0.85
            nt.links.new(tx.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        rgh = _find_pbr(pbr_prefix, "rough")
        if rgh:
            img_r = bpy.data.images.load(rgh, check_existing=True)
            img_r.colorspace_settings.name = "Non-Color"
            tx = nt.nodes.new("ShaderNodeTexImage")
            tx.image = img_r
            nt.links.new(mp.outputs["Vector"], tx.inputs["Vector"])
            nt.links.new(tx.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def box_uv(obj, scale=0.22):
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_layer = me.uv_layers.active.data
    for poly in me.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_layer[li].uv = (v.x * scale, v.y * scale)
            elif ax >= ay and ax >= az:
                uv_layer[li].uv = (v.y * scale, v.z * scale)
            else:
                uv_layer[li].uv = (v.x * scale, v.z * scale)


def add_box(name, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel_w=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel_w > 0.0:
        bev = obj.modifiers.new(name="Bevel", type="BEVEL")
        bev.width = bevel_w
        bev.segments = 2
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(32)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=bev.name)
    box_uv(obj, 0.22)
    return obj


def build_lemans_hypercar():
    """
    4th Exclusive ULTRA Chassis: Le Mans LMP1 / Hypercar (Ferrari 499P / Valkyrie AMR Pro inspired!)
    Coordinate system: Blender +Y = Forward (-Z in Godot!), +Z = Up (+Y in Godot!), +X = Right.
    Length ~4.70m (-2.35..+2.35), Width ~2.04m (-1.02..+1.02), Height ~1.14m (ground clearance 0.12m).
    Wheel hubs placed cleanly at X=±0.94, Y=+1.42 (front) & Y=-1.36 (rear), Z=0.34.
    """
    clear_scene()
    carbon_tex = os.path.join(CAR_DIR, "carbon_weave.jpg")

    mat_paint = make_mat("MAT_HYPER_PAINT", (0.86, 0.06, 0.09), metallic=0.76, roughness=0.10, clearcoat=1.0)
    mat_carbon = make_mat("MAT_HYPER_CARBON", (0.14, 0.15, 0.17), tex_path=carbon_tex, metallic=0.35, roughness=0.28, clearcoat=0.7)
    mat_glass = make_mat("MAT_HYPER_GLASS", (0.02, 0.04, 0.07), metallic=0.82, roughness=0.02, clearcoat=1.0)
    mat_head = make_mat("MAT_HYPER_HEADLIGHT", (0.95, 0.98, 1.0), emission=(0.90, 0.97, 1.0), emission_strength=7.5)
    mat_tail = make_mat("MAT_HYPER_TAILLIGHT", (1.0, 0.04, 0.06), emission=(1.0, 0.05, 0.07), emission_strength=7.0)
    mat_gold = make_mat("MAT_HYPER_GOLD", (0.94, 0.72, 0.12), metallic=0.92, roughness=0.16)

    # 1. Sculpted Razor-Edged Ferrari 499P / LMP1 Central Monocoque + Low Wedge Nose (sharp automotive creases!)
    stations = [
        (-2.20, 0.90, 0.22, 0.68, 0.03),
        (-1.75, 0.98, 0.14, 0.78, 0.04),
        (-1.10, 0.96, 0.13, 0.74, 0.05),
        (-0.20, 0.88, 0.13, 0.70, 0.05),
        ( 0.70, 0.94, 0.13, 0.72, 0.06),
        ( 1.45, 0.98, 0.14, 0.66, 0.06),
        ( 1.98, 0.92, 0.14, 0.46, 0.05),
        ( 2.26, 0.76, 0.15, 0.28, 0.03),
    ]
    mesh = bpy.data.meshes.new("Hypercar_Body")
    bm = bmesh.new()
    rings = []
    for y, hw, zb, zt, cd in stations:
        pts = [
            (-hw * 0.92, zb),
            ( hw * 0.92, zb),
            ( hw,        zb + (zt - zb) * 0.45),
            ( hw * 0.94, zt - cd),
            ( hw * 0.52, zt),
            (-hw * 0.52, zt),
            (-hw * 0.94, zt - cd),
            (-hw,        zb + (zt - zb) * 0.45),
        ]
        rings.append([bm.verts.new((px, y, pz)) for px, pz in pts])

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(len(r0)):
            nk = (k + 1) % len(r0)
            bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    body = bpy.data.objects.new("Hypercar_Body", mesh)
    bpy.context.collection.objects.link(body)
    body.data.materials.append(mat_paint)
    bev_b = body.modifiers.new(name="Bevel", type="BEVEL")
    bev_b.width = 0.045; bev_b.segments = 3; bev_b.limit_method = "ANGLE"; bev_b.angle_limit = math.radians(24)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_apply(modifier=bev_b.name)
    for p in body.data.polygons:
        p.use_smooth = True

    # 2. Sleek Low-Slung Fighter-Jet Teardrop Cockpit Canopy (sharp windscreen rake!)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1.0, location=(0.0, 0.08, 0.68))
    canopy = bpy.context.active_object
    canopy.name = "Hypercar_BubbleCanopy"
    canopy.scale = (0.58, 1.24, 0.38)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    canopy.data.materials.append(mat_glass)
    for p in canopy.data.polygons:
        p.use_smooth = True

    # 3. Sculpted Angular Flat-Topped LMP1 Fender Pontoons (Ferrari 499P / Porsche 963 aero wheel arches — ZERO round bubbles!)
    for sx in (-1.0, 1.0):
        # Front sculpted LMP1 wedge fender pontoon with sloped nose
        add_box(f"FrontPontoon_{int(sx)}", (sx * 0.78, 1.38, 0.56), (0.44, 1.32, 0.44), mat_paint, rot=(math.radians(8), 0.0, 0.0), bevel_w=0.07)
        # Rear wide muscular LMP1 haunch pontoon
        add_box(f"RearPontoon_{int(sx)}", (sx * 0.80, -1.32, 0.60), (0.44, 1.50, 0.48), mat_paint, rot=(math.radians(-4), 0.0, 0.0), bevel_w=0.07)
        # Sculpted tapered carbon-fiber sidepod air intake scoop connecting front & rear pontoons
        add_box(f"Sidepod_{int(sx)}", (sx * 0.86, -0.05, 0.36), (0.28, 1.65, 0.30), mat_carbon, rot=(0.0, 0.0, sx * math.radians(4)), bevel_w=0.03)
        # Dark recessed LMP1 radiator intake mouth
        add_box(f"IntakeMouth_{int(sx)}", (sx * 0.82, 0.72, 0.40), (0.24, 0.16, 0.24), mat_glass)

    # 4. Le Mans LMP1 Dorsal Shark-Fin Spine (connects cockpit to rear wing!)
    add_box("Hypercar_SharkFin", (0.0, -1.16, 0.90), (0.042, 1.52, 0.30), mat_paint, rot=(math.radians(-5), 0.0, 0.0), bevel_w=0.01)
    add_box("Hypercar_SharkFinGold", (0.0, -1.16, 1.05), (0.050, 1.46, 0.024), mat_gold, rot=(math.radians(-5), 0.0, 0.0))

    # 5. Carbon-Fiber Venturi Underfloor
    add_box("Hypercar_Floor", (0.0, 0.0, 0.12), (1.96, 4.35, 0.045), mat_carbon, bevel_w=0.01)

    # 6. Flush Recessed Razor-Blade White LED Headlights embedded cleanly inside the front fender noses!
    for sx in (-1.0, 1.0):
        add_box(f"HeadBlade_{int(sx)}", (sx * 0.76, 1.98, 0.50), (0.34, 0.10, 0.038), mat_head, rot=(math.radians(16), 0.0, sx * math.radians(-10)))

    # 7. Full-Width Flush Red LED Taillight Blade across rear tail
    add_box("TailBlade_Main", (0.0, -2.18, 0.64), (1.76, 0.05, 0.040), mat_tail)

    # Merge entire hypercar chassis into 1 single multi-material mesh!
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in ms:
        o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()

    out_car = os.path.join(CAR_DIR, "hypercar_lemans_v24.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_car,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_image_format="JPEG",
        export_jpeg_quality=86,
    )
    print(f"EXPORTED hypercar_lemans_v24.glb: {os.path.getsize(out_car)/1024.0:.1f} KB")


def build_fia_jumbotron():
    """Giant FIA Broadcast LED Telemetry & Leaderboard Tower with Cycles AO (1 object!)."""
    clear_scene()
    scr_tex = os.path.join(KIT_DIR, "fia_jumbotron_screen.jpg")
    mat_steel = make_mat("MAT_JumboSteel", (0.20, 0.22, 0.26), pbr_prefix="metal", uv_scale=1.6, metallic=0.88, roughness=0.30)
    mat_conc = make_mat("MAT_JumboConc", (0.58, 0.58, 0.56), pbr_prefix="concrete", uv_scale=1.3, metallic=0.0, roughness=0.76)
    mat_red = make_mat("MAT_JumboRed", (0.86, 0.07, 0.09), metallic=0.35, roughness=0.25, clearcoat=0.7)
    mat_screen = make_mat("MAT_JumboScreen", (1.0, 1.0, 1.0), tex_path=scr_tex, metallic=0.05, roughness=0.18, emit_from_tex=1.85)
    mat_beacon = make_mat("MAT_JumboBeacon", (1.0, 0.14, 0.08), emission=(1.0, 0.14, 0.08), emission_strength=4.5)

    # Reinforced concrete base + twin heavy steel truss support pylons
    add_box("Jumbo_Base", (0.0, 0.0, 0.6), (11.5, 3.6, 1.2), mat_conc, bevel_w=0.10)
    for sx in (-3.8, 3.8):
        add_box(f"Pylon_{int(sx)}", (sx, 0.0, 4.4), (1.1, 1.2, 6.8), mat_steel, bevel_w=0.06)
    add_box("Pylon_Cross", (0.0, 0.0, 4.2), (7.6, 0.65, 0.65), mat_steel, bevel_w=0.04)

    # Giant Broadcast LED Cabinet Housing (13.6m wide x 7.0m tall) + Crimson FIA Crown Header
    add_box("Jumbo_Cabinet", (0.0, 0.0, 10.6), (13.6, 1.5, 7.0), mat_steel, bevel_w=0.12)
    add_box("Jumbo_RedCrown", (0.0, 0.0, 14.35), (13.8, 1.65, 0.55), mat_red, bevel_w=0.05)
    for bx in (-6.4, 6.4):
        add_box(f"Beacon_{int(bx)}", (bx, 0.0, 14.85), (0.35, 0.35, 0.35), mat_beacon)

    # Dedicated UV-mapped Broadcast LED Screen Quad on BOTH -Y (front) and +Y (back) faces!
    for idx, sy in enumerate((-0.78, 0.78)):
        bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, sy, 10.6), rotation=(math.radians(90), 0.0, 0.0 if sy < 0 else math.pi))
        sc = bpy.context.active_object
        sc.name = f"Jumbo_Screen_{idx}"
        sc.scale = (12.6, 6.2, 1.0)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        sc.data.materials.append(mat_screen)

    # Bake Cycles AO on structural steel/concrete (skipping emissive screen!) and join to 1 object
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 10
    scene.cycles.use_denoising = False
    scene.cycles.bake_type = "AO"
    scene.render.bake.target = "VERTEX_COLORS"

    mesh_objs = [o for o in bpy.context.collection.objects if o.type == "MESH"]
    for obj in mesh_objs:
        me = obj.data
        if "CyclesAO" not in me.color_attributes:
            me.color_attributes.new(name="CyclesAO", type="BYTE_COLOR", domain="CORNER")
        me.color_attributes.active_color = me.color_attributes["CyclesAO"]
        me.color_attributes.render_color_index = list(me.color_attributes).index(me.color_attributes["CyclesAO"])

    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.bake(type="AO")

    for obj in mesh_objs:
        ca = obj.data.color_attributes.get("CyclesAO")
        if ca:
            for item in ca.data:
                v = 0.50 + 0.50 * item.color[0]
                item.color[0] = v; item.color[1] = v; item.color[2] = v; item.color[3] = 1.0

    for mat in bpy.data.materials:
        if not mat.use_nodes or mat.name in ("MAT_JumboScreen", "MAT_JumboBeacon"):
            continue
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if not bsdf:
            continue
        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "CyclesAO"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"; mix.inputs["Factor"].default_value = 1.0
        base_in = bsdf.inputs["Base Color"]
        if base_in.is_linked:
            src = base_in.links[0].from_socket
            nt.links.remove(base_in.links[0])
            nt.links.new(src, mix.inputs["A"])
        else:
            mix.inputs["A"].default_value = tuple(base_in.default_value)
        nt.links.new(vcol.outputs["Color"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], base_in)

    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in ms:
        o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()

    out_j = os.path.join(KIT_DIR, "kit_fia_jumbotron_aaa.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_j,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_image_format="JPEG",
        export_jpeg_quality=86,
    )
    print(f"EXPORTED kit_fia_jumbotron_aaa.glb: {os.path.getsize(out_j)/1024.0:.1f} KB")


if __name__ == "__main__":
    build_lemans_hypercar()
    build_fia_jumbotron()
