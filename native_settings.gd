extends PanelContainer

signal graphics_changed(profile:int)

const UI_STYLE=preload("res://ui/menu_skin.gd")
const PATH:="user://tevy_native_settings.cfg"
const RESOLVE:=preload("res://render_resolve.gd")
const GRAPHICS:=["Performance","High","Ultra","Cinematic"]
const QUALITY:=["Simpler shadows and lighter textures.","Sharper shadows and contact shading.","HD maps on supported models, plus more detailed lighting.","Ultra base with opt-in cinematic effects."]
var graphics_choice:=2
var render_choice:=2
var render_options:Array[int]=[0,1,2]
var volume:=100
var path:=PATH
var graphics_control:Button
var render_control:Button
var volume_control:HSlider
var blurb:Label
var volume_value:Label
var quality_value:Label
var scale_value:Label
var pages:Array[Control]=[]
var categories:Array[Button]=[]
var graphics_enabled:=false
var section:=0

func configure(save_path:String=PATH,enable_graphics:=false)->void:
	path=save_path
	graphics_enabled=enable_graphics
	render_options=RESOLVE.options()
	var saved:=ConfigFile.new()
	if saved.load(path)==OK:
		render_choice=RESOLVE.supported(int(saved.get_value("graphics","render_choice",2)),render_options)
		graphics_choice=clampi(int(saved.get_value("graphics","profile",2)),0,GRAPHICS.size()-1)
		volume=clampi(int(saved.get_value("audio","volume",100)),0,100)
	theme=UI_STYLE.theme()
	add_theme_stylebox_override("panel",UI_STYLE.box(Color(.029,.043,.049,.93)))
	var canvas:=Control.new()
	add_child(canvas)
	UI_STYLE.heading(canvas,"TEVY BAY",36,Vector2(45,32))
	UI_STYLE.caption(canvas,"Settings",24,Vector2(48,91))
	rule(canvas,Vector2(48,130),Vector2(90,2),UI_STYLE.GOLD)
	for i in range(3):
		var page:=Control.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.mouse_filter=Control.MOUSE_FILTER_IGNORE
		canvas.add_child(page)
		pages.append(page)
	for i in range(3):
		var index:=i
		categories.append(UI_STYLE.button(canvas,["Graphics","Audio","Controls"][i],func():show_section(index),Vector2(45,196+i*53),Vector2(237,44)))
		UI_STYLE.light_focus(categories[-1])
	rule(canvas,Vector2(326,180),Vector2(1,305),Color(.65,.66,.61,.32))
	var g:=pages[0]
	UI_STYLE.caption(g,"GRAPHICS",14,Vector2(366,176),UI_STYLE.GOLD)
	if graphics_enabled:
		graphics_control=choice(g,"Graphics preset",Vector2(357,217),func(step:int):set_graphics_choice(posmod(graphics_choice+step,GRAPHICS.size())))
		quality_value=add_value(graphics_control)
		blurb=UI_STYLE.caption(g,QUALITY[graphics_choice],15,Vector2(366,270),UI_STYLE.MUTED)
	else:
		UI_STYLE.caption(g,"Graphics presets require Forward+.",16,Vector2(366,230),UI_STYLE.MUTED)
	render_control=choice(g,"3D resolution",Vector2(357,317),func(step:int):set_render_choice(render_options[posmod(render_options.find(render_choice)+step,render_options.size())]))
	scale_value=add_value(render_control)
	scale_value.position.x=337
	scale_value.size.x=272
	UI_STYLE.caption(g,"Changes the 3D image, not menus or text.",15,Vector2(366,371),UI_STYLE.MUTED)
	var a:=pages[1]
	UI_STYLE.caption(a,"AUDIO",14,Vector2(366,176),UI_STYLE.GOLD)
	UI_STYLE.caption(a,"Master volume",21,Vector2(366,229))
	volume_value=UI_STYLE.caption(a,"",18,Vector2(891,229))
	volume_control=HSlider.new()
	volume_control.position=Vector2(366,283)
	volume_control.custom_minimum_size=Vector2(565,28)
	volume_control.size=Vector2(565,28)
	volume_control.max_value=100
	volume_control.step=5
	volume_control.value=volume
	volume_control.value_changed.connect(func(value:float):set_volume(roundi(value)))
	a.add_child(volume_control)
	var c:=pages[2]
	UI_STYLE.caption(c,"CONTROLS",14,Vector2(366,176),UI_STYLE.GOLD)
	var controls:=[["W A S D","Move / steer"],["Mouse","Look around"],["F","Enter or exit a nearby vehicle"],["Space / Ctrl","Brake / climb (flight) / descend (flight)"],["M / G","Map / settings"],["Esc","Pause or back"],["J / R","Interact with activities / reset"]]
	for i in controls.size():
		UI_STYLE.caption(c,controls[i][0],16,Vector2(366,215+i*38),UI_STYLE.INK)
		UI_STYLE.caption(c,controls[i][1],16,Vector2(550,215+i*38),UI_STYLE.MUTED)
	var back:=UI_STYLE.button(canvas,"Esc   Back",hide,Vector2.ZERO,Vector2(104,35))
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	back.offset_left=-150
	back.offset_top=-54
	back.offset_right=-46
	back.offset_bottom=-18
	visibility_changed.connect(func():if visible:show_section(section))
	update_values()
	show_section(0,false)
	hide()
	apply()
	if graphics_enabled:graphics_changed.emit(graphics_choice)

