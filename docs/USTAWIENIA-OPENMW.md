# Ustawienia OpenMW 0.52.0 a port

Plik generowany: `python3 tools/gen_settings_inventory.py ŚCIEŻKA/settings-default.cfg`. Źródło: `files/settings-default.cfg` z OpenMW 0.52.0 (482 ustawień).

| Kategoria | Znaczenie | Liczba |
|---|---|---|
| A | obsługiwane | 243 |
| B | ten sam skutek innym mechanizmem albo stała równa domyślnej | 58 |
| C | działa tylko wartość domyślna OpenMW (brak przełącznika) | 62 |
| D | brak funkcji | 28 |
| E | wewnętrzny parametr silnika OpenMW, nie dotyczy portu | 91 |

Kategorie C i D to ustawienia nieobsługiwane: zmiana ich w `settings.cfg` OpenMW nie ma w porcie odpowiednika.

## C – działa tylko wartość domyślna OpenMW (brak przełącznika)

| Sekcja | Ustawienie | Domyślnie | Uwagi |
|---|---|---|---|
| Cells | preload fast travel | false | celów podróży nie wczytuje się z wyprzedzeniem |
| Terrain | vertex lod mod | 0 | gęstość siatki dalekiego terenu |
| Map | local map hud fog of war | false | mgła mapy na HUD |
| Map | global | false | okno mapy otwiera się na mapie lokalnej |
| GUI | font size | 16 | stały rozmiar 16 |
| GUI | stretch menu background | false | kolory i wygląd okien |
| GUI | color background owned | 0.15 0.0 0.0 1.0 | kolory i wygląd okien |
| GUI | color crosshair owned | 1.0 0.15 0.15 1.0 | kolory i wygląd okien |
| GUI | color topic enable | false | kolory i wygląd okien |
| GUI | color topic specific | 0.45 0.5 0.8 1 | kolory i wygląd okien |
| GUI | color topic specific over | 0.6 0.6 0.85 1 | kolory i wygląd okien |
| GUI | color topic specific pressed | 0.3 0.35 0.75 1 | kolory i wygląd okien |
| GUI | color topic exhausted | 0.3 0.3 0.3 1 | kolory i wygląd okien |
| GUI | color topic exhausted over | 0.55 0.55 0.55 1 | kolory i wygląd okien |
| GUI | color topic exhausted pressed | 0.45 0.45 0.45 1 | kolory i wygląd okien |
| Game | show owned | 0 | zmienia rozgrywkę albo opisy |
| Game | show projectile damage | false | zmienia rozgrywkę albo opisy |
| Game | show melee info | false | zmienia rozgrywkę albo opisy |
| Game | classic reflected absorb spells behavior | true | zmienia rozgrywkę albo opisy |
| Game | classic calm spells behavior | true | zmienia rozgrywkę albo opisy |
| Game | show effect duration | false | zmienia rozgrywkę albo opisy |
| Game | prevent merchant equipping | false | zmienia rozgrywkę albo opisy |
| Game | enchanted weapons are magical | true | zmienia rozgrywkę albo opisy |
| Game | followers attack on sight | false | zmienia rozgrywkę albo opisy |
| Game | can loot during death animation | true | zmienia rozgrywkę albo opisy |
| Game | rebalance soul gem values | false | zmienia rozgrywkę albo opisy |
| Game | barter disposition change is permanent | false | zmienia rozgrywkę albo opisy |
| Game | strength influences hand to hand | 0 | zmienia rozgrywkę albo opisy |
| Game | weapon sheathing | false | zmienia rozgrywkę albo opisy |
| Game | shield sheathing | false | zmienia rozgrywkę albo opisy |
| Game | only appropriate ammunition bypasses resistance | false | zmienia rozgrywkę albo opisy |
| Game | use magic item animations | false | zmienia rozgrywkę albo opisy |
| Game | uncapped damage fatigue | false | zmienia rozgrywkę albo opisy |
| Game | turn to movement direction | false | zmienia rozgrywkę albo opisy |
| Game | smooth movement player turning delay | 0.333 | zmienia rozgrywkę albo opisy |
| Game | NPCs avoid collisions | false | zmienia rozgrywkę albo opisy |
| Game | NPCs give way | true | zmienia rozgrywkę albo opisy |
| Game | swim upward correction | false | zmienia rozgrywkę albo opisy |
| Game | swim upward coef | 0.2 | zmienia rozgrywkę albo opisy |
| Game | trainers training skills based on base skill | false | zmienia rozgrywkę albo opisy |
| Game | always allow stealing from knocked out actors | false | zmienia rozgrywkę albo opisy |
| Game | allow actors to follow over water surface | true | zmienia rozgrywkę albo opisy |
| General | texture mag filter | linear | filtrowanie liniowe |
| General | texture min filter | linear | filtrowanie liniowe |
| General | texture mipmap | nearest | wybór mipmap |
| Shaders | antialias alpha test | false | wygładzanie krawędzi alfa |
| Shaders | adjust coverage for alpha test | true | jw. |
| Input | camera y multiplier | 1.0 | mnożnik osi Y |
| Sound | device | – | domyślne urządzenie systemu |
| Sound | camera listener | false | słuchacz w głowie postaci |
| Sound | doppler factor | 0.25 | efekt Dopplera |
| Video | screen | 0 | okno na ekranie głównym |
| Video | minimize on focus loss | true | okno nie jest minimalizowane |
| Video | antialiasing | 0 | bez MSAA (0) |
| Video | contrast | 1.0 | kontrast ekranu |
| Video | gamma | 1.0 | gamma ekranu |
| Groundcover | stomp mode | 2 | deptanie roślin |
| Groundcover | stomp intensity | 1 | siła deptania |
| Groundcover | point lighting | true | światła punktowe na roślinach |
| Lua | lua debug | false | dodatkowe sprawdzanie skryptów |
| Lua | log memory usage | false | dziennik pamięci Lua |
| Post Processing | chain | – | łańcuch .omwfx ustawiają tylko mody Lua (openmw.postprocessing), nie zapisana lista |

