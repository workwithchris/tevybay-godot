extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	var key:=Vector2i(-1,-12)
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics-groundcover.json"))
	var rows:Array=data["-1_-12"]
	var dense:=0
	var center:=Vector3.ZERO
	for i in range(0,rows.size(),4):
		var r:Array=rows[i]
		var p:=Vector3(r[0],r[1],r[2])
		var nearby:=0
		for j:Array in rows:
			if p.distance_squared_to(Vector3(j[0],j[1],j[2]))<44.0:nearby+=1+(2 if int(j[5])==1 else 0)
		if nearby>dense:
			dense=nearby
			center=p
	await game.visit_region(["Pinecrest turf",center.x+key.x*100.0,center.z+key.y*100.0])
	game.settings.set_graphics_choice(2)
	game.set_physics_process(false)
	var cover:RefCounted=game.native_graphics.groundcover
	if cover==null or not cover.active:quit(3);return
	var at:Vector3=game.stream.active[key].to_global(center)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	game.player.hide()
	var spot:=at+Vector3(1.8,2.6,3.5)
	spot.y=maxf(spot.y,game.floor_ray(Vector2(spot.x,spot.z))+1.5)
	game.camera.global_position=spot
	game.camera.look_at(at+Vector3(0,.20,-1.15))
	cover.configure(false)
	for i in 42:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-groundcover-before.jpg",.94)
	cover.configure(true)
	for i in 14:cover.step(at,.7,.16)
	for i in 42:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-groundcover-after.jpg",.94)
	var result:Node3D=cover.mounted.get(key)
	var ok:bool=is_instance_valid(result) and result.get_child_count()==2 and cover.mounted.size()<=5
	var points:=0
	var close_to_ground:=0
	if ok:
		for node:MultiMeshInstance3D in result.get_children():
			points+=node.multimesh.instance_count
			for i in range(0,node.multimesh.instance_count,11):
				var local:=node.multimesh.get_instance_transform(i)
				var b:=local*node.multimesh.mesh.get_aabb()
				var p:=result.to_global(Vector3(local.origin.x,b.position.y,local.origin.z))
				var y:float=game.floor_ray(Vector2(p.x,p.z))
				if is_finite(y) and absf(y-p.y)<.13:close_to_ground+=1
	ok=ok and points==rows.size() and close_to_ground>=ceili(points*.70/11.0)
	game.settings.set_graphics_choice(0)
	ok=ok and cover.mounted.is_empty()
	DirAccess.remove_absolute(game.settings.path)
	print("GROUNDCOVER ", "PASS" if ok else "FAIL",": ",points," instances in two batches; ",close_to_ground," sampled solid contacts; toggle restored")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
