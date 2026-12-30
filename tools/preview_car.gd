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

	# Also spawn F1 Paddock Complex + Sculpted FIA Tire Barriers in background so we inspect all v18.0.0 assets!
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_f1_paddock.glb"):
		var pad := (load("res://assets_pro/blender_kit/kit_f1_paddock.glb") as PackedScene).instantiate() as Node3D
		pad.position = Vector3(-16.0, 0.0, -4.0)
		root_n.add_child(pad)
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_tire_barrier.glb"):
		for ti in range(4):
			var tb := (load("res://assets_pro/blender_kit/kit_tire_barrier.glb") as PackedScene).instantiate() as Node3D
			tb.position = Vector3(-5.2, 0.0, -3.5 + float(ti) * 1.15)
			root_n.add_child(tb)

	var cam := Camera3D.new()
	cam.fov = 44.0
	root_n.add_child(cam)
	cam.make_current()
	# Shot 1: Low side-3/4 close-up showing Forged Y-Spoke Wheels, Ceramic Rotors, Brembo Calipers & GT3 Carbon Wing
	cam.look_at_from_position(Vector3(3.35, 1.05, 2.75), Vector3(0.0, 0.52, 0.25), Vector3.UP)

	await process_frame
	await process_frame
	await process_frame
	var out_car := "C:/Users/ovied/.gemini/antigravity/brain/d437d2ca-a229-416e-85dd-895458bcf479/scratch/car_gt3_wheels_preview.png"
	get_root().get_texture().get_image().save_png(out_car)

	# Shot 2: Wide motorsport shot showing F1 Pit Lane Paddock Complex + Race Control Tower + Tire Barriers + Supercar
	cam.fov = 52.0
	cam.look_at_from_position(Vector3(14.5, 5.8, 22.0), Vector3(-10.0, 5.5, -6.0), Vector3.UP)
	await process_frame
	await process_frame
	var out_pad := "C:/Users/ovied/.gemini/antigravity/brain/d437d2ca-a229-416e-85dd-895458bcf479/scratch/f1_paddock_preview.png"
	get_root().get_texture().get_image().save_png(out_pad)
	print("SAVED_V18_PREVIEWS")
	quit(0)
