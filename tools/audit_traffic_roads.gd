extends SceneTree

## Road-surface audit for ambient traffic routes.
## Loads the shipped sector scenes (the same city/original choice the streamer
## makes), extracts the asphalt triangles, and checks the four tyre contact
## points of every route vehicle along the sharp survey polyline and along the
## filleted route. For each corner it picks the largest fillet radius that
## keeps every tyre on asphalt (or no worse than the sharp corner) and writes
## data/traffic-route-tuning.json, which ambient_traffic.gd reads at startup.
## A route vertex whose lane runs off the asphalt edge is also shifted
## sideways (at most 2 m) when that puts every tyre back on the road.
##
## godot --headless --path . --script res://tools/audit_traffic_roads.gd [-- --write]

const Traffic := preload("res://ambient_traffic.gd")
const CELL := 4.0
const STEP := .5
const CANDIDATES := [12.0, 9.0, 7.0, 5.5, 4.0, 2.5, 0.0]
const SHIFTS := [.5, -.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0]
var bridges: Array[Rect2] = []

var asphalt := {}   # Vector2i -> Array of PackedVector2Array triangles
var terrain := {}
var relief := {}    # Vector2i -> Array of PackedVector3Array (3D terrain triangles)
var by_sector := {} # sector Vector2i -> Array of PackedVector3Array
var loaded := {}
var keys := {}

func _initialize() -> void:
	run.call_deferred()

func sector_path(key: String) -> String:
	return keys.get(key, "")

func add_tri(grid: Dictionary, tri: PackedVector2Array) -> void:
	var lo := Vector2(minf(tri[0].x, minf(tri[1].x, tri[2].x)), minf(tri[0].y, minf(tri[1].y, tri[2].y)))
	var hi := Vector2(maxf(tri[0].x, maxf(tri[1].x, tri[2].x)), maxf(tri[0].y, maxf(tri[1].y, tri[2].y)))
	for gx in range(floori(lo.x/CELL), floori(hi.x/CELL)+1):
		for gz in range(floori(lo.y/CELL), floori(hi.y/CELL)+1):
			var c := Vector2i(gx, gz)
			if not grid.has(c): grid[c] = []
			grid[c].append(tri)

func load_sector(key: Vector2i) -> void:
	if loaded.has(key): return
	loaded[key] = true
	var path := sector_path("%d_%d" % [key.x, key.y])
	if path.is_empty(): return
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var ground := scene.get_node_or_null("Terrain") as MeshInstance3D
	if ground and ground.mesh:
		var xf := scene.transform * ground.transform
		for s in ground.mesh.get_surface_count():
			var m := ground.mesh.surface_get_material(s) as StandardMaterial3D
			var is_road := m != null and m.albedo_texture != null and m.albedo_texture.resource_path.get_file().begins_with("asphalt")
			var arrays := ground.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var count := idx.size() if idx.size() > 0 else verts.size()
			for t in range(0, count, 3):
				var tri := PackedVector2Array()
				var solid := PackedVector3Array()
				for k in 3:
					var v := xf * verts[idx[t+k] if idx.size() > 0 else t+k]
					tri.append(Vector2(v.x, v.z))
					solid.append(v)
				add_tri(terrain, tri)
				if not by_sector.has(key): by_sector[key] = []
				by_sector[key].append(solid)
				var lo := Vector2i(floori(minf(tri[0].x, minf(tri[1].x, tri[2].x))/CELL), floori(minf(tri[0].y, minf(tri[1].y, tri[2].y))/CELL))
				var hi := Vector2i(floori(maxf(tri[0].x, maxf(tri[1].x, tri[2].x))/CELL), floori(maxf(tri[0].y, maxf(tri[1].y, tri[2].y))/CELL))
				for gx in range(lo.x, hi.x+1):
					for gz in range(lo.y, hi.y+1):
						var c := Vector2i(gx, gz)
						if not relief.has(c): relief[c] = []
						relief[c].append(solid)
				if is_road: add_tri(asphalt, tri)
	scene.free()

