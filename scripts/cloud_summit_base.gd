extends Node2D

const Art = preload("res://scripts/cloud_art.gd")

# Presentation only: P24 retains the one-way floor. Hiding this bank restores the
# view down the mountain when the player deliberately drops through the summit.
var left_edge := 40.0
var right_edge := 1280.0
var summit_y := 0.0
var rim_height := 64.0
var depth := 800.0
var cloud_face: AtlasTexture

func _ready() -> void:
	z_index = -1
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Exclude the deck's golden walking rim. It should appear only on P24's top,
	# rather than reappear as a second horizontal ledge across the supporting bank.
	var deck: Array = Art.CUTS.deck
	var region: Rect2 = deck[1]
	cloud_face = AtlasTexture.new()
	cloud_face.atlas = Art.texture(deck[0])
	cloud_face.region = Rect2(region.position + Vector2(0, 27), region.size - Vector2(0, 27))
	cloud_face.filter_clip = true

func _draw() -> void:
	if cloud_face == null:
		return
	var span := right_edge - left_edge
	var top := summit_y + rim_height * 0.40
	var bottom := summit_y + depth
	# The bank broadens below the rim and continues beyond the viewport. Its
	# opaque core also covers the lower climbing decks while the summit view is on.
	var bank := PackedVector2Array([
		Vector2(left_edge + 14, top), Vector2(right_edge - 13, top),
		Vector2(right_edge + 49, top + 48), Vector2(right_edge + 94, top + 145),
		Vector2(right_edge + 174, bottom), Vector2(left_edge - 174, bottom),
		Vector2(left_edge - 91, top + 143), Vector2(left_edge - 48, top + 47),
	])
	var upper := Color("b5a1bb")
	var lower := Color("76677f")
	draw_polygon(bank, PackedColorArray([upper, upper, upper, upper.lerp(lower, 0.35), lower, lower, upper.lerp(lower, 0.35), upper]))

	# Keep the painterly swirls of the authored cloud rock. A broad face, rather
	# than stacked full platform sprites, avoids repeated gold lines and shelf seams.
	draw_texture_rect(cloud_face, Rect2(left_edge - 48, top - 1, span + 96, 298), false, Color("e0d2e6"))
	draw_texture_rect(Art.cut("cliff_left"), Rect2(left_edge - 112, top + 54, 226, depth - 35), false, Color(0.67, 0.62, 0.77, 0.55))
	draw_texture_rect(Art.cut("cliff_right"), Rect2(right_edge - 106, top + 47, 218, depth - 35), false, Color(0.73, 0.65, 0.76, 0.55))

	# Soft cloud trails sit against the rock face, tying it into the surrounding
	# mist without leaving a transparent sky gap directly underneath the floor.
	draw_texture_rect(Art.cut("mist"), Rect2(left_edge - 84, top + 107, span * 0.67, 94), false, Color(0.94, 0.88, 1.0, 0.25))
	draw_texture_rect(Art.cut("mist"), Rect2(left_edge + span * 0.40, top + 172, span * 0.68, 101), false, Color(0.97, 0.88, 0.95, 0.22))

	# Redraw the same rim over the supporting face so the join is hidden and the
	# authored gold top remains exactly on the real collision surface.
	draw_texture_rect(Art.cut("summit"), Rect2(left_edge, summit_y - 2, span, rim_height), false)
