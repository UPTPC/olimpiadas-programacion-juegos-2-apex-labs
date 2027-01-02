import bpy
import math
import os

BLDG_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_buildings"
KIT_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_kit"
PBR_DIR = r"C:\Juegos\olimpiadas\assets_pro\pbr_textures"
ASSETS_DIR = r"C:\Juegos\olimpiadas\assets_pro"
os.makedirs(BLDG_DIR, exist_ok=True)
os.makedirs(KIT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _find_pbr(prefix, kind):
    for ext in ("jpg", "png"):
        p = os.path.join(PBR_DIR, f"{prefix}_{kind}.{ext}")
        if os.path.exists(p):
            return p
    return None


def make_mat(name, tint, tex_path=None, pbr_prefix=None, uv_scale=1.2, metallic=0.0, roughness=0.55, clearcoat=0.0, emission=None, emission_strength=0.0, emit_from_tex=0.0):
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
            nm.inputs["Strength"].default_value = 0.82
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


def box_uv(obj, scale=0.14):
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


def add_box(name, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel_w=0.0, uv_scale=0.14):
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


def bake_ao_join_and_export(out_path):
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

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_image_format="JPEG",
        export_jpeg_quality=84,
    )
    print(f"EXPORTED {os.path.basename(out_path)}: {os.path.getsize(out_path)/1024.0:.1f} KB")


def build_modern_villa_aaa():
    """Luxury 2-Story Contemporary Architectural Villa (Forza Horizon / Miami / Beverly Hills style) — 14x10x8.2m."""
    clear_scene()
    sky_tex = os.path.join(ASSETS_DIR, "us_skyscraper_facade.jpg")
    mat_stucco = make_mat("MAT_VillaConcrete", (0.90, 0.88, 0.84), pbr_prefix="concrete", uv_scale=1.4, metallic=0.0, roughness=0.64)
    mat_stone = make_mat("MAT_VillaStone", (0.48, 0.46, 0.44), pbr_prefix="concrete", uv_scale=1.6, metallic=0.0, roughness=0.78)
    mat_wood = make_mat("MAT_CedarSlat", (0.46, 0.27, 0.14), metallic=0.0, roughness=0.58)
    mat_dark = make_mat("MAT_VillaSteel", (0.12, 0.13, 0.15), pbr_prefix="metal", uv_scale=1.6, metallic=0.84, roughness=0.30)
    mat_glass = make_mat("MAT_VillaGlass", (0.90, 0.82, 0.64), tex_path=sky_tex, uv_scale=1.4, metallic=0.82, roughness=0.06, clearcoat=1.0, emit_from_tex=0.52)
    mat_led = make_mat("MAT_VillaSoffitLED", (1.0, 0.86, 0.58), emission=(1.0, 0.84, 0.54), emission_strength=3.0)

    # Deep stone plinth foundation (-2.2m..+0.4m) so it sits grounded on every coastal hill!
    add_box("Villa_Foundation", (0.0, 0.0, -0.9), (14.4, 10.4, 2.6), mat_stone, bevel_w=0.08)

    # Ground floor interlocking volume + cedar garage door + floor-to-ceiling living room glass
    add_box("Villa_GroundMain", (-1.5, 0.0, 2.0), (10.6, 8.8, 3.6), mat_stucco, bevel_w=0.08)
    add_box("Villa_GlassWall1", (-2.6, -4.45, 2.0), (6.4, 0.22, 3.0), mat_glass)
    add_box("Villa_GlassWall1B", (-2.6, 4.45, 2.0), (6.4, 0.22, 3.0), mat_glass)
    add_box("Villa_GarageWing", (4.8, 0.6, 1.9), (4.6, 7.6, 3.4), mat_stone, bevel_w=0.08)
    add_box("Villa_CedarDoor", (4.8, -3.24, 1.6), (3.6, 0.14, 2.4), mat_wood)

    # Cantilevered Upper Floor Slab + Master Suite + Glass Balcony + Cedar Sun Louvers
    add_box("Villa_MidSlab", (-0.6, -0.4, 3.95), (14.6, 10.2, 0.45), mat_dark, bevel_w=0.06)
    add_box("Villa_UpperSuite", (-1.8, 0.4, 5.85), (10.2, 8.2, 3.4), mat_stucco, bevel_w=0.08)
    add_box("Villa_UpperGlass", (-1.8, -3.76, 5.85), (8.4, 0.22, 2.8), mat_glass)
    add_box("Villa_UpperGlassB", (-1.8, 4.56, 5.85), (8.4, 0.22, 2.8), mat_glass)
    # Cedar architectural vertical privacy louvers on upper corner
    for li in range(5):
        add_box(f"CedarLouver_{li}", (3.4 + li * 0.42, -3.5, 5.85), (0.14, 0.32, 3.3), mat_wood)
    # Glass balcony balustrade across cantilevered terrace
    add_box("Villa_BalcGlass", (0.2, -5.35, 4.70), (13.4, 0.10, 1.05), mat_glass)
    add_box("Villa_BalcRail", (0.2, -5.35, 5.24), (13.5, 0.14, 0.08), mat_dark)

    # Dramatic Cantilevered Flat Roof Overhang + Warm Soffit Architectural LED Strip
    add_box("Villa_RoofOverhang", (-0.8, -0.2, 7.80), (15.2, 11.2, 0.48), mat_dark, bevel_w=0.08)
    add_box("Villa_SoffitLED", (-0.8, -4.9, 7.52), (13.6, 0.18, 0.10), mat_led)

    bake_ao_join_and_export(os.path.join(BLDG_DIR, "bldg_modern_villa_aaa.glb"))


