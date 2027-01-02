extends RefCounted
class_name RealCarFactory
## Shared Ultra-Realistic 3D GLB Supercar Instantiator for Player, AI Rivals, Police & Online Racers:
##   - Style 0: APEX GT3 (Khronos Concept Supercar — assets_pro/supercar_real.glb)
##   - Style 1: VALKYRIE V12 (assets_pro/valkyrie_v12.glb)
##   - Style 2: STRADALE 458 RS (assets_pro/stradale_rs.glb)
##   - Exact AABB grounding (excluding baked shadow planes), exact forward -Z orientation,
##     surface-accurate liquid clearcoat paint + real 3D Cerámicos GT brake calipers, glowing LED
##     headlights & brake-reactive taillights, hub-centered forward-rolling + steering wheels,
##     and a single-box SHADOWS_ONLY proxy for high Olympiad FPS!

const CAR_GLB_PATHS: Array[String] = [
	"res://assets_pro/supercar_real.glb",
	"res://assets_pro/valkyrie_v12.glb",
	"res://assets_pro/stradale_rs.glb",
	"res://assets_pro/blender_cars/hypercar_lemans_v24.glb",
]

# Stradale RS flat-hierarchy wheel mesh groupings (normalized with "_" because Godot 4 converts "." -> "_" on GLB import!)
const STRADALE_WHEEL_SPIN: Dictionary = {
	"fl": ["FrontSide_041", "FrontSide_043", "FrontSide_044", "FrontSide_045", "FrontSide_046"],
	"fr": ["FrontSide_042", "FrontSide_010", "FrontSide_012", "FrontSide_013", "FrontSide_014"],
	"rl": ["FrontSide_048", "FrontSide_050", "FrontSide_051", "FrontSide_053", "FrontSide_055"],
	"rr": ["FrontSide_049", "FrontSide_015", "FrontSide_052", "FrontSide_054", "FrontSide_056"],
}
const STRADALE_FRONT_CALIPERS: Dictionary = {
	"fl": "FrontSide_047",
	"fr": "FrontSide_011",
}

static var _cached_scenes: Dictionary = {}
static var _cached_aero_kit: PackedScene = null
static var _cached_gt3_wheel: PackedScene = null
static var _cached_gt3_caliper: PackedScene = null
static var _contact_shadow_tex: ImageTexture = null

static func _get_soft_contact_shadow_tex() -> ImageTexture:
	if _contact_shadow_tex != null:
		return _contact_shadow_tex
	var sz: int = 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			var d: float = sqrt(u * u + v * v)
			var a: float = clampf(1.0 - smoothstep(0.45, 0.98, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a * a))
	_contact_shadow_tex = ImageTexture.create_from_image(img)
	return _contact_shadow_tex

static func prewarm_all_models() -> void:
	for i in range(CAR_GLB_PATHS.size()):
		_get_scene(i)
	# v23.0.0: Precalentar kit aero, rines forjados y pinzas Brembo en RAM para cero pausas al iniciar carrera!
	if _cached_aero_kit == null and ResourceLoader.exists("res://assets_pro/blender_cars/car_gt3_aero_kit.glb"):
		_cached_aero_kit = load("res://assets_pro/blender_cars/car_gt3_aero_kit.glb") as PackedScene
	if _cached_gt3_wheel == null and ResourceLoader.exists("res://assets_pro/blender_cars/car_gt3_wheel.glb"):
		_cached_gt3_wheel = load("res://assets_pro/blender_cars/car_gt3_wheel.glb") as PackedScene
	if _cached_gt3_caliper == null and ResourceLoader.exists("res://assets_pro/blender_cars/car_gt3_caliper.glb"):
		_cached_gt3_caliper = load("res://assets_pro/blender_cars/car_gt3_caliper.glb") as PackedScene

static func _get_scene(style_idx: int) -> PackedScene:
	var idx: int = clampi(style_idx, 0, CAR_GLB_PATHS.size() - 1)
	if not _cached_scenes.has(idx):
		var path: String = CAR_GLB_PATHS[idx]
		if ResourceLoader.exists(path):
			_cached_scenes[idx] = load(path) as PackedScene
		elif idx != 0 and ResourceLoader.exists(CAR_GLB_PATHS[0]):
			_cached_scenes[idx] = load(CAR_GLB_PATHS[0]) as PackedScene
	return _cached_scenes.get(idx, null) as PackedScene

