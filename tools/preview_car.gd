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

	# 2K PolyHaven Asphalt floor
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80.0, 80.0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.75, 0.75, 0.78)
	fm.uv1_scale = Vector3(12.0, 12.0, 12.0)
	if ResourceLoader.exists("res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Color.jpg"):
		fm.albedo_texture = load("res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Color.jpg") as Texture2D
	if ResourceLoader.exists("res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_NormalGL.jpg"):
		fm.normal_enabled = true
		fm.normal_texture = load("res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_NormalGL.jpg") as Texture2D
	if ResourceLoader.exists("res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Roughness.jpg"):
		fm.roughness_texture = load("res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Roughness.jpg") as Texture2D
	pm.material = fm
	fl.mesh = pm
	root_n.add_child(fl)

	# Spawn real artist-sculpted supercar (Style 0 APEX GT3) + real artist-modeled city blocks & skyscraper + FIA Jumbotron!
	var factory := load("res://real_car_factory.gd") as GDScript
	var car_holder := Node3D.new()
	root_n.add_child(car_holder)
	factory.call("build_real_supercar", car_holder, Color(0.86, 0.06, 0.09), 0, Color(0.95, 0.72, 0.10), true, false)

	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_city_hero_a.glb"):
		var ca := (load("res://assets_pro/blender_kit/kit_city_hero_a.glb") as PackedScene).instantiate() as Node3D
		ca.position = Vector3(-18.0, 0.0, -24.0)
		root_n.add_child(ca)
	if ResourceLoader.exists("res://assets_pro/city_glbs/modern-office-skyscraper.glb"):
		var sk := (load("res://assets_pro/city_glbs/modern-office-skyscraper.glb") as PackedScene).instantiate() as Node3D
		sk.position = Vector3(14.0, 0.0, -28.0)
		root_n.add_child(sk)
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_fia_jumbotron_aaa.glb"):
		var jb := (load("res://assets_pro/blender_kit/kit_fia_jumbotron_aaa.glb") as PackedScene).instantiate() as Node3D
		jb.position = Vector3(16.0, 0.0, -10.0)
		jb.rotation_degrees.y = -30.0
		root_n.add_child(jb)

	var cam := Camera3D.new()
	cam.fov = 50.0
	root_n.add_child(cam)
	cam.make_current()
	cam.look_at_from_position(Vector3(4.5, 2.2, 8.2), Vector3(-2.0, 3.5, -18.0), Vector3.UP)
	await process_frame
	await process_frame
	await process_frame
	get_root().get_texture().get_image().save_png("C:/Users/ovied/.gemini/antigravity/brain/d437d2ca-a229-416e-85dd-895458bcf479/scratch/v25_real_artist_ultra.png")
	print("SAVED_V25_REAL_ARTIST")
	quit(0)
