extends RefCounted
## Praca z RenderingDevice przy rysowaniu w osobnym wątku (--render-thread separate). RenderingDevice wolno używać tylko
## z wątku rysowania, a efekt kompozytora działa w nim równolegle z grą, więc:
##  * dane klatki idą kolejką poleceń serwera renderowania (Mailbox.post) – trafiają do efektu razem z klatką, dla której
##    je policzono, i żaden słownik nie jest zmieniany z dwóch wątków;
##  * tworzenie i zwalnianie zasobów – run_sync / free_rids.
## Przy jednym wątku te same wywołania wykonują się od razu.

## Skrzynka danych efektu: pisze ją tylko wątek rysowania (_put), czyta _render_callback.
class Mailbox:
	extends RefCounted
	var data: Array = []

	func post(values: Array) -> void:
		RenderingServer.call_on_render_thread(Mailbox._put.bind(self, values))      # bind trzyma skrzynkę przy życiu

	static func _put(box: Mailbox, values: Array) -> void:
		box.data = values

## Wykonanie w wątku rysowania i czekanie na koniec.
static func run_sync(c: Callable) -> void:
	RenderingServer.call_on_render_thread(c)
	RenderingServer.force_sync()

static func free_rids(rd: RenderingDevice, rids: Array) -> void:
	if rd != null:
		RenderingServer.call_on_render_thread(_free.bind(rd, rids))

static func _free(rd: RenderingDevice, rids: Array) -> void:
	for r in rids:
		if (r as RID).is_valid():
			rd.free_rid(r)
