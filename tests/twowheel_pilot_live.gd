extends SceneTree

const PILOT:=preload("res://twowheel.gd")
var game:Node3D

func _initialize()->void:
	call_deferred("run")

func frames(n:int)->void:
	for i in n:await physics_frame

func press(key:String,down:bool,strength:=1.)->void:
	var event:=InputEventAction.new()
	event.action=key
	event.pressed=down
	event.strength=strength if down else 0.
	Input.parse_input_event(event)

func interact()->void:
	press("interact",true)
	await frames(2)
	press("interact",false)
	await frames(2)

func verify(ok:bool,why:String)->bool:
	if not ok:
		push_error("TWOWHEEL TEST: "+why)
		quit(2)
	return ok

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	if not verify(game.mobility_bikes!=null,"root did not install opted-in layer"):return
	game.traffic.enabled=false
	game.people.enabled=false
	var layer:Node3D=game.mobility_bikes
	await frames(4)
	for slug:String in PILOT.SPECS:
		var spec:Dictionary=PILOT.SPECS[slug]
		var p:=Vector3(spec.p.x,0.,spec.p.y)
		game.stream.prime(p,1)
		await frames(2)
		var landed:=false
		for side in [1.,-1.]:
			var pad:=p+Basis(Vector3.UP,spec.yaw)*Vector3(side*1.30,0.,0.)
			var y:float=game.floor_ray(Vector2(pad.x,pad.z))
			if not is_finite(y) or game.water_at(Vector2(pad.x,pad.z)):continue
			game.player.global_position=Vector3(pad.x,y+.10,pad.z)
			game.player.velocity=Vector3.ZERO
			for frame in 160:
				if layer.rides.has(slug) and not layer.hud_hint(game.player).is_empty():break
				await frames(1)
			if layer.rides.has(slug) and not layer.hud_hint(game.player).is_empty():
				landed=true
				break
		if not verify(landed,slug+" could not achieve a dry on-foot boarding point at "+str(p)+" floor "+str(game.floor_ray(spec.p))+" loaded "+str(layer.rides.has(slug))):return
		await interact()
		if not verify(layer.aboard and layer.active_actor()!=null and layer.ride_state().id=="fleet-"+slug,slug+" F boarding failed"):return
		if "--graphics-human-motion-qa" in OS.get_cmdline_user_args():
			if not verify(game.human_preview and layer.pose_driver.skel==game.human_preview.skeleton and game.human_preview.visual.visible and not game.human_preview.base.visible,slug+" animated rider did not choose the human rig"):return
		var body:CharacterBody3D=layer.active_actor()
		await interact()
		await frames(6)
		if not verify(not layer.aboard and game.player.is_on_floor(),slug+" immediate stopped dismount failed"):return
		await interact()
		if not verify(layer.aboard,slug+" could not reboard after stationary exit"):return
		var start:=body.global_position
		var heading:=body.rotation.y
		press("ahead",true,.55)
		await frames(72)
		if not verify(absf(layer.speed)>2.0,slug+" acceleration failed at "+str(body.position)+" speed "+str(layer.speed)):return
		await interact()
		if not verify(layer.aboard,slug+" allowed moving dismount"):return
		press("right",true,.45)
		await frames(51)
		press("right",false)
		press("ahead",false)
		var delta:=body.global_position-start
		if not verify(Vector2(delta.x,delta.z).length()>4.0,slug+" ride did not travel 4 m: "+str(delta)):return
		if not verify(absf(angle_difference(heading,body.rotation.y))>.05,slug+" did not steer"):return
		press("brake",true)
		await frames(55)
		press("brake",false)
		if not verify(absf(layer.speed)<.15,slug+" braking failed"):return
		if slug=="mountain-bicycle":
			var grade_run:=Vector2(-46.95448,-1127.6)
			var grade_height:float=game.floor_ray(grade_run)
			body.position=Vector3(grade_run.x,grade_height+.085,grade_run.y)
			body.rotation.y=1.42920367
			body.velocity=Vector3.ZERO
			await frames(12)
			var below:=body.position
			press("ahead",true,.53)
			await frames(103)
			press("ahead",false)
			press("brake",true)
			await frames(56)
			press("brake",false)
			if not verify(body.position.y>below.y+.17,slug+" did not start uphill from rest: "+str(body.position-below)):return
			var high_y:=body.position.y
			body.rotate_y(PI)
			press("ahead",true,.50)
			await frames(103)
			press("ahead",false)
			press("brake",true)
			await frames(56)
			press("brake",false)
			if not verify(body.position.y<high_y-.15,slug+" did not ride back down: "+str(high_y-body.position.y)):return
			print("TWOWHEEL PINECREST GRADE PASS recovered %.2f m of altitude on return" % [high_y-body.position.y])
		await interact()
		if not verify(not layer.aboard and game.player.visible and game.player.collision_layer==1 and game.player.is_on_floor(),slug+" dry dismount failed at "+str(body.position)):return
		print("TWOWHEEL PASS ",slug," travelled ",Vector2(delta.x,delta.z).length()," m, grade delta ",delta.y," m, yaw ",angle_difference(heading,body.rotation.y))
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(game.settings.path)
	print("TWOWHEEL PILOT PASS")
	quit()
