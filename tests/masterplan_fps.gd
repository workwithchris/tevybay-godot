extends Node
## Frame-rate probe for the masterplan scene. Needs a display.
##   godot --path . res://masterplan/estuary_play.tscn -- --fps-probe [--quality=high]
## Holds the camera at player-height views along the trip, vsync off at
## 1920x1080, and prints average FPS, 1% low and the worst frame for each view.

const ORIGIN:=Vector2(423,434)
const SCALE:=4.1
const WARM:=1.5
const SAMPLE:=5.0

var game:Node3D
var times:PackedFloat32Array=[]
var sampling:=false

func world(p:Vector2)->Vector2:
	return (p-ORIGIN)*SCALE

func run(host:Node3D)->void:
	game=host
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1920,1080))
	Engine.max_fps=0
	await get_tree().create_timer(2.0).timeout
	var views:=[
		["Civic square",Vector2(286,386),Vector2(300,400)],
		["Main street",Vector2(312,412),Vector2(325,440)],
		["Food Row",Vector2(328,452),Vector2(345,477)],
		["Sunport court",Vector2(356,448),Vector2(367,457)],
		["Harbour wide",Vector2(395,500),Vector2(330,430)],
		["Palm lane",Vector2(366,592),Vector2(390,598)],
		["Pinecrest meadow",Vector2(372,262),Vector2(352,240)],
		["Basin road",Vector2(470,262),Vector2(520,280)],
		["Crestview bluff",Vector2(232,330),Vector2(270,370)],
		["Pinecrest junction",Vector2(398,262),Vector2(386,250)],
		["Airfield junction",Vector2(487,281),Vector2(501,270)],
	]
	var capture_dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
	var cam:Camera3D=game.camera
	game.warming=true
	var all:PackedFloat32Array=[]
	print("FPS probe (%s, %s, quality %s)" % [RenderingServer.get_current_rendering_method(),str(DisplayServer.window_get_size()),game.art.quality])
	for view in views:
		var from:=world(view[1])
		var to:=world(view[2])
		var eye:=Vector3(from.x,game.height_at(from.x,from.y)+(40.0 if view[0]=="Harbour wide" else (7.0 if view[0].ends_with("junction") else 2.2)),from.y)
		cam.global_position=eye
		cam.look_at(Vector3(to.x,game.height_at(to.x,to.y)+1.5,to.y))
		await get_tree().create_timer(WARM).timeout
		times.clear()
		sampling=true
		await get_tree().create_timer(SAMPLE).timeout
		sampling=false
		all.append_array(times)
		if not capture_dir.is_empty():
			get_viewport().get_texture().get_image().save_jpg(capture_dir.path_join("view-"+String(view[0]).to_snake_case()+".jpg"),.9)
		print("  %-14s %s" % [view[0],summary(times)])
	print("  %-14s %s" % ["All views",summary(all)])
	print("FPS PROBE DONE")
	get_tree().quit()

func _process(delta:float)->void:
	if sampling:times.append(delta)

func summary(list:PackedFloat32Array)->String:
	if list.is_empty():return "no frames"
	var sorted:=list.duplicate()
	sorted.sort()
	var total:=0.0
	for t in list:total+=t
	var worst_count:=maxi(1,int(list.size()*.01))
	var worst:=0.0
	for i in worst_count:worst+=sorted[sorted.size()-1-i]
	return "avg %5.1f fps   1%% low %5.1f fps   worst %5.1f ms" % [list.size()/total,worst_count/worst,sorted[-1]*1000.0]
