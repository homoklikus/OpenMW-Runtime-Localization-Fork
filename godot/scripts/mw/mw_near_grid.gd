extends RefCounted
## Siatka punktów (XY Morrowinda) do pytań „kto jest nie dalej niż size”: zamiast sprawdzać każdego aktora z każdym
## (225 aktorów w Narsis = 50 tys. par na klatkę). around() zwraca indeksy z 9 pól wokół punktu, rosnąco – czyli w tej
## samej kolejności co przegląd całej listy (od niej zależą losowania i wybór celu); dokładną odległość sprawdza wołający.

var _size := 1.0
var _cells := {}

func _init(points: PackedVector2Array, size: float) -> void:
	_size = maxf(size, 1.0)
	for i in points.size():
		var k := _key(points[i])
		if not _cells.has(k):
			_cells[k] = PackedInt32Array()
		_cells[k].append(i)

func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / _size), floori(p.y / _size))

func around(p: Vector2) -> PackedInt32Array:
	var out := PackedInt32Array()
	var c := _key(p)
	for y in range(c.y - 1, c.y + 2):
		for x in range(c.x - 1, c.x + 2):
			var a = _cells.get(Vector2i(x, y))
			if a != null:
				out.append_array(a)
	out.sort()
	return out
