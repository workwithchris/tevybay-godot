extends Control
const UI_STYLE=preload("res://ui/menu_skin.gd")
var game:Node3D
var surface:Control
var tabs:Array[Button]=[]
var game_actions:Control
var resume_button:Button
var settings_scope:=""
var atlas_scope:=""
var tab:=-1
var last_mouse:=Input.MOUSE_MODE_VISIBLE
var focus_lock:=false
var atlas_g_pressed:=false
var underline:ColorRect
var confirm:ConfirmationDialog
var footer:Label

func configure(world:Node3D)->void:
	game=world
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	theme=UI_STYLE.theme()
	surface=Control.new()
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(surface)
	var shade:=ColorRect.new()
	shade.material=ShaderMaterial.new()
	shade.material.shader=preload("res://ui/menu_shade.gdshader")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.add_child(shade)
	UI_STYLE.heading(surface,"TEVY BAY",34,Vector2(51,29))
	for i in range(3):
		var index:=i
		tabs.append(UI_STYLE.button(surface,["Game","Map","Settings"][i],func():show_tab(index),Vector2(48+i*108,75),Vector2(105,34)))
	underline=ColorRect.new()
	underline.color=UI_STYLE.GOLD
	underline.position=Vector2(57,111)
	underline.size=Vector2(40,2)
	underline.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.add_child(underline)
	for action in tabs:UI_STYLE.light_focus(action)
	game_actions=Control.new()
	game_actions.mouse_filter=Control.MOUSE_FILTER_IGNORE
	game_actions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.add_child(game_actions)
	resume_button=UI_STYLE.button(game_actions,"Resume game",resume,Vector2(54,235),Vector2(280,46))
	UI_STYLE.button(game_actions,"Controls",show_controls,Vector2(54,289),Vector2(280,46))
	UI_STYLE.button(game_actions,"Return to title",confirm_exit,Vector2(54,343),Vector2(280,46))
	for child in game_actions.get_children():
		if child is Button:UI_STYLE.light_focus(child)
	footer=UI_STYLE.caption(game_actions,"Enter  Select     Esc  Resume",15,Vector2.ZERO,UI_STYLE.MUTED)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	footer.offset_left=-262
	footer.offset_top=-44
	confirm=ConfirmationDialog.new()
	confirm.title="Return to title?"
	confirm.dialog_text="Completed progress is kept. You’ll leave your current position."
	confirm.ok_button_text="Return to title"
	confirm.confirmed.connect(return_to_title)
	add_child(confirm)
	game.settings.visibility_changed.connect(on_settings_visibility)
	game.atlas.visibility_changed.connect(on_atlas_visibility)
	surface.hide()

func open_overlay()->void:
	if not get_tree().paused:
		last_mouse=Input.mouse_mode
		get_tree().paused=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	game.game_hud.hide()

func show_settings(scope:String)->void:
	open_overlay()
	focus_lock=true
	game.atlas.hide()
	surface.hide()
	settings_scope=scope
	game.settings.show()
	tab=2
	focus_lock=false

func show_map(scope:String)->void:
	open_overlay()
	focus_lock=true
	game.settings.hide()
	atlas_scope=scope
	tab=1
	underline.position.x=165
	var tracked:Node3D=game.current_focus()
	game.atlas.where=Vector2(tracked.position.x,tracked.position.z)
	game.atlas.heading=tracked.rotation.y
	game.atlas.regional=game.streamed
	game_actions.hide()
	surface.visible=scope=="pause"
	var owner:=get_viewport().gui_get_focus_owner()
	if owner:owner.release_focus()
	game.atlas.show()
	game.atlas.queue_redraw()
	focus_lock=false

func show_tab(index:int)->void:
	match index:
		0:
			open_overlay()
			focus_lock=true
			game.settings.hide()
			game.atlas.hide()
			surface.show()
			game_actions.show()
			tab=0
			underline.position.x=57
			resume_button.grab_focus()
			focus_lock=false
		1:show_map("pause")
		2:show_settings("pause")

func show_controls()->void:
	show_settings("pause")
	game.settings.show_section(2)

func on_atlas_visibility()->void:
	# The atlas can also open from existing QA tools. Only close a menu session
	# that the pause controller actually owns.
	if not focus_lock and not game.atlas.visible and tab==1:
		resume()

func on_settings_visibility()->void:
	if focus_lock or game.settings.visible or tab!=2:return
	if settings_scope=="pause":show_tab(0)
	else:resume()

func resume()->void:
	if tab<0:return
	focus_lock=true
	game.atlas.hide()
	game.settings.hide()
	surface.hide()
	game.game_hud.show()
	tab=-1
	get_tree().paused=false
	Input.mouse_mode=last_mouse
	focus_lock=false

func escape()->void:
	if confirm.visible:return
	if tab==2:
		game.settings.hide()
	elif tab==1 and atlas_scope=="pause":
		show_tab(0)
	elif tab>=0:resume()
	else:show_tab(0)

func confirm_exit()->void:
	confirm.popup_centered(Vector2i(510,168))

func return_to_title()->void:
	get_tree().paused=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://ui/title.tscn")

func _physics_process(_dt:float)->void:
	if not game or game.warming or game.travelling:return
	if not Input.is_action_pressed("settings"):atlas_g_pressed=false
	if Input.is_action_just_pressed("unlock"):escape()
	elif Input.is_action_just_pressed("atlas") and tab!=2:
		if tab==1:resume()
		else:show_map("direct")
	elif Input.is_action_just_pressed("settings") and tab!=1 and not atlas_g_pressed:
		if tab==2:game.settings.hide()
		else:show_settings("pause" if tab==0 else "direct")

func _input(event:InputEvent)->void:
	if tab!=1 or not game.atlas.visible or not (event is InputEventKey) or not event.pressed or event.echo:return
	if event.physical_keycode==KEY_G or event.physical_keycode==KEY_ENTER:
		if event.physical_keycode==KEY_G:atlas_g_pressed=true
		game.handle_atlas_key(event.physical_keycode)
		get_viewport().set_input_as_handled()

func _unhandled_input(event:InputEvent)->void:
	if tab==1 and game.atlas.visible and event is InputEventKey and event.pressed and not event.echo:
		if game.handle_atlas_key(event.physical_keycode):get_viewport().set_input_as_handled()