## D – brak funkcji

| Sekcja | Ustawienie | Domyślnie | Uwagi |
|---|---|---|---|
| Fog | use distant fog | false | mgła dalekiego terenu z osobnymi zakresami |
| Fog | distant land fog start | 16384 | mgła dalekiego terenu z osobnymi zakresami |
| Fog | distant land fog end | 40960 | mgła dalekiego terenu z osobnymi zakresami |
| Fog | distant underwater fog start | -4096 | mgła dalekiego terenu z osobnymi zakresami |
| Fog | distant underwater fog end | 2457.6 | mgła dalekiego terenu z osobnymi zakresami |
| Fog | distant interior fog start | 0 | mgła dalekiego terenu z osobnymi zakresami |
| Fog | distant interior fog end | 16384 | mgła dalekiego terenu z osobnymi zakresami |
| Shaders | auto use object normal maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | auto use object specular maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | auto use terrain normal maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | auto use terrain specular maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | normal map pattern | _n | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | normal height map pattern | _nh | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | specular map pattern | _spec | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | terrain specular map pattern | _diffusespec | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | soft particles | false | miękkie cząsteczki |
| Shaders | weather particle occlusion | false | zasłanianie opadów |
| Shaders | weather particle occlusion small feature culling pixel size | 4.0 | jw. |
| Input | enable gyroscope | false | sterowanie żyroskopem |
| Input | gyro horizontal axis | -x | sterowanie żyroskopem |
| Input | gyro vertical axis | y | sterowanie żyroskopem |
| Input | gyro input threshold | 0 | sterowanie żyroskopem |
| Input | gyro horizontal sensitivity | 1.0 | sterowanie żyroskopem |
| Input | gyro vertical sensitivity | 1.0 | sterowanie żyroskopem |
| Sound | hrtf enable | -1 | HRTF – Godot nie ma tej funkcji |
| Sound | hrtf | – | jw. |
| Post Processing | auto exposure speed | 0.9 | shadery .omwfx – automatyczna ekspozycja |
| Post Processing | transparent postpass | true | shadery .omwfx – głębia obiektów przezroczystych |

