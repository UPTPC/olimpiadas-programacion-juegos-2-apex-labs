import bpy
import math
import os

OUT_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_buildings"
PBR_DIR = r"C:\Juegos\olimpiadas\assets_pro\pbr_textures"
ASSETS_DIR = r"C:\Juegos\olimpiadas\assets_pro"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _find_pbr(prefix, kind):
    for ext in ("jpg", "png"):
        p = os.path.join(PBR_DIR, f"{prefix}_{kind}.{ext}")
        if os.path.exists(p):
            return p
    return None


def make_mat(name, tint, tex_path=None, pbr_prefix=None, uv_scale=1.0, metallic=0.0, roughness=0.5, clearcoat=0.0, emission=None, emission_strength=0.0, emit_from_tex=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs and clearcoat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = clearcoat
        bsdf.inputs["Coat Roughness"].default_value = 0.04
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
        return mat

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    if tex_path and os.path.exists(tex_path):
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = bpy.data.images.load(tex_path, check_existing=True)
        nt.links.new(mp.outputs["Vector"], tx.inputs["Vector"])
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.blend_type = "MULTIPLY"
        mx.inputs["Factor"].default_value = 0.85
        mx.inputs["B"].default_value = (*tint, 1.0)
        nt.links.new(tx.outputs["Color"], mx.inputs["A"])
        nt.links.new(mx.outputs["Result"], bsdf.inputs["Base Color"])
        if emit_from_tex > 0.0:
            nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_from_tex
    elif pbr_prefix:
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


def box_uv(obj, scale=0.06):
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


def add_box(name, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel_w=0.0, uv_scale=0.06):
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
    box_uv(obj, uv_scale)
    return obj


def bake_ao_join_and_export(filename):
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
    if mesh_objs:
        bpy.context.view_layer.objects.active = mesh_objs[0]
        bpy.ops.object.bake(type="AO")

    for obj in mesh_objs:
        ca = obj.data.color_attributes.get("CyclesAO")
        if ca is None:
            continue
        for item in ca.data:
            v = 0.48 + 0.52 * item.color[0]
            item.color[0] = v
            item.color[1] = v
            item.color[2] = v
            item.color[3] = 1.0

    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if not bsdf:
            continue
        em_str = bsdf.inputs.get("Emission Strength")
        if em_str and em_str.default_value > 0.5:
            continue
        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "CyclesAO"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        base_in = bsdf.inputs["Base Color"]
        if base_in.is_linked:
            src = base_in.links[0].from_socket
            nt.links.remove(base_in.links[0])
            nt.links.new(src, mix.inputs["A"])
        else:
            mix.inputs["A"].default_value = tuple(base_in.default_value)
        nt.links.new(vcol.outputs["Color"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], base_in)

    # Lossless 1-object merge
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    if len(ms) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in ms:
            o.select_set(True)
        bpy.context.view_layer.objects.active = ms[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.object.join()

    out_p = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_p,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_image_format="JPEG",
        export_jpeg_quality=84,
    )
    print(f"EXPORTED {filename}: {os.path.getsize(out_p)/1024.0:.1f} KB")


def build_glass_tower_aaa():
    """1. Luxury Stepped Glass Skyscraper (Brickell / Dubai style) — 20x20x56m with 3D Curtain Wall Fins, Glowing Lobby & Crown Spires."""
    clear_scene()
    sky_tex = os.path.join(ASSETS_DIR, "us_skyscraper_facade.jpg")
    mat_glass = make_mat("MAT_SkyGlass", (0.62, 0.78, 0.94), tex_path=sky_tex, uv_scale=1.0, metallic=0.86, roughness=0.08, clearcoat=1.0, emit_from_tex=0.22)
    mat_alu = make_mat("MAT_CurtainAlu", (0.58, 0.62, 0.68), pbr_prefix="metal", uv_scale=1.8, metallic=0.88, roughness=0.26)
    mat_dark = make_mat("MAT_SteelFrame", (0.14, 0.16, 0.19), pbr_prefix="metal", uv_scale=1.8, metallic=0.84, roughness=0.32)
    mat_stone = make_mat("MAT_PodiumStone", (0.72, 0.70, 0.66), pbr_prefix="concrete", uv_scale=1.4, metallic=0.0, roughness=0.68)
    mat_lobby = make_mat("MAT_LobbyGlow", (0.95, 0.82, 0.60), tex_path=sky_tex, uv_scale=1.6, metallic=0.82, roughness=0.08, clearcoat=1.0, emit_from_tex=0.65)
    mat_crown = make_mat("MAT_CrownLED", (0.20, 0.85, 1.0), emission=(0.20, 0.85, 1.0), emission_strength=3.6)

    # 1. Double-height grand lobby podium (0..7.5m)
    add_box("Podium_Base", (0.0, 0.0, 3.6), (21.0, 21.0, 7.2), mat_stone, bevel_w=0.14, uv_scale=0.12)
    add_box("Podium_LobbyGlass", (0.0, 0.0, 3.2), (21.4, 16.0, 5.2), mat_lobby)
    add_box("Podium_LobbyGlass2", (0.0, 0.0, 3.2), (16.0, 21.4, 5.2), mat_lobby)
    # Grand cantilevered entrance canopy + colonnade piers
    add_box("Podium_Canopy", (0.0, 0.0, 6.4), (23.2, 23.2, 0.55), mat_alu, bevel_w=0.08, uv_scale=0.12)
    for cx in (-9.6, -4.8, 0.0, 4.8, 9.6):
        for sy in (-10.6, 10.6):
            add_box(f"ColX_{int(cx)}_{int(sy)}", (cx, sy, 3.2), (0.65, 0.65, 6.4), mat_dark, bevel_w=0.04)
            add_box(f"ColY_{int(cx)}_{int(sy)}", (sy, cx, 3.2), (0.65, 0.65, 6.4), mat_dark, bevel_w=0.04)

    # 2. Main Glass Curtain-Wall Shaft (7.2..42.0m) with 3D protruding aluminum vertical fins & floor spandrels!
    add_box("Tower_MainCore", (0.0, 0.0, 24.6), (17.6, 17.6, 34.8), mat_glass, uv_scale=0.045)
    for fi in range(-3, 4):
        off = fi * 2.6
        add_box(f"FinX_A_{fi}", (off, 8.95, 24.6), (0.28, 0.42, 34.8), mat_alu)
        add_box(f"FinX_B_{fi}", (off, -8.95, 24.6), (0.28, 0.42, 34.8), mat_alu)
        add_box(f"FinY_A_{fi}", (8.95, off, 24.6), (0.42, 0.28, 34.8), mat_alu)
        add_box(f"FinY_B_{fi}", (-8.95, off, 24.6), (0.42, 0.28, 34.8), mat_alu)
    for hz in (14.0, 21.0, 28.0, 35.0, 41.8):
        add_box(f"Spandrel_{int(hz)}", (0.0, 0.0, hz), (18.4, 18.4, 0.65), mat_dark, bevel_w=0.06)

    # 3. Upper Penthouse Setback Tier (42.0..53.5m) + Illuminated Architectural Crown + Spires
    add_box("Penthouse_Core", (0.0, 0.0, 47.6), (13.4, 13.4, 11.2), mat_glass, uv_scale=0.05)
    add_box("Penthouse_Frame", (0.0, 0.0, 53.4), (14.2, 14.2, 0.85), mat_alu, bevel_w=0.08)
    add_box("Crown_LED", (0.0, 0.0, 53.95), (14.0, 14.0, 0.34), mat_crown)
    add_box("Roof_MechBox", (0.0, 0.0, 55.2), (8.2, 8.2, 2.4), mat_dark, bevel_w=0.08)
    for sx in (-2.2, 2.2):
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.22, radius2=0.04, depth=9.5, location=(sx, 0.0, 61.0))
        sp = bpy.context.active_object
        sp.name = f"Spire_{int(sx)}"
        sp.data.materials.append(mat_alu)
        box_uv(sp, 0.2)

    bake_ao_join_and_export("bldg_glass_tower_aaa.glb")


