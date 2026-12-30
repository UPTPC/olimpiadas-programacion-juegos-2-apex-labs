extends SceneTree

func _init() -> void:
	var root_n := Node3D.new()
	get_root().add_child(root_n)

	# HDRI + AgX cinema environment matching race_main.gd
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var psky := PanoramaSkyMaterial.new()
	if ResourceLoader.exists("res://assets_pro/sky_dusk_2k.hdr"):
		psky.panorama = load("res://assets_pro/sky_dusk_2k.hdr")
	sky.sky_material = psky
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.88
	env.ssao_enabled = true
	env.ssao_radius = 2.2
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.80, 0.86)
	env.fog_density = 0.00045
	env.fog_sky_affect = 0.25
	we.environment = env
	root_n.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.85
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.rotation_degrees = Vector3(-24.0, 52.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 320.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	root_n.add_child(sun)

	# Instantiate RaceTrack (track_id = 0 -> loads our Blender AAA GLB!)
	var rt_script := load("res://race_track.gd") as GDScript
	var track := Node3D.new()
	track.set_script(rt_script)
	track.set("track_id", 0)
	root_n.add_child(track)

	# Spawn player supercar on the start grid for scale & visual realism check
	if ResourceLoader.exists("res://assets_pro/supercar_real.glb"):
		var car_ps := load("res://assets_pro/supercar_real.glb") as PackedScene
		if car_ps:
			var car := car_ps.instantiate() as Node3D
			car.position = Vector3(0.0, 0.12, -14.0)
			car.rotation_degrees.y = 180.0
			root_n.add_child(car)

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 2200.0
	root_n.add_child(cam)
	cam.make_current()

	var out_dir: String = "C:/Users/ovied/.gemini/antigravity/brain/d437d2ca-a229-416e-85dd-895458bcf479/scratch"
	DirAccess.make_dir_recursive_absolute(out_dir)

	# Shot 1: Chase camera behind supercar on Start Straight looking through FIA Gantry & Downtown Skyline
	cam.look_at_from_position(Vector3(0.0, 3.2, -5.5), Vector3(0.0, 2.2, -75.0), Vector3.UP)
	await process_frame
	await process_frame
	await process_frame
	var img1: Image = get_root().get_texture().get_image()
	img1.save_png(out_dir + "/miami_blender_shot1_chase.png")
	print("SAVED_SHOT_1")

	# Shot 2: Sweeping aerial helicopter view over the coastal circuit, beach, and skyline
	cam.look_at_from_position(Vector3(-92.0, 58.0, 92.0), Vector3(75.0, 6.0, -70.0), Vector3.UP)
	await process_frame
	await process_frame
	var img2: Image = get_root().get_texture().get_image()
	img2.save_png(out_dir + "/miami_blender_shot2_aerial.png")
	print("SAVED_SHOT_2")

	quit(0)
