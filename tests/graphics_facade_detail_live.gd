extends SceneTree
var errors:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,detail:String)->void:
	if not ok:
		errors+=1
		push_error("FACADE DETAIL QA: "+detail)
func frame_save(name:String)->void:
	for i in 24:await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg("/tmp/tevy-facade-"+name+".jpg",.94)==OK,"save capture")

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["Office approach",158.0,-344.0])
	game.settings.set_graphics_choice(2)
	game.set_physics_process(false)
	for layer:Node in game.get_children():
		if layer is CanvasLayer:layer.hide()
	var target:MeshInstance3D
	var wall:StandardMaterial3D
	var nearest:=INF
	for node:MeshInstance3D in game.stream.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null:continue
		var distance:=node.global_position.distance_to(game.player.position)
		if distance>=nearest:continue
		for i in node.mesh.get_surface_count():
			var m:=node.get_active_material(i) as StandardMaterial3D
			if m!=null and m.resource_name=="clad_harbour-office":
				wall=m
				target=node
				nearest=distance
				break
	if not target or not wall:
		push_error("Surveyed office cladding not streamed")
		quit(3)
		return
	var box:=target.global_transform*target.get_aabb()
	var pos:=box.get_center()
	var step_in:=Vector3(box.position.x-4.6,box.position.y+1.9,box.position.z-3.2)
	game.camera.position=step_in
	game.camera.look_at(Vector3(pos.x,box.position.y+1.8,pos.z))
	game.camera.fov=52.0
	var texture:=wall.albedo_texture
	var uv:=wall.uv1_scale
	check(wall.detail_enabled,"live cladding uses the preview")
	game.art.configure_facade_detail(false)
	check(not wall.detail_enabled,"off restores original")
	await frame_save("before")
	game.art.configure_facade_detail(true)
	check(wall.detail_enabled and wall.detail_normal!=null and wall.uv2_triplanar,"shared triplanar microdetail")
	check(wall.albedo_texture==texture and wall.uv1_scale==uv,"no source atlas or UV1 edits")
	await frame_save("after")
	var bytes:=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	game.settings.set_graphics_choice(0)
	check(not wall.detail_enabled and not wall.uv2_triplanar and wall.detail_normal==null,"Performance restores original slots")
	DirAccess.remove_absolute(game.settings.path)
	print("FACADE DETAIL QA ", "PASS" if errors==0 else "FAIL", "; ", game.art.facade_detail_targets.size(), " allowlisted materials; texture counter bytes: ",bytes,"; camera: ",step_in)
	game.queue_free()
	await process_frame
	quit(0 if errors==0 else 2)