def build_miami_condo_aaa():
    """2. Luxury Stepped Miami Balcony Condo Tower — 22x18x44m with 3D Wrap-Around Balconies, Glass Railings & Rooftop Pergola."""
    clear_scene()
    sky_tex = os.path.join(ASSETS_DIR, "us_skyscraper_facade.jpg")
    mat_stucco = make_mat("MAT_MiamiConcrete", (0.88, 0.86, 0.82), pbr_prefix="concrete", uv_scale=1.5, metallic=0.0, roughness=0.62)
    mat_glass = make_mat("MAT_CondoGlass", (0.12, 0.24, 0.34), tex_path=sky_tex, uv_scale=1.0, metallic=0.88, roughness=0.06, clearcoat=1.0, emit_from_tex=0.18)
    mat_rail = make_mat("MAT_BalconyGlass", (0.16, 0.36, 0.48), metallic=0.78, roughness=0.08, clearcoat=0.9)
    mat_trim = make_mat("MAT_DarkAlu", (0.15, 0.17, 0.20), pbr_prefix="metal", uv_scale=1.5, metallic=0.82, roughness=0.30)
    mat_warm = make_mat("MAT_CondoWarmLED", (0.96, 0.84, 0.62), tex_path=sky_tex, uv_scale=1.5, metallic=0.82, roughness=0.08, clearcoat=1.0, emit_from_tex=0.62)

    # Podium with backlit retail lobby
    add_box("Condo_Podium", (0.0, 0.0, 3.0), (22.0, 18.0, 6.0), mat_stucco, bevel_w=0.12, uv_scale=0.12)
    add_box("Condo_RetailGlow", (0.0, 0.0, 2.5), (22.3, 14.0, 4.0), mat_warm)
    add_box("Condo_RetailGlow2", (0.0, 0.0, 2.5), (18.0, 18.3, 4.0), mat_warm)

    # Main Recessed Glass Core (6.0..38.0m)
    add_box("Condo_GlassCore", (0.0, 0.0, 22.0), (17.6, 13.6, 32.0), mat_glass, uv_scale=0.05)

    # 8 tiers of sculpted cantilevered wrap-around concrete balconies + glass balustrades!
    for bi in range(8):
        z = 6.2 + bi * 4.0
        w_b = 21.6 if bi < 6 else 18.8
        d_b = 17.6 if bi < 6 else 15.2
        add_box(f"BalcSlab_{bi}", (0.0, 0.0, z), (w_b, d_b, 0.52), mat_stucco, bevel_w=0.07, uv_scale=0.12)
        # Perimeter glass railings on all 4 sides
        add_box(f"RailN_{bi}", (0.0, d_b * 0.5 - 0.12, z + 0.72), (w_b - 0.2, 0.10, 0.92), mat_rail)
        add_box(f"RailS_{bi}", (0.0, -d_b * 0.5 + 0.12, z + 0.72), (w_b - 0.2, 0.10, 0.92), mat_rail)
        add_box(f"RailE_{bi}", (w_b * 0.5 - 0.12, 0.0, z + 0.72), (0.10, d_b - 0.2, 0.92), mat_rail)
        add_box(f"RailW_{bi}", (-w_b * 0.5 + 0.12, 0.0, z + 0.72), (0.10, d_b - 0.2, 0.92), mat_rail)

    # Structural corner concrete shear fins
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(f"ShearFin_{int(sx)}_{int(sy)}", (sx * 8.9, sy * 6.9, 22.0), (1.4, 1.4, 32.4), mat_stucco, bevel_w=0.08, uv_scale=0.12)

    # Rooftop Penthouse + Architectural Pergola Crown + Warm Uplight Band
    add_box("Roof_Penthouse", (0.0, 0.0, 40.5), (14.0, 10.6, 4.8), mat_glass, uv_scale=0.06)
    add_box("Roof_PergolaCap", (0.0, 0.0, 43.2), (17.2, 13.4, 0.65), mat_stucco, bevel_w=0.08, uv_scale=0.12)
    add_box("Roof_WarmCrown", (0.0, 0.0, 42.8), (16.8, 13.0, 0.24), mat_warm)
    add_box("Roof_HVAC", (0.0, 0.0, 44.3), (6.5, 4.5, 1.6), mat_trim, bevel_w=0.06)

    bake_ao_join_and_export("bldg_miami_condo_aaa.glb")


