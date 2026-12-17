extends RefCounted
## Resources loaded by code, in addition to the dependencies tracked by each scene.

const Dialogue = preload("res://scripts/boss_dialogue_art.gd")
const Cloud = preload("res://scripts/cloud_art.gd")
const StagIdle = preload("res://scripts/cloud_stag_idle.gd")
const LevelArt := {
	"level_01": [
		"assets/environment/ground_strip.png", "assets/environment/lantern_shrine.png",
		"assets/environment/mountain_floating_bamboo.png",
		"assets/environment/mountain_shallow_water.png", "assets/environment/mountain_ford_stone.png",
	],
	"level_02": ["assets/sea/background.png", "assets/sea/terrain.png"],
	"level_03": [
		"assets/cloud/background_cliffs.png", "assets/cloud/background_summit.png",
		"assets/cloud/platforms.png", "assets/cloud/props.png", "assets/cloud/effects.png",
		"assets/cloud/mobs/effects.png",
		"art/ending_v2/lamp_03_cloud.png", "assets/characters/hero/jump.png",
	],
}
const SEA_FRAME_ROOT := "assets/sea/dragon/"
const UI_ASSETS := ["art/ui/boss_health_ornaments.png", Dialogue.BRUSH_PATH]

static func entry_paths(level_id: String) -> Array[String]:
	var entry := DB.level_entry(level_id)
	var paths: Array[String] = [entry.scene_path]
	paths.append_array(player_entry_paths())
	paths.append_array(UI_ASSETS)
	paths.append_array(LevelArt[level_id])
	match level_id:
		"level_01":
			paths.append(DB.level_config(level_id).background)
			paths.append(DB.enemies.wood_puppet.scene_path)
			paths.append("assets/characters/melee/walk_cycle.png")
			add_actor(paths, "melee")
		"level_02":
			add_sea_mobs(paths, ["crab", "shrimp"])
			var effects := DB.read_json("sea_effect_frames")
			for id in ["seal", "gate", "anchor", "claw", "spear"]:
				paths.append(effects[id].path)
		"level_03":
			for kind in ["beast", "banner", "crow"]:
				paths.append(Cloud.ROOT + Cloud.SHEETS[kind])
				paths.append(Cloud.ROOT + "mobs/" + kind + ".png")
	return paths

static func player_entry_paths() -> Array[String]:
	var character_id := Session.character_id()
	var actor := DB.character_def(character_id)
	var group: String = actor.art_group
	var paths: Array[String] = [actor.player_script]
	if not Session.supports_equipment():
		for pose in DB.art.actors[group].frames:
			if pose.begins_with("idle_") or pose.begins_with("run_") or pose.begins_with("jump_"):
				add_pose(paths, group, pose)
		return paths
	if character_id == "xuanyan":
		for clip in ["idle", "jump_first", "jump_second"]:
			for pose in DB.xuanyan_animation.clips[clip].frames:
				add_pose(paths, group, pose)
		for skill in actor.skills:
			paths.append(DB.skill_def(character_id, skill).icon)
		paths.append(DB.awakening_def(character_id).icon)
	else:
		add_actor(paths, group)
		for sheet in DB.read_json("player_combat_frames"):
			paths.append("assets/characters/hero/combat/%s.png" % sheet)
		paths.append_array(["assets/ui/staff.png", "assets/ui/dash.png",
			"assets/ui/lantern_wheel.png", "assets/sea/tidal_spin.png"])
	for slot in ["weapon", "armor"]:
		var id: String = Session.profile.equipped[slot]
		if id != "travel_clothes":
			paths.append(DB.items[id].icon)
	return paths

static func combat_paths(level_id: String) -> Array[String]:
	var paths: Array[String] = [Dialogue.THEMES[level_id].paper, Dialogue.PORTRAIT_SHEET,
		Dialogue.BRUSH_PATH, "art/relight/stroke.png", "art/relight/breath.png", "art/relight/defeat.png",
		"art/relight/lotus.png", "art/relight/sigil.png", Session.SUPPLIES.feather.icon]
	if Session.character_id() == "xuanyan":
		for clip in ["start_run", "run", "stop_run", "attack_1", "attack_2", "attack_3", "attack_air"]:
			for pose in DB.xuanyan_animation.clips.get(clip, {}).get("frames", []):
				add_pose(paths, "xuanyan", pose)
	match level_id:
		"level_01":
			paths.append(DB.enemies.lantern_moth.scene_path)
			paths.append(DB.enemies.bamboo_guardian.scene_path)
			add_actor(paths, "moth")
			add_actor(paths, "boss")
			var art := DB.read_json("bamboo_guardian_vfx")
			for section in ["dust", "fragments", "sweep"]:
				paths.append(art[section].texture)
			paths.append_array([
				"assets/vfx/boss/boss_sigil_ground.png", "assets/vfx/boss/boss_wisp_sheet.png",
				"assets/vfx/boss/boss_wisp_pop_sheet.png", "assets/vfx/boss/bamboo_spike_wave_sheet.png",
				"assets/vfx/boss/bamboo_mortar_telegraph.png", "assets/vfx/boss/bamboo_mortar_proj.png",
				"assets/vfx/boss/bamboo_mortar_burst_sheet.png",
			])
		"level_02":
			add_sea_mobs(paths, ["caster"])
			for entry in DB.read_json("sea_effect_frames").values():
				paths.append(entry.path)
			paths.append("assets/sea/dragon.png")
			for sheet in ["idle", "breath", "tide", "dive"]:
				paths.append(SEA_FRAME_ROOT + sheet + "_v1.png")
			for sheet in ["pearl", "jet", "wave", "column", "pool", "splash", "burst"]:
				paths.append(SEA_FRAME_ROOT + "vfx_v2/" + sheet + ".png")
		"level_03":
			paths.append_array(cloud_boss_paths())
	return paths

static func cloud_boss_paths() -> Array[String]:
	var paths: Array[String] = [
		"art/boss_dialogue/portrait_stag.png", "assets/cloud/stag.png",
		"assets/cloud/stag_charge/preparation.png", "assets/cloud/stag_charge/gallop.png",
		"assets/cloud/stag_stomp/motion.png",
	]
	for move in ["charge", "stomp", "thunder", "blade", "mend"]:
		var cfg := DB.read_json("cloud_stag_" + move)
		for section in cfg.values():
			for value in section.values():
				if value is String and value.ends_with(".png"):
					paths.append(value)
	for frame in StagIdle.FRAME_COUNT:
		paths.append(StagIdle.frame_path(frame))
	return paths

static func add_actor(paths: Array[String], group: String) -> void:
	for frame in DB.art.actors[group].frames.values():
		paths.append(frame.path)

static func add_pose(paths: Array[String], group_id: String, pose: String) -> void:
	paths.append(DB.art.actors[group_id].frames[pose].path)

static func add_sea_mobs(paths: Array[String], kinds: Array) -> void:
	var manifest := DB.read_json("sea_mob_frames")
	for kind in kinds:
		for clip in manifest[kind].values():
			paths.append(clip.path)
