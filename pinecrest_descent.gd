extends Node3D
## Pinecrest's authored gates and separate Day / After Dark personal bests.
signal notice(message: String)
signal paid(amount: int, variant: String)
signal place_at_grid(pos: Vector3, yaw: float)
signal request_grid_support(x: float, z: float)

const DATA := "res://data/pinecrest-descent.json"
const GHOST_INTERVAL := 0.1

var save_path := "user://pinecrest_descent.cfg"
## The masterplan scene points this at its own route; the main game keeps DATA.
var data_path := DATA
var active := false
var elapsed := 0.0
var step := 0
var variant := "day"
var gate_delta := NAN
var ghost_asset := "res://assets/family-sedan.glb"
var earnings := 0
var _data: Dictionary
var _origin := Vector2.ZERO
var _height: Callable
var _unlocked: Callable
var _recording: Array = []
var _splits: Array = []
var _best: Dictionary = {}
var _finish: Dictionary = {}
var _clock := 0.0
var _vehicle := ""
var _ghost: Node3D

func configure(origin: Vector2, height: Callable, unlocked: Callable) -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not data is Dictionary or data.get("gates", []).size() != 7:
		return false
	_data = data
	_origin = origin
	_height = height
	_unlocked = unlocked
	var saved := ConfigFile.new()
	if not save_path.is_empty() and saved.load(save_path) == OK:
		earnings = int(saved.get_value("descent", "earnings", 0))
		for mode in ["day","night"]:
			var record: Variant = saved.get_value("descent", mode, null)
			if _valid_record(record):
				_best[mode] = record
	return true

func site(key: String, gate := 0) -> Dictionary:
	if _data.is_empty() or (key == "gate" and (gate < 0 or gate >= _data.gates.size())):
		return {}
	var raw: Array = _data.gates[gate] if key == "gate" else _data.get(key, [])
	if raw.size() < 2:
		return {}
	var x := float(raw[0]) - _origin.x
	var z := float(raw[1]) - _origin.y
	var y := float(_height.call(x,z)) if _height.is_valid() else NAN
	var marker := {"position":Vector3(x,y,z), "name": "Pinecrest Descent" if key != "gate" else raw[2]}
	if key == "start":
		marker["yaw"] = float(raw[2])
	return marker

func target() -> Dictionary:
	var target_site := site("gate",step) if active else site("grid")
	if not target_site.is_empty():
		target_site.merge({"variant":variant,"step":step+1 if active else 0,"total":7,
			"remaining":ceili(maxf(0,float(_data.limit)-elapsed)),"best":_best.get(variant,{}).get("time",INF),"delta":gate_delta})
	return target_site

func _near(pos: Vector3, location: Dictionary, distance: float) -> bool:
	var p: Vector3 = location.position
	return Vector2(pos.x,pos.z).distance_squared_to(Vector2(p.x,p.z)) <= distance * distance

func _car(vehicle: Dictionary) -> bool:
	return not String(vehicle.get("id","")).is_empty() and String(vehicle.get("kind","land")) in ["land","car"] and bool(vehicle.get("car",true))

func _healthy(vehicle: Dictionary) -> bool:
	return not bool(vehicle.get("flooded",false)) and float(vehicle.get("health",1.0)) > 0.0

func action(pos: Vector3, vehicle: Dictionary = {}, shift: bool = false, wanted: int = 0) -> String:
	if _data.is_empty() or active:
		return ""
	if not _finish.is_empty() and _clock < float(_finish.until) and _finish.id == vehicle.get("id","") and _healthy(vehicle) and _near(pos,site("gate",6),float(_data.radii.replay)):
		if wanted > 0:
			return _notify("Lose your wanted level before restarting")
		if not _place():
			return _notify("Start area not loaded yet")
		var saved_mode := String(_finish.mode)
		return _start(vehicle,saved_mode)
	if not _near(pos,site("grid"),float(_data.radii.grid)):
		return ""
	if not _unlocked.is_valid() or not bool(_unlocked.call()):
		return _notify("Complete North Coast Run to unlock Pinecrest Descent")
	if not _car(vehicle):
		return _notify("Enter a car to start Pinecrest Descent")
	if wanted > 0 or not _healthy(vehicle):
		return _notify("Start with a working car and no wanted level")
	if absf(float(vehicle.get("speed",INF))) > 1.5:
		return _notify("Stop at the Pinecrest start board")
	return _start(vehicle,"night" if shift else "day")

