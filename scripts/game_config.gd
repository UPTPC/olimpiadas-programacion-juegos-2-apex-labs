extends Node
## Autoload GameConfig — Persistencia con ConfigFile (user://save_data.cfg),
## catálogo de 10 autos deportivos, color seleccionado, récord de vuelta, dinero y dificultad IA.

const SAVE_PATH := "user://save_data.cfg"
const SAVE_ENC_KEY := "ApexVel_GP_2026_Secret_v11!"
const FULL_STORE_URL := "https://apex-labs.itch.io/apex-velocity-grand-prix"
const FULL_PRICE_LABEL := "$3.99 USD"
const DEMO_MAX_TRACKS := 4
const DEMO_MAX_CARS := 3
const DEMO_ALLOWED_MODES: Array[String] = ["Carrera", "Contrarreloj"]

var race_scene_path: String = "res://main.tscn"
var main_menu_scene_path: String = "res://scenes/main_menu.tscn"
var launched_from_3d_menu: bool = false
var opened_full_garage: bool = false

var selected_car_color: Color = Color(0.85, 0.10, 0.10)
var selected_car_index: int = 0
var selected_track_index: int = 0
var ai_difficulty: String = "Normal" # "Fácil", "Normal", "Difícil"
var game_mode: String = "Carrera" # "Carrera", "Persecución", "Contrarreloj", "Drift", "Campeonato"
var weather_mode: String = "Atardecer" # "Día", "Atardecer", "Noche", "Lluvia"
var pilot_name: String = "PILOTO-01"
var underglow_idx: int = 0 # 0=Off, 1=Cian, 2=Magenta, 3=Verde Neón, 4=Rojo, 5=Dorado
var spoiler_idx: int = 0   # 0=Estándar, 1=Alerón GT3 Alto Carbono
var rim_idx: int = 0       # 0=Negro Forjado, 1=Plata CNC, 2=Oro Racing, 3=Bronce

var best_lap_time: float = 0.0
var track_records: Dictionary = {} # String(track_idx) -> float best_lap_sec
var player_money: int = 0
var unlocked_cars: Array = [0]
var car_upgrades: Dictionary = {} # String(car_idx) -> {"engine":0, "nitro":0, "brakes":0, "grip":0, "susp":0}
var achievements: Dictionary = {} # id -> bool
var career_stats: Dictionary = {
	"wins": 0,
	"races": 0,
	"top_speed_kmh": 0,
	"total_drift_pts": 0,
	"clean_laps": 0,
	"championship_wins": 0,
	"police_escapes": 0,
}
var championship_round: int = 0 # 0=no activo, 1..3=ronda actual de Copa
var championship_pts: int = 0

const GAME_MODES: Array[String] = ["Carrera", "Persecución", "Contrarreloj", "Drift", "Campeonato"]
const WEATHER_MODES: Array[String] = ["Día", "Atardecer", "Noche", "Lluvia"]
const UPGRADE_KEYS: Array[String] = ["engine", "nitro", "brakes", "grip", "susp"]
const UPGRADE_LABELS: Dictionary = {
	"engine": "MOTOR (VEL. PUNTA)",
	"nitro": "TURBO / NITRO",
	"brakes": "FRENOS CERÁMICOS",
	"grip": "NEUMÁTICOS / AGARRE",
	"susp": "SUSPENSIÓN GT3",
}
const ACHIEVEMENT_DEFS: Array[Dictionary] = [
	{"id": "first_race", "title": "DEBUT EN PISTA", "desc": "Completa tu primera carrera", "reward": 500},
	{"id": "first_win", "title": "PRIMER PODIO #1", "desc": "Gana una carrera en 1° lugar", "reward": 1000},
	{"id": "speed_300", "title": "BARRERA 300 KM/H", "desc": "Supera los 300 KM/H en pista", "reward": 800},
	{"id": "drift_5000", "title": "REY DEL DERRAPE", "desc": "Acumula 5,000 pts de Drift", "reward": 1200},
	{"id": "clean_lap", "title": "PILOTO LIMPIO", "desc": "Completa una vuelta sin choques", "reward": 750},
	{"id": "police_escape", "title": "MOST WANTED", "desc": "Completa una Persecución Policial", "reward": 1500},
	{"id": "champion", "title": "CAMPEÓN DE COPA", "desc": "Gana un Campeonato de 3 carreras", "reward": 2500},
	{"id": "tuner_pro", "title": "MECÁNICO PRO", "desc": "Mejora una pieza a Nivel 5", "reward": 1000},
]

