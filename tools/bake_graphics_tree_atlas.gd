extends SceneTree
## Render the original textured low-detail Tevy assets, not generated trees.
const FAMILIES:=["scots-pine","olive-tree"]
const CELL:=Vector2i(128,256)
const ANGLES:=8
func _initialize()->void:run.call_deferred()

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	var table:Dictionary={}
	var view:=SubViewport.new()
	view.size=CELL
	view.transparent_bg=true
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	root.add_child(view)
	var sky:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.78,.84,.85)
	env.ambient_light_energy=.80
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	sky.environment=env
	view.add_child(sky)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-46,34,0)
	sun.light_energy=.58
	view.add_child(sun)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.current=true
	view.add_child(camera)
	for family:String in FAMILIES:
		var model:Node3D=load("res://assets/"+family+".glb").instantiate()
		view.add_child(model)
		var envelope:=AABB()
		for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if part.mesh==null:continue
			var q:=part.global_transform*part.get_aabb()
			envelope=q if not envelope.has_volume() else envelope.merge(q)
		if not envelope.has_volume():quit(2);return
		var height:=maxf(envelope.size.y*1.10,Vector2(envelope.size.x,envelope.size.z).length()*2.04)
		var target:=Vector3(envelope.get_center().x,envelope.position.y+height*.47,envelope.get_center().z)
		camera.size=height
		var album:=Image.create_empty(CELL.x*ANGLES,CELL.y,false,Image.FORMAT_RGBA8)
		for idx in ANGLES:
			var angle:=idx*TAU/ANGLES
			camera.position=target+Vector3(sin(angle),0,cos(angle))*35.0
			camera.look_at(target)
			for i in 5:await RenderingServer.frame_post_draw
			var set:=view.get_texture().get_image()
			if set.get_format()!=Image.FORMAT_RGBA8:set.convert(Image.FORMAT_RGBA8)
			album.blit_rect(set,Rect2i(Vector2i.ZERO,CELL),Vector2i(CELL.x*idx,0))
		# Fill RGB into transparent edge texels before atlas mipmapping to avoid halos.
		var stem:="res://assets/graphics-tree-lod/"+family
		if album.save_png(stem+".png")!=OK:quit(2);return
		table[family]=[height*.5,height,envelope.size.y,.03]
		model.free()
	var dest:=FileAccess.open("res://assets/graphics-tree-lod/frames.json",FileAccess.WRITE)
	dest.store_string(JSON.stringify(table)+"\n")
	print("TREE ATLAS BAKE ",table)
	quit()
