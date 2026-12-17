extends Node3D
## Host owns input and camera. Sea and terrain are surveyed by world-space callbacks.
## The physics body is level; waves affect only the render shell, not collision.

const SPEEDBOAT := "res://marine_assets/speedboat.glb"
const TOP_SPEED := 17.0
const REVERSE_SPEED := 4.3
var hull_half_width := 1.13
var hull_half_length := 3.95
const SWIM_SPEED := 3.0

var boat: CharacterBody3D
var boat_speed := 0.0
var aboard := false
var swimming := false
var marine_ready := false

var _sea := 0.0
var _water: Callable
var _height: Callable
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _shell: Node3D
var _swim_visual: Node3D
var _swim_visual_position := Vector3.ZERO
var _swim_visual_rotation := Vector3.ZERO
var _saved_layer := 1
var _saved_mask := 1
var _clock := 0.0
var wave_height:Callable
var climb_age:=-1.0
var ladder_water:=Vector3.INF
var ladder_deck:=Vector3.INF
var climb_start:=Vector3.ZERO

func set_quay_ladder(dry:Vector3,water:Vector3)->void:
	ladder_deck=dry
	ladder_water=water

func can_climb_quay(actor:CharacterBody3D)->bool:
	return swimming and not aboard and climb_age<0.0 and ladder_water.is_finite() and actor.global_position.distance_to(ladder_water)<1.38

func try_climb_quay(actor:CharacterBody3D)->bool:
	if climb_age>=0.0:return true
	if not can_climb_quay(actor):return false
	var occupied:=PhysicsShapeQueryParameters3D.new()
	occupied.shape=(actor.get_child(0) as CollisionShape3D).shape
	occupied.transform=Transform3D(Basis.IDENTITY,ladder_deck+Vector3.UP*.93)
	occupied.exclude=[actor.get_rid()]
	occupied.collision_mask=actor.collision_mask
	if not actor.get_world_3d().direct_space_state.intersect_shape(occupied,1).is_empty():return false
	climb_start=actor.global_position
	climb_age=0.0
	actor.velocity=Vector3.ZERO
	_restore_swim_visual()
	return true

func step_quay_ladder(actor:CharacterBody3D,dt:float)->bool:
	if climb_age<0.0:return false
	climb_age+=dt
	var next:=ladder_deck
	var high:=Vector3(ladder_water.x,ladder_deck.y,ladder_water.z)
	if climb_age<.21:next=climb_start.lerp(ladder_water,smoothstep(0.0,.21,climb_age))
	elif climb_age<.77:next=ladder_water.lerp(high,smoothstep(.21,.77,climb_age))
	else:next=high.lerp(ladder_deck,smoothstep(.77,1.13,climb_age))
	actor.rotation.y=PI
	var motion:=next-actor.global_position
	if motion.length_squared()>1e-6:
		if actor.move_and_collide(motion):
			climb_age=-1.0
			actor.velocity=Vector3.ZERO
			return true
	if climb_age>=1.13:
		climb_age=-1.0
		swimming=false
		actor.velocity=Vector3.ZERO
	return true

func configure(sea_y: float, is_water: Callable, shore_height: Callable, spawn_world: Vector3, yaw := 0.0, asset:=SPEEDBOAT, hull_size:=Vector2(2.26,7.9)) -> bool:
	hull_half_width=hull_size.x/2.0
	hull_half_length=hull_size.y/2.0
	_sea = sea_y
	_water = is_water
	_height = shore_height
	_home = Vector3(spawn_world.x, _sea + .08, spawn_world.z)
	_home_yaw = yaw
	if not _hull_in_water(_home, yaw):
		return false
	var model := load(asset) as PackedScene
	if model == null:
		return false
	boat = CharacterBody3D.new()
	boat.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	boat.name = "Speedboat"
	var shape := BoxShape3D.new()
	shape.size = Vector3(hull_half_width * 2, .98, hull_half_length * 2)
	var collider := CollisionShape3D.new()
	collider.position.y = .40
	collider.shape = shape
	boat.add_child(collider)
	add_child(boat)
	boat.global_position = _home
	boat.rotation.y = yaw
	_shell = model.instantiate() as Node3D
	boat.add_child(_shell)
	marine_ready = true
	return true

func set_swimmer_visual(model: Node3D) -> void:
	_swim_visual = model
	_swim_visual_position = model.position
	_swim_visual_rotation = model.rotation

func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _wet(point: Vector3) -> bool:
	return bool(_water.call(_xz(point)))

func _hull_in_water(point: Vector3, yaw: float) -> bool:
	var ahead := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	for a in [-1.0, 0.0, 1.0]:
		for b in [-1.0, 0.0, 1.0]:
			var bow_scale := .70 if a != 0.0 and b != 0.0 else 1.0
			if not _wet(point + ahead * (hull_half_length * a) + side * (hull_half_width * b * bow_scale)):
				return false
	return true

