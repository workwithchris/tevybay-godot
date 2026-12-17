extends SceneTree
var failed:=false
func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	if ok:return
	failed=true
	push_error("GRADE FAIL: "+label)

func luma(view:Viewport)->float:
	var img:=view.get_texture().get_image()
	var s:=img.get_size()
	var sum:=0.0
	for y in 7:
		for x in 11:
			var c:=img.get_pixel(int((.18+x*.064)*s.x),int((.18+y*.09)*s.y))
			sum+=c.get_luminance()
	return sum/77.0

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	if not game.native_graphics:quit(3);return
	game.settings.set_graphics_choice(3)
	var fx:RefCounted=game.native_graphics.grade
	var args:=OS.get_cmdline_user_args()
	if "--graphics-grade-disabled" in args:
		check(fx==null or not fx.active,"disable override")
		quit(2 if failed else 0)
		return
	check(fx!=null and fx.active and game.camera.attributes.auto_exposure_enabled,"Cinematic uses auto exposure")
	if failed:quit(2);return
	await game.visit_region(["Food Row", -18.0,-11.0])
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var focus:Vector3=game.player.position
	var grade_results:Array[String]=[]
	for state in [[0,0.0,0.0,"day"],[0,.34,0.0,"dusk"],[0,1.0,0.0,"night"],[1,1.0,1.0,"storm"]]:
		game.weather.index=state[0]
		game.weather.night_blend=state[1]
		game.weather.wet=state[2]
		game.update_harbour_materials()
		var lut:=game.world_env.adjustment_color_correction as Texture3D
		check(lut!=null and lut.get_width()==32 and lut.get_depth()==32 and fx.current==state[3],"state "+String(state[3]))
		grade_results.append(fx.current)
		game.camera.position=focus+Vector3(0,2.0,0)
		game.camera.look_at(game.camera.position+Vector3(-.9,-.15,.32))
		for i in 18:
			game.weather.update(.09,focus)
			game.weather.night_blend=state[1]
			game.weather.wet=state[2]
			game.art.step(.09)
			game.update_harbour_materials()
			await RenderingServer.frame_post_draw
	for i in 110:await RenderingServer.frame_post_draw
	var a:=luma(root)
	for i in 35:await RenderingServer.frame_post_draw
	var b:=luma(root)
	check(absf(a-b)<.08,"fixed rainy-night view settles without large luminance drift")
	game.settings.set_graphics_choice(0)
	check(not fx.active and game.camera.attributes==null and game.world_env.adjustment_color_correction==null,"Performance restores original camera and grade")
	print("GRADE RESULT ",grade_results,", settled luma ",a," -> ",b)
	DirAccess.remove_absolute(game.settings.path)
	quit(2 if failed else 0)