var cars: Array[Dictionary] = [
	{
		"name": "APEX GT3 · Street Tuner",
		"car_style": 0,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 0,
		"max_speed": 92.0,
		"acceleration": 23.0,
		"nitro_power": 30.0,
		"stat_speed": 84,
		"stat_accel": 82,
		"stat_nitro": 84,
	},
	{
		"name": "MUSTANG GT-R · Muscle GT",
		"car_style": 6,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 1500,
		"max_speed": 96.0,
		"acceleration": 27.0,
		"nitro_power": 32.0,
		"stat_speed": 90,
		"stat_accel": 94,
		"stat_nitro": 88,
	},
	{
		"name": "VALKYRIE V12 · Hyper Sport",
		"car_style": 1,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 4000,
		"max_speed": 102.0,
		"acceleration": 25.0,
		"nitro_power": 34.0,
		"stat_speed": 97,
		"stat_accel": 90,
		"stat_nitro": 95,
	},
	{
		"name": "STRADALE 458 · Spyder RS",
		"car_style": 2,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 2200,
		"max_speed": 90.0,
		"acceleration": 25.5,
		"nitro_power": 30.0,
		"stat_speed": 87,
		"stat_accel": 93,
		"stat_nitro": 86,
	},
	{
		"name": "TITAN 4x4 · Rally Raid",
		"car_style": 3,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 2800,
		"max_speed": 91.0,
		"acceleration": 26.5,
		"nitro_power": 31.0,
		"stat_speed": 88,
		"stat_accel": 95,
		"stat_nitro": 89,
	},
	{
		"name": "APEX F1 · Formula GP",
		"car_style": 4,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 5500,
		"max_speed": 106.0,
		"acceleration": 28.0,
		"nitro_power": 34.0,
		"stat_speed": 99,
		"stat_accel": 98,
		"stat_nitro": 96,
	},
	{
		"name": "VENOM HYPER-X · Le Mans",
		"car_style": 5,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 4800,
		"max_speed": 105.0,
		"acceleration": 26.5,
		"nitro_power": 35.0,
		"stat_speed": 98,
		"stat_accel": 94,
		"stat_nitro": 98,
	},
	{
		"name": "CYBER BLADE · Hyper EV",
		"car_style": 7,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 5200,
		"max_speed": 103.0,
		"acceleration": 29.5,
		"nitro_power": 34.0,
		"stat_speed": 96,
		"stat_accel": 100,
		"stat_nitro": 97,
	},
	{
		"name": "DRIFT KING · JDM Widebody",
		"car_style": 8,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 2600,
		"max_speed": 92.0,
		"acceleration": 26.0,
		"nitro_power": 32.0,
		"stat_speed": 89,
		"stat_accel": 93,
		"stat_nitro": 92,
	},
	{
		"name": "PHANTOM BUGATTI · W16",
		"car_style": 9,
		"scene_path": "res://scenes/player_car.tscn",
		"price": 7500,
		"max_speed": 110.0,
		"acceleration": 28.5,
		"nitro_power": 36.0,
		"stat_speed": 100,
		"stat_accel": 99,
		"stat_nitro": 100,
	},
]

func _ready() -> void:
	load_data()

func get_selected_car() -> Dictionary:
	var idx: int = clampi(selected_car_index, 0, cars.size() - 1)
	return cars[idx]

func get_upgrade_level(car_idx: int, key: String) -> int:
	var ck: String = str(car_idx)
	if not car_upgrades.has(ck):
		return 0
	var d: Dictionary = car_upgrades[ck] as Dictionary
	return clampi(int(d.get(key, 0)), 0, 5)

func get_upgrade_cost(lvl: int) -> int:
	if lvl >= 5:
		return 0
	var costs: Array[int] = [450, 900, 1500, 2400, 3600]
	return costs[clampi(lvl, 0, costs.size() - 1)]

func buy_upgrade(car_idx: int, key: String) -> bool:
	var cur: int = get_upgrade_level(car_idx, key)
	if cur >= 5:
		return false
	var cost: int = get_upgrade_cost(cur)
	if player_money < cost:
		return false
	player_money -= cost
	var ck: String = str(car_idx)
	if not car_upgrades.has(ck):
		car_upgrades[ck] = {"engine": 0, "nitro": 0, "brakes": 0, "grip": 0, "susp": 0}
	var d: Dictionary = car_upgrades[ck] as Dictionary
	d[key] = cur + 1
	car_upgrades[ck] = d
	if cur + 1 >= 5:
		unlock_achievement("tuner_pro")
	save_data()
	return true

