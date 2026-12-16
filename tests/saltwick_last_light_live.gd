extends SceneTree

var game:Node3D

func _initialize()->void:call_deferred("run")

func require(ok:bool,reason:String)->bool:
	if not ok:
		push_error("SALTWICK QA: "+reason+" at "+str(game.player.position))
		quit(2)
	return ok

func read_board(expected:int)->bool:
	Input.action_press("job")
	for i in 2:await physics_frame
	Input.action_release("job")
	for i in 2:await physics_frame
	return require(game.last_light.stage==expected,"expected step "+str(expected))

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	var p:Vector2=game.last_light.point()
	await game.visit_region(["Saltwick landing notice",p.x,p.y])
	for i in 10:await physics_frame
	if not await read_board(1):return
	var outbound:Array[Vector2]=[]
	for a in game.last_light.data.out:outbound.append(Vector2(a[0],a[1]))
	if not require(await game.smoke_walk(outbound.slice(1,6)),"first leg to Market Street"):return
	if not await read_board(2):return
	if not require(await game.smoke_walk(outbound.slice(6)),"second leg to West Headland"):return
	if not await read_board(3):return
	if game.art and game.art.street_lights:
		game.weather.toggle_night()
		for i in 20:await physics_frame
		if not require(game.art.street_lights.last_light_restored,"lamp not restored in the lighting pool"):return
		if "--saltwick-frame" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/tmp/Tevy-Saltwick-Last-Light-Live.jpg",.92)
	var return_path:Array[Vector2]=[]
	for a in game.last_light.data.back:return_path.append(Vector2(a[0],a[1]))
	if not require(await game.smoke_walk(return_path.slice(1)),"return path to the signed landing log"):return
	if not await read_board(4):return
	var path:String=game.last_light.path
	var saved:=ConfigFile.new()
	if not require(saved.load(path)==OK and saved.get_value("saltwick","last_light",0)==4,"save not persisted"):return
	DirAccess.remove_absolute(path)
	print("SALTWICK LIVE PASS: landing notice, Market Street board, beacon restored, alternate return lane, signed log persisted")
	quit()
