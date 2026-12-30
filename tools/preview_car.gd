extends SceneTree

func _init() -> void:
	var root_n := Node3D.new()
	get_root().add_child(root_n)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var psky := PanoramaSkyMaterial.new()
	if ResourceLoader.exists("res://assets_pro/tracks/venice_sunset_2k.hdr"):
		psky.panorama = load("res://assets_pro/tracks/venice_sunset_2k.hdr")
	sky.sky_material = psky
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 0.72
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.36
	env.ambient_light_energy = 0.40
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.80
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.4
	env.glow_intensity = 0.35
	we.environment = env
	root_n.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.84, 0.62)
	sun.rotation_degrees = Vector3(-22.0, 48.0, 0.0)
	sun.shadow_enabled = true
	root_n.add_child(sun)

	# Asphalt floor
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60.0, 60.0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.10, 0.11, 0.12)
	fm.roughness = 0.55
	pm.material = fm
	fl.mesh = pm
	root_n.add_child(fl)

	# Spawn our real upgraded supercar (Style 0 APEX GT3 in Rosso Corsa!) via RealCarFactory!
	var factory := load("res://real_car_factory.gd") as GDScript
	var car_holder := Node3D.new()
	root_n.add_child(car_holder)
	factory.call("build_real_supercar", car_holder, Color(0.84, 0.06, 0.08), 0, Color(0.95, 0.72, 0.10), true, false)

	# Also spawn F1 Paddock Complex + Sculpted FIA Tire Barriers + Steel Truss Bridge + LED Streetlamp!
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_f1_paddock.glb"):
		var pad := (load("res://assets_pro/blender_kit/kit_f1_paddock.glb") as PackedScene).instantiate() as Node3D
		pad.position = Vector3(-16.0, 0.0, -4.0)
		root_n.add_child(pad)
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_steel_bridge.glb"):
		var br := (load("res://assets_pro/blender_kit/kit_steel_bridge.glb") as PackedScene).instantiate() as Node3D
		br.position = Vector3(0.0, 0.0, -18.0)
		root_n.add_child(br)
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_led_streetlamp.glb"):
		var sl := (load("res://assets_pro/blender_kit/kit_led_streetlamp.glb") as PackedScene).instantiate() as Node3D
		sl.position = Vector3(7.5, 0.0, -6.0)
		sl.rotation_degrees.y = -90.0
		root_n.add_child(sl)
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_tire_barrier.glb"):
		for ti in range(4):
			var tb := (load("res://assets_pro/blender_kit/kit_tire_barrier.glb") as PackedScene).instantiate() as Node3D
			tb.position = Vector3(-5.2, 0.0, -3.5 + float(ti) * 1.15)
			root_n.add_child(tb)

	var cam := Camera3D.new()
	cam.fov = 50.0
	root_n.add_child(cam)
	cam.make_current()
	# Wide AAA showcase shot: Supercar with volumetric headlights, PolyHaven PBR F1 Paddock, Steel Truss Bridge & LED Streetlamp
	cam.look_at_from_position(Vector3(10.5, 4.2, 13.5), Vector3(-2.0, 3.2, -9.0), Vector3.UP)

	await process_frame
	await process_frame
	await process_frame
	var out_v19 := "C:/Users/ovied/.gemini/antigravity/brain/d437d2ca-a229-416e-85dd-895458bcf479/scratch/v19_aaa_showcase.png"
	get_root().get_texture().get_image().save_png(out_v19)
	print("SAVED_V19_SHOWCASE")
	quit(0)
