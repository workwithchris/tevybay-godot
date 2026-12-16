extends RefCounted

var graph:=AStar2D.new()
var path:=PackedVector2Array()
var distance:=0.0
var refresh_after:=0.0
var last_pos:=Vector2.INF
var last_goal:=Vector2.INF

func setup()->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/road-nav.json"))
	graph.reserve_space(data.nodes.size())
	for i in data.nodes.size():
		var p:Array=data.nodes[i]
		graph.add_point(i,Vector2(p[0],p[1]))
	for link in data.edges:
		graph.connect_points(int(link[0]),int(link[1]),true)

func reset()->void:
	path.clear()
	distance=0.0
	last_pos=Vector2.INF
	last_goal=Vector2.INF

func update(dt:float,from:Vector2,to:Vector2)->bool:
	refresh_after=maxf(0.0,refresh_after-dt)
	if last_goal==to and (last_pos.distance_squared_to(from)<32.0*32.0 or refresh_after>0):
		return false
	refresh_after=1.0
	last_pos=from
	last_goal=to
	distance=0.0
	path.clear()
	if graph.get_point_count()==0:return true
	var start:=graph.get_closest_point(from)
	var end:=graph.get_closest_point(to)
	if graph.get_point_position(start).distance_to(from)>52 or graph.get_point_position(end).distance_to(to)>52:
		return true
	path=graph.get_point_path(start,end)
	for i in range(1,path.size()):
		distance+=path[i].distance_to(path[i-1])
	return true
