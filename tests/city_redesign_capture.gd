extends SceneTree

const VIEWS=[
	["Civic",Vector3(65.6,.12,-191.0),Vector3(68.5,2.38,-188.0),Vector3(56,3.7,-235)],
	["Crestview",Vector3(327,16,-514),Vector3(328,17.8,-515),Vector3(292,19.2,-535)],
	["Sunport",Vector3(2,0,3.2),Vector3(2,2.25,4.2),Vector3(21,3.4,-32)],
]
const OUTER_VIEWS=[
	["Eastside",Vector3(382,19,-663),Vector3(388,22,-679),Vector3(383.61,20,-660.325)],
	["Palm",Vector3(-626,13,233),Vector3(-609,16,231),Vector3(-629.612,14,239.755)],
	["Pinecrest",Vector3(-166,60,-1140),Vector3(-159,62,-1136),Vector3(-175.679,61,-1141.609)],
]
const ISLAND_VIEWS=[
	["Saltwick-Old-Road",Vector3(-244,3,379),Vector3(-242,4.5,376),Vector3(-256,4.5,393)],
	["Ironhaven-Foundry",Vector3(217,3,414),Vector3(219,5,418),Vector3(251,5,430)],
	["Basantapur-Square",Vector3(852,3,-533),Vector3(848,5,-547),Vector3(816,6,-570)],
]
const FOLIAGE_VIEWS=[
	["Basantapur-Tevy-Groves",Vector3(775,3,-490),Vector3(762,5,-476),Vector3(804,7,-510)],
	["Basantapur-Tevy-Courts",Vector3(830,3,-503),Vector3(819,5,-507),Vector3(860,7,-510)],
]
const LIGHTHOUSE_VIEWS=[
	["Lighthouse-Workshop",Vector3(753,6,45),Vector3(751,7,42),Vector3(766,6.5,46)],
	["Lighthouse-Village",Vector3(758,9,250),Vector3(757,10,251),Vector3(779,11,248)],
]
const PALM_WALKS=[
	["Palm-Frontage",Vector3(-599.0,9.6,218.0),Vector3(-598.7,11.4,217.9),Vector3(-610.2,10.5,221.0)],
]
var game:Node3D

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var opts:=OS.get_cmdline_user_args()
	var label_text:="Before" if "--city-original" in opts else ("Footings" if ("--palm-only" in opts or "--walk-shots" in opts) else "After")
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	if game.sounds:game.sounds.process_mode=Node.PROCESS_MODE_DISABLED
	game.player.hide()
	game.label.get_parent().get_parent().hide()
	var wanted:Array=[OUTER_VIEWS[1]] if "--palm-only" in opts else (OUTER_VIEWS if "--outer-views" in opts else VIEWS)
	
	if "--ridge-only" in opts:
		wanted=[OUTER_VIEWS[0],OUTER_VIEWS[2]]
		label_text="Footings"
	if "--walk-shots" in opts:wanted=PALM_WALKS
	if "--lighthouse-only" in opts:wanted=LIGHTHOUSE_VIEWS
	if "--island-pass" in opts:wanted=ISLAND_VIEWS
	if "--foliage-pass" in opts:wanted=FOLIAGE_VIEWS
	for slot in wanted:
		game.set_physics_process(true)
		game.weather.index=0
		if game.weather.night:game.weather.toggle_night()
		game.weather.rain.emitting=false
		game.weather.wet=0.0
		var p:Vector3=slot[1]
		game.stream.prime(p,2)
		game.player.position=p
		for i in 75:await physics_frame
		var y:float=game.floor_ray(Vector2(slot[2].x,slot[2].z))
		var camera_at:Vector3=slot[2]
		if is_finite(y) and (slot[0]=="Crestview" or "--outer-views" in opts or "--palm-only" in opts or "--walk-shots" in opts or "--ridge-only" in opts or "--lighthouse-only" in opts or "--island-pass" in opts or "--foliage-pass" in opts):camera_at.y=y+2.2
		game.set_physics_process(false)
		game.player.hide()
		game.camera.position=camera_at
		game.camera.look_at(slot[3])
		await RenderingServer.frame_post_draw
		var name_day:="/tmp/Tevy-City-%s-%s-Day.jpg" % [slot[0],label_text]
		if root.get_texture().get_image().save_jpg(name_day,.93)!=OK:quit(2);return
		game.set_physics_process(true)
		game.weather.toggle_night()
		game.weather.next_weather()
		for i in 145:await physics_frame
		game.set_physics_process(false)
		game.player.hide()
		game.camera.position=camera_at
		game.camera.look_at(slot[3])
		await RenderingServer.frame_post_draw
		var name_rain:="/tmp/Tevy-City-%s-%s-Night.jpg" % [slot[0],label_text]
		if root.get_texture().get_image().save_jpg(name_rain,.93)!=OK:quit(2);return
		print("CITY VIEW ",slot[0]," ",camera_at," floor ",y)
	game.queue_free()
	await process_frame
	quit(0)
