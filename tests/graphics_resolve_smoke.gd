extends SceneTree
const Prefs:=preload("res://native_settings.gd")
const Resolve:=preload("res://render_resolve.gd")
var bad:=false

func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
	if not ok:
		bad=true
		push_error("RESOLVE FAIL: "+what)

func run()->void:
	var path:="/tmp/tevy-resolve-settings-%d.cfg" % OS.get_process_id()
	var legacy:=ConfigFile.new()
	legacy.set_value("graphics","render_choice",1)
	legacy.set_value("graphics","profile",2)
	check(legacy.save(path)==OK,"write temporary legacy config")
	var first:=Prefs.new()
	root.add_child(first)
	first.configure(path,true)
	check(first.render_choice==1 and is_equal_approx(root.scaling_3d_scale,.85),"legacy 85%")
	var supported:=Resolve.options()
	for choice in supported:
		first.set_render_choice(choice)
		check(is_equal_approx(root.scaling_3d_scale,Resolve.SCALES[choice]),"correct scale %d" % choice)
		if choice>=3:
			check(not root.use_taa and root.screen_space_aa==Viewport.SCREEN_SPACE_AA_DISABLED,"no double AA %d" % choice)
	for preset in range(4):
		first.set_graphics_choice(preset)
		check(first.graphics_choice==preset,"select preset %d" % preset)
	var second:=Prefs.new()
	root.add_child(second)
	second.configure(path,true)
	check(second.render_choice==supported[-1] and second.graphics_choice==3,"Cinematic and view settings round trip")
	if not supported.has(5):
		second.set_render_choice(5)
		check(second.render_choice==(3 if supported.has(3) else 0),"unsupported MetalFX fallback")
	DirAccess.remove_absolute(path)
	if not bad:print("RESOLVE PASS: legacy, available modes, AA, persistence, fallback ",supported)
	quit(2 if bad else 0)
