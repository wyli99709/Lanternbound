extends Node

const Motion = preload("res://scripts/player_combat_motion.gd")
const ARMORS := ["travel_clothes", "copper_armor", "silver_armor", "gold_armor"]
const OUTPUT := "res://validation/feedback_20261124_playtest/"
const CHAPTERS := ["level_01", "level_02", "level_03"]
const APPROVED_IMAGES := {
	"copper_armor": "res://art/shop_armor_beast_review/level_v4/01_bamboo_copper_armor.png",
	"silver_armor": "res://art/shop_armor_beast_review/level_v4/02_tidal_silver_armor.png",
	"gold_armor": "res://art/shop_armor_beast_review/level_v4/03_cloud_plume_gold_armor.png",
}
var game
var checks := 0
var failures := 0
var graphical := false
var recording := false
var recorded_ticks := 0
var recorded_frames := 0
var tracked_hero
var case_id := ""
var stage := ""
var tracking_frames := 0
var hidden_frames := 0
var attachment_issues: Dictionary = {}
var observed_poses: Dictionary = {}
var observed_facings: Dictionary = {}
var captures: Array = []
var cases: Array = []
var asset_checks: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	graphical = DisplayServer.get_name() != "headless"
	run.call_deferred()


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
	print("ARMOR ", "PASS " if value else "FAIL ", message)


func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		if is_instance_valid(tracked_hero):
			check_attachment()
		if recording and graphical:
			recorded_ticks += 1
			if recorded_ticks % 6 == 0:
				await RenderingServer.frame_post_draw
				var image := get_viewport().get_texture().get_image()
				var point: Vector2 = tracked_hero.get_global_transform_with_canvas().origin
				var corner := Vector2i(clampi(int(point.x)-160,0,image.get_width()-320),
					clampi(int(point.y)-190,0,image.get_height()-240))
				var crop := image.get_region(Rect2i(corner,Vector2i(320,240)))
				crop.save_png(OUTPUT + "motion/" + case_id + "/%04d.png" % recorded_frames)
				captures.append({"frame":recorded_frames,"stage":stage,"pose":tracked_hero.current_pose})
				recorded_frames += 1


func check_attachment() -> void:
	tracking_frames += 1
	var equipped: String = Session.profile.equipped.armor
	var active: Sprite2D = tracked_hero.run_rig.frame_sprite if tracked_hero.run_rig.visible else tracked_hero.sprite
	observed_poses[active.get_node("EquippedArmor").pose_id] = true
	observed_facings[str(tracked_hero.facing)] = true
	if not tracked_hero.visual.visible:
		hidden_frames += 1
	for body: Sprite2D in [tracked_hero.sprite, tracked_hero.run_rig.frame_sprite]:
		var armor = body.get_node("EquippedArmor")
		if armor.get_parent() != body or armor.source != body or not armor.transform.is_equal_approx(Transform2D.IDENTITY):
			attachment_issues["armor detached or has its own transform: " + stage] = true
		if not armor.global_transform.is_equal_approx(body.global_transform):
			attachment_issues["armor global transform differs from body: " + stage] = true
		if armor.item_id != equipped:
			attachment_issues["stale equipped armor: " + stage] = true
		if equipped == "travel_clothes":
			if armor.visible:
				attachment_issues["unequipped armor remains visible: " + stage] = true
			if body.self_modulate.a < 0.99:
				attachment_issues["original body not restored after unequipping: " + stage] = true
			continue
		if armor.armor_texture != DB.texture(DB.items[equipped].icon):
			attachment_issues["wrong approved texture: " + stage] = true
		var expected_pose := body.texture.resource_path.get_file().get_basename()
		if body.texture is AtlasTexture:
			for id in Motion.frames:
				if Motion.frames[id].texture == body.texture:
					expected_pose = id
					break
		if not armor.visible or armor.pose_id != expected_pose:
			attachment_issues["missing or lagging pose " + expected_pose + ": " + stage] = true
		if body.self_modulate.a > 0.001 or armor.skin_texture == null:
			attachment_issues["old clothing remains underneath the outfit: " + stage] = true
		elif armor.skin_texture != DB.texture(armor.pose_data.path):
			attachment_issues["wrong whole-body outfit frame: " + stage] = true
		var held = tracked_hero.held_weapon if body == tracked_hero.sprite else tracked_hero.run_rig.held_weapon
		if held.hands.texture != armor.skin_texture:
			attachment_issues["hand occlusion draws the old outfit: " + stage] = true
		if held.grip_position.distance_to(armor.anchor("grip",held.grip_position)) > 0.1:
			attachment_issues["weapon grip differs from outfit hand: " + stage] = true
		if not tracked_hero.visual.visible and armor.is_visible_in_tree():
			attachment_issues["armor remains visible during sunfall body disappearance"] = true


