import bpy
import os

MIAMI = r"C:\Juegos\olimpiadas\assets_pro\tracks\miami_blender_aaa.glb"
orig_kb = os.path.getsize(MIAMI) / 1024.0

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=MIAMI)

before_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and o.data)

# Decimate each UNIQUE mesh datablock IN-PLACE (keeps instancing shared across all 56 streetlamps, shrubs, etc.!)
processed_meshes = set()
for obj in list(bpy.data.objects):
    if obj.type != "MESH" or not obj.data:
        continue
    me = obj.data
    if me.name in processed_meshes:
        continue
    processed_meshes.add(me.name)
    p_cnt = len(me.polygons)
    if p_cnt < 1500:
        continue

    # Choose target polygon budget based on mesh type / instancing count
    users = me.users
    if users >= 5:
        target = 550
    elif p_cnt > 40000:
        target = 6000
    else:
        target = 2800

    if p_cnt <= target:
        continue

    ratio = max(0.02, min(0.85, float(target) / float(p_cnt)))
    # Create temporary single-user copy, decimate it, then swap data on ALL objects sharing `me`!
    sharers = [o for o in bpy.data.objects if o.type == "MESH" and o.data == me]
    tmp_obj = bpy.data.objects.new("TmpDec", me.copy())
    bpy.context.collection.objects.link(tmp_obj)
    bpy.ops.object.select_all(action="DESELECT")
    tmp_obj.select_set(True)
    bpy.context.view_layer.objects.active = tmp_obj
    mod = tmp_obj.modifiers.new(name="OptDec", type="DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = ratio
    mod.use_collapse_triangulate = True
    try:
        bpy.ops.object.modifier_apply(modifier=mod.name)
        new_me = tmp_obj.data
        for s in sharers:
            s.data = new_me
        print(f"  Decimated {me.name} (users={users}): {p_cnt} -> {len(new_me.polygons)}")
    except Exception as e:
        print(f"  Warn {me.name}: {e}")
    bpy.data.objects.remove(tmp_obj, do_unlink=True)

# Downscale oversized embedded textures cleanly to max 1024px
for img in bpy.data.images:
    if img.size[0] > 1024 or img.size[1] > 1024:
        w, h = img.size[0], img.size[1]
        sc = min(1024.0 / float(w), 1024.0 / float(h))
        try:
            img.scale(max(64, int(w * sc)), max(64, int(h * sc)))
        except Exception:
            pass

after_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and o.data)
bpy.ops.export_scene.gltf(
    filepath=MIAMI,
    export_format="GLB",
    use_selection=False,
    export_apply=True,
    export_yup=True,
    export_image_format="JPEG",
    export_jpeg_quality=78,
)
new_kb = os.path.getsize(MIAMI) / 1024.0
print(f"MIAMI_OPT: polys {before_polys} -> {after_polys}, size {orig_kb:.1f}KB -> {new_kb:.1f}KB")
