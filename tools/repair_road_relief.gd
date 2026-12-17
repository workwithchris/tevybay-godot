extends SceneTree

## Smooths baked terrain creases that make a road step instead of climb.
## Each repair smooths the original height field along the road axis (the
## climb profile only, so the cross-slope and verges keep their shape) inside
## a roadway-sized band around the crease, and applies the resulting height
## change to every root mesh (terrain, road paint, frontage walks), every
## concave collider, and props standing in the band. Surfaces stay seamless
## and colliders match. Both the city and original variants of a sector are
## patched. Idempotent: a scene lists the repairs it has received in its
## "road_relief_repaired" meta (the first, 3_-6, was stored as `true`).
##
## Found with tools/audit_traffic_roads.gd -- --kinks.
## godot --headless --path . --script res://tools/repair_road_relief.gd [-- --dry-run]

const REPAIRS := [
	# Eastside hill (neighborhood-life-eastside routes): a crease across the
	# road jumps 1.5 m within 2 m (41 deg) inside a ~30% climb.
	# axis: road centreline through the crease; half_width/fade: lateral band;
	# reach/fade_len: along-road band from `center`; blur: +/- metres averaged.
	{"sector": "3_-6", "center": Vector2(382.5, -569.0), "dir": Vector2(-0.43, -0.903),
		"half_width": 5.0, "fade": 3.0, "reach": 9.0, "fade_len": 5.0, "blur": 6.0},
	# North Coast hillside junction (north-traffic-2). Sector 3_-12 has a hole
	# here and 3_-13's terrain covers it with one steep (32 deg) triangle
	# reaching across z=-1200, so the lane twists ~0.4 m under a car. Disk
	# mode (no "dir"): round blur, full inside `inner`, fading out by `outer`.
	{"sector": "3_-13", "sectors": ["3_-13", "3_-12"], "center": Vector2(305.5, -1199.5), "inner": 4.0, "outer": 8.0, "blur": 3.5},
]
const SAMPLE := .5

var tris: Array = []  # PackedVector3Array world-space terrain triangles

func _initialize() -> void:
	run.call_deferred()

func original_y(p: Vector2) -> float:
	for tri in tris:
		var a := Vector2(tri[0].x, tri[0].z)
		var b := Vector2(tri[1].x, tri[1].z)
		var c := Vector2(tri[2].x, tri[2].z)
		if not Geometry2D.point_is_inside_triangle(p, a, b, c): continue
		var den := (b.y-c.y)*(a.x-c.x)+(c.x-b.x)*(a.y-c.y)
		if absf(den) < 1e-9: continue
		var u := ((b.y-c.y)*(p.x-c.x)+(c.x-b.x)*(p.y-c.y))/den
		var v := ((c.y-a.y)*(p.x-c.x)+(a.x-c.x)*(p.y-c.y))/den
		return tri[0].y*u+tri[1].y*v+tri[2].y*(1.0-u-v)
	return NAN

var cache := {}
## Height change at p. `known` is the point's own height when it is a mesh
## vertex (corner points fail the inside-triangle test, so cannot be looked up).
func delta(p: Vector2, repair: Dictionary, known := NAN) -> float:
	if not repair.has("dir"): return disk_delta(p, repair, known)
	var axis: Vector2 = (repair.dir as Vector2).normalized()
	var rel: Vector2 = p-repair.center
	var along := rel.dot(axis)
	var across := absf(rel.cross(axis))
	var half := float(repair.half_width)
	var reach := float(repair.reach)
	if across >= half+float(repair.fade) or absf(along) >= reach+float(repair.fade_len): return 0.0
	var key := Vector2i(roundi(p.x*100.0), roundi(p.y*100.0))
	if cache.has(key): return cache[key]
	var w := (1.0-smoothstep(half, half+float(repair.fade), across))*(1.0-smoothstep(reach, reach+float(repair.fade_len), absf(along)))
	var here := original_y(p)
	if not is_finite(here): here = original_y(p+Vector2(.013, .011))
	if not is_finite(here): here = known
	if not is_finite(here): return 0.0
	var r := float(repair.blur)
	var total := 0.0
	var count := 0.0
	var t := -r
	while t <= r:
		var h := original_y(p+axis*t)
		if is_finite(h):
			# Triangular kernel keeps the smoothed profile's grade continuous.
			var k := 1.0-absf(t)/(r+SAMPLE)
			total += h*k
			count += k
		t += SAMPLE
	var d := (total/count-here)*w if count > 0 else 0.0
	cache[key] = d
	return d

## Round 2D blur inside a disk, for warps rather than steps.
func disk_delta(p: Vector2, repair: Dictionary, known: float) -> float:
	var dist := p.distance_to(repair.center)
	if dist >= float(repair.outer): return 0.0
	var key := Vector2i(roundi(p.x*100.0), roundi(p.y*100.0))
	if cache.has(key): return cache[key]
	var w := 1.0-smoothstep(float(repair.inner), float(repair.outer), dist)
	var here := original_y(p)
	if not is_finite(here): here = original_y(p+Vector2(.013, .011))
	if not is_finite(here): here = known
	if not is_finite(here): return 0.0
	var r := float(repair.blur)
	var total := 0.0
	var count := 0.0
	var x := -r
	while x <= r:
		var z := -r
		while z <= r:
			var d2 := x*x+z*z
			if d2 <= r*r:
				var h := original_y(p+Vector2(x, z))
				if is_finite(h):
					var k := 1.0-sqrt(d2)/(r+SAMPLE)
					total += h*k
					count += k
			z += SAMPLE
		x += SAMPLE
	var d := (total/count-here)*w if count > 0 else 0.0
	cache[key] = d
	return d

