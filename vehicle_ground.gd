extends RefCounted
## Wheel-contact grounding shared by ambient traffic and drivable land vehicles.
##
## A rig is read once from a vehicle model's wheel_FL/FR/RL/RR nodes. Each tick
## four short rays find the road under the tyre contact patches, a plane is
## fitted through them, and the caller receives the body height and tilt that
## put every tyre on that plane. The remaining per-wheel misfit (a twisted
## crossfall, a kerb ramp) becomes a little suspension travel on that wheel.

const WHEEL_NAMES:=["wheel_fl","wheel_fr","wheel_rl","wheel_rr"]
## Road and terrain colliders. Drivable cars also use SOLID_MASK, so a car
## that climbs onto a footing or low wall (layer 1) rests its tyres on it.
const GROUND_MASK:=2
const SOLID_MASK:=3
## Per-wheel suspension travel. The worst surveyed road warp under a car
## footprint (North Coast junction at 306,-1199) needs about +/-0.2 m.
const TRAVEL:=.2
## Matches drivable bodies' floor_max_angle (48 deg) closely enough that a car
## parked on a steep verge still sits on all four tyres.
const MAX_TILT:=.79

## Transform of `node` expressed in `ancestor`'s space; works out of the tree.
static func relative_xform(node:Node3D,ancestor:Node)->Transform3D:
	var t:=Transform3D.IDENTITY
	var n:Node=node
	while n!=null and n!=ancestor:
		if n is Node3D:t=(n as Node3D).transform*t
		n=n.get_parent()
	return t

## Reads tyre layout from a vehicle model. Positions are in `model` space.
## Returns {} when the model has no named wheels.
static func rig(model:Node3D)->Dictionary:
	var wheels:Array[Node3D]=[]
	for n in model.find_children("*","Node3D",true,false):
		if str(n.name).to_lower() in WHEEL_NAMES:wheels.append(n)
	if wheels.size()<4:return {}
	var bases:Array[Basis]=[]
	var rests:PackedVector3Array=[]
	var patches:PackedVector3Array=[]
	var fronts:Array[bool]=[]
	var bottom:=INF
	var radius:=0.0
	for w in wheels:
		var box:=AABB()
		for m in w.find_children("*","MeshInstance3D",true,false):
			var mesh:=m as MeshInstance3D
			if mesh.mesh==null:continue
			var a:AABB=relative_xform(mesh,model)*mesh.get_aabb()
			box=a if not box.has_volume() else box.merge(a)
		var at:=relative_xform(w,model)
		if not box.has_volume():
			box=AABB(at.origin-Vector3(.15,.32,.32),Vector3(.3,.64,.64))
		var c:=box.get_center()
		patches.append(Vector3(c.x,box.position.y,c.z))
		bottom=minf(bottom,box.position.y)
		radius=maxf(radius,box.size.y*.5)
		bases.append(w.basis)
		rests.append(w.position)
		fronts.append(str(w.name).to_lower().contains("_f"))
	var front_z:=0.0
	var rear_z:=0.0
	var left:=INF
	var right:=-INF
	for i in patches.size():
		if fronts[i]:front_z+=patches[i].z
		else:rear_z+=patches[i].z
		left=minf(left,patches[i].x)
		right=maxf(right,patches[i].x)
	var half:=float(maxi(1,patches.size()/2))
	return {"wheels":wheels,"bases":bases,"rests":rests,"patches":patches,"fronts":fronts,
		"bottom":bottom,"radius":clampf(radius,.18,.7),
		"wheelbase":absf(front_z-rear_z)/half,"track":right-left}

## Ray from above `y` to below it; NAN when nothing drivable is under the tyre.
static func probe(space:PhysicsDirectSpaceState3D,x:float,z:float,y:float,exclude:Array[RID]=[],up:=1.6,down:=2.4,mask:=GROUND_MASK)->float:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,y+up,z),Vector3(x,y-down,z),mask,exclude)
	var hit:=space.intersect_ray(q)
	if hit.is_empty():return NAN
	return float(hit.position.y)

## Fits the ground plane under the contact patches for a body at `origin`
## facing `yaw`. `patches` are contact points in body space with the tyre
## bottoms at y=0. Returns {} if fewer than three tyres found ground,
## otherwise {y, basis (tilt in yaw frame), residual: PackedFloat32Array}.
## On a slope the tyres sit at the tilted patch positions. The rays are cast
## for `guess` (last tick's tilt, so steady driving needs one pass); a second
## pass runs only when the fitted tilt moved more than ~3 deg from the guess.
static func fit(space:PhysicsDirectSpaceState3D,origin:Vector3,yaw:float,patches:PackedVector3Array,exclude:Array[RID]=[],mask:=GROUND_MASK,guess:=Basis.IDENTITY)->Dictionary:
	var first:=fit_once(space,origin,yaw,patches,guess,exclude,mask)
	if first.is_empty():return first
	var tilt:Basis=first.basis
	if tilt.y.angle_to(guess.y)<.05:return first
	var second:=fit_once(space,Vector3(origin.x,first.y,origin.z),yaw,patches,tilt,exclude,mask)
	return first if second.is_empty() else second

