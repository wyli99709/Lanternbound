extends RefCounted

const HALF_WIDTH = 20.0
const BODY_HEIGHT = 80.0
const EDGE_MARGIN = HALF_WIDTH+6.0
const GRAVITY = 1800.0
const JUMP_SPEEDS = [560.0,735.0,925.0]
const AIR_SPEED = 240.0
const STEP = 1.0/60.0

var floors: Array[Rect2] = []
var exits: Array[Dictionary] = []
var tops: Array[Rect2] = []
var solids: Array[Rect2] = []
var pass_through: Dictionary = {}
var first_links: Dictionary = {}

func _init(terrain: Array, bounds: Vector2, closed_gates: Array[Rect2]) -> void:
	var runs: Array[Rect2] = []
	for tile in terrain:
		var rect: Rect2 = tile.rect
		if rect.end.x<bounds.x or rect.position.x>bounds.y: continue
		tops.append(rect)
		if tile.one_way:
			pass_through[rect] = tile.body
		else:
			solids.append(rect)
		var left = maxf(bounds.x+10,rect.position.x)
		var right = minf(bounds.y-10,rect.end.x)
		if right>left: runs.append(Rect2(left,rect.position.y,right-left,0))
	solids.append_array(closed_gates)
	runs.sort_custom(func(a: Rect2,b: Rect2):
		return a.position.x<b.position.x if a.position.y==b.position.y else a.position.y<b.position.y)
	var merged: Array[Rect2] = []
	for run in runs:
		if not merged.is_empty() and merged[-1].position.y==run.position.y and run.position.x<=merged[-1].end.x:
			merged[-1] = merged[-1].merge(run)
		else:
			merged.append(run)
	for run in merged: add_floor_sections(run)
	for source in floors.size():
		var links: Dictionary = {}
		for target in floors.size():
			if source==target: continue
			var link = find_link(floors[source],floors[target])
			if link.is_empty(): continue
			link.key = Vector2i(source,target)
			links[target] = link
		exits.append(links)

func add_floor_sections(run: Rect2) -> void:
	var y = run.position.y
	var spans = [Vector2(run.position.x+EDGE_MARGIN,run.end.x-EDGE_MARGIN)]
	for solid in solids:
		if solid.position.y>=y-1 or solid.end.y<=y-BODY_HEIGHT+1: continue
		var cut = Vector2(solid.position.x-EDGE_MARGIN,solid.end.x+EDGE_MARGIN)
		var open: Array[Vector2] = []
		for span in spans:
			if cut.x>=span.y or cut.y<=span.x:
				open.append(span)
			else:
				if cut.x>span.x: open.append(Vector2(span.x,cut.x))
				if cut.y<span.y: open.append(Vector2(cut.y,span.y))
		spans = open
	for span in spans:
		if span.y-span.x>=7: floors.append(Rect2(span.x,y,span.y-span.x,0))

func floor_below(feet: Vector2, depth: float=7.0) -> int:
	var found = -1
	var nearest = INF
	for i in floors.size():
		var floor_ = floors[i]
		var height = floor_.position.y-feet.y
		if height< -5 or height>depth: continue
		var outside = absf(clampf(feet.x,floor_.position.x,floor_.end.x)-feet.x)
		if outside>EDGE_MARGIN+12: continue
		var score = absf(height)+outside*0.20
		if score<nearest:
			nearest = score
			found = i
	return found

func next_link(source: int, target: int, rejected: Vector2i) -> Dictionary:
	if source<0 or target<0 or source==target: return {}
	var key := Vector4i(source, target, rejected.x, rejected.y)
	if not first_links.has(key):
		first_links[key] = find_first_link(source, target, rejected)
	return first_links[key]

func find_first_link(source: int, target: int, rejected: Vector2i) -> Dictionary:
	var frontier: Array[int] = [source]
	var first: Dictionary = {source: {}}
	var index = 0
	while index<frontier.size():
		var floor_id = frontier[index]
		index += 1
		for neighbor in exits[floor_id]:
			if first.has(neighbor) or Vector2i(floor_id,neighbor)==rejected: continue
			first[neighbor] = exits[floor_id][neighbor] if floor_id==source else first[floor_id]
			if neighbor==target: return first[neighbor]
			frontier.append(neighbor)
	return {}

func nearby_drop(link: Dictionary, feet: Vector2) -> Dictionary:
	if not link.has("platform"): return link
	var source = floors[link.key.x]
	var target = floors[link.key.y]
	var left = maxf(source.position.x,target.position.x)+3
	var right = minf(source.end.x,target.end.x)-3
	if left>right: return link
	var x = clampf(feet.x,left,right)
	for platform: Rect2 in pass_through:
		if pass_through[platform]!=link.platform: continue
		var adjusted = try_link(source,target,x,x,0,platform)
		if adjusted.is_empty(): return link
		adjusted.key = link.key
		adjusted.platform = link.platform
		return adjusted
	return link

