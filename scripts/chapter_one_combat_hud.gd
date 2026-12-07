extends Node2D
## Pixel lettering and hit timing adapted from the PixelFX UI previews.

const WINDOW := 1.5
const DAMAGE_LIFE := 1.05
const MAX_NUMBERS := 24
const GREEN := Color("72deb0")
const RED := Color("ff7180")
const GOLD := Color("ffcc57")
const INK := Color("210e19")
const WHITE := Color("fff4ed")
const GLYPHS := {
	"0":".###.|#...#|#..##|#.#.#|##..#|#...#|.###.",
	"1":".#.|##.|.#.|.#.|.#.|.#.|###",
	"2":".###.|#...#|....#|...#.|..#..|.#...|#####",
	"3":"#####|...#.|..#..|...#.|....#|#...#|.###.",
	"4":"...#.|..##.|.#.#.|#..#.|#####|...#.|...#.",
	"5":"#####|#....|####.|....#|....#|#...#|.###.",
	"6":"..##.|.#...|#....|####.|#...#|#...#|.###.",
	"7":"#####|....#|...#.|..#..|.#...|.#...|.#...",
	"8":".###.|#...#|#...#|.###.|#...#|#...#|.###.",
	"9":".###.|#...#|#...#|.####|....#|...#.|.##..",
	"-":"....|....|....|####|....|....|....",
	"x":".....|.....|#...#|.#.#.|..#..|.#.#.|#...#",
	"C":".###.|#...#|#....|#....|#....|#...#|.###.",
	"O":".###.|#...#|#...#|#...#|#...#|#...#|.###.",
	"M":"#...#|##.##|#.#.#|#...#|#...#|#...#|#...#",
	"B":"####.|#...#|#...#|####.|#...#|#...#|####.",
}

var arena: Node2D
var count := 0
var remaining := 0.0
var numbers: Array[Dictionary] = []
static var glyph_textures: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if glyph_textures.is_empty():
		for letter in GLYPHS:
			glyph_textures[letter] = pixel_texture(GLYPHS[letter].split("|"))

func pixel_texture(rows) -> ImageTexture:
	var width: int = rows[0].length()
	var image := Image.create_empty(width + 2, rows.size() + 2, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in width:
			if rows[y][x] == "#":
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						image.set_pixel(x + 1 + dx, y + 1 + dy, INK)
	for y in rows.size():
		for x in width:
			if rows[y][x] == "#":
				image.set_pixel(x + 1, y + 1, Color.WHITE.lerp(Color("a68f91"), float(y) / rows.size()))
	return ImageTexture.create_from_image(image)

func record_hit(world_point: Vector2, amount: int, cooldowns: Dictionary, direction: int) -> bool:
	if amount <= 0:
		return false
	count = count + 1 if remaining > 0.0 else 1
	remaining = WINDOW
	if numbers.size() == MAX_NUMBERS:
		numbers.pop_front()
	numbers.append({"point": world_point, "text": "-" + str(amount), "age": 0.0, "direction": direction})
	queue_redraw()
	if count < 6:
		return false
	var longest: String = ""
	var seconds := 0.0
	for skill in cooldowns:
		if float(cooldowns[skill]) > seconds:
			longest = skill
			seconds = cooldowns[skill]
	if longest.is_empty():
		return false
	var reduced := maxf(0.0, seconds - (0.5 if count > 15 else 0.25))
	cooldowns[longest] = reduced
	return reduced == 0.0

func _process(delta: float) -> void:
	if not is_instance_valid(arena):
		return
	var had_effects := remaining > 0.0 or not numbers.is_empty()
	remaining = maxf(0.0, remaining - delta)
	if remaining == 0.0:
		count = 0
	for index in range(numbers.size() - 1, -1, -1):
		numbers[index].age += delta
		if numbers[index].age >= DAMAGE_LIFE:
			numbers.remove_at(index)
	if had_effects:
		queue_redraw()


func word_width(value: String, scale_px: float) -> float:
	var width := 0.0
	for letter in value:
		width += (glyph_textures[letter].get_width() - 1) * scale_px
	return width

func draw_word(value: String, origin: Vector2, scale_px: Vector2, color: Color) -> void:
	for letter in value:
		var glyph: Texture2D = glyph_textures[letter]
		draw_texture_rect(glyph, Rect2(origin.round(), glyph.get_size() * scale_px), false, color)
		origin.x += (glyph.get_width() - 1) * scale_px.x

func _draw() -> void:
	if not is_instance_valid(arena):
		return
	var canvas := arena.get_global_transform_with_canvas() * arena.global_transform.affine_inverse()
	for number in numbers:
		var age: float = number.age
		var scale_px := 4.0 + 2.8 * exp(-age * 22.0) * cos(age * 30.0)
		var bounce := 94.0 * age - 415.0 * age * age if age < 0.23 else 8.0 * sin(clampf((age - 0.23) / 0.14, 0.0, 1.0) * PI)
		var at: Vector2 = canvas * number.point + Vector2(number.direction * minf(24.0, age * 58.0), -bounce)
		var fade := 1.0 - smoothstep(0.84, 1.01, age)
		draw_word(number.text, at - Vector2(word_width(number.text, scale_px) * 0.5, 26), Vector2.ONE * scale_px,
			Color(WHITE if age < 0.07 else RED, fade))
		if age < 0.16:
			draw_circle(at + Vector2(0, 11), 4.0 + age * 34.0, Color(RED, 1.0 - age / 0.16), false, 2.0)
	if count > 0:
		draw_combo()

func draw_combo() -> void:
	var color := GREEN if count < 6 else (RED if count <= 15 else GOLD)
	var age := WINDOW - remaining
	var number := "x" + str(count)
	var width := word_width(number, 6.0)
	var at := Vector2(1232.0 - width - word_width("COMBO", 3.0), 284)
	at.x -= 24.0 * (1.0 - smoothstep(0.0, 0.10, age))
	var tint := WHITE if age < 0.055 else color
	draw_word(number, at, Vector2.ONE * 6.0, tint)
	draw_word("COMBO", at + Vector2(width, 22), Vector2.ONE * 3.0, tint)
	var bar_width := width + word_width("COMBO", 3.0)
	draw_rect(Rect2(at + Vector2(2, 50), Vector2(bar_width, 5)), INK)
	draw_rect(Rect2(at + Vector2(2, 50), Vector2(bar_width * remaining / WINDOW, 3)), color)
