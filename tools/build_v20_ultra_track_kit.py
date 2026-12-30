import bpy
import math
import os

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


def make_pbr_mat(name, base_tint, pbr_prefix=None, uv_scale=1.5, metallic=0.0, roughness=0.55, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_tint, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
        return mat
    if pbr_prefix:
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
            mx.inputs["B"].default_value = (*base_tint, 1.0)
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
            nm.inputs["Strength"].default_value = 0.90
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


def box_uv_project(obj, scale=0.22):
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
    box_uv_project(obj, 0.22)
    return obj


def bake_cycles_ao_and_join():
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
            v = 0.46 + 0.54 * item.color[0]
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

    # Lossless 1-object merge
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    if len(ms) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in ms:
            o.select_set(True)
        bpy.context.view_layer.objects.active = ms[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.object.join()


def build_ultra_tunnel_portal():
    """Monumental AAA Reinforced-Concrete & Ribbed-Steel Motorsport Tunnel Portal with Jet-Fans, Lane LEDs & Cycles AO."""
    clear_scene()
    mat_conc = make_pbr_mat("MAT_TunnelConcrete", (0.64, 0.64, 0.62), pbr_prefix="concrete", uv_scale=1.2, metallic=0.0, roughness=0.78)
    mat_steel = make_pbr_mat("MAT_TunnelSteel", (0.24, 0.26, 0.30), pbr_prefix="metal", uv_scale=1.5, metallic=0.84, roughness=0.34)
    mat_haz_y = make_pbr_mat("MAT_HazardYellow", (0.96, 0.72, 0.06), metallic=0.1, roughness=0.32)
    mat_haz_b = make_pbr_mat("MAT_HazardBlack", (0.05, 0.05, 0.06), metallic=0.1, roughness=0.45)
    mat_led_g = make_pbr_mat("MAT_LaneGreenLED", (0.10, 1.0, 0.36), emission=(0.10, 1.0, 0.36), emission_strength=5.0)
    mat_led_w = make_pbr_mat("MAT_TunnelStripLED", (1.0, 0.92, 0.78), emission=(1.0, 0.90, 0.72), emission_strength=4.2)

    # Clear opening: 22.8m wide (-11.4..+11.4), 8.6m high
    HALF_W = 11.4
    H = 8.6

    # Massive angled reinforced-concrete side retaining buttresses
    for sx in (-1.0, 1.0):
        add_box(f"Portal_Pillar_{int(sx)}", (sx * (HALF_W + 1.8), 0.0, H * 0.5 + 0.5), (3.6, 5.2, H + 1.0), mat_conc, bevel_w=0.18)
        add_box(f"Portal_WingWall_{int(sx)}", (sx * (HALF_W + 5.2), 0.6, H * 0.36), (3.8, 3.8, H * 0.72), mat_conc, rot=(0.0, 0.0, sx * math.radians(-18)), bevel_w=0.16)
        # Inner steel acoustic liner rib
        add_box(f"Portal_SteelFrame_{int(sx)}", (sx * (HALF_W + 0.15), 0.0, H * 0.5), (0.45, 5.5, H), mat_steel, bevel_w=0.06)

    # Heavy concrete portal header beam + cantilevered brow overhang
    add_box("Portal_Header", (0.0, 0.0, H + 1.8), (HALF_W * 2.0 + 8.4, 5.6, 3.6), mat_conc, bevel_w=0.20)
    add_box("Portal_BrowCap", (0.0, -0.4, H + 3.65), (HALF_W * 2.0 + 9.2, 6.4, 0.65), mat_steel, bevel_w=0.10)

    # High-visibility yellow/black safety clearance fascia bar across entrance
    n_stripes = 12
    sw = (HALF_W * 2.0) / n_stripes
    for si in range(n_stripes):
        x = -HALF_W + (si + 0.5) * sw
        add_box(f"Hazard_{si}", (x, -2.72, H + 0.35), (sw - 0.04, 0.24, 0.52), mat_haz_y if si % 2 == 0 else mat_haz_b)
        add_box(f"HazardBack_{si}", (x, 2.72, H + 0.35), (sw - 0.04, 0.24, 0.52), mat_haz_y if si % 2 == 0 else mat_haz_b)

    # Digital Green Lane-Open LED Matrix boxes (3 lanes) on both faces
    for lx in (-6.5, 0.0, 6.5):
        for sy in (-2.82, 2.82):
            add_box(f"LaneBox_{int(lx)}_{int(sy)}", (lx, sy, H + 1.65), (1.35, 0.28, 1.15), mat_steel, bevel_w=0.05)
            add_box(f"LaneLED_{int(lx)}_{int(sy)}", (lx, sy + (-0.15 if sy < 0 else 0.15), H + 1.65), (0.90, 0.08, 0.72), mat_led_g)

    # Twin cylindrical overhead tunnel ventilation jet-fans suspended inside arch ceiling
    for fx in (-4.8, 4.8):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.68, depth=2.6, location=(fx, 0.0, H - 0.85), rotation=(math.radians(90), 0.0, 0.0))
        fan = bpy.context.active_object
        fan.name = f"JetFan_{int(fx)}"
        fan.data.materials.append(mat_steel)
        box_uv_project(fan, 0.3)

    # Overhead entrance warm LED strip
    add_box("Portal_CeilingLED", (0.0, 0.0, H - 0.08), (HALF_W * 1.85, 0.45, 0.16), mat_led_w)

    bake_cycles_ao_and_join()
    out_p = os.path.join(KIT_DIR, "kit_tunnel_portal.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_p,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_image_format="JPEG",
        export_jpeg_quality=88,
    )
    print(f"Exported {out_p} ({os.path.getsize(out_p)/1024.0:.1f} KB)")


if __name__ == "__main__":
    build_ultra_tunnel_portal()
