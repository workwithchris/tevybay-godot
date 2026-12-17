extends Control
const UI_STYLE=preload("res://ui/menu_skin.gd")
const R:=70.0
var world:Node3D
var ink:ShaderMaterial
var circle:ColorRect
var center:=Vector2.ZERO
var view_width:=150.0
var target:=Vector2(INF,INF)
var heading:=0.0
var draw_route:=false
var horizon_age:=0.0

func configure(source:Node3D)->void:
	world=source
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left=34
	offset_top=-190
	offset_right=186
	offset_bottom=-38
	circle=ColorRect.new()
	circle.color=Color.WHITE
	circle.mouse_filter=Control.MOUSE_FILTER_IGNORE
	circle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink=ShaderMaterial.new()
	ink.shader=preload("res://ui/minimap.gdshader")
	ink.set_shader_parameter("chart",load("res://ui/bay_chart.png"))
	circle.material=ink
	add_child(circle)
	circle.show_behind_parent=true

func update_map(dt:float)->void:
	horizon_age+=dt
	if horizon_age<.045:return
	horizon_age=0.0
	var tracked:Node3D=world.current_focus()
	center=Vector2(tracked.position.x,tracked.position.z)
	heading=tracked.rotation.y
	var aboard:bool=world.marine and world.marine.aboard
	var flying:bool=(world.flight and world.flight.aboard) or (world.mobility_plane and world.mobility_plane.aboard)
	var driving:bool=world.entered
	var riding:bool=world.mobility_bikes and world.mobility_bikes.active_actor()!=null
	view_width=420.0 if flying else (264.0 if aboard or driving else (192.0 if riding else 150.0))
	var p:Array=world.map.pois[world.destination] if world.destination>=0 else world.nav_extra
	target=Vector2(p[1],p[2]) if p.size()>=3 else Vector2(INF,INF)
	draw_route=driving and not world.atlas.road_path.is_empty() and target.is_finite()
	ink.set_shader_parameter("center_world",center)
	ink.set_shader_parameter("diameter_world",view_width)
	queue_redraw()

func _draw()->void:
	if not world or not ink:return
	var middle:=size*.5
	if draw_route:
		var path:PackedVector2Array=world.atlas.road_path
		for i in range(1,path.size()):
			draw_route_section(middle,(path[i-1]-center)*size.x/view_width,(path[i]-center)*size.x/view_width)
	var f:=Vector2(sin(heading),cos(heading))
	var right:=Vector2(f.y,-f.x)
	var marker:=PackedVector2Array([middle+f*8,middle-f*6+right*5,middle-f*3,middle-f*6-right*5])
	draw_colored_polygon(marker,UI_STYLE.INK)
	marker.append(marker[0])
	draw_polyline(marker,UI_STYLE.BLACK,1.25,true)
	if target.is_finite():
		var delta:= (target-center)*size.x/view_width
		var p:=middle+delta.limit_length(R-11)
		draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*5,p+Vector2.DOWN*5,p+Vector2.LEFT*5]),UI_STYLE.GOLD)
	var north:=Vector2(middle.x,4)
	draw_circle(north,9,UI_STYLE.BLACK,true,-1,true)
	draw_string(ThemeDB.fallback_font,north+Vector2(-4,4),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,11,UI_STYLE.INK)

func draw_route_section(middle:Vector2,a:Vector2,b:Vector2)->void:
	var dir:=b-a
	var mag:=dir.length_squared()
	if mag<.0001:return
	var rad:=R-2
	var k:=a.dot(dir)
	var discr:=k*k-mag*(a.length_squared()-rad*rad)
	if discr<0:return
	var root:=sqrt(discr)
	var lo:=maxf(0,(-k-root)/mag)
	var hi:=minf(1,(-k+root)/mag)
	if lo>=hi:return
	draw_line(middle+a+lo*dir,middle+a+hi*dir,UI_STYLE.BLACK,5,true)
	draw_line(middle+a+lo*dir,middle+a+hi*dir,UI_STYLE.GOLD,3,true)