func shot(name_: String) -> void:
	if graphical:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUTPUT + name_ + ".png")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	Session.new_game()
	var skin_definitions := DB.read_json("armor_skins")
	for id in APPROVED_IMAGES:
		var live_path: String = "res://" + DB.items[id].icon
		var source_hash := FileAccess.get_sha256(APPROVED_IMAGES[id])
		var live_hash := FileAccess.get_sha256(live_path)
		expect(not source_hash.is_empty() and source_hash == live_hash, "installed PNG matches the approved artwork " + id)
		var frames: Dictionary = skin_definitions.items[id].frames
		var complete := frames.size() == 42
		for frame in frames.values():
			complete = complete and ResourceLoader.exists("res://"+frame.path)
		expect(complete,"42 full-body outfit frames available " + id)
		asset_checks.append({"armor":id,"installed":live_path,"approved":APPROVED_IMAGES[id],"sha256":live_hash,"outfit_frames":frames.size()})
	var original_hp: int = Session.stats().hp
	Session.profile.level = 7
	Session.profile.cleared_levels = ["level_01", "level_02"]
	Session.profile.materials.spirit_sand = 1000
	Session.profile.learned_skills = ["dash", "lantern_wheel", "tidal_spin", "sunfall"]
	Session.profile.skill_levels = {"dash":4, "lantern_wheel":4, "tidal_spin":4, "sunfall":4}
	Session.ensure_skill_levels()
	expect(not Session.purchase_equipment("gold_armor"), "gold armor uses the existing spirit unlock")
	Session.profile.shop_flags = ["level_03_rest"]
	Session.commit()
	var unarmored_hp: int = Session.stats().hp
	var attack: int = Session.stats().attack
	for id in ARMORS.slice(1):
		var index := ARMORS.find(id) - 1
		expect(int(DB.items[id].price) == [28,56,108][index] and int(DB.items[id].max_hp) == [24,40,60][index],
			"original price and health retained " + id)
		expect(Session.purchase_equipment(id), "purchase " + id)
		var money: int = Session.profile.materials.spirit_sand
		expect(not Session.purchase_equipment(id) and Session.profile.materials.spirit_sand == money,
			"duplicate armor purchase is free of charges " + id)
		expect(Session.equip(id) and Session.stats().hp == unarmored_hp + int(DB.items[id].max_hp)
			and Session.stats().attack == attack, "armor only adds the configured maximum health " + id)
	expect(original_hp == 108 and Session.profile.materials.spirit_sand == 808, "three armors cost exactly 192 sand")
	var current_path: String = Session.save_path
	Session.save_path = "user://missing_armor_directory/blocked.json"
	expect(not Session.equip("copper_armor") and Session.profile.equipped.armor == "gold_armor",
		"failed save retains the equipped armor")
	Session.save_path = current_path
	expect(Session.load_game() and Session.profile.equipped.armor == "gold_armor", "armor survives save reload")
	var legacy: Dictionary = Session.committed.duplicate(true)
	legacy.profile.equipped.erase("armor")
	legacy.profile.owned_equipment.erase("travel_clothes")
	var file := FileAccess.open(Session.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	expect(Session.load_game() and Session.profile.equipped.armor == "travel_clothes"
		and "travel_clothes" in Session.profile.owned_equipment
		and Session.profile.equipped.weapon == "repair_staff", "older saves receive the original clothing and retain equipment")
	Session.commit()
	game.show_shop()
	await ticks(3)
	var shop = game.ui.get_child(game.ui.get_child_count() - 1)
	for id in ARMORS.slice(1):
		shop.selected_id = id
		shop.rebuild()
		await ticks(2)
		await shot("shop_" + id)
	var cards: Array = game.find_children("ShopCard_*", "Button", true, false)
	var enclosed: bool = cards.size() == 9
	for card in cards:
		enclosed = enclosed and Rect2(0, 0, 1280, 720).encloses(card.get_global_rect())
	expect(enclosed, "all nine shop cards fit the viewport")
	await shot("shop")
	for id in ARMORS.slice(1):
		Session.equip(id)
		game.open_bag()
		await ticks(2)
		var portrait_armor = game.ui.find_child("EquippedArmor",true,false)
		expect(portrait_armor != null and portrait_armor.item_id == id and portrait_armor.skin_texture != null
			and portrait_armor.source.self_modulate.a == 0.0,"inventory shows full-body outfit " + id)
		await shot("bag_" + id)
		game.close_overlay()
	game.show_camp()
	await ticks(3)
	var camp_armor = game.ui.find_child("EquippedArmor",true,false)
	expect(camp_armor != null and camp_armor.item_id == "gold_armor" and camp_armor.source.self_modulate.a == 0.0,
		"camp uses the same full-body outfit")
	await shot("camp_gold_armor")
	await pose_review()
	await weapon_fit_review()
	if not "--armor-poses" in OS.get_cmdline_user_args():
		for chapter in CHAPTERS:
			for armor in ARMORS.slice(1):
				await combat_review(chapter, armor)
	var report := FileAccess.open(OUTPUT + "report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures,"graphical":graphical,
		"assets":asset_checks,"rendering":"full_body_frame_replacement","outfit_frames":126,
		"pose_count":42,"pose_facings":[1,-1],"weapon_fit_views":1008,"cases":cases},"\t"))
	report.close()
	print("ARMOR RESULT ", checks, " checks, ", failures, " failures")
	GameAudio.quit_game(1 if failures else 0)


