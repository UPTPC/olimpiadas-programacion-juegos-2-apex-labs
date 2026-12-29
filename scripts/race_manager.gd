extends Node
## Gestor Oficial de Carrera (RaceManager):
## - Cuenta regresiva inicial 3 - 2 - 1 - ¡YA! con bloqueo can_drive y beeps opcionales
## - Checkpoints Area3D en orden sobre RacePath (anti-trampa)
## - Posición en tiempo real (1° / N), cronómetro total, mejor vuelta (GameConfig) y recompensas.

signal race_finished(final_position: int, total_time: float, reward: int)

@export var total_laps: int = 3
@export var race_path: Path3D = null
@export var player: Node3D = null
@export var hud: Node = null
@export var checkpoints_container: Node3D = null
@export var checkpoint_count: int = 8
@export var countdown_beep: AudioStream = null
@export var go_beep: AudioStream = null

var race_started: bool = false
var is_finished: bool = false
var race_time: float = 0.0
var lap_time: float = 0.0
var _participants: Array[Dictionary] = []
var _beep_player: AudioStreamPlayer = null
var _countdown_running: bool = false

func _ready() -> void:
	_beep_player = AudioStreamPlayer.new()
	_beep_player.name = "CountdownAudio"
	add_child(_beep_player)
	if countdown_beep == null and ResourceLoader.exists("res://audio/countdown_beep.wav"):
		countdown_beep = load("res://audio/countdown_beep.wav") as AudioStream
	if go_beep == null and ResourceLoader.exists("res://audio/countdown_go.wav"):
		go_beep = load("res://audio/countdown_go.wav") as AudioStream

func setup_race(p_node: Node3D, r_path: Path3D, hud_node: Node, cp_root: Node3D, laps: int = 3) -> void:
	player = p_node
	race_path = r_path
	hud = hud_node
	checkpoints_container = cp_root
	total_laps = maxi(1, laps)
	race_started = false
	is_finished = false
	race_time = 0.0
	lap_time = 0.0
	_rebuild_checkpoints()
	_collect_participants()
	_set_all_can_drive(false)

func start_countdown_sequence() -> void:
	if _countdown_running:
		return
	_countdown_running = true
	race_started = false
	is_finished = false
	race_time = 0.0
	lap_time = 0.0
	_collect_participants()
	_set_all_can_drive(false)

	var steps: Array[String] = ["3", "2", "1", "¡YA!"]
	for i in range(steps.size()):
		if not is_inside_tree():
			return
		var txt: String = steps[i]
		var is_go: bool = (i == 3)
		if hud and hud.has_method("show_countdown_step"):
			hud.call("show_countdown_step", txt, is_go)
		_play_countdown_sound(is_go)
		if is_go:
			race_started = true
			_set_all_can_drive(true)
			await get_tree().create_timer(0.8).timeout
			if hud and hud.has_method("hide_countdown"):
				hud.call("hide_countdown")
		else:
			await get_tree().create_timer(1.0).timeout
	_countdown_running = false

func _play_countdown_sound(is_go: bool) -> void:
	if not _beep_player:
		return
	var st: AudioStream = go_beep if is_go else countdown_beep
	if st != null:
		_beep_player.stream = st
		_beep_player.play()

func _set_all_can_drive(enabled: bool) -> void:
	if player and is_instance_valid(player) and "can_drive" in player:
		player.set("can_drive", enabled)
	for r in get_tree().get_nodes_in_group("rivals"):
		if is_instance_valid(r) and "can_drive" in r:
			r.set("can_drive", enabled)

func _collect_participants() -> void:
	_participants.clear()
	if player and is_instance_valid(player):
		_participants.append({
			"node": player,
			"is_player": true,
			"current_lap": 1,
			"last_checkpoint": 0,
			"total_progress": 0.0,
			"finished": false,
		})
	for r in get_tree().get_nodes_in_group("rivals"):
		if is_instance_valid(r) and r is Node3D and (r as Node3D).visible:
			_participants.append({
				"node": r,
				"is_player": false,
				"current_lap": 1,
				"last_checkpoint": 0,
				"total_progress": 0.0,
				"finished": false,
			})