func get_tuned_car_stats(car_idx: int = -1) -> Dictionary:
	var idx: int = selected_car_index if car_idx < 0 else clampi(car_idx, 0, cars.size() - 1)
	var base: Dictionary = cars[idx]
	var lv_eng: int = get_upgrade_level(idx, "engine")
	var lv_nit: int = get_upgrade_level(idx, "nitro")
	var lv_brk: int = get_upgrade_level(idx, "brakes")
	var lv_grp: int = get_upgrade_level(idx, "grip")
	var lv_sus: int = get_upgrade_level(idx, "susp")
	return {
		"name": str(base.get("name", "APEX GT3")),
		"car_style": int(base.get("car_style", 0)),
		"max_speed": float(base.get("max_speed", 92.0)) + float(lv_eng) * 3.4,
		"acceleration": float(base.get("acceleration", 23.0)) + float(lv_eng) * 1.15 + float(lv_sus) * 0.45,
		"nitro_power": float(base.get("nitro_power", 30.0)) + float(lv_nit) * 2.6,
		"brake_force": 38.0 + float(lv_brk) * 4.2,
		"turn_speed": 1.24 + float(lv_grp) * 0.045 + float(lv_sus) * 0.025,
		"stat_speed": mini(100, int(base.get("stat_speed", 84)) + lv_eng * 3),
		"stat_accel": mini(100, int(base.get("stat_accel", 82)) + lv_eng * 2 + lv_sus),
		"stat_nitro": mini(100, int(base.get("stat_nitro", 84)) + lv_nit * 3),
	}

func unlock_achievement(ach_id: String) -> Dictionary:
	if bool(achievements.get(ach_id, false)):
		return {}
	for def in ACHIEVEMENT_DEFS:
		if str(def["id"]) == ach_id:
			achievements[ach_id] = true
			var rew: int = int(def.get("reward", 500))
			player_money += rew
			save_data()
			return def
	return {}

func get_track_best_lap(track_idx: int) -> float:
	var tk: String = str(track_idx)
	return float(track_records.get(tk, 0.0))

func get_ai_speed_multiplier() -> float:
	if ai_difficulty == "Fácil":
		return 0.80
	elif ai_difficulty == "Difícil":
		return 1.18
	return 1.00

