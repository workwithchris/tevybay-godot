extends Node3D
## QA-only civilian fixed-wing free roam. Local coordinates are Palm's baked runway.
const ASSET: String = "res://assets/fleet_plane/light-aircraft.glb"
const HOME := Vector2(-647.8, -148.0)
const HOME_YAW := -.60
const RUNWAY_X := -660.0
const RUNWAY_Z := Vector2(-170.0, 44.0)
const SPAWN_DISTANCE := 165.0
const RETIRE_DISTANCE := 250.0
const ROTATION_SPEED := 19.0
const AIRBRAKE_SPEED := 28.0

var world: Node3D
var craft: CharacterBody3D
var model: Node3D
var propeller: Node3D
var aboard := false
var grounded := true
var speed := 0.0
var power := 0.0
var climb_speed := 0.0
var loading := false
var load_failed := false
var home_y := 0.0
var displaced := false
var touchdown_count := 0

func setup(game: Node3D) -> void:
	world = game

func refresh(focus: Vector3) -> void:
	if not is_instance_valid(world) or not world.streamed:
		return
	var distance := Vector2(focus.x, focus.z).distance_to(HOME)
	if is_instance_valid(craft):
		if not aboard and not displaced and distance > RETIRE_DISTANCE:
			craft.queue_free()
			craft = null
			model = null
			propeller = null
		return
	if not loading and not load_failed and distance <= SPAWN_DISTANCE:
		loading = ResourceLoader.load_threaded_request(ASSET, "PackedScene") == OK
		load_failed = not loading
	if not loading:
		return
	var status := ResourceLoader.load_threaded_get_status(ASSET)
	if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		loading = false
		load_failed = true
		return
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return
	if distance > RETIRE_DISTANCE:
		ResourceLoader.load_threaded_get(ASSET)
		loading = false
		return
	var floor_y := surface(HOME)
	if distance > SPAWN_DISTANCE or not is_finite(floor_y):
		return
	var scene := ResourceLoader.load_threaded_get(ASSET) as PackedScene
	loading = false
	if scene == null:
		load_failed = true
		return
	spawn_at(scene, floor_y)

func surface(at: Vector2) -> float:
	if world.water_at(at):
		return NAN
	return float(world.road_height(at.x, at.y))

func spawn_at(scene: PackedScene, floor_y: float) -> void:
	model = scene.instantiate() as Node3D
	if model == null:
		load_failed = true
		return
	var bounds := AABB()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var xf := (child as MeshInstance3D).transform
		var parent := child.get_parent()
		while parent != model and parent is Node3D:
			xf = parent.transform * xf
			parent = parent.get_parent()
		var part := xf * (child as MeshInstance3D).get_aabb()
		bounds = bounds.merge(part) if bounds.has_volume() else part
	if not bounds.has_volume():
		load_failed = true
		model.free()
		model = null
		return
	model.position.y = -bounds.position.y
	craft = CharacterBody3D.new()
	craft.name = "PalmLightAircraft"
	craft.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	craft.safe_margin = 0.015
	# Upright fuselage and wing envelope; cosmetic pitch/roll do not alter the sweep.
	add_box(Vector3(1.55, 1.68, 7.85), Vector3(0, 1.16, -.14))
	add_box(Vector3(10.9, .32, 1.55), Vector3(0, 2.37, .46))
	add_box(Vector3(3.8, .30, 1.15), Vector3(0, 1.48, -3.38))
	craft.add_child(model)
	add_child(craft)
	home_y = floor_y + .085
	craft.global_position = Vector3(HOME.x, home_y, HOME.y)
	craft.rotation.y = HOME_YAW
	for node in model.find_children("*", "Node3D", true, false):
		if str(node.name).to_lower() == "propeller":
			propeller = node as Node3D
			break

func add_box(size: Vector3, center: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = center
	craft.add_child(col)

func runway(at: Vector2, heading: float) -> bool:
	return absf(at.x - RUNWAY_X) <= 6.3 and at.y >= RUNWAY_Z.x and at.y <= RUNWAY_Z.y and absf(sin(heading)) < .28

func on_apron(at: Vector2) -> bool:
	return absf(at.x - RUNWAY_X) <= 19.0 and at.y >= RUNWAY_Z.x - 5.0 and at.y <= RUNWAY_Z.y + 10.0

func can_board(actor: CharacterBody3D) -> bool:
	if not is_instance_valid(craft) or not is_instance_valid(actor) or aboard or not grounded:
		return false
	var p := craft.to_local(actor.global_position)
	if absf(p.x) > 3.5 or absf(p.z - .30) > 2.6 or absf(p.y) > 1.35:
		return false
	var q := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP * 1.0,
		craft.to_global(Vector3(0, .95, .40)), actor.collision_mask, [actor.get_rid(), craft.get_rid()])
	return craft.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func interact(actor: CharacterBody3D) -> bool:
	if not aboard:
		if not can_board(actor):
			return false
		aboard = true
		actor.hide()
		actor.collision_mask = 0
		actor.collision_layer = 0
		actor.velocity = Vector3.ZERO
		actor.global_position = craft.global_position
		return true
	if grounded and speed < 1.0:
		try_exit(actor)
	return true