static func build_real_supercar(parent: Node3D, paint_col: Color, style_idx: int = 0, caliper_col: Color = Color(0.84, 0.10, 0.10), is_player: bool = false, ghost_hologram: bool = false) -> Dictionary:
	var idx: int = clampi(style_idx, 0, CAR_GLB_PATHS.size() - 1)
	var scene: PackedScene = _get_scene(idx)
	if scene == null:
		return {}

	var root := Node3D.new()
	root.name = "SupercarVisual" if is_player else "RealGLBSupercar"
	parent.add_child(root)

	var inst := scene.instantiate() as Node3D
	if not inst:
		root.queue_free()
		return {}
	root.add_child(inst)

	# 1. Remove baked ground shadow planes BEFORE computing true car AABB!
	var remove_list: Array[Node] = []
	var scan_s: Array[Node] = [inst]
	while not scan_s.is_empty():
		var cur: Node = scan_s.pop_back()
		var ln: String = cur.name.to_lower()
		if "shadow_plane" in ln or "shadowplane" in ln:
			remove_list.append(cur)
			continue
		for ch in cur.get_children():
			scan_s.append(ch)
	for rm in remove_list:
		if rm.get_parent():
			rm.get_parent().remove_child(rm)
		rm.queue_free()

	# 2. Exact AABB scaling (4.65m supercar length), centering & forward -Z orientation!
	var aabb: AABB = _compute_true_aabb(inst)
	var max_horiz: float = maxf(aabb.size.x, aabb.size.z)
	var car_scale: float = 1.0
	if max_horiz > 0.001:
		var target_len: float = 4.72 if idx == 1 else (4.58 if idx == 2 else 4.65)
		var sc: float = target_len / max_horiz
		car_scale = sc
		var pivot := Node3D.new()
		pivot.name = "GLBCarPivot"
		root.add_child(pivot)
		inst.reparent(pivot, false)
		# Fase 3: Postura GT3 real más ancha y baja sobre el asfalto
		inst.scale = Vector3(sc * 1.05, sc * 0.94, sc * 1.02)
		var cx: float = (aabb.position.x + aabb.size.x * 0.5) * sc * 1.05
		var cz: float = (aabb.position.z + aabb.size.z * 0.5) * sc * 1.02
		var min_y: float = aabb.position.y * sc * 0.94
		inst.position = Vector3(-cx, -min_y + 0.008, -cz)
		# Style 0 (APEX GT3) faces +Z -> 180 deg; Styles 1 (Valkyrie) & 2 (Stradale) face -X -> -90 deg; Style 3 (Le Mans Hypercar) already faces -Z!
		if idx == 3:
			inst.scale = Vector3(1.0, 1.0, 1.0)
			inst.position = Vector3(0.0, 0.0, 0.0)
			pivot.rotation_degrees.y = 0.0
		elif idx == 0:
			pivot.rotation_degrees.y = 90.0 if aabb.size.x > aabb.size.z * 1.15 else 180.0
		else:
			pivot.rotation_degrees.y = -90.0

	# 3. Ultra-Photorealistic Showroom Automotive PBR Materials (v17.0.0: Liquid Metallic Clearcoat + Dark Smoked Glass!)
	var paint_mat := StandardMaterial3D.new()
	paint_mat.albedo_color = paint_col
	paint_mat.metallic = 0.72
	paint_mat.roughness = 0.11
	paint_mat.clearcoat_enabled = true
	paint_mat.clearcoat = 1.0
	paint_mat.clearcoat_roughness = 0.02
	paint_mat.rim_enabled = true
	paint_mat.rim = 0.36
	paint_mat.rim_tint = 0.28

	var caliper_mat := StandardMaterial3D.new()
	caliper_mat.albedo_color = caliper_col
	caliper_mat.metallic = 0.85
	caliper_mat.roughness = 0.12
	caliper_mat.clearcoat_enabled = true
	caliper_mat.clearcoat = 1.0
	caliper_mat.clearcoat_roughness = 0.02

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(1.0, 0.04, 0.06)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.05, 0.07)
	tail_mat.emission_energy_multiplier = 6.2

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.94, 0.98, 1.0)
	head_mat.emission_enabled = true
	head_mat.emission = Color(0.88, 0.96, 1.0)
	head_mat.emission_energy_multiplier = 6.5

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.015, 0.025, 0.045, 0.72 if is_player else 0.88)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic = 0.74
	glass_mat.roughness = 0.015
	glass_mat.clearcoat_enabled = true
	glass_mat.clearcoat = 1.0
	glass_mat.clearcoat_roughness = 0.01
	glass_mat.rim_enabled = true
	glass_mat.rim = 0.55
	glass_mat.rim_tint = 0.30

	var ghost_mat: StandardMaterial3D = null
	if ghost_hologram:
		ghost_mat = StandardMaterial3D.new()
		ghost_mat.albedo_color = Color(0.18, 0.90, 1.0, 0.28)
		ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost_mat.emission_enabled = true
		ghost_mat.emission = Color(0.14, 0.86, 1.0)
		ghost_mat.emission_energy_multiplier = 1.65
		ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 4. Walk hierarchy: disable expensive per-poly shadows, apply surface-accurate PBR materials, collect wheels
	var apex_wheels: Array[Node3D] = []
	var lambo_hubs: Dictionary = {}   # "fl".."rr" -> Node3D (Obj_WheelHub_*)
	var lambo_rotors: Dictionary = {} # "fl".."rr" -> Node3D (Obj_DiscRotor_*)
	var lambo_tyres: Dictionary = {}  # "fl".."rr" -> Node3D (Obj_Tyre_*)
	var stradale_by_name: Dictionary = {} # normalized name ("." -> "_") -> Node3D

	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		var lname: String = cur.name.to_lower()
		if cur is Node3D:
			if idx == 0 and (lname == "wheelfrontl" or lname == "wheelfrontr" or lname == "wheelrearl" or lname == "wheelrearr"):
				apex_wheels.append(cur as Node3D)
			elif idx == 1:
				for tag in ["fl", "fr", "rl", "rr"]:
					if lname == "obj_wheelhub_" + tag:
						lambo_hubs[tag] = cur as Node3D
					elif lname == "obj_discrotor_" + tag:
						lambo_rotors[tag] = cur as Node3D
					elif lname == "obj_tyre_" + tag:
						lambo_tyres[tag] = cur as Node3D
			elif idx == 2:
				stradale_by_name[cur.name.replace(".", "_")] = cur as Node3D

		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ghost_mat:
				mi.material_override = ghost_mat
			else:
				_apply_car_materials(mi, lname, idx, paint_mat, caliper_mat, head_mat, tail_mat, glass_mat)

		for ch in cur.get_children():
			stack.append(ch)

	# 5. Build TRUE Geometric Hub-Centered Steer & Spin Pivots directly under `root` (+Y = steer, -X = forward roll!)
	#    (Excludes off-center brake calipers from center calc & keeps calipers stationary while tires/rims spin!)
	var wheels_out: Array[Node3D] = []
	var front_pivots: Array[Node3D] = []
	var wheel_blur_mat: StandardMaterial3D = null
	if not ghost_hologram:
		wheel_blur_mat = StandardMaterial3D.new()
		wheel_blur_mat.albedo_color = Color(0.58, 0.62, 0.68, 0.0)
		wheel_blur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wheel_blur_mat.metallic = 0.88
		wheel_blur_mat.roughness = 0.22
		wheel_blur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

	if idx == 0:
		for wn in apex_wheels:
			# CRITICAL FIX: Compute hub purely in `root` local space (works inside OR outside SceneTree!)
			# and remove the 30-deg baked showroom turn from WheelFrontL/R so all 4 tires sit flush & concentric!
			var brake_pad: Node3D = null
			for ch in wn.get_children():
				if "brakepad" in ch.name.to_lower() and ch is Node3D:
					brake_pad = ch as Node3D
					break
			var wn_in_root: Transform3D = _get_relative_transform(wn, root)
			var steer_piv := Node3D.new()
			steer_piv.name = wn.name + "_SteerPivot"
			steer_piv.position = wn_in_root.origin
			root.add_child(steer_piv)
			var spin_piv := Node3D.new()
			spin_piv.name = wn.name + "_SpinPivot"
			steer_piv.add_child(spin_piv)
			if wn.get_parent():
				wn.get_parent().remove_child(wn)
			wn.owner = null
			spin_piv.add_child(wn)
			wn.position = Vector3.ZERO
			wn.basis = Basis(Vector3.UP, PI).scaled(Vector3(car_scale, car_scale, car_scale))
			if brake_pad:
				if brake_pad.get_parent():
					brake_pad.get_parent().remove_child(brake_pad)
				brake_pad.owner = null
				steer_piv.add_child(brake_pad)
				brake_pad.position = Vector3.ZERO
				brake_pad.basis = Basis(Vector3.UP, PI).scaled(Vector3(car_scale, car_scale, car_scale))
			if not ghost_hologram and _mount_blender_gt3_wheel(steer_piv, spin_piv, caliper_mat, steer_piv.position.x < 0.0, maxf(steer_piv.position.y - 0.008, 0.30), 0.30):
				wn.visible = false
				if brake_pad:
					brake_pad.visible = false
			_attach_rim_blur_disc(spin_piv, wheel_blur_mat, 0.24, 0.18)
			wheels_out.append(spin_piv)
			if "front" in wn.name.to_lower():
				front_pivots.append(steer_piv)

	elif idx == 1:
		for tag in ["fl", "fr", "rl", "rr"]:
			if not lambo_hubs.has(tag):
				continue
			var hub_n: Node3D = lambo_hubs[tag] as Node3D
			var rotor_n: Node3D = lambo_rotors.get(tag, null) as Node3D
			var tyre_n: Node3D = lambo_tyres.get(tag, null) as Node3D
			var hub_xf: Transform3D = _get_relative_transform(hub_n, root)
			var steer_piv := Node3D.new()
			steer_piv.name = "Lambo_" + tag + "_SteerPivot"
			steer_piv.position = hub_xf.origin
			root.add_child(steer_piv)
			var spin_piv := Node3D.new()
			spin_piv.name = "Lambo_" + tag + "_SpinPivot"
			steer_piv.add_child(spin_piv)
			var rotor_xf: Transform3D = _get_relative_transform(rotor_n, root) if rotor_n else hub_xf
			if hub_n.get_parent():
				hub_n.get_parent().remove_child(hub_n)
			hub_n.owner = null
			steer_piv.add_child(hub_n)
			hub_n.transform = Transform3D(hub_xf.basis, Vector3.ZERO)
			if rotor_n:
				if rotor_n.get_parent():
					rotor_n.get_parent().remove_child(rotor_n)
				rotor_n.owner = null
				spin_piv.add_child(rotor_n)
				rotor_n.transform = Transform3D(rotor_xf.basis, rotor_xf.origin - hub_xf.origin)
			if not ghost_hologram and _mount_blender_gt3_wheel(steer_piv, spin_piv, caliper_mat, steer_piv.position.x < 0.0, maxf(steer_piv.position.y - 0.008, 0.31), 0.31):
				hub_n.visible = false
				if rotor_n:
					rotor_n.visible = false
				if tyre_n:
					tyre_n.visible = false
			_attach_rim_blur_disc(spin_piv, wheel_blur_mat, 0.24, 0.18)
			wheels_out.append(spin_piv)
			if tag == "fl" or tag == "fr":
				front_pivots.append(steer_piv)

	elif idx == 2:
		var stradale_tyre_ref: Dictionary = {"fl": "FrontSide_043", "fr": "FrontSide_012", "rl": "FrontSide_051", "rr": "FrontSide_052"}
		for tag in ["fl", "fr", "rl", "rr"]:
			var part_names: Array = STRADALE_WHEEL_SPIN[tag]
			var found_nodes: Array[Node3D] = []
			for pn in part_names:
				if stradale_by_name.has(pn):
					found_nodes.append(stradale_by_name[pn] as Node3D)
			if found_nodes.is_empty():
				continue
			var ref_tyre: Node3D = stradale_by_name.get(stradale_tyre_ref[tag], found_nodes[0]) as Node3D
			var taabb: AABB = _compute_true_aabb_in_space(ref_tyre, root)
			if taabb.size.length() < 0.05:
				continue
			var center: Vector3 = taabb.position + taabb.size * 0.5
			var steer_piv := Node3D.new()
			steer_piv.name = "Stradale_" + tag + "_SteerPivot"
			steer_piv.position = center
			root.add_child(steer_piv)
			var stradale_cal: Node3D = null
			if STRADALE_FRONT_CALIPERS.has(tag):
				var cname: String = STRADALE_FRONT_CALIPERS[tag]
				if stradale_by_name.has(cname):
					var cn: Node3D = stradale_by_name[cname] as Node3D
					stradale_cal = cn
					var c_xf: Transform3D = _get_relative_transform(cn, root)
					if cn.get_parent():
						cn.get_parent().remove_child(cn)
					cn.owner = null
					steer_piv.add_child(cn)
					cn.transform = Transform3D(c_xf.basis, c_xf.origin - center)
			var spin_piv := Node3D.new()
			spin_piv.name = "Stradale_" + tag + "_SpinPivot"
			steer_piv.add_child(spin_piv)
			for fn in found_nodes:
				var f_xf: Transform3D = _get_relative_transform(fn, root)
				if fn.get_parent():
					fn.get_parent().remove_child(fn)
				fn.owner = null
				spin_piv.add_child(fn)
				fn.transform = Transform3D(f_xf.basis, f_xf.origin - center)
			if not ghost_hologram and _mount_blender_gt3_wheel(steer_piv, spin_piv, caliper_mat, steer_piv.position.x < 0.0, maxf(taabb.size.y * 0.5, 0.30), maxf(taabb.size.x, 0.28)):
				for fn in found_nodes:
					fn.visible = false
				if stradale_cal:
					stradale_cal.visible = false
			_attach_rim_blur_disc(spin_piv, wheel_blur_mat, taabb.size.y * 0.34, taabb.size.x * 0.78)
			wheels_out.append(spin_piv)
			if tag == "fl" or tag == "fr":
				front_pivots.append(steer_piv)

	elif idx == 3:
		# v24.0.0 ULTRA: 4.º Chasis exclusivo Le Mans Hypercar (Blender 5.3) con 4 ruedas forjadas GT3 + pinzas Brembo 6 pistones!
		var lemans_hubs: Array = [
			["fl", Vector3(-0.96, 0.34, -1.40), true,  0.34, 0.30, true],
			["fr", Vector3( 0.96, 0.34, -1.40), false, 0.34, 0.30, true],
			["rl", Vector3(-0.98, 0.36,  1.36), true,  0.36, 0.33, false],
			["rr", Vector3( 0.98, 0.36,  1.36), false, 0.36, 0.33, false],
		]
		for h in lemans_hubs:
			var steer_piv := Node3D.new()
			steer_piv.name = "LeMans_" + str(h[0]) + "_SteerPivot"
			steer_piv.position = h[1] as Vector3
			root.add_child(steer_piv)
			var spin_piv := Node3D.new()
			spin_piv.name = "LeMans_" + str(h[0]) + "_SpinPivot"
			steer_piv.add_child(spin_piv)
			if not ghost_hologram:
				_mount_blender_gt3_wheel(steer_piv, spin_piv, caliper_mat, bool(h[2]), float(h[3]), float(h[4]))
			_attach_rim_blur_disc(spin_piv, wheel_blur_mat, float(h[3]) * 0.70, float(h[4]) * 0.78)
			wheels_out.append(spin_piv)
			if bool(h[5]):
				front_pivots.append(steer_piv)

	# 5b. Batch static non-wheel GLB body meshes by material (cuts ~100+ PlayerCar draw calls -> ~15!)
	_merge_static_car_body(inst, root)

	# 5c. v17.0.0: Montar Kit Aerodinámico GT3 en Fibra de Carbono de Blender 5.3 (Alerón cuello de cisne, difusor 6 aletas, 4 escapes de titanio y barra LED trasera!)
	if not ghost_hologram:
		if _cached_aero_kit == null and ResourceLoader.exists("res://assets_pro/blender_cars/car_gt3_aero_kit.glb"):
			_cached_aero_kit = load("res://assets_pro/blender_cars/car_gt3_aero_kit.glb") as PackedScene
		if _cached_aero_kit != null:
			var aero := _cached_aero_kit.instantiate() as Node3D
			if aero:
				aero.name = "GT3CarbonAeroKit"
				# Ajuste milimétrico según el modelo de carrocería (0=APEX GT3, 1=Valkyrie V12, 2=Stradale RS)
				if idx == 1:
					aero.scale = Vector3(1.02, 0.96, 1.01)
				elif idx == 2:
					aero.scale = Vector3(0.98, 0.98, 0.98)
				var a_st: Array[Node] = [aero]
				while not a_st.is_empty():
					var ac: Node = a_st.pop_back()
					if ac is MeshInstance3D:
						(ac as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_player else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					for ach in ac.get_children():
						a_st.append(ach)
				root.add_child(aero)

	# 6. Soft Feathered Oval Ground Contact Shadow directly under the car (v17.0.0: más profunda y realista!)
	if not ghost_hologram:
		var csh := MeshInstance3D.new()
		var cp := PlaneMesh.new()
		cp.size = Vector2(2.34, 4.86)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.0, 0.0, 0.0, 0.80)
		cmat.albedo_texture = _get_soft_contact_shadow_tex()
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cp.material = cmat
		csh.mesh = cp
		csh.position = Vector3(0.0, 0.024, 0.0)
		csh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(csh)

		# 6b. v19.0.0: Haz de luz volumétrico suave degradado en los faros LED delanteros del jugador (0.05ms GPU!)
		if is_player:
			var grad_img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
			for gy in range(32):
				var v: float = float(gy) / 31.0 # 0 = far end, 1 = headlight tip
				var fade_len: float = sin(v * PI) * pow(v, 0.7)
				for gx in range(16):
					grad_img.set_pixel(gx, gy, Color(0.90, 0.96, 1.0, fade_len))
			var beam_tex := ImageTexture.create_from_image(grad_img)
			var beam_mat := StandardMaterial3D.new()
			beam_mat.albedo_color = Color(0.88, 0.95, 1.0, 0.055)
			beam_mat.albedo_texture = beam_tex
			beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var beam_cyl := CylinderMesh.new()
			beam_cyl.top_radius = 0.85
			beam_cyl.bottom_radius = 0.10
			beam_cyl.height = 5.0
			beam_cyl.radial_segments = 14
			beam_cyl.cap_top = false
			beam_cyl.cap_bottom = false
			beam_cyl.material = beam_mat
			for sx in [-0.72, 0.72]:
				var bm := MeshInstance3D.new()
				bm.name = "HeadlightBeam_" + ("L" if sx < 0.0 else "R")
				bm.mesh = beam_cyl
				bm.position = Vector3(sx, 0.58, -4.45)
				bm.rotation_degrees = Vector3(-94.0, 0.0, 0.0)
				bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(bm)

	return {
		"root": root,
		"wheels": wheels_out,
		"front_pivots": front_pivots,
		"paint_mat": paint_mat,
		"caliper_mat": caliper_mat,
		"taillight_mat": tail_mat,
		"headlight_mat": head_mat,
		"wheel_blur_mat": wheel_blur_mat,
	}

