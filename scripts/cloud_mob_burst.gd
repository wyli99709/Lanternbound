extends Node2D
## A single short-lived impact at the contact point, independent of the projectile.
const FX = preload("res://scripts/cloud_mob_fx.gd")
var owner_actor
var deflected := false
var age := 0.0

func _ready() -> void:
	z_index = 3

func _physics_process(delta: float) -> void:
	age += delta
	if age >= 0.29 or not is_instance_valid(owner_actor) or owner_actor.dead or owner_actor.arena.cutscene_active or owner_actor.arena.player.dead:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(owner_actor) or owner_actor.dead:
		return
	var t := age / 0.29
	var fade := 1.0 - smoothstep(0.14, 1.0, t)
	var spread := 1.0 - pow(1.0 - t, 3.0)
	if deflected:
		FX.stamp(self, "seal", Vector2.ZERO, Vector2.ONE * (28 + 36 * spread), 0.66 * fade, t)
		return
	var size := 54.0 + spread * 49.0
	var motif := "star"
	match owner_actor.kind:
		"beast":
			motif = "dust"
			FX.stamp(self, "cyclone", Vector2.ZERO, Vector2.ONE * size, fade, t * 3)
		"banner":
			FX.stamp(self, "seal", Vector2.ZERO, Vector2.ONE * size, fade, -t)
		"crow":
			motif = "feather"
			FX.stamp(self, "claws", Vector2.ZERO, Vector2.ONE * size, fade, t * 0.35, owner_actor.facing < 0)
	FX.stamp(self, "star", Vector2.ZERO, Vector2(97, 69) * (1.0 - t * 0.6), fade, 0.3)
	for i in 6:
		var angle := i * TAU / 6.0 + 0.26
		var at := Vector2.from_angle(angle) * (9 + spread * (36 + i % 3 * 9))
		var extent := Vector2(24, 14) if motif != "star" else Vector2(18, 18)
		FX.stamp(self, motif, at, extent, fade, angle + t)