## B – ten sam skutek innym mechanizmem albo stała równa domyślnej

| Sekcja | Ustawienie | Domyślnie | Uwagi |
|---|---|---|---|
| Camera | near clip | 1 | stała bliska płaszczyzna |
| Camera | reverse z | true | Godot zawsze używa odwróconej głębi |
| Cells | preload num threads | 1 | wątki WorkerThreadPool Godota |
| Cells | preload exterior grid | true | zawsze (MWCellAhead, MWModelCache) |
| Cells | preload doors | true | modele komórki za drzwiami wczytywane z wyprzedzeniem |
| Cells | preload distance | 1000 | stała odległość w MWCellAhead |
| Cells | preload instances | true | węzły komórki budowane poza drzewem sceny |
| Cells | prediction time | 1 | MWCellAhead liczy najbliższą granicę |
| Cells | target framerate | 60 | stały budżet czasu na klatkę |
| Terrain | composite map level | 0 | warstwy terenu w jednym shaderze |
| Terrain | composite map resolution | 512 | jw. |
| Terrain | max composite geometry size | 4.0 | jw. |
| Terrain | object paging active grid | true | komórki aktywne z łączeniem siatek (MWStaticMerge) |
| Terrain | object paging merge factor | 250 | stały próg łączenia |
| Terrain | object paging min size merge factor | 0.3 | jw. |
| Terrain | object paging min size cost multiplier | 25 | jw. |
| Terrain | water culling | true | odrzucanie zasłoniętych przez Godota |
| Fog | sky rtt resolution | 512 256 | kolor nieba liczony w shaderze mgły |
| Map | global map cell size | 18 | stała 18 pikseli |
| Map | local map resolution | 256 | stała wartość domyślna |
| Map | local map widget size | 512 | stała wartość domyślna |
| Map | max local viewing distance | 10 | stała wartość domyślna |
| GUI | keyboard navigation | true | zawsze włączona |
| Game | default actor pathfind half extents | 29.27999496459961 28.479997634887695 66.5 | stały agent nawigacji o tych wymiarach |
| General | log buffer size | 65536 | dziennik Godota |
| General | console history buffer size | 4096 | historia konsoli bez limitu bajtów |
| Shaders | force per pixel lighting | false | oświetlenie zawsze na piksel |
| Shaders | clamp lighting | true | stała wartość domyślna |
| Shaders | apply lighting to environment maps | false | stała wartość domyślna |
| Shaders | clustered lighting | false | wynik jak przy włączonym: bez limitu świateł na obiekt |
| Shaders | max lights | 16 | wszystkie światła bez limitu (MWLit) |
| Input | grab cursor | true | mysz przechwycona w grze, zwalniana w oknach i po utracie fokusu |
| Input | gamepad cursor speed | 1.0 | stała prędkość domyślna |
| Input | joystick dead zone | 0.1 | stała 0,1 (wartość domyślna) |
| Sound | head cache size | 96 | całe pliki dźwięku w pamięci (MWAudio) |
| Sound | warm sounds | true | dźwięk wczytywany przy pierwszym użyciu, potem w pamięci |
| Sound | buffer cache min | 56 | bufory dźwięku Godota |
| Sound | buffer cache max | 64 | bufory dźwięku Godota |
| Shadows | number of shadow maps | 3 | podział PSSM Godota |
| Shadows | shadow fade start | 0.9 | Godot |
| Shadows | split point uniform logarithmic ratio | 0.5 | Godot |
| Shadows | split point bias | 0.0 | Godot |
| Shadows | compute scene bounds | bounds | Godot |
| Shadows | minimum lispsm near far ratio | 0.25 | Godot nie używa LiSPSM |
| Shadows | polygon offset factor | 1.1 | shadow_bias Godota |
| Shadows | polygon offset units | 4.0 | shadow_bias Godota |
| Shadows | normal offset distance | 1.0 | shadow_normal_bias Godota |
| Shadows | use front face culling | false | Godot |
| Lua | lua num threads | 1 | skrypty w wątku gry (wynik jak przy 0) |
| Lua | lua profiler | false | pomiar czasu skryptów przez --perf=1 |
| Lua | small alloc max size | 1024 | stała równa domyślnej |
| Lua | memory limit | 2147483648 | stały limit równy domyślnemu |
| Lua | instruction limit per call | 100000000 | stały limit równy domyślnemu |
| Lua | gc steps per frame | 100 | stała równa domyślnej |
| Navigator | 4 ustawień | – | nawigacja Godota (MWNavmesh), wątki w tle |

