extends SceneTree

var game:Node3D
var controller:Node3D
var classic:bool="--classic-streets" in OS.get_cmdline_user_args()
var view_name:String="Civic" if "--civic-shot" in OS.get_cmdline_user_args() else "Sunport"

func _initialize()->void:
	call_deferred("capture")

func require(result:bool,message:String)->bool:
	if not result:
		push_error(message)
		quit(2)
	return result

func light_count()->int:
	var n:=0
	for light in controller.slots:
		if light.visible:n+=1
	return n

func capture()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	controller=game.art.street_lights
	game.traffic.enabled=false
	game.people.enabled=false
	if game.sounds:game.sounds.process_mode=Node.PROCESS_MODE_DISABLED
	var civic:bool=view_name=="Civic"
	var origin:=Vector3(65.6,.12,-191.0) if civic else Vector3(66.2,.12,-33.0)
	game.stream.prime(origin,2)
	game.player.position=origin
	game.player.hide()
	game.weather.next_weather()
	game.weather.toggle_night()
	for i in 120: await physics_frame
	if not classic:
		if not require(controller!=null and controller.slots.size()==5,"pool not initialized"):return
		if not require(light_count()>0 and light_count()<=5,"night lighting missing"):return
		if not require(game.art.facade_count>=16,"exterior material names did not match"):return
		var total:=0
		for records in controller.cells.values():total+=records.size()
		if not require(total==546,"exported fixture count changed"):return
		print("STREET LIGHTS ",view_name,": ",light_count()," active of ",total," surveyed; sources ",
			controller.resident_ids,"; LEDs ",game.art.lamp_material!=null,"; shop emissive surfaces ",game.art.fixture_emission.size(),"; matched exterior materials ",game.art.facade_count)
	if DisplayServer.get_name()!="headless":
		game.label.get_parent().get_parent().hide()
		game.set_physics_process(false)
		game.set_process(false)
		game.camera.position=origin+Vector3(.8,1.80,3.2)
		game.camera.look_at(origin+Vector3(-2.1,2.6,-32))
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		var name_tail:="before" if classic else "after"
		var path:="/tmp/Tevy-%s-street-%s.jpg" % [view_name,name_tail]
		if not require(shot.save_jpg(path,.92)==OK,"could not save capture"):return
		print("STREET CAPTURE ",view_name," ",name_tail," ",shot.get_size())
	if not classic:
		var old:Array=controller.resident_ids.duplicate()
		var far:=origin+Vector3(0,0,-180)
		for i in 48:controller.step(1.0/60.0,far,true)
		if not require(controller.resident_ids!=old and light_count()<=5,"fixture handoff failed"):return
		for i in 48:controller.step(1.0/60.0,far,false)
		if not require(light_count()==0,"day pool remained active"):return
		print("STREET POOL PASS: handoff and daylight shutoff")
	game.queue_free()
	await process_frame
	quit(0)
