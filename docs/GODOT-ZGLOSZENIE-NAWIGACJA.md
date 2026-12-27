# Szkic zgłoszenia: „Invalid navigation index” przy path_search_max_polygons (Godot 4.8)

Nie wysłane – decyzja użytkownika.

**Title:** `NavigationServer3D` reports "Invalid navigation index" for unreachable targets when `path_search_max_polygons` is set

**Version:** 4.8-stable (6b1d9928d), Linux; `modules/navigation_3d/3d/nav_mesh_queries_3d.cpp`.

**Steps:** a map with many polygons, `NavigationPathQueryParameters3D.path_search_max_polygons > 0`, a target on another
island (or one that needs more polygons than the limit). About 0.5 % of random queries in a large city print the error
and return an empty path.

**Cause (read from the source):** when the first A* pass runs out of polygons, the search restarts towards the nearest
reachable polygon. The counter of processed polygons is not reset, so the second pass stops at once and the end polygon
never gets a back-link. Walking the path back then reads `back_navigation_poly_id == -1`.

**Possible fix:** give each pass its own counter, or return the path to the closest polygon reached so far.

**Obejście w porcie:** `gdextension/src/nav_map.*` (`MWNavMap`) – własne wyszukiwanie na tych samych siatkach. Test:
`godot/tests/test_native_nav.gd`, obciążenie: `godot/tools/nav_stress.gd`.
