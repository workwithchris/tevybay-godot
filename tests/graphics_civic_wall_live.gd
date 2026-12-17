extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	await game.visit_region(["Civic shop",74.15,-135.45])
	game.settings.set_graphics_choice(2)
	var stream:Node3D=game.stream
	var fx:RefCounted=stream.wall_wear
	var area:Node3D=stream.active.get(Vector2i(0,-2))
	if not fx or not area or fx.mounts.size()!=2:quit(3);return
	game.set_physics_process(false)
	for item:Node in game.get_children():
		if item is CanvasLayer:item.hide()
	game.camera.global_position=Vector3(74.6,.86,-136.7)
	game.camera.look_at(Vector3(77.65,.50,-136.15))
	game.camera.fov=60.0
	var hit_total:=area.find_children("*","CollisionShape3D",true,false).size()
	stream.set_wall_wear(false)
	for i in 30:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-wall-wear-before.jpg",.95)
	stream.set_wall_wear(true)
	var ok:bool=fx.mounts.size()==2 and fx.receivers.size()>0
	for patch:Decal in fx.mounts:
		ok=ok and patch.cull_mask==fx.LAYER and patch.global_basis.y.dot(Vector3.LEFT)>.99
	var body:int=game.family_sedan.find_children("*","MeshInstance3D",true,false).size()
	for mesh:MeshInstance3D in game.family_sedan.find_children("*","MeshInstance3D",true,false):
		ok=ok and (mesh.layers&fx.LAYER)==0
	for i in 30:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-wall-wear-after.jpg",.95)
	game.settings.set_graphics_choice(0)
	ok=ok and fx.mounts.is_empty() and fx.receivers.is_empty() and area.find_children("*","CollisionShape3D",true,false).size()==hit_total
	DirAccess.remove_absolute(game.settings.path)
	print("WALL WEAR ","PASS" if ok else "FAIL",": two base-level patches, excluded ",body," vehicle surfaces, original colliders kept")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