func inside(grid: Dictionary, p: Vector2) -> bool:
	for tri in grid.get(Vector2i(floori(p.x/CELL), floori(p.y/CELL)), []):
		if Geometry2D.point_is_inside_triangle(p, tri[0], tri[1], tri[2]):
			return true
	return false

## Height under p from one sector's own triangles (NAN where it has none).
func sector_y(key: Vector2i, p: Vector2) -> float:
	load_sector(key)
	for tri in by_sector.get(key, []):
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

## Route samples near a sector edge where the two sectors' surfaces disagree
## or overlap: [mismatch m, point, route, sector a, sector b].
func seam_spots(source: Dictionary, origin: Vector2) -> Array:
	var spots := {}
	for entry in source.vehicles:
		var pts := PackedVector2Array()
		for a in entry.path:
			var q := Vector2(a[0], a[1])-origin
			if pts.is_empty() or pts[-1].distance_squared_to(q) > .04: pts.append(q)
		if pts.size() < 3: continue
		if pts[0].distance_squared_to(pts[-1]) < .04: pts.resize(pts.size()-1)
		var tune: Dictionary = route_tuning_of(entry.id)
		pts = Traffic.smooth_route(Traffic.shift_lanes(pts, tune.get("shift", [])), tune.get("radii", []))
		var info := sample_route(pts)
		var s := 0.0
		while s < float(info[1]):
			var c := at(pts, info[0], info[1], s)
			s += .5
			var home := Vector2i(floori(c.x/100.0), floori(c.y/100.0))
			for side in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
				var edge := Vector2(c.x-float(home.x)*100.0, c.y-float(home.y)*100.0)
				var near: bool = (side.x == 1 and edge.x > 97.0) or (side.x == -1 and edge.x < 3.0) or (side.y == 1 and edge.y > 97.0) or (side.y == -1 and edge.y < 3.0)
				if not near: continue
				# A tyre width either side: where both sectors claim ground,
				# their heights must agree.
				for off in [Vector2.ZERO, Vector2(side)*.8, -Vector2(side)*.8]:
					var q: Vector2 = c+off
					var ha := sector_y(home, q)
					var hb := sector_y(home+side, q)
					if is_finite(ha) and is_finite(hb) and absf(ha-hb) > .03:
						var k := Vector2i(roundi(q.x/4.0), roundi(q.y/4.0))
						if absf(ha-hb) > float(spots.get(k, [0.0])[0]):
							spots[k] = [absf(ha-hb), q, entry.id, home, home+side]
	var rows := spots.values()
	rows.sort_custom(func(a, b): return a[0] > b[0])
	return rows

## Terrain height under p from the baked triangles; NAN where there is none.
func ground_y(p: Vector2) -> float:
	load_sector(Vector2i(floori(p.x/100.0), floori(p.y/100.0)))
	for tri in relief.get(Vector2i(floori(p.x/CELL), floori(p.y/CELL)), []):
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

## Steepest route stretches: [id, progress, along-route grade, crossfall].
func steep_points(source: Dictionary, origin: Vector2, count: int) -> Array:
	var found := []
	for entry in source.vehicles:
		var pts := PackedVector2Array()
		for a in entry.path:
			var q := Vector2(a[0], a[1])-origin
			if pts.is_empty() or pts[-1].distance_squared_to(q) > .04: pts.append(q)
		if pts.size() < 3: continue
		if pts[0].distance_squared_to(pts[-1]) < .04: pts.resize(pts.size()-1)
		var tune: Dictionary = route_tuning_of(entry.id)
		pts = Traffic.smooth_route(Traffic.shift_lanes(pts, tune.get("shift", [])), tune.get("radii", []))
		var info := sample_route(pts)
		var best := [0.0, 0.0, 0.0]
		var s := 0.0
		while s < float(info[1]):
			var c := at(pts, info[0], info[1], s)
			var f := at(pts, info[0], info[1], s+1.5)
			var r := at(pts, info[0], info[1], s-1.5)
			var fwd := (f-r).normalized()
			var side := Vector2(-fwd.y, fwd.x)*.8
			var hf := ground_y(f)
			var hr := ground_y(r)
			var hl := ground_y(c+side)
			var hrt := ground_y(c-side)
			if is_finite(hf) and is_finite(hr) and is_finite(hl) and is_finite(hrt):
				var grade := absf(hf-hr)/3.0
				var cross := absf(hl-hrt)/1.6
				if grade+cross > best[1]+best[2]: best = [s, grade, cross]
			s += 2.0
		if best[1]+best[2] > .02: found.append([entry.id, best[0], best[1], best[2]])
	found.sort_custom(func(a, b): return a[2]+a[3] > b[2]+b[3])
	return found.slice(0, count)

