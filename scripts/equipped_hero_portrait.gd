extends Sprite2D
## Inventory and camp use the same complete outfit and weapon as the live hero.

func _ready() -> void:
	centered = false
	if texture == null:
		var group: String = DB.character_def(Session.character_id()).get("art_group", "hero")
		texture = DB.pose(group, "idle")
	if not Session.supports_equipment():
		return
	var armor = preload("res://scripts/armor_visual.gd").new()
	add_child(armor)
	armor.setup(self)
	var weapon = preload("res://scripts/held_weapon.gd").new()
	add_child(weapon)
	weapon.setup(self)