func _rebuild_checkpoints() -> void:
	if not checkpoints_container or not race_path or not race_path.curve:
		return
	for ch in checkpoints_container.get_children():
		ch.queue_free()
	var curve: Curve3D = race_path.curve
	var c_len: float = curve.get_baked_length()
	if c_len < 10.0:
		return
	for idx in range(checkpoint_count):
		var frac: float = float(idx) / float(checkpoint_count)
		var d: float = frac * c_len
		var p_loc: Vector3 = curve.sample_baked(d)
		var p_next: Vector3 = curve.sample_baked(fposmod(d + 2.0, c_len))
		var area := Area3D.new()
		area.name = "Checkpoint_%d" % idx
		area.monitoring = true
		area.monitorable = false
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(26.0, 10.0, 6.0)
		col.shape = box
		area.add_child(col)
		checkpoints_container.add_child(area)
		var p_world: Vector3 = race_path.to_global(p_loc)
		var p_next_world: Vector3 = race_path.to_global(p_next)
		area.global_position = p_world + Vector3(0.0, 2.5, 0.0)
		if p_world.distance_squared_to(p_next_world) > 0.01:
			area.look_at(p_next_world + Vector3(0.0, 2.5, 0.0), Vector3.UP)
		var cp_i: int = idx
		area.body_entered.connect(func(body: Node3D): _on_checkpoint_entered(cp_i, body))

func _on_checkpoint_entered(cp_idx: int, body: Node3D) -> void:
	if not race_started or is_finished:
		return
	for entry in _participants:
		if entry["node"] != body or bool(entry["finished"]):
			continue
		var last_cp: int = int(entry["last_checkpoint"])
		if cp_idx == 0:
			# Anti-trampa: solo suma vuelta si recorrió casi todos los checkpoints previos
			if last_cp >= checkpoint_count - 2:
				entry["last_checkpoint"] = 0
				if bool(entry["is_player"]):
					var gc := get_node_or_null("/root/GameConfig")
					if gc and gc.has_method("check_and_save_best_lap"):
						if bool(gc.call("check_and_save_best_lap", lap_time)):
							if hud and hud.has_method("show_new_record_banner"):
								hud.call("show_new_record_banner", lap_time)
					# Logro de vuelta limpia sin choques
					if gc and player and "wall_hit_count" in player and int(player.get("wall_hit_count")) == 0:
						var st: Dictionary = gc.get("career_stats") as Dictionary
						st["clean_laps"] = int(st.get("clean_laps", 0)) + 1
						gc.set("career_stats", st)
						var ach: Dictionary = gc.call("unlock_achievement", "clean_lap") as Dictionary
						if not ach.is_empty() and hud and hud.has_method("show_achievement_banner"):
							hud.call("show_achievement_banner", str(ach["title"]), int(ach["reward"]))
					lap_time = 0.0
				var next_lap: int = int(entry["current_lap"]) + 1
				entry["current_lap"] = next_lap
				if next_lap > total_laps:
					entry["finished"] = true
					if bool(entry["is_player"]):
						_finish_player_race()
		elif cp_idx > last_cp and cp_idx <= last_cp + 3:
			entry["last_checkpoint"] = cp_idx

