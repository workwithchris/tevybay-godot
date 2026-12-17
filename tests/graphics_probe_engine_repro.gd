extends SceneTree
## Standalone fixture. Run in a real Forward+ window, with and without --probe.
## A texture warning at shutdown is an engine diagnostic, not asserted by this test.
func _initialize()->void:run.call_deferred()
func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	var args:=OS.get_cmdline_user_args()
	var scene:=Node3D.new()
	root.add_child(scene)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=BoxMesh.new()
	scene.add_child(mesh)
	var cam:=Camera3D.new()
	cam.position=Vector3(0,2,4)
	scene.add_child(cam)
	cam.look_at(Vector3.ZERO)
	var light:=DirectionalLight3D.new()
	scene.add_child(light)
	if "--probe" in args:
		var probe:=ReflectionProbe.new()
		probe.update_mode=ReflectionProbe.UPDATE_ONCE
		scene.add_child(probe)
	for i in 35:await RenderingServer.frame_post_draw
	scene.queue_free()
	for i in 12:await RenderingServer.frame_post_draw
	print("PROBE MINIMAL COMPLETE: ",args)
	quit()
