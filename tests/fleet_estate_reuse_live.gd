extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.set_physics_process(false)
	var fleet:RefCounted=game.fleet
	if not fleet or not fleet.reuse_estate:quit(3);return
	var here:=Vector3(74.5,0,-33.333)
	var away:=Vector3(62,0,-216)
	game.stream.prime(here,1)
	for i in range(80):
		await physics_frame
		fleet.tick(game,here,.22)
		if fleet.bodies.has("estate-car"):break
	var existing:CharacterBody3D=fleet.bodies.get("estate-car")
	if not existing:push_error("Estate failed to mount");quit(2);return
	var transform:=existing.global_transform
	var layer:=existing.collision_layer
	var mask:=existing.collision_mask
	fleet.tick(game,away,.22)
	var safe:bool=not existing.visible and existing.collision_layer==0 and existing.collision_mask==0 and not existing in game.land_vehicles and not fleet.bodies.has("estate-car")
	fleet.tick(game,here,.22)
	var same:bool=fleet.bodies.get("estate-car")==existing and existing.visible and existing.collision_layer==layer and existing.collision_mask==mask and existing.global_transform.is_equal_approx(transform) and existing in game.land_vehicles
	# Once driven by the player, this car must never be hidden or teleported.
	existing.set_meta("fleet_taken",true)
	existing.position+=Vector3(2.2,0,.4)
	var moved:=existing.position
	fleet.tick(game,away,.22)
	var kept:bool=existing.visible and fleet.bodies.get("estate-car")==existing and existing.position.is_equal_approx(moved)
	var okay:bool=safe and same and kept and fleet.mount_counts.get("estate-car",0)==1 and fleet.resume_counts.get("estate-car",0)==1
	DirAccess.remove_absolute(game.settings.path)
	print("ESTATE REUSE QA ","PASS" if okay else "FAIL", " dormant collision off; same car restored; moved player car retained.")
	game.queue_free()
	await process_frame
	quit(0 if okay else 2)