func _start(vehicle: Dictionary, mode: String) -> String:
	_finish.clear()
	_vehicle = String(vehicle.id)
	variant = mode
	active = true
	elapsed = 0.0
	step = 0
	gate_delta = NAN
	_recording = []
	_splits = []
	var name_for_run: String = _data.nightName if mode == "night" else _data.name
	if _best.has(mode):
		return _notify(name_for_run + " · Follow your mint-colored best-run ghost")
	return _notify(name_for_run + (" · Wet road. Headlights on." if mode == "night" else " · Follow the gates to set your first ghost"))

func restart(_pos: Vector3, vehicle: Dictionary) -> bool:
	if not active or vehicle.get("id","") != _vehicle or not _healthy(vehicle):
		return false
	if not _place():
		return false
	_start(vehicle,variant)
	return true

func _place() -> bool:
	var grid := site("start")
	if grid.is_empty():
		return false
	var p: Vector3 = grid.position
	# Allow a distant replay to request terrain priming; never teleport an actor to NAN.
	if not is_finite(p.y):
		request_grid_support.emit(p.x,p.z)
		p = site("start").position
		if not is_finite(p.y):
			return false
	place_at_grid.emit(p,float(grid.yaw))
	return true

func cancel() -> void:
	active = false
	_recording = []
	_splits = []
	if is_instance_valid(_ghost): _ghost.hide()

func tick(dt: float, pos: Vector3, vehicle: Dictionary = {}) -> void:
	_clock += maxf(0.0, dt)
	if not active:
		return
	elapsed += maxf(0.0,dt)
	if elapsed >= float(_data.limit):
		cancel()
		_notify("Time expired")
		return
	if vehicle.get("id","") != _vehicle:
		cancel()
		_notify("Descent cancelled · Stay in your starting car")
		return
	if not _healthy(vehicle):
		cancel()
		_notify("Descent cancelled · Car wrecked")
		return
	_capture(pos,float(vehicle.get("yaw",0.0)))
	_update_ghost(pos)
	if not _near(pos,site("gate",step),float(_data.radii.gate)):
		return
	_splits.append(snappedf(elapsed,.001))
	var old_splits: Array = _best.get(variant,{}).get("splits",[])
	if step < old_splits.size(): gate_delta = elapsed - float(old_splits[step])
	step += 1
	if step < _data.gates.size():
		_notify("Gate %d / %d%s" % [step,_data.gates.size(),_pace()])
		return
	var prior := float(_best.get(variant,{}).get("time",INF))
	var award := 0
	if elapsed < prior:
		_capture(pos,float(vehicle.get("yaw",0.0)),true)
		var record := {"version":int(_data.ghostVersion),"time":elapsed,"frames":_recording,"splits":_splits}
		if _valid_record(record):
			_best[variant] = record
			award = int(_data.payouts[variant])
			earnings += award
			persist()
			paid.emit(award,variant)
	_finish = {"mode":variant,"id":_vehicle,"until":_clock + float(_data.replayWindow)}
	var name_for_run: String = _data.nightName if variant == "night" else _data.name
	_notify(name_for_run + " · %.2fs%s" % [elapsed," · New best +$%d" % award if award > 0 else _pace()])
	cancel()

func _pace() -> String:
	return " · %.2fs %s" % [absf(gate_delta),"ahead" if gate_delta <= 0.0 else "behind"] if is_finite(gate_delta) else ""

