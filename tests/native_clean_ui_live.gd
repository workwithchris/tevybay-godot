extends SceneTree
## godot --path . --script tests/native_clean_ui_live.gd -- --qa-graphics
var bad:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	if ok:return
	bad=true
	push_error("CLEAN UI QA: "+what)
func frames(n:int)->void:
	for i in n:await process_frame
func keyboard(key:int)->void:
	var e:=InputEventKey.new()
	e.keycode=key
	e.physical_keycode=key
	e.pressed=true
	Input.parse_input_event(e)
	await physics_frame
	await process_frame
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await physics_frame
	await process_frame
func capture(tag:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames(6)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg("/tmp/Tevy-Clean-UI-"+tag+".jpg",.94)==OK,"capture "+tag)
func run()->void:
	if "--qa-graphics" not in OS.get_cmdline_user_args():quit(3);return
	DirAccess.remove_absolute("/tmp/tevy-settings-%d.cfg" % OS.get_process_id())
	check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))==OK,"load main scene")
	await frames(6)
	var title:=current_scene
	if not title or not title.get("play_button"):check(false,"main menu loaded");quit(2);return
	await capture("01-Title")
	await keyboard(KEY_DOWN)
	check(root.gui_get_focus_owner()!=title.play_button,"keyboard navigation on title")
	await keyboard(KEY_ENTER)
	check(title.prefs.visible,"open title settings with keyboard")
	title.prefs.set_render_choice(1)
	await keyboard(KEY_ESCAPE)
	check(not title.prefs.visible,"back to title settings")
	await keyboard(KEY_ENTER)
	await frames(16)
	var w:=current_scene as Node3D
	if not w or not w.get("pause_menu"):check(false,"Play leads to real world");quit(2);return
	var limit:=Time.get_ticks_msec()+38000
	while w.warming and Time.get_ticks_msec()<limit:await process_frame
	check(not w.warming,"warm scene became playable")
	check(w.settings.render_choice==1 and is_equal_approx(root.scaling_3d_scale,.85),"title preference persists into world")
	await keyboard(KEY_ESCAPE)
	check(paused and w.pause_menu.tab==0 and not w.game_hud.visible,"Esc pauses and hides gameplay HUD")
	var at:Vector3=w.player.position
	Input.action_press("ahead")
	await frames(6)
	Input.action_release("ahead")
	check(w.player.position.is_equal_approx(at),"movement is frozen while paused")
	await capture("02-Pause")
	w.pause_menu.show_tab(2)
	check(w.settings.visible and paused,"pause Settings tab")
	await keyboard(KEY_LEFT)
	check(w.settings.graphics_choice==1,"keyboard arrows update graphics preset")
	w.settings.set_graphics_choice(2)
	w.settings.set_render_choice(2)
	await capture("03-Settings")
	await keyboard(KEY_ESCAPE)
	check(w.pause_menu.tab==0 and paused and not w.settings.visible,"settings back returns to pause")
	w.pause_menu.show_tab(1)
	check(w.atlas.visible and paused,"map tab opens the atlas")
	w.atlas.arrival_index=0
	for i in w.atlas.arrivals.size():
		if str(w.atlas.arrivals[i][0]).contains("Kumari Ghar"):w.atlas.arrival_index=i;break
	await keyboard(KEY_G)
	check(not w.atlas.visible and not paused and w.nav_extra.size()>=3 and str(w.nav_extra[0]).contains("Kumari Ghar"),"G sets atlas waypoint and resumes")
	w.job=2
	await w.visit_region(["Basantapur for HUD",809.0,-463.5])
	await frames(28)
	check(w.hud_map.visible and not w.hud_map.target.is_finite(),"no waypoint marker after travel clears route")
	await keyboard(KEY_M)
	check(w.atlas.visible and paused,"M opens map directly")
	for i in w.atlas.arrivals.size():
		if str(w.atlas.arrivals[i][0]).contains("Kumari Ghar"):w.atlas.arrival_index=i;break
	await keyboard(KEY_G)
	await frames(20)
	check(w.hud_map.target.is_finite(),"real waypoint appears on the minimap")
	var p:Vector3=w.player.position
	w.set_physics_process(false)
	w.hint.hide()
	w.camera.position=p+Vector3(-4.8,2.8,2.2)
	w.camera.look_at(p+Vector3(20,.1,-8))
	await capture("04-HUD")
	w.set_physics_process(true)
	await keyboard(KEY_G)
	check(w.settings.visible and paused,"G opens settings directly")
	w.settings.show_section(1)
	w.settings.set_volume(70)
	await keyboard(KEY_ESCAPE)
	check(w.pause_menu.tab==-1 and not paused and not w.settings.visible,"direct settings resume")
	w.pause_menu.show_tab(0)
	w.pause_menu.confirm_exit()
	check(w.pause_menu.confirm.visible,"Return to title asks first")
	w.pause_menu.confirm.hide()
	w.pause_menu.return_to_title()
	await frames(6)
	check(current_scene and current_scene.get("prefs") and current_scene.prefs.volume==70,"settings persist after returning to title")
	if current_scene and current_scene.get("prefs"):DirAccess.remove_absolute(current_scene.prefs.path)
	if not bad:print("CLEAN UI PASS: main launch, keyboard navigation, pause freeze, map waypoint, saved settings and HUD")
	quit(2 if bad else 0)
