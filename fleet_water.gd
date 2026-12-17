extends Node3D
## Optional native watercraft, activated by the host QA flag only. Keep the
## original Sunport speedboat, swim and courier branch authoritative by default.

const Craft := preload("res://fleet_water_craft.gd")
const CANDIDATES := {
	"flat-bottom-boat": {
		"name": "Basantapur Flat-Bottomed Boat", "dock": "basantapur",
		"asset": "res://assets/fleet_water/flat-bottom-boat.glb", "size": Vector2(1.25, 3.573),
		"draft": 0.18, "visual_y": -0.215, "speed": 4.5, "reverse": 1.8,
		"physical_height": 0.42, "physical_center": 0.0
	},
	"personal-watercraft": {
		"name": "Personal Watercraft", "dock": "east-main",
		"asset": "res://assets/fleet_water/personal-watercraft.glb", "size": Vector2(1.279, 3.612),
		"draft": 0.24, "visual_y": -0.028, "speed": 14.0, "reverse": 3.4,
		"physical_height": 1.05, "physical_center": 0.34
	}
}
const REQUEST_DISTANCE := 105.0
const MOUNT_DISTANCE := 65.0
const RETIRE_DISTANCE := 175.0

var host: Node3D
var sites: Dictionary = {}
var rides: Dictionary = {}
var waiting: Dictionary = {}
var current_id := ""

func setup(game: Node3D) -> void:
	host = game
	for id: String in CANDIDATES:
		var spec: Dictionary = CANDIDATES[id].duplicate()
		spec.id = id
		for dock: Dictionary in host.world_data.docks:
			if dock.id != spec.dock:
				continue
			var deck := Vector2(dock.deck[0], dock.deck[1])
			var tip := Vector2(dock.end[0], dock.end[1])
			var outward := (tip - deck).normalized()
			var right := Vector2(outward.y, -outward.x)
			# Hull side stays clear of the dock, but the player can reach its
			# midpoint from the deck. Launch parallel toward open water.
			var size: Vector2 = spec.size
			var center := tip - outward * 5.0 + right * (float(dock.width) * 0.5 + size.x * 0.5 + 0.24)
			spec.home = Vector3(center.x, float(host.map.sea) + 0.08, center.y)
			spec.yaw = atan2(outward.x, outward.y)
			spec.board = Vector3(center.x - right.x * (size.x * 0.5 + 0.88), float(dock.top) + 0.05, center.y - right.y * (size.x * 0.5 + 0.88))
			sites[id] = spec
			break

func tick(focus: Vector3) -> void:
	if not is_instance_valid(host):
		return
	for id: String in sites:
		var spec: Dictionary = sites[id]
		if rides.has(id):
			var moored: Node3D = rides[id]
			if moored != host.marine and not moored.aboard and not moored.swimming and _distance(moored.boat.global_position, focus) > RETIRE_DISTANCE:
				moored.queue_free()
				rides.erase(id)
			continue
		var distance := _distance(spec.home, focus)
		if not waiting.has(id):
			if distance <= REQUEST_DISTANCE and ResourceLoader.exists(spec.asset) and ResourceLoader.load_threaded_request(spec.asset, "PackedScene") == OK:
				waiting[id] = spec.asset
			continue
		var status := ResourceLoader.load_threaded_get_status(spec.asset)
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			waiting.erase(id)
		elif status == ResourceLoader.THREAD_LOAD_LOADED:
			if distance > RETIRE_DISTANCE:
				ResourceLoader.load_threaded_get(spec.asset)
				waiting.erase(id)
			elif distance <= MOUNT_DISTANCE and (host.stream == null or host.stream.ready_at(spec.board)):
				var cached := ResourceLoader.load_threaded_get(spec.asset) as PackedScene
				waiting.erase(id)
				if cached:
					_mount(spec)
					return # one scene attachment per physics frame

func _mount(spec: Dictionary) -> void:
	var ride := Craft.new()
	ride.name = "MarinePilot_" + str(spec.id).replace("-", "_")
	add_child(ride)
	if not ride.configure_pilot(float(host.map.sea), Callable(host, "water_at"), Callable(host, "shore_height"), spec.home, float(spec.yaw), spec):
		sites.erase(spec.id)
		ride.queue_free()
		return
	ride.set_swimmer_visual(host.player.get_child(1))
	rides[spec.id] = ride

func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _available(actor: CharacterBody3D) -> Node3D:
	if not is_instance_valid(host) or host.entered or (host.ferry and host.ferry.carrying) or (host.flight and host.flight.aboard):
		return null
	if host.marine and (host.marine.aboard or host.marine.swimming):
		return null
	var best: Node3D
	var dist := INF
	for craft: Node3D in rides.values():
		var distance := actor.global_position.distance_squared_to(craft.boat.global_position)
		if distance < dist and craft.can_board(actor):
			dist = distance
			best = craft
	# Preserve the authored craft in the unlikely event both boarding radii
	# overlap, especially the mission courier.
	if best and host.marine and host.marine.can_board(actor):
		return null
	return best

func try_board(actor: CharacterBody3D) -> bool:
	var craft := _available(actor)
	if not craft or not craft.toggle_boat(actor):
		return false
	host.marine = craft
	current_id = craft.pilot_id
	return true

func boarding_name(actor: CharacterBody3D) -> String:
	var craft := _available(actor)
	return str(craft.pilot_name) if craft else ""

func active_id() -> String:
	if current_id.is_empty() or not rides.has(current_id):
		return ""
	return current_id if host.marine == rides[current_id] and host.marine.aboard else ""

func update_water_interior(surface:ShaderMaterial)->void:
	if surface==null:return
	var data:Node3D=rides.get("flat-bottom-boat")
	if not is_instance_valid(data) or not is_instance_valid(data.boat):
		surface.set_shader_parameter("skiff_interior",Vector4.ZERO)
		return
	var hull:Node3D=data.boat
	var pos:=hull.global_position
	var direction:=hull.global_basis.z.normalized()
	surface.set_shader_parameter("skiff_interior",Vector4(pos.x,pos.z,direction.x,direction.z))

func _exit_tree() -> void:
	for asset: String in waiting.values():
		var status := ResourceLoader.load_threaded_get_status(asset)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(asset)
	waiting.clear()
