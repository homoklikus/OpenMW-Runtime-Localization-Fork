# Ustawienia OpenMW 0.52.0 a port

Plik generowany: `python3 tools/gen_settings_inventory.py ŚCIEŻKA/settings-default.cfg`. Źródło: `files/settings-default.cfg` z OpenMW 0.52.0 (482 ustawień).

| Kategoria | Znaczenie | Liczba |
|---|---|---|
| A | obsługiwane | 207 |
| B | ten sam skutek innym mechanizmem albo stała równa domyślnej | 134 |
| C | działa tylko wartość domyślna OpenMW (brak przełącznika) | 30 |
| D | brak funkcji | 39 |
| E | wewnętrzny parametr silnika OpenMW, nie dotyczy portu | 72 |
| razem | | 482 |

Rozkład na sekcje pliku ustawień:

| Sekcja | A | B | C | D | E | Razem |
|---|---|---|---|---|---|---|
| Camera | 5 | 2 | – | – | – | 7 |
| Cells | 1 | 7 | 1 | – | 5 | 14 |
| Terrain | 4 | 8 | 1 | – | 1 | 14 |
| Fog | 11 | 1 | – | – | – | 12 |
| Map | 2 | 4 | 1 | – | – | 7 |
| GUI | 10 | 1 | 11 | – | – | 22 |
| HUD | 2 | – | – | – | – | 2 |
| Game | 35 | 1 | 6 | – | – | 42 |
| General | 5 | 2 | 3 | – | – | 10 |
| Shaders | 8 | 5 | 2 | 10 | – | 25 |
| Input | 5 | 3 | – | 6 | – | 14 |
| Saves | 3 | – | – | – | – | 3 |
| Sound | 7 | 4 | 1 | 2 | – | 14 |
| Video | 10 | 1 | – | – | – | 11 |
| Water | 7 | – | – | 1 | – | 8 |
| Windows | 78 | 56 | – | 18 | – | 152 |
| Navigator | – | 4 | – | – | 32 | 36 |
| Shadows | 8 | 10 | – | – | 2 | 20 |
| Physics | – | – | – | – | 2 | 2 |
| Models | – | 19 | – | – | – | 19 |
| Groundcover | 5 | – | 1 | – | – | 6 |
| Lua | – | 6 | 2 | – | – | 8 |
| Stereo | – | – | – | – | 6 | 6 |
| Stereo View | – | – | – | – | 24 | 24 |
| Post Processing | 1 | – | 1 | 2 | – | 4 |

18 ustawień kategorii A ma w porcie inną wartość początkową niż w OpenMW (zaznaczone w tabeli A).

Kategorie C i D to ustawienia nieobsługiwane: zmiana ich w `settings.cfg` OpenMW nie ma w porcie odpowiednika.

## C – działa tylko wartość domyślna OpenMW (brak przełącznika)

| Sekcja | Ustawienie | Domyślnie w OpenMW | Uwagi |
|---|---|---|---|
| Cells | preload fast travel | false | celów podróży nie wczytuje się z wyprzedzeniem |
| Terrain | vertex lod mod | 0 | gęstość siatki dalekiego terenu |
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
| Game | prevent merchant equipping | false | zmienia rozgrywkę albo opisy |
| Game | weapon sheathing | false | zmienia rozgrywkę albo opisy |
| Game | shield sheathing | false | zmienia rozgrywkę albo opisy |
| Game | use magic item animations | false | zmienia rozgrywkę albo opisy |
| Game | turn to movement direction | false | zmienia rozgrywkę albo opisy |
| Game | smooth movement player turning delay | 0.333 | zmienia rozgrywkę albo opisy |
| General | texture mag filter | linear | filtrowanie liniowe |
| General | texture min filter | linear | filtrowanie liniowe |
| General | texture mipmap | nearest | wybór mipmap |
| Shaders | antialias alpha test | false | wygładzanie krawędzi alfa |
| Shaders | adjust coverage for alpha test | true | jw. |
| Sound | doppler factor | 0.25 | efekt Dopplera |
| Groundcover | point lighting | true | światła punktowe na roślinach |
| Lua | lua debug | false | dodatkowe sprawdzanie skryptów |
| Lua | log memory usage | false | dziennik pamięci Lua |
| Post Processing | chain | – | łańcuch .omwfx ustawiają tylko mody Lua (openmw.postprocessing), nie zapisana lista |

