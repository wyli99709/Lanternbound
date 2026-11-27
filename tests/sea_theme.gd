extends "res://tests/journey_progress.gd"
## Legacy sea-theme entry shares current three-chapter reward flow coverage.

func run() -> void:
	check(DB.items.mist_staff.name=="镇潮玄杖" and "海潮" in DB.items.mist_staff.description,"sea weapon name and review")
	check(DB.items.mist_peace_knot.name=="沧海平安结" and "断崖" in DB.items.mist_peace_knot.description,"sea charm name and review")
	check(DB.items.mist_staff.attack==7 and DB.items.mist_staff.price==46 and DB.items.mist_peace_knot.max_hp==30 and DB.items.mist_peace_knot.price==40,"existing sea equipment prices and stats preserved")
	await super.run()
