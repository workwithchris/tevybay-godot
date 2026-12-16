extends SceneTree

const PROFILES=preload("res://dock_landing_profile.gd")
var game:Node3D

func _initialize()->void: call_deferred("run")

func ramp_crest(landing:Vector2,deck:Vector2)->Vector3:
	var midpoint:=(landing+deck)*.5
	for n in game.get_children():
		if not (n is StaticBody3D and n.collision_layer==3):continue
		if Vector2(n.position.x,n.position.z).distance_squared_to(midpoint)>.0001:continue
		var shape:=n.get_child(0) as CollisionShape3D
		if not shape or not shape.shape is BoxShape3D:continue
		var size:Vector3=shape.shape.size
		if absf(size.y-.24)>.001:continue
		return n.to_global(Vector3(0,size.y*.5,-size.z*.5))
	return Vector3.INF

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	var worst:=0.0
	var total:=0
	var passed:=true
	for dock in game.world_data.docks:
		var land:=Vector2(dock.start[0],dock.start[1])
		var open_water:=Vector2(dock.deck[0],dock.deck[1])
		game.stream.prime(Vector3(land.x,0,land.y))
		await physics_frame
		await physics_frame
		var p:=land.lerp(open_water,.13)
		var observed:float=game.floor_ray(p)
		var expected:float=lerpf(float(PROFILES.HEIGHTS[dock.id]),float(dock.top),.13)
		var crest:=ramp_crest(land,open_water)
		var surveyed_y:float=PROFILES.HEIGHTS[dock.id]
		var seam:=absf(crest.y-surveyed_y)
		var error:=absf(observed-expected)
		print("DOCK PROFILE ",dock.id," expected ",snappedf(expected,.001)," actual ",snappedf(observed,.001)," error ",snappedf(error,.001)," m; ramp seam ",snappedf(seam,.001)," m")
		if not is_finite(observed) or not crest.is_finite() or error>.115 or seam>.045:passed=false
		worst=maxf(worst,seam)
		total+=1
	print("DOCK PROFILE RESULT ",total," ramps, worst ",snappedf(worst,.001)," m")
	quit(0 if passed else 2)