def build_brooklyn_loft_aaa():
    """3. Authentic NYC Brick & Limestone Loft Building — 18x16x28m with Real Brick Facade, 3D Cornices, Storefront Awning & Rooftop Water Tower."""
    clear_scene()
    brick_tex = os.path.join(ASSETS_DIR, "us_brick_facade.jpg")
    mat_brick = make_mat("MAT_NYCBrick", (0.86, 0.72, 0.66), tex_path=brick_tex, uv_scale=1.0, metallic=0.0, roughness=0.78)
    mat_stone = make_mat("MAT_Limestone", (0.74, 0.71, 0.65), pbr_prefix="concrete", uv_scale=1.4, metallic=0.0, roughness=0.74)
    mat_iron = make_mat("MAT_CastIron", (0.12, 0.13, 0.15), pbr_prefix="metal", uv_scale=1.6, metallic=0.84, roughness=0.38)
    mat_wood = make_mat("MAT_WaterTowerWood", (0.42, 0.28, 0.18), metallic=0.0, roughness=0.82)
    mat_shop = make_mat("MAT_CafeGlow", (0.96, 0.80, 0.54), tex_path=brick_tex, uv_scale=1.4, metallic=0.65, roughness=0.12, clearcoat=0.9, emit_from_tex=0.58)
    mat_awning = make_mat("MAT_AwningRed", (0.74, 0.10, 0.12), metallic=0.0, roughness=0.65)

    # Limestone Ground Floor + Illuminated Storefront Windows + Red Awning
    add_box("Loft_StoneBase", (0.0, 0.0, 2.8), (18.4, 16.4, 5.6), mat_stone, bevel_w=0.10, uv_scale=0.12)
    add_box("Loft_ShopWindows", (0.0, 0.0, 2.4), (18.7, 13.0, 3.6), mat_shop)
    add_box("Loft_ShopWindows2", (0.0, 0.0, 2.4), (15.0, 16.7, 3.6), mat_shop)
    add_box("Loft_BaseCornice", (0.0, 0.0, 5.8), (19.0, 17.0, 0.55), mat_stone, bevel_w=0.08)
    for sy in (-8.6, 8.6):
        add_box(f"Awning_{int(sy)}", (0.0, sy, 4.35), (15.6, 1.35, 0.35), mat_awning, rot=(math.radians(18 if sy > 0 else -18), 0.0, 0.0))

    # Main Brick Body (5.8..26.0m) with Real Photographic Brick Texture + 3D Stone Stringcourses & Parapet Cornice
    add_box("Loft_BrickBody", (0.0, 0.0, 15.9), (18.0, 16.0, 20.2), mat_brick, uv_scale=0.055)
    for hz in (12.5, 19.2):
        add_box(f"StringCourse_{int(hz)}", (0.0, 0.0, hz), (18.5, 16.5, 0.42), mat_stone, bevel_w=0.05)
    # Ornate heavy top cornice & parapet wall
    add_box("Loft_TopCornice", (0.0, 0.0, 26.2), (19.4, 17.4, 0.95), mat_iron, bevel_w=0.10)
    add_box("Loft_Parapet", (0.0, 0.0, 27.1), (18.4, 16.4, 1.10), mat_brick, bevel_w=0.06, uv_scale=0.06)

    # Iconic NYC Wooden Rooftop Water Tower on steel trestle legs + HVAC!
    tx, ty = 4.2, -3.5
    for lx in (-1.1, 1.1):
        for ly in (-1.1, 1.1):
            add_box(f"WT_Leg_{int(lx)}_{int(ly)}", (tx + lx, ty + ly, 29.0), (0.24, 0.24, 3.2), mat_iron)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=1.85, depth=3.4, location=(tx, ty, 32.1))
    tank = bpy.context.active_object
    tank.name = "WT_Tank"
    tank.data.materials.append(mat_wood)
    box_uv(tank, 0.2)
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=2.05, radius2=0.10, depth=1.6, location=(tx, ty, 34.6))
    roof_c = bpy.context.active_object
    roof_c.name = "WT_Roof"
    roof_c.data.materials.append(mat_iron)
    box_uv(roof_c, 0.2)

    add_box("Loft_StairBulkhead", (-4.0, 2.5, 29.2), (4.8, 4.2, 3.6), mat_stone, bevel_w=0.08)

    bake_ao_join_and_export("bldg_brooklyn_loft_aaa.glb")


