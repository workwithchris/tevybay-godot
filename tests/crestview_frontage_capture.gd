extends SceneTree

var game:Node3D
const VIEWS:=[
	["Crestview-West-Frontage", Vector3(235.0,30.5,-547.9), Vector3(240,31,-532)],
	["Crestview-Cottage-Frontage", Vector3(287.2,19.8,-519.4), Vector3(305,23.5,-520)],
	["Crestview-East-Frontage", Vector3(362.5,17,-669.0), Vector3(374,19.7,-675.0)],
]

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var phase:="Original" if "--city-original" in OS.get_cmdline_user_args() else "Current"
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	game.player.hide()
	game.label.get_parent().get_parent().hide()
	for slot in VIEWS:
		var eye:Vector3=slot[1]
		game.set_physics_process(true)
		game.stream.prime(eye,2)
		game.player.position=eye
		for i in 50:await physics_frame
		var floor:float=game.floor_ray(Vector2(eye.x,eye.z))
		if is_finite(floor):eye.y=floor+1.95
		game.set_physics_process(false)
		game.camera.position=eye
		game.camera.look_at(slot[2])
		await RenderingServer.frame_post_draw
		var path:="/tmp/Tevy-%s-%s.jpg" % [slot[0],phase]
		if root.get_texture().get_image().save_jpg(path,.93)!=OK:
			push_error(path)
			quit(2)
			return
		print("CRESTVIEW SCREEN ",path)
	quit()
