extends Sprite2D
## Inventory and camp use the same complete outfit and weapon as the live hero.

func _ready() -> void:
	centered = false
	if texture == null:
		texture = DB.pose("hero","idle")
	var armor = preload("res://scripts/armor_visual.gd").new()
	add_child(armor)
	armor.setup(self)
	var weapon = preload("res://scripts/held_weapon.gd").new()
	add_child(weapon)
	weapon.setup(self)