func kink_spots(source: Dictionary, origin: Vector2) -> Array:
	var spots := {}
	for entry in source.vehicles:
		var pts := PackedVector2Array()
		for a in entry.path:
			var q := Vector2(a[0], a[1])-origin
			if pts.is_empty() or pts[-1].distance_squared_to(q) > .04: pts.append(q)
		if pts.size() < 3: continue
		if pts[0].distance_squared_to(pts[-1]) < .04: pts.resize(pts.size()-1)
		var tune: Dictionary = route_tuning_of(entry.id)
		pts = Traffic.smooth_route(Traffic.shift_lanes(pts, tune.get("shift", [])), tune.get("radii", []))
		var info := sample_route(pts)
		var s := 0.0
		var prev_g := NAN
		var prev_h := NAN
		while s < float(info[1]):
			var c := at(pts, info[0], info[1], s)
			var on_deck := false
			for deck in bridges: if deck.has_point(c): on_deck = true
			var h := ground_y(c) if not on_deck else NAN
			if is_finite(h) and is_finite(prev_h):
				var g := h-prev_h
				if is_finite(prev_g) and (absf(g-prev_g) > .2 or absf(g) > .42):
					var key := Vector2i(roundi(c.x/6.0), roundi(c.y/6.0))
					if absf(g-prev_g) > float(spots.get(key, [0.0])[0]): spots[key] = [absf(g-prev_g), g, c, entry.id]
				prev_g = g
			else:
				prev_g = NAN
			prev_h = h
			s += 1.0
	var rows := spots.values()
	rows.sort_custom(func(a, b): return a[0] > b[0])
	return rows

func twist_spots(source: Dictionary, origin: Vector2) -> Array:
	var spots := {}
	for entry in source.vehicles:
		var pts := PackedVector2Array()
		for a in entry.path:
			var q := Vector2(a[0], a[1])-origin
			if pts.is_empty() or pts[-1].distance_squared_to(q) > .04: pts.append(q)
		if pts.size() < 3: continue
		if pts[0].distance_squared_to(pts[-1]) < .04: pts.resize(pts.size()-1)
		var tune: Dictionary = route_tuning_of(entry.id)
		pts = Traffic.smooth_route(Traffic.shift_lanes(pts, tune.get("shift", [])), tune.get("radii", []))
		var info := sample_route(pts)
		var s := 0.0
		while s < float(info[1]):
			var c := at(pts, info[0], info[1], s)
			var on_deck := false
			for deck in bridges: if deck.has_point(c): on_deck = true
			if not on_deck:
				var f := at(pts, info[0], info[1], s+1.85)
				var r := at(pts, info[0], info[1], s-1.85)
				var fwd := (f-r).normalized()
				var side := Vector2(-fwd.y, fwd.x)*.85
				var h := [ground_y(f+side), ground_y(f-side), ground_y(r+side), ground_y(r-side)]
				if h.all(func(v): return is_finite(v)):
					var twist := absf((h[0]+h[3])-(h[1]+h[2]))*.5
					if twist > .1:
						var key := Vector2i(roundi(c.x/8.0), roundi(c.y/8.0))
						if twist > float(spots.get(key, [0.0])[0]): spots[key] = [twist, c, entry.id]
			s += 1.0
	var rows := spots.values()
	rows.sort_custom(func(a, b): return a[0] > b[0])
	return rows

func route_tuning_of(id: String) -> Dictionary:
	if not FileAccess.file_exists("res://data/traffic-route-tuning.json"): return {}
	var all: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic-route-tuning.json"))
	return all.get(id, {}) if all is Dictionary else {}

