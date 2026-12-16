extends SceneTree

const Marine = preload("res://marine.gd")
var host := Node3D.new()
var player := CharacterBody3D.new()

func _initialize() -> void:
	_run.call_deferred()

func fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)

func _run() -> void:
	root.add_child(host)
	var bank := StaticBody3D.new()
	bank.position = Vector3(-10,-.36,0)
	var bank_shape := BoxShape3D.new()
	bank_shape.size = Vector3(20,1,50)
	var bank_collider := CollisionShape3D.new()
	bank_collider.shape = bank_shape
	bank.add_child(bank_collider)
	host.add_child(bank)
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.68
	capsule.radius = .29
	var player_collider := CollisionShape3D.new()
	player_collider.position.y = .84
	player_collider.shape = capsule
	player.add_child(player_collider)
	host.add_child(player)
	player.position = Vector3(10,-.51,-2.2)
	var marine := Marine.new()
	host.add_child(marine)
	if not marine.configure(0.0, func(p:Vector2): return p.x > 0, func(p:Vector2): return .14 if p.x <= 0 else -5.0, Vector3(10,0,0), -PI/2):
		return fail("model import or spawn-water validation")
	await physics_frame
	if not marine.toggle_boat(player) or not marine.aboard or player.visible or player.collision_layer != 0:
		return fail("boarding should hide and disable the passenger actor")
	for i in range(150):
		await physics_frame
		marine.step_boat(player,1.0/60,1.0,0.0,false)
	print("BOAT position=",marine.boat.position," speed=",marine.boat_speed)
	if marine.boat.position.x < 3.94 or marine.boat.position.x > 4.25 or absf(marine.boat_speed) > .15:
		return fail("the hull must drive to, but not through, the coastline")
	if not marine.toggle_boat(player) or marine.aboard or not marine.swimming or not player.visible or player.collision_layer == 0:
		return fail("disembark safely into the water")
	player.position = Vector3(2.8,-.51,5.3)
	for i in range(150):
		await physics_frame
		if not marine.step_swimmer(player,1.0/60,Vector3.LEFT):
			break
	print("SWIM position=",player.position," swimming=",marine.swimming)
	if player.position.x > .02 or marine.swimming:
		return fail("enter and climb a shallow shore")
	marine.reset(player)
	if marine.aboard or marine.swimming or marine.boat.position.distance_to(Vector3(10,.08,0)) > .03:
		return fail("reset")

	var dock := StaticBody3D.new()
	dock.position=Vector3(10,.66,2.45)
	var dock_shape := BoxShape3D.new()
	dock_shape.size=Vector3(6,.2,1.42)
	var dock_part := CollisionShape3D.new()
	dock_part.shape=dock_shape
	dock.add_child(dock_part)
	host.add_child(dock)
	player.position=Vector3(10,.81,2.45)
	await physics_frame
	if not marine.toggle_boat(player):
		return fail("boarding from the raised dock")
	if not marine.toggle_boat(player) or marine.aboard or marine.swimming or player.position.y<.75:
		return fail("disembark should prefer a safe dry dock")
	print("PASS: real speedboat limits shoreline movement, boards and exits a raised dock, swims ashore, and resets")
	quit()
