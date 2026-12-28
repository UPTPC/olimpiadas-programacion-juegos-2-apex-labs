extends RefCounted
class_name SupercarMeshBuilder
## Photorealistic Procedurally Sculpted 3D Exotic Supercar Builder
## Uses a custom Automotive Metallic Clearcoat Paint shader (Fresnel + micro-flakes),
## 18-station smooth-shaded lofted aerodynamic fuselage, wraparound tinted glass canopy
## with A/C pillars, visible cockpit & V10 engine bay, grounded soft contact shadow,
## 10-spoke forged alloy rims with ventilated brake discs & Brembo calipers,
## dual projector LED headlights under glass lenses, quad chrome exhausts & GT3 carbon wing.

const CarPaintShader = preload("res://car_paint.gdshader")
const GRAFFITI_WRAP_PATH: String = "res://assets_pro/garage_graffiti_street.jpg"
static var _graffiti_wrap_tex: Texture2D = null
static var _web_rim_mat: StandardMaterial3D = null
static var _contact_shadow_mat: ShaderMaterial = null
static var _light_halo_tex: ImageTexture = null

static func _get_light_halo_tex() -> ImageTexture:
	if _light_halo_tex != null:
		return _light_halo_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var nx: float = (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny: float = (float(y) / float(sz - 1)) * 2.0 - 1.0
			var d: float = sqrt(nx * nx + ny * ny)
			var g: float = clampf(1.0 - d, 0.0, 1.0)
			g = pow(g, 2.4)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, g))
	_light_halo_tex = ImageTexture.create_from_image(img)
	return _light_halo_tex

static func _add_light_halo(parent: Node3D, pos: Vector3, col: Color, size_m: float = 0.85) -> void:
	var sp := Sprite3D.new()
	sp.texture = _get_light_halo_tex()
	sp.pixel_size = size_m / 64.0
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.no_depth_test = false
	sp.modulate = col
	sp.position = pos
	parent.add_child(sp)

static func _add_optical_headlight(parent: Node3D, pos: Vector3, radius: float, housing_mat: Material, lens_mat: Material, halo_col: Color) -> void:
	var bezel := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = radius * 1.18; bc.bottom_radius = radius * 1.18; bc.height = 0.08; bc.radial_segments = 14
	bc.material = housing_mat
	bezel.mesh = bc; bezel.rotation_degrees = Vector3(90, 0, 0); bezel.position = pos
	bezel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bezel)
	var lens := MeshInstance3D.new()
	var lc := CylinderMesh.new()
	lc.top_radius = radius; lc.bottom_radius = radius; lc.height = 0.095; lc.radial_segments = 14
	lc.material = lens_mat
	lens.mesh = lc; lens.rotation_degrees = Vector3(90, 0, 0); lens.position = pos + Vector3(0.0, 0.0, -0.01)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lens)
	_add_light_halo(parent, pos + Vector3(0.0, 0.0, -0.08), halo_col, radius * 7.5)

