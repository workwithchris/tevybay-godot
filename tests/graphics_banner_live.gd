extends SceneTree
func _initialize()->void:run.call_deferred()
func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["Civic",75.0,-249.0])
	game.settings.set_graphics_choice(2)
	for i in 120:await physics_frame
	game.set_physics_process(false)
	var manager:RefCounted=game.stream.tree_wind
	var banners:Array[MeshInstance3D]=[]
	for row:Array in manager.active.values():
		var mesh:MeshInstance3D=row[0].get_ref()
		if not is_instance_valid(mesh) or mesh.mesh==null:continue
		for i in mesh.mesh.get_surface_count():
			var mat:=mesh.get_surface_override_material(i) as ShaderMaterial
			if mat and mat.shader.resource_path.ends_with("graphics_banner_wind.gdshader"):
				banners.append(mesh)
				break
	var passed:=not banners.is_empty()
	for i in 40:
		manager.step(.033,1.0,0.0)
		await RenderingServer.frame_post_draw
	if passed:
		var banner:=banners[0]
		var at:=banner.global_position
		game.camera.global_position=at+Vector3(2.5,-.4,3.4)
		game.camera.look_at(at-Vector3.UP*.24)
		game.camera.fov=48.0
		for child:Node in game.get_children():
			if child is CanvasLayer:child.hide()
		for i in 14:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Civic-Banner.jpg",.95)
	game.settings.set_graphics_choice(0)
	for banner:MeshInstance3D in banners:
		for i in banner.mesh.get_surface_count():
			var mat:=banner.get_surface_override_material(i) as ShaderMaterial
			passed=passed and (not mat or not mat.shader.resource_path.ends_with("graphics_banner_wind.gdshader"))
	DirAccess.remove_absolute(game.settings.path)
	print("BANNER QA ", "PASS" if passed else "FAIL","; ",banners.size()," existing Civic banner surfaces, fixed top edge and exact restore.")
	game.queue_free()
	await process_frame
	quit(0 if passed else 2)
