extends SceneTree

func _initialize()->void:call_deferred("run")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	var sizes:Dictionary={}
	for path in args.slice(1):
		var scene:=load(path) as PackedScene
		if not scene:continue
		var model:=scene.instantiate() as Node3D
		root.add_child(model)
		var box:=AABB()
		for child in model.find_children("*","MeshInstance3D",true,false):
			var a:AABB=child.global_transform*child.get_aabb()
			box=a if not box.has_volume() else box.merge(a)
		sizes[path]=[box.position.x,box.position.y,box.position.z,box.size.x,box.size.y,box.size.z]
		model.free()
	file.store_string(JSON.stringify(sizes))
	file.close()
	quit()
