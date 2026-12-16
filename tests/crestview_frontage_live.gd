extends SceneTree

var game:Node3D

func _initialize()->void:
	call_deferred("run")

func check_condition(valid:bool, reason:String)->bool:
	if not valid:
		push_error("CRESTVIEW FAIL: "+reason)
		quit(2)
	return valid

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	var patch:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-crestview-frontage-patch.json"))
	var traversals:=0
	for sector in patch:
		for id in patch[sector]:
			var row:Array=patch[sector][id]
			var approach:Dictionary=row[9].approach
			var points:Array=approach.points
			var road:Array=points[-1]
			var destination:=Vector3(road[0],road[1],road[2])
			game.stream.prime(destination,2)
			game.player.position=destination+Vector3.UP*.075
			game.player.velocity=Vector3.ZERO
			game.cam_orbit=0
			for i in 10:await physics_frame
			var lot_tile:=Vector2i(floori(row[2]/100.0),floori(row[4]/100.0))
			var tile:Node3D=game.stream.active.get(lot_tile)
			if not check_condition(tile!=null,id+" sector"):return
			var prop=tile.get_node_or_null(id.validate_node_name())
			if not check_condition(prop!=null and prop.get_child(0).scene_file_path==row[1],id+" model"):return
			if not check_condition(prop.get_child_count()>=2 and tile.has_node("SurveyedFrontageWalks"),id+" building and path collision"):return
			var outward:Array[Vector2]=[]
			for j in range(0,points.size(),3):outward.append(Vector2(points[j][0],points[j][2]))
			var ending:=Vector2(road[0],road[2])
			if not outward[-1].is_equal_approx(ending):outward.append(ending)
			var inward:=outward.duplicate()
			inward.reverse()
			if not check_condition(await game.smoke_walk(inward),id+" approach toward door"):return
			if not check_condition(await game.smoke_walk(outward),id+" return to sidewalk"):return
			traversals+=2
			print("CRESTVIEW LIVE WALK ",id," maximum ramp points ",points.size())
	print("CRESTVIEW PASS: ",traversals," normal-input grounded traversals; three Tevy models and collision verified")
	quit()
