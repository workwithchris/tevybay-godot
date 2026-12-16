extends PanelContainer

const PATH := "user://tevy_native_settings.cfg"
const SCALES := [0.70, 0.85, 1.0]
const NAMES := ["Performance · 70%", "Balanced · 85%", "Native · 100%"]
var render_choice := 2
var volume := 100
var path := PATH
var render_control: OptionButton
var volume_control: HSlider

func configure(save_path: String = PATH) -> void:
	path = save_path
	var saved := ConfigFile.new()
	if saved.load(path) == OK:
		render_choice = clampi(int(saved.get_value("graphics", "render_choice", 2)), 0, 2)
		volume = clampi(int(saved.get_value("audio", "volume", 100)), 0, 100)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#13212a")
	surface.content_margin_left = 24
	surface.content_margin_right = 24
	surface.content_margin_top = 20
	surface.content_margin_bottom = 20
	add_theme_stylebox_override("panel", surface)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	add_child(rows)
	var heading := Label.new()
	heading.text = "TEVY BAY  /  SETTINGS"
	heading.add_theme_font_size_override("font_size", 22)
	rows.add_child(heading)
	var quality := Label.new()
	quality.text = "3D render resolution"
	rows.add_child(quality)
	render_control = OptionButton.new()
	for item in NAMES: render_control.add_item(item)
	render_control.select(render_choice)
	rows.add_child(render_control)
	var explanatory := Label.new()
	explanatory.text = "The interface stays sharp at every setting."
	rows.add_child(explanatory)
	var sound := Label.new()
	sound.text = "Master volume"
	rows.add_child(sound)
	volume_control = HSlider.new()
	volume_control.max_value = 100
	volume_control.step = 5
	volume_control.value = volume
	rows.add_child(volume_control)
	var done := Button.new()
	done.text = "Back to game · Esc"
	rows.add_child(done)
	done.pressed.connect(hide)
	hide()
	apply()
	render_control.item_selected.connect(func(index: int): set_render_choice(index))
	volume_control.value_changed.connect(func(value: float): set_volume(roundi(value)))
	visibility_changed.connect(func(): if visible: render_control.grab_focus())

func apply() -> void:
	get_viewport().scaling_3d_scale = SCALES[render_choice]
	AudioServer.set_bus_mute(0, volume == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(.001, volume / 100.0)))

func save() -> void:
	var saved := ConfigFile.new()
	saved.set_value("graphics", "render_choice", render_choice)
	saved.set_value("audio", "volume", volume)
	var status := saved.save(path)
	if status != OK: push_warning("Could not save Tevy Bay settings: %s" % error_string(status))

func set_render_choice(index: int) -> void:
	render_choice = clampi(index, 0, 2)
	render_control.select(render_choice)
	apply()
	save()

func set_volume(value: int) -> void:
	volume = clampi(value, 0, 100)
	volume_control.set_value_no_signal(volume)
	apply()
	save()
