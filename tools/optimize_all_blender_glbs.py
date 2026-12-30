import bpy
import os

ROOT = r"C:\Juegos\olimpiadas"

TARGETS = [
    # (relative_path, max_tex_dim, decimate_threshold_tris, decimate_ratio, join_all)
    (r"assets_pro\blender_cars\car_gt3_wheel.glb",       512,  0,     1.0,  True),
    (r"assets_pro\blender_cars\car_gt3_caliper.glb",     256,  0,     1.0,  True),
    (r"assets_pro\blender_cars\car_gt3_aero_kit.glb",    512,  0,     1.0,  True),
    (r"assets_pro\blender_kit\kit_f1_paddock.glb",       512,  0,     1.0,  True),
    (r"assets_pro\blender_kit\kit_steel_bridge.glb",     512,  0,     1.0,  True),
    (r"assets_pro\blender_kit\kit_led_streetlamp.glb",   256,  0,     1.0,  True),
    (r"assets_pro\blender_kit\kit_tire_barrier.glb",     256,  0,     1.0,  True),
    (r"assets_pro\tracks\miami_blender_aaa.glb",        1024,  6000,  0.22, False),
]


def optimize_glb(full_path, max_tex_dim, decimate_thresh, decimate_ratio, join_all):
    if not os.path.exists(full_path):
        print(f"SKIP missing: {full_path}")
        return
    orig_kb = os.path.getsize(full_path) / 1024.0
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=full_path)

    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH" and o.data and len(o.data.polygons) > 0]
    before_objs = len(mesh_objs)
    before_polys = sum(len(o.data.polygons) for o in mesh_objs)

    # 1. Optional smart decimation for ultra-heavy meshes (e.g. raw city blocks inside miami_blender_aaa)
    if decimate_thresh > 0 and decimate_ratio < 0.99:
        for obj in list(mesh_objs):
            p_cnt = len(obj.data.polygons)
            if p_cnt >= decimate_thresh:
                bpy.ops.object.select_all(action="DESELECT")
                obj.select_set(True)
                bpy.context.view_layer.objects.active = obj
                # Ensure single-user mesh data before applying modifier
                if obj.data.users > 1:
                    obj.data = obj.data.copy()
                mod = obj.modifiers.new(name="OptDecimate", type="DECIMATE")
                mod.decimate_type = "COLLAPSE"
                mod.ratio = decimate_ratio
                mod.use_collapse_triangulate = True
                try:
                    bpy.ops.object.modifier_apply(modifier=mod.name)
                except Exception as e:
                    print(f"  Decimate warn on {obj.name}: {e}")

    # 2. Downscale oversized embedded textures cleanly
    if max_tex_dim > 0:
        for img in bpy.data.images:
            if img.size[0] > max_tex_dim or img.size[1] > max_tex_dim:
                w, h = img.size[0], img.size[1]
                sc = min(max_tex_dim / float(w), max_tex_dim / float(h))
                nw = max(64, int(w * sc))
                nh = max(64, int(h * sc))
                try:
                    img.scale(nw, nh)
                except Exception as e:
                    print(f"  Resize warn on {img.name}: {e}")

    # 3. Join meshes into 1 multi-material mesh (cuts 113 draw calls -> 1 object!)
    if join_all:
        mesh_objs = [o for o in bpy.data.objects if o.type == "MESH" and o.data and len(o.data.polygons) > 0]
        if len(mesh_objs) > 1:
            # Make all transforms world-applied before joining so nothing shifts
            bpy.ops.object.select_all(action="DESELECT")
            for o in mesh_objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = mesh_objs[0]
            bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            bpy.ops.object.join()
            # Clean empty parent nodes left behind
            for o in list(bpy.data.objects):
                if o.type == "EMPTY":
                    bpy.data.objects.remove(o, do_unlink=True)
    else:
        # For large tracks like miami_blender_aaa.glb, join objects that share the exact same single material to slash draw calls while keeping spatial culling reasonable
        mat_groups = {}
        for o in bpy.data.objects:
            if o.type == "MESH" and o.data and len(o.data.polygons) > 0 and len(o.data.materials) == 1 and o.data.materials[0] is not None:
                mname = o.data.materials[0].name
                mat_groups.setdefault(mname, []).append(o)
        for mname, objs in mat_groups.items():
            if len(objs) < 2:
                continue
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs:
                if o.data.users > 1:
                    o.data = o.data.copy()
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            bpy.ops.object.join()

    after_objs = len([o for o in bpy.data.objects if o.type == "MESH" and o.data and len(o.data.polygons) > 0])
    after_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and o.data)

    bpy.ops.export_scene.gltf(
        filepath=full_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_image_format="JPEG",
        export_jpeg_quality=80,
    )
    new_kb = os.path.getsize(full_path) / 1024.0
    print(f"OPT {os.path.basename(full_path)}: objs {before_objs}->{after_objs}, polys {before_polys}->{after_polys}, size {orig_kb:.1f}KB -> {new_kb:.1f}KB")


if __name__ == "__main__":
    for rel, max_dim, d_thr, d_rat, j_all in TARGETS:
        optimize_glb(os.path.join(ROOT, rel), max_dim, d_thr, d_rat, j_all)
