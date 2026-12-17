extends SceneTree
var failed:=false

func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	if ok:return
	failed=true
	push_error("WEAR QA: "+label)

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.settings.set_graphics_choice(3)
	await game.visit_region(["Civic ground test",64,-94])
	if not game.native_graphics.street_wear:quit(2);return
	var before:float=game.floor_ray(Vector2(64,-102.6))
	for i in 110:await physics_frame
	var preview:Node3D=game.native_graphics.street_wear
	var count:int=preview.mounted.size()
	check(count>=15 and count<=96 and game.stream.finish_wear_macro,"bounded Civic wear residency and macro detail")
	for item:Decal in preview.mounted.values():check(item.cull_mask==1<<12 and item.texture_albedo!=null,"ground-only decal")
	for child:Node in game.sedan.find_children("*","MeshInstance3D",true,false):
		check((child.layers&(1<<12))==0,"vehicles excluded from decal receivers")
	check(is_equal_approx(before,float(game.floor_ray(Vector2(64,-102.6)))),"road collision unchanged")
	game.settings.set_graphics_choice(0)
	check(preview.mounted.is_empty() and not game.stream.finish_wear_macro,"Performance removes preview effects")
	DirAccess.remove_absolute(game.settings.path)
	if not failed:print("WEAR QA PASS: ",count," local ground decals, intact road collision")
	quit(2 if failed else 0)
