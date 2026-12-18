extends RefCounted
## Profil wczytywania komórek (--load-prof=1, długa sesja): czas części przygotowania komórki na wątku głównym
## (odczyt i przetworzenie modeli, instancjonowanie, teren, flora, nawigacja, wejście do drzewa, skrypty) oraz
## klatki po wczytaniu (czas klatki, czas GPU i procesora renderowania, kompilacje potoków shaderów).
## Wiersze MWGODOT_CELLPROF w logu. Wyłączony – bez kosztu poza jednym sprawdzeniem flagi.

static var on := false
static var acc := {}               # etykieta → [µs, liczba]

static func add(label: String, us: int) -> void:
	if not on:
		return
	var a: Array = acc.get(label, [0, 0])
	acc[label] = [a[0] + us, a[1] + 1]

static func take() -> Dictionary:
	var out := {}
	for k in acc:
		out[k] = [snappedf(acc[k][0] / 1000.0, 0.01), acc[k][1]]
	acc.clear()
	return out

static func pipelines() -> int:
	var n := 0
	for i in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += RenderingServer.get_rendering_info(i)
	return n
