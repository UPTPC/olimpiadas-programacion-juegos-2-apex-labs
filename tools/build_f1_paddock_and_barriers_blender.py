import bpy
import bmesh
import math
import os
from mathutils import Vector

KIT_DIR = r"C:\Juegos\olimpiadas\assets_pro\blender_kit"
os.makedirs(KIT_DIR, exist_ok=True)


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
        bsdf.inputs["Coat Roughness"].default_value = 0.04
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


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
    return obj


def bake_cycles_ao_vertex_colors():
    """Fast Cycles CPU raytraced AO bake into COLOR_0 vertex color attribute, wired directly to Mix(MULTIPLY)->Base Color."""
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

    # Remap CyclesAO softly to [0.46 .. 1.0] directly on vertex color data so shadows add depth without turning black
    for obj in mesh_objs:
        ca = obj.data.color_attributes.get("CyclesAO")
        if ca is None:
            continue
        for item in ca.data:
            v = 0.46 + 0.54 * item.color[0]
            item.color[0] = v
            item.color[1] = v
            item.color[2] = v
            item.color[3] = 1.0

    # Wire ShaderNodeVertexColor -> Mix(MULTIPLY) -> Principled BSDF Base Color (glTF 2.0 COLOR_0 compliant!)
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if not bsdf:
            continue
        # Skip purely emissive strips
        em_str = bsdf.inputs.get("Emission Strength")
        if em_str and em_str.default_value > 0.5:
            continue
        base_col = tuple(bsdf.inputs["Base Color"].default_value)
        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "CyclesAO"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["A"].default_value = base_col
        nt.links.new(vcol.outputs["Color"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])


def build_f1_paddock():
    clear_scene()

    mat_concrete = make_mat("MAT_PaddockConcrete", (0.24, 0.25, 0.27), metallic=0.05, roughness=0.72)
    mat_panel_dark = make_mat("MAT_PaddockDarkAlu", (0.11, 0.12, 0.14), metallic=0.75, roughness=0.30)
    mat_panel_silver = make_mat("MAT_PaddockSilver", (0.68, 0.71, 0.75), metallic=0.86, roughness=0.24)
    mat_glass = make_mat("MAT_PaddockGlass", (0.04, 0.08, 0.13), metallic=0.85, roughness=0.06, clearcoat=1.0)
    mat_garage_dark = make_mat("MAT_GarageInterior", (0.04, 0.045, 0.055), metallic=0.1, roughness=0.85)
    mat_shutter = make_mat("MAT_GarageShutter", (0.32, 0.34, 0.38), metallic=0.72, roughness=0.38)
    mat_fia_red = make_mat("MAT_FIACrimson", (0.86, 0.07, 0.09), metallic=0.35, roughness=0.25, clearcoat=0.7)
    mat_led_warm = make_mat("MAT_PaddockLEDWarm", (1.0, 0.90, 0.74), emission=(1.0, 0.88, 0.68), emission_strength=2.6)
    mat_led_cyan = make_mat("MAT_TimingLED", (0.12, 0.82, 1.0), emission=(0.12, 0.82, 1.0), emission_strength=2.8)

    # Coordinate convention: Blender Z = Up, Y = Track length (-29..+29m = 58m), X = Depth (-7..+7m = 14m)
    L = 56.0
    W = 13.0

    # 1. Foundation Plinth + Ground Floor Core
    add_box("Paddock_Plinth", (0.0, 0.0, 0.25), (W + 1.4, L + 1.4, 0.50), mat_concrete, bevel_w=0.08)
    add_box("Paddock_CoreGround", (0.0, 0.0, 2.50), (W - 2.4, L - 1.2, 4.40), mat_garage_dark)

    # 2. 8 Pit-Lane Garage Bays (both +X and -X facades look pro so orientation never shows a blank wall!)
    num_bays = 8
    bay_len = (L - 4.0) / num_bays
    for bi in range(num_bays + 1):
        y_col = -(L - 4.0) * 0.5 + bi * bay_len
        for sx in (-1.0, 1.0):
            # Structural concrete/dark aluminum pier
            add_box(f"Bay_Pier_{bi}_{int(sx)}", (sx * (W * 0.5 - 0.55), y_col, 2.6), (1.10, 0.85, 4.6), mat_panel_dark, bevel_w=0.05)

    for bi in range(num_bays):
        y_mid = -(L - 4.0) * 0.5 + (bi + 0.5) * bay_len
        for sx in (-1.0, 1.0):
            # Partially open rolled metallic garage shutter at top of bay
            add_box(f"Bay_Shutter_{bi}_{int(sx)}", (sx * (W * 0.5 - 0.95), y_mid, 3.85), (0.35, bay_len - 1.0, 1.35), mat_shutter)
            # Overhead LED pit-bay light strip
            add_box(f"Bay_LED_{bi}_{int(sx)}", (sx * (W * 0.5 - 0.45), y_mid, 4.48), (0.28, bay_len - 1.4, 0.14), mat_led_warm)

    # 3. Second Floor VIP Paddock Club Slab + Cantilevered Balcony
    add_box("VIP_FloorSlab", (0.0, 0.0, 5.10), (W + 2.2, L + 1.2, 0.65), mat_panel_silver, bevel_w=0.08)
    add_box("VIP_GlassCore", (0.0, 0.0, 7.25), (W - 1.2, L - 2.4, 3.70), mat_glass)

    # Vertical architectural window mullions + glass balcony railings on both sides
    for mi in range(15):
        ym = -(L - 3.0) * 0.5 + mi * ((L - 3.0) / 14.0)
        for sx in (-1.0, 1.0):
            add_box(f"VIP_Mullion_{mi}_{int(sx)}", (sx * (W * 0.5 - 0.55), ym, 7.25), (0.24, 0.18, 3.75), mat_panel_dark)
            add_box(f"VIP_RailPost_{mi}_{int(sx)}", (sx * (W * 0.5 + 0.95), ym, 5.95), (0.08, 0.08, 1.05), mat_panel_silver)

    for sx in (-1.0, 1.0):
        add_box(f"VIP_Handrail_{int(sx)}", (sx * (W * 0.5 + 0.95), 0.0, 6.48), (0.12, L + 0.8, 0.10), mat_panel_silver)
        add_box(f"VIP_BalconyGlass_{int(sx)}", (sx * (W * 0.5 + 0.92), 0.0, 5.92), (0.06, L + 0.4, 0.85), mat_glass)

    # 4. Iconic Cantilevered Aerodynamic F1 Wing Roof + Crimson FIA Fascia Trim
    add_box("Roof_MainDeck", (0.0, 0.0, 9.45), (W + 3.4, L + 2.6, 0.65), mat_panel_dark, bevel_w=0.10)
    add_box("Roof_AeroCanopy", (0.0, 0.0, 10.05), (W + 4.4, L + 3.2, 0.34), mat_panel_silver, bevel_w=0.08)
    for sx in (-1.0, 1.0):
        add_box(f"Roof_FIARedTrim_{int(sx)}", (sx * (W * 0.5 + 2.15), 0.0, 9.68), (0.22, L + 3.0, 0.42), mat_fia_red, bevel_w=0.04)

    # 5. Race Control Tower (at Y = -21.0m, 18.5m tall with panoramic tilted glass & comms mast)
    ty = -20.5
    add_box("Tower_Shaft", (0.0, ty, 13.5), (7.6, 9.8, 7.6), mat_panel_dark, bevel_w=0.12)
    add_box("Tower_GlassBooth", (0.0, ty, 15.2), (8.6, 10.6, 3.2), mat_glass)
    add_box("Tower_MidBand", (0.0, ty, 13.2), (8.9, 10.9, 0.55), mat_panel_silver, bevel_w=0.06)
    add_box("Tower_RoofCap", (0.0, ty, 17.15), (9.4, 11.4, 0.65), mat_panel_dark, bevel_w=0.10)
    add_box("Tower_RedAccent", (0.0, ty, 17.55), (9.5, 11.5, 0.25), mat_fia_red)
    # Glowing cyan digital race-control timing strip wrapping the tower
    add_box("Tower_TimingStrip", (0.0, ty, 12.65), (8.8, 10.8, 0.32), mat_led_cyan)

    # Comms / Telemetry Mast on top of Race Control Tower
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.16, depth=4.8, location=(0.0, ty, 19.8))
    mast = bpy.context.active_object
    mast.name = "Tower_TelemetryMast"
    mast.data.materials.append(mat_panel_silver)

    # Apply bevels before baking AO
    for obj in list(bpy.context.collection.objects):
        if obj.type == "MESH" and obj.modifiers:
            bpy.context.view_layer.objects.active = obj
            for mod in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)

    bake_cycles_ao_vertex_colors()

    out_path = os.path.join(KIT_DIR, "kit_f1_paddock.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {out_path}")