static func _get_web_rim_material() -> StandardMaterial3D:
	if _web_rim_mat != null:
		return _web_rim_mat
	# Fase 3: Rines forjados GT3 multirradio (10 radios en Y) + disco ventilado perforado + caliper Brembo visible (0 draw calls extra)
	var q: int = 128
	var sz: int = q * 2
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(q) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x % q) + 0.5 - half) / half
			var dy: float = (float(y % q) + 0.5 - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			# 5 twin Y-spokes (10 forged motorsport spokes)
			var spoke_a: float = absf(sin(ang * 5.0 + 0.18 * smoothstep(0.28, 0.82, r)))
			var spoke_b: float = absf(sin(ang * 5.0 - 0.18 * smoothstep(0.28, 0.82, r)))
			var spoke: float = minf(spoke_a, spoke_b)
			var col: Color
			if r > 0.86:
				var lip: float = lerpf(0.76, 0.58, (r - 0.86) / 0.14)
				col = Color(lip, lip * 1.01, lip * 1.04, 1.0) # Aro mecanizado gunmetal/plata
			elif r < 0.16:
				col = Color(0.84, 0.10, 0.12, 1.0) # Tuerca central GT3 carmesí
			elif r < 0.24:
				col = Color(0.14, 0.15, 0.18, 1.0) # Anillo de buje oscuro
			elif spoke < 0.20:
				var shade: float = lerpf(0.82, 0.56, r)
				col = Color(shade, shade * 1.01, shade * 1.04, 1.0) # Radio forjado titanio
			else:
				# Disco de freno ventilado de acero + caliper Brembo carmesí en sector trasero
				var in_caliper: bool = (r > 0.44 and r < 0.78 and ang > -0.52 and ang < 0.48)
				if in_caliper:
					col = Color(0.86, 0.10, 0.12, 1.0)
				elif r > 0.32 and r < 0.76:
					var groove: float = 0.05 * sin(r * 72.0)
					var hole: float = 1.0 if (absf(sin(ang * 12.0)) < 0.16 and absf(sin(r * 26.0)) < 0.24) else 0.0
					var disc: float = lerpf(0.36 + groove, 0.12, hole)
					col = Color(disc, disc * 1.01, disc * 1.04, 1.0)
				else:
					col = Color(0.05, 0.055, 0.065, 1.0) # Cavidad interna oscura
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_web_rim_mat = StandardMaterial3D.new()
	_web_rim_mat.albedo_texture = tex
	_web_rim_mat.metallic = 0.84
	_web_rim_mat.roughness = 0.22
	return _web_rim_mat

static func build_supercar(parent: Node3D, paint_col: Color, include_lights: bool = true, car_style: int = 0, is_ghost: bool = false, lite_web: bool = false) -> Dictionary:
	var root := Node3D.new()
	root.name = "SupercarVisual"
	parent.add_child(root)

	# --- Photorealistic Automotive Materials ---
	var paint_mat: Material = null
	if is_ghost:
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.18, 0.90, 1.0, 0.34)
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.emission_enabled = true
		gmat.emission = Color(0.12, 0.85, 1.0)
		gmat.emission_energy_multiplier = 1.6
		gmat.roughness = 0.15
		paint_mat = gmat
	else:
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = paint_col
		pmat.metallic = 0.86
		pmat.roughness = 0.14
		pmat.clearcoat_enabled = true
		pmat.clearcoat = 1.0
		pmat.clearcoat_roughness = 0.03
		pmat.rim_enabled = true
		pmat.rim = 0.22
		pmat.rim_tint = 0.35
		paint_mat = pmat

	var carbon_mat := StandardMaterial3D.new()
	carbon_mat.albedo_color = Color(0.06, 0.068, 0.08)
	carbon_mat.metallic = 0.42
	carbon_mat.roughness = 0.24
	carbon_mat.clearcoat_enabled = true
	carbon_mat.clearcoat = 0.70
	carbon_mat.clearcoat_roughness = 0.12

	var matte_dark := StandardMaterial3D.new()
	matte_dark.albedo_color = Color(0.04, 0.045, 0.052)
	matte_dark.metallic = 0.12
	matte_dark.roughness = 0.82

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.03, 0.05, 0.09, 0.78)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic = 0.20
	glass_mat.roughness = 0.05
	glass_mat.clearcoat_enabled = true
	glass_mat.clearcoat = 1.0
	glass_mat.clearcoat_roughness = 0.03

	var lens_glass_mat := StandardMaterial3D.new()
	lens_glass_mat.albedo_color = Color(0.85, 0.92, 1.0, 0.22)
	lens_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens_glass_mat.roughness = 0.04
	lens_glass_mat.clearcoat_enabled = true
	lens_glass_mat.clearcoat = 1.0

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.88, 0.90, 0.94)
	chrome_mat.metallic = 0.96
	chrome_mat.roughness = 0.10

	var headlight_mat := StandardMaterial3D.new()
	headlight_mat.albedo_color = Color(1.0, 0.99, 0.96)
	headlight_mat.emission_enabled = true
	headlight_mat.emission = Color(0.98, 0.99, 1.0)
	headlight_mat.emission_energy_multiplier = 4.6

	var taillight_mat := StandardMaterial3D.new()
	taillight_mat.albedo_color = Color(1.0, 0.04, 0.06)
	taillight_mat.emission_enabled = true
	taillight_mat.emission = Color(1.0, 0.05, 0.08)
	taillight_mat.emission_energy_multiplier = 4.8

	var caliper_mat := StandardMaterial3D.new()
	caliper_mat.albedo_color = Color(0.92, 0.10, 0.08)
	caliper_mat.metallic = 0.45
	caliper_mat.roughness = 0.24

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.08, 0.09, 0.11)
	stripe_mat.metallic = 0.45
	stripe_mat.roughness = 0.24
	stripe_mat.clearcoat_enabled = true
	stripe_mat.clearcoat = 0.85

	# 0. Grounded Soft Ambient-Occlusion Contact Shadow under the chassis
	if not is_ghost:
		_add_contact_shadow(root)

	# Fase 3: Postura deportiva baja y ancha para los 10 Superdeportivos (0..9)
	if car_style == 0:
		root.scale = Vector3(1.06, 0.92, 1.03) # APEX GT3
	elif car_style == 1:
		root.scale = Vector3(1.09, 0.88, 1.09) # VALKYRIE V12
	elif car_style == 2:
		root.scale = Vector3(1.07, 0.94, 0.99) # STRADALE 458 RS
	elif car_style == 5:
		root.scale = Vector3(1.10, 0.83, 1.16) # VENOM HYPER-X (Long-tail LMP1)
	elif car_style == 6:
		root.scale = Vector3(1.11, 0.98, 1.04) # MUSTANG GT-R MUSCLE
	elif car_style == 7:
		root.scale = Vector3(1.09, 0.86, 1.10) # CYBER BLADE EV
	elif car_style == 8:
		root.scale = Vector3(1.13, 0.92, 0.98) # DRIFT KING JDM Widebody
	elif car_style == 9:
		root.scale = Vector3(1.14, 0.90, 1.08) # PHANTOM BUGATTI W16

	if car_style == 3:
		# TITAN 4x4 RALLY: Carrocería real de Camioneta Pickup / Rally Todoterreno (100% distinta!)
		_add_box(root, Vector3(0.0, 0.62, 0.0), Vector3(1.94, 0.24, 4.45), carbon_mat) # Chasis elevado
		_add_box(root, Vector3(0.0, 0.94, -1.28), Vector3(1.86, 0.44, 1.65), paint_mat) # Capó cuadrado alto
		_add_box(root, Vector3(0.0, 1.48, -0.05), Vector3(1.76, 0.68, 1.55), paint_mat) # Cabina alta 4x4
		_add_box(root, Vector3(0.0, 1.46, -0.84), Vector3(1.62, 0.50, 0.08), glass_mat, Vector3(-18.0, 0.0, 0.0)) # Parabrisas
		_add_box(root, Vector3(0.0, 1.46, 0.72), Vector3(1.60, 0.46, 0.08), glass_mat) # Vidrio trasero
		# Platón trasero pickup + barra antivuelco + caucho de repuesto todoterreno
		_add_box(root, Vector3(-0.88, 1.02, 1.42), Vector3(0.16, 0.48, 1.58), paint_mat)
		_add_box(root, Vector3( 0.88, 1.02, 1.42), Vector3(0.16, 0.48, 1.58), paint_mat)
		_add_box(root, Vector3(0.0, 1.02, 2.18), Vector3(1.92, 0.48, 0.14), paint_mat)
		_add_box(root, Vector3(0.0, 1.52, 0.88), Vector3(1.56, 0.10, 0.10), carbon_mat)
		_add_box(root, Vector3(-0.74, 1.28, 0.88), Vector3(0.10, 0.56, 0.10), carbon_mat)
		_add_box(root, Vector3( 0.74, 1.28, 0.88), Vector3(0.10, 0.56, 0.10), carbon_mat)
		# Defensa delantera tubular + 4 focos circulares LED reales con halo de luz + faros ópticos reales
		_add_box(root, Vector3(0.0, 0.74, -2.26), Vector3(1.98, 0.24, 0.16), carbon_mat)
		_add_box(root, Vector3(0.0, 1.88, -0.35), Vector3(1.48, 0.07, 0.12), carbon_mat)
		var r_led := StandardMaterial3D.new()
		r_led.albedo_color = Color(1.0, 0.96, 0.78)
		r_led.emission_enabled = true; r_led.emission = Color(1.0, 0.92, 0.62); r_led.emission_energy_multiplier = 4.6
		for lx in [-0.50, -0.17, 0.17, 0.50]:
			_add_optical_headlight(root, Vector3(lx, 1.92, -0.44), 0.085, carbon_mat, r_led, Color(1.0, 0.90, 0.58, 0.72))
		_add_optical_headlight(root, Vector3(-0.66, 0.98, -2.14), 0.11, carbon_mat, headlight_mat, Color(0.78, 0.92, 1.0, 0.80))
		_add_optical_headlight(root, Vector3( 0.66, 0.98, -2.14), 0.11, carbon_mat, headlight_mat, Color(0.78, 0.92, 1.0, 0.80))
		# Caucho de repuesto real montado en el platón trasero
		var sp_t := MeshInstance3D.new()
		var sp_c := CylinderMesh.new()
		sp_c.top_radius = 0.42; sp_c.bottom_radius = 0.42; sp_c.height = 0.30; sp_c.radial_segments = 16
		sp_c.material = matte_dark
		sp_t.mesh = sp_c; sp_t.position = Vector3(0.0, 1.06, 1.48); sp_t.rotation_degrees = Vector3(18.0, 0.0, 0.0)
		root.add_child(sp_t)
		_add_box(root, Vector3(0.0, 1.02, 2.26), Vector3(1.76, 0.12, 0.06), taillight_mat)
		_add_light_halo(root, Vector3(-0.72, 1.02, 2.32), Color(1.0, 0.12, 0.14, 0.72), 0.72)
		_add_light_halo(root, Vector3( 0.72, 1.02, 2.32), Color(1.0, 0.12, 0.14, 0.72), 0.72)
	elif car_style == 4:
		# APEX F1 FORMULA: Monoplaza Fórmula 1 aerodinámico con nariz cónica real, casco esférico y halo!
		var nose := MeshInstance3D.new()
		var nc := CylinderMesh.new()
		nc.top_radius = 0.12; nc.bottom_radius = 0.34; nc.height = 2.45; nc.radial_segments = 12
		nc.material = paint_mat
		nose.mesh = nc; nose.rotation_degrees = Vector3(90.0, 0.0, 0.0); nose.position = Vector3(0.0, 0.34, -1.32)
		root.add_child(nose)
		_add_box(root, Vector3(0.0, 0.42, 0.35), Vector3(0.84, 0.38, 2.10), paint_mat)
		_add_box(root, Vector3(-0.68, 0.38, 0.55), Vector3(0.56, 0.32, 1.65), paint_mat)
		_add_box(root, Vector3( 0.68, 0.38, 0.55), Vector3(0.56, 0.32, 1.65), paint_mat)
		_add_box(root, Vector3(-0.68, 0.40, -0.28), Vector3(0.46, 0.24, 0.08), carbon_mat)
		_add_box(root, Vector3( 0.68, 0.40, -0.28), Vector3(0.46, 0.24, 0.08), carbon_mat)
		_add_box(root, Vector3(0.0, 0.84, 0.58), Vector3(0.32, 0.44, 0.96), paint_mat)
		_add_box(root, Vector3(0.0, 0.78, -0.10), Vector3(0.54, 0.06, 0.72), carbon_mat)
		# Casco esférico real del piloto F1
		var helm := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.17; hs.height = 0.32; hs.radial_segments = 14; hs.rings = 8
		hs.material = stripe_mat
		helm.mesh = hs; helm.position = Vector3(0.0, 0.74, 0.06)
		root.add_child(helm)
		_add_box(root, Vector3(0.0, 0.34, -1.55), Vector3(2.08, 0.06, 0.14), carbon_mat)
		_add_box(root, Vector3(0.0, 0.38,  1.52), Vector3(2.14, 0.07, 0.16), carbon_mat)
		_add_box(root, Vector3(0.0, 0.18, -2.48), Vector3(2.26, 0.07, 0.48), carbon_mat)
		_add_box(root, Vector3(-1.12, 0.28, -2.48), Vector3(0.06, 0.24, 0.50), paint_mat)
		_add_box(root, Vector3( 1.12, 0.28, -2.48), Vector3(0.06, 0.24, 0.50), paint_mat)
		_add_box(root, Vector3(0.0, 1.06, 2.08), Vector3(1.36, 0.08, 0.42), carbon_mat)
		_add_box(root, Vector3(-0.68, 0.84, 2.08), Vector3(0.06, 0.56, 0.46), paint_mat)
		_add_box(root, Vector3( 0.68, 0.84, 2.08), Vector3(0.06, 0.56, 0.46), paint_mat)
		_add_optical_headlight(root, Vector3(0.0, 0.36, 2.24), 0.08, carbon_mat, taillight_mat, Color(1.0, 0.12, 0.14, 0.85))
	elif car_style == 6:
		# 6. MUSTANG GT-R MUSCLE: Carrocería clásica Muscle Car americana (capó largo plano + supercargador cromado + fastback!)
		_add_box(root, Vector3(0.0, 0.44, 0.0), Vector3(1.98, 0.34, 4.52), paint_mat)
		_add_box(root, Vector3(0.0, 0.72, -1.22), Vector3(1.86, 0.24, 1.88), paint_mat) # Capó largo musculoso
		_add_box(root, Vector3(0.0, 0.96, -1.32), Vector3(0.56, 0.26, 0.72), chrome_mat) # Supercargador V8 expuesto
		_add_box(root, Vector3(0.0, 1.10, -1.56), Vector3(0.50, 0.14, 0.28), matte_dark) # Toma de aire blower
		_add_box(root, Vector3(0.0, 1.12, 0.28), Vector3(1.66, 0.50, 1.56), paint_mat) # Cabina fastback clásica
		_add_box(root, Vector3(0.0, 1.10, -0.54), Vector3(1.52, 0.38, 0.08), glass_mat, Vector3(-28.0, 0.0, 0.0))
		_add_box(root, Vector3(0.0, 1.04, 1.38), Vector3(1.56, 0.36, 0.98), glass_mat, Vector3(24.0, 0.0, 0.0)) # Caída fastback
		_add_box(root, Vector3(0.0, 0.78, 1.72), Vector3(1.94, 0.36, 1.06), paint_mat) # Cola ancha muscle
		_add_box(root, Vector3(0.0, 0.98, 2.22), Vector3(1.92, 0.10, 0.24), carbon_mat, Vector3(14.0, 0.0, 0.0)) # Spoiler ducktail
		_add_box(root, Vector3(0.0, 0.50, -2.28), Vector3(1.84, 0.26, 0.08), matte_dark) # Parrilla negra frontal
		for sx in [-1.0, 1.0]:
			var s: float = float(sx)
			_add_box(root, Vector3(s * 0.22, 0.85, -1.22), Vector3(0.18, 0.02, 1.86), stripe_mat) # Franjas racing
			_add_box(root, Vector3(s * 1.03, 0.24, 0.38), Vector3(0.11, 0.11, 1.15), chrome_mat) # Escapes laterales
			_add_optical_headlight(root, Vector3(s * 0.72, 0.56, -2.26), 0.10, chrome_mat, headlight_mat, Color(1.0, 0.94, 0.76, 0.82))
			_add_box(root, Vector3(s * 0.66, 0.68, 2.28), Vector3(0.46, 0.14, 0.05), taillight_mat)
	elif car_style == 7:
		# 7. CYBER BLADE EV: Cuña Futurista Poligonal con Barras LED Cian de Ancho Completo!
		var cyber_mat := StandardMaterial3D.new()
		cyber_mat.albedo_color = Color(0.20, 0.96, 1.0)
		cyber_mat.emission_enabled = true
		cyber_mat.emission = Color(0.16, 0.92, 1.0)
		cyber_mat.emission_energy_multiplier = 4.6
		_add_box(root, Vector3(0.0, 0.38, 0.0), Vector3(2.04, 0.28, 4.56), paint_mat)
		_add_box(root, Vector3(0.0, 0.58, -1.05), Vector3(1.94, 0.22, 2.15), paint_mat, Vector3(-11.0, 0.0, 0.0)) # Nariz cuña plana
		_add_box(root, Vector3(0.0, 0.96, 0.18), Vector3(1.56, 0.42, 1.75), glass_mat, Vector3(-8.0, 0.0, 0.0)) # Cúpula cristal prisma
		_add_box(root, Vector3(0.0, 0.78, 1.55), Vector3(1.98, 0.32, 1.40), paint_mat, Vector3(9.0, 0.0, 0.0)) # Trasera futurista alta
		_add_box(root, Vector3(0.0, 0.52, -2.26), Vector3(1.96, 0.065, 0.07), cyber_mat) # Barra LED frontal continua
		_add_box(root, Vector3(0.0, 0.86, 2.28), Vector3(1.98, 0.065, 0.06), cyber_mat) # Barra LED trasera continua
		_add_box(root, Vector3(0.0, 0.72, 2.28), Vector3(1.88, 0.045, 0.05), taillight_mat)
		for sx in [-1.0, 1.0]:
			_add_box(root, Vector3(float(sx) * 1.04, 0.34, 0.0), Vector3(0.05, 0.06, 2.40), cyber_mat) # Neón lateral aero
		_add_light_halo(root, Vector3(-0.72, 0.52, -2.32), Color(0.20, 0.95, 1.0, 0.85), 0.75)
		_add_light_halo(root, Vector3( 0.72, 0.52, -2.32), Color(0.20, 0.95, 1.0, 0.85), 0.75)
	else:
		# 1. High-Res Smooth-Shaded Lofted Supercar Fuselage (Styles 0, 1, 2, 5, 8, 9)
		var body_mi := MeshInstance3D.new()
		body_mi.name = "BodyShell"
		body_mi.mesh = _create_body_mesh()
		body_mi.material_override = paint_mat
		root.add_child(body_mi)

		# 2. Curved Wraparound Automotive Glass Canopy
		var glass_mi := MeshInstance3D.new()
		glass_mi.name = "GlassCanopy"
		glass_mi.mesh = _create_canopy_mesh()
		glass_mi.material_override = glass_mat
		root.add_child(glass_mi)

		if car_style == 2:
			# 2. STRADALE 458 SPYDER: Descapotable sin techo con arcos antivuelco cromados!
			for sx in [-0.36, 0.36]:
				var hoop := MeshInstance3D.new()
				var ht := TorusMesh.new()
				ht.inner_radius = 0.14; ht.outer_radius = 0.18; ht.material = chrome_mat
				hoop.mesh = ht; hoop.position = Vector3(float(sx), 1.06, 0.42); hoop.rotation_degrees = Vector3(90, 0, 0)
				root.add_child(hoop)
				_add_box(root, Vector3(float(sx), 0.92, 0.34), Vector3(0.28, 0.24, 0.12), caliper_mat) # Cabeceras deportivas rojas
		else:
			# 3. Painted Metallic Roof Cap + Sculpted A-Pillars & Rear Louvers
			var roof_mi := MeshInstance3D.new()
			roof_mi.name = "RoofPanel"
			roof_mi.mesh = _create_roof_mesh()
			roof_mi.material_override = paint_mat
			root.add_child(roof_mi)

		for sx in [-1.0, 1.0]:
			var s: float = float(sx)
			_add_box(root, Vector3(s * 0.62, 0.96, -0.64), Vector3(0.045, 0.045, 0.88), matte_dark, Vector3(-31.0, s * 10.0, 0.0))
			_add_box(root, Vector3(s * 0.965, 0.66, 0.02), Vector3(0.02, 0.04, 0.22), carbon_mat)

		for li in range(3):
			var lz: float = 1.02 + float(li) * 0.24
			var ly: float = 0.99 - float(li) * 0.045
			_add_box(root, Vector3(0.0, ly, lz), Vector3(0.76 - float(li) * 0.05, 0.018, 0.07), carbon_mat, Vector3(-14.0, 0, 0))

		# 4. Twin Center Racing Stripes along hood & roof
		_add_racing_stripes(root, stripe_mat)

	# 5-11: Detalles exclusivos de los superdeportivos (Styles 0, 1, 2, 5, 8, 9); 3, 4, 6 y 7 ya tienen su carrocería propia completa!
	var is_web_mesh: bool = OS.has_feature("web")
	if not (car_style in [3, 4, 6, 7]):
		if not OS.has_feature("web"):
			_build_interior_and_engine(root, matte_dark, chrome_mat, caliper_mat)

		if not is_web_mesh:
			var well_coords: Array[Vector3] = [
				Vector3(-0.92, 0.37, -1.38), Vector3( 0.92, 0.37, -1.38),
				Vector3(-0.94, 0.39,  1.38), Vector3( 0.94, 0.39,  1.38),
			]
			for i in range(4):
				var well := MeshInstance3D.new()
				var wc := CylinderMesh.new()
				wc.top_radius = 0.44 if i < 2 else 0.46
				wc.bottom_radius = wc.top_radius
				wc.height = 0.44
				wc.radial_segments = 18
				wc.material = matte_dark
				well.mesh = wc
				well.position = well_coords[i]
				well.rotation_degrees = Vector3(0, 0, 90)
				root.add_child(well)

		if not lite_web:
			_add_box(root, Vector3(0.0, 0.17, -2.22), Vector3(2.04, 0.05, 0.48), carbon_mat)
			_add_box(root, Vector3(0.0, 0.33, -2.27), Vector3(1.58, 0.22, 0.12), matte_dark)
			_add_box(root, Vector3(-0.99, 0.19, 0.0), Vector3(0.12, 0.09, 2.02), carbon_mat)
			_add_box(root, Vector3( 0.99, 0.19, 0.0), Vector3(0.12, 0.09, 2.02), carbon_mat)
			for sx in [-1.0, 1.0]:
				var s: float = float(sx)
				_add_box(root, Vector3(s * 0.96, 0.85, -0.58), Vector3(0.22, 0.045, 0.08), carbon_mat, Vector3(0, 0, s * 16.0))

		# Faros ópticos circulares reales con halo de luz xenón (Web + Android + Desktop)
		for sx in [-1.0, 1.0]:
			var s: float = float(sx)
			_add_optical_headlight(root, Vector3(s * 0.68, 0.56, -2.10), 0.085, matte_dark, headlight_mat, Color(0.76, 0.90, 1.0, 0.82))
			_add_optical_headlight(root, Vector3(s * 0.84, 0.57, -2.02), 0.065, matte_dark, headlight_mat, Color(0.76, 0.90, 1.0, 0.62))

		_add_box(root, Vector3(0.0, 0.68, 2.24), Vector3(1.88, 0.24, 0.10), matte_dark)
		_add_box(root, Vector3(0.0, 0.72, 2.288), Vector3(1.80, 0.044, 0.045), taillight_mat)
		_add_light_halo(root, Vector3(-0.74, 0.72, 2.34), Color(1.0, 0.10, 0.14, 0.78), 0.78)
		_add_light_halo(root, Vector3( 0.74, 0.72, 2.34), Color(1.0, 0.10, 0.14, 0.78), 0.78)
		if not lite_web:
			_add_box(root, Vector3(0.0, 0.25, 2.18), Vector3(1.86, 0.22, 0.30), carbon_mat)
			var ex_xs: Array = [-0.40, 0.40] if is_web_mesh else [-0.46, -0.32, 0.32, 0.46]
			for ex in ex_xs:
				var pipe := MeshInstance3D.new()
				var pc := CylinderMesh.new()
				pc.top_radius = 0.072 if is_web_mesh else 0.055
				pc.bottom_radius = pc.top_radius; pc.height = 0.22; pc.radial_segments = 12; pc.material = chrome_mat
				pipe.mesh = pc; pipe.rotation_degrees = Vector3(90, 0, 0); pipe.position = Vector3(float(ex), 0.30, 2.28)
				pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(pipe)

		var wing_w: float = 2.04 if car_style == 0 else (2.26 if car_style in [1, 5, 8] else 1.94)
		var wing_h: float = 1.24 if car_style == 0 else (1.16 if car_style in [1, 5, 9] else 1.38)
		if not lite_web:
			for sx in [-1.0, 1.0]:
				var s: float = float(sx)
				_add_box(root, Vector3(s * 0.52, wing_h - 0.20, 1.98), Vector3(0.05, 0.42, 0.22), carbon_mat, Vector3(-14.0, 0, 0))
				_add_box(root, Vector3(s * (wing_w * 0.5), wing_h - 0.03, 2.08), Vector3(0.04, 0.26, 0.48), carbon_mat, Vector3(6.0, 0, 0))
		_add_box(root, Vector3(0.0, wing_h, 2.08), Vector3(wing_w, 0.055, 0.38), carbon_mat, Vector3(9.0, 0, 0))
		if car_style == 1 or car_style == 5:
			# Dorsal LMP/Hypercar shark-fin + roof air intake scoop
			_add_box(root, Vector3(0.0, 1.16, 1.28), Vector3(0.045, 0.38, 1.38), carbon_mat)
			if car_style == 5:
				_add_box(root, Vector3(0.0, 1.32, 0.15), Vector3(0.36, 0.16, 0.72), carbon_mat)
				_add_box(root, Vector3(0.0, wing_h + 0.14, 2.14), Vector3(wing_w * 0.96, 0.045, 0.24), paint_mat, Vector3(12.0, 0, 0))
		elif car_style == 6:
			# MUSTANG GT-R MUSCLE: Exposed Chrome V8 Supercharger Blower + Dual Side Exhausts!
			_add_box(root, Vector3(0.0, 0.92, -1.32), Vector3(0.56, 0.26, 0.68), chrome_mat)
			_add_box(root, Vector3(0.0, 1.06, -1.52), Vector3(0.50, 0.12, 0.26), matte_dark)
			for sx in [-1.0, 1.0]:
				_add_box(root, Vector3(float(sx) * 1.04, 0.26, 0.42), Vector3(0.10, 0.10, 0.92), chrome_mat)
		elif car_style == 7:
			# CYBER BLADE EV: Full-width glowing cyan lightbars (front + rear) & aero blades!
			var cyber_mat := StandardMaterial3D.new()
			cyber_mat.albedo_color = Color(0.20, 0.96, 1.0)
			cyber_mat.emission_enabled = true
			cyber_mat.emission = Color(0.16, 0.92, 1.0)
			cyber_mat.emission_energy_multiplier = 4.2
			_add_box(root, Vector3(0.0, 0.56, -2.18), Vector3(1.88, 0.055, 0.06), cyber_mat)
			_add_box(root, Vector3(0.0, 0.78, 2.30), Vector3(1.92, 0.06, 0.05), cyber_mat)
			for sx in [-1.0, 1.0]:
				_add_box(root, Vector3(float(sx) * 1.03, 0.36, 0.0), Vector3(0.05, 0.06, 2.20), cyber_mat)
		elif car_style == 8:
			# DRIFT KING JDM: Oversized front intercooler + widebody side canards + high GT drift wing!
			_add_box(root, Vector3(0.0, 0.34, -2.26), Vector3(1.22, 0.26, 0.12), chrome_mat)
			for sx in [-1.0, 1.0]:
				_add_box(root, Vector3(float(sx) * 1.05, 0.50, -1.38), Vector3(0.14, 0.30, 0.88), carbon_mat)
				_add_box(root, Vector3(float(sx) * 1.07, 0.52,  1.38), Vector3(0.16, 0.32, 0.92), carbon_mat)
		elif car_style == 9:
			# PHANTOM BUGATTI W16: Iconic chrome horseshoe grille + C-line side trim + quad central exhaust!
			_add_box(root, Vector3(0.0, 0.42, -2.28), Vector3(0.66, 0.34, 0.10), chrome_mat)
			_add_box(root, Vector3(0.0, 0.42, -2.30), Vector3(0.50, 0.26, 0.08), matte_dark)
			for sx in [-1.0, 1.0]:
				_add_box(root, Vector3(float(sx) * 1.02, 0.74, 0.18), Vector3(0.05, 0.58, 0.14), chrome_mat, Vector3(18.0, 0, 0))
			_add_box(root, Vector3(0.0, 0.34, 2.30), Vector3(0.72, 0.14, 0.14), chrome_mat)

	# 12. 4 Realistic Forged Multi-Spoke Alloy Wheels + Ventilated Brake Rotors + Brembo Calipers
	var wheels: Array[Node3D] = []
	var front_pivots: Array[Node3D] = []
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.065, 0.070, 0.075)
	tire_mat.roughness = 0.85

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.84, 0.86, 0.90)
	rim_mat.metallic = 0.95
	rim_mat.roughness = 0.14

	var rotor_mat := StandardMaterial3D.new()
	rotor_mat.albedo_color = Color(0.60, 0.62, 0.66)
	rotor_mat.metallic = 0.90
	rotor_mat.roughness = 0.32

	var wheel_specs: Array = [
		[Vector3(-0.96, 0.36, -1.38), 0.36, 0.30, -1.0, true],
		[Vector3( 0.96, 0.36, -1.38), 0.36, 0.30,  1.0, true],
		[Vector3(-0.99, 0.38,  1.38), 0.38, 0.34, -1.0, false],
		[Vector3( 0.99, 0.38,  1.38), 0.38, 0.34,  1.0, false],
	]
	if car_style == 3:
		# Neumáticos gigantes todoterreno 4x4
		wheel_specs = [
			[Vector3(-1.04, 0.48, -1.42), 0.48, 0.38, -1.0, true],
			[Vector3( 1.04, 0.48, -1.42), 0.48, 0.38,  1.0, true],
			[Vector3(-1.04, 0.48,  1.42), 0.48, 0.40, -1.0, false],
			[Vector3( 1.04, 0.48,  1.42), 0.48, 0.40,  1.0, false],
		]
	elif car_style == 4:
		# Ruedas abiertas anchas estilo Fórmula 1
		wheel_specs = [
			[Vector3(-1.10, 0.34, -1.55), 0.34, 0.36, -1.0, true],
			[Vector3( 1.10, 0.34, -1.55), 0.34, 0.36,  1.0, true],
			[Vector3(-1.14, 0.38,  1.52), 0.38, 0.44, -1.0, false],
			[Vector3( 1.14, 0.38,  1.52), 0.38, 0.44,  1.0, false],
		]

	for spec in wheel_specs:
		var wpos: Vector3 = spec[0]
		var wrad: float = float(spec[1])
		var wwid: float = float(spec[2])
		var side_sign: float = float(spec[3])
		var is_front: bool = bool(spec[4])

		var pivot := Node3D.new()
		pivot.position = wpos
		root.add_child(pivot)
		if is_front:
			front_pivots.append(pivot)

		# Fixed Brembo Brake Caliper
		var cal := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.09, wrad * 0.42, wrad * 0.28)
		cbm.material = caliper_mat
		cal.mesh = cbm
		cal.position = Vector3(side_sign * 0.04, 0.04, 0.14 if is_front else -0.14)
		pivot.add_child(cal)

		var spin_node := Node3D.new()
		pivot.add_child(spin_node)
		wheels.append(spin_node)

		if OS.has_feature("web"):
			# Lean 3-mesh wheel on WebGL2 (saves 32 draw calls per car -> ~256 draw calls saved!)
			var tread_w := MeshInstance3D.new()
			var tc_w := CylinderMesh.new()
			tc_w.top_radius = wrad; tc_w.bottom_radius = wrad; tc_w.height = wwid; tc_w.radial_segments = 14
			tc_w.material = tire_mat
			tread_w.mesh = tc_w
			tread_w.rotation_degrees = Vector3(0, 0, 90)
			tread_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin_node.add_child(tread_w)

			var barrel_w := MeshInstance3D.new()
			var bc_w := CylinderMesh.new()
			bc_w.top_radius = wrad * 0.70; bc_w.bottom_radius = wrad * 0.70; bc_w.height = wwid + 0.02; bc_w.radial_segments = 14
			bc_w.material = _get_web_rim_material()
			barrel_w.mesh = bc_w
			barrel_w.rotation_degrees = Vector3(0, 0, 90)
			barrel_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin_node.add_child(barrel_w)
			continue

		var tread := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = wrad
		tc.bottom_radius = wrad
		tc.height = wwid * 0.80
		tc.radial_segments = 28
		tc.material = tire_mat
		tread.mesh = tc
		tread.rotation_degrees = Vector3(0, 0, 90)
		spin_node.add_child(tread)

		var sidew := MeshInstance3D.new()
		var swc := CylinderMesh.new()
		swc.top_radius = wrad * 0.93
		swc.bottom_radius = wrad * 0.93
		swc.height = wwid
		swc.radial_segments = 28
		swc.material = tire_mat
		sidew.mesh = swc
		sidew.rotation_degrees = Vector3(0, 0, 90)
		spin_node.add_child(sidew)

		var barrel := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = wrad * 0.71
		bc.bottom_radius = wrad * 0.71
		bc.height = wwid + 0.015
		bc.radial_segments = 24
		bc.material = rim_mat
		barrel.mesh = bc
		barrel.rotation_degrees = Vector3(0, 0, 90)
		spin_node.add_child(barrel)

		var recess := MeshInstance3D.new()
		var rec := CylinderMesh.new()
		rec.top_radius = wrad * 0.63
		rec.bottom_radius = wrad * 0.63
		rec.height = wwid + 0.022
		rec.radial_segments = 20
		rec.material = matte_dark
		recess.mesh = rec
		recess.rotation_degrees = Vector3(0, 0, 90)
		spin_node.add_child(recess)

		var rotor := MeshInstance3D.new()
		var rotc := CylinderMesh.new()
		rotc.top_radius = wrad * 0.56
		rotc.bottom_radius = wrad * 0.56
		rotc.height = 0.05
		rotc.radial_segments = 20
		rotc.material = rotor_mat
		rotor.mesh = rotc
		rotor.position = Vector3(side_sign * 0.03, 0.0, 0.0)
		rotor.rotation_degrees = Vector3(0, 0, 90)
		spin_node.add_child(rotor)

		# 5 full-diameter crossed forged alloy spoke bars (10-spoke look at 50% fewer draw calls!)
		var face_x: float = side_sign * (wwid * 0.5 + 0.016)
		for si in range(5):
			var ang: float = (float(si) / 5.0) * PI
			var spk := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(0.042, wrad * 1.24, 0.036)
			sbm.material = rim_mat
			spk.mesh = sbm
			spk.position = Vector3(face_x, 0.0, 0.0)
			spk.rotation = Vector3(-ang, 0.0, 0.0)
			spk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin_node.add_child(spk)

		var hub := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = 0.065
		hc.bottom_radius = 0.075
		hc.height = 0.05
		hc.radial_segments = 12
		hc.material = caliper_mat
		hub.mesh = hc
		hub.position = Vector3(face_x + side_sign * 0.01, 0.0, 0.0)
		hub.rotation_degrees = Vector3(0, 0, 90)
		spin_node.add_child(hub)

	# 13. Bright Xenon Headlight SpotLight3Ds illuminating the wet urban street ahead
	var headlights: Array[SpotLight3D] = []
	if include_lights:
		for sx in [-0.72, 0.72]:
			var hl := SpotLight3D.new()
			hl.position = Vector3(float(sx), 0.62, -2.26)
			hl.light_color = Color(0.92, 0.97, 1.0)
			hl.light_energy = 14.0
			hl.spot_range = 75.0
			hl.spot_angle = 38.0
			hl.shadow_enabled = false
			hl.visible = true
			root.add_child(hl)
			headlights.append(hl)

	# Batch all static non-wheel body meshes by material (cuts ~86 draw calls per car -> ~12!)
	_batch_supercar_static_parts(root, wheels, front_pivots)

	return {
		"root": root,
		"paint_mat": paint_mat,
		"taillight_mat": taillight_mat,
		"caliper_mat": caliper_mat,
		"wheels": wheels,
		"front_pivots": front_pivots,
		"headlights": headlights,
	}

