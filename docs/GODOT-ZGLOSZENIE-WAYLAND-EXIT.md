# Zgłoszenie błędu dla projektu Godot – zawieszenie przy zamykaniu (Wayland, 4.8)

Projekt zgłoszenia (do wysłania przez użytkownika na https://github.com/godotengine/godot/issues – nie zostało
wysłane automatycznie). Obejście w OpenMWGodot: `gdextension_platform/src/wayland_exit_fix.cpp`
(RAPORT-ETAP11 § 18.1). Treść zgłoszenia po angielsku, jak wymaga projekt Godot.

---

**Title:** Wayland: process hangs on exit in `WaylandThread::destroy()` – events thread stuck in `poll()` after `wl_display_roundtrip()`

### Tested versions

- Reproducible in: 4.8.stable.official [6b1d9928d]
- Not tested: other 4.x versions (the code path below looks unchanged since the Wayland backend was added, but this
  was not verified).

### System information

Linux, Wayland session (Xwayland also present), Vulkan Forward+, NVIDIA GeForce RTX 5090 (Vulkan 1.4.357).
`--display-driver wayland`.

### Issue description

On exit (`get_tree().quit()`), the process sometimes never terminates. All game code has finished; the main thread is
blocked in `pthread_join()` and the thread named `Wayland Events` is blocked in `poll(fd, -1)`:

```
<main thread>    syscall=202 (futex)  – pthread_join on the "Wayland Events" thread
Wayland Events   syscall=7   (poll)
```

(With debug symbols of our build-instrumented runs, the futex address waited on by the main thread belongs to the
`Wayland Events` pthread in 9 of 9 hangs.)

Frequency: 6 of 40 runs of an **empty project without any GDExtension** (below), 9 of 40 runs of a larger project.
0 of 24 runs with `--display-driver x11` (Xwayland).

### Cause (analysis of `platform/linuxbsd/wayland/wayland_thread.cpp`)

```cpp
void WaylandThread::destroy() {
	...
	if (wl_display && events_thread.is_started()) {
		thread_data.thread_done.set();
		// By sending a roundtrip message we're unblocking the polling thread so that
		// it can realize that it's done and also handle every event that's left.
		wl_display_roundtrip(wl_display);
		events_thread.wait_to_finish();
	}
```

```cpp
void WaylandThread::_poll_events_thread(void *p_data) {
	...
	while (true) {
		while (wl_display_prepare_read(data->wl_display) != 0) { ... dispatch_pending ... }
		_wl_display_check_error(data->wl_display);
		wl_display_flush(data->wl_display);
		// Wait for the event file descriptor to have new data.
		poll(&poll_fd, 1, -1);
		if (data->thread_done.is_set()) {
			wl_display_cancel_read(data->wl_display);
			break;
		}
		...
```

`wl_display_roundtrip()` runs on the main thread and **reads the `wl_callback.done` reply from the socket itself**
(libwayland's `read_events()` only wakes threads waiting inside `wl_display_read_events()`, not threads waiting in
an external `poll()`). If the events thread is between `wl_display_flush()` and `poll()` when the reply arrives, the
main thread consumes it, nothing else is sent by the compositor, and the events thread then blocks in `poll(fd, -1)`
forever while the main thread waits in `wait_to_finish()`.

### Suggested fix

Make the wake-up independent of who reads the socket, e.g. one of:

1. Instead of `wl_display_roundtrip()`, send a sync request without dispatching it on the main thread, so the reply
   stays in the socket until the events thread reads it:
   ```cpp
   thread_data.thread_done.set();
   struct wl_callback *cb = wl_display_sync(wl_display);
   wl_display_flush(wl_display);
   events_thread.wait_to_finish();
   wl_callback_destroy(cb);
   ```
2. Add an `eventfd`/pipe to the `poll()` set and write to it in `destroy()` after setting `thread_done`.
3. Use a finite `poll()` timeout and re-check `thread_done`.

(Unrelated detail noticed in the same function: `if (poll_fd.revents | POLLIN)` is always true – probably meant `&`.)

### Steps to reproduce

1. Run the minimal project below on a Wayland session with `--display-driver wayland`, repeatedly (e.g. 40×).
2. Some runs print `RESULT quit` and never exit.

### Minimal reproduction project

`project.godot`
```
config_version=5
[application]
config/name="wl_exit_repro"
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=320
window/size/viewport_height=240
```

`main.gd` (attached to the root `Node` of `main.tscn`)
```gdscript
extends Node
var n := 0
func _process(_d: float) -> void:
	n += 1
	if n == 30:
		print("RESULT quit")
		get_tree().quit(0)
```

Loop used (hang = no exit within 10 s after `RESULT`):
```bash
for i in $(seq 1 40); do
  timeout 60 godot --path . --display-driver wayland || echo "run $i: hang/timeout"
done
```

### Workaround used by our project

At `MODULE_INITIALIZATION_LEVEL_SCENE` deinitialization a helper thread sends a real-time signal with an empty
handler to the `Wayland Events` thread while it is in `poll()`; `poll()` returns `EINTR`, the loop sees
`thread_done` and exits. Restricted to Linux + Godot 4.8 + Wayland + non-editor, library pinned with
`RTLD_NODELETE`, only an unused RT signal. With it: 50/50 and 33/33 clean exits on the same machine.
