# Osobny wątek rysowania: awaria przy zamykaniu (Godot 4.8)

`RenderingServerDefault::finish()` kończy wątek rysowania, ale w 4.8 nie oddaje `RenderingDevice` wątkowi głównemu.
Późniejsze `memdelete(rendering_device)` w DisplayServerze trafia na `finalize can only be called from the render thread`,
urządzenie Vulkan zostaje niezamknięte i sterownik NVIDIA kończy się naruszeniem pamięci (RTX 5090, pusty projekt:
5 na 5; w chmurze na lavapipe tylko komunikat błędu).

Naprawione w gałęzi master Godota (`rd->make_current()` na końcu `finish()`); gałąź 4.8 z 2026-12-25 (4.8.1-rc) tego nie
ma, więc zgłoszenie nie jest potrzebne.

Obejście: `gdextension_platform/src/render_thread_exit_fix.cpp` (opis w pliku). Działa tylko w Godocie 4.8.x na Linuksie
x86_64 i tylko, gdy układ obiektu jest jednoznacznie rozpoznany. Wyłącznik: `MWGODOT_RENDER_THREAD_EXIT_FIX=0`. Stan:
`MWPlatform.render_thread_exit_fix_status()`. Po przejściu na wersję Godota z poprawką plik można usunąć.
