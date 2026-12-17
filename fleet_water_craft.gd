extends "res://marine.gd"
## Opt-in shallow-draft/Tevy marine tuning; the base keeps native docking,
## avatar/collision restoration and solid-hull movement against world objects.

var pilot_id := ""
var pilot_name := ""
var draft := 0.2
var hull_visual_y := -0.06
var speed_limit := 6.5
var reverse_limit := 2.0
var helm: Node3D
var jet: Node3D
var helm_home := Vector3.ZERO
var jet_home := Vector3.ZERO

func configure_pilot(sea: float, water: Callable, height: Callable, position_at: Vector3, yaw: float, spec: Dictionary) -> bool:
	pilot_id = str(spec.id)
	pilot_name = str(spec.name)
	draft = float(spec.draft)
	hull_visual_y = float(spec.visual_y)
	speed_limit = float(spec.speed)
	reverse_limit = float(spec.reverse)
	if not configure(sea, water, height, position_at, yaw, str(spec.asset), spec.size):
		return false
	boat.name = "PilotHull"
	# The base speedboat box is too tall for a shallow punt.
	var collider := boat.get_child(0) as CollisionShape3D
	var hull_box := collider.shape as BoxShape3D
	hull_box.size.y = float(spec.physical_height)
	collider.position.y = float(spec.physical_center)
	helm = _shell.find_child("handlebars", true, false) as Node3D
	jet = _shell.find_child("jet_nozzle", true, false) as Node3D
	if helm: helm_home = helm.rotation
	if jet: jet_home = jet.rotation
	_animate_boat(0.0, 0.0)
	return true

func _hull_in_water(point: Vector3, yaw: float) -> bool:
	if not super._hull_in_water(point, yaw):
		return false
	# Evaluate depth along the keel, not all nine shoreline samples. The
	# collider still handles solid obstacles and underwater banks on contact.
	if _height.is_valid():
		var axis := Vector3(sin(yaw), 0, cos(yaw))
		for along in [-0.79, 0.0, 0.79]:
			var sample: Vector3 = point + axis * (hull_half_length * float(along))
			var ground := float(_height.call(_xz(sample)))
			if is_finite(ground) and ground > _sea - draft:
				return false
	return true

func _animate_boat(dt: float, steer: float) -> void:
	super._animate_boat(dt, steer)
	_shell.position.y += hull_visual_y - 0.03
	var trim := clampf(dt * 10.0, 0.0, 1.0)
	if helm:
		helm.rotation = helm.rotation.lerp(helm_home + Vector3(0, -steer * 0.28, 0), trim)
	if jet:
		jet.rotation = jet.rotation.lerp(jet_home + Vector3(0, steer * 0.20, 0), trim)

func step_boat(actor: CharacterBody3D, dt: float, throttle: float, steer: float, brake: bool) -> void:
	var fraction := speed_limit / TOP_SPEED if throttle >= 0.0 else reverse_limit / REVERSE_SPEED
	super.step_boat(actor, dt, throttle * fraction, steer, brake)

func reset(actor: CharacterBody3D) -> void:
	super.reset(actor)
	if marine_ready: _animate_boat(0.0, 0.0)
