extends Node
## End-to-end run of masterplan step 2, through the real input actions:
## godot --headless --path . res://masterplan/estuary_play.tscn -- --play-qa
## --play-capture (with a display) also saves frames to --capture-dir=<path>.

var game:Node3D
var capture_dir:=""

func run(host:Node3D)->void:
	game=host
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
	Engine.physics_ticks_per_second=240
	Engine.time_scale=4.0
	Engine.max_physics_steps_per_frame=32
	await frames(90)
	if "--leg=basin" in OS.get_cmdline_user_args():
		await basin_loop()
		return
	if "--leg=descent" in OS.get_cmdline_user_args():
		await descent_run()
		return
	if "--leg=palm" in OS.get_cmdline_user_args():
		await start_at_palm()
		await palm_and_home()
		return
	print("  town: %d buildings (%d on Palm, %d in basin villages), %d trees, %d quay sections" % [game.town.building_count,game.town.palm_count,game.town.village_count,game.town.tree_count,game.town.quay_top.size()])
	await views()
	if not check(game.player.is_on_floor() and game.sedan.is_on_floor(),"spawn footing on Civic square"):return
	await shot("01-civic")
	if not check(game.ferry!=null and game.ferry.ready_to_sail,"ferry configured"):return
	if not check(ferry_water_clear(),"ferry hull stays over water between berths"):return

	# Food Row delivery, on foot.
	place_player(Layout.FOOD_ROW)
	await frames(90)
	if not check(game.player.is_on_floor(),"Food Row footing"):return
	await shot("02-food-row")
	game.use_delivery()
	if not check(game.job==1,"pick up at Food Row"):return
	if not check(await walk([Vector2(332,459),Vector2(339,468),Layout.WORKING_QUAY]),"walk Food Row to Working Quay"):return
	game.use_delivery()
	if not check(game.job==2 and game.load_delivery_state()==2,"deliver at Working Quay and reload progress"):return
	await shot("03-working-quay")

	# Sedan: Civic square, harbour street, ferry court, car deck.
	game.reset_run()
	await frames(90)
	game.player.position=game.sedan.position+game.sedan.basis.x*2.0+Vector3.UP*.1
	await frames(30)
	game.toggle_seat()
	if not check(game.entered,"board the sedan"):return
	var out:Array[Vector2]=[Vector2(283,378),Vector2(301,394),Vector2(318,412),Vector2(325,433),Vector2(339,443),Vector2(352,451),Vector2(360.5,452)]
	if not check(await drive(out.map(world),"to Sunport ferry court"),"drive Civic to Sunport ferry court"):return
	await shot("04-sunport-court")
	if not check(await drive(deck_path(0),"onto ferry"),"drive up the ramp onto the car deck"):return
	if not check(await sail(1),"carry the sedan to Palm"):return
	await shot("05-palm-arrival")
	await palm_and_home()

