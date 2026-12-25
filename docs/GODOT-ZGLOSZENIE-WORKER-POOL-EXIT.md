# Szkic zgłoszenia: WorkerThreadPool zawiesza proces przy zamykaniu (Godot 4.8, także master z 2026-12-25)

Nie wysłane – decyzja użytkownika.

**Title:** Deadlock in `WorkerThreadPool::exit_languages_threads()` when low-priority tasks are still queued at exit

**Version:** 4.8-stable (6b1d9928d); the code is unchanged on master.

**Reproduction** (`godot --headless --path . -s t.gd`, hangs 5 out of 5 on a 2-core Linux machine):

```gdscript
extends SceneTree
func _initialize() -> void:
	for i in 40:
		WorkerThreadPool.add_task(func(): OS.delay_msec(20), false, "x")
	quit()
```

**Cause:** in `_handle_runlevel()` for `RUNLEVEL_PRE_EXIT_LANGUAGES` a thread counts itself as idle only if both queues are
empty at that moment. A thread woken by `_switch_runlevel()` while `low_priority_task_queue` is not empty (the low-priority
limit is reached, so it has nothing to run) goes back to `cond_var.wait()` without being counted. The remaining tasks are
promoted and processed by the thread that is already running low-priority work; nobody notifies the first thread again, so
`num_idle_threads` never reaches `threads.size()` and the main thread waits forever.

**Possible fix:** when a thread becomes idle in this run level and both queues are empty, notify all other threads (or wake
all threads when the last low-priority task finishes).

**Obejście w porcie:** `main.drain_worker_queue()` – puste zadanie na koniec kolejki i czekanie na nie przed zamknięciem.