func rule(parent:Control,at:Vector2,dims:Vector2,color:Color)->void:
	var line:=ColorRect.new()
	line.position=at
	line.size=dims
	line.color=color
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

func choice(parent:Control,title:String,at:Vector2,change:Callable)->Button:
	var b:=UI_STYLE.button(parent,title,func():change.call(1),at,Vector2(630,42))
	b.set_meta("title",title)
	b.gui_input.connect(func(event:InputEvent):
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			change.call(-1 if event.is_action_pressed("ui_left") else 1)
			b.accept_event())
	return b

func add_value(row:Button)->Label:
	var value:=UI_STYLE.caption(row,"",18,Vector2(448,9),UI_STYLE.MUTED)
	value.size.x=161
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	row.focus_entered.connect(func():value.add_theme_color_override("font_color",UI_STYLE.BLACK))
	row.focus_exited.connect(func():value.add_theme_color_override("font_color",UI_STYLE.MUTED))
	return value

func show_section(index:int,focus:=true)->void:
	section=index
	for i in pages.size():
		pages[i].visible=i==index
		categories[i].modulate=UI_STYLE.GOLD if i==index else Color.WHITE
	if focus and is_visible_in_tree():
		var selected:Control=graphics_control if graphics_control else render_control
		if index==1:selected=volume_control
		elif index==2:selected=categories[2]
		selected.grab_focus()

func update_values()->void:
	if graphics_control:
		quality_value.text="‹   %s   ›" % GRAPHICS[graphics_choice]
		blurb.text=QUALITY[graphics_choice]
	scale_value.text="‹   %s   ›" % RESOLVE.LABELS[render_choice]
	volume_value.text="%d%%" % volume

func apply()->void:
	RESOLVE.apply(get_viewport(),render_choice,graphics_choice)
	AudioServer.set_bus_mute(0,volume==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.001,volume/100.0)))

func save()->void:
	var saved:=ConfigFile.new()
	saved.set_value("graphics","render_choice",render_choice)
	saved.set_value("graphics","profile",graphics_choice)
	saved.set_value("audio","volume",volume)
	var status:=saved.save(path)
	if status!=OK:push_warning("Could not save Tevy Bay settings: %s" % error_string(status))

func set_render_choice(index:int)->void:
	render_choice=RESOLVE.supported(index,render_options)
	update_values()
	apply()
	save()

func set_graphics_choice(index:int)->void:
	if not graphics_enabled:return
	graphics_choice=clampi(index,0,GRAPHICS.size()-1)
	update_values()
	apply()
	graphics_changed.emit(graphics_choice)
	save()

func set_volume(value:int)->void:
	volume=clampi(value,0,100)
	volume_control.set_value_no_signal(volume)
	update_values()
	apply()
	save()
