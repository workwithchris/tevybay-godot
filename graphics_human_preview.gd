extends RefCounted
## A QA-only appearance swap. Keep the real player collider, routing and ride rigs.
const ASSET:="res://assets/graphics-human/casual-walker-lod0.glb"
var base:Node3D
var visual:Node3D
var clips:AnimationPlayer
var skeleton:Skeleton3D
var last:=-1
var motion_preview:=false
var actor:CharacterBody3D
var pose_driver:RefCounted
var swim_time:=0.0
var swim_effort:=0.0
var legs:Array[Dictionary]=[]
const GAINS:={"thigh_L":1.28,"thigh_R":1.28,"calf_L":1.34,"calf_R":1.34,"upperarm_L":1.22,"upperarm_R":1.22,"forearm_L":1.27,"forearm_R":1.27}
# Same forward-air / backwards-underwater reach as the original Downhill stroke.
const STROKE:=[
	Vector4(0.0,.24,-.04,.81),Vector4(.12,.32,-.28,.70),Vector4(.31,.39,-.47,.20),
	Vector4(.49,.33,-.39,-.41),Vector4(.60,.32,-.13,-.72),Vector4(.70,.48,.18,-.67),
	Vector4(.85,.59,.32,.08),Vector4(.95,.39,.17,.66),Vector4(1.0,.24,-.04,.81),
]

func configure(body:CharacterBody3D,original:Node3D)->bool:
	actor=body
	if not ResourceLoader.exists(ASSET):return false
	var imported:=load(ASSET) as PackedScene
	if imported==null:return false
	var model:=imported.instantiate() as Node3D
	if model==null:return false
	var animated:=model.find_children("*","AnimationPlayer",true,false)
	var rig:=model.find_children("*","Skeleton3D",true,false)
	if animated.is_empty() or rig.is_empty():
		model.free()
		return false
	clips=animated[0]
	skeleton=rig[0]
	if skeleton.get_bone_count()<40 or not clips.has_animation("idle") or not clips.has_animation("walk"):
		model.free()
		clips=null
		skeleton=null
		return false
	base=original
	visual=model
	visual.name="CasualWalkerPreview"
	actor.add_child(visual)
	motion_preview="--graphics-human-motion-qa" in OS.get_cmdline_user_args()
	if motion_preview:
		build_run()
		pose_driver=preload("res://twowheel_rider.gd").new()
		pose_driver.begin(actor,visual)
		for item:Dictionary in pose_driver.chains:
			if not item.arm:legs.append(item)
	visual.hide()
	update(true,0.0)
	return true

func update(dry:bool,ground_speed:float)->void:
	if not is_instance_valid(visual):return
	if not dry:
		if last>=0:
			last=-1
			clips.stop()
			base.show()
			visual.hide()
		return
	var walking:=int(ground_speed>.24)
	if walking!=last:
		base.hide()
		visual.show()
		var key:=&"walk" if walking else &"idle"
		clips.get_animation(key).loop_mode=Animation.LOOP_LINEAR
		clips.play(key,.16)
		last=walking
	clips.speed_scale=clampf(ground_speed/3.3,.57,1.60) if walking else 1.0

func build_run()->void:
	var run:=clips.get_animation("walk").duplicate() as Animation
	run.length=clips.get_animation("walk").length
	run.loop_mode=Animation.LOOP_LINEAR
	for track in run.get_track_count():
		if run.track_get_type(track)!=Animation.TYPE_ROTATION_3D:continue
		var name:=str(run.track_get_path(track)).get_slice(":",1)
		if not GAINS.has(name) or run.track_get_key_count(track)<3:continue
		var center:Quaternion=run.track_get_key_value(track,0)
		for i in range(1,run.track_get_key_count(track)):
			center=center.slerp(run.track_get_key_value(track,i),1.0/float(i+1))
		for i in run.track_get_key_count(track):
			var original:Quaternion=run.track_get_key_value(track,i)
			var relative:Quaternion=(center.inverse()*original).normalized()
			if relative.w<0.0:relative=-relative
			var axis:=Vector3(relative.x,relative.y,relative.z)
			if axis.length_squared()<.00000001:continue
			var angle:=2.0*atan2(axis.length(),relative.w)
			var keyed:=center*Quaternion(axis.normalized(),minf(PI,angle+minf(.19,angle*(GAINS[name]-1.0))))
			run.track_set_key_value(track,i,keyed.normalized())
	var extras:=AnimationLibrary.new()
	extras.add_animation("sprint",run)
	clips.add_animation_library("tevy_motion",extras)

