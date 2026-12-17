extends SceneTree
var game:Node3D
var bad:=false
func _initialize()->void:call_deferred("run")
func need(ok:bool,msg:String)->void:
	if ok:return
	bad=true
	push_error("QUAY ACCESS QA "+msg)
func swimmer(at:Vector2,yaw:float)->void:
	game.player.position=Vector3(at.x,float(game.map.sea)-.51,at.y)
	game.player.velocity=Vector3.ZERO
	game.player_yaw=yaw
	game.marine.swimming=false
	for i in 12:await physics_frame

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	game.job=2
	game.destination=-1
	await game.visit_region(["Working Quay",4.5,5.0])
	var ladder:Vector3=game.marine.ladder_water
	need(ladder.is_finite(),"authored ladder present")
	await swimmer(Vector2(0,35),PI)
	Input.action_press("ahead")
	for i in 100:await physics_frame
	Input.action_release("ahead")
	need(game.marine.swimming and game.player.position.z>32.0,"dock edge cannot be walked through while swimming")
	need(game.marine.can_climb_quay(game.player),"ladder prompt range at the dock")
	if DisplayServer.get_name()!="headless":
		game.set_physics_process(false)
		game.camera.position=Vector3(2.65,-.43,35.0)
		game.camera.look_at(Vector3(0,-.95,32.0))
		for i in 25:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Quay-Ladder.jpg",.94)
		game.set_physics_process(true)
	Input.action_press("interact")
	for i in 2:await physics_frame
	Input.action_release("interact")
	for i in 90:await physics_frame
	need(not game.marine.swimming and game.player.is_on_floor() and game.player.position.z<32.0,"normal F interaction climbs onto dry deck")
	print("QUAY LADDER at ",game.player.position," grounded ",game.player.is_on_floor())
	var ramp:Array[Vector2]=[Vector2(0,17),Vector2(0,11),Vector2(0,7),Vector2(0,5)]
	need(await game.smoke_walk(ramp),"walk original dock ramp ashore")
	await swimmer(Vector2(12,26),PI)
	Input.action_press("ahead")
	var ashore:=false
	for i in 490:
		await physics_frame
		if not game.marine.swimming and game.player.is_on_floor() and game.player.position.z<13.0:
			ashore=true
			break
	Input.action_release("ahead")
	need(ashore,"wade onto beach with normal forward movement")
	print("QUAY BEACH at ",game.player.position," ashore ",ashore)
	if not bad:print("QUAY ACCESS PASS: blocked edge, F ladder, original ramp and no-jump beach exit")
	quit(2 if bad else 0)
