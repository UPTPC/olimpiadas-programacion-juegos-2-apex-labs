extends Node
class_name OnlineMultiplayerMgr
## Real-Time Online / LAN Multiplayer Racing Manager (Godot 4 ENet UDP):
##   - Host a server on port 7777 (up to 8 racers) or Join any LAN / Internet IP
##   - Syncs 3D position, rotation, speed, Nitro flames, pilot name & clearcoat paint at 30 Hz
##   - Spawns real 3D GLB Supercars (RealCarFactory) for every remote online racer!

const RealCarMaker = preload("res://real_car_factory.gd")
const SupercarBuilder = preload("res://supercar_mesh.gd")

signal status_changed(msg: String, is_connected: bool)
signal remote_racers_changed(count: int)
signal remote_race_start_received(track_idx: int, weather_idx: int, laps_count: int)

const DEFAULT_PORT: int = 7777

var is_online: bool = false
var is_host: bool = false
var local_driver_name: String = "PILOTO-01"
var local_paint: Color = Color(0.58, 0.62, 0.68)
var local_car_ref: Node3D = null
var remote_root: Node3D = null

var _remote_cars: Dictionary = {} # peer_id -> {node, wheels, flame, target_pos, target_basis, speed, progress, name}
var _sync_accum: float = 0.0

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func host_room(port: int = DEFAULT_PORT) -> bool:
	if OS.has_feature("web"):
		status_changed.emit("MODO NAVEGADOR WEB: JUEGA SOLO / COPA (RED ENET SOLO EN .EXE)", false)
		return false
	disconnect_online()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, 8)
	if err != OK:
		status_changed.emit("ERROR AL CREAR SALA (PUERTO %d OCUPADO)" % port, false)
		return false
	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = true
	var local_ip: String = _get_best_local_ip()
	status_changed.emit("SALA ONLINE ACTIVA  ·  IP: %s:%d (ESPERANDO PILOTOS)" % [local_ip, port], true)
	return true

func join_room(ip_addr: String, port: int = DEFAULT_PORT) -> bool:
	if OS.has_feature("web"):
		status_changed.emit("MODO NAVEGADOR WEB: JUEGA SOLO / COPA (RED ENET SOLO EN .EXE)", false)
		return false
	disconnect_online()
	var clean_ip: String = ip_addr.strip_edges()
	if clean_ip.is_empty():
		clean_ip = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(clean_ip, port)
	if err != OK:
		status_changed.emit("NO SE PUDO CONECTAR A %s:%d" % [clean_ip, port], false)
		return false
	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = false
	status_changed.emit("CONECTANDO A %s:%d..." % [clean_ip, port], false)
	return true

func disconnect_online() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_online = false
	is_host = false
	for pid in _remote_cars.keys():
		var nd: Node3D = _remote_cars[pid]["node"] as Node3D
		if nd and is_instance_valid(nd):
			nd.queue_free()
	_remote_cars.clear()
	remote_racers_changed.emit(0)

func get_remote_car_nodes() -> Array:
	var out: Array = []
	for pid in _remote_cars.keys():
		var nd: Node3D = _remote_cars[pid]["node"] as Node3D
		if nd and is_instance_valid(nd):
			out.append(nd)
	return out

func get_remote_progress_list() -> Array[float]:
	var out: Array[float] = []
	for pid in _remote_cars.keys():
		out.append(float(_remote_cars[pid]["progress"]))
	return out

func _process(delta: float) -> void:
	if not is_online or not multiplayer.has_multiplayer_peer():
		return

	# Send local car state at 30 Hz unreliable (ultra-low latency UDP!)
	if local_car_ref and is_instance_valid(local_car_ref) and not _remote_cars.is_empty():
		_sync_accum += delta
		if _sync_accum >= 0.033:
			_sync_accum = 0.0
			var spd: float = float(local_car_ref.current_speed) if "current_speed" in local_car_ref else 0.0
			var n2o: bool = bool(local_car_ref.is_nitro_active) if "is_nitro_active" in local_car_ref else false
			var prog: float = float(local_car_ref.total_progress) if "total_progress" in local_car_ref else 0.0
			_rpc_sync_car.rpc(local_car_ref.global_position, local_car_ref.global_transform.basis, spd, n2o, prog)

	# Smoothly interpolate all remote online racers
	for pid in _remote_cars.keys():
		var d: Dictionary = _remote_cars[pid]
		var nd: Node3D = d["node"] as Node3D
		if not nd or not is_instance_valid(nd):
			continue
		nd.global_position = nd.global_position.lerp(d["target_pos"] as Vector3, clampf(delta * 16.0, 0.0, 1.0))
		nd.global_transform.basis = nd.global_transform.basis.slerp(d["target_basis"] as Basis, clampf(delta * 16.0, 0.0, 1.0))
		var r_spd: float = float(d["speed"])
		for w in d["wheels"]:
			if is_instance_valid(w):
				(w as Node3D).rotation.x -= r_spd * delta * 2.5