## Step 3: the regional road around the basin, and each branch out and back.
func basin_loop()->void:
	game.player.position=game.sedan.position+game.sedan.basis.x*2.0+Vector3.UP*.1
	await frames(30)
	game.toggle_seat()
	if not check(game.entered,"board the sedan"):return
	var legs:=[
		["Civic to Crestview",[Vector2(283,378),Vector2(256,354),Vector2(229,340),Vector2(212,320),Vector2(222,299),Vector2(237,280)]],
		["Crestview back to Civic",[Vector2(222,299),Vector2(212,320),Vector2(229,340),Vector2(256,354),Vector2(283,378)]],
		["Civic up to Basantapur",[Vector2(288,385),Vector2(283.3,376),Vector2(284.4,363),Vector2(286,345),Vector2(300,318),Vector2(329,285)]],
		["Basantapur court and back",[Vector2(310,292),Vector2(290,287),Vector2(310,292),Vector2(329,285)]],
		["down to the Pinecrest junction",[Vector2(355,267),Vector2(388,252)]],
		["Pinecrest climb to North Ridge",[Vector2(383,239),Vector2(366,231),Vector2(351,231),Vector2(332,224),Vector2(314,214),Vector2(295,222),Vector2(276,217),Vector2(266,225)]],
		["back down to the junction",[Vector2(276,217),Vector2(295,222),Vector2(314,214),Vector2(332,224),Vector2(351,231),Vector2(366,231),Vector2(383,239),Vector2(388,252)]],
		["across the upstream bridge",[Vector2(407,248),Vector2(419,248),Vector2(435,249),Vector2(458,258),Vector2(499,271)]],
		["airfield turnoff and back",[Vector2(540,267),Vector2(572,269),Vector2(599,282),Vector2(572,269),Vector2(540,267),Vector2(499,271)]],
		["east bank to Saltwick junction",[Vector2(531,300),Vector2(561,338),Vector2(582,377)]],
		["Saltwick and back",[Vector2(565,384),Vector2(544,386),Vector2(532,404),Vector2(544,386),Vector2(565,384),Vector2(582,377)]],
		["down to Ironhaven",[Vector2(594,419),Vector2(597,452)]],
		["Ironhaven truck loop",[Vector2(623,455),Vector2(647,466),Vector2(654,488),Vector2(638,509),Vector2(613,500),Vector2(585,474),Vector2(597,452)]],
	]
	# --from=N starts at leg N (1-based): the sedan is set down where leg N-1 ends.
	var first:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="):first=clampi(arg.trim_prefix("--from=").to_int()-1,0,legs.size()-1)
	if first>0:
		var prev:Array=legs[first-1][1]
		var at:Vector2=world(prev[prev.size()-1])
		var ahead:Vector2=world(legs[first][1][0])
		var car:=game.sedan as CharacterBody3D
		var y:float=game.terrain.ground(prev[prev.size()-1])+1.2
		car.global_transform=Transform3D(Basis(Vector3.UP,atan2(-(ahead-at).x,-(ahead-at).y)),Vector3(at.x,y,at.y))
		car.velocity=Vector3.ZERO
		if "speed" in game:game.speed=0.0
		await frames(60)
		print("  from leg %d: %s" % [first+1,legs[first][0]])
	for leg in legs.slice(first):
		var points:Array=leg[1].map(world)
		if not check(await drive(points,leg[0]),leg[0]):return
		await shot("basin-"+String(leg[0]).to_snake_case())
	print("MASTERPLAN BASIN PASS: Crestview, Basantapur, Pinecrest and North Ridge, upstream bridge, airfield, Saltwick and the Ironhaven truck loop by sedan")
	get_tree().quit()

## Rerun only the Palm legs: sedan on the Palm court, ferry fetched to Palm.
func start_at_palm()->void:
	var f:Node3D=game.ferry
	f._depart(1)
	for i in 120000:
		if not f.underway:break
		await get_tree().physics_frame
	var at:=shore_exit(1)
	game.sedan.position=Vector3(at.x,game.height_at(at.x,at.y)+.3,at.y)
	game.sedan.rotation.y=atan2(-f._data.ports[1].normal[0],-f._data.ports[1].normal[1])
	game.player.position=game.sedan.position+game.sedan.basis.x*2.0+Vector3.UP*.1
	await frames(60)
	game.toggle_seat()
	check(game.entered and f.port==1,"start at Palm with the ferry moored")

func palm_and_home()->void:
	var village:Array=[shore_exit(1),world(Vector2(385,584)),world(Vector2(385,590)),world(Vector2(378,591)),world(Vector2(366,592))]
	if not check(await drive(village,"to Palm village"),"drive off and follow the village lane"):return
	# Round the turning circle and head back east.
	var loop:Array=[Vector2(358,595),Vector2(354.5,592.5),Vector2(358,590),Vector2(366,591.2)].map(world)
	if not check(await drive(loop,"Palm turning circle"),"turn at the Palm turning circle"):return
	await shot("06-palm-village")
	var back:Array=[world(Vector2(378,591)),world(Vector2(385,588)),world(Vector2(385,582))]
	if not check(await drive(back,"back to Palm court"),"return to the Palm ferry court"):return
	if not check(await drive(deck_path(1),"onto return ferry"),"drive onto the return ferry"):return
	if not check(await sail(0),"carry the sedan back to Sunport"):return
	var home:Array=[shore_exit(0)]
	home.append_array([Vector2(352,451),Vector2(339,443),Vector2(325,433),Vector2(318,412),Vector2(301,394),Vector2(285,380)].map(world))
	if not check(await drive(home,"home to Civic"),"drive off and climb back to Civic"):return
	await shot("07-civic-return")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.progress_path))
	print("MASTERPLAN PLAY PASS: Food Row delivery on foot; sedan Civic -> Sunport -> Palm village -> Sunport -> Civic with both ferry crossings")
	get_tree().quit()

