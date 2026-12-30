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

	# Spawn our real upgraded supercar (Style 0 APEX GT3 in Rosso Corsa!) via RealCarFactory!
	var factory := load("res://real_car_factory.gd") as GDScript
	var car_holder := Node3D.new()
	root_n.add_child(car_holder)
	factory.call("build_real_supercar", car_holder, Color(0.84, 0.06, 0.08), 0, Color(0.95, 0.72, 0.10), true, false)

	# Spawn v20.0.0 ULTRA Tunnel Portal directly ahead on the 2K asphalt!
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_tunnel_portal.glb"):
		var tp := (load("res://assets_pro/blender_kit/kit_tunnel_portal.glb") as PackedScene).instantiate() as Node3D
		tp.position = Vector3(0.0, 0.0, -16.0)
		root_n.add_child(tp)

	var cam := Camera3D.new()
	cam.fov = 44.0
	root_n.add_child(cam)
	cam.make_current()
	# Front-3/4 ULTRA close-up showing Roof Scoop, Dual Front Canards, CNC Splitter Tie-Rods, Forged Wheels & 2K Asphalt
	cam.look_at_from_position(Vector3(3.15, 1.35, -4.15), Vector3(0.0, 0.58, -0.35), Vector3.UP)
	await process_frame
	await process_frame
	await process_frame
	get_root().get_texture().get_image().save_png("C:/Users/ovied/.gemini/antigravity/brain/d437d2ca-a229-416e-85dd-895458bcf479/scratch/v20_car_front_ultra.png")

	# Chase-cam shot looking through the supercar toward the ULTRA Tunnel Portal on 2K Asphalt!
	cam.fov = 52.0
	cam.look_at_from_position(Vector3(2.8, 2.3, 6.2), Vector3(0.0, 2.4, -12.0), Vector3.UP)
	await process_frame
	await process_frame
	get_root().get_texture().get_image().save_png("C:/Users/ovied/.gemini/antigravity/brain/d437d2ca-a229-416e-85dd-895458bcf479/scratch/v20_tunnel_ultra.png")
	print("SAVED_V20_PREVIEWS")
	quit(0)