## A – obsługiwane

| Sekcja | Ustawienie | Domyślnie | Uwagi |
|---|---|---|---|
| Camera | small feature culling | true | `small_feature_culling` |
| Camera | small feature culling pixel size | 2.0 | `small_feature_culling_pixel_size` |
| Camera | viewing distance | 7168.0 | `view_distance` |
| Camera | field of view | 60.0 | `fov` |
| Camera | first person field of view | 60.0 | `first_person_fov` |
| Cells | preload enabled | true | `preload` |
| Terrain | distant terrain | false | `distant_terrain` |
| Terrain | lod factor | 1.0 | `lod_factor` |
| Terrain | object paging | true | `object_paging` |
| Terrain | object paging min size | 0.01 | `object_paging_min_size` |
| Fog | radial fog | false | `fog_radial` |
| Fog | exponential fog | false | `fog_exponential` |
| Fog | sky blending | false | `fog_sky_blending` |
| Fog | sky blending start | 0.8 | `fog_sky_blending_start` |
| Map | allow zooming | false | `allow_zooming` |
| GUI | scaling factor | 1.0 | `gui_scaling_factor` |
| GUI | menu transparency | 0.84 | `menu_transparency` |
| GUI | tooltip delay | 0.0 | `tooltip_delay` |
| GUI | controller menus | false | `controller_menus` |
| GUI | controller trigger press | 30720 | `controller_trigger_press` |
| GUI | controller trigger release | 26624 | `controller_trigger_release` |
| GUI | controller tooltips | false | `controller_tooltips` |
| GUI | subtitles | false | `subtitles` |
| GUI | hit fader | true | `hit_fader` |
| GUI | werewolf overlay | true | `werewolf_overlay` |
| HUD | crosshair | true | `crosshair` |
| HUD | mouse emulation cursor | true | `mouse_emulation_cursor` |
| Game | show enchant chance | false | `show_enchant_chance` |
| Game | best attack | false | `best_attack` |
| Game | difficulty | 0 | `difficulty` |
| Game | actors processing range | 7168 | `actors_processing_range` |
| Game | use additional anim sources | false | `use_additional_anim_sources` |
| Game | smooth animation transitions | false | `smooth_animation_transitions` |
| Game | normalise race speed | false | `normalise_race_speed` |
| Game | projectiles enchant multiplier | 0 | `projectiles_enchant_multiplier` |
| Game | smooth movement | false | `smooth_movement` |
| Game | graphic herbalism | true | `graphic_herbalism` |
| Game | day night switches | true | `day_night_switches` |
| Game | actor collision shape type | 0 | `actor_collision_shape_type` |
| Game | player movement ignores animation | false | `player_movement_ignores_animation` |
| Game | terrain obstructs focus | false | `terrain_obstructs_focus` |
| General | anisotropy | 4 | `anisotropy` |
| General | screenshot format | png | `screenshot_format` |
| General | notify on saved screenshot | false | `notify_on_saved_screenshot` |
| General | preferred locales | en | `preferred_locales` |
| General | gmst overrides l10n | true | `gmst_overrides_l10n` |
| Shaders | particle point lighting | true | `particle_point_lighting` |
| Shaders | classic falloff | false | `lighting_model` |
| Shaders | match sunlight to sun | false | `match_sunlight_to_sun` |
| Shaders | light radius multiplier | 1.75 | `light_radius_multiplier` |
| Shaders | maximum light distance | 8192 | `maximum_light_distance` |
| Shaders | light fade start | 0.85 | `light_fade_start` |
| Shaders | minimum interior brightness | 0.08 | `minimum_interior_brightness` |
| Input | camera sensitivity | 1.0 | `mouse_sensitivity` |
| Input | invert x axis | false | `invert_x` |
| Input | invert y axis | false | `invert_y` |
| Input | enable controller | true | `enable_controller` |
| Saves | character | – | `saves_character` |
| Saves | autosave | true | `autosave` |
| Saves | max quicksaves | 1 | `max_quicksaves` |
| Sound | master volume | 1.0 | `master_volume` |
| Sound | footsteps volume | 0.2 | `footsteps_volume` |
| Sound | music volume | 0.5 | `music_volume` |
| Sound | sfx volume | 1.0 | `sfx_volume` |
| Sound | voice volume | 0.8 | `voice_volume` |
| Video | resolution x | 800 | `resolution` |
| Video | resolution y | 600 | `resolution` |
| Video | window mode | 2 | `window_mode` |
| Video | window border | true | `window_border` |
| Video | vsync mode | 0 | `vsync` |
| Video | framerate limit | 300 | `max_fps` |
| Water | shader | false | `water_shader` |
| Water | rtt size | 512 | `water_rtt_size` |
| Water | refraction | false | `water_refraction` |
| Water | reflection detail | 2 | `water_reflection_detail` |
| Water | rain ripple detail | 1 | `rain_ripple_detail` |
| Water | small feature culling pixel size | 20.0 | `small_feature_culling_pixel_size` |
| Water | sunlight scattering | true | `sunlight_scattering` |
| Water | wobbly shores | true | `wobbly_shores` |
| Shadows | enable shadows | false | `shadows` |
| Shadows | maximum shadow map distance | 8192 | `shadow_distance` |
| Shadows | shadow map resolution | 1024 | `shadow_map_resolution` |
| Shadows | actor shadows | false | `shadow_actors` |
| Shadows | player shadows | false | `shadow_player` |
| Shadows | terrain shadows | false | `shadow_terrain` |
| Shadows | object shadows | false | `shadow_objects` |
| Shadows | enable indoor shadows | true | `indoor_shadows` |
| Groundcover | enabled | false | `grass` |
| Groundcover | density | 1.0 | `grass_density` |
| Groundcover | rendering distance | 6144.0 | `grass_distance` |
| Post Processing | enabled | false | `post_processing` |
| Windows | 152 ustawień | – | położenie i rozmiar okien |