static func fit_once(space:PhysicsDirectSpaceState3D,origin:Vector3,yaw:float,patches:PackedVector3Array,tilt:Basis,exclude:Array[RID],mask:=GROUND_MASK)->Dictionary:
	var turn:=Basis(Vector3.UP,yaw)
	var heights:=PackedFloat32Array()
	heights.resize(patches.size())
	var spots:=PackedVector2Array()
	spots.resize(patches.size())
	var found:=0
	# Normal equations for h = a + b*x + c*z over the found tyres, where x/z
	# are the patch's horizontal offsets in the yaw frame.
	var s:=[0.0,0.0,0.0,0.0,0.0,0.0]
	var r:=Vector3.ZERO
	for i in patches.size():
		var flat:=Vector3(patches[i].x,0,patches[i].z)
		var local:=tilt*flat
		var p:=origin+turn*Vector3(local.x,0,local.z)
		var h:=probe(space,p.x,p.z,origin.y+local.y,exclude,1.6,2.4,mask)
		heights[i]=h
		spots[i]=Vector2(local.x,local.z)
		if not is_finite(h):continue
		found+=1
		var x:=local.x
		var z:=local.z
		s[0]+=1.0;s[1]+=x;s[2]+=z;s[3]+=x*x;s[4]+=x*z;s[5]+=z*z
		r+=Vector3(h,h*x,h*z)
	if found<3:return {}
	var m:=Basis(Vector3(s[0],s[1],s[2]),Vector3(s[1],s[3],s[4]),Vector3(s[2],s[4],s[5]))
	if absf(m.determinant())<1e-5:return {}
	var k:=m.inverse()*r
	var b:=clampf(k.y,-tan(MAX_TILT),tan(MAX_TILT))
	var c:=clampf(k.z,-tan(MAX_TILT),tan(MAX_TILT))
	var plane_tilt:=tilt_basis(b,c)
	var residual:=PackedFloat32Array()
	residual.resize(patches.size())
	for i in patches.size():
		var plane:=k.x+b*spots[i].x+c*spots[i].y
		# Vertical misfit converted to travel along the body's up axis.
		# Unclamped: callers choose how much travel their wheels have.
		residual[i]=(heights[i]-plane)*plane_tilt.y.y if is_finite(heights[i]) else -TRAVEL
	return {"y":k.x,"basis":plane_tilt,"residual":residual,"heights":heights}

## Basis whose up axis is the plane normal for slopes dh/dx=b and dh/dz=c.
static func tilt_basis(b:float,c:float)->Basis:
	var up:=Vector3(-b,1,-c).normalized()
	var fwd:=Vector3(0,c,1).normalized()
	var side:=up.cross(fwd).normalized()
	fwd=side.cross(up).normalized()
	return Basis(side,up,fwd)

## Drops or lifts each wheel by its residual (suspension) and spins/steers it.
static func pose_wheels(r:Dictionary,residual:PackedFloat32Array,spin:float,steer:float,travel_limit:=TRAVEL)->void:
	var wheels:Array=r.wheels
	for i in wheels.size():
		var w:Node3D=wheels[i]
		if not is_instance_valid(w):continue
		var travel:=clampf(residual[i],-travel_limit,travel_limit) if i<residual.size() else 0.0
		w.position=r.rests[i]+Vector3(0,travel,0)
		w.basis=Basis(Vector3.UP,-steer if r.fronts[i] else 0.0)*r.bases[i]*Basis(Vector3.RIGHT,spin)

## Lowest tyre bottom of a placed vehicle in world space minus the ground
## under it, per wheel. Used by tests: positive means floating.
static func tyre_gaps(r:Dictionary,space:PhysicsDirectSpaceState3D,exclude:Array[RID]=[],mask:=GROUND_MASK)->PackedFloat32Array:
	var out:=PackedFloat32Array()
	for w in r.wheels:
		var wheel:=w as Node3D
		# Spin rotates the mesh box, so measure from the hub, not world AABB.
		var at:=wheel.global_position
		for m in wheel.find_children("*","MeshInstance3D",true,false):
			var mesh:=m as MeshInstance3D
			at=mesh.global_transform*mesh.get_aabb().get_center()
			break
		var carrier:=wheel.get_parent_node_3d()
		var up:=(carrier.global_basis.orthonormalized() if carrier else Basis.IDENTITY)*Vector3.UP
		var g:=probe(space,at.x,at.z,at.y-float(r.radius),exclude,1.2,1.5,mask)
		# Clearance along the ground normal (taken as the body's up axis):
		# on a slope the tyre touches ahead of/behind the hub, not below it.
		out.append((at.y-g)*up.y-float(r.radius) if is_finite(g) else NAN)
	return out
