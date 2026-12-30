import bpy
import bmesh
import math
import os
from mathutils import Vector

KIT_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_kit"
PBR_DIR = r"C:\Juegos\olimpiadas\assets_pro\pbr_textures"
os.makedirs(KIT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _find_pbr(prefix, kind):
    for ext in ("jpg", "png"):
        p = os.path.join(PBR_DIR, f"{prefix}_{kind}.{ext}")
        if os.path.exists(p):
            return p
    return None


def make_pbr_mat(name, base_tint, pbr_prefix=None, uv_scale=2.0, metallic=0.0, roughness=0.55, clearcoat=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_tint, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs and clearcoat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = clearcoat
        bsdf.inputs["Coat Roughness"].default_value = 0.04
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
        return mat

    if pbr_prefix:
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
        nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

        alb_p = _find_pbr(pbr_prefix, "albedo")
        if alb_p:
            img_a = bpy.data.images.load(alb_p, check_existing=True)
            tex_a = nt.nodes.new("ShaderNodeTexImage")
            tex_a.image = img_a
            nt.links.new(mapping.outputs["Vector"], tex_a.inputs["Vector"])
            # Tint real PolyHaven albedo softly
            mix_t = nt.nodes.new("ShaderNodeMix")
            mix_t.data_type = "RGBA"
            mix_t.blend_type = "MULTIPLY"
            mix_t.inputs["Factor"].default_value = 0.85
            mix_t.inputs["B"].default_value = (*base_tint, 1.0)
            nt.links.new(tex_a.outputs["Color"], mix_t.inputs["A"])
            nt.links.new(mix_t.outputs["Result"], bsdf.inputs["Base Color"])

        nor_p = _find_pbr(pbr_prefix, "normal")
        if nor_p:
            img_n = bpy.data.images.load(nor_p, check_existing=True)
            img_n.colorspace_settings.name = "Non-Color"
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.image = img_n
            nt.links.new(mapping.outputs["Vector"], tex_n.inputs["Vector"])
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.85
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

        rgh_p = _find_pbr(pbr_prefix, "rough")
        if rgh_p:
            img_r = bpy.data.images.load(rgh_p, check_existing=True)
            img_r.colorspace_settings.name = "Non-Color"
            tex_r = nt.nodes.new("ShaderNodeTexImage")
            tex_r.image = img_r
            nt.links.new(mapping.outputs["Vector"], tex_r.inputs["Vector"])
            nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    return mat


def box_uv_project(obj, scale=0.25):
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


def add_box(name, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel_w=0.0, uv_scale=0.25):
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
    box_uv_project(obj, uv_scale)
    return obj


def bake_cycles_ao_vertex_colors():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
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
            src_sock = base_in.links[0].from_socket
            nt.links.remove(base_in.links[0])
            nt.links.new(src_sock, mix.inputs["A"])
        else:
            mix.inputs["A"].default_value = tuple(base_in.default_value)
        nt.links.new(vcol.outputs["Color"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], base_in)


def build_steel_truss_bridge():
    """Authentic AAA Warren Steel Truss Overpass Bridge with real PolyHaven PBR concrete abutments & painted steel + Cycles AO."""
    clear_scene()
    mat_steel = make_pbr_mat("MAT_BridgeSteel", (0.34, 0.36, 0.40), pbr_prefix="metal", uv_scale=1.5, metallic=0.82, roughness=0.38)
    mat_steel_dark = make_pbr_mat("MAT_BridgeSteelDark", (0.18, 0.20, 0.23), pbr_prefix="metal", uv_scale=1.5, metallic=0.86, roughness=0.34)
    mat_concrete = make_pbr_mat("MAT_BridgeConcrete", (0.68, 0.67, 0.64), pbr_prefix="concrete", uv_scale=1.2, metallic=0.0, roughness=0.78)
    mat_beacon = make_pbr_mat("MAT_AviationRed", (1.0, 0.12, 0.08), emission=(1.0, 0.12, 0.08), emission_strength=4.5)
    mat_underlamp = make_pbr_mat("MAT_UnderBridgeLED", (1.0, 0.85, 0.56), emission=(1.0, 0.82, 0.46), emission_strength=3.8)

    # Spans 29m wide along X (-14.5..+14.5), depth 4.4m along Y, clearance 7.2m..11.4m along Z
    SPAN = 29.0
    HALF = SPAN * 0.5

    # Reinforced concrete abutments on both sides
    for sx in (-1.0, 1.0):
        add_box(f"Abutment_Base_{int(sx)}", (sx * (HALF + 0.4), 0.0, 3.6), (3.2, 5.4, 7.2), mat_concrete, bevel_w=0.14)
        add_box(f"Abutment_Cap_{int(sx)}", (sx * (HALF + 0.4), 0.0, 7.35), (3.6, 5.8, 0.45), mat_concrete, bevel_w=0.08)
        # Main vertical steel end-portals
        for sy in (-1.9, 1.9):
            add_box(f"EndPost_{int(sx)}_{int(sy)}", (sx * (HALF - 0.5), sy, 9.4), (0.62, 0.62, 4.4), mat_steel_dark, bevel_w=0.05)

    # Lower deck plate girder + twin I-beam flanges + upper chords (front & back truss faces)
    add_box("Bridge_DeckSlab", (0.0, 0.0, 7.35), (SPAN + 1.0, 4.4, 0.55), mat_steel_dark, bevel_w=0.06)
    for sy in (-1.95, 1.95):
        add_box(f"Chord_Lower_{int(sy)}", (0.0, sy, 7.55), (SPAN + 0.6, 0.52, 0.68), mat_steel, bevel_w=0.05)
        add_box(f"Chord_Upper_{int(sy)}", (0.0, sy, 11.45), (SPAN - 0.8, 0.50, 0.58), mat_steel, bevel_w=0.05)

        # Diagonal Warren Truss Struts (8 bays across span)
        n_bays = 8
        bay_w = (SPAN - 1.4) / n_bays
        for bi in range(n_bays):
            x0 = -(SPAN - 1.4) * 0.5 + bi * bay_w
            xm = x0 + bay_w * 0.5
            ang = math.atan2(bay_w, 3.9) * (1.0 if bi % 2 == 0 else -1.0)
            length = math.hypot(bay_w, 3.9)
            add_box(f"Diag_{int(sy)}_{bi}", (xm, sy, 9.50), (0.32, 0.34, length), mat_steel, rot=(0.0, ang, 0.0), bevel_w=0.03)
            # Vertical stiffener post
            if bi > 0:
                add_box(f"Vert_{int(sy)}_{bi}", (x0, sy, 9.50), (0.28, 0.30, 3.85), mat_steel_dark, bevel_w=0.03)

    # Overhead lateral cross-bracing beams connecting front & back trusses
    for ci in range(-3, 4):
        cx = ci * 3.8
        add_box(f"CrossBeam_{ci}", (cx, 0.0, 11.45), (0.36, 4.1, 0.38), mat_steel_dark, bevel_w=0.03)

    # Under-bridge warm highway LED fixtures + rooftop aviation beacons
    for lx in (-7.5, 0.0, 7.5):
        add_box(f"UnderLampBox_{int(lx)}", (lx, 0.0, 7.02), (1.35, 0.45, 0.16), mat_steel_dark)
        add_box(f"UnderLampLED_{int(lx)}", (lx, 0.0, 6.92), (1.18, 0.32, 0.08), mat_underlamp)
    for bx in (-HALF + 0.5, HALF - 0.5):
        add_box(f"Beacon_{int(bx)}", (bx, 0.0, 11.88), (0.36, 0.36, 0.36), mat_beacon)

    bake_cycles_ao_vertex_colors()
    out_p = os.path.join(KIT_DIR, "kit_steel_bridge.glb")
    bpy.ops.export_scene.gltf(filepath=out_p, export_format="GLB", use_selection=False, export_apply=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=82)
    print(f"Exported {out_p}")


def build_led_streetlamp():
    """Ultra-lightweight (~220 tris) Sleek Architectural Highway LED Streetlamp with curved cantilever arm + PolyHaven metal PBR."""
    clear_scene()
    mat_pole = make_pbr_mat("MAT_LampSteel", (0.26, 0.28, 0.32), pbr_prefix="metal", uv_scale=2.0, metallic=0.86, roughness=0.30)
    mat_housing = make_pbr_mat("MAT_LampHousing", (0.12, 0.13, 0.16), metallic=0.80, roughness=0.28)
    mat_led = make_pbr_mat("MAT_StreetLED", (1.0, 0.88, 0.62), emission=(1.0, 0.84, 0.50), emission_strength=6.5)

    # Concrete plinth + bolted steel flange base
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.24, depth=0.32, location=(0.0, 0.0, 0.16))
    base = bpy.context.active_object
    base.name = "Lamp_BaseFlange"
    base.data.materials.append(mat_housing)
    box_uv_project(base, 0.5)

    # Tapered octagonal galvanized steel pole (7.2m tall)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.14, radius2=0.075, depth=7.2, location=(0.0, 0.0, 3.76))
    pole = bpy.context.active_object
    pole.name = "Lamp_Pole"
    pole.data.materials.append(mat_pole)
    box_uv_project(pole, 0.35)

    # Sleek angled highway cantilever arm extending toward -Y (which exports to +Z in Godot!)
    add_box("Lamp_ArmSegment1", (0.0, -0.58, 7.52), (0.11, 1.28, 0.10), mat_pole, rot=(math.radians(-16), 0.0, 0.0), bevel_w=0.015)
    add_box("Lamp_ArmSegment2", (0.0, -1.42, 7.72), (0.10, 0.62, 0.09), mat_pole, rot=(math.radians(-4), 0.0, 0.0), bevel_w=0.015)

    # Aerodynamic slim LED luminaire cobra-head + bright warm optic lens
    add_box("Lamp_LuminaireHead", (0.0, -1.85, 7.74), (0.42, 0.78, 0.13), mat_housing, bevel_w=0.025)
    add_box("Lamp_LEDLens", (0.0, -1.85, 7.66), (0.32, 0.62, 0.04), mat_led)

    out_p = os.path.join(KIT_DIR, "kit_led_streetlamp.glb")
    bpy.ops.export_scene.gltf(filepath=out_p, export_format="GLB", use_selection=False, export_apply=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=82)
    print(f"Exported {out_p}")


def upgrade_f1_paddock_pbr():
    """Re-build kit_f1_paddock.glb with real PolyHaven Concrete & Painted Metal PBR normal/roughness maps + Cycles AO."""
    clear_scene()
    mat_concrete = make_pbr_mat("MAT_PaddockConcrete", (0.64, 0.64, 0.66), pbr_prefix="concrete", uv_scale=1.5, metallic=0.0, roughness=0.74)
    mat_panel_dark = make_pbr_mat("MAT_PaddockDarkAlu", (0.20, 0.22, 0.25), pbr_prefix="metal", uv_scale=1.8, metallic=0.78, roughness=0.30)
    mat_panel_silver = make_pbr_mat("MAT_PaddockSilver", (0.76, 0.78, 0.82), pbr_prefix="metal", uv_scale=1.8, metallic=0.86, roughness=0.24)
    mat_glass = make_pbr_mat("MAT_PaddockGlass", (0.04, 0.08, 0.14), metallic=0.88, roughness=0.05, clearcoat=1.0)
    mat_garage_dark = make_pbr_mat("MAT_GarageInterior", (0.04, 0.045, 0.055), metallic=0.1, roughness=0.85)
    mat_shutter = make_pbr_mat("MAT_GarageShutter", (0.42, 0.44, 0.48), pbr_prefix="metal", uv_scale=2.5, metallic=0.75, roughness=0.36)
    mat_fia_red = make_pbr_mat("MAT_FIACrimson", (0.86, 0.07, 0.09), metallic=0.35, roughness=0.24, clearcoat=0.8)
    mat_led_warm = make_pbr_mat("MAT_PaddockLEDWarm", (1.0, 0.90, 0.74), emission=(1.0, 0.88, 0.68), emission_strength=2.8)
    mat_led_cyan = make_pbr_mat("MAT_TimingLED", (0.12, 0.82, 1.0), emission=(0.12, 0.82, 1.0), emission_strength=3.0)

    L = 56.0
    W = 13.0
    add_box("Paddock_Plinth", (0.0, 0.0, 0.25), (W + 1.4, L + 1.4, 0.50), mat_concrete, bevel_w=0.08)
    add_box("Paddock_CoreGround", (0.0, 0.0, 2.50), (W - 2.4, L - 1.2, 4.40), mat_garage_dark)

    num_bays = 8
    bay_len = (L - 4.0) / num_bays
    for bi in range(num_bays + 1):
        y_col = -(L - 4.0) * 0.5 + bi * bay_len
        for sx in (-1.0, 1.0):
            add_box(f"Bay_Pier_{bi}_{int(sx)}", (sx * (W * 0.5 - 0.55), y_col, 2.6), (1.10, 0.85, 4.6), mat_concrete, bevel_w=0.05)

    for bi in range(num_bays):
        y_mid = -(L - 4.0) * 0.5 + (bi + 0.5) * bay_len
        for sx in (-1.0, 1.0):
            add_box(f"Bay_Shutter_{bi}_{int(sx)}", (sx * (W * 0.5 - 0.95), y_mid, 3.85), (0.35, bay_len - 1.0, 1.35), mat_shutter)
            add_box(f"Bay_LED_{bi}_{int(sx)}", (sx * (W * 0.5 - 0.45), y_mid, 4.48), (0.28, bay_len - 1.4, 0.14), mat_led_warm)

    add_box("VIP_FloorSlab", (0.0, 0.0, 5.10), (W + 2.2, L + 1.2, 0.65), mat_panel_silver, bevel_w=0.08)
    add_box("VIP_GlassCore", (0.0, 0.0, 7.25), (W - 1.2, L - 2.4, 3.70), mat_glass)

    for mi in range(15):
        ym = -(L - 3.0) * 0.5 + mi * ((L - 3.0) / 14.0)
        for sx in (-1.0, 1.0):
            add_box(f"VIP_Mullion_{mi}_{int(sx)}", (sx * (W * 0.5 - 0.55), ym, 7.25), (0.24, 0.18, 3.75), mat_panel_dark)
            add_box(f"VIP_RailPost_{mi}_{int(sx)}", (sx * (W * 0.5 + 0.95), ym, 5.95), (0.08, 0.08, 1.05), mat_panel_silver)

    for sx in (-1.0, 1.0):
        add_box(f"VIP_Handrail_{int(sx)}", (sx * (W * 0.5 + 0.95), 0.0, 6.48), (0.12, L + 0.8, 0.10), mat_panel_silver)
        add_box(f"VIP_BalconyGlass_{int(sx)}", (sx * (W * 0.5 + 0.92), 0.0, 5.92), (0.06, L + 0.4, 0.85), mat_glass)

    add_box("Roof_MainDeck", (0.0, 0.0, 9.45), (W + 3.4, L + 2.6, 0.65), mat_panel_dark, bevel_w=0.10)
    add_box("Roof_AeroCanopy", (0.0, 0.0, 10.05), (W + 4.4, L + 3.2, 0.34), mat_panel_silver, bevel_w=0.08)
    for sx in (-1.0, 1.0):
        add_box(f"Roof_FIARedTrim_{int(sx)}", (sx * (W * 0.5 + 2.15), 0.0, 9.68), (0.22, L + 3.0, 0.42), mat_fia_red, bevel_w=0.04)

    ty = -20.5
    add_box("Tower_Shaft", (0.0, ty, 13.5), (7.6, 9.8, 7.6), mat_concrete, bevel_w=0.12)
    add_box("Tower_GlassBooth", (0.0, ty, 15.2), (8.6, 10.6, 3.2), mat_glass)
    add_box("Tower_MidBand", (0.0, ty, 13.2), (8.9, 10.9, 0.55), mat_panel_silver, bevel_w=0.06)
    add_box("Tower_RoofCap", (0.0, ty, 17.15), (9.4, 11.4, 0.65), mat_panel_dark, bevel_w=0.10)
    add_box("Tower_RedAccent", (0.0, ty, 17.55), (9.5, 11.5, 0.25), mat_fia_red)
    add_box("Tower_TimingStrip", (0.0, ty, 12.65), (8.8, 10.8, 0.32), mat_led_cyan)

    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.16, depth=4.8, location=(0.0, ty, 19.8))
    mast = bpy.context.active_object
    mast.name = "Tower_TelemetryMast"
    mast.data.materials.append(mat_panel_silver)
    box_uv_project(mast, 0.5)

    bake_cycles_ao_vertex_colors()
    out_p = os.path.join(KIT_DIR, "kit_f1_paddock.glb")
    bpy.ops.export_scene.gltf(filepath=out_p, export_format="GLB", use_selection=False, export_apply=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=82)
    print(f"Exported {out_p}")


if __name__ == "__main__":
    build_steel_truss_bridge()
    build_led_streetlamp()
    upgrade_f1_paddock_pbr()
