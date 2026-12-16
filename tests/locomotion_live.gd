extends SceneTree

var game:Node3D

func _initialize()->void:call_deferred("run")

func check(ok:bool,message:String)->bool:
	if not ok:
		push_error("LOCOMOTION: "+message)
		quit(2)
	return ok

func frames(n:int)->void:
	for i in n:await physics_frame

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.people.enabled=false
	game.traffic.enabled=false
	await game.visit_region(["Civic sidewalk movement lab",70.95,-22.5])
	await frames(8)
	game.player_yaw=PI
	game.cam_orbit=0
	var origin:Vector3=game.player.position
	Input.action_press("ahead")
	await frames(64)
	var walk_dist:float=game.player.position.distance_to(origin)
	var walk_speed:=Vector2(game.player.velocity.x,game.player.velocity.z).length()
	Input.action_press("sprint")
	await frames(96)
	var sprint_speed:=Vector2(game.player.velocity.x,game.player.velocity.z).length()
	var spent:float=game.stamina
	Input.action_release("ahead")
	Input.action_release("sprint")
	await frames(110)
	var stopped_speed:=Vector2(game.player.velocity.x,game.player.velocity.z).length()
	if not check(walk_dist>4.0 and walk_speed>4 and walk_speed<5,"walk did not track ground"):return
	if not check(sprint_speed>6.6 and spent<.72,"sprint or stamina failed"):return
	if not check(stopped_speed<.08 and game.stamina>spent+.24 and game.player.is_on_floor(),"stop, recovery or support failed"):return
	print("LOCOMOTION LIVE PASS: walk %.2f m/s, sprint %.2f m/s, stamina %.2f→%.2f, stopped on the sidewalk" % [walk_speed,sprint_speed,spent,game.stamina])
	game.queue_free()
	await process_frame
	quit(0)
