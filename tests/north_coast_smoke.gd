extends SceneTree

const Mission := preload("res://north_coast_run.gd")
var failed := 0
var pay_events: Array[int] = []
var first_events: Array[bool] = []
var resets: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(test: bool, detail: String) -> void:
	if not test:
		failed += 1
		printerr("FAIL: " + detail)

func spot(mission: Node3D, key: String) -> Vector3:
	return mission.site(key).position

func state(id: String, speed: float, kind := "land", grounded := true) -> Dictionary:
	return {"id":id,"speed":speed,"kind":kind,"grounded":grounded}

func land(m: Node3D) -> void:
	var truck: String = m.vehicle_id("land")
	check(not m.action(spot(m,"start")).is_empty() and m.stage == "pickup", "dispatch starts")
	m.tick(1, spot(m,"pickup"), state("some-sedan",0))
	check(m.stage == "pickup", "generic sedan never loads cargo")
	m.tick(1, spot(m,"pickup"), state(truck,4))
	check(m.stage == "pickup", "must stop to load")
	m.tick(1, spot(m,"pickup"), state(truck,0))
	m.tick(3, spot(m,"pine"), state(truck,8))
	check(m.stage == "quarry", "quarry cannot be skipped")
	m.tick(3, spot(m,"quarry"), state(truck,8))
	m.tick(5, spot(m,"pine"), state(truck,14))
	m.tick(11, spot(m,"transfer"), state(truck,6))
	check(m.stage == "transfer", "must stop at transfer")
	m.tick(1, spot(m,"transfer"), state(truck,0))
	check(m.stage == "choose" and not m.garage_unlocked or m.stage == "choose" and pay_events.size() == 1, "land leg handoff does not unlock")

func _run() -> void:
	var save := "user://tevy_north_coast_smoke_%s.cfg" % str(OS.get_process_id())
	var m := Mission.new()
	root.add_child(m)
	m.save_path = save
	check(m.configure(Vector2(-60,400), func(_x: float, _z: float) -> float: return 5.0), "mission data loaded")
	check(absf(spot(m,"start").x - 526.0012) < .005, "native origin translates authoritative survey")
	check(m.ride("land").local.y == 5.0, "pickup seats on host surface")
	m.reset_ride.connect(func(id: String) -> void: resets.push_back(id))
	m.paid.connect(func(amount: int, first: bool) -> void: pay_events.push_back(amount); first_events.push_back(first))
	land(m)
	check(m.action(spot(m, "choose"), "", true).contains("unavailable") and m.stage == "choose", "disabled boat refuses unsupported branch")
	check(m.action(spot(m, "choose")).contains("unavailable") and m.stage == "choose", "disabled air service refuses unsupported branch")
	m.cancel()
	check(m.configure(Vector2(-60,400), func(_x: float, _z: float) -> float: return 5.0, ["boat","helicopter"]), "configure test carriers")
	land(m)
	m.action(spot(m,"choose"), "", true)
	var boat := state(m.vehicle_id("boat"),0,"boat")
	m.tick(2, spot(m,"boat_board"),boat)
	m.tick(400, spot(m,"boat_cross"),boat)
	check(m.stranded and m.stage == "cross" and pay_events.is_empty(), "post-transfer timeout can retry, no payout")
	check(not m.retry().is_empty() and m.stage == "board" and not m.stranded and m.target().remaining == 115, "retry resets carrier and adds 115 seconds")
	m.tick(2,spot(m,"boat_board"),boat)
	m.tick(10,spot(m,"boat_cross"),boat)
	m.tick(2,spot(m,"boat_arrive"),state(m.vehicle_id("boat"),6,"boat"))
	check(m.stage == "arrive","mooring must be slow")
	m.tick(2,spot(m,"boat_arrive"),boat)
	m.tick(2,spot(m,"deliver"),{},false)
	check(m.stage == "deliver" and pay_events.is_empty(),"can't deliver while swimming")
	m.tick(2,spot(m,"deliver"),{},true)
	check(pay_events == [1250] and first_events == [true],"boat pays and unlocks once")
	land(m)
	m.action(spot(m,"choose"))
	var flight := state(m.vehicle_id("helicopter"),0,"helicopter",false)
	m.tick(2,spot(m,"helicopter_board"),flight)
	m.tick(2,spot(m,"helicopter_cross")+Vector3(0,100,0),flight)
	check(m.stage == "cross", "altitude gate")
	m.tick(2,spot(m,"helicopter_cross"),flight)
	m.tick(2,spot(m,"helicopter_arrive"),flight)
	check(m.stage == "arrive","must land before carrying cargo")
	m.tick(2,spot(m,"helicopter_arrive"),state(m.vehicle_id("helicopter"),0,"helicopter"))
	m.tick(2,spot(m,"deliver"),{},true)
	m.tick(2,spot(m,"deliver"),{},true)
	check(pay_events == [1250,1100] and first_events == [true,false],"helicopter replay pays exactly once")
	check(resets.has(m.vehicle_id("land")) and resets.has(m.vehicle_id("boat")) and resets.has(m.vehicle_id("helicopter")), "all mission vehicles request reset")
	var reload := Mission.new()
	root.add_child(reload)
	reload.save_path = save
	reload.configure(Vector2(-60,400), func(_x: float, _z: float) -> float: return 5.0)
	check(reload.garage_unlocked and reload.earned == 2350 and is_finite(reload.best_time), "reload preserves proceeds, garage and best")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	if failed == 0: print("PASS North Coast Run: authored route, stop gates, both endings, invalid rides, retry and saved reward")
	quit(failed)