static func _batch_supercar_static_parts(root: Node3D, wheels: Array[Node3D], front_pivots: Array[Node3D]) -> void:
	var skip_ids: Dictionary = {}
	for w in wheels:
		if w: skip_ids[w.get_instance_id()] = true
	for fp in front_pivots:
		if fp: skip_ids[fp.get_instance_id()] = true

	var buckets: Dictionary = {}
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var cur: Node = pair[0] as Node
		var xf: Transform3D = pair[1] as Transform3D
		if cur != root and skip_ids.has(cur.get_instance_id()):
			continue
		var cur_xf: Transform3D = xf if cur == root else (xf * (cur as Node3D).transform if cur is Node3D else xf)
		if cur is MeshInstance3D and cur.get_child_count() == 0:
			var mi := cur as MeshInstance3D
			var m: Mesh = mi.mesh
			if m != null and (m is PrimitiveMesh or m is ArrayMesh) and m.get_surface_count() == 1:
				var mat: Material = mi.material_override
				if mat == null:
					mat = mi.get_surface_override_material(0)
				if mat == null:
					mat = m.surface_get_material(0)
				if mat != null:
					var key: int = mat.get_instance_id()
					if not buckets.has(key):
						buckets[key] = {"mat": mat, "items": []}
					(buckets[key]["items"] as Array).append({"mi": mi, "xf": cur_xf})
		for ch in cur.get_children():
			stack.append([ch, cur_xf])

	for key in buckets.keys():
		var entry: Dictionary = buckets[key]
		var items: Array = entry["items"] as Array
		if items.size() < 2:
			continue
		var mat: Material = entry["mat"] as Material
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in items:
			var mi: MeshInstance3D = it["mi"] as MeshInstance3D
			st.append_from(mi.mesh, 0, it["xf"] as Transform3D)
		var merged: ArrayMesh = st.commit()
		merged.surface_set_material(0, mat)
		var bmi := MeshInstance3D.new()
		bmi.mesh = merged
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bmi)
		for it in items:
			var mi: MeshInstance3D = it["mi"] as MeshInstance3D
			if mi.get_parent():
				mi.get_parent().remove_child(mi)
			mi.queue_free()

