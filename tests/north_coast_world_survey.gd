extends SceneTree
## Verifies the source checkpoints against the baked native world, not synthetic terrain.
const Mission := preload("res://north_coast_run.gd")
const Streamer := preload("res://world_stream.gd")
const Navigation := preload("res://road_nav.gd")
var host: Node3D
var stream: Node3D
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func floor_at(x: float, z: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x,280,z),Vector3(x,-20,z))
	var hit := host.get_world_3d().direct_space_state.intersect_ray(ray)
	return NAN if hit.is_empty() else float(hit.position.y)

func _run() -> void:
	host = Node3D.new()
	root.add_child(host)
	stream = Streamer.new()
	host.add_child(stream)
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/archipelago.json"))
	var seed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sunport.json"))
	stream.configure(map)
	var m := Mission.new()
	host.add_child(m)
	m.save_path = ""
	m.configure(Vector2(seed.origin[0],seed.origin[1]),Callable(self,"floor_at"))
	var site_ids := ["start","pickup","quarry","pine","transfer","deliver","garage","helicopter_board","helicopter_arrive"]
	for id in site_ids:
		var spot: Vector3 = m.site(id).position
		spot.y = 0
		stream.prime(spot,0)
		for i in range(2):
			await physics_frame
		var ground := floor_at(spot.x,spot.z)
		print("%s @ %.1f,%.1f: floor %.2f" % [id,spot.x,spot.z,ground])
		if not is_finite(ground) or ground <= float(seed.sea):
			failed += 1
			printerr("No dry floor at ",id)
	var nav := Navigation.new()
	nav.setup()
	var legs := [["pickup","quarry"],["quarry","pine"],["pine","transfer"]]
	for leg in legs:
		var a: Vector3 = m.site(leg[0]).position
		var b: Vector3 = m.site(leg[1]).position
		nav.update(2.0, Vector2(a.x,a.z), Vector2(b.x,b.z))
		if nav.path.size() <= 2 or nav.path[-1].distance_to(Vector2(b.x,b.z)) > 18.0:
			failed += 1
			printerr("Road graph missing a checkpoint approach ",leg)
		else:
			print("ROAD %s → %s: %.1f m, %d nodes" % [leg[0],leg[1],nav.distance,nav.path.size()])
	if failed == 0:
		print("PASS North Coast: nine dry authored sites and all three land legs in baked native world")
	quit(failed)
