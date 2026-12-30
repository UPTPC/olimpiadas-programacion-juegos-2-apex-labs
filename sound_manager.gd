extends Node

# ══════════════════════════════════════════════════════════════
#  SoundManager — Autoload + Cargador OTA Doble-Ranura (A/B .pck)
#  Evita el bloqueo de archivo al actualizar una versión ya parcheada!
# ══════════════════════════════════════════════════════════════

const OTA_SLOT_A: String = "user://apex_patch_a.pck"
const OTA_SLOT_B: String = "user://apex_patch_b.pck"
const OTA_LEGACY: String = "user://apex_patch.pck"
const OTA_ACTIVE_FILE: String = "user://apex_active_slot.txt"
const APK_VER_PATH: String = "user://apex_apk_ver.txt"
const APP_BUILD_CODE: String = "16.0.0"

func _init() -> void:
	var prev_ver: String = ""
	if FileAccess.file_exists(APK_VER_PATH):
		var fv := FileAccess.open(APK_VER_PATH, FileAccess.READ)
		if fv:
			prev_ver = fv.get_as_text().strip_edges()
			fv.close()
	if prev_ver != APP_BUILD_CODE:
		# Nueva APK instalada: limpiar parches viejos para no tapar la nueva APK
		for p in [OTA_SLOT_A, OTA_SLOT_B, OTA_LEGACY, OTA_ACTIVE_FILE]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		var fw := FileAccess.open(APK_VER_PATH, FileAccess.WRITE)
		if fw:
			fw.store_string(APP_BUILD_CODE)
			fw.close()
	else:
		var pck_to_load: String = get_active_ota_path()
		if not pck_to_load.is_empty() and FileAccess.file_exists(pck_to_load):
			ProjectSettings.load_resource_pack(pck_to_load, true)

static func get_active_slot() -> String:
	if FileAccess.file_exists(OTA_ACTIVE_FILE):
		var f := FileAccess.open(OTA_ACTIVE_FILE, FileAccess.READ)
		if f:
			var s: String = f.get_as_text().strip_edges().to_lower()
			f.close()
			if s == "a" or s == "b":
				return s
	return ""

static func get_active_ota_path() -> String:
	var s: String = get_active_slot()
	if s == "a":
		return OTA_SLOT_A
	if s == "b":
		return OTA_SLOT_B
	if FileAccess.file_exists(OTA_LEGACY):
		return OTA_LEGACY
	return ""

static func get_next_ota_slot() -> String:
	return "b" if get_active_slot() == "a" else "a"

static func get_next_ota_path() -> String:
	return OTA_SLOT_B if get_next_ota_slot() == "b" else OTA_SLOT_A

static func commit_ota_slot(slot_name: String) -> void:
	var f := FileAccess.open(OTA_ACTIVE_FILE, FileAccess.WRITE)
	if f:
		f.store_string(slot_name)
		f.close()

func _ready() -> void:
	# Garantiza que GameConfig exista incluso si la app arrancó desde una APK vieja actualizada por OTA!
	if get_node_or_null("/root/GameConfig") == null and ResourceLoader.exists("res://scripts/game_config.gd"):
		var gc_scr := load("res://scripts/game_config.gd") as GDScript
		if gc_scr:
			var gc: Node = gc_scr.new() as Node
			if gc:
				gc.name = "GameConfig"
				get_tree().root.call_deferred("add_child", gc)

func apply_ota_and_reload() -> void:
	var tree := get_tree()
	if not tree:
		return
	var cur := tree.current_scene
	if cur and is_instance_valid(cur):
		cur.queue_free()
	await tree.process_frame
	await tree.process_frame
	for res_p in [
		"res://aaa_typography.gd",
		"res://turso_db.gd",
		"res://music_synth.gd",
		"res://engine_audio.gd",
		"res://supercar_mesh.gd",
		"res://real_car_factory.gd",
		"res://racing_hud.gd",
		"res://race_car.gd",
		"res://police_chaser.gd",
		"res://traffic_manager.gd",
		"res://race_track.gd",
		"res://scripts/game_config.gd",
		"res://scripts/racing_hud.gd",
		"res://scripts/minimap.gd",
		"res://scripts/ai_car.gd",
		"res://scripts/race_manager.gd",
		"res://scripts/skidmark_trail.gd",
		"res://scripts/main_menu.gd",
		"res://race_main.gd",
		"res://audio/epic_menu_music.ogg",
	]:
		ResourceLoader.load(res_p, "", ResourceLoader.CACHE_MODE_REPLACE)
	if get_node_or_null("/root/GameConfig") == null and ResourceLoader.exists("res://scripts/game_config.gd"):
		var gc_scr := load("res://scripts/game_config.gd") as GDScript
		if gc_scr:
			var gc: Node = gc_scr.new() as Node
			if gc:
				gc.name = "GameConfig"
				tree.root.add_child(gc)
	var fresh_scene := ResourceLoader.load("res://scenes/main_menu.tscn", "", ResourceLoader.CACHE_MODE_REPLACE_DEEP) as PackedScene
	if fresh_scene:
		tree.change_scene_to_packed(fresh_scene)
	else:
		tree.reload_current_scene()

func play_ui_select() -> void:
	pass

func play_ui_deploy() -> void:
	pass
