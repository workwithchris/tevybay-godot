extends SceneTree
## Headless native dock fixtures. Drive and return using the production
## controller on the actual streamed map, without requiring a GPU window.
const Pilot := preload("res://fleet_water.gd")
const DT := 1.0 / 60.0
var game: Node3D
var pilot: Node3D
var failed := false

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, what: String) -> bool:
	if not ok:
		push_error("WATER PILOT: " + what)
		failed = true
	return ok

func settle() -> void:
	for i in range(3): await physics_frame

func run() -> void:
	if not ("--qa-graphics" in OS.get_cmdline_user_args()):
		push_error("Use --qa-first-job --qa-north --qa-graphics; never use player saves for this QA.")
		quit(3)
		return
	game = load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	pilot = Pilot.new()
	game.add_child(pilot)
	pilot.setup(game)
	if not verify(game.marine == game.harbour_boat and pilot.rides.is_empty(), "legacy boat not changed at boot"):
		quit(2)
		return
	for id: String in Pilot.CANDIDATES:
		if not await exercise(id): break
	if not failed: print("WATER PILOT PASS: both native berths, boarding, ship-to-shore round trips, powered reverse and stopped dry exits")
	quit(2 if failed else 0)

func exercise(id: String) -> bool:
	if not verify(pilot.sites.has(id), "missing surveyed dock: " + id): return false
	var spec: Dictionary = pilot.sites[id]
	game.marine = game.harbour_boat
	game.stream.prime(spec.board, 1)
	game.player.global_position = spec.board
	game.player.velocity = Vector3.ZERO
	await settle()
	var end := Time.get_ticks_msec() + 5000
	while not pilot.rides.has(id) and Time.get_ticks_msec() < end:
		pilot.tick(spec.board)
		await physics_frame
	if not verify(pilot.rides.has(id), "GLB failed to mount or berth lacks depth: " + id): return false
	await settle()
	var craft: Node3D = pilot.rides[id]
	if not verify(craft.boat.global_position.distance_to(spec.home) < 0.01 and craft._hull_in_water(spec.home, spec.yaw), "hull misses surveyed berth: " + id): return false
	# Shape must have room in the actual scene, including shore and dock.
	if not verify(not craft.boat.test_move(craft.boat.global_transform, Vector3.ZERO, null, 0.001, true), "berth collision: " + id): return false
	if not verify(not pilot.boarding_name(game.player).is_empty(), "no clear boarding path from deck: " + id): return false
	var layer: int = game.player.collision_layer
	var mask: int = game.player.collision_mask
	game.harbour_boat.swimming = true
	var switched: bool = pilot.try_board(game.player)
	game.harbour_boat.swimming = false
	if not verify(not switched, "overrode legacy swimming: " + id): return false
	if not verify(pilot.try_board(game.player) and pilot.active_id() == id, "failed board or wrong active ID: " + id): return false
	if not verify(game.player.collision_layer == 0 and game.player.collision_mask == 0 and not game.player.visible, "avatar not safely stowed: " + id): return false

	var axis: Vector3 = craft.boat.global_basis.z
	for i in range(180):
		craft.step_boat(game.player, DT, 1.0, 0.0, false)
		await physics_frame
		if (craft.boat.global_position - spec.home).dot(axis) > 9.0: break
	var distance: float = (craft.boat.global_position - spec.home).dot(axis)
	if not verify(distance > 8.0 and craft.boat_speed > 1.35, "could not launch into open water: " + id): return false
	craft.toggle_boat(game.player)
	if not verify(craft.aboard, "unsafe moving disembark: " + id): return false
	for i in range(60):
		craft.step_boat(game.player, DT, 0.0, 0.0, true)
		await physics_frame
	if not verify(absf(craft.boat_speed) < .1, "open-water brake ineffective: " + id): return false
	var center: Vector3 = craft.boat.global_position
	# A brief port turn and matching starboard turn check steerability,
	# then reverse to the original deck on the outbound heading.
	for input in [1.0, -1.0]:
		for i in range(20):
			craft.step_boat(game.player, DT, 0.0, input, false)
			await physics_frame
		if input > 0.0 and not verify(absf(angle_difference(craft.boat.rotation.y, spec.yaw)) > 0.10, "open water steering unresponsive: " + id):
			return false
	if not verify(craft.boat.global_position.distance_to(center) < 0.05, "rotation drifted on throttle zero: " + id): return false
	for i in range(720):
		var left: float = (craft.boat.global_position - spec.home).dot(axis)
		var input := -1.0 if left > 1.3 else -0.3
		craft.step_boat(game.player, DT, input, 0.0, false)
		await physics_frame
		if left < 0.22: break
	for i in range(40):
		craft.step_boat(game.player, DT, 0.0, 0.0, true)
		await physics_frame
	if not verify(craft.boat.global_position.distance_to(spec.home) < 0.85, "could not return to dock: " + id): return false
	craft.toggle_boat(game.player)
	await settle()
	if not verify(not craft.aboard and not craft.swimming and game.player.visible and game.player.collision_layer == layer and game.player.collision_mask == mask, "no dry exit or avatar restore: " + id): return false
	print("WATER CRAFT PASS ", id, " sailed=%.2f" % distance, " exit=", game.player.global_position)
	return true