func display_pose(hero, id: String) -> void:
	hero.pose("idle")
	hero.visual.rotation = 0.0
	hero.sprite.modulate = Color.WHITE
	hero.run_rig.modulate = Color.WHITE
	hero.run_rig.visible = id.begins_with("run_")
	if DB.art.actors.hero.frames.has(id):
		hero.pose(id)
		hero.run_rig.frame_sprite.texture = DB.pose("hero", id)
	else:
		var frame: Dictionary = Motion.frames[id]
		var texture: AtlasTexture = frame.texture
		hero.sprite.position = -(Motion.point(frame.foot) - texture.region.position) * Motion.FRAME_SCALE
		hero.sprite.scale = Vector2.ONE * Motion.FRAME_SCALE
		hero.current_pose = id
		hero.held_weapon.set_combat_frame(frame, Vector2.RIGHT, id in ["spin_back_left", "spin_back_right"])
	hero.sprite.modulate.a = 0.0 if hero.run_rig.visible else 1.0


func pose_review() -> void:
	game.start_run("level_01")
	await ticks(8)
	var field = game.level
	field.set_physics_process(false)
	for enemy in field.living:
		enemy.set_physics_process(false)
	var hero = field.player
	hero.set_physics_process(false)
	hero.position = Vector2(420, 620)
	field.camera.position = Vector2(640, 360)
	Motion.load_frames()
	var poses: Array = DB.art.actors.hero.frames.keys()
	poses.append_array(Motion.frames.keys())
	var reference: Dictionary = {}
	for armor in ARMORS:
		Session.equip(armor)
		var synced := true
		var geometry_matches := true
		var original_body_hidden := true
		var whole_frames_match := true
		var feet_aligned := true
		var hands_match := true
		var boots_changed := true
		var visible_changes := true
		for direction in [1,-1]:
			hero.facing = direction
			var atlas: Image
			if graphical:
				atlas = Image.create(1440,1512,false,Image.FORMAT_RGBA8)
				atlas.fill(Color("142c29"))
			for index in poses.size():
				var id: String = poses[index]
				var key := "%s_%s" % [id,direction]
				display_pose(hero,id)
				var active: Sprite2D = hero.run_rig.frame_sprite if hero.run_rig.visible else hero.sprite
				var visual = active.get_node("EquippedArmor")
				synced = synced and (not visual.visible if armor == "travel_clothes" else visual.visible and visual.pose_id == id)
				if armor == "travel_clothes":
					original_body_hidden = original_body_hidden and active.self_modulate.a == 1.0
				else:
					original_body_hidden = original_body_hidden and active.self_modulate.a == 0.0
					whole_frames_match = whole_frames_match and visual.skin_texture != null
					if visual.skin_texture != null:
						whole_frames_match = whole_frames_match and visual.skin_texture.get_size() == active.texture.get_size()
						feet_aligned = feet_aligned and Motion.point(visual.pose_data.source_sole).distance_to(Motion.point(visual.pose_data.worn_sole)) <= 1.5
					var held = hero.run_rig.held_weapon if hero.run_rig.visible else hero.held_weapon
					hands_match = hands_match and held.hands.texture == visual.skin_texture
				var signature: Array = [active.texture,active.transform,hero.visual.transform]
				if armor == "travel_clothes":
					reference[key] = signature
				else:
					geometry_matches = geometry_matches and signature == reference[key].slice(0,3)
				if graphical:
					await RenderingServer.frame_post_draw
					var frame := get_viewport().get_texture().get_image().get_region(Rect2i(270,360,300,270))
					if armor == "travel_clothes":
						reference[key].append(frame.duplicate())
					else:
						visible_changes = changed_pixels(frame,reference[key][3]) > 20 and visible_changes
						var sole: Vector2 = active.get_global_transform_with_canvas() * Motion.point(visual.pose_data.worn_sole) - Vector2(270,360)
						var boot_region := Rect2i(Vector2i(sole)-Vector2i(70,24),Vector2i(140,28)).intersection(Rect2i(0,0,300,270))
						boots_changed = changed_pixels(frame.get_region(boot_region),reference[key][3].get_region(boot_region)) > 20 and boots_changed
					frame.resize(240,216,Image.INTERPOLATE_LANCZOS)
					atlas.blit_rect(frame,Rect2i(0,0,240,216),Vector2i((index%6)*240,(index/6)*216))
			if graphical:
				atlas.save_png(OUTPUT+armor+("_right" if direction>0 else "_left")+"_poses.png")
		expect(synced, "all 42 poses in both directions display the equipped armor " + armor)
		expect(geometry_matches, "original textures, transforms and foot anchors retained in both directions " + armor)
		expect(original_body_hidden,"old body is hidden under armor and restored for plain clothes " + armor)
		if armor != "travel_clothes":
			expect(whole_frames_match,"all 84 views use complete outfit frames matching the animation canvas " + armor)
			expect(feet_aligned,"all 84 views keep the original visual foot baseline " + armor)
			expect(hands_match,"hand occlusion uses the new outfit rather than old sleeves " + armor)
		if graphical:
			if armor != "travel_clothes":
				expect(visible_changes,"armor visibly renders on all 84 pose and facing combinations " + armor)
				expect(boots_changed,"rendered boots change on all 84 views instead of exposing old shoes " + armor)
	hero.set_physics_process(true)


