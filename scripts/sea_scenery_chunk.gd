extends Node2D
## Static canvas commands and one merged rock mesh, built once per section.
const Art = preload("res://scripts/sea_art.gd")
var surfaces: Array = []
var decorations: Array = []
var vertices = PackedVector3Array()
var colors = PackedColorArray()
var indices = PackedInt32Array()
var seams = PackedVector2Array()
var redraw_count = 0
var cull_left = INF
var cull_right = -INF

func quad(points: PackedVector2Array, color: Color) -> void:
	var base = vertices.size()
	for point in points:
		vertices.append(Vector3(point.x,point.y,0))
		colors.append(color)
	indices.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))

func _ready() -> void:
	for tile in surfaces:
		var r: Rect2 = tile.rect
		if r.size.y<=70: continue
		var base_color = Color("173e51") if tile.style=="reef" else Color("253d49")
		quad(PackedVector2Array([r.position+Vector2(0,14),Vector2(r.end.x,r.position.y+14),r.end,Vector2(r.position.x,r.end.y)]),base_color)
		for row in range(1,ceili(r.size.y/78)):
			for col in ceili(r.size.x/160):
				var px = r.position.x+col*160
				var py = r.position.y+row*78
				var width = minf(158,r.end.x-px)
				var depth = minf(75,r.end.y-py)
				if depth<=0: continue
				quad(PackedVector2Array([Vector2(px+12,py),Vector2(px+width,py+8),Vector2(px+width-12,py+depth),Vector2(px,py+depth-7)]),base_color.lightened(0.08).darkened(minf(0.5,row*0.06)))
				seams.append_array(PackedVector2Array([Vector2(px+7,py),Vector2(px+width,py+4)]))
	if not vertices.is_empty():
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var rocks = MeshInstance2D.new()
		rocks.mesh = mesh
		rocks.show_behind_parent = true
		add_child(rocks)
	vertices.clear()
	colors.clear()
	indices.clear()

func _draw() -> void:
	redraw_count+=1
	if not seams.is_empty(): draw_multiline(seams,Color(0.5,0.8,0.8,0.1),1,true)
	for tile in surfaces:
		var r: Rect2 = tile.rect
		var texture = Art.texture(tile.style)
		if r.size.y>70:
			# A single painted cliff band fades into the shaded foundation.
			# Avoid stacking ornamental platform faces down the entire wall.
			var face_top = texture.get_height()*0.34
			var face_height = texture.get_height()*0.6
			var face_depth = minf(230,r.size.y-70)
			for col in range(0,int(r.size.x),330):
				var width = minf(330,r.size.x-col)
				draw_texture_rect_region(texture,Rect2(r.position+Vector2(col,70),Vector2(width,face_depth)),Rect2(20,face_top,(texture.get_width()-40)*width/330,face_height),Color(0.4,0.59,0.65,0.8))
			var fade_start = r.position.y+minf(140,r.size.y*0.65)
			var fade_end = minf(r.end.y,r.position.y+300)
			var shade = Color("173e51") if tile.style=="reef" else Color("253d49")
			draw_polygon(PackedVector2Array([Vector2(r.position.x,fade_start),Vector2(r.end.x,fade_start),Vector2(r.end.x,fade_end),Vector2(r.position.x,fade_end)]),PackedColorArray([Color(shade,0),Color(shade,0),shade,shade]))
			# Larger surface pieces establish scale; crop the final piece instead of squeezing it.
			var tile_width = 330.0 if tile.style=="stone" else 390.0
			var depth = tile_width*texture.get_height()/texture.get_width()
			for j in range(0,int(r.size.x),int(tile_width)):
				var width = minf(tile_width,r.size.x-j)
				draw_texture_rect_region(texture,Rect2(r.position+Vector2(j,0),Vector2(width,depth)),Rect2(0,0,texture.get_width()*width/tile_width,texture.get_height()))
		else:
			var depth = minf(96,r.size.x*texture.get_height()/texture.get_width())
			draw_texture_rect(texture,Rect2(r.position,Vector2(r.size.x,depth)),false)
	for decor in decorations:
		draw_texture_rect(Art.texture(decor.style),Rect2(decor.pos-Vector2(decor.size.x/2,decor.size.y),decor.size),false,Color(0.65,0.85,0.9,0.8))
