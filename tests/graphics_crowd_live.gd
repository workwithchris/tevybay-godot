extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["Civic", 75.0,-249.0])
	game.settings.set_graphics_choice(2)
	var manager:Node3D=game.people.far_crowd
	if not manager or not manager.enabled:quit(2);return
	for i in range(155):await physics_frame
	var before:Dictionary=manager.visible_walkers.duplicate()
	var movers:=0
	for i in range(30):await physics_frame
	for id:String in manager.visible_walkers:
		var pos:Vector3=manager.visible_walkers[id]
		if before.has(id) and pos.distance_to(before[id])>.08:movers+=1
	var rigs:int=game.people.active.size()
	var count:int=manager.visible_walkers.size()
	var no_dupe:=true
	for p in game.people.active:no_dupe=no_dupe and not manager.visible_walkers.has(p.id)
	var groups:=0
	var total_slots:=0
	for fleet:MultiMeshInstance3D in manager.loaded.values():
		if fleet.visible:
			groups+=1
			total_slots+=fleet.multimesh.visible_instance_count
	var okay:bool=count>1 and count<=32 and movers>0 and groups<=4 and no_dupe and count==total_slots
	game.set_physics_process(false)
	var camera:Camera3D=game.camera
	var eye:Vector3=game.player.position
	var distant_center:=Vector3.ZERO
	for point:Vector3 in manager.visible_walkers.values():distant_center+=point
	camera.position=eye+Vector3(0,4.8,2)
	if count>0:camera.look_at(distant_center/float(count)+Vector3.UP*.8)
	camera.fov=47.0
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	for i in range(18):await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/Tevy-Civic-Distant-Crowd.jpg",.95)
	game.settings.set_graphics_choice(0)
	okay=okay and not manager.enabled and manager.visible_walkers.is_empty() and game.people.active.size()==rigs
	DirAccess.remove_absolute(game.settings.path)
	print("CROWD QA ", "PASS" if okay else "FAIL", "; ",count," far walkers/ ",groups," instancing groups, ",movers," moved, ",rigs," unchanged nearby rigs.")
	game.queue_free()
	await process_frame
	quit(0 if okay else 2)
