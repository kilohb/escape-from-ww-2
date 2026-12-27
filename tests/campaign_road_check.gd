extends "res://tests/range_check.gd"

const DB := preload("res://campaign/map_db.gd")
const Builder := preload("res://campaign/map_builder.gd")
const Terrain := preload("res://campaign/terrain.gd")


func run() -> void:
	for id in DB.IDS:
		var data := DB.load_map(id)
		var map := Builder.new()
		root.add_child(map)
		map.build(data)
		await frames(3)
		var space := map.get_world_3d().direct_space_state
		check_layers(map.ground,id,data.highways.size()+data.dirt_roads.size())
		print(id," buildings=",map.city.buildings.size()," courts=",map.city.courts.size()," stops=",map.tramway.stops)
		# A buried sandbag still has a hitbox. Check every low wall and
		# supply crate at each landmark against the actual walking surface.
		var pins: Array = data.zones + data.hq_bases + data.facilities + data.pois
		for wall in map.landmarks.vaults:
			var p := wall.get_center()
			var nearest := INF
			var base := 0.0
			for site in pins:
				var pin := Terrain.point(site.pos)
				if p.distance_squared_to(pin)<nearest:
					nearest = p.distance_squared_to(pin)
					base = map.ground.height_at(pin)
			var difference := map.ground.height_at(p)-base
			expect(absf(difference)<0.32,"%s floating/buried cover at %s by %.2f m"%[id,p,difference])
		var posts := map.forts.posts
		var positions := 0
		for zone in data.zones:
			if zone.landmark in ["lake_watch","hill"]:
				continue # Separate tower and summit works on the narrow crest.
			var street: Array = posts[zone.id].street
			positions += street.size()
			expect(not street.is_empty(),zone.id+" missing local cover")
			for pos in zone.sub_points:
				var point := Terrain.point(pos)
				expect(street.any(func(anchor): return anchor.distance_to(point)<24.0),
						zone.id+" uncovered sub-point "+str(point))
		print(id," inner positions=",positions)
		var sites := ["defend_hq",{"autumn":"z_bridge","snow":"z_lake","ash":"z_hill"}[data.weather]]
		for river in data.rivers:
			for crossing in river.crossings:
				if crossing.type != "bridge":
					sites.append("crossing_"+crossing.type)
		for site in sites:
			var post: Dictionary = posts.get(site,{})
			var guard: Vector2 = post.get("mg",Vector2.ZERO)
			expect(post.has("mg") and map.ground.grade_at(guard)>0.0,"%s missing dry gun post %s %s" % [id,site,post])
			if site == "crossing_ford":
				expect(post.has("apron"),id+" missing forward parapet at ford")
			if site == "defend_hq":
				expect(post.has_all(["mortar","supply"]),"%s missing reserves %s" % [id,post])
		expect(not map.city.buildings.is_empty() and not map.city.courts.is_empty(),id+" empty urban districts")
		var wings := 0
		for house in map.city.buildings:
			if not house.has("parts"):
				continue
			wings += 1
			var recess: Vector2 = house.porch
			var outside: Vector2 = recess+(recess-house.parts[1].get_center()).normalized()*1.5
			var open := map.walkable(recess,0.13) and map.walkable(outside) and map.walkable(recess.lerp(outside,0.5))
			expect(open and not map.walkable(house.parts[0].get_center()) and not map.walkable(house.parts[1].get_center()),
					"%s mismatched wing or recessed frontage at %s" % [id,recess])
		expect(wings>0,id+" no recessed fronts")
		print(id," recessed fronts=",wings)
		if data.weather == "ash":
			expect(map.tramway.stops.has(Vector2(13,-14)) and map.tramway.stops.size()>=3 and map.tramway.get_child_count()>0,"Missing tram service or stops")
			var route: Array = data.dirt_roads[0].points
			for i in range(1,route.size()):
				var a := Terrain.point(route[i-1])
				var b := Terrain.point(route[i])
				var clear := true
				var steps := ceili(a.distance_to(b)*2)
				for j in steps+1:
					clear = clear and map.walkable(a.lerp(b,float(j)/steps))
				expect(clear,"Blocked tram line "+str(a)+" to "+str(b))
		var peak := map.ground.land_mesh.get_aabb().end.y
		var steepest := 0.0
		var heights := map.ground._heights
		var stride := map.ground._cols
		for i in heights.size():
			if i%stride:
				steepest = maxf(steepest,absf(heights[i]-heights[i-1]))
			if i >= stride:
				steepest = maxf(steepest,absf(heights[i]-heights[i-stride]))
		var grade := rad_to_deg(atan(steepest * sqrt(2) / Terrain.STEP))
		var band: Vector2 = {"autumn":Vector2(32,38),"snow":Vector2(95,115),"ash":Vector2(55,65)}[data.weather]
		expect(grade <= 18.0 and peak >= band.x and peak <= band.y,id+" ordinary slope / relief")
		match data.weather:
			"autumn":
				expect(map.ground.grade_at(Vector2(190,-131)) >= 24, "AA ridge above Polish river plain")
			"snow":
				var island := map.ground.island.get_center()
				expect(map.ground.grade_at(island+Vector2(0,40)) < -1.6, "Lake bed must clear the hulls")
				for corner in [Vector2(10,8),Vector2(10,-8),Vector2(-10,8),Vector2(-10,-8)]:
					expect(map.ground.grade_at(island+corner)>=1.2,"Dry island watch post")
				var approach := map.ground.grade_at(Vector2(282,-168))
				expect(map.ground.grade_at(Vector2(332,-253)) > approach+8,"HQ ridge above convoy road")
			"ash":
				var crest := map.ground.grade_at(Vector2(4,-284))
				expect(crest>=55 and crest>map.ground.grade_at(Vector2(4,-131))+20,"Kurgan above terraces")
		print("%s summit %.1f m, upper slope bound %.2f°, trenches %d, shell holes %d" % [
				id,peak,grade,map.forts.trenches.size(),map.forts.craters.size()])
		expect(map.battlefields.roadblocks.size() >= 3 and not map.battlefields.fires.is_empty(),id+" missing staged wrecks")
		var main := 0
		var count_bad := 0
		var scenery := map.landscape.footprints + map.ground.footprints
		for group: Array in [data.highways,data.dirt_roads]:
			for road in group:
				for i in range(1,road.points.size()):
					var a := Terrain.point(road.points[i-1])
					var b := Terrain.point(road.points[i])
					var shoulder: float = road.width_m / 2 + 2
					var label := "%s %s %d" % [id,road.name,i]
					var failures := 0
					for footprint in scenery:
						var p := Vector2(footprint.x,footprint.y)
						var nearest := Geometry2D.get_closest_point_to_segment(p,a,b)
						if p.distance_to(nearest) < shoulder + footprint.z - 0.0001:
							failures += 1
					count_bad += failures
					expect(not failures,"%s through %d pieces of scenery" % [label,failures])
					if group == data.highways:
						main += 1
						# Intersect the full road prism with the actual Jolt shapes.
						var query := PhysicsShapeQueryParameters3D.new()
						var box := BoxShape3D.new()
						box.size = Vector3(a.distance_to(b),1.6,road.width_m - 0.005)
						query.shape = box
						query.transform = Transform3D(Basis(Vector3.UP,-(b-a).angle()),Terrain.world((a+b)/2,0.85))
						for hit in space.intersect_shape(query,128):
							var body: StaticBody3D = hit.collider
							var owner_id := body.shape_find_owner(hit.shape)
							var center := body.shape_owner_get_transform(owner_id).origin
							var extents: Vector3 = body.shape_owner_get_shape(owner_id,0).size
							var staged := false
							for wreck in map.battlefields.roadblocks:
								if wreck.get_center().is_equal_approx(Vector2(center.x,center.z)) and wreck.size.is_equal_approx(Vector2(extents.x,extents.z)):
									staged = true
									break
							expect(staged,"%s unplanned obstacle %s" % [label,center])
						# The swept centre lane includes the entire turning disk at each bend.
						box.size.z = 6.4
						expect(space.intersect_shape(query,1).is_empty(),label+" tank lane")
						var turn := CylinderShape3D.new()
						turn.radius = 3.2
						query.shape = turn
						for pivot in [a,b]:
							query.transform = Transform3D(Basis.IDENTITY,Terrain.world(pivot,1))
							expect(space.intersect_shape(query,1).is_empty(),label+" tank turn at "+str(pivot))
		# Check the entire painted parking frame, not only the scout at its centre.
		var pads: Array[Rect2] = []
		for entry in data.hq_bases + data.zones:
			for pair in entry.vehicle_spawns:
				var p := Terrain.point(pair)
				var pad := Rect2(p - Vector2(4,2.25), Vector2(8,4.5))
				var clear := map.ground.bounds.encloses(pad) and map.walkable(p)
				for occupied in pads:
					clear = clear and not pad.intersects(occupied)
				for wall in map.blockers:
					clear = clear and not pad.intersects(wall)
				expect(clear,id + " obstructed vehicle frame at " + str(p))
				pads.append(pad)
		for marker in data.hq_bases + data.zones + data.facilities + data.pois:
			var landing := map.landing(Terrain.point(marker.pos))
			expect(map.walkable(landing),id + " invalid landing at " + marker.id)
		expect(map.landscape.footprints.size() > 1000, "Generated scenery must be present")
		print("%s  %d highways, %d scenery clusters, %d in shoulder or road, %d solids" % [
				id,main,scenery.size(),count_bad,map.blockers.size()])
		map.queue_free()
		await frames(2)
	print("CAMPAIGN ROADS  %d/%d" % [count-problems.size(), count])
	quit(int(not problems.is_empty()))


func check_layers(ground: Terrain, id: String, count_roads: int) -> void:
	var heights := []
	for node in ground.get_children():
		if not node is MeshInstance3D or not node.material_override is ShaderMaterial:
			continue
		var paint: ShaderMaterial = node.material_override
		if paint.get_shader_parameter("surface") not in [1,2]:
			continue
		if node.position.y not in heights:
			heights.append(node.position.y)
	expect(heights.size() == count_roads,id + " coplanar roads")
