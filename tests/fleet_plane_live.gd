extends SceneTree
## Isolated real-map aircraft route. Pass --qa-first-job --qa-north --qa-graphics.
const PlaneController = preload("res://fleet_plane.gd")
const DT := 1.0 / 60.0
var game: Node3D
var plane: Node3D

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> bool:
	if condition:
		print("AIRCRAFT PASS: ", label)
	else:
		push_error("AIRCRAFT FAIL: " + label)
		quit(2)
	return condition

func advance(throttle: float, steer: float, pitch: float, brake := false) -> void:
	plane.tick(game.player, DT, throttle, steer, pitch, brake)
	game.stream.update(plane.craft.global_position)
	await physics_frame

func fly_to_heading(target: float, altitude: float) -> void:
	for turn in range(550):
		var err := angle_difference(plane.craft.rotation.y, target)
		if absf(err) < .015:
			return
		var throttle := clampf((24.0-plane.speed)*.22,-1.0,1.0)
		var pitch := clampf((altitude-plane.craft.position.y)*.11,-.64,.65)
		await advance(throttle, -clampf(err*4.0,-1.0,1.0), pitch)

func run() -> void:
	game = load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.stream.prime(Vector3(-660.0, 0.0, -72.0), 2)
	for j in 5:
		await physics_frame
	for z in range(-155, 40, 11):
		for x in [-665.0,-660.0,-655.0]:
			var y: float = game.road_height(x,float(z))
			if not is_finite(y) or game.water_at(Vector2(x,z)):
				check(false, "runway dry and streamed at %s" % Vector2(x,z))
				return
	plane = PlaneController.new()
	game.add_child(plane)
	plane.setup(game)
	for j in 240:
		plane.refresh(Vector3(-647.8,0.0,-148.0))
		if plane.craft:
			break
		await physics_frame
	if not check(is_instance_valid(plane.craft), "pinned LOD1 spawns at the Palm runway shoulder"):
		return
	game.player.global_position = plane.craft.to_global(Vector3(2.75,0.0,.4))
	if not check(plane.interact(game.player) and plane.aboard and not game.player.visible, "on-foot boarding owns the avatar"):
		return
	var home: Vector3 = plane.craft.global_position
	var center_x := -660.0
	for i in 65:
		await advance(.8,0.0,0.0)
	if not check(plane.grounded and plane.speed > 2.0 and plane.craft.position.z > home.z+1.0, "actual grounded taxi"):
		return
	if not check(plane.interact(game.player) and plane.aboard, "moving taxi cannot disembark"):
		return
	for i in 300:
		var away: float = plane.craft.position.x-center_x
		var target_yaw := clampf(-away*.11,-.6,.6)
		var error := angle_difference(plane.craft.rotation.y,target_yaw)
		await advance(clampf((6.0-plane.speed)*.25,-1.0,1.0),-clampf(error*3.0,-1.0,1.0),0.0)
		if absf(away)<1.5 and absf(plane.craft.rotation.y)<.17:
			break
	if not check(absf(plane.craft.position.x-center_x)<1.5 and absf(plane.craft.rotation.y)<.17, "taxi from the shoulder onto the Palm centerline: %s" % plane.craft.position):
		return
	for i in 500:
		var adjust := angle_difference(plane.craft.rotation.y,0.0)
		await advance(1.0,-clampf(adjust*4.0,-1.0,1.0),1.0)
		if not plane.grounded and plane.craft.position.y > home.y + 16.0:
			break
	if not check(not plane.grounded and plane.craft.position.y > home.y+15.0, "runway takeoff and +15 m clearance"):
		return
	var altitude: float = home.y + 23.0
	for i in 500:
		var power := clampf((24.0-plane.speed)*.22,-1.0,1.0)
		await advance(power,0.0,clampf((altitude-plane.craft.position.y)*.11,-.7,.7))
		if plane.craft.position.z > 67.0:
			break
	if not check(plane.interact(game.player) and plane.aboard, "in-flight exit blocked"):
		return
	await fly_to_heading(PI*.5, altitude)
	await fly_to_heading(PI-.002, altitude)
	if not check(absf(angle_difference(plane.craft.rotation.y, PI)) < .035 and plane.craft.position.x > center_x+40.0, "banked turn onto downwind"):
		return
	print("Downwind start: ",plane.craft.position," heading ",plane.craft.rotation.y," speed ",plane.speed," altitude target ",altitude)
	for i in 1000:
		await advance(clampf((24.0-plane.speed)*.22,-1.0,1.0),0.0,clampf((altitude-plane.craft.position.y)*.11,-.7,.7))
		if plane.craft.position.z < -149.0:
			break
	print("Downwind end: ",plane.craft.position," heading ",plane.craft.rotation.y," speed ",plane.speed)
	await fly_to_heading(PI*1.5, altitude)
	await fly_to_heading(TAU-.003, altitude)
	if not check(absf(plane.craft.position.x-center_x) < 5.5 and absf(angle_difference(plane.craft.rotation.y,0))<.05, "banked turn back to runway approach: %s" % plane.craft.position):
		return
	for i in 720:
		var power := clampf((18.0-plane.speed)*.25,-1.0,1.0)
		await advance(power,0.0,-1.0)
		if plane.grounded:
			break
	if not check(plane.grounded and plane.touchdown_count == 1 and plane.craft.position.z < 40.0, "actual runway touchdown: %s" % plane.craft.position):
		return
	for i in 140:
		await advance(0.0,0.0,0.0,true)
		if plane.speed < .4:
			break
	var exit := bool(plane.interact(game.player))
	var ground: float = game.road_height(game.player.position.x,game.player.position.z)
	if not check(exit and not plane.aboard and game.player.visible and game.player.collision_layer == 1 and is_finite(ground) and absf(game.player.position.y-ground) < .10, "stopped dry exit restores avatar controls"):
		return
	quit()