func update_motion(dry:bool,speed:float,sprint:bool,effort:float,dt:float,wave:float,climbing:bool)->void:
	if not motion_preview:
		update(dry,speed)
		return
	if climbing:
		if last!=-1:clips.stop();skeleton.reset_bone_poses()
		last=-1
		visual.hide()
		base.show()
		return
	base.hide()
	visual.show()
	if not dry:
		swim(effort,dt,wave)
		return
	visual.position=Vector3.ZERO
	visual.rotation=Vector3.ZERO
	var state:=2 if sprint and speed>.35 else (1 if speed>.24 else 0)
	if state!=last:
		if last<0 or last==3:skeleton.reset_bone_poses()
		var animationName:=&"tevy_motion/sprint" if state==2 else (&"walk" if state==1 else &"idle")
		clips.get_animation(animationName).loop_mode=Animation.LOOP_LINEAR
		clips.play(animationName,.15)
		last=state
	clips.speed_scale=clampf(speed/4.3,1.0,1.7) if state==2 else (clampf(speed/3.3,.58,1.55) if state==1 else 1.0)
	if state==0 and actor.is_on_floor():plant_still_feet()

func plant_still_feet()->void:
	if pose_driver==null:return
	var inverse:=skeleton.global_transform.affine_inverse()
	for limb:Dictionary in legs:
		var pose:=skeleton.get_bone_global_pose(limb.c)
		var foot:=skeleton.global_transform*pose.origin
		var query:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.24,foot-Vector3.UP*.32,3,[actor.get_rid()])
		var hit:=actor.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.normal.y<.76:continue
		var adjustment:=clampf(float(hit.position.y)+.055-foot.y,-.10,.12)
		pose_driver._solve(limb,inverse*(foot+Vector3.UP*adjustment),inverse.basis*actor.global_basis.z)

func sample_stroke(unit:float)->Vector3:
	var at:=fposmod(unit,1.0)
	for i in range(STROKE.size()-1):
		var a:Vector4=STROKE[i]
		var b:Vector4=STROKE[i+1]
		if at>b.x:continue
		var phase:=smoothstep(a.x,b.x,at)
		return Vector3(a.y,a.z,a.w).lerp(Vector3(b.y,b.z,b.w),phase)
	return Vector3(.24,-.04,.81)

func swim(effort:float,dt:float,wave:float)->void:
	if last!=3:
		clips.stop()
		swim_effort=0.0
		swim_time=0.0
		last=3
	swim_effort=lerpf(swim_effort,clampf(effort,0,1),minf(1.0,dt*4.0))
	swim_time=fposmod(swim_time+dt*lerpf(.75,1.06,swim_effort),1.0)
	visual.rotation=Vector3(lerpf(.19,1.42,swim_effort),0.0,sin(swim_time*TAU)*.12*swim_effort)
	visual.position=Vector3(0.0,lerpf(-.50,.27,swim_effort)+wave,lerpf(-.09,-.77,swim_effort))
	skeleton.reset_bone_poses()
	if pose_driver==null:return
	var from_water:=skeleton.global_transform.affine_inverse()
	var body_frame:=from_water.basis*actor.global_basis.orthonormalized()
	for limb:Dictionary in pose_driver.chains:
		var limb_phase:=fposmod(swim_time+(0.5 if limb.sign<0 else .0),1.0)
		var origin:=skeleton.get_bone_global_pose(limb.a).origin
		var reach:float=limb.len1+limb.len2
		var hand:=sample_stroke(limb_phase)
		var local:=Vector3(hand.x*limb.sign,hand.y,hand.z)
		var scull:=Vector3(limb.sign*(.57+.11*cos(TAU*limb_phase)),-.38,.18)
		var target:=origin+body_frame*(scull.lerp(local,swim_effort)*reach*.98)
		var elbow:=body_frame*Vector3(float(limb.sign)*.55,-.30,-.60)
		if not limb.arm:
			var kick:=sin(limb_phase*TAU*2.0)
			target=origin+body_frame*Vector3(limb.sign*.13,lerpf(-.87,-.08+kick*.14,swim_effort),lerpf(.05,-.92,swim_effort))*reach
			elbow=body_frame*Vector3(limb.sign*.25,-.70,.18)
		pose_driver._solve(limb,target,elbow)

func get_ride_visual()->Node3D:
	if not motion_preview:return null
	base.hide()
	visual.show()
	visual.rotation=Vector3.ZERO
	visual.position=Vector3.ZERO
	last=-1
	return visual