func _finish_player_race() -> void:
	is_finished = true
	var final_pos: int = _get_player_position()
	var gc := get_node_or_null("/root/GameConfig")
	var gmode: String = str(gc.get("game_mode")) if gc else "Carrera"
	var reward: int = 1000 if final_pos == 1 else (600 if final_pos == 2 else (300 if final_pos == 3 else 150))
	var extra_note: String = ""

	if gmode == "Drift" and player and "drift_points" in player:
		var dpts: int = int(player.get("drift_points"))
		reward = maxi(300, int(dpts * 0.45))
		extra_note = "PUNTOS DRIFT: %d" % dpts
	elif gmode == "Persecución":
		reward += 750
		extra_note = "¡ESCAPASTE DE LA POLICÍA! (+$750)"
	elif gmode == "Contrarreloj":
		reward = 850
		extra_note = "CONTRARRELOJ COMPLETADO"
	elif gmode == "Campeonato" and gc:
		var pts_earned: int = 25 if final_pos == 1 else (18 if final_pos == 2 else (12 if final_pos == 3 else 6))
		var cur_r: int = maxi(1, int(gc.get("championship_round")))
		var tot_p: int = int(gc.get("championship_pts")) + pts_earned
		gc.set("championship_pts", tot_p)
		if cur_r >= 3:
			if tot_p >= 50:
				reward += 2500
				extra_note = "🏆 ¡CAMPEÓN DE COPA! (%d PTS · +$2500)" % tot_p
				var ach_c: Dictionary = gc.call("unlock_achievement", "champion") as Dictionary
				if not ach_c.is_empty() and hud and hud.has_method("show_achievement_banner"):
					hud.call("show_achievement_banner", str(ach_c["title"]), int(ach_c["reward"]))
			else:
				extra_note = "COPA FINALIZADA (%d PTS)" % tot_p
			gc.set("championship_round", 0)
			gc.set("championship_pts", 0)
		else:
			gc.set("championship_round", cur_r + 1)
			extra_note = "COPA RONDA %d/3 · +%d PTS (TOTAL %d)" % [cur_r, pts_earned, tot_p]

	if gc:
		var st: Dictionary = gc.get("career_stats") as Dictionary
		st["races"] = int(st.get("races", 0)) + 1
		if final_pos == 1:
			st["wins"] = int(st.get("wins", 0)) + 1
		if player and "drift_points" in player:
			st["total_drift_pts"] = int(st.get("total_drift_pts", 0)) + int(player.get("drift_points"))
		gc.set("career_stats", st)
		gc.call("add_money", reward)
		var unlocked_list: Array[String] = ["first_race"]
		if final_pos == 1:
			unlocked_list.append("first_win")
		if gmode == "Persecución":
			unlocked_list.append("police_escape")
		if int(st.get("total_drift_pts", 0)) >= 5000:
			unlocked_list.append("drift_5000")
		for aid in unlocked_list:
			var a_def: Dictionary = gc.call("unlock_achievement", aid) as Dictionary
			if not a_def.is_empty() and hud and hud.has_method("show_achievement_banner"):
				hud.call("show_achievement_banner", str(a_def["title"]), int(a_def["reward"]))

	emit_signal("race_finished", final_pos, race_time, reward)
	if hud and hud.has_method("show_finish_screen"):
		var total_bal: int = int(gc.get("player_money")) if gc else reward
		hud.call("show_finish_screen", final_pos, _participants.size(), race_time, reward, total_bal, extra_note)

func _get_player_position() -> int:
	for i in range(_participants.size()):
		if bool(_participants[i]["is_player"]):
			return i + 1
	return 1

var _rank_accum: float = 0.12
var _cached_pos: int = 1
var _cached_lap: int = 1

func _process(delta: float) -> void:
	if not race_started or is_finished or not race_path or not race_path.curve:
		return
	race_time += delta
	lap_time += delta

	_rank_accum += delta
	if _rank_accum >= 0.10:
		_rank_accum = 0.0
		var curve: Curve3D = race_path.curve
		var c_len: float = maxf(curve.get_baked_length(), 1.0)
		for entry in _participants:
			var n: Node3D = entry["node"] as Node3D
			if not is_instance_valid(n):
				continue
			var off: float = curve.get_closest_offset(race_path.to_local(n.global_position))
			entry["total_progress"] = float(int(entry["current_lap"]) - 1) * c_len + off

		_participants.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["total_progress"]) > float(b["total_progress"])
		)

		_cached_pos = 1
		_cached_lap = 1
		for i in range(_participants.size()):
			if bool(_participants[i]["is_player"]):
				_cached_pos = i + 1
				_cached_lap = mini(int(_participants[i]["current_lap"]), total_laps)
				break

	if hud and hud.has_method("update_race_info"):
		hud.call("update_race_info", _cached_pos, maxi(1, _participants.size()), _cached_lap, total_laps, race_time)
