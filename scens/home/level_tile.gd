extends TextureButton

const TILE = preload("res://sprites/home/tile.png")
const TILE_CURRENT = preload("res://sprites/home/tile_current.png")
const STAR = preload("res://sprites/home/star.png")
const STAR_EMPTY = preload("res://sprites/home/star_empty.png")

func show_level(level_num: int, stars: int, open: bool, current: bool):
	$Number.text = str(level_num)
	texture_normal = TILE_CURRENT if current else TILE
	disabled = not open
	modulate.a = 1.0 if open else 0.5
	for i in $Stars.get_child_count():
		$Stars.get_child(i).texture = STAR if i < stars else STAR_EMPTY