## D – brak funkcji

| Sekcja | Ustawienie | Domyślnie w OpenMW | Uwagi |
|---|---|---|---|
| Shaders | auto use object normal maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | auto use object specular maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | auto use terrain normal maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | auto use terrain specular maps | false | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | normal map pattern | _n | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | normal height map pattern | _nh | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | specular map pattern | _spec | mapy normalnych i połysku z modów (część remastera graficznego) |
| Shaders | terrain specular map pattern | _diffusespec | mapy normalnych i połysku z modów (część remastera graficznego) |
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
| Water | small feature culling pixel size | 20.0 | w odbiciu i refrakcji wody obowiązuje próg głównej kamery ([Camera] small feature culling pixel size), więc odbija się więcej drobnych obiektów |
| Post Processing | auto exposure speed | 0.9 | shadery .omwfx – automatyczna ekspozycja |
| Post Processing | transparent postpass | true | shadery .omwfx – głębia obiektów przezroczystych |
| Windows | 18 ustawień | – | okno diagnostyczne F10 (dziennik, profiler Lua) i panel shaderów F2 nie istnieją w porcie |

## B – ten sam skutek innym mechanizmem albo stała równa domyślnej

| Sekcja | Ustawienie | Domyślnie w OpenMW | Uwagi |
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
| General | console history buffer size | 4096 | stała 4096 bajtów (wartość domyślna) |
| Shaders | force per pixel lighting | false | oświetlenie zawsze na piksel |
| Shaders | clamp lighting | true | stała wartość domyślna |
| Shaders | apply lighting to environment maps | false | stała wartość domyślna |
| Shaders | clustered lighting | false | natywny odpowiednik: Forward+ Godota dzieli światła na klastry; MWLit liczy wszystkie światła w zasięgu bez limitu na obiekt |
| Shaders | max lights | 16 | wszystkie światła bez limitu (MWLit) |
| Input | grab cursor | true | mysz przechwycona w grze, zwalniana w oknach i po utracie fokusu |
| Input | gamepad cursor speed | 1.0 | stała prędkość domyślna |
| Input | joystick dead zone | 0.1 | stała 0,1 (wartość domyślna) |
| Sound | head cache size | 96 | całe pliki dźwięku w pamięci (MWAudio) |
| Sound | warm sounds | true | dźwięk wczytywany przy pierwszym użyciu, potem w pamięci |
| Sound | buffer cache min | 56 | bufory dźwięku Godota |
| Sound | buffer cache max | 64 | bufory dźwięku Godota |
| Video | antialiasing | 0 | `antialiasing`: FXAA/SMAA Godota zamiast MSAA (mgła i postprocessing czytają bufor bez wielu próbek) |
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
| Windows | 56 ustawień | – | prostokąt maksymalizacji: stały, równy domyślnemu (OpenMW też nie zmienia go w grze) |
| Navigator | 4 ustawień | – | nawigacja Godota (MWNavmesh), wątki w tle |
| Models | 19 ustawień | – | ścieżki modeli wbudowanych: port używa stałych ścieżek domyślnych (szkielety, animacje, wilkołak, niebo) |

## A – obsługiwane

