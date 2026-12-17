extends SceneTree

## Exercises every ambient road class through the real traffic route and boarding
## path: pick a dry route point, spawn its active body, board it, drive, steer,
## brake, exit, and finally reset back to the family sedan.

var game: Node3D


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> bool:
	if not ok:
		push_error("AMBIENT HIJACK: " + reason)
		quit(2)
	return ok


func wait_ticks(count: int) -> void:
	for i in count:
		await physics_frame


func run() -> void:
	game = load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled = false
	game.traffic.enabled = true
	while game.warming:
		await process_frame
	await wait_ticks(10)

	game.traffic.max_active = 12
	# Keep the test's active actor stable instead of letting ambient refresh
	# wake or release other cars while player placement is being probed.
	game.traffic.since_refresh = -1000000.0
	for driver in game.traffic.active.duplicate():
		game.traffic.release(driver)
	game.traffic.since_refresh = -1000000.0

	var classes: Array[String] = []
	for driver in game.traffic.drivers:
		if driver.asset not in classes:
			classes.append(driver.asset)
	if not check(classes.size() >= 7, "expected every ambient land class, found " + str(classes)):
		return

	var family_sedan: CharacterBody3D = game.family_sedan
	for asset in classes:
		if game.entered:
			game.toggle_seat()
			await wait_ticks(4)

		var driver: Variant = null
		for candidate in game.traffic.drivers:
			if candidate.hijacked or candidate.asset != asset:
				continue
			for advance in [0.0, 3.0, 6.0, 10.0, 16.0, 24.0, 34.0, 46.0, 62.0]:
				var route: Vector4 = game.traffic.point_and_direction(candidate, candidate.progress + advance)
				var point := Vector2(route.x, route.y)
				game.stream.prime(Vector3(point.x, 0, point.y), 1)
				var candidate_y: float = game.traffic.dry_height(point)
				if not is_finite(candidate_y) or game.water_at(point):
					continue
				candidate.progress = fposmod(candidate.progress + advance, candidate.total)
				game.traffic.update_point(candidate)
				var settled_y: float = game.traffic.dry_height(candidate.current)
				if is_finite(settled_y):
					driver = candidate
					break
			if driver != null:
				break
		if not check(driver != null, "no dry route point for " + asset):
			return

		var where: Vector2 = driver.current
		var ground_y: float = game.traffic.dry_height(where)
		game.stream.prime(Vector3(where.x, 0, where.y), 1)
		game.player.position = Vector3(where.x, ground_y + .3, where.y)
		game.player.velocity = Vector3.ZERO
		await wait_ticks(2)

		driver.speed = 0.0
		driver.dwell_left = 100000.0
		driver.settled = false
		driver.body = game.traffic.instance_body(driver)
		if not check(driver.body != null, "could not instance " + asset):
			return
		driver.body.collision_layer = 1
		driver.body.collision_mask = 0
		driver.body.show()
		game.traffic.active.append(driver)
		game.traffic.since_refresh = -1000000.0
		await wait_ticks(2)

		var body: AnimatableBody3D = driver.body
		if not check(is_instance_valid(body), "traffic released test body " + asset):
			return

		var placed := false
		var side_axis: Vector3 = body.global_basis.x.normalized()
		var forward_axis: Vector3 = body.global_basis.z.normalized()
		for side in [1.0, -1.0]:
			for clearance in [1.05, 1.35, 1.75]:
				for fore in [0.0, 1.3, -1.3, 2.3, -2.3, 3.1, -3.1]:
					var spot: Vector3 = body.global_position + side_axis * float(side) * (float(driver.dims.x) * .5 + float(clearance)) + forward_axis * float(fore)
					var floor_y: float = game.floor_ray(Vector2(spot.x, spot.z))
					if not is_finite(floor_y) or floor_y < float(game.map.sea) + .2 or game.water_at(Vector2(spot.x, spot.z)):
						continue
					game.player.position = Vector3(spot.x, floor_y + .08, spot.z)
					game.player.velocity = Vector3.ZERO
					await wait_ticks(3)
					if game.player.is_on_floor() and game.can_enter_land_car(body):
						game.toggle_seat()
						await wait_ticks(2)
						if game.entered:
							placed = true
							break
				if placed:
					break
			if placed:
				break
		if not check(placed, "could not board ambient " + asset + " at " + str(where)):
			return
		if not check(game.sedan != family_sedan and driver.hijacked and driver.body == null and not game.traffic.active.has(driver), "hijack cleanup " + asset):
			return
		if not check(game.player.collision_layer == 0 and not game.player.visible, "player hidden " + asset):
			return
		var state: Dictionary = game.vehicle_state()
		if not check(String(state.get("id", "")) == driver.id and state.get("kind", "") == "land", "vehicle_state id " + asset + " got " + str(state)):
			return

		var start: Vector3 = game.sedan.position
		Input.action_press("ahead")
		await wait_ticks(55)
		var moved: float = Vector2(game.sedan.position.x - start.x, game.sedan.position.z - start.z).length()
		if not check(moved > 1.0 and game.speed > 1.5, "drive " + asset + " moved " + str(moved) + " speed " + str(game.speed)):
			return

		var yaw_start: float = game.sedan.rotation.y
		Input.action_press("left")
		await wait_ticks(30)
		Input.action_release("left")
		var yaw_delta := absf(wrapf(game.sedan.rotation.y - yaw_start, -PI, PI))
		if not check(yaw_delta > .03, "steer " + asset + " yaw " + str(yaw_delta)):
			return

		Input.action_release("ahead")
		Input.action_press("brake")
		var stopped := false
		for i in 300:
			await physics_frame
			if absf(game.speed) < .25:
				stopped = true
				break
		Input.action_release("brake")
		if not check(stopped, "brake " + asset + " speed " + str(game.speed)):
			return

		var exited := false
		for attempt in 30:
			if attempt > 0:
				await wait_ticks(4)
			game.toggle_seat()
			await wait_ticks(3)
			if not game.entered:
				exited = true
				break
		if not check(exited, "exit " + asset + " at " + str(game.sedan.position)):
			return
		if not check(game.player.visible and game.player.collision_layer == 1 and game.player.collision_mask == 1, "player restored " + asset):
			return
		await wait_ticks(12)
		if not check(game.player.is_on_floor() or game.player.position.y >= float(game.map.sea) + .18, "player ground " + asset + " pos " + str(game.player.position)):
			return
		if not check(game.vehicle_state().is_empty(), "state cleared " + asset):
			return
		print("AMBIENT PASS ", asset.get_file(), " id=", driver.id, " moved=", snappedf(moved, .1), " yaw=", snappedf(yaw_delta, .02))

	game.reset_run()
	await wait_ticks(5)
	if not check(not game.entered and game.sedan == family_sedan and game.player.visible and game.speed == 0.0, "reset_run restored family sedan"):
		return
	print("AMBIENT HIJACK LIVE PASS: ", classes.size(), " classes boarded, driven, steered, braked and exited; reset restored family sedan")
	game.queue_free()
	await process_frame
	quit(0)