## 0 on asphalt, 1 off asphalt on terrain, -1 no terrain (bridge, deck).
func surface(p: Vector2) -> int:
	load_sector(Vector2i(floori(p.x/100.0), floori(p.y/100.0)))
	for deck in bridges:
		if deck.has_point(p): return 0
	if inside(asphalt, p): return 0
	return 1 if inside(terrain, p) else -1

func sample_route(points: PackedVector2Array) -> Array:
	var n := points.size()
	var lengths := PackedFloat32Array()
	var total := 0.0
	for i in n:
		lengths.append(total)
		total += points[i].distance_to(points[(i+1)%n])
	return [lengths, total]

func at(points: PackedVector2Array, lengths: PackedFloat32Array, total: float, s: float) -> Vector2:
	var o := fposmod(s, total)
	var i := clampi(lengths.bsearch(o, true)-1, 0, points.size()-1)
	var a := points[i]
	var b := points[(i+1)%points.size()]
	return a + (b-a).normalized()*(o-lengths[i])

## Off-asphalt tyre samples for a route, optionally only near `focus`.
func tyres_off(points: PackedVector2Array, dims: Vector3, focus := Vector2.INF, radius := 0.0) -> int:
	var info := sample_route(points)
	var lengths: PackedFloat32Array = info[0]
	var total: float = info[1]
	var half_wb := dims.z*.3
	var half_track := dims.x*.38
	var off := 0
	var s := 0.0
	while s < total:
		var c := at(points, lengths, total, s)
		if focus.is_finite() and c.distance_to(focus) > radius:
			s += STEP
			continue
		var f := at(points, lengths, total, s+half_wb)
		var r := at(points, lengths, total, s-half_wb)
		var fwd := (f-r).normalized()
		var side := Vector2(-fwd.y, fwd.x)*half_track
		for p in [f+side, f-side, r+side, r-side]:
			if surface(p) == 1: off += 1
		s += STEP
	return off

