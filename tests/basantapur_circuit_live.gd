extends SceneTree

var game:Node3D
var samples:Array[float]=[]
var prev:=0
var sampling:=false

func sample()->void:
	var now:=Time.get_ticks_usec()
	if sampling and prev>0:
		var ms:float=(now-prev)/1000.0
		samples.append(ms)
		if ms>45.0:
			print("CIRCUIT HITCH %.1f ms at %s sector %s waiting %s / staged %s / mount %.1f" % [ms,game.current_focus().position,game.stream.cell,game.stream.waiting.size(),game.stream.staged.size(),game.stream.mount_peak_ms])
	prev=now

func report(title:String)->void:
	if samples.is_empty():return
	var total:=0.0
	for ms in samples:total+=ms
	samples.sort()
	print("CIRCUIT PACE %s %.1f FPS p99 %.1f ms worst %.1f ms" % [title,1000.0*samples.size()/total,samples[floori((samples.size()-1)*.99)],samples[-1]])
	samples.clear()

func _initialize()->void: call_deferred("run")
func fail(message:String)->void:
	push_error("BASANTAPUR CIRCUIT: "+message)
	quit(2)

func wait_ticks(n:int)->void:
	for i in n: await physics_frame

func settle()->void:
	for key in ["ahead","left","right","brake"]:Input.action_release(key)

func press(action:String)->void:
	Input.action_press(action)
	await wait_ticks(2)
	Input.action_release(action)
	await wait_ticks(2)

func sail(goal:Vector2,radius:float,top:float)->bool:
	var boat:CharacterBody3D=game.marine.boat
	for i in 2000:
		var delta:=goal-Vector2(boat.position.x,boat.position.z)
		var dist:=delta.length()
		var angle:=wrapf(atan2(delta.x,delta.y)-boat.rotation.y,-PI,PI)
		settle()
		if dist<radius and absf(game.marine.boat_speed)<1.05:return true
		if absf(angle)>.020:Input.action_press("left" if angle>0 else "right",clampf(absf(angle)*1.9,.07,1.0))
		if absf(angle)<.65 and dist>radius*.71:
			Input.action_press("ahead",clampf(minf(top,(dist-radius*.65)*.64)/21.0,.14,.74))
		elif absf(game.marine.boat_speed)>1:Input.action_press("brake",.43)
		await physics_frame
	settle()
	print("Boat stop failure ",boat.position," yaw ",boat.rotation.y)
	return false

func line(points:Array)->Array[Vector2]:
	var route:Array[Vector2]=[]
	for p in points:route.append(Vector2(874-p[1],-470.5+p[0]))
	return route

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.people.enabled=false
	game.traffic.enabled=false
	if DisplayServer.get_name()!="headless":process_frame.connect(sample)
	var boat:CharacterBody3D=game.marine.boat
	boat.position=Vector3(674,float(game.map.sea)+.10,-469)
	boat.rotation.y=PI*.5
	game.player.position=boat.position+Vector3(0,0,2.2)
	await press("interact")
	if not game.marine.aboard:fail("could not board");return
	sampling=true
	if not await sail(Vector2(721,-459.5),2.4,13):fail("offshore approach");return
	if not await sail(Vector2(733.8,-463.55),1.15,4.8):fail("dock alignment");return
	report("first-visit coastal approach")
	print("Dock stop ",boat.position," yaw ",boat.rotation.y)
	await press("interact")
	await wait_ticks(8)
	print("Dock exit ",game.player.position," swimming ",game.marine.swimming)
	if game.marine.aboard or game.marine.swimming or not game.player.is_on_floor():fail("could not step out directly to dock");return
	if DisplayServer.get_name()!="headless" and "--circuit-frames" in OS.get_cmdline_user_args():
		sampling=false
		await RenderingServer.frame_post_draw
		var began:=Time.get_ticks_usec()
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Basantapur-Water-Arrival.jpg",.92)
		print("CIRCUIT screenshot readback + JPEG %.1f ms (excluded)" % ((Time.get_ticks_usec()-began)/1000.0))
		await wait_ticks(3)
		prev=Time.get_ticks_usec()
		sampling=true
	var arrive:Array[Vector2]=[Vector2(746.43,-468.77),Vector2(750.78,-469.42),Vector2(762,-469)]
	if not await game.smoke_walk(arrive):fail("dock to crest");return
	var stages:Array=[
		["landing to palace",[[1.5,104],[-8,97],[3,91],[7,82],[7,65],[4,42],[2,31],[-12,24],[-11,17],[-12,10]]],
		["palace to Taleju",[[-11,17],[-12,24],[-34,24],[-51,24],[-59,21],[-64,12],[-57,-5],[-51,-13],[-42.5,-17.5],[-24,-40],[-13,-43],[-3,-40],[12,-40],[21,-47]]],
		["Taleju to Maru",[[12,-40],[-3,-40],[-13,-43],[-24,-40],[-42.5,-17.5],[-51,-13],[-57,-5],[-66,-6],[-80,-16],[-96,-28],[-113,-39],[-132,-42],[-149,-36],[-162,-24],[-172,-11],[-176,6],[-177,22],[-159,8],[-147,2],[-138,10],[-134,21],[-132,34]]],
		["Maru to Kumari Ghar",[[-135.5,34.4],[-131,48],[-122,62],[-117,81],[-106,76],[-100,74.5],[-88,67]]],
	]
	for stage in stages:
		if not await game.smoke_walk(line(stage[1])):fail(stage[0]);return
		print("BASANTAPUR WALK PASS: ",stage[0])
	report("grounded circuit")
	if DisplayServer.get_name()!="headless" and "--circuit-frames" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Basantapur-Circuit.jpg",.92)
	print("BASANTAPUR CIRCUIT PASS: offshore approach, dry dock exit, palace, Taleju, Maru and Kumari Ghar")
	quit()
