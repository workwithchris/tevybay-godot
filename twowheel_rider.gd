extends RefCounted
## A simple two-bone pose on the already loaded player skin, with no extra
## mesh or animation playback. Root motion remains on the ride controller.

var skel:Skeleton3D
var anim:AnimationPlayer
var model_from_skeleton:=Transform3D.IDENTITY
var hip_local:=Vector3.ZERO
var hips:= -1
var chest:= -1
var chains:Array[Dictionary]=[]
var changed:bool=false

func available()->bool:
	return is_instance_valid(skel) and hips>=0 and chains.size()==4

func begin(actor:CharacterBody3D,selected:Node3D=null)->void:
	var model:=selected if selected!=null else actor
	var found:=model.find_children("*","Skeleton3D",true,false)
	if found.is_empty():return
	skel=found[0]
	var clips:=model.find_children("*","AnimationPlayer",true,false)
	if not clips.is_empty():anim=clips[0]
	hips=skel.find_bone("hips")
	chest=skel.find_bone("chest")
	chains.clear()
	for side:String in ["L","R"]:
		var sign_side:=1 if side=="L" else -1
		for names:Array in [["upperarm","forearm","hand"],["thigh","calf","foot"]]:
			var a:=skel.find_bone(names[0]+"_"+side)
			var b:=skel.find_bone(names[1]+"_"+side)
			var c:=skel.find_bone(names[2]+"_"+side)
			if mini(a,mini(b,c))<0:continue
			chains.append({"a":a,"b":b,"c":c,"sign":sign_side,"arm":names[0]=="upperarm",
				"len1":skel.get_bone_rest(b).origin.length(),"len2":skel.get_bone_rest(c).origin.length(),
				"rest_tip":skel.get_bone_global_rest(c).basis})
	if not available():return
	if anim:anim.stop()
	skel.reset_bone_poses()
	model_from_skeleton=actor.global_transform.affine_inverse()*skel.global_transform
	hip_local=model_from_skeleton*skel.get_bone_global_rest(hips).origin
	changed=true

func pose(actor:CharacterBody3D,frame:Transform3D,spec:Dictionary,pedals:Dictionary,steer:float)->void:
	if not available():
		actor.global_position=frame.origin
		return
	var seat:Vector3=spec.seat
	actor.global_transform=Transform3D(frame.basis,frame*(seat-hip_local))
	skel.reset_bone_poses()
	if chest>=0:
		var top:=skel.get_bone_global_pose(chest)
		top.basis=Basis(Vector3.RIGHT,.16)*top.basis
		skel.set_bone_global_pose(chest,top)
	var inv:=skel.global_transform.affine_inverse()
	var blend:Basis=inv.basis*frame.basis
	for leg in chains:
		var s:float=leg.sign
		var target:Vector3
		var pole:Vector3
		if leg.arm:
			var mid:Vector3=spec.grip_at
			target=frame*(mid+Basis(Vector3.UP,steer)*Vector3(s*float(spec.bar),.02,0))
			pole=blend*Vector3(s*.60,-1.,-.20)
		else:
			target=pedals.get(int(s),frame*Vector3(s*.21,.43,.12))
			pole=blend*Vector3(s*.42,.2,1.)
		_solve(leg,inv*target,pole)

func _solve(limb:Dictionary,target:Vector3,pole:Vector3)->void:
	var first:=skel.get_bone_global_pose(limb.a)
	var second:=skel.get_bone_global_pose(limb.b)
	var tip:=skel.get_bone_global_pose(limb.c)
	var delta:=target-first.origin
	if delta.length_squared()<.0001:return
	var aim:=delta.normalized()
	var a:float=limb.len1
	var b:float=limb.len2
	var distance:=clampf(delta.length(),absf(a-b)+.002,a+b-.002)
	var along:=(distance*distance+a*a-b*b)/(2.*distance)
	var sideways:=sqrt(maxf(.0,a*a-along*along))
	var bend:=(pole-aim*pole.dot(aim)).normalized()
	if bend.length_squared()<.0001:bend=aim.cross(Vector3.RIGHT).normalized()
	var elbow:=first.origin+aim*along+bend*sideways
	var reach:=first.origin+aim*distance
	first.basis=Basis(Quaternion((second.origin-first.origin).normalized(),(elbow-first.origin).normalized()))*first.basis
	skel.set_bone_global_pose(limb.a,first)
	second=skel.get_bone_global_pose(limb.b)
	tip=skel.get_bone_global_pose(limb.c)
	second.basis=Basis(Quaternion((tip.origin-second.origin).normalized(),(reach-second.origin).normalized()))*second.basis
	skel.set_bone_global_pose(limb.b,second)
	if not limb.arm:
		tip=skel.get_bone_global_pose(limb.c)
		tip.basis=limb.rest_tip
		skel.set_bone_global_pose(limb.c,tip)

func end()->void:
	if changed and is_instance_valid(skel):skel.reset_bone_poses()
	changed=false
	skel=null
	anim=null
	chains.clear()