func can_board(actor: CharacterBody3D) -> bool:
	if not marine_ready or aboard or absf(boat_speed) > 1.1:
		return false
	var rel := boat.to_local(actor.global_position)
	if absf(rel.x) > hull_half_width+1.74 or absf(rel.z) > hull_half_length+.8 or absf(rel.y) > 1.75:
		return false
	# The passenger needs a clear path to the hull, not just proximity through a wall.
	var from := actor.global_position + Vector3.UP * .95
	var to := boat.global_position + Vector3.UP * .58
	var mask := actor.collision_mask if actor.collision_mask != 0 else 1
	var blocked := boat.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, mask, [boat.get_rid(), actor.get_rid()]))
	return blocked.is_empty()

func toggle_boat(actor: CharacterBody3D) -> bool:
	if not marine_ready:
		return false
	if aboard:
		# Consume the F press while aboard even when fast or temporarily blocked.
		if absf(boat_speed) < 1.25:
			_disembark(actor)
		return true
	if not can_board(actor):
		return false
	_saved_layer = actor.collision_layer
	_saved_mask = actor.collision_mask
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.velocity = Vector3.ZERO
	actor.hide()
	_restore_swim_visual()
	swimming = false
	aboard = true
	actor.global_position = boat.global_position
	return true

func _disembark(actor: CharacterBody3D) -> void:
	var state := boat.get_world_3d().direct_space_state
	var at := boat.global_position
	var side := boat.global_basis.x
	var forward := boat.global_basis.z
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.68
	capsule.radius = .29
	query.shape = capsule
	query.exclude = [boat.get_rid(), actor.get_rid()]
	query.collision_mask = _saved_mask
	var swim_exit: Vector3 = Vector3.INF
	for fore in [0.0, -1.0, 1.0]:
		for sign_x in [1.0, -1.0]:
			var point:Vector3 = at + side * ((hull_half_width+.99) * sign_x) + forward * (2.4 * fore)
			# Probe from just above deck height down to the waterline. A roof or
			# low bridge overhead must not be mistaken for a landing surface.
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP*1.52, point + Vector3.DOWN * .52, _saved_mask, query.exclude)
			var surface := state.intersect_ray(ray)
			if not surface.is_empty():
				var top:Vector3 = surface.position
				var step_y := top.y - at.y
				if step_y >= -.55 and top.y >= _sea - .1 and step_y <= 1.18 and surface.normal.y > .65:
					query.transform = Transform3D(Basis.IDENTITY, top + Vector3.UP * .90)
					if state.intersect_shape(query, 1).is_empty():
						_exit_at(actor, top + Vector3.UP * .055, false)
						return
			if _wet(point) and (surface.is_empty() or float(surface.position.y)<_sea-.10):
				point.y = _sea - .51
				query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * .86)
				if swim_exit == Vector3.INF and state.intersect_shape(query, 1).is_empty():
					swim_exit = point
	if swim_exit != Vector3.INF:
		_exit_at(actor, swim_exit, true)

func _exit_at(actor: CharacterBody3D, point: Vector3, wet: bool) -> void:
	aboard = false
	swimming = wet
	actor.global_position = point
	actor.velocity = Vector3.ZERO
	actor.collision_layer = _saved_layer
	actor.collision_mask = _saved_mask
	actor.show()

func _process(dt: float) -> void:
	if marine_ready and not aboard:
		_animate_boat(dt, 0.0)

func _animate_boat(dt: float, steer: float) -> void:
	_clock += dt
	var roll := sin(_clock * 1.65) * .022 - steer * .12 * minf(absf(boat_speed)/TOP_SPEED, 1)
	var pitch := sin(_clock * 1.28 + boat.position.x * .04) * .016 - .075 * clampf(boat_speed/TOP_SPEED, 0, 1)
	_shell.rotation = _shell.rotation.lerp(Vector3(pitch, 0, roll), clampf(dt * 7, 0, 1))
	_shell.position.y = .03 + (float(wave_height.call(boat.global_position)) if wave_height.is_valid() else sin(_clock * 1.6 + boat.position.z * .065) * .065)

