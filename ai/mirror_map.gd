extends "res://ai/village_map.gd"

# Local X, length and Z. Mirror the barricades across both streets.
const POSTS := [
	Vector3(6, 1.8, 2.5), Vector3(6, 3, 6.5), Vector3(3, 1.8, 5.5),
	Vector3(16, 3, 10), Vector3(23, 3, 3.8),
]


func _init() -> void:
	span = Vector2(64, 34)
	midpoint = Vector3.ZERO


func spawn(side: int, slot: int, count := 5) -> Vector3:
	return Vector3((28 + slot % 2) * (-1 if side == 0 else 1), 0, (slot - (count - 1) * 0.5) * 1.25)


func _layout() -> void:
	var parapets := Barricades.new()
	parapets.rotation.y = PI / 2
	region.add_child(parapets)
	for s in [-1, 1]:
		_barn(Vector3(12 * s, 0, 0), 0, Color("e1cca3"))
		_barn(Vector3(8 * s, 0, 12 * s), s * 0.08, Color("d4a379"))
		_barn(Vector3(21 * s, 0, -8), s * -0.10, Color("d3c99d"))
		_barn(Vector3(21 * s, 0, 8), s * 0.12, Color("dfc08d"))
		# Offset gates and yard walls interrupt both straight and diagonal spawn sightlines.
		for t in [-1, 1]:
			_gate_wall(12 * s, t * 1.9, t * (7 - 1))
			_gate_wall(12 * s, t * (7 + (1 if t == -1 else 2.5)), t * 13)
			_gate_wall(8 * s, t * 3.8, t * 10.5)
			for post in POSTS:
				parapets._parapet(Vector3(-post.z * t, 0, post.x * s), post.y, t > 0)
				for offset in [-1, 1]:
					covers.append(Vector3((post.x + offset) * s, 0, post.z * t))
		for z in [-1.2, 1.2]:
			covers.append(Vector3(16 * s, 0, z))
			covers.append(Vector3(8 * s, 0, z))
		_fence(Vector3(span.x * s / 2, 0, span.y / 2), span.y, PI / 2, true)
		_fence(Vector3(-span.x / 2, 0, span.y * s / 2), span.x, 0, true)
		for point in [Vector3(24 * s, 0, 12), Vector3(18 * s, 0, -12), Vector3(1.65 * s, 0, -10), Vector3(2 * s, 0, 12)]:
			_tree(point, _r(3.4, 4.7))
			_solid(point + Vector3.UP * 1.2, Vector3(0.26, 2.4, 0.26))
	_flag(Vector3(0, 0, -17), 3.2)


func _outskirts() -> void:
	for s in [-1, 1]:
		for t in [-1, 1]:
			for patch in [Vector2(4, 9), Vector2(10, 4.8), Vector2(13.6, 11), Vector2(20, 4.5), Vector2(25.5, 10), Vector2(29, 14)]:
				for i in 15:
					var p := Vector3(s * patch.x + _r(-1.1, 1.1), _r(0.22, 0.58), t * patch.y + _r(-0.6, 0.6))
					_crown(p, _r(0.4, 0.7), _r(0.3, 0.55), p.y, LEAVES[i % 4])
		for x in [-25, -10, 12, 26]:
			_crown(Vector3(x, 0, 25 * s), _r(7, 10), _r(1.5, 3), 0.1, Color("788d49"))
	for i in 400:
		var p := Vector3(_r(-42, 42), 0, _r(-30, 30))
		if absf(p.z) > 19 or (absf(p.x) > 33 and absf(p.z) > 3.5):
			_tree(p, _r(2.6, 5.8))


func _soil(x: float, z: float) -> Color:
	var lane := (3 * smoothstep(1, 7, absf(x)) + 4 * smoothstep(8, 12, absf(x))) * (1.0 - smoothstep(13, 21, absf(x)))
	var road := absf(absf(z + 0.3 * sin(x * 0.75)) - lane)
	var dist := minf(road, absf(x) + maxf(0, absf(z) - 6))
	var turf := Color("718545").lerp(Color("abb369"), 0.5 + 0.28 * cos(x - 0.4 * z) + _r(-0.2, 0.2))
	var mud := Color("af885b").lerp(Color("d4b789"), _r(0.25, 0.95))
	return mud.lerp(turf, smoothstep(0.85, 2.75, dist + _r(-0.4, 0.4)))


func _farms() -> void:
	for i in 36:
		var rot := Basis(Vector3.UP, TAU * i / 36)
		var p := rot.z * RADIUS
		_box(p + Vector3.UP * 0.012, Vector3(0.64, 0.006, 0.18), Color("604a32"), rot)
		_box(p + Vector3.UP * 0.023, Vector3(0.57, 0.006, 0.12), Color("ffe9a6"), rot)
	for side in [-1, 1]:
		var col := Color("b8ee82") if side < 0 else Color("ff7244")
		for i in 9:
			_box(Vector3(side * 26, 0.01, (i - 4) * 0.81), Vector3(0.11, 0.01, 0.54), col)
		for z in [-1, 1]:
			_box(Vector3(side * 25.2, 0.01, z * 0.36), Vector3(0.18, 0.01, 0.95), col, Basis(Vector3.UP, z * side * 0.65))
