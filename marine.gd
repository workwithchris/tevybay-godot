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
	return absf(rel.x) < hull_half_width+1.74 and absf(rel.z) < hull_half_length+.8 and absf(rel.y) < 1.75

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
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP*2.05, point + Vector3.DOWN * .43, _saved_mask, query.exclude)
			var surface := state.intersect_ray(ray)
			if not surface.is_empty():
				var top:Vector3 = surface.position
				if top.y >= _sea - .1 and surface.normal.y > .65:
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
	_shell.position.y = .03 + sin(_clock * 1.6 + boat.position.z * .065) * .065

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
	var travel := boat.global_basis.z * boat_speed * dt
	if not _hull_in_water(point + travel, boat.rotation.y):
		boat_speed = 0
	elif boat.move_and_collide(travel) != null:
		boat_speed *= .20
	boat.global_position.y = _sea + .08
	actor.global_position = boat.global_position
	actor.velocity = Vector3.ZERO
	_animate_boat(dt, steer)

func _restore_swim_visual() -> void:
	if is_instance_valid(_swim_visual):
		_swim_visual.position = _swim_visual_position
		_swim_visual.rotation = _swim_visual_rotation

func step_swimmer(actor: CharacterBody3D, dt: float, move: Vector3) -> bool:
	if not _water.is_valid() or aboard:
		return false
	var point := actor.global_position
	if not swimming and (not _wet(point) or point.y > _sea + .20):
		return false
	if swimming and not _wet(point):
		swimming = false
		_restore_swim_visual()
		return false
	swimming = true
	var direction := Vector3(move.x, 0, move.z).limit_length()
	var next := point + direction * SWIM_SPEED * dt
	if direction.length_squared() > .015:
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(direction.x,direction.z), clampf(dt*8,0,1))
		# A small probe lets a swimmer raise their feet while approaching a beach,
		# but deliberately does not climb tall seawalls or teleport to the bank.
		var probe := next + direction.normalized() * .32
		if _height.is_valid():
			var floor_y := float(_height.call(_xz(probe)))
			if floor_y >= point.y - .14 and floor_y <= point.y + .42:
				var raise := minf(floor_y + .055 - point.y, dt * 4.5)
				if raise > 0 and not actor.test_move(actor.global_transform, Vector3.UP*raise):
					actor.global_position.y += raise
	_clock += dt
	var target_y := _sea - .51 + sin(_clock*3.6)*.028
	var vertical := clampf((target_y - actor.global_position.y) * 7.0, -2.0, 3.8)
	if actor.global_position.y > point.y:
		vertical = maxf(vertical, 0.0)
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
	return true

func reset(actor: CharacterBody3D) -> void:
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
