extends Node3D
## Host supplies the active user's vehicle identity and actual physics state.
## Never unlocks or awards a delivery until the marked carrier reaches Beacon.
signal notice(message: String)
signal paid(award: int, first_unlock: bool)
signal reset_ride(id: String)

const DATA := "res://data/north-coast-run.json"
const LIMIT := 390.0
const HANDOFF_RETRY := 115.0

var save_path := "user://north_coast_run.cfg"
var garage_unlocked := false
var best_time := INF
var earned := 0
var stage := ""
var branch := ""
var stranded := false
var _data: Dictionary
var _origin := Vector2.ZERO
var _height: Callable
var _carriers: Array = []
var _timer := 0.0
var _limit := LIMIT
var _sea_guide:=0
const SEA_GUIDES:=["boat_round_west","boat_round_north"]

func configure(origin: Vector2, height: Callable, carriers: Array = []) -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not parsed is Dictionary or not parsed.has("rides") or not parsed.has("sites"):
		return false
	_origin = origin
	_height = height
	_data = parsed
	_carriers = carriers.duplicate()
	var saved := ConfigFile.new()
	if not save_path.is_empty() and saved.load(save_path) == OK:
		garage_unlocked = bool(saved.get_value("north_coast", "garage", false))
		best_time = float(saved.get_value("north_coast", "best", INF))
		earned = int(saved.get_value("north_coast", "earnings", 0))
	return true

func ride(kind: String) -> Dictionary:
	var data: Dictionary = _data.get("rides", {}).get(kind, {})
	if data.is_empty():
		return {}
	var out := data.duplicate()
	var p: Array = data.point
	var local := Vector3(float(p[0]) - _origin.x, float(p[2]), float(p[1]) - _origin.y)
	if kind != "boat" and _height.is_valid():
		local.y = float(_height.call(local.x, local.z))
	out["local"] = local
	return out

func vehicle_id(kind: String) -> String:
	return String(_data.get("rides", {}).get(kind, {}).get("id", ""))

func site(key: String) -> Dictionary:
	var raw: Array = _data.get("sites", {}).get(key, [])
	if raw.is_empty():
		return {}
	var p := Vector3(float(raw[0]) - _origin.x, NAN, float(raw[1]) - _origin.y)
	if raw.size() > 3:
		p.y = float(raw[3])
	elif key in ["boat_board", "boat_cross", "boat_arrive", "boat_round_west", "boat_round_north"]:
		p.y = float(_data.rides.boat.point[2])
	elif _height.is_valid():
		p.y = float(_height.call(p.x, p.z))
	return {"position": p, "name": raw[2]}

func target() -> Dictionary:
	var key := stage if not stage.is_empty() else "start"
	if key in ["board", "cross", "arrive"]:
		key = branch + "_" + key
	var out := site(key)
	if not out.is_empty():
		out.merge({"stage": stage, "branch": branch, "stranded": stranded,
			"remaining": ceili(maxf(0.0, _limit - _timer)),
			"step": int(_data.order.get(stage, 0)), "total": 9})
	return out

func guidance()->Dictionary:
	# These are navigation aids, not new scoring gates. Experienced captains
	# can still reach the canonical offshore checkpoint by another wet route.
	if stage=="cross" and branch=="boat" and _sea_guide<SEA_GUIDES.size():
		return site(SEA_GUIDES[_sea_guide])
	return target()

func _near(pos: Vector3, dest: Dictionary, radius: float) -> bool:
	if dest.is_empty():
		return false
	var p: Vector3 = dest.position
	return Vector2(pos.x, pos.z).distance_squared_to(Vector2(p.x, p.z)) <= radius * radius

func action(pos: Vector3, _current_vehicle: String = "", shift: bool = false) -> String:
	if _data.is_empty() or stranded:
		return ""
	if stage == "":
		if not _near(pos, site("start"), 17.0):
			return ""
		_timer = 0.0
		_limit = LIMIT
		branch = ""
		stage = "pickup"
		reset_ride.emit(vehicle_id("land"))
		return _notify("North Coast Run · Board the quarry pickup")
	if stage != "choose":
		return ""
	if not _near(pos, site("choose"), 34.0):
		return _notify("Return to the marked transfer bay to choose your route")
	var requested := "boat" if shift else "helicopter"
	if not _carriers.has(requested) or vehicle_id(requested).is_empty() or site(requested + "_board").is_empty():
		var alternative := "Shift + J selects the boat." if requested == "helicopter" and _carriers.has("boat") else "No alternate transport is available yet."
		return _notify(("Air" if requested == "helicopter" else "Boat") + " service is unavailable. " + alternative)
	branch = requested
	_sea_guide=0
	stage = "board"
	reset_ride.emit(vehicle_id(branch))
	return _notify(String(target().name))