func step_boat(actor: CharacterBody3D, dt: float, throttle: float, steer: float, brake: bool) -> void:
	if not aboard or not marine_ready:
		return
	throttle = clampf(throttle, -1, 1)
	steer = clampf(steer, -1, 1)
	var target := throttle * (TOP_SPEED if throttle > 0 else REVERSE_SPEED)
	boat_speed = move_toward(boat_speed, target, dt * (6.0 if absf(throttle) > .02 else 2.8))
	if brake:
		boat_speed = move_toward(boat_speed, 0.0, dt * 10.5)
	var old_yaw := boat.rotation.y
	var steer_gain := lerpf(.70, 1.08, clampf(absf(boat_speed) / 5.0, 0, 1))
	var wanted_yaw := old_yaw - steer * steer_gain * dt * (-1.0 if boat_speed < -.2 else 1.0)
	var point := boat.global_position
	if _hull_in_water(point, wanted_yaw):
		var turned := Transform3D(Basis(Vector3.UP,wanted_yaw), point)
		if not boat.test_move(turned, Vector3.ZERO, null, .001, true):
			boat.rotation.y = wanted_yaw
	var forward := boat.global_basis.z
	var travel := forward * boat_speed * dt
	if not _hull_in_water(point + travel, boat.rotation.y):
		# The shoreline is a hard edge: stop short instead of beaching the hull.
		boat_speed = 0.0
	else:
		var hit := boat.move_and_collide(travel)
		if hit != null:
			var normal := hit.get_normal()
			if normal.length_squared() > .01:
				normal = normal.normalized()
				var closing := -forward.dot(normal) * signf(boat_speed)
				var remaining := hit.get_remainder().slide(normal)
				if remaining.length_squared() > .00001 and _hull_in_water(boat.global_position + remaining, boat.rotation.y):
					if boat.move_and_collide(remaining) != null:
						remaining = Vector3.ZERO
				# Damper only the component driving into the obstacle; glancing hits slide.
				boat_speed *= clampf(1.0 - maxf(0.0, closing) * .78, .16, .86)
				if absf(boat_speed) > 1.5 and normal.y > -.5 and closing > .55:
					boat_speed *= .55
				elif absf(boat_speed) < .08:
					boat_speed = 0.0
	boat.global_position.y = _sea + .08
	actor.global_position = boat.global_position
	actor.velocity = Vector3.ZERO
	_animate_boat(dt, steer)

func _restore_swim_visual() -> void:
	if is_instance_valid(_swim_visual):
		_swim_visual.position = _swim_visual_position
		_swim_visual.rotation = _swim_visual_rotation

func step_swimmer(actor: CharacterBody3D, dt: float, move: Vector3) -> bool:
	if step_quay_ladder(actor,dt):return true
	if not _water.is_valid() or aboard:
		return false
	var point := actor.global_position
	if not _wet(point):
		if swimming:
			swimming = false
			_restore_swim_visual()
		return false
	if not swimming and point.y > _sea + .20:
		return false
	swimming = true
	var direction := Vector3(move.x, 0, move.z).limit_length()
	var next := point + direction * SWIM_SPEED * dt
	var climb_target := -INF
	if direction.length_squared() > .015:
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(direction.x,direction.z), clampf(dt*8,0,1))
		# A forward probe lets a swimmer wade up a shallow shoreline bank, while
		# deliberately refusing seawalls, docks and cliffs above wading height.
		var probe := next + direction.normalized() * .46
		if _height.is_valid():
			var floor_y := float(_height.call(_xz(probe)))
			if is_finite(floor_y) and floor_y <= _sea + .52 and floor_y >= point.y - .20 and floor_y <= point.y + .94:
				climb_target = floor_y + .055
				if climb_target > actor.global_position.y:
					var raise := minf(climb_target - actor.global_position.y, dt * 5.0)
					if raise > 0.0 and not actor.test_move(actor.global_transform, Vector3.UP * raise):
						actor.global_position.y += raise
	_clock += dt
	var target_y := _sea - .51 + sin(_clock*3.6)*.028
	var vertical := clampf((target_y - actor.global_position.y) * 7.0, -2.0, 3.8)
	if climb_target > -INF:
		# Hold the step height while crossing the lip so buoyancy does not pull
		# the capsule back down into the bank before its feet clear.
		vertical = maxf(vertical, clampf((climb_target - actor.global_position.y) * 12.0, -3.2, 4.2))
	actor.velocity = Vector3(direction.x*SWIM_SPEED, vertical, direction.z*SWIM_SPEED)
	actor.move_and_slide()
	if not _wet(actor.global_position) or (actor.is_on_floor() and actor.global_position.y>_sea+.13):
		swimming = false
		_restore_swim_visual()
	elif is_instance_valid(_swim_visual):
		var effort := direction.length()
		_swim_visual.rotation.x = lerpf(_swim_visual.rotation.x, effort*1.17, clampf(7*dt,0,1))
		_swim_visual.rotation.z = sin(_clock * 5.0) * .065 * effort
		_swim_visual.position = _swim_visual_position + Vector3(0,.20,-.52) * effort
		if wave_height.is_valid():_swim_visual.position.y+=float(wave_height.call(actor.global_position))
	return true

func reset(actor: CharacterBody3D) -> void:
	climb_age=-1.0
	if aboard:
		actor.collision_layer = _saved_layer
		actor.collision_mask = _saved_mask
		actor.show()
	aboard = false
	swimming = false
	boat_speed = 0.0
	_restore_swim_visual()
	if marine_ready:
		boat.global_position = _home
		boat.rotation.y = _home_yaw
		_shell.position = Vector3.ZERO
		_shell.rotation = Vector3.ZERO