func _capture(pos: Vector3, yaw: float, force := false) -> void:
	if not pos.is_finite() or not is_finite(yaw):
		return
	var t := 0.0 if _recording.is_empty() else snappedf(elapsed,.001)
	if not _recording.is_empty():
		var diff := t - float(_recording[-1][0])
		if diff <= 0.0 or (not force and diff < GHOST_INTERVAL - .0001):
			return
	_recording.append([t,snappedf(pos.x,.01),snappedf(pos.y,.01),snappedf(pos.z,.01),snappedf(wrapf(yaw,-PI,PI),.001)])

func _valid_record(record: Variant) -> bool:
	if not record is Dictionary or int(record.get("version",0)) != int(_data.ghostVersion) or not record.get("frames") is Array or not record.get("splits") is Array:
		return false
	var rows: Array = record.frames
	if rows.size() < 2 or rows.size() > 850 or record.splits.size() != _data.gates.size():
		return false
	var last := -1.0
	for row in rows:
		if not row is Array or row.size() != 5:
			return false
		for value in row:
			if not (value is float or value is int) or not is_finite(float(value)):
				return false
		if float(row[0]) <= last or float(row[0]) > float(_data.limit) or absf(float(row[1])) > 5000.0 or absf(float(row[3])) > 5000.0 or absf(float(row[2])) > 300.0 or absf(float(row[4])) > PI + .002:
			return false
		last = float(row[0])
	if float(rows[0][0]) != 0.0:
		return false
	var previous := 0.0
	for value in record.splits:
		if not (value is float or value is int) or not is_finite(float(value)) or float(value) <= previous or float(value) > last + .002:
			return false
		previous = float(value)
	return is_finite(float(record.get("time",INF))) and absf(float(record.time)-last) < .002

func persist() -> void:
	if save_path.is_empty():
		return
	var saved := ConfigFile.new()
	saved.set_value("descent","earnings",earnings)
	for mode in _best.keys():
		saved.set_value("descent",mode,_best[mode])
	if saved.save(save_path) != OK:
		push_warning("Pinecrest Descent best times could not be saved")

func atmosphere() -> Dictionary:
	if not active or variant != "night":
		return {}
	var n := minf(elapsed / float(_data.weatherStep), float(_data.weather.size()-1))
	var a: Dictionary = _data.weather[floori(n)]
	var b: Dictionary = _data.weather[ceili(n)]
	var result := {}
	for key in a.keys():
		result[key] = lerpf(float(a[key]),float(b[key]),n-floorf(n))
	return result

func ghost_pose(time: float) -> Dictionary:
	var frames: Array = _best.get(variant,{}).get("frames",[])
	if frames.size() < 2 or time < 0.0 or time > float(frames[-1][0]):
		return {}
	var a := 0
	var b := frames.size()-1
	while b-a > 1:
		var mid := (a+b)>>1
		if float(frames[mid][0]) <= time: a = mid
		else: b = mid
	var p: Array = frames[a]
	var q: Array = frames[b]
	var u := inverse_lerp(float(p[0]),float(q[0]),time)
	return {"position":Vector3(p[1],p[2],p[3]).lerp(Vector3(q[1],q[2],q[3]),u),"yaw":lerp_angle(float(p[4]),float(q[4]),u)}

func _update_ghost(focus: Vector3) -> void:
	if ghost_asset.is_empty():
		return
	var pose := ghost_pose(elapsed)
	if pose.is_empty() or focus.distance_squared_to(pose.position) > 155.0*155.0:
		if is_instance_valid(_ghost): _ghost.hide()
		return
	if not is_instance_valid(_ghost):
		var scene := load(ghost_asset) as PackedScene
		if scene == null:
			ghost_asset = ""
			return
		_ghost = scene.instantiate() as Node3D
		if _ghost == null:
			ghost_asset = ""
			return
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(.45,1.0,.84,.30)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for n in _ghost.find_children("*","MeshInstance3D",true,false):
			n.material_override = material
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for body in _ghost.find_children("*","CollisionObject3D",true,false):
			body.collision_layer = 0
			body.collision_mask = 0
		add_child(_ghost)
	_ghost.global_position = pose.position + Vector3.UP*.03
	_ghost.rotation.y = pose.yaw
	_ghost.show()

func _notify(message: String) -> String:
	notice.emit(message)
	return message
