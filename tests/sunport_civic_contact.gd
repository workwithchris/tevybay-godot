extends SceneTree
## Standard main world; native collision survey and controlled input.
var w:Node3D
var failed:=false
func _initialize()->void:call_deferred("run")
func need(ok:bool,msg:String)->void:
	if ok:return
	failed=true
	push_error("CONTACT QA: "+msg)
func run()->void:
	w=load("res://sunport.tscn").instantiate()
	root.add_child(w)
	while w.warming:await process_frame
	w.traffic.enabled=false
	w.people.enabled=false
	w.job=2
	w.destination=-1
	var lanes:=[58.0,64.0,65.8,70.95]
	for x:float in lanes:
		w.stream.prime(Vector3(x,0,-126),2)
		await physics_frame
		await physics_frame
		var absent:=0
		var max_step:=0.0
		var peak:=0.0
		var last:=NAN
		for i in range(399):
			var z:=-22.0-i*.5
			var y:float=w.floor_ray(Vector2(x,z))
			if not is_finite(y):absent+=1
			elif is_finite(last) and absf(y-last)>max_step:
				max_step=absf(y-last)
				peak=z
			last=y
		print("CONTACT X %.2f: %d missing /399; largest half-metre rise %.3f at Z %.1f" % [x,absent,max_step,peak])
		need(absent==0,"missing physical surface at x=%s" % x)
	for z:float in [-25.0,-54.0,-99.5,-100.5,-146.0,-199.5,-200.5,-211.0]:
		var profile:=[]
		for x:float in [68.5,69,69.5,70,70.5,71,71.5,72,72.5,73]:
			profile.append(snappedf(w.floor_ray(Vector2(x,z)),.001))
		print("CONTACT CROSS ",z," ",profile)
	var before:bool="--corridor-original" in OS.get_cmdline_user_args()
	var at_curb:float=w.floor_ray(Vector2(68.16,-55.0))
	var at_crossing:float=w.floor_ray(Vector2(68.16,-98.0))
	need(absf(at_crossing)<.006,"existing crossing stays flush")
	need(absf(at_curb-(.105 if not before else 0.0))<.007,"the curb matches the rendered lip")
	if DisplayServer.get_name()!="headless":
		w.player.position=Vector3(70.95,.12,-55.0)
		w.set_physics_process(false)
		w.camera.position=Vector3(69.8,1.6,-53.1)
		w.camera.look_at(Vector3(64.0,.38,-69.0))
		for n:Node in w.get_children():
			if n is CanvasLayer:n.hide()
		for i in 72:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Corridor-"+("Before" if before else "After")+".jpg",.94)
		if "--photo-only" in OS.get_cmdline_user_args():quit(2 if failed else 0);return
		w.set_physics_process(true)
	var p:=Vector2(70.95,-22.5)
	w.player.position=Vector3(p.x,w.floor_ray(p)+.07,p.y)
	w.player.velocity=Vector3.ZERO
	for i in 10:await physics_frame
	var lane:Array[Vector2]=[]
	for z in [-51,-80,-109,-138,-167,-196,-220]:lane.append(Vector2(p.x,z))
	need(await w.smoke_walk(lane),"Sunport → Civic sidewalk")
	lane.reverse()
	lane.append(p)
	need(await w.smoke_walk(lane),"Civic → Sunport sidewalk")
	if not failed:print("CONTACT PASS: four physical cross-section lines, two directional walks")
	quit(2 if failed else 0)