func run() -> void:
	var write := "--write" in OS.get_cmdline_user_args()
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/archipelago.json"))
	var city_edits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
	for name in manifest["keys"]:
		var candidate := "res://world/city_sectors/"+String(name)+".scn"
		keys[String(name)] = candidate if city_edits.has(name) and ResourceLoader.exists(candidate) else "res://world/sectors/"+String(name)+".scn"
	for b in manifest.bridges:
		bridges.append(Rect2(float(b.x0), float(b.z)-float(b.width)*.5, float(b.x3)-float(b.x0), float(b.width)))
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sunport.json"))
	var origin := Vector2(map.origin[0], map.origin[1])
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ambient-traffic.json"))
	if "--kinks" in OS.get_cmdline_user_args():
		# Road steps: grade changing by more than 20% within a metre, or a
		# grade over 42%. Fix with tools/repair_road_relief.gd.
		var spots := kink_spots(source, origin)
		print("KINKS: %d road steps on traffic routes" % spots.size())
		for row in spots: print("  grade change %.2f/m, grade %.2f at %s (%s)" % row)
		quit(1 if spots.size() > 0 else 0)
		return
	if "--seams" in OS.get_cmdline_user_args():
		var rows := seam_spots(source, origin)
		print("SEAMS: %d overlapping sector-edge spots off by > 3 cm" % rows.size())
		for row in rows.slice(0, 30): print("  %.2f m at %s (%s) sectors %s/%s" % row)
		quit()
		return
	if "--twist" in OS.get_cmdline_user_args():
		# Road warp under a 3.7 x 1.7 m footprint: diagonal height mismatch,
		# i.e. how far one tyre sits off the plane of the other three / 2.
		var rows := twist_spots(source, origin)
		print("TWIST: %d spots over 10 cm" % rows.size())
		for row in rows.slice(0, 30): print("  twist %.2f m at %s (%s)" % row)
		quit()
		return
	if "--steep" in OS.get_cmdline_user_args():
		# Fixtures for tests/vehicle_wheel_contact_live.gd's hill section.
		for row in steep_points(source, origin, 12):
			print("STEEP [\"%s\", %.1f],  # grade %.1f%%, crossfall %.1f%%" % [row[0], row[1], row[2]*100.0, row[3]*100.0])
		quit()
		return
	var radii := {}
	var sharp_total := 0
	var default_total := 0
	var tuned_total := 0
	var samples := 0
	var worst := []
	for entry in source.vehicles:
		var pts := PackedVector2Array()
		for a in entry.path:
			var q := Vector2(a[0], a[1])-origin
			if pts.is_empty() or pts[-1].distance_squared_to(q) > .04: pts.append(q)
		if pts.size() < 3: continue
		if pts[0].distance_squared_to(pts[-1]) < .04: pts.resize(pts.size()-1)
		var dims := Vector3(entry.dimensions[0], entry.dimensions[1], entry.dimensions[2])
		var sharp := tyres_off(pts, dims)
		var shift := []
		for i in pts.size(): shift.append(0.0)
		if sharp > 0:
			# Lateral lane fix: nudge a vertex along its corner normal.
			for i in pts.size():
				var a := pts[(i-1+pts.size())%pts.size()]
				var b := pts[i]
				var c := pts[(i+1)%pts.size()]
				var reach := maxf(a.distance_to(b), b.distance_to(c))+dims.z*.5
				var here := tyres_off(Traffic.smooth_route(pts), dims, b, reach)
				if here == 0: continue
				var normal := Traffic.vertex_normal(a, b, c)
				var best := here
				for d in SHIFTS:
					var moved := pts.duplicate()
					moved[i] = b+normal*float(d)
					var off := tyres_off(Traffic.smooth_route(moved), dims, b, reach)
					if off < best:
						best = off
						shift[i] = d
						if off == 0: break
				if shift[i] != 0.0:
					pts[i] = b+normal*float(shift[i])
		
		var filleted := Traffic.smooth_route(pts)
		var by_default := tyres_off(filleted, dims)
		# Per-corner choice: keep the default fillet where it is clean,
		# otherwise the radius with the fewest off-asphalt tyre samples
		# around that corner (ties go to the wider, smoother radius).
		var chosen := []
		for j in pts.size(): chosen.append(Traffic.CORNER_RADIUS)
		for i in pts.size():
			var a := pts[(i-1+pts.size())%pts.size()]
			var b := pts[i]
			var c := pts[(i+1)%pts.size()]
			if absf((b-a).angle_to(c-b)) < deg_to_rad(2.0): continue
			var reach := maxf(a.distance_to(b), b.distance_to(c))+dims.z*.5
			var best_off := tyres_off(Traffic.smooth_route(pts, chosen), dims, b, reach)
			if best_off == 0: continue
			var pick: float = chosen[i]
			for r in CANDIDATES:
				chosen[i] = r
				var off := tyres_off(Traffic.smooth_route(pts, chosen), dims, b, reach)
				if off < best_off:
					best_off = off
					pick = r
			chosen[i] = pick
			if best_off > 0: worst.append([entry.id, i, b, best_off])
		var tuned := tyres_off(Traffic.smooth_route(pts, chosen), dims)
		if tuned >= by_default:
			chosen = []
			tuned = by_default
		var shifted := shift.any(func(v): return absf(float(v)) > .001)
		if not chosen.any(func(v): return absf(float(v)-Traffic.CORNER_RADIUS) > .001):
			chosen = []
		if shifted or not chosen.is_empty():
			radii[entry.id] = {"radii": chosen, "shift": shift}
		sharp_total += sharp
		default_total += by_default
		tuned_total += tuned
		samples += int(sample_route(pts)[1]/STEP)*4
		print("%-9s sharp %4d  fillet %4d  tuned %4d off-asphalt tyre samples" % [entry.id, sharp, by_default, tuned])
	print("ROAD AUDIT: %d tyre samples; off asphalt: sharp %d, %.0f m fillet %d, tuned %d" % [samples, sharp_total, Traffic.CORNER_RADIUS, default_total, tuned_total])
	print("Corners still leaving asphalt: %d" % worst.size())
	for w in worst.slice(0, 40): print("  %s corner %d at %s: %d tyre samples" % w)
	if write:
		var f := FileAccess.open("res://data/traffic-route-tuning.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(radii))
		f.close()
		print("Wrote data/traffic-route-tuning.json")
	quit()
