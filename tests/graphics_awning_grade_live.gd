extends SceneTree
## Walk a collision-clear open storefront awning on Civic. Food Row's stall
## has a solid single box that does not leave capsule clearance under its lip.
var game:Node3D
var survey_camera:Camera3D
const X_OPEN:=74.38
const Z:= -135.56
func _initialize()->void:run.call_deferred()

func aim(p:Vector3,angle:=0.0)->void:
	var camera:Camera3D=survey_camera
	camera.global_position=p+Vector3.UP*1.57
	camera.look_at(camera.global_position+Vector3(.10,-.045,-1.0).rotated(Vector3.UP,angle))
	camera.fov=64.0

func luminance()->float:
	var picture:=root.get_texture().get_image()
	var cx:=picture.get_width()
	var cy:=picture.get_height()
	var total:=0.0
	for y in range(floori(cy*.37),floori(cy*.85),14):
		for x in range(floori(cx*.12),floori(cx*.88),14):
			var rgb:=picture.get_pixel(x,y)
			total+=rgb.r*.2126+rgb.g*.7152+rgb.b*.0722
	var count:=ceili((floori(cy*.85)-floori(cy*.37))/14.0)*ceili((floori(cx*.88)-floori(cx*.12))/14.0)
	return total/maxi(count,1)

func still(frames:int)->void:
	for i in frames:
		aim(game.player.global_position)
		await RenderingServer.frame_post_draw
	aim(game.player.global_position)
	await RenderingServer.frame_post_draw

func survey(label:String,at:float)->bool:
	game.weather.set_clock_hour(at)
	game.weather.cycle_paused=true
	await game.visit_region(["Civic Awning",X_OPEN,Z])
	for i in 15:await physics_frame
	var start:Vector3=game.player.global_position
	if absf(start.x-X_OPEN)>.5 or absf(start.z-Z)>.5:return false
	await still(105)
	var open_luma:=luminance()
	root.get_texture().get_image().save_jpg("/tmp/tevy-awning-%s-open.jpg" % label,.94)
	Input.action_press("ahead")
	var arrived:=false
	for i in 65:
		game.player_yaw=PI*.5-game.cam_orbit
		await physics_frame
		aim(game.player.global_position)
		await RenderingServer.frame_post_draw
		if game.player.position.x>=76.29:
			arrived=true
			break
	Input.action_release("ahead")
	if not arrived:return false
	await still(110)
	var inside_luma:=luminance()
	root.get_texture().get_image().save_jpg("/tmp/tevy-awning-%s-cover.jpg" % label,.94)
	for i in 58:
		aim(game.player.global_position,sin(i*.10)*.29)
		await RenderingServer.frame_post_draw
	await still(115)
	var return_luma:=luminance()
	print("AWNING ",label," open ",open_luma," covered ",inside_luma," after look ",return_luma," final position ",game.player.position)
	return game.player.is_on_floor() and game.player.position.x>75.95 and game.player.position.x<77.67 and absf(return_luma-inside_luma)<.075

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var limit:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<limit:await process_frame
	if game.warming:quit(3);return
	game.settings.set_graphics_choice(2)
	if not game.weather.timed() or not game.native_graphics.grade:quit(3);return
	survey_camera=Camera3D.new()
	survey_camera.attributes=game.camera.attributes
	survey_camera.far=game.camera.far
	survey_camera.near=.05
	game.add_child(survey_camera)
	survey_camera.make_current()
	var player_visual:Node3D=game.player.get_child(1)
	player_visual.hide() # head-height survey camera must sample the shop, not the backpack
	game.traffic.enabled=false
	game.people.enabled=false
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var dusk:=await survey("dusk",17.85)
	game.weather.next_weather()
	var rain:=await survey("rain",22.5)
	Input.action_release("ahead")
	var ok:bool=dusk and rain
	DirAccess.remove_absolute(game.settings.path)
	print("AWNING GRADE ","PASS" if ok else "FAIL",": dusk ",dusk," rainy night ",rain)
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