func weapon_fit_review() -> void:
	var hero = game.level.player
	hero.set_physics_process(false)
	var poses: Array = DB.art.actors.hero.frames.keys()
	poses.append_array(Motion.frames.keys())
	var weapons := ["repair_staff","bamboo_staff","mist_staff","returning_light_staff"]
	for weapon in weapons.slice(1):
		expect(Session.purchase_equipment(weapon),"purchase weapon for outfit compatibility " + weapon)
	for armor in ARMORS.slice(1):
		Session.equip(armor)
		for weapon in weapons:
			Session.equip(weapon)
			var attached := true
			for direction in [1,-1]:
				hero.facing = direction
				for id: String in poses:
					display_pose(hero,id)
					var active: Sprite2D = hero.run_rig.frame_sprite if hero.run_rig.visible else hero.sprite
					var outfit = active.get_node("EquippedArmor")
					var held = hero.run_rig.held_weapon if hero.run_rig.visible else hero.held_weapon
					var item: Dictionary = held.definitions.items.get(weapon,held.REPAIR_STAFF)
					var actual: Vector2 = held.weapon.to_global(Motion.point(item.grip))
					var expected: Vector2 = active.to_global(outfit.anchor("grip",held.grip_position))
					attached = attached and actual.distance_to(expected)<0.1 and held.item_id==weapon
					attached = attached and held.hands.texture==outfit.skin_texture and active.self_modulate.a==0.0
			expect(attached,"all 84 poses keep weapon in armored hands " + armor + " " + weapon)
			hero.facing = 1
			display_pose(hero,"idle")
			await shot("weapon_fit_"+armor+"_"+weapon)
	Session.equip("repair_staff")
	hero.set_physics_process(true)


