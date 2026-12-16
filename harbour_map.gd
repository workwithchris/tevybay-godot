extends Control

const PAPER := Color("#112434")
const TEAL := Color("#66e0d4")
const GOLD := Color("#f7b969")
var data: Dictionary
var minimap:Texture2D
var where:=Vector2.ZERO
var heading:=0.0
var focus_site:=-1
var regional:=false
var archipelago_playable:=false
var arrival_index:=0
var arrivals:Array=[]
var road_path:=PackedVector2Array()
var local_walks:Array[PackedVector2Array]=[]
var world_survey:Dictionary

func configure(source:Dictionary) -> void:
	data=source
	world_survey=JSON.parse_string(FileAccess.get_file_as_string("res://data/world-survey.json"))
	var b:Array=data.bounds
	var nx:=roundi((b[2]-b[0])/data.step)
	var nz:=roundi((b[3]-b[1])/data.step)
	var im:=Image.create_empty(nx,nz,false,Image.FORMAT_RGB8)
	var colors:=[Color("#afbac3"),Color("#607383"),Color("#293f49"),Color("#12445a")]
	for z in nz:
		for x in nx:
			im.set_pixel(x,z,colors[int(data.kinds[z*nx+x])])
	minimap=ImageTexture.create_from_image(im)

func project(w:Vector2,plot:Rect2) -> Vector2:
	var b:Array=data.bounds
	return plot.position+Vector2((w.x-b[0])/(b[2]-b[0]),(w.y-b[1])/(b[3]-b[1]))*plot.size

func _draw() -> void:
	if minimap==null:return
	var font:=ThemeDB.fallback_font
	var panel:=Rect2(Vector2(36,115),Vector2(1208,548))
	if regional:
		draw_region(panel)
		return
	var plot:=Rect2(Vector2(65,233),Vector2(915,407))
	draw_rect(panel,PAPER)
	draw_rect(panel,TEAL,false,1.0)
	draw_string(font,Vector2(65,147),"TEVY BAY    /    LOCAL ATLAS", HORIZONTAL_ALIGNMENT_LEFT,-1,14,TEAL)
	draw_string(font,Vector2(64,186),"Sunport Harbour",HORIZONTAL_ALIGNMENT_LEFT,-1,35,Color.WHITE)
	draw_string(font,Vector2(65,212),"Tab Regional Survey    •    M Close    •    1–6 Select a destination",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#9aaebd"))
	draw_texture_rect(minimap,plot,false)
	for points in local_walks:
		var path:=PackedVector2Array()
		for p in points:path.append(project(p,plot))
		if path.size()>1:
			draw_polyline(path,Color("#142d36"),4.6,true)
			draw_polyline(path,Color("#9be5c2"),2.1,true)
	if not local_walks.is_empty():
		draw_string(font,Vector2(1003,635),"MINT LINE · WATERFRONT WALKS",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#9be5c2"))
	for i in range(data.pois.size()):
		var p:Array=data.pois[i]
		var on:=i==focus_site
		var color:=GOLD if on else TEAL
		var at:=project(Vector2(p[1],p[2]),plot)
		draw_circle(at,7.0 if on else 4.5,color)
		draw_string(font,Vector2(1003,263+i*52),"%d   %s" % [i+1,p[0]],HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)
		if on:
			draw_arc(at,12,0,TAU,24,color,1.25,true)
	var here:=project(where,plot)
	var f:=Vector2(sin(heading),cos(heading))
	var right:=Vector2(f.y,-f.x)
	draw_colored_polygon(PackedVector2Array([here+f*9,here-f*6+right*5,here-f*6-right*5]),Color.WHITE)
	draw_string(font,Vector2(1003,607),"N ↑   •   You ▲",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)

func regional_project(p: Array,plot:Rect2) -> Vector2:
	return plot.position+(Vector2(p[0],p[1])+Vector2(1700,1700))*plot.size/3400.0

func regional_line(points:Array,plot:Rect2) -> PackedVector2Array:
	var line:=PackedVector2Array()
	for q in points:
		line.append(regional_project(q,plot))
	return line

func draw_region(panel:Rect2) -> void:
	var plot:=Rect2(Vector2(180,220),Vector2(422,422))
	var font:=ThemeDB.fallback_font
	draw_rect(panel,PAPER)
	draw_rect(panel,TEAL,false,1)
	draw_rect(plot,Color("#134057"))
	for island in world_survey.islands:
		draw_colored_polygon(regional_line(island.outline,plot),Color("#597468"))
	for road in world_survey.roads:
		var q:=regional_line(road.points,plot)
		if q.size()>1:draw_polyline(q,Color("#d7d2ab") if road.arterial else Color("#879d9a"),1.2,true)
	if road_path.size()>1:
		var route:=PackedVector2Array()
		for p in road_path:
			route.append(regional_project([p.x+data.origin[0],p.y+data.origin[1]],plot))
		draw_polyline(route,GOLD,3.2,true)
	for bridge in world_survey.bridges:
		draw_polyline(regional_line(bridge,plot),Color.WHITE,1.5,true)
	for dock in world_survey.docks:
		draw_circle(regional_project(dock.point,plot),2.2,TEAL)
	var b:Array=world_survey.bounds
	var north:=regional_project([b[0],b[1]],plot)
	var south:=regional_project([b[2],b[3]],plot)
	draw_rect(Rect2(north,south-north),GOLD,false,2.4)
	draw_circle(regional_project([where.x+data.origin[0],where.y+data.origin[1]],plot),4.0,Color.WHITE)
	draw_string(font,Vector2(64,155),"TEVY BAY    /    REGIONAL SURVEY",HORIZONTAL_ALIGNMENT_LEFT,-1,24,TEAL)
	draw_string(font,Vector2(64,184),"Tab Local Atlas    •    M Close",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)
	var title:="SUNPORT HARBOUR"
	if archipelago_playable and not arrivals.is_empty():
		var selected:Array=arrivals[arrival_index]
		title=str(selected[0])
		var chosen:=regional_project([selected[1]+data.origin[0],selected[2]+data.origin[1]],plot)
		draw_arc(chosen,8,0,TAU,24,GOLD,2,true)
		draw_string(font,Vector2(650,412),"↑ / ↓ Select     Enter Travel     G Set route",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
	draw_string(font,Vector2(650,305),title,HORIZONTAL_ALIGNMENT_LEFT,-1,23,GOLD)
	draw_string(font,Vector2(650,342),"All six landmasses have streamed terrain." if archipelago_playable else "The outlined district is playable.",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)
	draw_string(font,Vector2(650,369),"Sunport has the first verified activity." if archipelago_playable else "Other islands are survey data only.",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#a2bac6"))
