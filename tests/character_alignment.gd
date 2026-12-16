extends SceneTree
func _initialize()->void:
	call_deferred("check")
func check()->void:
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	for i in 90:await physics_frame
	var person:=game.player.get_child(1) as Node3D
	print("ACTOR=",game.player.position," grounded=",game.player.is_on_floor()," floor=",game.floor_ray(Vector2(game.player.position.x,game.player.position.z))," visual=",person.position)
	for mesh in person.find_children("*","MeshInstance3D",true,false):
		var a:AABB=mesh.global_transform*mesh.get_aabb()
		print("MESH ",mesh.name," base=",a.position.y," h=",a.size.y)
	var checked:=0
	for sk in person.find_children("*","Skeleton3D",true,false):
		for i in sk.get_bone_count():
			var n:String=sk.get_bone_name(i)
			if "ankle" in n.to_lower() or "foot" in n.to_lower() or "toe" in n.to_lower():
				var p:Vector3=sk.global_transform*sk.get_bone_global_pose(i).origin
				print("FOOT ",n," y=",p.y)
				if "toe" in n.to_lower():
					if absf(p.y-game.player.position.y)>.13:
						push_error("Tevy rig toes not near actor footing")
						quit(2);return
					checked+=1
	quit(0 if checked>=2 and game.player.is_on_floor() else 2)
