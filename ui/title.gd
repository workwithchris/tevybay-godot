extends Control
const UI_STYLE=preload("res://ui/menu_skin.gd")
const GAME:="res://sunport.tscn"
var options:Control
var prefs:Control
var play_button:Button

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	for flag in ["--smoke","--qa-standalone","--qa-first-job","--fleet-mobility-qa","--qa-twowheel","--qa-fleet-plane","--qa-fleet-water","--profile-sunport","--pilot","--skip-title","--render-evidence"]:
		if flag in args:
			get_tree().change_scene_to_file.call_deferred(GAME)
			return
	theme=UI_STYLE.theme()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var backdrop:=TextureRect.new()
	backdrop.texture=load("res://ui/civic-night.jpg")
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var veil:=ColorRect.new()
	veil.material=ShaderMaterial.new()
	veil.material.shader=preload("res://ui/menu_shade.gdshader")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	options=Control.new()
	options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(options)
	UI_STYLE.heading(options,"TEVY BAY",92,Vector2(53,150))
	UI_STYLE.caption(options,"D O W N H I L L",17,Vector2(64,275),UI_STYLE.GOLD)
	play_button=UI_STYLE.button(options,"Play",play,Vector2(54,377),Vector2(300,46))
	UI_STYLE.button(options,"Settings",show_settings,Vector2(54,429),Vector2(300,46))
	UI_STYLE.button(options,"Quit",func():get_tree().quit(),Vector2(54,481),Vector2(300,46))
	var guide:=UI_STYLE.caption(options,"↑ ↓  Navigate     Enter  Select",15,Vector2.ZERO,UI_STYLE.MUTED)
	guide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	guide.offset_left=-260
	guide.offset_top=-48
	prefs=preload("res://native_settings.gd").new()
	add_child(prefs)
	prefs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var path:String="user://tevy_native_settings.cfg"
	if "--qa-graphics" in args:path="/tmp/tevy-settings-%d.cfg" % OS.get_process_id()
	prefs.configure(path,RenderingServer.get_current_rendering_method()=="forward_plus")
	prefs.visibility_changed.connect(func():
		if not prefs.visible:options.show();play_button.grab_focus())
	for child in options.get_children():
		if child is Button:UI_STYLE.light_focus(child)
	play_button.grab_focus()

func play()->void:
	options.hide()
	UI_STYLE.caption(self,"Entering Tevy Bay…",20,Vector2(64,436))
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(GAME)

func show_settings()->void:
	options.hide()
	prefs.show()

func _unhandled_input(event:InputEvent)->void:
	if prefs and prefs.visible and event.is_action_pressed("ui_cancel"):
		prefs.hide()
		get_viewport().set_input_as_handled()
