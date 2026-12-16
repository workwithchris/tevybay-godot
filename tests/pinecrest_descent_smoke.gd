extends SceneTree

const Race := preload("res://pinecrest_descent.gd")
const Stream := preload("res://world_stream.gd")
const Nav := preload("res://road_nav.gd")
var failed := 0
var unlocked := false
var pays: Array[int] = []
var placement := Vector3.ZERO
var host: Node3D

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ",detail)

func at(r: Node3D, key: String, gate := 0) -> Vector3:
	return r.site(key,gate).position

func floor_at(x: float, z: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x,280,z),Vector3(x,-20,z))
	var hit := host.get_world_3d().direct_space_state.intersect_ray(ray)
	return NAN if hit.is_empty() else float(hit.position.y)

func complete(r: Node3D, vehicle: Dictionary, duration: float) -> void:
	for gate in range(7):
		r.tick(duration,at(r,"gate",gate),vehicle)

func _run() -> void:
	host=Node3D.new()
	root.add_child(host)
	var m := Race.new()
	host.add_child(m)
	m.ghost_asset = ""
	var save := "user://tevy_descent_smoke_%d.cfg" % OS.get_process_id()
	m.save_path = save
	var origin := Vector2(-60,400)
	check(m.configure(origin,func(_x: float,_z: float)->float: return 42.0, func()->bool: return unlocked),"export available")
	check(is_equal_approx(at(m,"grid").x,-113.08865),"survey coordinates translated")
	m.paid.connect(func(amount: int,_mode: String)->void:pays.append(amount))
	m.place_at_grid.connect(func(p: Vector3,_yaw: float)->void:placement=p)
	var car := {"id":"car","kind":"land","speed":0.0,"health":1.0,"yaw":-3.12}
	var grid := at(m,"grid")
	check(m.action(grid,car).contains("North Coast"),"locked until garage unlock")
	unlocked=true
	check(m.action(grid).contains("car"),"foot cannot enter")
	check(m.action(grid,{"id":"speeding","speed":3.0}).contains("Stop"),"must start stopped")
	check(m.action(grid,car,false,1).contains("wanted"),"wanted blocks entry")
	check(not m.action(grid,car).is_empty() and m.active,"day starts")
	m.tick(1.0,at(m,"gate",1),car)
	m.tick(1.0,at(m,"gate",0)+Vector3(9.1,0,0),car)
	check(m.step==0,"first gate cannot be skipped or passed from outside 9 m")
	check(m.restart(grid,car) and is_equal_approx(placement.y,42.0),"restart requests grounded grid")
	m.tick(.1,grid,car)
	var turn := car.duplicate()
	turn.yaw=3.12
	complete(m,turn,1.0)
	check(pays==[350] and not m.active,"first day best pays")
	var pose: Dictionary = m.ghost_pose(.5)
	check(not pose.is_empty() and absf(float(pose.yaw))>3.0,"ghost interpolates shortest yaw turn")
	check(not m.action(at(m,"gate",6),car).is_empty() and m.active,"immediate finish-line replay")
	m.tick(.1,grid,car)
	complete(m,car,2.0)
	check(pays==[350],"slower replay does not pay")
	m.action(grid,car,true)
	check(m.atmosphere().rain>.60,"After Dark begins wet")
	m.tick(23.5,grid,car)
	check(m.atmosphere().rain<.01 and m.atmosphere().minutes>1200.0,"After Dark clears as dusk deepens")
	complete(m,car,1.0)
	check(pays==[350,425],"independent After Dark best pays")
	m.action(grid,car)
	m.tick(80.0,grid,car)
	check(not m.active and pays==[350,425],"time limit cancels without reward")
	m.action(grid,car)
	m.tick(.1,grid,{"id":"different"})
	check(not m.active,"changing vehicles cancels")
	var reload := Race.new()
	host.add_child(reload)
	reload.save_path=save
	reload.configure(origin,func(_x:float,_z:float)->float:return 42.0,func()->bool:return true)
	check(reload.earnings==775 and not reload.ghost_pose(.5).is_empty(),"reload keeps earnings and day ghost")
	reload.action(grid,car,true)
	check(not reload.ghost_pose(.5).is_empty(),"reload keeps separate night ghost")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))

	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/archipelago.json"))
	var stream := Stream.new()
	host.add_child(stream)
	stream.configure(map)
	var nav := Nav.new()
	nav.setup()
	var sites: Array[Vector3]=[grid,at(m,"start")]
	for gate in range(7): sites.append(at(m,"gate",gate))
	for i in sites.size():
		var p := sites[i]
		stream.prime(p,0)
		for f in range(2):
			await physics_frame
		var y := floor_at(p.x,p.z)
		check(is_finite(y) and y>=0.0,"native ground supports site %d" % i)
		if i > 1:
			var previous := sites[i-1]
			nav.update(2.0,Vector2(previous.x,previous.z),Vector2(p.x,p.z))
			check(nav.path.size()>=2,"native routing connects gate %d" % (i-1))
	if failed == 0:print("PASS Pinecrest: seven gates and grounded/reachable road course, independent Day / After Dark, timed rules, ghosts, replay and persistent rewards")
	quit(failed)
