extends SceneTree

var game:Node3D

func _initialize()->void:call_deferred("run")

func check(ok:bool,reason:String)->bool:
	if not ok:
		push_error("VEHICLE ACCESS: "+reason)
		quit(2)
	return ok

func pulse()->void:
	var e:=InputEventAction.new()
	e.action="interact"
	e.pressed=true
	Input.parse_input_event(e)
	await physics_frame
	await physics_frame
	e=InputEventAction.new()
	e.action="interact"
	Input.parse_input_event(e)
	await physics_frame
	await physics_frame

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled=false
	game.traffic.enabled=false
	while game.warming:await process_frame
	for j in 18:await physics_frame
	var ride:CharacterBody3D=game.family_sedan
	var wall:=StaticBody3D.new()
	var alongside:=ride.global_basis.x
	wall.position=ride.position+alongside*-1.43+Vector3.UP*.92
	wall.rotation.y=ride.rotation.y
	var block:=BoxShape3D.new()
	block.size=Vector3(.24,1.9,3.85)
	var collider:=CollisionShape3D.new()
	collider.shape=block
	wall.add_child(collider)
	game.add_child(wall)
	game.player.position=ride.position+alongside*-2.32+Vector3.UP*.10
	for j in 9:await physics_frame
	await pulse()
	if not check(not game.entered,"boarded through a wall"):return
	wall.queue_free()
	for j in 4:await physics_frame
	await pulse()
	if not check(game.entered and not game.player.visible,"could not board through the clear door"):return
	Input.action_press("ahead")
	for j in 35:await physics_frame
	Input.action_release("ahead")
	if not check(absf(game.speed)>1.5,"car did not accelerate"):return
	await pulse()
	if not check(game.entered,"exited while moving"):return
	Input.action_press("brake")
	for j in 75:await physics_frame
	Input.action_release("brake")
	await pulse()
	for j in 6:await physics_frame
	if not check(not game.entered and game.player.is_on_floor() and game.player.visible,"could not exit onto dry ground after stopping"):return
	print("VEHICLE ACCESS LIVE PASS: blocked door, clear door, moving exit denied, stopped dry exit")
	game.queue_free()
	await process_frame
	quit(0)
