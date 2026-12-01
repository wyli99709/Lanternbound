extends Node2D
## 跑动：按实际位移播放 6 张完整关键帧（run_1..run_6），
## 一个循环覆盖左右各一步，不再切分肢体或做网格蒙皮。

signal footstep(side: int)

const FRAME_COUNT := 6
## 19 世界像素一帧：260 的移动速度下约 13.7 帧/秒、2.3 个完整步态循环/秒。
const STEP_DISTANCE := 19.0

var frame_sprite: Sprite2D
var run_frames: Array[Texture2D] = []
var total_distance := 0.0
var frame_step := 0
var held_weapon: Node2D
var art_group := "hero"
var with_equipment := true
var footstep_frames: Array[int] = [1, 4]

func configure(group: String, equipment: bool, footsteps: Array[int]) -> void:
	art_group = group
	with_equipment = equipment
	footstep_frames = footsteps

func _ready() -> void:
	for i in range(1, FRAME_COUNT + 1):
		run_frames.append(DB.pose(art_group, "run_%d" % i))
	frame_sprite = Sprite2D.new()
	frame_sprite.centered = false
	var anchor: Array = DB.art.actors[art_group].anchor_px
	frame_sprite.position = -Vector2(anchor[0], anchor[1])
	frame_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(frame_sprite)
	if with_equipment:
		var armor = preload("res://scripts/armor_visual.gd").new()
		frame_sprite.add_child(armor)
		armor.setup(frame_sprite)
		held_weapon = preload("res://scripts/held_weapon.gd").new()
		frame_sprite.add_child(held_weapon)
		held_weapon.setup(frame_sprite)
	reset()

func reset() -> void:
	total_distance = 0.0
	frame_step = 0
	if frame_sprite != null and not run_frames.is_empty():
		frame_sprite.texture = run_frames[0]

func advance(distance: float, speed_ratio: float) -> void:
	if distance <= 0.0 or speed_ratio <= 0.0 or run_frames.is_empty():
		return
	var previous_step := frame_step
	total_distance += distance
	frame_step = int(floor(total_distance / STEP_DISTANCE))
	for step in range(previous_step + 1, frame_step + 1):
		var frame_index := step % run_frames.size()
		frame_sprite.texture = run_frames[frame_index]
		var side := footstep_frames.find(frame_index)
		if side != -1:
			footstep.emit(side)
