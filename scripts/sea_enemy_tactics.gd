extends RefCounted

const Navigation = preload("res://scripts/sea_navigation.gd")
const SHRIMP_RANGE = Vector2(250,420)
const RETREAT_DISTANCE = {"shrimp":210.0,"caster":270.0}
const SAFE_LANDING = 220.0

static func nearby_threat(enemy, point: Vector2, distance: float) -> bool:
	var offset: Vector2 = enemy.arena.player.position-point
	return absf(offset.x)<distance and absf(offset.y)<140

static func under_pressure(enemy) -> bool:
	var hero = enemy.arena.player
	var offset: Vector2 = hero.position-enemy.position
	# A player on a separate terrace is a ranged target. A player dropping
	# towards this terrace is a threat even before their feet touch down.
	var arriving_from_above = offset.y<0 and hero.velocity.y>100 and absf(offset.y)<160
	if offset.y>56 or offset.y< -96 and not arriving_from_above: return false
	var closing = maxf(0,-signf(offset.x)*hero.velocity.x)
	var reaction_distance = float(RETREAT_DISTANCE[enemy.kind])+minf(70,closing*0.22)
	return absf(offset.x)<reaction_distance

# Choose the first safe move out of reach. The next floor need not already
# have a throwing angle; the shrimp can find a shot after landing.
static func escape_link(enemy, nav: Navigation, floor_id: int, toward: int) -> Dictionary:
	var hero: Vector2 = enemy.arena.player.position
	var best: Dictionary = {}
	var best_score = -INF
	for raw_link in nav.exits[floor_id].values():
		if raw_link.key==enemy.blocked_link(): continue
		var link = nav.nearby_drop(raw_link,enemy.position)
		var to_launch: float = link.launch.x-enemy.position.x
		if to_launch*toward>16 or absf(to_launch)>120: continue
		if nearby_threat(enemy,link.landing,SAFE_LANDING): continue
		if (link.landing.x-enemy.position.x)*toward>32: continue
		var gain: float = hero.distance_to(link.landing)-hero.distance_to(enemy.position)
		if gain<30: continue
		# Prefer the nearby exit over sending the enemy several floors away.
		var score = minf(gain,160)-absf(to_launch)-0.18*absf(link.landing.y-enemy.position.y)
		if score>best_score:
			best_score = score
			best = link
	return best

static func spear_lane(enemy, point: Vector2) -> bool:
	var target: Vector2 = enemy.arena.player.position+Vector2(0,-70)
	if absf(target.x-point.x)>515.0: return false
	var side = 1 if target.x>point.x else -1
	return not enemy.spear_solution(point,target,side).is_empty()

# Two guards can discover the same firing lane. The later guard yields
# along this floor if another clear shot fits beside its partner.
static func spread_shooters(enemy, floor_: Rect2, toward: int) -> float:
	for other in enemy.arena.living:
		if other==enemy or other.dead or other.kind!="shrimp": continue
		if other.get_instance_id()>enemy.get_instance_id(): continue
		var dx: float = enemy.position.x-other.position.x
		if absf(dx)>=72 or absf(enemy.position.y-other.position.y)>16: continue
		var away = int(signf(dx)) if absf(dx)>6 else -toward
		for side: int in [away,-away]:
			var x = clampf(other.position.x+side*82,floor_.position.x,floor_.end.x)
			var point = Vector2(x,floor_.position.y)
			if absf(x-other.position.x)<72 or nearby_threat(enemy,point,RETREAT_DISTANCE.shrimp): continue
			if spear_lane(enemy,point) and enemy.walk_clear(side,4): return side*115.0
	return 0.0

static func firing_position(enemy, nav: Navigation, current: int) -> Dictionary:
	var hero: Vector2 = enemy.arena.player.position
	var best: Dictionary = {}
	var best_score = -INF
	for floor_id in nav.floors.size():
		var floor_: Rect2 = nav.floors[floor_id]
		var candidates = [clampf(hero.x-335,floor_.position.x,floor_.end.x),
			clampf(hero.x+335,floor_.position.x,floor_.end.x),floor_.get_center().x,
			floor_.position.x+8,floor_.end.x-8]
		if floor_id==current: candidates.append(clampf(enemy.position.x,floor_.position.x,floor_.end.x))
		var travel = route_cost(enemy,nav,current,floor_id)
		if travel==INF: continue
		for x in candidates:
			var point = Vector2(x,floor_.position.y)
			if nearby_threat(enemy,point,RETREAT_DISTANCE[enemy.kind]+30): continue
			if floor_id==current and absf(point.y-hero.y)<140 and (x-hero.x)*(enemy.position.x-hero.x)<0: continue
			var gap = absf(x-hero.x)
			if not spear_lane(enemy,point): continue
			var edge_space = minf(x-floor_.position.x,floor_.end.x-x)
			var score = minf(70,edge_space)*0.4-point.distance_to(enemy.position)*0.12-travel
			var range_error = absf(gap-clampf(gap,SHRIMP_RANGE.x,SHRIMP_RANGE.y))
			score -= absf(gap-335)*0.35+range_error+absf(point.y-hero.y)*0.10
			for other in enemy.arena.living:
				if other==enemy or other.dead: continue
				if absf(other.position.y-point.y)<50:
					score -= maxf(0,105-absf(other.position.x-x))*0.65
				if not other.reposition.is_empty() and absf(other.reposition.point.y-point.y)<50:
					score -= maxf(0,105-absf(other.reposition.point.x-x))*0.65
			if score>best_score:
				best_score = score
				best = {"floor":floor_id,"point":point}
	return best

static func route_cost(enemy, nav: Navigation, source: int, target: int) -> float:
	var cost = 0.0
	var current = source
	var from: Vector2 = enemy.position
	var hero: Vector2 = enemy.arena.player.position
	for i in nav.floors.size():
		if current==target: return cost
		var link = nav.next_link(current,target,enemy.blocked_link())
		if not link.is_empty(): link = nav.nearby_drop(link,from)
		if link.is_empty() or nearby_threat(enemy,link.landing,SAFE_LANDING): return INF
		if absf(from.y-hero.y)<140 and (from.x-hero.x)*(link.launch.x-hero.x)<0: return INF
		if nearby_threat(enemy,link.launch,120) and link.launch.distance_to(hero)<from.distance_to(hero)-18: return INF
		cost += 75
		current = link.key.y
		from = link.landing
	return INF
