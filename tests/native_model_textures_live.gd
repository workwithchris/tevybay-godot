extends SceneTree
## godot --path . --windowed --resolution 1280x720 --script tests/native_model_textures_live.gd -- --qa-graphics
var game:Node3D
var failed:=false

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:return
	push_error("MODEL TEXTURE FAIL: "+label)
	failed=true

func find_material(node:Node,fragment:String)->StandardMaterial3D:
	for mesh:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:continue
		for i in mesh.mesh.get_surface_count():
			var m:=mesh.get_active_material(i) as StandardMaterial3D
			if m and m.albedo_texture and fragment in m.albedo_texture.resource_path:return m
	return null

func settle_hd(loader:Node)->void:
	var cutoff:=Time.get_ticks_msec()+25000
	while not (loader.meshes.is_empty() and loader.jobs.is_empty()) and Time.get_ticks_msec()<cutoff:await process_frame
	for _i in 30:await process_frame
	check(loader.meshes.is_empty() and loader.jobs.is_empty(),"streamer finished")

func capture(label:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg("/tmp/tevy-model-texture-"+label+".jpg",.95)==OK,"capture "+label)

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var cutoff:=Time.get_ticks_msec()+120000
	while game.warming and Time.get_ticks_msec()<cutoff:await process_frame
	if game.warming or not game.native_graphics:quit(3);return
	await game.visit_region(["Sunport corner storefront",39.0,-12.9])
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280,720))
	game.settings.set_graphics_choice(1)
	game.settings.set_render_choice(2)
	var loader:Node=game.native_graphics.model_textures
	var player:=find_material(game.player,"astronaut_astronaut_color")
	var sedan:=find_material(game.sedan,"family-sedan_body_paint")
	var shop:=find_material(game.stream,"corner-shop-block_corner_far_color")
	if not player or not sedan or not shop:
		push_error("MODEL TEXTURE FAIL: expected visible originals not found")
		quit(2)
		return
	var originals:=[player.albedo_texture,sedan.albedo_texture,shop.albedo_texture]
	var original_collision:float=game.floor_ray(Vector2(39,-12.9))
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	game.camera.position=Vector3(45.5,3.6,-7.2)
	game.camera.look_at(Vector3(39,2.6,-21.1))
	for i in 36:await process_frame
	await capture("Standard")
	game.settings.set_graphics_choice(2)
	await settle_hd(loader)
	check(player.albedo_texture.get_width()==2048,"2K astronaut source")
	check(sedan.albedo_texture.get_width()==2048,"2K sedan body source")
	check(shop.albedo_texture.get_width()==1024,"1K corner shop source")
	check(shop.normal_texture.resource_path.begins_with("res://assets/model_hd/"),"shop surface detail map")
	check(shop.emission_texture.resource_path.begins_with("res://assets/model_hd/"),"shop night-light map")
	check(is_equal_approx(game.floor_ray(Vector2(39,-12.9)),original_collision),"collision height unchanged")
	print("MODEL TEXTURES: player ",player.albedo_texture.get_size()," sedan ",sedan.albedo_texture.get_size()," shop ",shop.albedo_texture.get_size()," active maps ",loader.source_paths.size())
	await capture("Ultra")
	game.settings.set_graphics_choice(1)
	check(player.albedo_texture==originals[0] and sedan.albedo_texture==originals[1] and shop.albedo_texture==originals[2],"High restores original maps")
	game.settings.set_graphics_choice(2)
	await settle_hd(loader)
	check(shop.albedo_texture.get_width()==1024,"Ultra swaps maps back in")
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(game.settings.path)
	if not failed:print("MODEL TEXTURES PASS: store/player/car, texture channel bindings, collision and preset round trip")
	quit(2 if failed else 0)
