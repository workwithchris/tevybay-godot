extends RefCounted

const INK:=Color("#f5f3ed")
const MUTED:=Color("#c3c6bf")
const GOLD:=Color("#f2c477")
const BLACK:=Color("#151a1a")

static func box(color:Color,border:=Color.TRANSPARENT)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=color
	s.set_content_margin_all(9)
	s.set_border_width_all(1)
	s.border_color=border
	return s

static func theme()->Theme:
	var t:=Theme.new()
	t.default_font_size=18
	t.set_color("font_color","Label",INK)
	t.set_color("font_color","Button",MUTED)
	t.set_color("font_hover_color","Button",INK)
	t.set_color("font_pressed_color","Button",INK)
	t.set_color("font_focus_color","Button",BLACK)
	t.set_stylebox("normal","Button",box(Color.TRANSPARENT))
	t.set_stylebox("hover","Button",box(Color(.8,.8,.77,.09)))
	t.set_stylebox("pressed","Button",box(Color(.8,.8,.77,.14)))
	var focused:=box(INK,INK)
	focused.border_color=GOLD
	focused.border_width_left=3
	t.set_stylebox("focus","Button",focused)
	return t

static func heading(parent:Control,value:String,sz:int,at:Vector2)->Label:
	var l:=Label.new()
	l.text=value
	var game_font:=SystemFont.new()
	game_font.font_names=PackedStringArray(["Avenir Next Condensed","Arial"])
	game_font.font_weight=900
	game_font.font_italic=true
	l.add_theme_font_override("font",game_font)
	l.add_theme_font_size_override("font_size",sz)
	l.position=at
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func caption(parent:Control,value:String,sz:int,at:Vector2,color:=INK)->Label:
	var l:=Label.new()
	l.text=value
	l.position=at
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func light_focus(b:Button)->void:
	var mark:=box(Color.TRANSPARENT)
	mark.border_color=GOLD
	mark.set_border_width_all(0)
	mark.border_width_left=3
	b.add_theme_stylebox_override("focus",mark)
	b.add_theme_color_override("font_focus_color",INK)

static func button(parent:Control,value:String,action:Callable,at:Vector2,dims:Vector2)->Button:
	var b:=Button.new()
	b.text=value
	b.position=at
	b.custom_minimum_size=dims
	b.size=dims
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	parent.add_child(b)
	return b
