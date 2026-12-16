extends SceneTree

var game:Node3D
var gaps:Array[float]=[]
var last:int=0
var running:=false

func _initialize()->void:
	call_deferred("run")

func sample()->void:
	var now:=Time.get_ticks_usec()
	if running and last>0:gaps.append(float(now-last)/1000.0)
	last=now

func report(name:String)->void:
	running=false
	gaps.sort()
	var total:=0.0
	var stalls:=0
	for t in gaps:
		total+=t
		if t>100.0:stalls+=1
	if not gaps.is_empty():
		print("COLD %s: %.2f fps p99 %.2f ms worst %.2f ms >100ms %d" % [name,
			1000.0*gaps.size()/total,gaps[floori((gaps.size()-1)*.99)],gaps[-1],stalls])
	gaps.clear()

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	process_frame.connect(sample)
	var palm:bool="--palm" in OS.get_cmdline_user_args()
	var hill:bool="--hill" in OS.get_cmdline_user_args() or palm
	running=true
	if hill:
		var place:Array=["Palm frontage",-599,218] if palm else ["Crestview pilot",328,-515]
		await game.visit_region(place)
		if game.atlas_notice!=place[0]:quit(2);return
		game.player_yaw=-PI/2.0
		for i in 330:
			await physics_frame
			game.cam_orbit=sin(float(i)/330*TAU)*1.3
		report("Palm first arrival and look" if palm else "Crestview first arrival and look")
	else:
		var deck_p:=Vector2(1,23)
		await game.visit_region(["Working Quay",0,16])
		game.player.position=Vector3(deck_p.x,game.floor_ray(deck_p)+.065,deck_p.y)
		for i in 7:await physics_frame
		if not game.marine.toggle_boat(game.player) or not game.marine.aboard:quit(2);return
		var start:Vector3=game.marine.boat.position
		Input.action_press("ahead")
		for i in 670:await physics_frame
		Input.action_release("ahead")
		var distance:float=game.marine.boat.position.distance_to(start)
		print("COLD BOAT DISTANCE %.1f m" % distance)
		report("first quay arrival and boat departure")
		if distance<110.0:quit(2);return
	game.queue_free()
	await process_frame
	quit(0)