static func _mount_blender_gt3_wheel(steer_piv: Node3D, spin_piv: Node3D, caliper_mat: Material, is_left: bool, radius_hint: float, width_hint: float) -> bool:
	# v18.0.0: Rines forjados GT3 Center-Lock + llantas semi-slick + discos cerámicos + pinzas Brembo 6 pistones (Blender 5.3)
	if _cached_gt3_wheel == null and ResourceLoader.exists("res://assets_pro/blender_cars/car_gt3_wheel.glb"):
		_cached_gt3_wheel = load("res://assets_pro/blender_cars/car_gt3_wheel.glb") as PackedScene
	if _cached_gt3_caliper == null and ResourceLoader.exists("res://assets_pro/blender_cars/car_gt3_caliper.glb"):
		_cached_gt3_caliper = load("res://assets_pro/blender_cars/car_gt3_caliper.glb") as PackedScene
	if _cached_gt3_wheel == null:
		return false

	var r_sc: float = clampf(radius_hint / 0.340, 0.86, 1.18)
	var w_sc: float = clampf(width_hint / 0.280, 0.88, 1.22)

	var w_inst := _cached_gt3_wheel.instantiate() as Node3D
	if w_inst:
		w_inst.name = "GT3ForgedWheel"
		w_inst.scale = Vector3(w_sc, r_sc, r_sc)
		if is_left:
			w_inst.rotation_degrees.y = 180.0
		var st: Array[Node] = [w_inst]
		while not st.is_empty():
			var c: Node = st.pop_back()
			if c is MeshInstance3D:
				(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for ch in c.get_children():
				st.append(ch)
		spin_piv.add_child(w_inst)

	if _cached_gt3_caliper != null:
		var c_inst := _cached_gt3_caliper.instantiate() as Node3D
		if c_inst:
			c_inst.name = "GT3BremboCaliper"
			c_inst.scale = Vector3(w_sc, r_sc, r_sc)
			if is_left:
				c_inst.rotation_degrees.y = 180.0
			var stc: Array[Node] = [c_inst]
			while not stc.is_empty():
				var cc: Node = stc.pop_back()
				if cc is MeshInstance3D:
					var mi := cc as MeshInstance3D
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if mi.mesh != null and caliper_mat != null:
						for s in range(mi.mesh.get_surface_count()):
							var sm: Material = mi.mesh.surface_get_material(s)
							if sm != null and "brembo_caliper" in sm.resource_name.to_lower():
								mi.set_surface_override_material(s, caliper_mat)
				for ch in cc.get_children():
					stc.append(ch)
			steer_piv.add_child(c_inst)
	return true

static func _attach_rim_blur_disc(spin_piv: Node3D, blur_mat: StandardMaterial3D, radius: float, width: float) -> void:
	if not blur_mat or radius < 0.08:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = clampf(width, 0.14, 0.28)
	cm.radial_segments = 18
	cm.material = blur_mat
	mi.mesh = cm
	mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spin_piv.add_child(mi)

static func _apply_car_materials(mi: MeshInstance3D, lname: String, idx: int, paint_mat: Material, caliper_mat: Material, head_mat: Material, tail_mat: Material, glass_mat: Material) -> void:
	if mi.mesh == null:
		return
	var surf_count: int = mi.mesh.get_surface_count()
	if idx == 0:
		# APEX GT3 (Khronos Concept)
		var matched_surf: bool = false
		for s in range(surf_count):
			var sm: Material = mi.mesh.surface_get_material(s)
			var mname: String = sm.resource_name.to_lower() if sm else ""
			if "paint 1" in mname or "paint 2" in mname:
				mi.set_surface_override_material(s, paint_mat)
				matched_surf = true
			elif mname == "brake":
				mi.set_surface_override_material(s, caliper_mat)
				matched_surf = true
			elif "brakelight" in mname or "signallight" in mname:
				mi.set_surface_override_material(s, tail_mat)
				matched_surf = true
			elif "headlight" in mname:
				mi.set_surface_override_material(s, head_mat)
				matched_surf = true
			elif mname == "glass":
				mi.set_surface_override_material(s, glass_mat)
				matched_surf = true
		if not matched_surf:
			if "taillight" in lname or "turnsignalsrear" in lname:
				mi.material_override = tail_mat
			elif "headlight" in lname:
				mi.material_override = head_mat
			elif "windshield" in lname or "rearwindow" in lname or "windowsrear" in lname:
				if not ("gasket" in lname or "wiper" in lname):
					mi.material_override = glass_mat
			elif "color1" in lname or "bodypaint" in lname or "hood" in lname or "fender" in lname:
				if not ("seat" in lname or "interior" in lname):
					mi.material_override = paint_mat

	elif idx == 1:
		# VALKYRIE V12
		if lname == "obj_tail_light" or lname == "obj_tail_led_plate":
			mi.material_override = tail_mat
			return
		if lname == "obj_headlight":
			mi.material_override = head_mat
			return
		for s in range(surf_count):
			var sm: Material = mi.mesh.surface_get_material(s)
			var mname: String = sm.resource_name.to_lower() if sm else ""
			if mname == "mt_body":
				mi.set_surface_override_material(s, paint_mat)
			elif mname == "mt_brakecaliper":
				mi.set_surface_override_material(s, caliper_mat)
			elif mname == "mt_windscreens" or mname == "mt_glass_translucent":
				mi.set_surface_override_material(s, glass_mat)
			elif mname == "mt_reflector_tl" or mname == "mt_reflector_bl":
				mi.set_surface_override_material(s, tail_mat)
			elif mname == "mt_light_emissive":
				mi.set_surface_override_material(s, head_mat)

	elif idx == 2:
		# STRADALE 458 RS
		for s in range(surf_count):
			var sm: Material = mi.mesh.surface_get_material(s)
			var mname: String = sm.resource_name.to_lower() if sm else ""
			if mname == "scocca":
				mi.set_surface_override_material(s, paint_mat)
			elif mname == "materialview11":
				mi.set_surface_override_material(s, caliper_mat)
			elif mname == "vetro":
				mi.set_surface_override_material(s, glass_mat)
			elif mname == "fanali":
				mi.set_surface_override_material(s, head_mat)
			elif mname == "luci":
				mi.set_surface_override_material(s, tail_mat)

	elif idx == 3:
		# LE MANS HYPERCAR (v24.0.0 Blender 5.3)
		for s in range(surf_count):
			var sm: Material = mi.mesh.surface_get_material(s)
			var mname: String = sm.resource_name.to_lower() if sm else ""
			if "hyper_paint" in mname:
				mi.set_surface_override_material(s, paint_mat)
			elif "hyper_glass" in mname:
				mi.set_surface_override_material(s, glass_mat)
			elif "hyper_headlight" in mname:
				mi.set_surface_override_material(s, head_mat)
			elif "hyper_taillight" in mname:
				mi.set_surface_override_material(s, tail_mat)

static func _compute_true_aabb(root_n: Node3D) -> AABB:
	var has_any: bool = false
	var acc := AABB()
	var stack: Array = [[root_n, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var cur: Node = item[0]
		var xf: Transform3D = item[1]
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var local_b: AABB = (cur as MeshInstance3D).mesh.get_aabb()
			for ci in range(8):
				var pt: Vector3 = xf * local_b.get_endpoint(ci)
				if not has_any:
					acc = AABB(pt, Vector3.ZERO)
					has_any = true
				else:
					acc = acc.expand(pt)
		for ch in cur.get_children():
			var next_xf: Transform3D = xf * (ch as Node3D).transform if ch is Node3D else xf
			stack.append([ch, next_xf])
	return acc

static func _get_relative_transform(node: Node3D, ref_space: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ref_space:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func _compute_true_aabb_in_space(node: Node3D, ref_space: Node3D) -> AABB:
	var has_any: bool = false
	var acc := AABB()
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			var local_b: AABB = mi.mesh.get_aabb()
			var to_ref: Transform3D = _get_relative_transform(mi, ref_space)
			for ci in range(8):
				var pt: Vector3 = to_ref * local_b.get_endpoint(ci)
				if not has_any:
					acc = AABB(pt, Vector3.ZERO)
					has_any = true
				else:
					acc = acc.expand(pt)
		for ch in cur.get_children():
			stack.append(ch)
	return acc

static func _merge_static_car_body(inst: Node3D, root: Node3D) -> void:
	# After wheels have been reparented out of `inst`, every remaining MeshInstance3D inside `inst`
	# is static body/interior/glass/lights. Merge surfaces by material instance to slash draw calls!
	var buckets: Dictionary = {} # mat_id -> {"mat": Material, "items": Array}
	var to_free: Array[MeshInstance3D] = []
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var m: Mesh = mi.mesh
			if m != null and (m is ArrayMesh or m is PrimitiveMesh):
				var rel_xf: Transform3D = _get_relative_transform(mi, root)
				var sc: int = m.get_surface_count()
				var all_ok: bool = true
				for s in range(sc):
					if m is ArrayMesh and (m as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
						all_ok = false
						break
				if all_ok and sc > 0:
					for s in range(sc):
						var mat: Material = mi.material_override
						if mat == null:
							mat = mi.get_surface_override_material(s)
						if mat == null:
							mat = m.surface_get_material(s)
						var key: int = mat.get_instance_id() if mat else 0
						if not buckets.has(key):
							buckets[key] = {"mat": mat, "items": []}
						(buckets[key]["items"] as Array).append({"mesh": m, "surf": s, "xf": rel_xf})
					to_free.append(mi)
		for ch in cur.get_children():
			stack.append(ch)

	if to_free.size() < 2:
		return

	var batch_node := Node3D.new()
	batch_node.name = "GLBStaticBodyBatched"
	root.add_child(batch_node)

	for key in buckets.keys():
		var entry: Dictionary = buckets[key]
		var items: Array = entry["items"] as Array
		var mat: Material = entry["mat"] as Material
		if mat == null:
			var fallback_m := StandardMaterial3D.new()
			fallback_m.albedo_color = Color(0.12, 0.12, 0.14)
			fallback_m.roughness = 0.55
			mat = fallback_m
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in items:
			st.append_from(it["mesh"] as Mesh, int(it["surf"]), it["xf"] as Transform3D)
		var merged: ArrayMesh = st.commit()
		if merged.get_surface_count() > 0:
			merged.surface_set_material(0, mat)
		var bmi := MeshInstance3D.new()
		bmi.mesh = merged
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch_node.add_child(bmi)

	for mi in to_free:
		mi.mesh = null
		mi.visible = false
		if mi.get_child_count() == 0:
			if mi.get_parent():
				mi.get_parent().remove_child(mi)
			mi.queue_free()