## E – wewnętrzny parametr silnika OpenMW, nie dotyczy portu

| Sekcja | Ustawienie | Domyślnie | Uwagi |
|---|---|---|---|
| Cells | preload cell cache min | 12 | pamięć podręczna OSG |
| Cells | preload cell cache max | 20 | jw. |
| Cells | preload cell expiry delay | 5 | jw. |
| Cells | cache expiry delay | 5 | jw. |
| Cells | pointers cache size | 40 | jw. |
| Terrain | debug chunks | false | diagnostyka OSG |
| Shadows | enable debug hud | false | diagnostyka OSG |
| Shadows | enable debug overlay | false | diagnostyka OSG |
| Physics | async num threads | 1 | wątki Bullet |
| Physics | lineofsight keep inactive cache | 0 | wątki Bullet |
| Stereo | stereo enabled | false | tryb VR |
| Stereo | multiview | false | tryb VR |
| Stereo | shared shadow maps | true | tryb VR |
| Stereo | allow display lists for multiview | false | tryb VR |
| Stereo | use custom view | false | tryb VR |
| Stereo | use custom eye resolution | false | tryb VR |
| Navigator | 32 ustawień | – | parametr Recast/Detour; port: stałe w MWNavmesh |
| Models | 19 ustawień | – | ścieżki modeli wbudowanych (port: stałe domyślne) |
| Stereo View | 24 ustawień | – | tryb VR |
