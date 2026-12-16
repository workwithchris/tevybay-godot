extends SceneTree

var game:Node3D
var title_label:Label
var detail_label:Label
var panel:PanelContainer
var opened_at:=0
var chapter:=""
var max_clips:=7

func _initialize()->void:call_deferred("run")

func frames(n:int)->void:
	for i in n:await process_frame

func release()->void:
	for key in ["ahead","left","right","brake","sprint"]:Input.action_release(key)

func slate()->void:
	var layer:=CanvasLayer.new()
	layer.layer=10
	root.add_child(layer)
	panel=PanelContainer.new()
	layer.add_child(panel)
	panel.position=Vector2(26,636)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var box:=StyleBoxFlat.new()
	box.bg_color=Color(0.018,.046,.063,.90)
	box.border_width_left=3
	box.border_color=Color("#a7e7cb")
	box.content_margin_left=14
	box.content_margin_right=18
	box.content_margin_bottom=8
	box.content_margin_top=7
	panel.add_theme_stylebox_override("panel",box)
	var lines:=VBoxContainer.new()
	lines.add_theme_constant_override("separation",1)
	panel.add_child(lines)
	detail_label=Label.new()
	detail_label.add_theme_font_size_override("font_size",12)
	detail_label.add_theme_color_override("font_color",Color("#a7e7cb"))
	lines.add_child(detail_label)
	title_label=Label.new()
	title_label.add_theme_font_size_override("font_size",22)
	lines.add_child(title_label)
	panel.hide()

func begin(id:String,caption:String,subtitle:String)->void:
	chapter=id
	opened_at=Engine.get_process_frames()
	title_label.text=caption
	detail_label.text=subtitle
	panel.show()

func end()->void:
	var n:=Engine.get_process_frames()-opened_at
	print("REEL_TAKE ",chapter," ",opened_at," ",n)
	release()
	panel.hide()

func reset_mode()->void:
	release()
	if game.marine.aboard:game.marine.toggle_boat(game.player)
	game.marine.swimming=false
	game.entered=false
	game.player.show()
	game.player.collision_layer=1
	game.player.collision_mask=1
	game.player.velocity=Vector3.ZERO
	game.cam_orbit=0.0
	game.atlas_notice=""
	if game.weather.night:game.weather.toggle_night()
	for i in 4:
		if game.weather.index==0:break
		game.weather.next_weather()

func position_walk(start:Vector2,yaw:float)->void:
	reset_mode()
	game.travelling=true
	game.stream.prime(Vector3(start.x,0,start.y),2)
	await frames(4)
	var y:float=game.floor_ray(start)
	if not is_finite(y):
		push_error("Tour staging has no finite floor at "+str(start))
		quit(2)
		return
	game.player.position=Vector3(start.x,y+.045,start.y)
	game.player.rotation.y=yaw
	game.player_yaw=yaw
	game.camera.position=game.player.position-Vector3(sin(yaw)*6,-3,cos(yaw)*6)
	game.travelling=false
	await frames(14)

func walk_toward(goal:Vector2,n:int,pace:=.66)->void:
	for i in n:
		var f:Vector3=game.player.position
		var delta:=goal-Vector2(f.x,f.z)
		if delta.length()>.85:
			game.player_yaw=lerp_angle(game.player_yaw,atan2(delta.x,delta.y),.12)
			Input.action_press("ahead",pace)
		else:Input.action_release("ahead")
		await process_frame
	release()
	print("REEL_WALK_END ",chapter," at ",game.player.position)

func drive_take(start:Vector2,yaw:float,id:String,caption:String,subtitle:String,n:int,throttle:float)->void:
	reset_mode()
	game.travelling=true
	game.stream.prime(Vector3(start.x,0,start.y),2)
	await frames(4)
	var y:float=game.floor_ray(start)
	if not is_finite(y):
		push_error("Tour staging has no finite floor at "+str(start))
		quit(2)
		return
	game.sedan.position=Vector3(start.x,y+.12,start.y)
	game.sedan.rotation.y=yaw
	game.sedan.velocity=Vector3.ZERO
	game.speed=0.0
	game.planar=Vector3.ZERO
	game.steering=0.0
	game.entered=true
	game.player.hide()
	game.player.collision_layer=0
	game.player.collision_mask=0
	game.player.position=game.sedan.position
	game.camera.position=game.sedan.position-Vector3(sin(yaw)*7,-3.5,cos(yaw)*7)
	game.travelling=false
	await frames(20)
	begin(id,caption,subtitle)
	Input.action_press("ahead",throttle)
	await frames(n)
	print("REEL_DRIVE_END ",id," at ",game.sedan.position)
	end()

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	slate()
	# Preserve the standard models, driver, walk cycle, marine physics and sound.
	game.job=2
	game.destination=-1
	game.traffic.enabled=true
	game.people.enabled=true
	await drive_take(Vector2(58,-22),PI,"sunport","Sunport Harbour","01  /  WORKING QUAY TO THE CITY",205,.66)
	game.traffic.enabled=false
	await position_walk(Vector2(288,-519.2),PI*.5)
	begin("crestview","Crestview Heights","02  /  HILLSIDE FRONTAGES")
	await walk_toward(Vector2(300,-520),173,.67)
	end()
	await drive_take(Vector2(-493,-202.2),PI*.5,"palm","Palm Crossing","03  /  BRIDGE DRIVE",206,.68)
	await position_walk(Vector2(-242,376),-.56)
	game.weather.toggle_night()
	game.weather.next_weather()
	await frames(61)
	begin("saltwick","Saltwick","04  /  OLD MAIN ROAD IN THE RAIN")
	await walk_toward(Vector2(-248,393),234,.66)
	end()
	await position_walk(Vector2(219,418),.94)
	game.iron_recovery.stage=1
	begin("ironhaven","Ironhaven","05  /  FREIGHT YARD")
	await walk_toward(Vector2(226.6,423.6),164,.55)
	end()
	reset_mode()
	game.travelling=true
	game.stream.prime(Vector3(694,0,-466.0),2)
	await frames(5)
	var craft:Node3D=game.marine.boat
	craft.position=Vector3(694,float(game.map.sea)+.10,-466)
	craft.rotation.y=PI*.5
	game.player.position=craft.position+Vector3(0,0,2.0)
	game.travelling=false
	if game.marine.toggle_boat(game.player):
		game.camera.position=craft.position+Vector3(-7,3,0)
		await frames(17)
		begin("water","Basantapur by sea","06  /  SPEEDBOAT APPROACH")
		Input.action_press("ahead",.4)
		await frames(186)
		Input.action_release("ahead")
		Input.action_press("brake")
		await frames(32)
		end()
		game.marine.boat_speed=0.0
		game.marine.toggle_boat(game.player)
	await position_walk(Vector2(848,-547),-2.23)
	begin("basantapur","Basantapur Heritage Island","07  /  COURTS AND TEMPLES")
	await walk_toward(Vector2(830,-558),217,.66)
	end()
	await frames(4)
	quit()
