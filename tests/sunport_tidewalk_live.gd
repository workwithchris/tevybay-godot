extends SceneTree
var game:Node3D
var samples:Array[float]=[]
var last:=0
var active:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->bool:
	if not ok:
		push_error("TIDEWALK QA: "+label+" at "+str(game.player.position))
		quit(2)
	return ok
func sample()->void:
	var now:=Time.get_ticks_usec()
	if active and last>0:samples.append((now-last)/1000.0)
	last=now
func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["Tideworks Passage",24.25,-9.95])
	for i in 10:await physics_frame
	if not check(game.sunport_tidewalk!=null and game.sunport_tidewalk.strips==9,"all joined decks present"):return
	game.job=2
	game.destination=-1
	if DisplayServer.get_name()!="headless":process_frame.connect(sample)
	active=true
	if not check(game.atlas.local_walks.size()==3,"atlas contains passage, crossing and shoreline walks"):return
	var inbound:Array[Vector2]=[Vector2(17,-8.5),Vector2(.3,-8.9),Vector2(.3,9.1),Vector2(15.5,9.2)]
	if not check(await game.smoke_walk(inbound),"Tideworks to the original marked crossing and western entrance"):return
	var deck:Array[Vector2]=[Vector2(15.5,13.85),Vector2(30,15.75),Vector2(46,18.5),Vector2(47.5,18.8),Vector2(47.5,21.45)]
	if not check(await game.smoke_walk(deck),"western entrance to public lookout"):return
	if not check(not game.marine.swimming,"lookout not a swim surface"):return
	var east:Array[Vector2]=[Vector2(47.5,18.8),Vector2(53,19),Vector2(53,9.8),Vector2(69,9.8),Vector2(69,19.3),Vector2(76,18.4),Vector2(76,9.45)]
	if not check(await game.smoke_walk(east),"lookout to eastern sidewalk"):return
	var reverse:Array[Vector2]=[Vector2(76,18.4),Vector2(69,19.3),Vector2(69,9.8),Vector2(53,9.8),Vector2(53,19),Vector2(46,18.5),Vector2(30,15.75),Vector2(15.5,13.85),Vector2(15.5,9.2)]
	if not check(await game.smoke_walk(reverse),"east to west over the new shoreline path"):return
	active=false
	if samples.size()>1:
		var total:=0.0
		for ms in samples:total+=ms
		samples.sort()
		print("TIDEWALK PACE %.2f FPS p99 %.2f ms worst %.2f ms" % [1000*samples.size()/total,samples[floori((samples.size()-1)*.99)],samples[-1]])
	if "--photo" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		game.set_physics_process(false)
		game.player.position=Vector3(46,.115,19.20)
		game.player.rotation.y=PI*.5
		game.camera.position=Vector3(28.3,5.25,9.5)
		game.camera.look_at(Vector3(53,1.1,19.7))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Sunport-Tidewalk.jpg",.93)
	print("TIDEWALK LIVE PASS: crossed from Tideworks, visited public lookout, returned both ways")
	quit()
