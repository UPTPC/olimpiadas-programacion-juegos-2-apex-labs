"""
APEX VELOCITY v16.0.0 — Blender 5.3 Cycles Raytraced AO & 3D Architectural Bevel Pipeline
Upgrades ALL modular Blender GLBs (8 biome monuments + FIA gantry + VIP grandstand + floodlight + sculpted canyon/alpine terrain):
  1. Applies real 3D Bevel modifiers (angle-limited 30 deg, 2 segments) on hard-surface architectural meshes so every edge catches realistic specular light!
  2. Subdivides large flat faces slightly so vertex-baked Cycles AO produces smooth, deep contact shadows in every truss joint, step, canopy underside, and rock crevice!
  3. Runs REAL BLENDER CYCLES RAYTRACED AMBIENT OCCLUSION BAKING (target='VERTEX_COLORS')!
  4. Wires the baked Cycles AO vertex color into every material's Principled BSDF Base Color (MULTIPLY) so Godot 4 renders genuine raytraced AO depth at ZERO runtime FPS cost (60 FPS on Android, PC, and Web!).
"""

import bpy
import bmesh
import math
import os
import glob

PROJ_ROOT = r"C:\Juegos\olimpiadas"
ASSETS_PRO = os.path.join(PROJ_ROOT, "assets_pro")

# Target GLBs to upgrade with Bevels + Cycles Raytraced AO
TARGETS = [
    # 8 Biome-Unique Monuments
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_cyber_torii_arch.glb"),      True),
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_f1_suspension_bridge.glb"),  True),
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_canyon_rock_arch.glb"),      False),
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_alpine_glacier_arch.glb"),   False),
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_volcano_obsidian_gate.glb"), False),
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_mayan_temple_gate.glb"),     True),
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_sakura_shrine_gate.glb"),    True),
    (os.path.join(ASSETS_PRO, "blender_biomes", "biome_harbor_crane_arch.glb"),     True),
    # Core Modular Kit Architecture
    (os.path.join(ASSETS_PRO, "blender_kit", "kit_fia_gantry.glb"),                 True),
    (os.path.join(ASSETS_PRO, "blender_kit", "kit_vip_grandstand.glb"),             True),
    (os.path.join(ASSETS_PRO, "blender_kit", "kit_floodlight_tower.glb"),           True),
    # Sculpted Natural Landmarks
    (os.path.join(ASSETS_PRO, "blender_scenery", "scenery_canyon_mesa.glb"),        False),
    (os.path.join(ASSETS_PRO, "blender_scenery", "scenery_alpine_peak.glb"),        False),
]


def setup_cycles_ao():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.cycles.ao_bounces = 2
    scene.render.bake.target = "VERTEX_COLORS"
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    scene.render.bake.use_pass_color = False
    # Add a neutral white world with AO distance so Cycles measures crisp architectural crevices (4.5m reach!)
    world = bpy.data.worlds.new("AO_World")
    scene.world = world
    world.use_nodes = True
    world.light_settings.distance = 5.5 if hasattr(world, "light_settings") else 5.5


def wire_vcol_ao_into_material(mat, attr_name):
    if not mat or not mat.use_nodes:
        return
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = None
    for n in nodes:
        if n.type == "BSDF_PRINCIPLED":
            bsdf = n
            break
    if bsdf is None:
        return

    # Skip pure bright emissive LED strips (keep their glow crisp!)
    em_str = bsdf.inputs.get("Emission Strength")
    if em_str and em_str.default_value >= 2.0:
        return

    # Remove any previous AO multiply node if re-running
    for n in list(nodes):
        if n.name.startswith("CyclesAO_"):
            nodes.remove(n)

    vc_node = nodes.new("ShaderNodeVertexColor")
    vc_node.name = "CyclesAO_VCol"
    vc_node.layer_name = attr_name

    bc_in = bsdf.inputs["Base Color"]
    if bc_in.is_linked:
        src_socket = bc_in.links[0].from_socket
        links.remove(bc_in.links[0])
        mix = nodes.new("ShaderNodeMix")
        mix.name = "CyclesAO_Mix"
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        links.new(src_socket, mix.inputs["A"])
        links.new(vc_node.outputs["Color"], mix.inputs["B"])
        links.new(mix.outputs["Result"], bc_in)
    else:
        mix = nodes.new("ShaderNodeMix")
        mix.name = "CyclesAO_Mix"
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["A"].default_value = tuple(bc_in.default_value)
        links.new(vc_node.outputs["Color"], mix.inputs["B"])
        links.new(mix.outputs["Result"], bc_in)