def build_cyber_hq_aaa():
    """4. Neo-Futuristic Corporate Diagrid HQ Tower — 20x20x52m with Steel Exo-Frame, Vertical Neon Blades & Rooftop Helipad."""
    clear_scene()
    sky_tex = os.path.join(ASSETS_DIR, "us_skyscraper_facade.jpg")
    mat_glass = make_mat("MAT_CyberGlass", (0.26, 0.42, 0.62), tex_path=sky_tex, uv_scale=1.0, metallic=0.90, roughness=0.05, clearcoat=1.0, emit_from_tex=0.28)
    mat_steel = make_mat("MAT_ExoSteel", (0.20, 0.22, 0.26), pbr_prefix="metal", uv_scale=1.6, metallic=0.88, roughness=0.28)
    mat_neon_c = make_mat("MAT_NeonCyan", (0.10, 0.90, 1.0), emission=(0.10, 0.90, 1.0), emission_strength=4.2)
    mat_neon_a = make_mat("MAT_HelipadAmber", (1.0, 0.68, 0.08), emission=(1.0, 0.65, 0.06), emission_strength=3.8)
    mat_conc = make_mat("MAT_HeliConcrete", (0.32, 0.34, 0.38), pbr_prefix="concrete", uv_scale=1.4, metallic=0.0, roughness=0.72)

    # Dark Armored Podium + Main Glass Monolith (0..48m)
    add_box("HQ_Podium", (0.0, 0.0, 3.5), (21.6, 21.6, 7.0), mat_steel, bevel_w=0.14, uv_scale=0.12)
    add_box("HQ_Core", (0.0, 0.0, 27.5), (18.4, 18.4, 41.0), mat_glass, uv_scale=0.045)

    # Corner Structural Exo-Steel Buttresses + Glowing Vertical Cyan Neon Blades!
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(f"ExoPillar_{int(sx)}_{int(sy)}", (sx * 9.3, sy * 9.3, 27.5), (1.35, 1.35, 42.0), mat_steel, bevel_w=0.08)
            add_box(f"NeonBlade_{int(sx)}_{int(sy)}", (sx * 9.85, sy * 9.85, 27.5), (0.28, 0.28, 40.5), mat_neon_c)

    # Horizontal Exo-Steel Collar Rings
    for hz in (15.0, 27.5, 40.0, 48.2):
        add_box(f"ExoRing_{int(hz)}", (0.0, 0.0, hz), (19.6, 19.6, 0.85), mat_steel, bevel_w=0.08)

    # Cantilevered Rooftop Helipad with Glowing Perimeter Aviation Lights!
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=8.6, depth=0.85, location=(0.0, 0.0, 49.4))
    pad = bpy.context.active_object
    pad.name = "HQ_Helipad"
    pad.data.materials.append(mat_conc)
    box_uv(pad, 0.1)
    # Glowing H marking on helipad
    add_box("Heli_H1", (-1.8, 0.0, 49.88), (0.65, 5.2, 0.08), mat_neon_a)
    add_box("Heli_H2", (1.8, 0.0, 49.88), (0.65, 5.2, 0.08), mat_neon_a)
    add_box("Heli_H3", (0.0, 0.0, 49.88), (3.6, 0.65, 0.08), mat_neon_a)
    for ai in range(8):
        ang = 2.0 * math.pi * ai / 8.0
        add_box(f"HeliLight_{ai}", (math.cos(ang) * 8.2, math.sin(ang) * 8.2, 50.0), (0.35, 0.35, 0.25), mat_neon_a)

    bake_ao_join_and_export("bldg_cyber_hq_aaa.glb")


if __name__ == "__main__":
    build_glass_tower_aaa()
    build_miami_condo_aaa()
    build_brooklyn_loft_aaa()
    build_cyber_hq_aaa()
