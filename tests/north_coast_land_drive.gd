extends SceneTree

var game:Node3D

func _initialize()->void:
	call_deferred("run")

func frames(count:int)->void:
	for i in count:await physics_frame

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	if game.people:game.people.enabled=false
	if game.traffic:game.traffic.enabled=false
	await frames(10)
	var mission:Node3D=game.coast_mission
	var dispatch:Vector3=mission.site("start").position
	await game.visit_region(["Quarry Dispatch QA",dispatch.x,dispatch.z])
	await frames(24)
	mission.action(game.player.position,"",false)
	var truck:CharacterBody3D=game.quarry_truck
	if not truck:
		push_error("Quarry pickup not loaded")
		quit(2)
		return
	var p:=truck.position+truck.basis.x*2.1
	var h:float=game.floor_ray(Vector2(p.x,p.z))
	game.player.position=Vector3(p.x,h+.05,p.z)
	await frames(12)
	game.toggle_seat()
	await frames(4)
	if not game.entered or not mission.stage=="quarry":
		push_error("Could not load original pickup")
		quit(2)
		return
	var stages:=["quarry","pine","transfer"]
	for stage in stages:
		if mission.stage!=stage:continue
		var target:Vector3=mission.site(stage).position
		var ok:=await follow_road(truck,target,stage)
		if not ok:
			push_error("Native car could not finish "+stage+"; ended at "+str(truck.position))
			quit(2)
			return
	if mission.stage!="choose":
		push_error("Native drive did not reach carrier choice")
		quit(2);return
	print("NORTH COAST LAND LIVE PASS: all three road gates reached in the original pickup")
	quit(0)

func follow_road(truck:CharacterBody3D,target:Vector3,stage:String)->bool:
	var goal:=Vector2(target.x,target.z)
	var start:=Vector2(truck.position.x,truck.position.z)
	game.nav.reset()
	game.nav.update(0,start,goal)
	var path:PackedVector2Array=game.nav.path
	if path.size()<2:return false
	var idx:=0
	var last_idx:=0
	var idle:=0
	var travelled:=0.0
	var prior:=start
	for i in range(6500):
		if game.coast_mission.stage!=stage:
			await stop()
			print("NORTH COAST DRIVE: ",stage," distance ",travelled," m")
			return true
		var now:=Vector2(truck.position.x,truck.position.z)
		travelled+=prior.distance_to(now)
		prior=now
		while idx<path.size()-1 and now.distance_to(path[idx])<6.0:
			idx+=1
		if idx!=last_idx:idle=0
		last_idx=idx
		idle+=1
		if idle>650 or truck.position.y<-4:break
		var aim:=path[idx]
		if idx==path.size()-1 and now.distance_to(aim)<5.5:aim=goal
		var delta:=aim-now
		var wanted:=atan2(delta.x,delta.y)
		var angle:=wrapf(wanted-truck.rotation.y,-PI,PI)
		var target_speed:=10.0
		if absf(angle)>.27:target_speed=5.2
		if absf(angle)>1.22:target_speed=2.6
		if stage=="transfer" and now.distance_to(goal)<18.0:target_speed=2.0
		if absf(game.speed)>target_speed+1.2:
			Input.action_release("ahead")
			Input.action_press("brake",.37)
		else:
			Input.action_release("brake")
			Input.action_press("ahead",clampf(target_speed/19.0,.15,1))
		if angle>0.018:
			Input.action_press("left",clampf(angle*2.7,.06,1))
			Input.action_release("right")
		elif angle<-.018:
			Input.action_press("right",clampf(-angle*2.7,.06,1))
			Input.action_release("left")
		else:
			Input.action_release("left")
			Input.action_release("right")
		await physics_frame
	await stop()
	return game.coast_mission.stage!=stage

func stop()->void:
	for a in ["left","right","ahead"]:Input.action_release(a)
	Input.action_press("brake")
	await frames(55)
	Input.action_release("brake")
