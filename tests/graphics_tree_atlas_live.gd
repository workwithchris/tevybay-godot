extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["Pinecrest", -49.0,-1233.0])
	game.settings.set_graphics_choice(2)
	var far:Node3D=game.stream.tree_atlas
	if not far or not far.enabled:quit(3);return
	for i in 95:await physics_frame
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var focus:=Vector3(-75.0,69.0,-1125.0)
	game.camera.position=focus
	game.camera.look_at(Vector3(-43,52,-1360))
	var collisions:int= game.stream.find_children("*","CollisionShape3D",true,false).size()
	if not far.switched.is_empty():
		for id:int in far.switched.keys():far.restore(id)
	for node:MultiMeshInstance3D in far.batches.values():node.hide()
	for i in 18:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/Tevy-Trees-Far-Before.jpg",.95)
	far.step(focus,0.0,.2)
	var count:int=far.switched.size()
	var ok:bool=count>0 and count<=80 and far.batches.size()<=2
	var chosen:Node3D
	if count>0:chosen=far.switched.values()[0].get_ref()
	ok=ok and is_instance_valid(chosen) and not chosen.visible
	for i in 18:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/Tevy-Trees-Far-After.jpg",.95)
	if is_instance_valid(chosen):
		far.step(chosen.global_position,0.0,.2)
		ok=ok and chosen.visible and not far.switched.has(chosen.get_instance_id())
	game.settings.set_graphics_choice(0)
	ok=ok and far.switched.is_empty() and game.stream.find_children("*","CollisionShape3D",true,false).size()==collisions
	DirAccess.remove_absolute(game.settings.path)
	print("TREE LOD QA ", "PASS" if ok else "FAIL", "; ",count," far timber views, ",far.batches.size()," batches; full trees restored nearby and no collision changes.")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