func format_time(t_sec: float) -> String:
	if t_sec <= 0.0:
		return "--:--.--"
	var mins: int = int(t_sec / 60.0)
	var secs: int = int(fmod(t_sec, 60.0))
	var cs: int = int(fmod(t_sec * 100.0, 100.0))
	return "%02d:%02d.%02d" % [mins, secs, cs]

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "best_lap_time", best_lap_time)
	cfg.set_value("player", "track_records", track_records)
	cfg.set_value("player", "player_money", player_money)
	cfg.set_value("player", "unlocked_cars", unlocked_cars)
	cfg.set_value("player", "car_upgrades", car_upgrades)
	cfg.set_value("player", "achievements", achievements)
	cfg.set_value("player", "career_stats", career_stats)
	cfg.set_value("player", "pilot_name", pilot_name)
	cfg.set_value("garage", "selected_car_color", selected_car_color)
	cfg.set_value("garage", "selected_car_index", selected_car_index)
	cfg.set_value("garage", "selected_track_index", selected_track_index)
	cfg.set_value("garage", "ai_difficulty", ai_difficulty)
	cfg.set_value("garage", "game_mode", game_mode)
	cfg.set_value("garage", "weather_mode", weather_mode)
	cfg.set_value("garage", "underglow_idx", underglow_idx)
	cfg.set_value("garage", "spoiler_idx", spoiler_idx)
	cfg.set_value("garage", "rim_idx", rim_idx)
	cfg.save_encrypted_pass(SAVE_PATH, SAVE_ENC_KEY)

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var cfg := ConfigFile.new()
	var is_encrypted: bool = false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f != null:
		if f.get_length() >= 4:
			var hdr: PackedByteArray = f.get_buffer(4)
			is_encrypted = (hdr[0] == 0x47 and hdr[1] == 0x44 and hdr[2] == 0x45 and hdr[3] == 0x43) # "GDEC"
		f.close()
	var err: Error = cfg.load_encrypted_pass(SAVE_PATH, SAVE_ENC_KEY) if is_encrypted else cfg.load(SAVE_PATH)
	if err != OK:
		return
	if not is_encrypted:
		# Migrar silenciosamente al formato cifrado la próxima vez que se guarde
		pass
	best_lap_time = float(cfg.get_value("player", "best_lap_time", 0.0))
	var saved_tr: Variant = cfg.get_value("player", "track_records", {})
	if saved_tr is Dictionary:
		track_records = saved_tr as Dictionary
	player_money = int(cfg.get_value("player", "player_money", 0))
	var saved_u: Variant = cfg.get_value("player", "unlocked_cars", [0])
	if saved_u is Array and not (saved_u as Array).is_empty():
		unlocked_cars = saved_u as Array
	var saved_up: Variant = cfg.get_value("player", "car_upgrades", {})
	if saved_up is Dictionary:
		car_upgrades = saved_up as Dictionary
	var saved_ach: Variant = cfg.get_value("player", "achievements", {})
	if saved_ach is Dictionary:
		achievements = saved_ach as Dictionary
	var saved_st: Variant = cfg.get_value("player", "career_stats", {})
	if saved_st is Dictionary:
		for k in (saved_st as Dictionary).keys():
			career_stats[k] = (saved_st as Dictionary)[k]
	pilot_name = str(cfg.get_value("player", "pilot_name", "PILOTO-01"))
	var saved_c: Variant = cfg.get_value("garage", "selected_car_color", Color(0.85, 0.10, 0.10))
	if saved_c is Color:
		selected_car_color = saved_c as Color
	selected_car_index = clampi(int(cfg.get_value("garage", "selected_car_index", 0)), 0, cars.size() - 1)
	selected_track_index = clampi(int(cfg.get_value("garage", "selected_track_index", 0)), 0, 26)
	ai_difficulty = str(cfg.get_value("garage", "ai_difficulty", "Normal"))
	game_mode = str(cfg.get_value("garage", "game_mode", "Carrera"))
	if not (game_mode in GAME_MODES):
		game_mode = "Carrera"
	weather_mode = str(cfg.get_value("garage", "weather_mode", "Atardecer"))
	if not (weather_mode in WEATHER_MODES):
		weather_mode = "Atardecer"
	underglow_idx = clampi(int(cfg.get_value("garage", "underglow_idx", 0)), 0, 5)
	spoiler_idx = clampi(int(cfg.get_value("garage", "spoiler_idx", 0)), 0, 1)
	rim_idx = clampi(int(cfg.get_value("garage", "rim_idx", 0)), 0, 3)
	if is_demo_build():
		selected_track_index = clampi(selected_track_index, 0, DEMO_MAX_TRACKS - 1)
		if not (game_mode in DEMO_ALLOWED_MODES):
			game_mode = "Carrera"

func is_demo_build() -> bool:
	if OS.has_feature("web") and not OS.has_feature("full_web"):
		return true
	if OS.has_feature("android") and not OS.has_feature("ultra_edition"):
		return true
	var lm := get_node_or_null("/root/LicenseManager")
	if lm and lm.has_method("is_license_valid") and not bool(lm.call("is_license_valid")):
		return true
	return false

func is_track_locked_by_demo(track_idx: int) -> bool:
	return is_demo_build() and track_idx >= DEMO_MAX_TRACKS

func is_car_locked_by_demo(car_idx: int) -> bool:
	return is_demo_build() and car_idx >= DEMO_MAX_CARS

func is_mode_locked_by_demo(mode_name: String) -> bool:
	return is_demo_build() and not (mode_name in DEMO_ALLOWED_MODES)

func open_full_store_page() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open('%s', '_blank');" % FULL_STORE_URL)
	else:
		OS.shell_open(FULL_STORE_URL)

func check_and_save_best_lap(lap_time: float) -> bool:
	if lap_time <= 1.0:
		return false
	var is_new: bool = false
	var tk: String = str(selected_track_index)
	var prev_tr: float = float(track_records.get(tk, 0.0))
	if prev_tr == 0.0 or lap_time < prev_tr:
		track_records[tk] = lap_time
		is_new = true
	if best_lap_time == 0.0 or lap_time < best_lap_time:
		best_lap_time = lap_time
		is_new = true
	if is_new:
		save_data()
	return is_new

func add_money(amount: int) -> void:
	if amount <= 0:
		return
	player_money += amount
	save_data()

func is_car_unlocked(index: int) -> bool:
	for u in unlocked_cars:
		if int(u) == index:
			return true
	return false

func unlock_car(index: int) -> bool:
	if index < 0 or index >= cars.size():
		return false
	if is_car_unlocked(index):
		return true
	var price: int = int(cars[index].get("price", 0))
	if player_money < price:
		return false
	player_money -= price
	unlocked_cars.append(index)
	save_data()
	return true