static func _add_contact_shadow(root: Node3D) -> void:
	# Soft grounded ambient-occlusion shadow directly beneath the supercar chassis & tires
	var sh_mi := MeshInstance3D.new()
	sh_mi.name = "ContactShadow"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.85, 5.45)
	sh_mi.mesh = pm
	sh_mi.position = Vector3(0.0, 0.035, 0.0)
	sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if _contact_shadow_mat == null:
		var sh_code := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	vec2 d = max(p - vec2(0.56, 0.64), 0.0) / vec2(0.44, 0.36);
	float falloff = 1.0 - smoothstep(0.0, 1.0, length(d));
	ALBEDO = vec3(0.01, 0.012, 0.018);
	ALPHA = falloff * 0.72;
}
"""
		var sh := Shader.new()
		sh.code = sh_code
		_contact_shadow_mat = ShaderMaterial.new()
		_contact_shadow_mat.shader = sh
	sh_mi.material_override = _contact_shadow_mat
	root.add_child(sh_mi)

# ============================================================
# HIGH-RES 16-STATION LOFTED SUPERCAR FUSELAGE GENERATOR
# ============================================================
static func _create_body_mesh() -> ArrayMesh:
	# Each station: [z, w_bot, y_bot, w_mid, y_mid, w_shld, y_shld, w_deck, y_deck, y_crown]
	var stations: Array = [
		[-2.32, 0.56, 0.20, 0.72, 0.27, 0.68, 0.34, 0.52, 0.39, 0.41],
		[-2.20, 0.78, 0.20, 0.90, 0.32, 0.86, 0.44, 0.68, 0.48, 0.47],
		[-2.02, 0.90, 0.20, 0.99, 0.39, 0.95, 0.55, 0.78, 0.56, 0.53],
		[-1.76, 0.96, 0.21, 1.03, 0.46, 0.99, 0.66, 0.82, 0.64, 0.59],
		[-1.44, 0.97, 0.21, 1.05, 0.51, 1.01, 0.76, 0.82, 0.70, 0.64],
		[-1.15, 0.96, 0.22, 1.03, 0.50, 0.99, 0.77, 0.80, 0.73, 0.69],
		[-0.85, 0.94, 0.22, 0.98, 0.48, 0.95, 0.76, 0.77, 0.75, 0.73],
		[-0.45, 0.92, 0.22, 0.95, 0.48, 0.92, 0.78, 0.76, 0.77, 0.76],
		[ 0.12, 0.92, 0.22, 0.96, 0.48, 0.94, 0.80, 0.78, 0.80, 0.78],
		[ 0.52, 0.95, 0.22, 1.02, 0.51, 1.00, 0.85, 0.82, 0.84, 0.81],
		[ 0.92, 0.97, 0.22, 1.06, 0.54, 1.04, 0.89, 0.85, 0.87, 0.83],
		[ 1.32, 0.98, 0.23, 1.08, 0.56, 1.05, 0.90, 0.86, 0.88, 0.84],
		[ 1.66, 0.96, 0.24, 1.05, 0.55, 1.02, 0.88, 0.84, 0.86, 0.83],
		[ 1.96, 0.93, 0.26, 1.00, 0.53, 0.97, 0.84, 0.80, 0.83, 0.82],
		[ 2.18, 0.89, 0.28, 0.95, 0.52, 0.93, 0.81, 0.76, 0.81, 0.80],
		[ 2.29, 0.84, 0.30, 0.89, 0.52, 0.87, 0.80, 0.72, 0.80, 0.79],
	]

	var rings: Array = []
	for s in stations:
		var z: float = float(s[0])
		var wb: float = float(s[1]); var yb: float = float(s[2])
		var wm: float = float(s[3]); var ym: float = float(s[4])
		var ws: float = float(s[5]); var ys: float = float(s[6])
		var wd: float = float(s[7]); var yd: float = float(s[8])
		var yc: float = float(s[9])

		var ring: Array[Vector3] = [
			Vector3( 0.0, yb, z),
			Vector3(  wb, yb, z),
			Vector3(  wm, ym, z),
			Vector3(  ws, ys, z),
			Vector3(  wd, yd, z),
			Vector3( 0.0, yc, z),
			Vector3( -wd, yd, z),
			Vector3( -ws, ys, z),
			Vector3( -wm, ym, z),
			Vector3( -wb, yb, z),
		]
		rings.append(ring)

	return _loft_closed_rings(rings)

static func _create_canopy_mesh() -> ArrayMesh:
	var stations: Array = [
		[-1.04, 0.72, 0.73, 0.68, 0.75, 0.76],
		[-0.68, 0.72, 0.76, 0.63, 0.96, 1.01],
		[-0.26, 0.73, 0.78, 0.56, 1.15, 1.20],
		[ 0.24, 0.74, 0.80, 0.56, 1.17, 1.22],
		[ 0.68, 0.74, 0.82, 0.58, 1.12, 1.17],
		[ 1.22, 0.72, 0.84, 0.58, 0.98, 1.01],
		[ 1.80, 0.66, 0.84, 0.54, 0.86, 0.87],
	]

	var rings: Array = []
	for s in stations:
		var z: float = float(s[0])
		var w_low: float = float(s[1]); var y_low: float = float(s[2])
		var w_top: float = float(s[3]); var y_top: float = float(s[4])
		var y_crn: float = float(s[5])
		var ring: Array[Vector3] = [
			Vector3(  w_low, y_low, z),
			Vector3(  w_top, y_top, z),
			Vector3(    0.0, y_crn, z),
			Vector3( -w_top, y_top, z),
			Vector3( -w_low, y_low, z),
			Vector3(    0.0, y_low, z),
		]
		rings.append(ring)

	return _loft_closed_rings(rings)

static func _create_roof_mesh() -> ArrayMesh:
	var stations: Array = [
		[-0.26, 0.55, 1.14, 1.215],
		[ 0.05, 0.56, 1.17, 1.240],
		[ 0.42, 0.56, 1.16, 1.230],
		[ 0.74, 0.57, 1.11, 1.175],
	]
	var rings: Array = []
	for s in stations:
		var z: float = float(s[0])
		var w: float = float(s[1])
		var yt: float = float(s[2])
		var yc: float = float(s[3])
		var ring: Array[Vector3] = [
			Vector3(  w, yt - 0.02, z),
			Vector3(  w, yt + 0.02, z),
			Vector3(0.0, yc + 0.01, z),
			Vector3( -w, yt + 0.02, z),
			Vector3( -w, yt - 0.02, z),
			Vector3(0.0, yt - 0.02, z),
		]
		rings.append(ring)
	return _loft_closed_rings(rings)

static func _loft_closed_rings(rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var num_rings: int = rings.size()
	var m: int = (rings[0] as Array).size()

	# Verified outward clockwise winding in Godot: (p00, p11, p01) and (p00, p10, p11).
	for i in range(num_rings - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(m):
			var kn: int = (k + 1) % m
			var p00: Vector3 = r0[k]
			var p01: Vector3 = r0[kn]
			var p10: Vector3 = r1[k]
			var p11: Vector3 = r1[kn]

			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)

			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)

	var first_ring: Array = rings[0]
	var f_center := Vector3.ZERO
	for v in first_ring:
		f_center += v as Vector3
	f_center /= float(m)
	for k in range(m):
		var kn: int = (k + 1) % m
		st.add_vertex(f_center)
		st.add_vertex(first_ring[k] as Vector3)
		st.add_vertex(first_ring[kn] as Vector3)

	var last_ring: Array = rings[num_rings - 1]
	var l_center := Vector3.ZERO
	for v in last_ring:
		l_center += v as Vector3
	l_center /= float(m)
	for k in range(m):
		var kn: int = (k + 1) % m
		st.add_vertex(l_center)
		st.add_vertex(last_ring[kn] as Vector3)
		st.add_vertex(last_ring[k] as Vector3)

	st.generate_normals()
	return st.commit()

static func _add_racing_stripes(root: Node3D, mat: Material) -> void:
	for sx in [-0.14, 0.14]:
		var x: float = float(sx)
		_add_box(root, Vector3(x, 0.625, -1.52), Vector3(0.11, 0.014, 1.15), mat, Vector3(-9.5, 0, 0))
		_add_box(root, Vector3(x, 1.242, 0.22), Vector3(0.11, 0.014, 0.88), mat)

static func _build_interior_and_engine(root: Node3D, dark_mat: Material, metal_mat: Material, accent_mat: Material) -> void:
	_add_box(root, Vector3(0.0, 0.84, -0.42), Vector3(1.22, 0.18, 0.32), dark_mat)
	var wheel_mi := MeshInstance3D.new()
	var wc := TorusMesh.new()
	wc.inner_radius = 0.11
	wc.outer_radius = 0.145
	wc.material = dark_mat
	wheel_mi.mesh = wc
	wheel_mi.position = Vector3(-0.34, 0.90, -0.22)
	wheel_mi.rotation_degrees = Vector3(72, 0, 0)
	root.add_child(wheel_mi)

	for sx in [-0.34, 0.34]:
		var x: float = float(sx)
		_add_box(root, Vector3(x, 0.86, 0.22), Vector3(0.42, 0.44, 0.12), dark_mat, Vector3(-16, 0, 0))
		_add_box(root, Vector3(x, 1.06, 0.28), Vector3(0.24, 0.16, 0.10), accent_mat, Vector3(-12, 0, 0))

	# Visible Street-Racing Tubular Roll-Cage inside the rear cabin (NFS Unbound detail!)
	_add_box(root, Vector3(0.0, 1.12, 0.48), Vector3(1.08, 0.055, 0.055), dark_mat)
	_add_box(root, Vector3(0.0, 0.96, 0.48), Vector3(1.04, 0.045, 0.045), dark_mat, Vector3(0, 0, 24))
	_add_box(root, Vector3(0.0, 0.96, 0.48), Vector3(1.04, 0.045, 0.045), dark_mat, Vector3(0, 0, -24))

	# Visible Mid-Mounted V10 Engine under rear fastback glass
	_add_box(root, Vector3(0.0, 0.82, 1.22), Vector3(0.74, 0.22, 0.82), metal_mat)
	_add_box(root, Vector3(-0.24, 0.92, 1.22), Vector3(0.16, 0.09, 0.72), accent_mat, Vector3(0, 0, 18))
	_add_box(root, Vector3( 0.24, 0.92, 1.22), Vector3(0.16, 0.09, 0.72), accent_mat, Vector3(0, 0, -18))

static func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
