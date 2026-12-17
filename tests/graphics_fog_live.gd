extends SceneTree
var failed:=false
func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
	if ok:return
	failed=true
	push_error("FOG QA: "+what)

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.settings.set_graphics_choice(3)
	await game.visit_region(["Harbour mist",46,19.2])
	game.set_physics_process(false)
	var controller:RefCounted=game.native_graphics.fog_preview
	if controller==null:quit(3);return
	game.weather.index=2
	for i in 24:game.update_harbour_materials()
	var count:=0
	for patch:FogVolume in controller.nearby:
		if is_instance_valid(patch) and patch.visible:count+=1
	check(game.world_env.volumetric_fog_enabled and game.world_env.volumetric_fog_density>.01,"fog is lit locally")
	check(game.world_env.volumetric_fog_length==96.0 and count>0 and count<=3,"bounded volume coverage")
	await RenderingServer.frame_post_draw
	game.weather.index=0
	game.weather.wet=0
	game.weather.night_blend=0
	game.update_harbour_materials()
	check(not game.world_env.volumetric_fog_enabled,"clear day fully disables volume pass")
	game.weather.index=2
	game.update_harbour_materials()
	game.settings.set_graphics_choice(0)
	check(not game.world_env.volumetric_fog_enabled and not controller.active,"Performance restores long-distance-only fog")
	DirAccess.remove_absolute(game.settings.path)
	if not failed:print("FOG QA PASS: ",count," bounded local patches, viewport fog off in clear/Performance")
	quit(2 if failed else 0)