const Layout:=preload("res://masterplan/estuary_play.gd")

func world(p:Vector2)->Vector2:
	return game.world_xz(p)

func check(ok:bool,reason:String)->bool:
	if ok:
		print("  ok  ",reason)
	else:
		push_error("MASTERPLAN PLAY FAIL: %s (player %s, sedan %s)" % [reason,game.player.position,game.sedan.position])
		get_tree().quit(2)
	return ok

func frames(n:int)->void:
	for i in n:await get_tree().physics_frame

func place_player(p:Vector2)->void:
	var at:=world(p)
	game.player.position=Vector3(at.x,game.height_at(at.x,at.y)+.3,at.y)
	game.player.velocity=Vector3.ZERO
	game.cam_orbit=0

func walk(points:Array)->bool:
	for px:Vector2 in points:
		var point:=world(px)
		var arrived:=false
		for i in 12000:
			var offset:=point-Vector2(game.player.position.x,game.player.position.z)
			if offset.length()<.5:
				arrived=true
				break
			game.player_yaw=atan2(offset.x,offset.y)
			Input.action_press("ahead")
			await get_tree().physics_frame
		Input.action_release("ahead")
		if not arrived:
			push_error("Footpath blocked at %s toward %s" % [game.player.position,point])
			return false
	await frames(30)
	return game.player.is_on_floor()

func release_drive()->void:
	for action in ["ahead","reverse","left","right","brake"]:Input.action_release(action)

func drive(points:Array,leg:String,cruise:=8.5)->bool:
	for n in points.size():
		var point:Vector2=points[n]
		var last:=n==points.size()-1
		var arrived:=false
		for i in 30000:
			var car:CharacterBody3D=game.sedan
			var offset:=point-Vector2(car.position.x,car.position.z)
			if offset.length()<(1.6 if last else 4.0):
				arrived=true
				break
			var error:=wrapf(atan2(offset.x,offset.y)-car.rotation.y,-PI,PI)
			var limit:float=3.0 if absf(error)>.45 or (last and offset.length()<12) else (cruise if offset.length()>25.0 else minf(cruise,8.5))
			release_drive()
			if game.speed<limit:Input.action_press("ahead",.55)
			elif game.speed>limit+1.5:Input.action_press("brake")
			var turn:=clampf(-error*2.2,-1,1)
			if turn>0:Input.action_press("right",turn)
			elif turn<0:Input.action_press("left",-turn)
			await get_tree().physics_frame
		if not arrived:
			release_drive()
			push_error("%s: stuck at %s (speed %.1f) heading for %s" % [leg,game.sedan.position,game.speed,point])
			for k in game.sedan.get_slide_collision_count():
				var hit:KinematicCollision3D=game.sedan.get_slide_collision(k)
				var body:Node=hit.get_collider()
				print("  touching ",body.get_path()," normal ",hit.get_normal()," at ",hit.get_position())
			var space:=game.get_world_3d().direct_space_state
			for low in [game.sedan.position+Vector3.UP*.05]:
				for ang in range(-180,180,30):
					var dir:Vector3=game.sedan.basis.z.rotated(Vector3.UP,deg_to_rad(ang))
					var q:=PhysicsRayQueryParameters3D.create(low,low+dir*6.0,1,[game.sedan.get_rid(),game.player.get_rid()])
					var hit:=space.intersect_ray(q)
					if not hit.is_empty():print("  low ray ",ang," hits ",hit.collider.get_path()," at ",hit.position)
			for ang in range(-180,180,30):
				var dir:Vector3=game.sedan.basis.z.rotated(Vector3.UP,deg_to_rad(ang))
				var q:=PhysicsRayQueryParameters3D.create(game.sedan.position+Vector3.UP*.45,game.sedan.position+Vector3.UP*.45+dir*6.0,0xffffffff,[game.sedan.get_rid(),game.player.get_rid()])
				var hit:=space.intersect_ray(q)
				if not hit.is_empty():print("  ray ",ang," hits ",hit.collider.get_path()," ",hit.collider.get_parent().scene_file_path," at ",hit.position)
			return false
	release_drive()
	Input.action_press("brake")
	for i in 2400:
		if absf(game.speed)<.2:break
		await get_tree().physics_frame
	Input.action_release("brake")
	return true