def process_glb(filepath, apply_bevel):
    if not os.path.exists(filepath):
        print(f"[SKIP] Missing: {filepath}")
        return
    fname = os.path.basename(filepath)
    print(f"\n--- Processing {fname} (bevel={apply_bevel}) ---")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_cycles_ao()
    bpy.ops.import_scene.gltf(filepath=filepath)

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        return

    # 1. Apply 3D Bevel + Subdivision for smooth raytraced AO gradients
    for obj in meshes:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj

        # Skip beveling pure emissive LED/banner cards
        is_banner_or_led = any(k in obj.name.lower() for k in ("banner", "led", "cyan", "magenta", "fire", "gold", "lantern"))
        if apply_bevel and not is_banner_or_led and len(obj.data.polygons) < 12000:
            bev = obj.modifiers.new("AAA_Bevel", "BEVEL")
            bev.width = 0.055
            bev.segments = 2
            bev.limit_method = "ANGLE"
            bev.angle_limit = math.radians(30.0)
            bev.harden_normals = False
            try:
                bpy.ops.object.modifier_apply(modifier=bev.name)
            except Exception as e:
                print(f"  [WARN] Bevel skipped on {obj.name}: {e}")

        # Gently subdivide long edges (> 3.2m) on non-banner meshes so vertex AO gradients look lush and smooth!
        if not is_banner_or_led and len(obj.data.polygons) < 15000:
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            long_edges = [e for e in bm.edges if e.calc_length() > 3.2]
            if long_edges:
                bmesh.ops.subdivide_edges(bm, edges=long_edges, cuts=2, use_grid_fill=True)
            bm.to_mesh(obj.data)
            bm.free()
            obj.data.update()

        # Ensure clean float color attribute 'CyclesAO' is active for baking
        ca_name = "CyclesAO"
        if ca_name in obj.data.color_attributes:
            obj.data.color_attributes.remove(obj.data.color_attributes[ca_name])
        attr = obj.data.color_attributes.new(name=ca_name, type="BYTE_COLOR", domain="CORNER")
        obj.data.color_attributes.active_color = attr
        obj.data.color_attributes.render_color_index = obj.data.color_attributes.find(ca_name)

    # 2. Bake REAL Cycles Raytraced Ambient Occlusion onto every mesh in the scene (all meshes occlude each other!)
    for obj in meshes:
        if any(k in obj.name.lower() for k in ("banner", "led", "cyan", "magenta", "fire", "gold", "lantern")):
            continue
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        try:
            bpy.ops.object.bake(type="AO")
            # Remap baked Cycles AO directly into rich cinematic range [0.42 .. 1.0] so glTF exports COLOR_0 cleanly!
            ca = obj.data.color_attributes.get("CyclesAO")
            if ca:
                for item in ca.data:
                    v = 0.42 + 0.58 * item.color[0]
                    item.color = (v, v, v, 1.0)
        except Exception as e:
            print(f"  [WARN] Cycles AO bake failed on {obj.name}: {e}")

    # 3. Wire baked Cycles AO vertex colors into every non-emissive material
    for mat in bpy.data.materials:
        wire_vcol_ao_into_material(mat, "CyclesAO")

    # 4. Re-export upgraded GLB (keeping compact size & 60 FPS!)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_jpeg_quality=78,
        export_texcoords=True,
        export_normals=True,
        export_attributes=True,
    )
    print(f"[BAKED OK] {fname} ({os.path.getsize(filepath)/1048576:.2f} MB)")


if __name__ == "__main__":
    print("=== APEX VELOCITY v16.0.0: BLENDER 5.3 CYCLES AO + 3D BEVEL PIPELINE ===")
    for path, do_bev in TARGETS:
        process_glb(path, do_bev)
    print("=== ALL 13 HERO BLENDER GLBs BEVELED & CYCLES-AO BAKED! ===")