func find_link(source: Rect2, target: Rect2) -> Dictionary:
	var drop = target.position.y-source.position.y
	var gap = maxf(target.position.x-source.end.x,source.position.x-target.end.x)
	if drop< -225 or gap>290: return {}
	if drop>15:
		# A deep drop straight through a shelf is safe if the simulated fall
		# hits the intended floor. Keep the shorter limit for lateral jumps.
		var through = find_drop_through(source,target)
		if not through.is_empty(): return through
		if drop>398: return {}
		for side in [-1,1]:
			var edge = source.end.x if side>0 else source.position.x
			var landing = clampf(edge+side*112,target.position.x+3,target.end.x-3)
			if (landing-edge)*side<EDGE_MARGIN+HALF_WIDTH+6 or absf(landing-edge)>215: continue
			var route = try_link(source,target,edge-side*2,landing,0)
			if not route.is_empty(): return route
	var from_x = clampf(target.get_center().x,source.position.x,source.end.x)
	var to_x = clampf(from_x,target.position.x+3,target.end.x-3)
	for lift in JUMP_SPEEDS:
		var height = lift*lift+2*GRAVITY*drop
		if height<0: continue
		var travel = (lift+sqrt(height))/GRAVITY
		if absf(from_x-to_x)<10 and drop<0:
			var up = try_link(source,target,from_x,to_x,lift)
			if not up.is_empty(): return up
		for side in [-1,1]:
			var edge = source.end.x if side>0 else source.position.x
			for reach in [76.0,108.0,145.0,184.0]:
				var landing = clampf(edge+side*reach,target.position.x+3,target.end.x-3)
				if (landing-edge)*side<10: continue
				for clearance in [44.0,65.0,22.0,2.0,90.0]:
					var launch = clampf(edge-side*clearance,source.position.x,source.end.x)
					if absf(landing-launch)>(travel-0.035)*AIR_SPEED: continue
					var route = try_link(source,target,launch,landing,lift)
					if not route.is_empty(): return route
	return {}

func find_drop_through(source: Rect2, target: Rect2) -> Dictionary:
	var left = maxf(source.position.x,target.position.x)+4
	var right = minf(source.end.x,target.end.x)-4
	if left>right: return {}
	for platform: Rect2 in pass_through:
		if platform.position.y!=source.position.y: continue
		var start = maxf(left,platform.position.x+EDGE_MARGIN)
		var end = minf(right,platform.end.x-EDGE_MARGIN)
		if start>end: continue
		var x = (start+end)*0.5
		var route = try_link(source,target,x,x,0,platform)
		if not route.is_empty():
			route.platform = pass_through[platform]
			return route
	return {}

func try_link(source: Rect2, target: Rect2, launch: float, landing: float, lift: float, ignored_top := Rect2()) -> Dictionary:
	var start = Vector2(launch,source.position.y)
	var finish = Vector2(landing,target.position.y)
	var foot = start
	var fall_speed = -lift
	var airborne = lift>0 or ignored_top.has_area()
	var relevant_tops: Array[Rect2] = []
	var relevant_walls: Array[Rect2] = []
	var left = minf(launch,landing)-HALF_WIDTH
	var right = maxf(launch,landing)+HALF_WIDTH
	for top in tops:
		if top!=ignored_top and top.end.x>left and top.position.x<right: relevant_tops.append(top)
	for wall in solids:
		if wall.end.x>left and wall.position.x<right: relevant_walls.append(wall)
	for i in 90:
		var x = move_toward(foot.x,finish.x,AIR_SPEED*STEP)
		if not airborne:
			airborne = true
			for top in relevant_tops:
				if top.position.y == start.y and x + HALF_WIDTH > top.position.x and x - HALF_WIDTH < top.end.x:
					airborne = false
					break
		fall_speed = minf(fall_speed+GRAVITY*STEP,1000) if airborne else 0.0
		var y = foot.y+fall_speed*STEP
		var contact = INF
		if airborne and fall_speed>0:
			for top in relevant_tops:
				if top.position.y>=foot.y-0.1 and top.position.y<=y and x+HALF_WIDTH>top.position.x and x-HALF_WIDTH<top.end.x:
					contact = minf(contact,top.position.y)
			y = minf(y,contact)
		var body = Rect2(x-HALF_WIDTH,y-BODY_HEIGHT,HALF_WIDTH*2,BODY_HEIGHT-1.1)
		for wall in relevant_walls:
			if body.intersects(wall): return {}
		if contact!=INF:
			if absf(y-finish.y)<0.1 and x>=target.position.x and x<=target.end.x:
				return {"launch":start,"landing":finish,"lift":lift}
			return {}
		foot = Vector2(x,y)
	return {}
