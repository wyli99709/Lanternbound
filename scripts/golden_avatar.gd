extends Node2D

const Art = preload("res://scripts/golden_art.gd")
const Brush = preload("res://scripts/brush_trail.gd")
const GOLD := Color("f2b65d")
const IVORY := Color("fff3c9")
const JADE := Color("69b9a2")

var pose_frame: Art.Pose = Art.Pose.GATHER
var face := 1
var opacity := 0.0
var time := 0.0
var effort := 0.0
var motion := Vector3.ZERO


func display(frame: Art.Pose, direction: int, alpha: float, seconds: float, strength: float,
		drive := Vector3.ZERO) -> void:
	pose_frame = frame
	face = direction
	opacity = alpha
	time = seconds
	effort = strength
	motion = drive
	queue_redraw()


func _draw() -> void:
	if opacity <= 0.014:
		return
	draw_halo()
	draw_lamp_threads()
	var texture := Art.pose(pose_frame)
	draw_set_transform_matrix(Art.body_transform(face, time, opacity, effort, motion))
	var pigment := Color("ffeed1").lerp(Color("fff8e4"), effort)
	draw_texture_rect(texture, Rect2(-Vector2(Art.HIP_ANCHORS[pose_frame]), texture.get_size()),
		false, Color(pigment, opacity * 0.98))
	draw_set_transform(Vector2.ZERO)
	draw_gold_foil()


func draw_halo() -> void:
	var halo := Art.detail(Art.Detail.HALO)
	var center := Vector2(-17.0 * face, -207.0 + sin(time * 5.0) * 3.0)
	var flare := 1.0 + 0.12 * effort
	Art.stamp(self, halo, center, Vector2(267.0, 274.0) * flare, time * 0.62, opacity * 0.55)
	Brush.halo(self, center, Vector2(140.0, 148.0) * flare, -time * 1.76, 1.43,
		JADE, opacity * (0.47 + 0.20 * effort))
	Art.stamp(self, halo, Vector2(0.0, -10.0), Vector2(185.0, 38.0) * flare,
		0.035 * sin(time * 5.3), opacity * 0.51, face < 0)
	Brush.halo(self, Vector2(0.0, -8.0), Vector2(97.0, 16.0) * flare,
		time * 3.6, 2.1, GOLD, opacity * 0.53)


func draw_lamp_threads() -> void:
	for strand in 5:
		var seam := float(strand) / 4.0
		var line := PackedVector2Array()
		for i in 23:
			var u := float(i) / 22.0
			var turn := time * (4.9 + seam * 1.7) + seam * TAU - 4.8 * u
			var side := sin(turn) * (18.0 + 93.0 * sin(PI * u))
			var y := -22.0 - (155.0 + 110.0 * seam) * u
			line.append(Vector2(side + seam * 27.0 * face, y))
		Brush.stroke(self, line, 4.2 + 4.6 * seam, JADE if strand % 2 == 0 else GOLD,
			IVORY, opacity * (0.37 + effort * 0.19))


func draw_gold_foil() -> void:
	for i in 15:
		var phase := fposmod(time * (0.54 + 0.04 * (i % 4)) + float(i) * 0.173, 1.0)
		var angle := i * 2.39996 + time * 1.7 + phase * 3.0
		var at := Vector2(cos(angle) * (37.0 + phase * 115.0), -36.0 - 252.0 * phase)
		var life := sin(PI * phase) * opacity
		Brush.glint(self, at, (3.0 + float(i % 5) * 1.4) * life,
			angle, IVORY if i % 3 == 0 else GOLD, life * 0.83)
	var lamp := Vector2(-42.0 * face, -50.0)
	Brush.glint(self, lamp, 21.0 + 12.0 * effort, time * 4.4, IVORY, opacity * 0.89)