func changed_pixels(image: Image, original: Image) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var after := image.get_pixel(x,y)
			var before := original.get_pixel(x,y)
			if maxf(absf(after.r-before.r),maxf(absf(after.g-before.g),absf(after.b-before.b))) > 3.0/255.0:
				count += 1
	return count




func prepare_action(hero, home: Vector2, direction: int) -> void:
	hero.clear_action(true)
	hero.position = home
	hero.velocity = Vector2.ZERO
	hero.facing = direction
	await ticks(3)


func combat_review(chapter: String, armor: String) -> void:
	Session.equip(armor)
	game.start_run(chapter)
	await ticks(12)
	var field = game.level
	field.set_physics_process(false)
	for enemy in field.living:
		enemy.set_physics_process(false)
	var hero = field.player
	case_id = chapter + "_" + armor
	stage = "idle"
	tracked_hero = hero
	tracking_frames = 0
	hidden_frames = 0
	attachment_issues = {}
	observed_poses = {}
	observed_facings = {}
	captures = []
	recorded_ticks = 0
	recorded_frames = 0
	recording = graphical and "--armor-record" in OS.get_cmdline_user_args()
	if recording:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT+"motion/"+case_id))
	expect(hero.is_on_floor(),case_id+" begins on actual terrain")
	await shot(case_id+"_idle")
	for direction in [1,-1]:
		var input: String = "move_right" if direction>0 else "move_left"
		stage = "run_right" if direction>0 else "run_left"
		Input.action_press(input)
		await ticks(18)
		expect(hero.run_rig.visible and hero.run_rig.frame_sprite.get_node("EquippedArmor").item_id==armor,
			case_id+" running armor follows facing "+str(direction))
		await shot(case_id+"_"+stage)
		await ticks(6)
		Input.action_release(input)
		await ticks(8)
	var home: Vector2 = hero.position
	stage = "double_jump"
	hero.perform_jump(false)
	await ticks(12)
	hero.perform_jump(true)
	await ticks(12)
	await shot(case_id+"_jump")
	await ticks(90)
	expect(hero.is_on_floor() and absf(hero.position.y-home.y)<3.0,case_id+" double jump returns to same floor")
	var target = field.spawn_enemy("wood_puppet",hero.position+Vector2(65,0),10000)
	target.set_physics_process(false)
	await ticks(2)
	stage = "air_attack"
	await prepare_action(hero,home,1)
	hero.perform_jump(false)
	await ticks(10)
	target.position = hero.position+Vector2(65,-20)
	var before: int = target.hp
	hero.start_action("air",DB.combat.air_attack)
	await ticks(8)
	await shot(case_id+"_air_attack")
	await ticks(90)
	expect(hero.is_on_floor() and hero.state=="idle" and target.hp<before,case_id+" airborne attack damages target and lands")
	for direction in [1,-1]:
		var suffix := "_right" if direction>0 else "_left"
		for combo in 3:
			stage = "combo_"+str(combo+1)+suffix
			await prepare_action(hero,home,direction)
			target.position = home+Vector2(direction*65,0)
			before = target.hp
			hero.start_combo(combo)
			await ticks(8)
			await shot(case_id+"_"+stage)
			await ticks(ceili(float(DB.combat.combo.attacks[combo].duration)*60.0)+4)
			expect(hero.state=="idle" and hero.sprite.get_node("EquippedArmor").visible,
				case_id+" combo recovers "+stage)
			expect(target.hp<before,case_id+" combo damages target "+stage)
		for skill in DB.combat.skills:
			stage = skill+suffix
			await prepare_action(hero,home,direction)
			hero.cooldowns[skill] = 0.0
			target.position = home+Vector2(direction*65,0)
			before = target.hp
			expect(hero.try_skill(skill),case_id+" casts "+stage)
			await ticks(14)
			await shot(case_id+"_"+stage)
			await ticks(int({"dash":36,"lantern_wheel":170,"tidal_spin":50,"sunfall":140}[skill])-14)
			expect(hero.state=="idle" and hero.visual.visible and hero.sprite.get_node("EquippedArmor").visible,
				case_id+" skill restores body and armor "+stage)
			expect(target.hp<before,case_id+" skill damages target "+stage)
		stage = "golden_avatar"+suffix
		await prepare_action(hero,home,direction)
		target.position = home+Vector2(direction*280,0)
		before = target.hp
		hero.cooldowns.golden_avatar = 0.0
		expect(hero.try_awakening(),case_id+" casts "+stage)
		await ticks(8)
		var input: String = "move_right" if direction>0 else "move_left"
		Input.action_press(input)
		await ticks(21)
		Input.action_release(input)
		await ticks(13)
		await shot(case_id+"_"+stage)
		await ticks(180)
		expect(hero.state=="idle" and not is_instance_valid(hero.awakening.view),
			case_id+" moving avatar completes "+suffix)
		expect(target.hp<before,case_id+" moving avatar damages target "+suffix)
	stage = "hurt"
	await prepare_action(hero,home,1)
	hero.invulnerable = 0.0
	before = hero.hp
	expect(hero.take_damage(1,-1),case_id+" accepts nonlethal damage")
	await ticks(3)
	await shot(case_id+"_hurt")
	await ticks(42)
	expect(hero.state=="idle" and hero.hp==before-1,case_id+" hurt flash and pose recover")
	stage = "equipment_swap"
	expect(Session.equip("travel_clothes"),case_id+" unequips armor in level")
	await ticks(2)
	expect(not hero.sprite.get_node("EquippedArmor").visible and not hero.run_rig.frame_sprite.get_node("EquippedArmor").visible,
		case_id+" both body renderers remove unequipped armor")
	expect(Session.equip(armor),case_id+" reequips armor in level")
	await ticks(2)
	expect(hero.sprite.get_node("EquippedArmor").visible,case_id+" equipped armor returns immediately")
	expect(attachment_issues.is_empty(),case_id+" frame-by-frame pose, texture, transform and visibility synchronization")
	for issue in attachment_issues:
		print("ARMOR ATTACHMENT ISSUE ",case_id," ",issue)
	expect(observed_facings.has("1") and observed_facings.has("-1"),case_id+" both facings observed in live actions")
	expect(hidden_frames>0,case_id+" sunfall hides armor together with the body")
	cases.append({"case":case_id,"chapter":chapter,"armor":armor,"physics_frames":tracking_frames,
		"hidden_body_frames":hidden_frames,"observed_poses":observed_poses.keys(),"observed_facings":observed_facings.keys(),
		"attachment_issues":attachment_issues.keys(),"captured_frames":recorded_frames,"captures":captures.duplicate()})
	tracked_hero = null
	recording = false