def build_fia_tire_barrier():
    clear_scene()
    mat_rubber = make_mat("MAT_BarrierTire", (0.055, 0.058, 0.064), metallic=0.0, roughness=0.78)
    mat_strap_red = make_mat("MAT_TecproRed", (0.86, 0.08, 0.09), metallic=0.15, roughness=0.35)
    mat_strap_white = make_mat("MAT_TecproWhite", (0.90, 0.91, 0.93), metallic=0.10, roughness=0.38)

    # 3-tier sculpted torus tire stack (R_major=0.30, R_minor=0.155 -> outer dia ~0.91m, height ~0.93m)
    for ti in range(3):
        z_pos = 0.155 + ti * 0.305
        # Slight realistic horizontal offset per tire so it looks stacked by marshals
        ox = (0.015 if ti == 1 else -0.008)
        oy = (-0.012 if ti == 2 else 0.006)
        bpy.ops.mesh.primitive_torus_add(
            major_segments=20,
            minor_segments=10,
            major_radius=0.30,
            minor_radius=0.155,
            location=(ox, oy, z_pos),
        )
        t_obj = bpy.context.active_object
        t_obj.name = f"Tire_Tier_{ti}"
        t_obj.data.materials.append(mat_rubber)
        for p in t_obj.data.polygons:
            p.use_smooth = True

    # FIA Red/White conveyor-belt wrap band around the middle tire
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.462, depth=0.14, location=(0.015, -0.004, 0.46))
    band = bpy.context.active_object
    band.name = "Tire_FIABandRed"
    band.data.materials.append(mat_strap_red)
    for p in band.data.polygons:
        p.use_smooth = True

    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.464, depth=0.05, location=(0.015, -0.004, 0.46))
    band_w = bpy.context.active_object
    band_w.name = "Tire_FIABandWhite"
    band_w.data.materials.append(mat_strap_white)
    for p in band_w.data.polygons:
        p.use_smooth = True

    bake_cycles_ao_vertex_colors()

    out_path = os.path.join(KIT_DIR, "kit_tire_barrier.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {out_path}")


if __name__ == "__main__":
    build_f1_paddock()
    build_fia_tire_barrier()