func deck_path(port:int)->Array:
	var f:Node3D=game.ferry
	return [f._offset(port,-7.0),f._offset(port,8.0),f._offset(port,24.0),f._offset(port,42.0)]

func shore_exit(port:int)->Vector2:
	return game.ferry._offset(port,-12.0)

func sail(to:int)->bool:
	var f:Node3D=game.ferry
	if not f.try_car(game.sedan,game.speed) or not f.carrying_car:return false
	for i in 120000:
		if f.port==to and not f.carrying_car:
			await frames(60)
			return game.sedan.is_on_floor()
		await get_tree().physics_frame
	return false

func ferry_water_clear()->bool:
	var data:Dictionary=game.ferry.route_override
	for sample:Array in data.samples:
		var forward:=Vector2(sin(sample[2]),cos(sample[2]))
		for along in [-40.0,0.0,32.0]:
			var p:Vector2=Vector2(sample[0],sample[1])+forward*along
			var ref:Vector2=p/game.Layout.SCALE+game.Layout.ORIGIN
			if game.terrain.land_profile(ref).x>0:
				push_error("Ferry hull over land at %s" % ref)
				return false
	return true

## Fixed establishing views, saved only when capturing.
func views()->void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
	var cam:Camera3D=game.camera
	var keep:=cam.global_transform
	game.warming=true
	var spots:=[
		["00-plan",Vector2(330,470),Vector3(0,1300,1),0.0],
		["00-harbour-from-water",Vector2(322,455),Vector3(330,60,250),0.0],
		["00-square",Vector2(296,393),Vector3(-48,9,-40),0.0],
		["00-main-street",Vector2(318,420),Vector3(-38,34,-52),0.0],
		["00-food-row",Vector2(335,463),Vector3(-26,7,-22),0.0],
		["00-palm",Vector2(390,598),Vector3(80,45,-150),0.0],
	]
	for spot in spots:
		var aim:Vector2=world(spot[1])
		var y:float=game.height_at(aim.x,aim.y)
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL if spot[0]=="00-plan" else Camera3D.PROJECTION_PERSPECTIVE
		cam.size=1250.0
		cam.position=Vector3(aim.x,y,aim.y)+spot[2]
		cam.look_at(Vector3(aim.x,y,aim.y))
		for i in 30:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [capture_dir,spot[0]],.9)
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.global_transform=keep
	game.warming=false

func shot(label:String)->void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
	await frames(40)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [capture_dir,label],.9)

## Step 4: Pinecrest Descent on the estuary route, start board to finish.
func descent_run()->void:
	var d:Node3D=game.descent
	if not check(d!=null,"descent configured"):return
	var grid:Vector3=d.site("grid").position
	game.sedan.position=grid+Vector3.UP*.6
	game.player.position=game.sedan.position+game.sedan.basis.x*2.0+Vector3.UP*.1
	await frames(30)
	game.toggle_seat()
	if not check(game.entered,"board the sedan at North Ridge"):return
	await frames(30)
	var reply:String=d.action(game.sedan.position,game.vehicle_state(),false)
	if not check(d.active,"start Pinecrest Descent ("+reply+")"):return
	# Follow the road itself; every gate sits on one of these points.
	var route:Array=[Vector2(276,217),Vector2(295,222),Vector2(314,214),Vector2(332,224),Vector2(351,231),Vector2(366,231),Vector2(383,239),Vector2(388,252)].map(world)
	if not check(await drive(route,"Pinecrest Descent",15.0),"drive all seven gates"):return
	await frames(60)
	if not check(not d.active and d.earnings>0,"finish and get paid ($%d, step %d, %.1f s)" % [d.earnings,d.step,d.elapsed]):return
	await shot("descent-finish")
	print("MASTERPLAN DESCENT PASS: North Ridge down to Pinecrest in %.1f s, $%d" % [d._best.day.time,d.earnings])
	get_tree().quit()