func try_exit(actor: CharacterBody3D) -> bool:
	var actor_shape := actor.get_child(0) as CollisionShape3D
	if actor_shape == null:
		return false
	var space := craft.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = actor_shape.shape
	q.collision_mask = 3
	q.exclude = [actor.get_rid(), craft.get_rid()]
	for offset in [Vector3(3.2,0,.35), Vector3(-3.2,0,.35), Vector3(3.4,0,-1.6), Vector3(-3.4,0,-1.6)]:
		var p := craft.to_global(offset)
		var y := surface(Vector2(p.x, p.z))
		if not is_finite(y) or absf(y - craft.global_position.y) > .8:
			continue
		q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y + .94, p.z))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		var ray := PhysicsRayQueryParameters3D.create(craft.global_position + Vector3.UP, Vector3(p.x, y + .94, p.z), 1, q.exclude)
		if not space.intersect_ray(ray).is_empty():
			continue
		restore_actor(actor, Vector3(p.x, y + .05, p.z))
		return true
	return false

func restore_actor(actor: CharacterBody3D, at: Vector3) -> void:
	aboard = false
	power = 0.0
	speed = 0.0
	climb_speed = 0.0
	actor.global_position = at
	actor.global_rotation.y = craft.global_rotation.y
	actor.velocity = Vector3.ZERO
	actor.collision_layer = 1
	actor.collision_mask = 1
	actor.show()

func reset(actor: CharacterBody3D) -> void:
	if not aboard or not is_instance_valid(craft):
		return
	craft.global_position = Vector3(HOME.x, home_y, HOME.y)
	craft.rotation = Vector3(0.0, HOME_YAW, 0.0)
	model.rotation = Vector3.ZERO
	grounded = true
	displaced = false
	restore_actor(actor, craft.global_position + Vector3(3.25,.05,0))

func tick(actor: CharacterBody3D, dt: float, throttle: float, steer: float, lift: float, brake: bool) -> void:
	if not aboard or not is_instance_valid(craft):
		return
	dt = clampf(dt, 0.0, .05)
	var before := craft.global_position
	var at := Vector2(before.x,before.z)
	power = clampf(power + throttle * dt * .62, 0.0, 1.0)
	if grounded and brake:
		power = 0.0
		speed = move_toward(speed, 0.0, dt * 13.5)
	elif grounded:
		var limit := 28.0 if runway(at, craft.rotation.y) else 8.0
		speed = move_toward(speed, power * limit, dt * 5.8)
	else:
		speed = move_toward(speed, lerpf(11.0, 37.0, power), dt * 6.3)
	var turn_rate := (.88 * clampf(speed / 3.0, .28, 1.0)) if grounded else .75
	var previous_rotation := craft.rotation.y
	craft.rotate_y(-steer * dt * turn_rate)
	if absf(steer) > .01 and craft.test_move(craft.global_transform, Vector3.DOWN * .005):
		craft.rotation.y = previous_rotation
	var forward := craft.global_basis.z
	var delta := forward * speed * dt
	var next := at + Vector2(delta.x,delta.z)
	var next_y := surface(next)
	if grounded:
		if speed >= ROTATION_SPEED and lift > .35 and runway(at, craft.rotation.y) and is_finite(next_y):
			grounded = false
			displaced = true
			climb_speed = 1.0
		elif not on_apron(next) or not is_finite(next_y) or absf(next_y - before.y) > .85:
			speed = 0.0
			delta = Vector3.ZERO
		else:
			delta.y = next_y + .085 - before.y
	if not grounded:
		var slow_sink := clampf((16.0 - speed) * .52, 0.0, 2.9)
		climb_speed = move_toward(climb_speed, lift * (5.8 if lift > 0.0 else 4.5) - slow_sink, dt * 5.5)
		delta.y = climb_speed * dt
		if before.y > 171.0 and delta.y > 0.0:
			delta.y = 0.0
		var landing := runway(next, craft.rotation.y) and is_finite(next_y) and speed <= AIRBRAKE_SPEED and climb_speed <= .0
		var base := next_y if is_finite(next_y) else float(world.map.sea)
		var minimum := base + (.085 if landing else 2.5)
		if before.y + delta.y < minimum:
			# Avoid synthetic ground penetration; only the audited runway accepts wheels.
			delta.y = maxf(delta.y, minf(minimum - before.y, dt * 5.8))
			if landing:
				delta.y = next_y + .085 - before.y
				grounded = true
				climb_speed = 0.0
				touchdown_count += 1
		if not is_finite(next_y) and not world.water_at(next) and before.y < 11.0:
			delta.x = 0.0
			delta.z = 0.0
			delta.y = maxf(0.0, delta.y)
	var collision := craft.move_and_collide(delta)
	if collision != null and absf(collision.get_normal().y) < .72:
		speed *= .36
		power *= .5
	if Vector2(craft.global_position.x, craft.global_position.z).distance_to(HOME) > 4.0:
		displaced = true
	model.rotation.x = lerpf(model.rotation.x, 0.0 if grounded else -lift * .13, minf(1.0, dt * 5.5))
	model.rotation.z = lerpf(model.rotation.z, 0.0 if grounded else steer * .29, minf(1.0, dt * 4.5))
	if propeller:
		propeller.rotate_z(dt * lerpf(12.0, 72.0, power))
	actor.global_position = craft.global_position
