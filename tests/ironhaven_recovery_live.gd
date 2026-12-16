extends SceneTree

var world:Node3D

func _initialize()->void:call_deferred("run")

func ok(condition:bool,msg:String)->bool:
	if not condition:
		push_error("IRONHAVEN QA: "+msg+" at "+str(world.player.position)+" "+world.atlas_notice)
		quit(2)
	return condition

func press()->void:
	Input.action_press("job")
	for i in 2:await physics_frame
	Input.action_release("job")
	for i in 2:await physics_frame

func run()->void:
	world=load("res://sunport.tscn").instantiate()
	root.add_child(world)
	world.people.enabled=false
	world.traffic.enabled=false
	while world.warming:await process_frame
	await world.visit_region(["Ironhaven recovery board",204.92,412.01])
	for i in 12:await physics_frame
	var start_cash:int=world.garage_balance()
	await press()
	if not ok(world.iron_recovery.stage==1 and world.iron_cargo!=null,"start and load real Tevy crate"):return
	var fresh:RefCounted=load("res://ironhaven_recovery.gd").new()
	fresh.configure(world.iron_recovery.path)
	if not ok(fresh.stage==1,"order state survives reload"):return
	var pickup:Array[Vector2]=[Vector2(214,415),Vector2(219,418),Vector2(224,419),Vector2(227,424)]
	if not ok(await world.smoke_walk(pickup),"forward route to the freight yard"):return
	if "--iron-frame" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Ironhaven-Relay-Crate.jpg",.92)
	await press()
	if not ok(world.iron_recovery.stage==2 and not is_instance_valid(world.iron_cargo) and is_instance_valid(world.iron_carried),"crate picked up, not left behind"):return
	var delivery:Array[Vector2]=[Vector2(224,419),Vector2(218,414),Vector2(216,405),Vector2(217,393),Vector2(220,385),Vector2(222,378)]
	if not ok(await world.smoke_walk(delivery),"freight yard to harbour handover"):return
	await press()
	if not ok(world.iron_delivered!=null and world.iron_carried==null,"delivered crate is visibly on the handover pallet"):return
	if not ok(world.iron_recovery.stage==3 and world.garage_balance()==start_cash+145,"one payout"):return
	fresh.configure(world.iron_recovery.path)
	if not ok(fresh.stage==3 and fresh.earned()==145,"receipt persisted"):return
	if "--iron-frame" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Ironhaven-Recovery.jpg",.92)
	await press()
	if not ok(world.garage_balance()==start_cash+145,"repeated J cannot pay again"):return
	DirAccess.remove_absolute(world.iron_recovery.path)
	print("IRONHAVEN RECOVERY PASS: actual walking route, original Tevy crate, durable receipt and single $145 payout")
	quit()