func broadcast_race_start(track_idx: int, weather_idx: int, laps_count: int) -> void:
	if is_online and is_host and multiplayer.has_multiplayer_peer():
		_rpc_start_race.rpc(track_idx, weather_idx, laps_count)

@rpc("authority", "call_remote", "reliable")
func _rpc_start_race(track_idx: int, weather_idx: int, laps_count: int) -> void:
	remote_race_start_received.emit(track_idx, weather_idx, laps_count)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_register_pilot(p_name: String, paint_col: Color) -> void:
	var pid: int = multiplayer.get_remote_sender_id()
	_spawn_remote_car(pid, p_name, paint_col)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_sync_car(pos: Vector3, bas: Basis, spd: float, nitro_on: bool, prog: float) -> void:
	var pid: int = multiplayer.get_remote_sender_id()
	if not _remote_cars.has(pid):
		_spawn_remote_car(pid, "ONLINE-%d" % (pid % 100), Color(0.18, 0.78, 1.0))
	var d: Dictionary = _remote_cars[pid]
	d["target_pos"] = pos
	d["target_basis"] = bas
	d["speed"] = spd
	d["progress"] = prog
	var fl: Node3D = d["flame"] as Node3D
	if fl and is_instance_valid(fl):
		fl.visible = nitro_on

func _spawn_remote_car(pid: int, p_name: String, paint_col: Color) -> void:
	if _remote_cars.has(pid):
		return
	var host_parent: Node3D = remote_root if (remote_root and is_instance_valid(remote_root)) else (get_parent() as Node3D)
	if not host_parent:
		return
	var car_n := Node3D.new()
	car_n.name = "OnlineRacer_%d" % pid
	host_parent.add_child(car_n)

	var parts: Dictionary = RealCarMaker.build_real_supercar(car_n, paint_col)
	if parts.is_empty():
		parts = SupercarBuilder.build_supercar(car_n, paint_col, false, 0, false)

	var lbl := Label3D.new()
	lbl.text = "ONLINE · %s" % p_name
	lbl.position = Vector3(0.0, 2.0, 0.0)
	lbl.font_size = 38
	lbl.modulate = Color(0.28, 0.96, 1.0)
	lbl.outline_size = 8
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	car_n.add_child(lbl)

	# Remote Nitro flame visual
	var fl := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 0.02; fc.bottom_radius = 0.16; fc.height = 1.5; fc.radial_segments = 8
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(0.24, 0.92, 1.0)
	fc.material = fmat
	fl.mesh = fc
	fl.rotation_degrees = Vector3(90, 0, 0)
	fl.position = Vector3(0.0, 0.34, 3.05)
	fl.visible = false
	car_n.add_child(fl)

	_remote_cars[pid] = {
		"node": car_n,
		"wheels": parts.get("wheels", []),
		"flame": fl,
		"target_pos": car_n.global_position,
		"target_basis": car_n.global_transform.basis,
		"speed": 0.0,
		"progress": 0.0,
		"name": p_name,
	}
	remote_racers_changed.emit(_remote_cars.size())

func _on_peer_connected(pid: int) -> void:
	_rpc_register_pilot.rpc_id(pid, local_driver_name, local_paint)
	status_changed.emit("ONLINE CONECTADO  ·  %d PILOTOS EN SALA" % (_remote_cars.size() + 2), true)

func _on_peer_disconnected(pid: int) -> void:
	if _remote_cars.has(pid):
		var nd: Node3D = _remote_cars[pid]["node"] as Node3D
		if nd and is_instance_valid(nd):
			nd.queue_free()
		_remote_cars.erase(pid)
	remote_racers_changed.emit(_remote_cars.size())

func _on_connected_to_server() -> void:
	_rpc_register_pilot.rpc(local_driver_name, local_paint)
	status_changed.emit("CONECTADO A SALA ONLINE  ·  LISTO PARA CORRER", true)

func _on_connection_failed() -> void:
	disconnect_online()
	status_changed.emit("ERROR DE CONEXIÓN  ·  VERIFICA LA IP Y PUERTO 7777", false)

func _on_server_disconnected() -> void:
	disconnect_online()
	status_changed.emit("SERVIDOR DESCONECTADO", false)

func _get_best_local_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "127.0.0.1"