def build_traffic_signal_aaa():
    """Authentic US MUTCD Cantilever Traffic Signal Assembly (arm extends along -Y in Blender -> +Z in Godot!)."""
    clear_scene()
    mat_steel = make_mat("MAT_SignalSteel", (0.48, 0.51, 0.55), pbr_prefix="metal", uv_scale=1.6, metallic=0.86, roughness=0.30)
    mat_housing = make_mat("MAT_SignalBlack", (0.07, 0.08, 0.09), metallic=0.45, roughness=0.42)
    mat_yellow = make_mat("MAT_SignalYellow", (0.94, 0.72, 0.06), metallic=0.15, roughness=0.34)
    mat_sign = make_mat("MAT_StreetSignGreen", (0.05, 0.40, 0.18), metallic=0.15, roughness=0.36)
    mat_red = make_mat("MAT_TrafficRed", (1.0, 0.08, 0.06), emission=(1.0, 0.08, 0.06), emission_strength=4.5)
    mat_amb = make_mat("MAT_TrafficAmber", (1.0, 0.62, 0.04), emission=(1.0, 0.60, 0.04), emission_strength=2.2)
    mat_grn = make_mat("MAT_TrafficGreen", (0.08, 1.0, 0.36), emission=(0.08, 1.0, 0.36), emission_strength=5.5)

    # Concrete plinth + octagonal steel base + tapered 7.2m mast
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.30, depth=0.45, location=(0.0, 0.0, 0.22))
    base = bpy.context.active_object; base.name = "Signal_Base"; base.data.materials.append(mat_housing); box_uv(base, 0.5)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.17, radius2=0.10, depth=7.2, location=(0.0, 0.0, 3.85))
    mast = bpy.context.active_object; mast.name = "Signal_Mast"; mast.data.materials.append(mat_steel); box_uv(mast, 0.3)

    # Cantilever boom arm extending toward -Y (which exports to +Z in Godot!)
    add_box("Signal_Boom", (0.0, -2.6, 6.95), (0.14, 5.4, 0.14), mat_steel, rot=(math.radians(-4), 0.0, 0.0), bevel_w=0.02)
    # Green street-name sign plate mounted on arm
    add_box("Signal_StreetSign", (0.0, -1.35, 7.18), (0.06, 1.65, 0.42), mat_sign, bevel_w=0.01)

    # Dual sculpted 3-lens traffic signal heads hanging at Y = -3.1m and Y = -4.8m
    for idx, hy in enumerate((-3.1, -4.85)):
        # Yellow retro-reflective backplate + black housing
        add_box(f"HeadBack_{idx}", (0.0, hy, 6.32), (0.58, 0.06, 1.24), mat_yellow, bevel_w=0.02)
        add_box(f"HeadBox_{idx}", (0.0, hy, 6.32), (0.42, 0.34, 1.08), mat_housing, bevel_w=0.02)
        # 3 LED lenses (Red top, Amber mid, Green bottom) on both +X and -X faces (road traffic faces ±X!)
        for li, (lz, lmat) in enumerate(((6.64, mat_red), (6.32, mat_amb), (6.00, mat_grn))):
            for sx in (-1.0, 1.0):
                add_box(f"Lens_{idx}_{li}_{int(sx)}", (sx * 0.22, hy, lz), (0.05, 0.22, 0.22), lmat)
                # Hooded sun visor above each lens
                add_box(f"Visor_{idx}_{li}_{int(sx)}", (sx * 0.30, hy, lz + 0.12), (0.18, 0.24, 0.04), mat_housing)

    bake_ao_join_and_export(os.path.join(KIT_DIR, "kit_traffic_signal_aaa.glb"))


if __name__ == "__main__":
    build_modern_villa_aaa()
    build_traffic_signal_aaa()
