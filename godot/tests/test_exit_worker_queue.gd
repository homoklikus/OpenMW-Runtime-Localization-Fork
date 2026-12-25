extends SceneTree
## Zamykanie gry z zadaniami tła czekającymi w kolejce (main.drain_worker_queue): bez opróżnienia kolejki Godot 4.8
## zawiesza się w WorkerThreadPool::exit_languages_threads. Zaliczenie = proces kończy się sam (limit czasu w run_tests.sh).
func _initialize() -> void:
	var done := [0]
	var m := Mutex.new()
	var n := OS.get_processor_count() * 8
	for i in n:
		WorkerThreadPool.add_task(func():
			OS.delay_msec(15)
			m.lock()
			done[0] += 1
			m.unlock(), false, "test exit queue")
	load("res://scripts/main.gd").drain_worker_queue()
	var threads := maxi(2, OS.get_processor_count())
	m.lock()
	var ok: bool = done[0] >= n - threads       # ruszyły wszystkie; ostatnie mogą jeszcze trwać
	m.unlock()
	print("RESULT ", JSON.stringify({"test": "exit_worker_queue", "tasks": n, "ok": ok}))
	quit(0 if ok else 1)
