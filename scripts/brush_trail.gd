extends RefCounted

enum Ink { GOLD = 0, TIDE = 1, FILIGREE = 3, FURNACE = 4, PRESSURE = 5, SCARLET = 6, SOLAR = 7, CINDER = 8 }

const RIBBONS = preload("res://assets/vfx/hero_ribbons.png")
const DASH_PLUMES = preload("res://assets/vfx/dash_plumes.png")
const SUNFALL_STROKES = preload("res://assets/vfx/sunfall_strokes.png")
const FLASH_SHEET = preload("res://assets/vfx/hero_flashes.png")
static var flashes: Array[AtlasTexture] = []

# Stretch the painting along the live stroke. The interior flows as the outline bends.
static func paint(item: CanvasItem, path: PackedVector2Array, width: float, ink: int,
		time: float, opacity: float, tint := Color.WHITE, span := Vector2(0.0,1.0),
		pattern: AtlasTexture = null) -> void:
	if path.size() < 2 or width < 0.5 or opacity < 0.016:
		return
	var sunfall_ink := ink >= Ink.SCARLET
	var dash_ink := ink == Ink.FURNACE or ink == Ink.PRESSURE
	var sheet: Texture2D = DASH_PLUMES if dash_ink else RIBBONS
	var row := float(ink - Ink.FURNACE) if dash_ink else (2.0 if ink == Ink.FILIGREE else float(ink))
	var row_height := 0.5 if dash_ink else 1.0 / 3.0
	if sunfall_ink:
		sheet = SUNFALL_STROKES
		row = float(ink - Ink.SCARLET)
	var uv := Rect2(0.0, row * row_height, 1.0, row_height)
	if pattern != null:
		sheet = pattern.atlas
		var atlas_size := sheet.get_size()
		uv = Rect2(pattern.region.position / atlas_size, pattern.region.size / atlas_size)
	var top := uv.position.y + uv.size.y * 0.025
	var bottom := uv.position.y + uv.size.y * 0.975
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in path.size():
		var u := lerpf(span.x,span.y,float(i) / float(path.size() - 1))
		var tangent := (path[mini(i + 1,path.size() - 1)] - path[maxi(i - 1,0)]).normalized()
		var flow := sin(u * 13.0 - time * 25.0 + float(ink))
		var bulk := lerpf(0.65,1.0,sin(PI * u)) * (1.0 + flow * (0.20 if dash_ink else 0.14))
		var normal := tangent.orthogonal()
		if (dash_ink or ink == Ink.CINDER or pattern != null) and tangent.x < 0.0:
			normal = -normal
		var offset := normal * width * bulk
		var bend := offset * (sin(u * 8.5 - time * 16.0) * 0.12)
		var center := path[i] + bend
		vertices.append_array([center - offset,center,center + offset])
		var alpha := opacity * lerpf(0.32,1.0,smoothstep(0.0,0.74,u))
		colors.append_array([Color(tint,alpha * 0.85),Color(tint,alpha),Color(tint,alpha * 0.85)])
		var moving_u := clampf(u + 0.075 * flow * sin(PI * u),0.0,1.0)
		var art_x := uv.position.x + uv.size.x * lerpf(0.018,0.982,moving_u)
		uvs.append_array([Vector2(art_x,top),Vector2(art_x,(top + bottom) * 0.5),Vector2(art_x,bottom)])
		if i == 0:
			continue
		for band in 2:
			var a := (i - 1) * 3 + band
			var b := i * 3 + band
			indices.append_array([a,b,a + 1,a + 1,b,b + 1])
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(),indices,vertices,colors,uvs,
		PackedInt32Array(),PackedFloat32Array(),sheet.get_rid())

static func flash_frame(progress: float) -> AtlasTexture:
	if flashes.is_empty():
		var size := FLASH_SHEET.get_size()
		for i in 8:
			var cell := Vector2(i % 4,int(i / 4.0))
			var start := (cell * size / Vector2(4,2)).floor()
			var finish := ((cell + Vector2.ONE) * size / Vector2(4,2)).floor()
			var texture := AtlasTexture.new()
			texture.atlas = FLASH_SHEET
			texture.region = Rect2(start,finish - start)
			texture.filter_clip = true
			flashes.append(texture)
	return flashes[clampi(int(progress * flashes.size()),0,flashes.size() - 1)]

# Draw a tapered stroke with a luminous ridge and transparent edges.
static func stroke(item: CanvasItem, path: PackedVector2Array, width: float,
		color: Color, core: Color, opacity: float) -> void:
	if path.size() < 2 or opacity < 0.012:
		return
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var edge := Color(color,0.0)
	for i in path.size():
		var u := float(i) / float(path.size() - 1)
		var tangent := (path[mini(i + 1,path.size() - 1)] - path[maxi(i - 1,0)]).normalized()
		var taper := 0.035 + 0.965 * pow(maxf(0.0,sin(PI * u)),0.68)
		var grain := 0.89 + sin(u * 31.0) * 0.077 + sin(u * 67.0) * 0.034
		var offset := tangent.orthogonal() * (width * taper * grain)
		var alpha := opacity * smoothstep(0.0,0.40,u)
		var pigment := Color(color,alpha * lerpf(0.54,0.9,u))
		vertices.append_array([path[i] - offset,path[i] - offset * 0.54,
			path[i] + offset * 0.21,path[i] + offset * 0.61,path[i] + offset])
		colors.append_array([edge,pigment,Color(core,alpha),pigment,edge])
		if i == 0:
			continue
		for band in 4:
			var a := (i - 1) * 5 + band
			var b := i * 5 + band
			indices.append_array([a,b,a + 1,a + 1,b,b + 1])
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(),indices,vertices,colors)

static func glint(item: CanvasItem, center: Vector2, size: float, rotation: float,
		color: Color, opacity: float) -> void:
	if size < 0.15 or opacity <= 0.01:
		return
	var axis := Vector2.from_angle(rotation) * size
	var cross := axis.orthogonal() * 0.47
	var points := PackedVector2Array([center - axis,center - cross * 0.17 - axis * 0.16,
		center - cross,center - cross * 0.17 + axis * 0.16,
		center + axis,center + cross * 0.17 + axis * 0.16,
		center + cross,center + cross * 0.17 - axis * 0.16])
	item.draw_colored_polygon(points,Color(color,opacity))

static func halo(item: CanvasItem, center: Vector2, radius: Vector2, phase: float,
		extent: float, color: Color, opacity: float) -> void:
	if opacity < 0.018:
		return
	for strand in 2:
		var path := PackedVector2Array()
		for i in 24:
			var u := float(i) / 23.0
			var angle := phase + strand * PI + u * extent
			path.append(center + Vector2.from_angle(angle) * radius)
		stroke(item,path,2.7,color,Color("fff3cd"),opacity)
		glint(item,path[-1],4.0,phase + extent,color,opacity * 0.91)