| Sekcja | Ustawienie | Domyślnie w OpenMW | Uwagi |
|---|---|---|---|
| Camera | small feature culling | true | `small_feature_culling` |
| Camera | small feature culling pixel size | 2.0 | `small_feature_culling_pixel_size` |
| Camera | viewing distance | 7168.0 | `view_distance`; **domyślnie w porcie: 1500 m (OpenMW 7168 jednostek ≈ 102 m) – daleki teren** |
| Camera | field of view | 60.0 | `fov` |
| Camera | first person field of view | 60.0 | `first_person_fov` |
| Cells | preload enabled | true | `preload` |
| Terrain | distant terrain | false | `distant_terrain` |
| Terrain | lod factor | 1.0 | `lod_factor` |
| Terrain | object paging | true | `object_paging` |
| Terrain | object paging min size | 0.01 | `object_paging_min_size` |
| Fog | use distant fog | false | `use_distant_fog` |
| Fog | distant land fog start | 16384 | `distant_land_fog_start` |
| Fog | distant land fog end | 40960 | `distant_land_fog_end` |
| Fog | distant underwater fog start | -4096 | `distant_underwater_fog_start` |
| Fog | distant underwater fog end | 2457.6 | `distant_underwater_fog_end` |
| Fog | distant interior fog start | 0 | `distant_interior_fog_start` |
| Fog | distant interior fog end | 16384 | `distant_interior_fog_end` |
| Fog | radial fog | false | `fog_radial` |
| Fog | exponential fog | false | `fog_exponential` |
| Fog | sky blending | false | `fog_sky_blending` |
| Fog | sky blending start | 0.8 | `fog_sky_blending_start` |
| Map | local map hud fog of war | false | `hud_map_fog_of_war` |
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
| Game | show owned | 0 | `show_owned` |
| Game | show projectile damage | false | `show_projectile_damage` |
| Game | show melee info | false | `show_melee_info` |
| Game | show enchant chance | false | `show_enchant_chance` |
| Game | best attack | false | `best_attack` |
| Game | difficulty | 0 | `difficulty` |
| Game | actors processing range | 7168 | `actors_processing_range` |
| Game | classic reflected absorb spells behavior | true | `classic_reflected_absorb` |
| Game | classic calm spells behavior | true | `classic_calm` |
| Game | show effect duration | false | `show_effect_duration` |
| Game | enchanted weapons are magical | true | `enchanted_weapons_magical` |
| Game | followers attack on sight | false | `followers_attack_on_sight` |
| Game | can loot during death animation | true | `loot_during_death` |
| Game | rebalance soul gem values | false | `rebalance_soul_gem_values` |
| Game | use additional anim sources | false | `use_additional_anim_sources` |
| Game | smooth animation transitions | false | `smooth_animation_transitions` |
| Game | barter disposition change is permanent | false | `barter_disposition_permanent` |
| Game | strength influences hand to hand | 0 | `strength_influences_hand_to_hand` |
| Game | only appropriate ammunition bypasses resistance | false | `only_appropriate_ammo` |
| Game | normalise race speed | false | `normalise_race_speed` |
| Game | projectiles enchant multiplier | 0 | `projectiles_enchant_multiplier` |
| Game | uncapped damage fatigue | false | `uncapped_damage_fatigue` |
| Game | smooth movement | false | `smooth_movement` |
| Game | NPCs avoid collisions | false | `npcs_avoid_collisions` |
| Game | NPCs give way | true | `npcs_give_way` |
| Game | swim upward correction | false | `swim_upward_correction` |
| Game | swim upward coef | 0.2 | `swim_upward_coef` |
| Game | trainers training skills based on base skill | false | `trainers_base_skill` |
| Game | always allow stealing from knocked out actors | false | `steal_from_knocked_out` |
| Game | graphic herbalism | true | `graphic_herbalism` |
| Game | allow actors to follow over water surface | true | `follow_over_water` |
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
| Shaders | soft particles | false | `soft_particles` |
| Input | camera sensitivity | 1.0 | `mouse_sensitivity`; **domyślnie w porcie: ta sama czułość wyrażona w radianach na piksel (0,0025)** |
| Input | camera y multiplier | 1.0 | `camera_y_multiplier` |
| Input | invert x axis | false | `invert_x` |
| Input | invert y axis | false | `invert_y` |
| Input | enable controller | true | `enable_controller` |
| Saves | character | – | `saves_character` |
| Saves | autosave | true | `autosave` |
| Saves | max quicksaves | 1 | `max_quicksaves` |
| Sound | device | – | `sound_device` |
| Sound | master volume | 1.0 | `master_volume` |
| Sound | footsteps volume | 0.2 | `footsteps_volume` |
| Sound | music volume | 0.5 | `music_volume` |
| Sound | sfx volume | 1.0 | `sfx_volume` |
| Sound | voice volume | 0.8 | `voice_volume` |
| Sound | camera listener | false | `camera_listener` |
| Video | resolution x | 800 | `resolution`; **domyślnie w porcie: 1280** |
| Video | resolution y | 600 | `resolution`; **domyślnie w porcie: 720** |
| Video | window mode | 2 | `window_mode` |
| Video | screen | 0 | `screen`; **domyślnie w porcie: ekran bieżący** |
| Video | minimize on focus loss | true | `minimize_on_focus_loss`; **domyślnie w porcie: wyłączone** |
| Video | window border | true | `window_border` |
| Video | vsync mode | 0 | `vsync`; **domyślnie w porcie: włączone** |
| Video | framerate limit | 300 | `max_fps`; **domyślnie w porcie: bez limitu (ogranicza V-Sync)** |
| Video | contrast | 1.0 | `screen_contrast` |
| Video | gamma | 1.0 | `screen_gamma` |
| Water | shader | false | `water_shader`; **domyślnie w porcie: włączony** |
| Water | rtt size | 512 | `water_rtt_size` |
| Water | refraction | false | `water_refraction` |
| Water | reflection detail | 2 | `water_reflection_detail` |
| Water | rain ripple detail | 1 | `rain_ripple_detail` |
| Water | sunlight scattering | true | `sunlight_scattering` |
| Water | wobbly shores | true | `wobbly_shores` |
| Shadows | enable shadows | false | `shadows`; **domyślnie w porcie: włączone (średnie)** |
| Shadows | maximum shadow map distance | 8192 | `shadow_distance`; **domyślnie w porcie: według wybranej jakości** |
| Shadows | shadow map resolution | 1024 | `shadow_map_resolution`; **domyślnie w porcie: według wybranej jakości** |
| Shadows | actor shadows | false | `shadow_actors`; **domyślnie w porcie: włączone** |
| Shadows | player shadows | false | `shadow_player`; **domyślnie w porcie: włączone** |
| Shadows | terrain shadows | false | `shadow_terrain`; **domyślnie w porcie: włączone** |
| Shadows | object shadows | false | `shadow_objects`; **domyślnie w porcie: włączone** |
| Shadows | enable indoor shadows | true | `indoor_shadows` |
| Groundcover | enabled | false | `grass`; **domyślnie w porcie: włączona (rysuje się, gdy dane mają pliki roślinności)** |
| Groundcover | density | 1.0 | `grass_density` |
| Groundcover | rendering distance | 6144.0 | `grass_distance`; **domyślnie w porcie: 90 m (OpenMW 6144 jednostek ≈ 88 m)** |
| Groundcover | stomp mode | 2 | `stomp_mode` |
| Groundcover | stomp intensity | 1 | `stomp_intensity` |
| Post Processing | enabled | false | `post_processing` |
| Windows | 78 ustawień | – | położenie i rozmiar, maksymalizacja, przypięcie i ukrycie (MWWindowRect, window_settings.json) |

## E – wewnętrzny parametr silnika OpenMW, nie dotyczy portu

| Sekcja | Ustawienie | Domyślnie w OpenMW | Uwagi |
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
| Stereo View | 24 ustawień | – | tryb VR |
