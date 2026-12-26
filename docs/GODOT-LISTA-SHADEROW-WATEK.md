# Szkic zgłoszenia: wyścig na liście shaderów Forward+ przy rysowaniu w osobnym wątku (Godot 4.8)

Nie wysłane – decyzja użytkownika.

**Title:** Heap corruption with the separate render thread: `SceneShaderForwardClustered::shader_list` is modified without
`singleton_mutex` when a shader is freed

**Version:** 4.8-stable (6b1d9928d), Forward+, `--render-thread separate`, Linux.

**Cause (read from the source):**
* `RenderingServerDefault::shader_create_from_code()` runs on the calling thread when `can_create_resources_async()` is true.
  `_create_shader_func()` then adds the new `ShaderData` to `shader_list` while holding `singleton_mutex`.
* Freeing a shader is queued and runs on the render thread. `~ShaderData()` does not lock `singleton_mutex`; the
  `SelfList::Element` destructor unlinks the node.
* When a `BaseMaterial3D` creates its shader on the main thread while the render thread frees another one, the list links
  break and freed memory is written.

**Evidence:** core dump of 2026-12-26 (`corrupted size vs. prev_size`). The write hit the `_prev` link of a freed 0x390-byte
object, and its list neighbours are `SceneShaderForwardClustered::ShaderData` (from the RTTI name). A second crash, in an
older build of the port, stopped in the same `MaterialStorage` code on the render thread. Both happened while travelling
between cities on a busy computer.

**Possible fix:** lock `singleton_mutex` in `~ShaderData()` and remove `shader_list_element` there. The Mobile renderer
probably needs the same change (not checked).

**Obejście w porcie:** `godot/scripts/mw/mw_shader_pin.gd` – dla każdego układu flag materiału zostaje jeden pusty materiał,
więc wspólny shader nie jest zwalniany. Koszt pamięci jest stały: na trasie przez pięć miejsc (dwa miasta Tamriel Rebuilt, Balmora, dwa wnętrza)
58 materiałów od pierwszego obiegu, bez przyrostu RAM i pamięci karty (`tools/leak_check.gd`, 2026-12-26).