func shift_mesh(mesh: ArrayMesh, xf: Transform3D, repair: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	var moved := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			var w := xf*verts[i]
			var d := delta(Vector2(w.x, w.z), repair, w.y)
			if d != 0.0:
				verts[i].y += d
				moved += 1
		arrays[Mesh.ARRAY_VERTEX] = verts
		var had_tangents: bool = arrays[Mesh.ARRAY_TANGENT] != null and arrays[Mesh.ARRAY_TEX_UV] != null
		var st := SurfaceTool.new()
		st.create_from_arrays(arrays, Mesh.PRIMITIVE_TRIANGLES)
		st.generate_normals()
		if had_tangents: st.generate_tangents()
		st.set_material(mesh.surface_get_material(s))
		st.commit(out)
		out.surface_set_material(s, mesh.surface_get_material(s))
	print("    moved %d vertices" % moved)
	return out

func repair_scene(path: String, repair: Dictionary, dry: bool) -> void:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var done: Array = scene.get_meta("road_relief_repaired", []) if scene.get_meta("road_relief_repaired", []) is Array else ["3_-6"]
	var id := "%s@%s" % [repair.sector, repair.center]
	if id in done or String(repair.sector) == "3_-6" and "3_-6" in done:
		print("  %s already repaired (%s)" % [path, id])
		scene.free()
		return
	print("  %s" % path)
	var biggest := 0.0
	for child in scene.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is ArrayMesh:
			var mi := child as MeshInstance3D
			print("   mesh ", mi.name)
			mi.mesh = shift_mesh(mi.mesh, scene.transform*mi.transform, repair)
		elif child is StaticBody3D:
			for shape_node in child.get_children():
				if shape_node is CollisionShape3D and (shape_node as CollisionShape3D).shape is ConcavePolygonShape3D:
					var cs := shape_node as CollisionShape3D
					var xf := scene.transform*(child as Node3D).transform*cs.transform
					var faces := (cs.shape as ConcavePolygonShape3D).get_faces()
					var moved := 0
					for i in faces.size():
						var w := xf*faces[i]
						var d := delta(Vector2(w.x, w.z), repair, w.y)
						if d != 0.0:
							faces[i].y += d
							moved += 1
							biggest = maxf(biggest, absf(d))
					var shape := ConcavePolygonShape3D.new()
					shape.set_faces(faces)
					shape.backface_collision = (cs.shape as ConcavePolygonShape3D).backface_collision
					cs.shape = shape
					print("   collider %s moved %d face vertices" % [child.name, moved])
		elif child is Node3D:
			var n := child as Node3D
			var w := scene.transform*n.position
			var d := delta(Vector2(w.x, w.z), repair)
			if absf(d) > .002:
				n.position.y += d
				print("   prop %s raised %+.3f m" % [n.name, d])
	print("   largest height change %.3f m" % biggest)
	done.append(id)
	scene.set_meta("road_relief_repaired", done)
	if dry:
		scene.free()
		return
	var packed := PackedScene.new()
	if packed.pack(scene) != OK or ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("could not save "+path)
		quit(2)
	scene.free()

## Terrain triangles of the sector variant the streamer loads (city first).
func gather(sector: String) -> void:
	var path := "res://world/city_sectors/"+sector+".scn"
	if not ResourceLoader.exists(path): path = "res://world/sectors/"+sector+".scn"
	if not ResourceLoader.exists(path): return
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var ground := scene.get_node("Terrain") as MeshInstance3D
	var gxf := scene.transform*ground.transform
	for s in ground.mesh.get_surface_count():
		var arrays := ground.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var count := idx.size() if idx.size() > 0 else verts.size()
		for t in range(0, count, 3):
			var tri := PackedVector3Array()
			for k in 3: tri.append(gxf*verts[idx[t+k] if idx.size() > 0 else t+k])
			tris.append(tri)
	scene.free()

func run() -> void:
	var dry := "--dry-run" in OS.get_cmdline_user_args()
	for repair in REPAIRS:
		# A repair may span a sector edge: blur against the combined surface
		# and patch every listed sector (both variants where they exist).
		var sectors: Array = repair.get("sectors", [repair.sector])
		tris.clear()
		cache.clear()
		for sector in sectors: gather(String(sector))
		for sector in sectors:
			for folder in ["res://world/city_sectors/", "res://world/sectors/"]:
				var path: String = folder+String(sector)+".scn"
				if ResourceLoader.exists(path): repair_scene(path, repair, dry)
	print("ROAD RELIEF %s: %d repairs" % ["DRY RUN" if dry else "DONE", REPAIRS.size()])
	quit()
