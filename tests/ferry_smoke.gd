extends SceneTree

const Ferry := preload("res://tevy_ferry.gd")
const ORIGIN := Vector2(-60,400)
var host := Node3D.new()
var player := CharacterBody3D.new()
var shuttle: Node3D
var destination_ready := true
var blocked_requests := 0

func _initialize() -> void:
	_run.call_deferred()

func fail(message:String) -> void:
	push_error("FAIL: " + message)
	quit(1)

func _shore_height(p:Vector2) -> float:
	if shuttle and (p.distance_to(shuttle.terminal(0))<7.0 or p.distance_to(shuttle.terminal(1))<7.0):
		return .24
	return -6.0

func _prepare(p:Vector2) -> bool:
	if p.is_finite():
		blocked_requests+=1
	return destination_ready

func _place_pad(at:Vector2) -> void:
	var pad := StaticBody3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(12,1,12)
	var c := CollisionShape3D.new()
	c.shape = s
	pad.add_child(c)
	pad.position=Vector3(at.x,-.26,at.y)
	host.add_child(pad)

func _run() -> void:
	root.add_child(host)
	shuttle=Ferry.new()
	host.add_child(shuttle)
	if not shuttle.configure(ORIGIN,_shore_height,_prepare):
		return fail("original Tevy ferry did not load")
	if shuttle.distance_metres<500 or shuttle.distance_metres>520:
		return fail("deployed route is not the surveyed Sunport–Palm crossing")
	_place_pad(shuttle.terminal(0))
	_place_pad(shuttle.terminal(1))
	var cap := CapsuleShape3D.new()
	cap.height=1.7
	cap.radius=.29
	var c := CollisionShape3D.new()
	c.position.y=.85
	c.shape=cap
	player.add_child(c)
	host.add_child(player)
	var start:Vector2=shuttle.terminal(0)
	player.position=Vector3(start.x,.3,start.y)
	await physics_frame
	if not shuttle.try_interact(player) or not shuttle.carrying or not shuttle.underway or player.collision_layer!=0:
		return fail("board in Sunport")
	destination_ready=false
	var peak:=0.0
	for i in 360:
		shuttle.step_ferry(.20)
		peak=maxf(peak, shuttle.trip_progress)
		if shuttle.carrying and player.global_position.distance_to(shuttle.ship.to_global(Vector3(2.4,.075,-11.0)))>.01:
			return fail("the passenger moved off the deck mid-crossing")
		if not shuttle.underway:
			break
	if shuttle.underway or shuttle.port!=1 or peak<.999 or blocked_requests==0:
		return fail("original ferry did not complete and request the Palm arrival")
	await physics_frame
	if not shuttle.try_interact(player) or not shuttle.carrying:
		return fail("disembark should wait for the destination to load")
	destination_ready=true
	if not shuttle.try_interact(player) or shuttle.carrying or player.collision_layer==0:
		return fail("native disembark at Palm once its ground is ready")
	var palm:Vector2=shuttle.terminal(1)
	if Vector2(player.position.x,player.position.z).distance_to(palm)>2.3 or player.position.y < .2:
		return fail("Palm disembark outside the terminal")
	if not shuttle.try_interact(player) or not shuttle.carrying:
		return fail("board Palm to Sunport")
	for i in 360:
		shuttle.step_ferry(.20)
		if not shuttle.underway: break
	await physics_frame
	if shuttle.port!=0 or shuttle.underway or not shuttle.try_interact(player) or shuttle.carrying:
		return fail("round trip to Sunport did not complete")
	if Vector2(player.position.x,player.position.z).distance_to(start)>2.3:
		return fail("Sunport disembark outside the terminal")
	print("PASS: %d m original Sunport–Palm native pedestrian ferry, both directions, ride lock, wait for loaded shore, dry disembark" % roundi(shuttle.distance_metres))
	quit()
