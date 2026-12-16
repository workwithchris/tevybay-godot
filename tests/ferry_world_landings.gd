extends SceneTree

const Ferry := preload("res://tevy_ferry.gd")
const ORIGIN := Vector2(-60,400)
var host := Node3D.new()
var player := CharacterBody3D.new()
var shuttle: Node3D

func _initialize() -> void:
	_run.call_deferred()

func fail(message:String) -> void:
	push_error("FAIL: " + message)
	quit(1)

func _height(p:Vector2) -> float:
	var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,220,p.y),Vector3(p.x,-20,p.y),2)
	var hit:=host.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else float(hit.position.y)

func _load_near(p:Vector2)->void:
	var cell:=Vector2i(floori(p.x/100.0),floori(p.y/100.0))
	for dz in range(-1,2):
		for dx in range(-1,2):
			var tile:=cell+Vector2i(dx,dz)
			var address:="res://world/sectors/%d_%d.scn" % [tile.x,tile.y]
			if ResourceLoader.exists(address):
				var sector:=load(address) as PackedScene
				host.add_child(sector.instantiate())

func _run() -> void:
	root.add_child(host)
	shuttle=Ferry.new()
	host.add_child(shuttle)
	if not shuttle.configure(ORIGIN,_height):return fail("ferry model/config")
	for i in 2:
		_load_near(shuttle.terminal(i))
	var cap:=CapsuleShape3D.new()
	cap.height=1.75
	cap.radius=.325
	var shape:=CollisionShape3D.new()
	shape.position.y=.875
	shape.shape=cap
	player.add_child(shape)
	host.add_child(player)
	await physics_frame
	for i in 2:
		var p:Vector2=shuttle.terminal(i)
		print("REAL TERMINAL %d local %s ground %.3f" % [i,p,_height(p)])
		if not is_finite(_height(p)) or _height(p)<-1.25: return fail("no ground at surveyed terminal")
	var start:Vector2=shuttle.terminal(0)
	player.position=Vector3(start.x,_height(start)+.08,start.y)
	for i in 2:
		if not shuttle.try_interact(player) or not shuttle.carrying: return fail("no boarding at port %d" % i)
		for tick in 360:
			shuttle.step_ferry(.20)
			if not shuttle.underway:break
		await physics_frame
		if not shuttle.try_interact(player) or shuttle.carrying: return fail("obstructed arrival at port %d" % (1-i))
		print("REAL DISEMBARK %d local %s" % [1-i,player.position])
	print("PASS: both surveyed ferry landings are clear in the actual streamed Sunport and Palm sectors")
	quit()
