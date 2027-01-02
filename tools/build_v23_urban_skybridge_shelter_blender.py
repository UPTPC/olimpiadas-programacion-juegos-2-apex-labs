import bpy
import math
import os

KIT_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_kit"
PBR_DIR = r"C:\Juegos\olimpiadas\assets_pro\pbr_textures"
ASSETS_DIR = r"C:\Juegos\olimpiadas\assets_pro"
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


def box_uv(obj, scale=0.20):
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


def add_box(name, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel_w=0.0, uv_scale=0.20):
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

    out_p = os.path.join(KIT_DIR, filename)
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


def build_bus_shelter_aaa():
    """Modern Architectural Glass Transit Bus Shelter with Illuminated City-Light Ad Box & Cycles AO."""
    clear_scene()
    mat_steel = make_mat("MAT_ShelterSteel", (0.14, 0.16, 0.19), pbr_prefix="metal", uv_scale=1.8, metallic=0.86, roughness=0.28)
    mat_alu = make_mat("MAT_ShelterAlu", (0.72, 0.75, 0.79), metallic=0.90, roughness=0.22)
    mat_glass = make_mat("MAT_ShelterGlass", (0.10, 0.22, 0.30), metallic=0.82, roughness=0.06, clearcoat=1.0)
    mat_ad = make_mat("MAT_CityLightAd", (0.98, 0.38, 0.12), emission=(0.98, 0.42, 0.16), emission_strength=2.4)
    mat_led = make_mat("MAT_ShelterLED", (1.0, 0.92, 0.78), emission=(1.0, 0.90, 0.74), emission_strength=3.4)

    # Concrete curb plinth + sleek cantilevered dark-steel roof
    add_box("Shelter_Roof", (0.0, 0.0, 2.72), (5.2, 1.95, 0.14), mat_steel, bevel_w=0.025)
    add_box("Shelter_RoofLED", (0.0, 0.0, 2.63), (4.6, 0.18, 0.04), mat_led)

    # Rear structural mullions & tinted glass back panels
    for px in (-2.2, -0.5, 1.2):
        add_box(f"Post_{int(px*10)}", (px, 0.78, 1.36), (0.12, 0.12, 2.72), mat_steel, bevel_w=0.015)
    add_box("BackGlass", (-0.5, 0.78, 1.42), (3.3, 0.06, 2.25), mat_glass)

    # Illuminated vertical City-Light Advertising Kiosk on the right end
    add_box("AdKiosk_Frame", (2.15, 0.05, 1.36), (0.28, 1.55, 2.62), mat_steel, bevel_w=0.03)
    add_box("AdKiosk_Glow", (2.15, 0.05, 1.38), (0.31, 1.28, 2.10), mat_ad)

    # Brushed aluminum transit bench
    add_box("Bench_Seat", (-0.5, 0.32, 0.52), (2.8, 0.46, 0.08), mat_alu, bevel_w=0.015)
    for bx in (-1.6, 0.6):
        add_box(f"Bench_Leg_{int(bx*10)}", (bx, 0.32, 0.25), (0.08, 0.38, 0.50), mat_steel)

    bake_ao_join_and_export("kit_bus_shelter_aaa.glb")


def build_glass_skybridge_aaa():
    """Iconic AAA Enclosed Steel-and-Glass Urban Pedestrian Skybridge Overpass (Singapore/Tokyo/Miami F1 style!) — 28m span."""
    clear_scene()
    sky_tex = os.path.join(ASSETS_DIR, "us_skyscraper_facade.jpg")
    mat_steel = make_mat("MAT_SkybridgeSteel", (0.22, 0.24, 0.28), pbr_prefix="metal", uv_scale=1.6, metallic=0.88, roughness=0.28)
    mat_conc = make_mat("MAT_SkybridgeConc", (0.66, 0.65, 0.63), pbr_prefix="concrete", uv_scale=1.3, metallic=0.0, roughness=0.72)
    mat_glass = make_mat("MAT_SkybridgeGlass", (0.72, 0.86, 0.96), tex_path=sky_tex, uv_scale=1.4, metallic=0.86, roughness=0.06, clearcoat=1.0, emit_from_tex=0.45)
    mat_cyan = make_mat("MAT_SkybridgeCyan", (0.12, 0.88, 1.0), emission=(0.12, 0.88, 1.0), emission_strength=3.8)
    mat_warm = make_mat("MAT_SkybridgeWarm", (1.0, 0.88, 0.66), emission=(1.0, 0.86, 0.62), emission_strength=3.2)

    SPAN = 27.0
    HALF = SPAN * 0.5

    # Twin reinforced-concrete elevator/stair towers on both sides of the road
    for sx in (-1.0, 1.0):
        add_box(f"Tower_Conc_{int(sx)}", (sx * (HALF + 1.2), 0.0, 5.4), (3.4, 5.2, 10.8), mat_conc, bevel_w=0.14)
        add_box(f"Tower_Glass_{int(sx)}", (sx * (HALF + 1.2), -2.65, 5.2), (2.2, 0.18, 8.6), mat_glass)
        add_box(f"Tower_Cap_{int(sx)}", (sx * (HALF + 1.2), 0.0, 11.0), (3.8, 5.6, 0.45), mat_steel, bevel_w=0.08)

    # Suspended enclosed glass pedestrian gallery spanning the highway (Z = 6.8..10.4m)
    add_box("Gallery_FloorDeck", (0.0, 0.0, 6.85), (SPAN + 0.8, 4.2, 0.58), mat_steel, bevel_w=0.06)
    add_box("Gallery_RoofDeck", (0.0, 0.0, 10.45), (SPAN + 1.2, 4.6, 0.45), mat_steel, bevel_w=0.06)
    add_box("Gallery_GlassTube", (0.0, 0.0, 8.65), (SPAN - 0.6, 3.7, 3.15), mat_glass)

    # Sculpted exterior structural steel ribs + glowing cyan architectural light ribbons!
    for ri in range(-5, 6):
        rx = ri * 2.4
        for sy in (-1.98, 1.98):
            add_box(f"Rib_{ri}_{int(sy)}", (rx, sy, 8.65), (0.24, 0.24, 3.45), mat_steel, bevel_w=0.03)
    for sy in (-2.22, 2.22):
        add_box(f"CyanRibbon_Bot_{int(sy)}", (0.0, sy, 6.85), (SPAN + 0.4, 0.12, 0.16), mat_cyan)
        add_box(f"CyanRibbon_Top_{int(sy)}", (0.0, sy, 10.45), (SPAN + 0.8, 0.12, 0.16), mat_cyan)

    # Warm under-bridge highway downlights
    for lx in (-7.0, 0.0, 7.0):
        add_box(f"UnderLED_{int(lx)}", (lx, 0.0, 6.50), (1.4, 0.36, 0.10), mat_warm)

    bake_ao_join_and_export("kit_glass_skybridge_aaa.glb")


if __name__ == "__main__":
    build_bus_shelter_aaa()
    build_glass_skybridge_aaa()
