extends MeshInstance3D
## Generador reutilizable de marcas de derrape (Skidmarks) en coordenadas globales
## Usa ImmediateMesh dinámico en forma de cinta (ribbon) con desplazamiento +0.02m,
## buffer circular (MAX_SEGMENTS) y cortes limpios al despegar o dejar de patinar.

@export var max_segments: int = 300
@export var tire_width: float = 0.36
@export var surface_offset: float = 0.02

var _imm: ImmediateMesh = null
var _segments: Array[Dictionary] = []
var _has_prev: bool = false
var _prev_l: Vector3 = Vector3.ZERO
var _prev_r: Vector3 = Vector3.ZERO
var _prev_alpha: float = 0.0
var _dirty: bool = false

func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_imm = ImmediateMesh.new()
	mesh = _imm

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.05, 0.05, 0.05, 0.75)
	mat.roughness = 0.85
	mat.metallic = 0.0
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material_override = mat

func add_point(contact_point: Vector3, contact_normal: Vector3, car_right: Vector3, skid_intensity: float = 0.85) -> void:
	var n: Vector3 = contact_normal.normalized()
	if n.length_squared() < 0.01:
		n = Vector3.UP
	var base_p: Vector3 = contact_point + n * surface_offset
	var side: Vector3 = car_right.slide(n).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	var half_w: float = tire_width * 0.5
	var p_l: Vector3 = base_p - side * half_w
	var p_r: Vector3 = base_p + side * half_w
	var alpha_now: float = clampf(skid_intensity, 0.18, 1.0)

	if not _has_prev:
		_prev_l = p_l
		_prev_r = p_r
		_prev_alpha = alpha_now
		_has_prev = true
		return

	if p_l.distance_squared_to(_prev_l) < 0.14:
		return

	_segments.append({
		"p0l": _prev_l,
		"p0r": _prev_r,
		"p1l": p_l,
		"p1r": p_r,
		"n": n,
		"a0": _prev_alpha,
		"a1": alpha_now,
	})
	if _segments.size() > max_segments:
		_segments.pop_front()

	_prev_l = p_l
	_prev_r = p_r
	_prev_alpha = alpha_now
	_dirty = true

func end_stroke() -> void:
	_has_prev = false

func clear_trails() -> void:
	_segments.clear()
	_has_prev = false
	if _imm:
		_imm.clear_surfaces()
	_dirty = false

func _process(_delta: float) -> void:
	if not _dirty or not _imm:
		return
	_dirty = false
	_imm.clear_surfaces()
	var total: int = _segments.size()
	if total == 0:
		return
	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(total):
		var seg: Dictionary = _segments[i]
		# Desvanecimiento suave para que las marcas más antiguas desaparezcan gradualmente
		var age_fade: float = clampf(float(i + 1) / float(mini(total, 36)), 0.08, 1.0)
		var c0 := Color(1.0, 1.0, 1.0, float(seg["a0"]) * age_fade)
		var c1 := Color(1.0, 1.0, 1.0, float(seg["a1"]) * age_fade)
		var n: Vector3 = seg["n"] as Vector3
		var p0l: Vector3 = seg["p0l"] as Vector3
		var p0r: Vector3 = seg["p0r"] as Vector3
		var p1l: Vector3 = seg["p1l"] as Vector3
		var p1r: Vector3 = seg["p1r"] as Vector3

		_imm.surface_set_normal(n); _imm.surface_set_color(c0); _imm.surface_add_vertex(p0l)
		_imm.surface_set_normal(n); _imm.surface_set_color(c0); _imm.surface_add_vertex(p0r)
		_imm.surface_set_normal(n); _imm.surface_set_color(c1); _imm.surface_add_vertex(p1r)

		_imm.surface_set_normal(n); _imm.surface_set_color(c0); _imm.surface_add_vertex(p0l)
		_imm.surface_set_normal(n); _imm.surface_set_color(c1); _imm.surface_add_vertex(p1r)
		_imm.surface_set_normal(n); _imm.surface_set_color(c1); _imm.surface_add_vertex(p1l)
	_imm.surface_end()