func tick(dt: float, pos: Vector3, vehicle: Dictionary = {}, on_dry_foot: bool = false) -> void:
	if stage.is_empty() or stranded:
		return
	_timer += maxf(0.0, dt)
	if _timer >= _limit:
		_fail("Time expired")
		return
	var v_id := String(vehicle.get("id", ""))
	var truck := v_id == vehicle_id("land")
	var carrier := not branch.is_empty() and v_id == vehicle_id(branch)
	if (truck or carrier) and (bool(vehicle.get("flooded", false)) or float(vehicle.get("health", 1.0)) <= 0.0):
		_fail("Cargo vehicle lost")
		return
	var speed := absf(float(vehicle.get("speed", INF)))
	var dest := target()
	var next := ""
	match stage:
		"pickup":
			if truck and speed < 3.5 and _near(pos, dest, 14.0): next = "quarry"
		"quarry":
			if truck and _near(pos, dest, 21.0): next = "pine"
		"pine":
			if truck and _near(pos, dest, 21.0): next = "transfer"
		"transfer":
			if truck and speed < 4.0 and _near(pos, dest, 21.0): next = "choose"
		"board":
			if carrier and _near(pos, dest, 28.0): next = "cross"
		"cross":
			if not carrier or String(vehicle.get("kind", "")) != branch:
				return
			if branch == "boat":
				if _sea_guide<SEA_GUIDES.size() and _near(pos,site(SEA_GUIDES[_sea_guide]),22.0):
					_sea_guide+=1
				if _near(pos, dest, 29.0):next="arrive"
			if branch == "helicopter" and not bool(vehicle.get("grounded", true)) and _near(pos, dest, 38.0) and absf(pos.y - dest.position.y) < 18.0: next = "arrive"
		"arrive":
			if not carrier or String(vehicle.get("kind", "")) != branch or speed >= 4.0:
				return
			if branch == "boat" and _near(pos, dest, 13.5): next = "deliver"
			if branch == "helicopter" and bool(vehicle.get("grounded", false)) and _near(pos, dest, 10.0): next = "deliver"
		"deliver":
			if v_id.is_empty() and on_dry_foot and _near(pos, dest, 9.0):
				_finish()
	if not next.is_empty():
		stage = next
		var message := String(target().name)
		if next == "quarry": message = "Cargo loaded · Follow Quarry Road"
		if next == "choose": message = "Cargo at transfer · J for helicopter, Shift + J for boat"
		_notify(message)

func retry() -> String:
	if branch.is_empty() or not stage in ["board", "cross", "arrive", "deliver"]:
		return ""
	stranded = false
	_sea_guide=0
	stage = "board"
	_limit = maxf(_limit, _timer + HANDOFF_RETRY)
	reset_ride.emit(vehicle_id(branch))
	return _notify("Transport reset · " + String(target().name))

func cancel() -> void:
	if not stage.is_empty():
		var active := branch
		stage = ""
		branch = ""
		stranded = false
		reset_ride.emit(vehicle_id("land"))
		if not active.is_empty():
			reset_ride.emit(vehicle_id(active))

func _fail(reason: String) -> void:
	if stage in ["board", "cross", "arrive", "deliver"]:
		stranded = true
		_notify(reason + " · R retries the handoff")
	else:
		cancel()
		_notify("North Coast Run failed · " + reason)

func _finish() -> void:
	var first := not garage_unlocked
	var award := int(_data.awards[branch])
	garage_unlocked = true
	best_time = minf(best_time, snappedf(_timer, .01))
	earned += award
	if not save_path.is_empty():
		var saved := ConfigFile.new()
		saved.set_value("north_coast", "garage", garage_unlocked)
		saved.set_value("north_coast", "best", best_time)
		saved.set_value("north_coast", "earnings", earned)
		if saved.save(save_path) != OK:
			push_warning("North Coast Run progress could not be saved")
	cancel()
	paid.emit(award, first)
	_notify("North Coast Run complete · +$%d%s" % [award, " · Pinecrest Garage unlocked" if first else ""])

func _notify(message: String) -> String:
	notice.emit(message)
	return message
