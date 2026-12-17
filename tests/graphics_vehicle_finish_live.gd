extends SceneTree
var errors:=0
func _initialize()->void:run.call_deferred()
func check(pass_test:bool,detail:String)->void:
	if not pass_test:
		errors+=1
		push_error("VEHICLE FINISH QA: "+detail)

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.settings.set_graphics_choice(2)
	var finish:RefCounted=game.native_graphics.vehicle_finish
	if finish==null:quit(3);return
	game.set_physics_process(false)
	var at:Vector3=game.family_sedan.position
	game.camera.position=at+Vector3(3.1,1.65,3.4)
	game.camera.look_at(at+Vector3.UP*.68)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	finish.configure(false,game.land_vehicles)
	for i in 24:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-material-before.jpg",.94)
	finish.configure(true,game.land_vehicles)
	var surfaces:Array=finish.applied.get(game.family_sedan.get_instance_id(),[])
	check(surfaces.size()>=3,"paint, tyres and glass discovered")
	var paint:StandardMaterial3D
	var tyres:StandardMaterial3D
	for row:Array in surfaces:
		var instance:MeshInstance3D=row[0].get_ref()
		var m:StandardMaterial3D=instance.get_surface_override_material(row[1])
		var original:StandardMaterial3D=instance.mesh.surface_get_material(row[1])
		check(m!=original and m.albedo_texture==original.albedo_texture,"copy preserves imported atlas")
		if m.resource_name.to_lower() in finish.PAINT_NAMES:paint=m
		if m.resource_name.to_lower() in finish.TYRE_NAMES:tyres=m
	check(paint!=null and paint.clearcoat_enabled and tyres!=null,"clearcoat applied only to intended paint")
	if paint and tyres:
		if "--graphics-detail-qa" in OS.get_cmdline_user_args():
			check(paint.detail_enabled and paint.detail_normal!=null and paint.detail_albedo!=null and paint.uv2_triplanar,"microflake overlay keeps base atlas")
			check(not tyres.detail_enabled,"paint texture does not spill onto tyres")
		var dry:=paint.clearcoat_roughness
		finish.update(1.0)
		check(paint.clearcoat_roughness<dry and tyres.roughness<.8,"wet response")
	for i in 24:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-material-after.jpg",.94)
	game.settings.set_graphics_choice(0)
	check(not finish.enabled and finish.applied.is_empty(),"Performance restores each base material")
	for row:Array in surfaces:
		var instance:MeshInstance3D=row[0].get_ref()
		check(instance.get_surface_override_material(row[1])==row[2],"each surface restored")
	DirAccess.remove_absolute(game.settings.path)
	if errors==0:print("VEHICLE FINISH QA PASS: ",surfaces.size()," sedan surface overrides; wet/dry and restore")
	game.queue_free()
	await process_frame
	quit(2 if errors else 0)
