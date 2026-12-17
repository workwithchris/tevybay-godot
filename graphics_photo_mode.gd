extends Node
## F8 enters a photo-only camera, leaving the existing P performance shortcut intact.
const MAX_TRAVEL:=45.0
var world:Node3D
var camera:Camera3D
var attributes:CameraAttributesPractical
var overlay:CanvasLayer
var help:Label
var toast:=0.0
var active:=false
var anchor:=Vector3.ZERO
var old_mouse:=Input.MOUSE_MODE_VISIBLE
var old_layers:Array[Array]=[]
var pitch:=0.0
var yaw:=0.0
var ev:=0.0
var saved_hour:=-1.0
var saved_cycle_pause:=false
var saved_image_path:=""

func setup(game:Node3D)->void:
	world=game
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)
	camera=Camera3D.new()
	camera.name="TevyPhotoCamera"
	add_child(camera)
	overlay=CanvasLayer.new()
	overlay.layer=50
	add_child(overlay)
	overlay.hide()
	var base:=Control.new()
	base.mouse_filter=Control.MOUSE_FILTER_IGNORE
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(base)
	var bar:=PanelContainer.new()
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left=-302
	bar.offset_right=302
	bar.offset_top=-75
	bar.offset_bottom=-22
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(.03,.053,.065,.88)
	style.border_color=Color(.96,.78,.48,.82)
	style.border_width_top=2
	style.set_content_margin_all(12)
	bar.add_theme_stylebox_override("panel",style)
	base.add_child(bar)
	help=Label.new()
	help.mouse_filter=Control.MOUSE_FILTER_IGNORE
	help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size",15)
	bar.add_child(help)

func open() -> bool:
	if active or world.warming or world.travelling or get_tree().paused:return false
	if (world.settings and world.settings.visible) or (world.atlas and world.atlas.visible):return false
	if world.descent_weather_saved>=0:return false
	var previous:Camera3D=world.camera
	anchor=previous.global_position
	camera.global_transform=previous.global_transform
	pitch=camera.rotation.x
	yaw=camera.rotation.y
	camera.fov=previous.fov
	camera.near=previous.near
	camera.far=previous.far
	camera.cull_mask=previous.cull_mask
	attributes=previous.attributes.duplicate() as CameraAttributesPractical if previous.attributes is CameraAttributesPractical else CameraAttributesPractical.new()
	attributes.auto_exposure_enabled=false
	attributes.dof_blur_far_enabled=false
	attributes.dof_blur_near_enabled=false
	attributes.dof_blur_far_distance=24.0
	attributes.dof_blur_far_transition=12.0
	attributes.dof_blur_amount=.16
	camera.attributes=attributes
	ev=0.0
	_set_exposure()
	saved_hour=float(world.weather.cycle.hour) if world.weather.timed() else -1.0
	saved_cycle_pause=world.weather.cycle_paused
	if saved_hour>=0.0:world.weather.cycle_paused=true
	old_layers.clear()
	for layer:CanvasLayer in world.get_children().filter(func(child:Node)->bool:return child is CanvasLayer):
		old_layers.append([layer,layer.visible,layer.process_mode])
		layer.hide()
		layer.process_mode=Node.PROCESS_MODE_DISABLED
	old_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	camera.make_current()
	get_tree().paused=true
	active=true
	overlay.show()
	_help()
	set_process(true)
	return true

func close()->void:
	if not active:return
	active=false
	set_process(false)
	overlay.hide()
	if saved_hour>=0 and world.weather.timed():
		if absf(float(world.weather.cycle.hour)-saved_hour)>.001:_set_photo_time(saved_hour)
		world.weather.cycle_paused=saved_cycle_pause
	for row:Array in old_layers:
		var layer:CanvasLayer=row[0]
		if is_instance_valid(layer):
			layer.visible=row[1]
			layer.process_mode=row[2]
	old_layers.clear()
	world.camera.make_current()
	Input.mouse_mode=old_mouse
	get_tree().paused=false

func _set_photo_time(at:float)->void:
	if not world.weather.timed():return
	world.weather.set_clock_hour(at)
	for i in 22:world.weather.update(.085,world.current_focus().position)
	if world.art:world.art.step(.10)
	if world.native_graphics and world.native_graphics.grade:world.native_graphics.grade.update(world.weather)

func _set_exposure()->void:
	attributes.exposure_multiplier=pow(2.0,ev)

func _help()->void:
	help.text="PHOTO MODE  ·  WASD Move  /  Q E Height  /  Wheel Lens  /  Dbl-click Capture\nF Focus  ·  [ ] Exposure %+.1f  ·  T Time  ·  K Save  ·  F8 Exit" % ev

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F8:
		if active:close()
		else:open()
		get_viewport().set_input_as_handled()
		return
	if not active:return
	if event is InputEventMouseMotion:
		yaw-=event.relative.x*.003
		pitch=clampf(pitch-event.relative.y*.003,-1.42,1.42)
		camera.rotation=Vector3(pitch,yaw,0.0)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:camera.fov=maxf(21.0,camera.fov-3.0)
			MOUSE_BUTTON_WHEEL_DOWN:camera.fov=minf(100.0,camera.fov+3.0)
			MOUSE_BUTTON_LEFT:
				if event.double_click:_capture.call_deferred()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:close()
			KEY_F:
				if RenderingServer.get_current_rendering_method()!="gl_compatibility":attributes.dof_blur_far_enabled=not attributes.dof_blur_far_enabled
			KEY_BRACKETLEFT:
				ev=maxf(-1.4,ev-.2)
				_set_exposure()
				_help()
			KEY_BRACKETRIGHT:
				ev=minf(1.4,ev+.2)
				_set_exposure()
				_help()
			KEY_T:
				if saved_hour>=0:
					world.weather.next_lighting_phase()
					_set_photo_time(world.weather.cycle.hour)
			KEY_K:_capture.call_deferred()
	get_viewport().set_input_as_handled()

func _capture()->void:
	if not active or not overlay.visible:return
	overlay.hide()
	await RenderingServer.frame_post_draw
	if not active:return
	var path:="/tmp/tevy-photo-qa" if "--qa-graphics" in OS.get_cmdline_user_args() else "user://photos"
	var status:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var result:int=status
	if status==OK:
		var timestamp:=Time.get_datetime_string_from_system().replace(":","-")
		saved_image_path="%s/Tevy-Bay-%s-%d.png" % [path,timestamp,Time.get_ticks_msec()]
		result=get_viewport().get_texture().get_image().save_png(saved_image_path)
	overlay.show()
	help.text="PHOTO SAVED  ·  User data / photos" if result==OK else "The screenshot couldn't be saved."
	toast=2.0

func _process(dt:float)->void:
	if toast>0:
		toast-=dt
		if toast<=0:_help()
	var x:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	var z:=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	var y:=float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
	var move:=camera.global_basis*Vector3(x,0,z)+Vector3.UP*y
	var speed:=12.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.0
	var destination:=camera.global_position+move.limit_length()*speed*dt
	camera.global_position=anchor+(destination-anchor).limit_length(MAX_TRAVEL)
