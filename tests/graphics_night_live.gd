extends SceneTree
var failed:=false
func _initialize()->void:run.call_deferred()

func check(ok:bool,why:String)->void:
	if not ok:
		failed=true
		push_error("NIGHT QA: "+why)

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.settings.set_graphics_choice(3)
	await game.visit_region(["Civic Boulevard",63,-135])
	game.set_physics_process(false)
	var art:Node=game.art
	var lamps:Node3D=art.street_lights
	check(lamps.active_cap==18 and lamps.halos.multimesh.instance_count>=500,"Cinematic budget and one instanced halo bank")
	check(art.window_bank.size()>=2,"surveyed separate window materials")
	game.weather.night=true
	for i in 90:art.step(.016)
	var lit:=0
	var shadows:=0
	for light:SpotLight3D in lamps.slots:
		if light.visible and light.light_energy>.01:lit+=1
		if light.shadow_enabled:shadows+=1
	check(lit>5 and lit<=18 and shadows<=1,"Civic adds bounded lights and one shadow caster")
	for material:StandardMaterial3D in art.window_bank:
		check(material.emission_enabled,"window material lights")
	game.weather.night=false
	for i in 90:art.step(.016)
	check(not lamps.halos.visible,"daytime halos off")
	game.settings.set_graphics_choice(0)
	check(not art.night_preview and lamps.active_cap==5 and not lamps.halos.visible,"Performance restores five-light base")
	DirAccess.remove_absolute(game.settings.path)
	if not failed:print("NIGHT QA PASS: Civic ",lit," local lights, ",shadows," shadow caster, ",art.window_bank.size()," named glazing materials")
	quit(2 if failed else 0)
