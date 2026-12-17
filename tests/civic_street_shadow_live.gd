extends SceneTree
var w:Node3D
var bad:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:return
	bad=true
	push_error("CIVIC LIGHT "+label)
func settle(n:int)->void:
	for i in n:await physics_frame
func shot(name:String)->void:
	await settle(10)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg("/tmp/Tevy-Civic-Light-"+name+".jpg",.94)==OK,"capture "+name)
func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	w=load("res://sunport.tscn").instantiate()
	root.add_child(w)
	while w.warming:await process_frame
	w.settings.set_graphics_choice(2)
	w.settings.set_render_choice(2)
	w.job=2
	w.destination=-1
	w.traffic.enabled=false
	w.people.enabled=false
	await w.visit_region(["Civic lamp",70.95,-146.0])
	var lamp_pool:Node3D=w.art.street_lights
	var player_pos:Vector3=w.player.position
	w.set_physics_process(false)
	for n:Node in w.get_children():
		if n is CanvasLayer:n.hide()
	w.camera.position=Vector3(71.0,3.25,-141.0)
	w.camera.look_at(Vector3(70.0,.25,-152.0))
	await shot("Day")
	w.weather.toggle_night()
	for i in 95:
		w.weather.update(1.0/30.0,player_pos)
		w.art.step(1.0/30.0)
		await process_frame
	check(lamp_pool.slots.filter(func(light):return light.shadow_enabled).size()==1,"one shadow-casting lamp at night")
	var chosen:int=lamp_pool.shadow_slot
	var lamp:SpotLight3D=lamp_pool.slots[chosen] if chosen>=0 else null
	if lamp:
		# Put the actual avatar directly beneath the tested lamp, then move it
		# to the other side of the light pool without moving the lamp or camera.
		var p:=lamp.global_position
		w.player.position=Vector3(p.x+1.9,w.floor_ray(Vector2(p.x+1.9,p.z)),p.z)
		w.camera.position=Vector3(p.x+4.8,3.55,p.z+5.9)
		w.camera.look_at(Vector3(p.x,.10,p.z))
		await shot("Night")
		w.player.position=Vector3(p.x-1.9,w.floor_ray(Vector2(p.x-1.9,p.z)),p.z)
		await shot("Night-Moved")
		check(lamp.shadow_enabled,"same lamp still casting after the avatar moved")
	w.weather.next_weather()
	for i in 92:
		w.weather.update(1.0/30.0,player_pos)
		w.art.step(1.0/30.0)
		w.update_harbour_materials()
		await process_frame
	check(w.weather.wet>.95,"rain material settled")
	await shot("Rain")
	w.settings.set_graphics_choice(0)
	w.art.step(.08)
	check(lamp_pool.slots.filter(func(light):return light.shadow_enabled).is_empty(),"Performance leaves local shadows off")
	w.settings.set_graphics_choice(2)
	w.weather.toggle_night()
	for i in 30:w.art.step(.04)
	check(lamp_pool.slots.filter(func(light):return light.shadow_enabled).is_empty(),"no local caster during the day")
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(w.settings.path)
	if not bad:print("CIVIC LIGHT PASS: day, one night caster, rainy pavement and Performance fallback")
	quit(2 if bad else 0)
