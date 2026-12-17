extends SceneTree
var game:Node3D
var bad:=false
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->void:
	if ok:return
	bad=true
	push_error("CIVIC STREET "+label)
func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	game.job=2
	game.destination=-1
	await game.visit_region(["Civic frontage",70.95,-129.0])
	var sector:Node3D=game.stream.active.get(Vector2i(0,-2))
	var shop:Node3D=sector.get_node("town-noodle-shop_2222")
	var before:bool="--frontage-original" in OS.get_cmdline_user_args()
	need(shop.get_child(0).scene_file_path.ends_with("noodle-shop.glb" if before else "corner-shop-block.glb"),"expected variant")
	need(sector.get_node("town-noodle-shop_2219").get_child(0).scene_file_path.ends_with("noodle-shop.glb"),"neighbour retained")
	var geometry:AABB=shop.global_transform*game.bounds_of(shop)
	need(geometry.position.x>75.0,"building setback clears pavement")
	var center:=geometry.get_center()
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(72,1,center.z),Vector3(center.x,1,center.z),1,[game.player.get_rid(),game.sedan.get_rid()])
	var hit:=game.get_world_3d().direct_space_state.intersect_ray(ray)
	need(not hit.is_empty() and hit.collider.get_parent()==shop and hit.position.x>75.0,"facade collision stays on its parcel")
	if DisplayServer.get_name()!="headless":
		game.set_physics_process(false)
		for n:Node in game.get_children():
			if n is CanvasLayer:n.hide()
		game.camera.position=Vector3(69.1,2.5,-120.5)
		game.camera.look_at(Vector3(81.0,4.0,-141.0))
		for i in 62:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Civic-Frontage-"+("Before" if before else "After")+".jpg",.94)
		game.set_physics_process(true)
	var path:Array[Vector2]=[Vector2(70.95,-137),Vector2(70.95,-154),Vector2(70.95,-172)]
	need(await game.smoke_walk(path),"continuous walk past both buildings")
	print("CIVIC STREET ", "PASS" if not bad else "FAIL",": frontage and collision set back %.2f m on X" % geometry.position.x)
	quit(2 if bad else 0)
