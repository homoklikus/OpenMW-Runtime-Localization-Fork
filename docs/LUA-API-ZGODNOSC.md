# Zgodność API Lua OpenMW 0.51 – OpenMWGodot

Plik generowany: `python3 tools/lua_api_table.py` (lista symboli z dokumentacji API OpenMW 0.51 – `files/lua_api/openmw/*.lua`, stan z `tools/lua_api_status.json`). Nie edytować ręcznie.

Statusy: **oryginał** – kod OpenMW bez zmian (components/lua); **zgodne** – implementacja portu z testem regresji i porównaniem z OpenMW przez MCP; **zaimplementowane** – test regresji, bez porównania; **częściowe** – ograniczenia w uwagach; **brak**; **nie dotyczy**.

## Podsumowanie

| Moduł | Kontekst | oryginał | zgodne | zaimplementowane | częściowe | brak | nie dotyczy | razem |
|---|---|---|---|---|---|---|---|---|
| `openmw.ambient` | menu, player | 0 | 8 | 3 | 0 | 1 | 0 | 12 |
| `openmw.animation` | local | 0 | 30 | 13 | 2 | 6 | 0 | 51 |
| `openmw.async` | global, menu, local, player, load | 6 | 0 | 0 | 0 | 0 | 0 | 6 |
| `openmw.camera` | player | 0 | 6 | 41 | 2 | 0 | 0 | 49 |
| `openmw.content` | load | 0 | 0 | 34 | 0 | 0 | 0 | 34 |
| `openmw.core` | global, menu, local, player, load | 1 | 185 | 268 | 25 | 143 | 0 | 622 |
| `openmw.debug` | player | 0 | 14 | 0 | 1 | 12 | 0 | 27 |
| `openmw.input` | menu, player | 21 | 186 | 14 | 0 | 12 | 0 | 233 |
| `openmw.interfaces` | global, menu, local, player | 0 | 0 | 0 | 12 | 0 | 0 | 12 |
| `openmw.markup` | global, menu, local, player, load | 2 | 0 | 0 | 0 | 0 | 0 | 2 |
| `openmw.menu` | menu | 0 | 0 | 20 | 0 | 0 | 0 | 20 |
| `openmw.nearby` | local | 0 | 24 | 25 | 22 | 1 | 0 | 72 |
| `openmw.postprocessing` | player | 0 | 0 | 19 | 2 | 0 | 0 | 21 |
| `openmw.self` | local | 0 | 16 | 1 | 0 | 1 | 0 | 18 |
| `openmw.storage` | global, menu, local, player, load | 18 | 0 | 0 | 0 | 0 | 0 | 18 |
| `openmw.types` | global, local, player | 0 | 230 | 148 | 158 | 245 | 0 | 781 |
| `openmw.ui` | menu, player | 5 | 40 | 26 | 0 | 1 | 0 | 72 |
| `openmw.util` | global, menu, local, player, load | 100 | 0 | 0 | 0 | 0 | 0 | 100 |
| `openmw.vfs` | global, menu, local, player, load | 11 | 0 | 0 | 0 | 0 | 0 | 11 |
| `openmw.world` | global | 0 | 2 | 14 | 9 | 10 | 0 | 35 |
| **razem** | | **164** | **741** | **626** | **233** | **432** | **0** | **2196** |

## `openmw.ambient`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `ambient.playSound` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.playSoundFile` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.stopSound` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.stopSoundFile` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | MWAudio portu; bez porównania nagrania |
| `ambient.isSoundPlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.isSoundFilePlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.streamMusic` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.stopMusic` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.isMusicPlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.say` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | MWAudio portu; bez porównania nagrania |
| `ambient.stopSay` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | MWAudio portu; bez porównania nagrania |
| `ambient.Sound.isSayActive` | funkcja | brak |  |  |

## `openmw.animation`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `animation.PRIORITY` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `animation.Priority` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Default` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.WeaponLowerBody` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.SneakIdleLowerBody` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.SwimIdle` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Jump` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Movement` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Hit` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Weapon` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Block` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Knockdown` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Torch` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Storm` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Death` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.Priority.Scripted` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BLEND_MASK` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `animation.BlendMask` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BlendMask.LowerBody` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BlendMask.Torso` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BlendMask.LeftArm` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BlendMask.RightArm` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BlendMask.UpperBody` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BlendMask.All` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BONE_GROUP` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `animation.BoneGroup` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BoneGroup.LowerBody` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BoneGroup.Torso` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BoneGroup.LeftArm` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.BoneGroup.RightArm` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `animation.hasAnimation` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.skipAnimationThisFrame` | funkcja | brak |  | kolejka CharacterController, SkipAnim i efekty VFX nie są przeniesione (błąd z komunikatem) |
| `animation.getTextKeyTime` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | czas względem klipu grupy (port), w OpenMW względem pliku KF |
| `animation.isPlaying` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getCurrentTime` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | czas względem klipu grupy (port), w OpenMW względem pliku KF |
| `animation.isLoopingAnimation` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.cancel` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.setLoopingEnabled` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getCompletion` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getLoopCount` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getSpeed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.setSpeed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.clearAnimationQueue` | funkcja | brak |  | kolejka CharacterController, SkipAnim i efekty VFX nie są przeniesione (błąd z komunikatem) |
| `animation.playQueued` | funkcja | brak |  | kolejka CharacterController, SkipAnim i efekty VFX nie są przeniesione (błąd z komunikatem) |
| `animation.playBlended` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.hasGroup` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.hasBone` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getActiveGroup` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.addVfx` | funkcja | brak |  | kolejka CharacterController, SkipAnim i efekty VFX nie są przeniesione (błąd z komunikatem) |
| `animation.removeVfx` | funkcja | brak |  | kolejka CharacterController, SkipAnim i efekty VFX nie są przeniesione (błąd z komunikatem) |
| `animation.removeAllVfx` | funkcja | brak |  | kolejka CharacterController, SkipAnim i efekty VFX nie są przeniesione (błąd z komunikatem) |

## `openmw.async`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `async.registerTimerCallback` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newSimulationTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newGameTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newUnsavableSimulationTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newUnsavableGameTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.callback` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |

## `openmw.camera`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `camera.Mode` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `camera.MODE` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.Static` | pole | zaimplementowane | godot/tests/test_lua_controls.gd |  |
| `camera.MODE.FirstPerson` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.ThirdPerson` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.Vanity` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.Preview` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.getMode` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getQueuedMode` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setMode` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.allowCharacterDeferredRotation` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.showCrosshair` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getTrackedPosition` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getPosition` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getPitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setPitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getYaw` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setYaw` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getRoll` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setRoll` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getExtraPitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setExtraPitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getExtraYaw` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setExtraYaw` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getExtraRoll` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setExtraRoll` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setProjectionOffset` | funkcja | zaimplementowane | godot/tests/test_lua_controls.gd |  |
| `camera.getProjectionOffset` | funkcja | zaimplementowane | godot/tests/test_lua_controls.gd |  |
| `camera.setStaticPosition` | funkcja | zaimplementowane | godot/tests/test_lua_controls.gd |  |
| `camera.getFirstPersonOffset` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFirstPersonOffset` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getFocalPreferredOffset` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFocalPreferredOffset` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getThirdPersonDistance` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setPreferredThirdPersonDistance` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getFocalTransitionSpeed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFocalTransitionSpeed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.instantTransition` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getCollisionType` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | bity Camera/VisualOnly – warstwy kamery portu; bity fizyczne bez wpływu |
| `camera.setCollisionType` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | jak getCollisionType |
| `camera.getBaseFieldOfView` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getFieldOfView` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFieldOfView` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getBaseViewDistance` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getViewDistance` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setViewDistance` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getViewTransform` | funkcja | zaimplementowane | godot/tests/test_lua_controls.gd |  |
| `camera.viewportToWorldVector` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.worldToViewportVector` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |

## `openmw.content`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `content.RANGE` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.activators` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ActivatorContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.books` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.BookContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.doors` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.DoorContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.enchantments` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.EnchantmentContent.TYPE` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.EnchantmentContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.gameSettings` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.GMSTContent.getFallbacks` | funkcja | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.GMSTContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.globals` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.GlobalContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ingredients` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.IngredientContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.lights` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.LightContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.magicEffects` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.MagicEffectContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.miscs` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.MiscContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.potions` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.PotionContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.probes` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ProbeContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.spells` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.SpellContent.TYPE` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.SpellContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.statics` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.StaticContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.sounds` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.SoundContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |

## `openmw.core`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `core.API_REVISION` | pole | zgodne | tools/lua_compare/cases/api11b.json | 129 (OpenMW 0.51.0) |
| `core.quit` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.sendGlobalEvent` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getSimulationTime` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getSimulationTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.getGameTime` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getGameTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.isWorldPaused` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getRealTime` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.getRealFrameDuration` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getGMST` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/api11b.json | rekordy GMST + domyślne z esmfallbacks.lua |
| `core.getGameDifficulty` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.l10n` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua/l10n.cpp, components/l10n (ICU 70.1 z filtrem danych OpenMW); GMST z rekordów, fallbacków i esmfallbacks.lua |
| `core.contentFiles` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles.list` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles.indexOf` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles.has` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getFormId` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.GameObject` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.id` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.contentFile` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.enabled` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.position` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.scale` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.rotation` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.startingCell` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.startingPosition` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.startingRotation` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.owner` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.cell` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.parentContainer` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.type` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.count` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.recordId` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.globalVariable` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.ObjectOwner` | typ | brak |  |  |
| `core.ObjectOwner.recordId` | pole | brak |  |  |
| `core.ObjectOwner.factionId` | pole | brak |  |  |
| `core.ObjectOwner.factionRank` | pole | brak |  |  |
| `core.GameObject.isValid` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.sendEvent` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.activateBy` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.addScript` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.hasScript` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.removeScript` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.setScale` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.teleport` | funkcja | częściowe | godot/tests/test_lua_lifecycle.gd | w komórce i gracza między komórkami; obiekt świata do innej komórki – błąd w dzienniku |
| `core.TeleportOptions` | typ | brak |  |  |
| `core.TeleportOptions.rotation` | pole | brak |  |  |
| `core.TeleportOptions.onGround` | pole | brak |  |  |
| `core.GameObject.moveInto` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.remove` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.split` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.GameObject.getBoundingBox` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.ObjectList` | typ | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.Cell` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Cell.name` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.displayName` | pole | częściowe | godot/tests/test_lua_cells.gd | bez plików .cel (lokalizacje nazw komórek) – nazwa z rekordu |
| `core.Cell.id` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Cell.region` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.isExterior` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Cell.isQuasiExterior` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.gridX` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Cell.gridY` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Cell.worldSpaceId` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Cell.hasWater` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.waterLevel` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.hasSky` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.pathGrid` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.Cell.hasTag` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.isInSameSpace` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.getAll` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.PathGrid` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGrid.getPoints` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint.autoGenerated` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint.relativePosition` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint.connections` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.ActiveSpell` | typ | brak |  |  |
| `core.ActiveSpell.name` | pole | brak |  |  |
| `core.ActiveSpell.id` | pole | brak |  |  |
| `core.ActiveSpell.item` | pole | brak |  |  |
| `core.ActiveSpell.caster` | pole | brak |  |  |
| `core.ActiveSpell.fromEquipment` | pole | brak |  |  |
| `core.ActiveSpell.temporary` | pole | brak |  |  |
| `core.ActiveSpell.affectsBaseValues` | pole | brak |  |  |
| `core.ActiveSpell.stackable` | pole | brak |  |  |
| `core.ActiveSpell.activeSpellId` | pole | brak |  |  |
| `core.ActiveSpell.effects` | pole | brak |  |  |
| `core.ActiveSpellEffect` | typ | brak |  |  |
| `core.ActiveSpellEffect.index` | pole | brak |  |  |
| `core.ActiveSpellEffect.affectedSkill` | pole | brak |  |  |
| `core.ActiveSpellEffect.affectedAttribute` | pole | brak |  |  |
| `core.ActiveSpellEffect.id` | pole | brak |  |  |
| `core.ActiveSpellEffect.name` | pole | brak |  |  |
| `core.ActiveSpellEffect.magnitudeThisFrame` | pole | brak |  |  |
| `core.ActiveSpellEffect.minMagnitude` | pole | brak |  |  |
| `core.ActiveSpellEffect.maxMagnitude` | pole | brak |  |  |
| `core.ActiveSpellEffect.duration` | pole | brak |  |  |
| `core.ActiveSpellEffect.durationLeft` | pole | brak |  |  |
| `core.Magic.ENCHANTMENT_TYPE` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.CastOnce` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.CastOnStrike` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.CastOnUse` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.ConstantEffect` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment.type` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment.autocalcFlag` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment.isAutocalc` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment.cost` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment.charge` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Enchantment.effects` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Inventory` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Inventory.countOf` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Inventory.getAll` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.Inventory.find` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Inventory.resolve` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Inventory.isResolved` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Inventory.findAll` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.land` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.Land.getHeightAt` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.Land.getTextureAt` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.magic` | pole | brak |  |  |
| `core.Magic.RANGE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.SpellRange` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellRange.Self` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellRange.Touch` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellRange.Target` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Magic.EFFECT_TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.MagicEffectId` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WaterBreathing` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SwiftSwim` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WaterWalking` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Shield` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FireShield` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.LightningShield` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrostShield` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Burden` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Feather` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Jump` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Levitate` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SlowFall` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Lock` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Open` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FireDamage` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ShockDamage` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrostDamage` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainAttribute` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainHealth` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainFatigue` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainSkill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageAttribute` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageHealth` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageFatigue` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageSkill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Poison` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToFire` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToFrost` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToShock` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToCommonDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToBlightDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToCorprusDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToPoison` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToNormalWeapons` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DisintegrateWeapon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DisintegrateArmor` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Invisibility` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Chameleon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Light` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Sanctuary` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.NightEye` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Charm` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Paralyze` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Silence` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Blind` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Sound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CalmHumanoid` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CalmCreature` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrenzyHumanoid` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrenzyCreature` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DemoralizeHumanoid` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DemoralizeCreature` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RallyHumanoid` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RallyCreature` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Dispel` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Soultrap` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Telekinesis` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Mark` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Recall` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DivineIntervention` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AlmsiviIntervention` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DetectAnimal` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DetectEnchantment` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DetectKey` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SpellAbsorption` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Reflect` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureCommonDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureBlightDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureCorprusDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CurePoison` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureParalyzation` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreAttribute` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreHealth` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreFatigue` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreSkill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyAttribute` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyHealth` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyFatigue` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifySkill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyMaximumMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbAttribute` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbHealth` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbFatigue` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbSkill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistFire` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistFrost` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistShock` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistCommonDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistBlightDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistCorprusDisease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistPoison` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistNormalWeapons` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistParalysis` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RemoveCurse` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.TurnUndead` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonScamp` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonClannfear` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonDaedroth` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonDremora` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonAncestralGhost` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonSkeletalMinion` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBonewalker` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonGreaterBonewalker` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBonelord` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonWingedTwilight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonHunger` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonGoldenSaint` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonFlameAtronach` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonFrostAtronach` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonStormAtronach` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyAttack` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CommandCreature` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CommandHumanoid` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundDagger` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundLongsword` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundMace` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundBattleAxe` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundSpear` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundLongbow` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ExtraSpell` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundCuirass` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundHelm` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundBoots` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundShield` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundGloves` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Corprus` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Vampirism` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonCenturionSphere` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SunDamage` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.StuntedMagicka` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonFabricant` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonWolf` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBear` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBonewolf` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonCreature04` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonCreature05` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Magic.SPELL_TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.SpellType` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellType.Spell` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellType.Ability` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellType.Blight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellType.Disease` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellType.Curse` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.SpellType.Power` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Magic.spells` | pole | zgodne | godot/tests/test_lua_content.gd |  |
| `core.Spells.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `core.Spells.recordId.` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Magic.effects` | pole | zgodne | godot/tests/test_lua_content.gd |  |
| `core.Effects.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Magic.enchantments` | pole | zgodne | godot/tests/test_lua_content.gd |  |
| `core.Enchantments.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `core.Enchantments.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.type` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.cost` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.effects` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.alwaysSucceedFlag` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.starterSpellFlag` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.autocalcFlag` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.Spell.isAutocalc` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.icon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.description` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.school` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.baseCost` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.color` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.harmful` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.continuousVfx` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasDuration` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasMagnitude` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.isAppliedOnce` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.casterLinked` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.nonRecastable` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.particle` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.castStatic` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hitStatic` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.areaStatic` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.bolt` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.castSound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hitSound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.areaSound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.boltSound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasAttribute` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasSkill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.onSelf` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.onTouch` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.onTarget` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.unreflectable` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.allowsSpellmaking` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.allowsEnchanting` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.negativeLight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.speed` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.effect` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.affectedSkill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.affectedAttribute` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.range` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.area` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.magnitudeMin` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.magnitudeMax` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.duration` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.index` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua (magictypebindings.cpp) |
| `core.ActiveEffect` | typ | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.affectedSkill` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.affectedAttribute` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.id` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.name` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.magnitude` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.magnitudeBase` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.magnitudeModifier` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.sound` | pole | brak |  |  |
| `core.Sound.isEnabled` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.isEnabled`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.playSound3d` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.playSound3d`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.playSoundFile3d` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.playSoundFile3d`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.stopSound3d` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.stopSound3d`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.stopSoundFile3d` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.stopSoundFile3d`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.isSoundPlaying` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.isSoundPlaying`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.isSoundFilePlaying` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.isSoundFilePlaying`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.say` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.say`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.stopSay` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.stopSay`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.Sound.isSayActive` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.isSayActive`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.SoundRecord` | typ | brak |  |  |
| `core.SoundRecord.id` | pole | brak |  |  |
| `core.SoundRecord.fileName` | pole | brak |  |  |
| `core.SoundRecord.volume` | pole | brak |  |  |
| `core.SoundRecord.minRange` | pole | brak |  |  |
| `core.SoundRecord.maxRange` | pole | brak |  |  |
| `core.Sound.recordId.` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd | = `core.sound.recordId.`; dźwięki 3D na obiektach (MWAudio.play_on); bez core.sound.records |
| `core.stats` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `core.Stats.Attribute` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Attribute` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Attribute.records` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute.records`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Attribute.record` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute.record`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Stats.Skill` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Skill` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Skill.records` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill.records`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Skill.record` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill.record`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.AttributeRecord` | typ | brak |  |  |
| `core.AttributeRecord.id` | pole | brak |  |  |
| `core.AttributeRecord.name` | pole | brak |  |  |
| `core.AttributeRecord.description` | pole | brak |  |  |
| `core.AttributeRecord.icon` | pole | brak |  |  |
| `core.SkillRecord` | typ | brak |  |  |
| `core.SkillRecord.id` | pole | brak |  |  |
| `core.SkillRecord.name` | pole | brak |  |  |
| `core.SkillRecord.description` | pole | brak |  |  |
| `core.SkillRecord.icon` | pole | brak |  |  |
| `core.SkillRecord.specialization` | pole | brak |  |  |
| `core.SkillRecord.school` | pole | brak |  |  |
| `core.SkillRecord.attribute` | pole | brak |  |  |
| `core.SkillRecord.skillGain` | pole | brak |  |  |
| `core.MagicSchoolData` | typ | brak |  |  |
| `core.MagicSchoolData.name` | pole | brak |  |  |
| `core.MagicSchoolData.areaSound` | pole | brak |  |  |
| `core.MagicSchoolData.boltSound` | pole | brak |  |  |
| `core.MagicSchoolData.castSound` | pole | brak |  |  |
| `core.MagicSchoolData.failureSound` | pole | brak |  |  |
| `core.MagicSchoolData.hitSound` | pole | brak |  |  |
| `core.dialogue` | pole | zgodne | tools/lua_compare/cases/constants.json | core.dialogue: magazyny DIAL wg typu, rekordy, INFO i warunki (dane z dialogue.json konwertera) |
| `core.Dialogue.journal` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.Dialogue.topic` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.Dialogue.voice` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.Dialogue.greeting` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.Dialogue.persuasion` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecords.records` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecord` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecord.id` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecord.name` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecord.questName` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecord.infos` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.id` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.text` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.questStage` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.isQuestFinished` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.isQuestRestart` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.isQuestName` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterActorFaction` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterActorId` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterActorRace` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterActorClass` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterActorFactionRank` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterPlayerCell` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterActorDisposition` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterActorGender` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterPlayerFaction` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.filterPlayerFactionRank` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.sound` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.resultScript` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueRecordInfo.conditions` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueInfoCondition` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueInfoCondition.operator` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueInfoCondition.type` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueInfoCondition.value` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueInfoCondition.recordId` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueInfoCondition.variableName` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueInfoCondition.cellName` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.Dialogue.CONDITION_OPERATOR` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionOperator` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionOperator.Equal` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionOperator.NotEqual` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionOperator.Greater` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionOperator.GreaterEqual` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionOperator.Less` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionOperator.LessEqual` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.Dialogue.CONDITION_TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.FacReactionLowest` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.FacReactionHighest` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.RankRequirement` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Reputation` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.HealthPercent` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcReputation` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcLevel` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcHealthPercent` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcMagicka` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcFatigue` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcStrength` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcBlock` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcArmorer` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcMediumArmor` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcHeavyArmor` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcBluntWeapon` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcLongBlade` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcAxe` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcSpear` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcAthletics` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcEnchant` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcDestruction` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcAlteration` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcIllusion` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcConjuration` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcMysticism` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcRestoration` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcAlchemy` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcUnarmored` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcSecurity` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcSneak` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcAcrobatics` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcLightArmor` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcShortBlade` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcMarksman` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcMercantile` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcSpeechcraft` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcHandToHand` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcGender` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcExpelled` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcCommonDisease` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcBlightDisease` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcClothingModifier` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcCrimeLevel` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.SameGender` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.SameRace` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.SameFaction` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.FactionRankDifference` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Detected` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Alarmed` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Choice` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcIntelligence` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcWillpower` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcAgility` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcSpeed` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcEndurance` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcPersonality` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcLuck` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcCorprus` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Weather` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcVampire` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Level` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Attacked` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.TalkedToPc` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcHealth` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.CreatureTarget` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.FriendHit` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Fight` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Hello` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Alarm` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Flee` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.ShouldAttack` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Werewolf` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.PcWerewolfKills` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Global` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Local` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Journal` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Item` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.Dead` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.NotId` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.NotFaction` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.NotClass` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.NotRace` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.NotCell` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.DialogueConditionType.NotLocal` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.regions` | pole | brak |  |  |
| `core.Regions.records` | pole | brak |  |  |
| `core.RegionRecord` | typ | brak |  |  |
| `core.RegionRecord.id` | pole | brak |  |  |
| `core.RegionRecord.name` | pole | brak |  |  |
| `core.RegionRecord.mapColor` | pole | brak |  |  |
| `core.RegionRecord.sleepList` | pole | brak |  |  |
| `core.RegionRecord.sounds` | pole | brak |  |  |
| `core.RegionRecord.weatherProbabilities` | pole | brak |  |  |
| `core.RegionSoundRef` | typ | brak |  |  |
| `core.RegionSoundRef.soundId` | pole | brak |  |  |
| `core.RegionSoundRef.chance` | pole | brak |  |  |
| `core.factions` | pole | brak |  |  |
| `core.Factions.records` | pole | brak |  |  |
| `core.FactionRecord` | typ | brak |  |  |
| `core.FactionRecord.id` | pole | brak |  |  |
| `core.FactionRecord.name` | pole | brak |  |  |
| `core.FactionRecord.ranks` | pole | brak |  |  |
| `core.FactionRecord.#number>` | pole | brak |  |  |
| `core.FactionRecord.attributes` | pole | brak |  |  |
| `core.FactionRecord.skills` | pole | brak |  |  |
| `core.FactionRecord.hidden` | pole | brak |  |  |
| `core.FactionRank` | typ | brak |  |  |
| `core.FactionRank.name` | pole | brak |  |  |
| `core.FactionRank.attributeValues` | pole | brak |  |  |
| `core.FactionRank.primarySkillValue` | pole | brak |  |  |
| `core.FactionRank.favouredSkillValue` | pole | brak |  |  |
| `core.FactionRank.factionReputation` | pole | brak |  |  |
| `core.FactionRank.factionReaction` | pole | brak |  |  |
| `core.mwscripts` | pole | brak |  |  |
| `core.MWScripts.records` | pole | brak |  |  |
| `core.MWScriptRecord` | typ | brak |  |  |
| `core.MWScriptRecord.id` | pole | brak |  |  |
| `core.MWScriptRecord.text` | pole | brak |  |  |
| `core.weather` | pole | brak |  |  |
| `core.Weather.recordId.` | pole | brak |  |  |
| `core.Weather.getCurrent` | funkcja | brak |  |  |
| `core.Weather.getNext` | funkcja | brak |  |  |
| `core.Weather.getTransition` | funkcja | brak |  |  |
| `core.Weather.changeWeather` | funkcja | brak |  |  |
| `core.Weather.getCurrentSunLightDirection` | funkcja | brak |  |  |
| `core.Weather.getCurrentSunVisibility` | funkcja | brak |  |  |
| `core.Weather.getCurrentSunPercentage` | funkcja | brak |  |  |
| `core.Weather.getCurrentWindSpeed` | funkcja | brak |  |  |
| `core.Weather.getCurrentStormDirection` | funkcja | brak |  |  |
| `core.WeatherRecord` | typ | brak |  |  |
| `core.WeatherRecord.recordId` | pole | brak |  |  |
| `core.WeatherRecord.scriptId` | pole | brak |  |  |
| `core.WeatherRecord.name` | pole | brak |  |  |
| `core.WeatherRecord.windSpeed` | pole | brak |  |  |
| `core.WeatherRecord.cloudSpeed` | pole | brak |  |  |
| `core.WeatherRecord.cloudTexture` | pole | brak |  |  |
| `core.WeatherRecord.cloudsMaximumPercent` | pole | brak |  |  |
| `core.WeatherRecord.isStorm` | pole | brak |  |  |
| `core.WeatherRecord.stormDirection` | pole | brak |  |  |
| `core.WeatherRecord.glareView` | pole | brak |  |  |
| `core.WeatherRecord.rainSpeed` | pole | brak |  |  |
| `core.WeatherRecord.rainEntranceSpeed` | pole | brak |  |  |
| `core.WeatherRecord.rainEffect` | pole | brak |  |  |
| `core.WeatherRecord.rainMaxRaindrops` | pole | brak |  |  |
| `core.WeatherRecord.rainDiameter` | pole | brak |  |  |
| `core.WeatherRecord.rainMaxHeight` | pole | brak |  |  |
| `core.WeatherRecord.rainMinHeight` | pole | brak |  |  |
| `core.WeatherRecord.rainLoopSoundID` | pole | brak |  |  |
| `core.WeatherRecord.thunderSoundID` | pole | brak |  |  |
| `core.WeatherRecord.ambientLoopSoundID` | pole | brak |  |  |
| `core.WeatherRecord.particleEffect` | pole | brak |  |  |
| `core.WeatherRecord.distantLandFogFactor` | pole | brak |  |  |
| `core.WeatherRecord.distantLandFogOffset` | pole | brak |  |  |
| `core.WeatherRecord.sunDiscSunsetColor` | pole | brak |  |  |
| `core.WeatherRecord.landFogDepth` | pole | brak |  |  |
| `core.WeatherRecord.skyColor` | pole | brak |  |  |
| `core.WeatherRecord.ambientColor` | pole | brak |  |  |
| `core.WeatherRecord.fogColor` | pole | brak |  |  |
| `core.WeatherRecord.sunColor` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorFloat` | typ | brak |  |  |
| `core.TimeOfDayInterpolatorFloat.sunrise` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorFloat.sunset` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorFloat.day` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorFloat.night` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorColor` | typ | brak |  |  |
| `core.TimeOfDayInterpolatorColor.sunrise` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorColor.sunset` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorColor.day` | pole | brak |  |  |
| `core.TimeOfDayInterpolatorColor.night` | pole | brak |  |  |

## `openmw.debug`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `debug.RENDER_MODE` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.CollisionDebug` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.Wireframe` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.Pathgrid` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.Water` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.Scene` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.NavMesh` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.ActorsPaths` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.RENDER_MODE.RecastMesh` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.Debug.RENDER_MODE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.Debug.toggleRenderMode` | funkcja | brak |  |  |
| `debug.Debug.toggleGodMode` | funkcja | brak |  |  |
| `debug.Debug.isGodMode` | funkcja | brak |  |  |
| `debug.Debug.toggleAI` | funkcja | brak |  |  |
| `debug.Debug.isAIEnabled` | funkcja | brak |  |  |
| `debug.Debug.toggleCollision` | funkcja | brak |  |  |
| `debug.Debug.isCollisionEnabled` | funkcja | brak |  |  |
| `debug.Debug.toggleMWScript` | funkcja | brak |  |  |
| `debug.Debug.isMWScriptEnabled` | funkcja | brak |  |  |
| `debug.Debug.reloadLua` | funkcja | brak |  |  |
| `debug.NAV_MESH_RENDER_MODE` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.NAV_MESH_RENDER_MODE.AreaType` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.NAV_MESH_RENDER_MODE.UpdateFrequency` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.Debug.NAV_MESH_RENDER_MODE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.Debug.setNavMeshRenderMode` | funkcja | częściowe | tools/lua_compare/cases/constants.json | wartość zapamiętywana; port nie rysuje trybu NavMesh |
| `debug.Debug.setShaderHotReloadEnabled` | funkcja | brak |  |  |
| `debug.Debug.triggerShaderReload` | funkcja | brak |  |  |

## `openmw.input`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `input.isIdle` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isActionPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isKeyPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isControllerButtonPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isShiftPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isCtrlPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isAltPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isSuperPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isMouseButtonPressed` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getMouseMoveX` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getMouseMoveY` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getAxisValue` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getKeyName` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.getControlSwitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.setControlSwitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.ControlSwitch` | typ | zgodne | tools/lua_compare/cases/constants.json | = `input.CONTROL_SWITCH.move` |
| `input.CONTROL_SWITCH` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROL_SWITCH.move` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROL_SWITCH.attack` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROL_SWITCH.jump` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROL_SWITCH.direction` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROL_SWITCH.magic` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROL_SWITCH.view` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROL_SWITCH.time` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.ACTION` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.GameMenu` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Screenshot` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Inventory` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Console` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.MoveLeft` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.MoveRight` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.MoveForward` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.MoveBackward` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Activate` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Use` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Jump` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.AutoMove` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Journal` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Run` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.CycleSpellLeft` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.CycleSpellRight` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.CycleWeaponLeft` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.CycleWeaponRight` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.AlwaysRun` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.Sneak` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickSave` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickLoad` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickMenu` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.ToggleWeapon` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.ToggleSpell` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.TogglePOV` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey1` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey2` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey3` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey4` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey5` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey6` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey7` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey8` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey9` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKey10` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.QuickKeysMenu` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.ToggleHUD` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.ToggleDebug` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.ZoomIn` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.ZoomOut` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.ACTION.TogglePostProcessorHUD` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.CONTROLLER_BUTTON` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.A` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.B` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.X` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Y` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Back` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Guide` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Start` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.LeftStick` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.RightStick` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.LeftShoulder` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.RightShoulder` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.DPadUp` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.DPadDown` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.DPadLeft` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.DPadRight` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Misc1` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Paddle1` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Paddle2` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Paddle3` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Paddle4` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_BUTTON.Touchpad` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_AXIS` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_AXIS.1)` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.CONTROLLER_AXIS.menu)` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KeyCode` | typ | zgodne | godot/tests/test_lua_builtin.gd | = `input.KeyboardEvent.code.`; KeyEvent (SDL_Keysym): code/symbol/withShift… z klawiszy Godota (MWSdlKeys) |
| `input.KEY` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._0` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._1` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._2` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._3` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._4` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._5` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._6` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._7` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._8` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY._9` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_0` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_1` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_2` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_3` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_4` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_5` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_6` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_7` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_8` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_9` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_Divide` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_Enter` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_Minus` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_Multiply` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_Delete` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NP_Plus` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F1` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F2` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F3` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F4` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F5` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F6` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F7` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F8` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F9` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F10` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F11` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F12` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.A` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.B` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.C` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.D` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.E` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.F` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.G` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.H` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.I` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.J` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.K` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.L` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.M` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.N` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.O` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.P` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Q` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.R` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.S` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.T` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.U` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.V` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.W` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.X` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Y` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Z` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.LeftArrow` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.RightArrow` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.UpArrow` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.DownArrow` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.LeftAlt` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.LeftCtrl` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.LeftBracket` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.LeftSuper` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.LeftShift` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.RightAlt` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.RightCtrl` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.RightBracket` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.RightSuper` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.RightShift` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Apostrophe` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.BackSlash` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Backspace` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.CapsLock` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Comma` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Delete` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.End` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Enter` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Equals` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Escape` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Home` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Insert` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Minus` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.NumLock` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.PageDown` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.PageUp` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Pause` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Period` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.PrintScreen` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.ScrollLock` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Semicolon` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Slash` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Space` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KEY.Tab` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `input.KeyboardEvent` | typ | zgodne | godot/tests/test_lua_builtin.gd | KeyEvent (SDL_Keysym): code/symbol/withShift… z klawiszy Godota (MWSdlKeys) |
| `input.KeyboardEvent.otherwise).` | pole | zgodne | godot/tests/test_lua_builtin.gd | KeyEvent (SDL_Keysym): code/symbol/withShift… z klawiszy Godota (MWSdlKeys) |
| `input.KeyboardEvent.code.` | pole | zgodne | godot/tests/test_lua_builtin.gd | KeyEvent (SDL_Keysym): code/symbol/withShift… z klawiszy Godota (MWSdlKeys) |
| `input.KeyboardEvent.pressed.` | pole | zgodne | godot/tests/test_lua_builtin.gd | KeyEvent (SDL_Keysym): code/symbol/withShift… z klawiszy Godota (MWSdlKeys) |
| `input.TouchEvent` | typ | brak |  |  |
| `input.TouchEvent.page).` | pole | brak |  |  |
| `input.TouchEvent.multitouch).` | pole | brak |  |  |
| `input.TouchEvent.corner),` | pole | brak |  |  |
| `input.TouchEvent.finger.` | pole | brak |  |  |
| `input.ActionType` | typ | brak |  |  |
| `input.ACTION_TYPE` | typ | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ACTION_TYPE.Boolean` | pole | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ACTION_TYPE.Number` | pole | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ACTION_TYPE.Range` | pole | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ActionInfo` | typ | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.Actioninfo.key` | pole | brak |  |  |
| `input.Actioninfo.type` | pole | brak |  |  |
| `input.Actioninfo.keys` | pole | brak |  |  |
| `input.Actioninfo.name` | pole | brak |  |  |
| `input.Actioninfo.description` | pole | brak |  |  |
| `input.Actioninfo.action` | pole | brak |  |  |
| `input.actions` | pole | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.registerAction` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.bindAction` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.registerActionHandler` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.getBooleanActionValue` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.getNumberActionValue` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.getRangeActionValue` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.TriggerInfo` | typ | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.TriggerInfo.key` | pole | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.TriggerInfo.keys` | pole | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.TriggerInfo.name` | pole | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.TriggerInfo.description` | pole | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.triggers` | pole | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.registerTrigger` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.registerTriggerHandler` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.activateTrigger` | funkcja | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |

## `openmw.interfaces`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `interfaces.Activation` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.AnimationController` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.AI` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.Camera` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.Combat` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.MWUI` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.Settings` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.UI` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.ItemUsage` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.SkillProgression` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.Crimes` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |
| `interfaces.__index` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/pcp.json | I.Settings, I.MWUI, I.UI, I.SkillProgression – oryginalne skrypty OpenMW (godot/mwlua/builtin_scripts.json); pozostałe interfejsy – skrypty zablokowane |

## `openmw.markup`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `markup.decodeYaml` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua/yamlloader.cpp (yaml-cpp w wersji OpenMW) + markupbindings z jawnym VFS |
| `markup.loadYaml` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua/yamlloader.cpp (yaml-cpp w wersji OpenMW) + markupbindings z jawnym VFS |

## `openmw.menu`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `menu.STATE` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.STATE.NoGame` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.STATE.Running` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.STATE.Ended` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getState` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.newGame` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.loadGame` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.deleteGame` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getCurrentSaveDir` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.saveGame` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.description` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.playerName` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.playerLevel` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.timePlayed` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.creationTime` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.contentFiles` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getSaves` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getAllSaves` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.quit` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |

## `openmw.nearby`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `nearby.activators` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `nearby.actors` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `nearby.containers` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `nearby.doors` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `nearby.items` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `nearby.players` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `nearby.getObjectByFormId` | funkcja | brak |  |  |
| `nearby.COLLISION_TYPE` | typ | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.World` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.Door` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.Actor` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.HeightMap` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.Projectile` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.Water` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.World+Door+Actor+HeightMap` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.World+Door+Actor+HeightMap+Projectile+Water` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.camera` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.COLLISION_TYPE.world` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | wartości MWPhysics::CollisionType; porównanie p_castray |
| `nearby.RayCastingResult` | typ | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.RayCastingResult.(true/false)` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.RayCastingResult.collision)` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.RayCastingResult.nil)` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.CastRayOptions` | typ | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.CastRayOptions.ignore` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.CastRayOptions.collisionType` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.CastRayOptions.radius` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.castRay` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/api11b.json | promień i kula (radius) przez fizykę Godota; ignore (obiekt/lista/tablica), collisionType – klasy World/Door/Actor/HeightMap/Camera/VisualOnly z węzłów portu, Water – płaszczyzna poziomu wody komórki gracza; Projectile – pociski portu nie są ciałami fizyki (nie są trafiane); radius z ignore – błąd jak OpenMW. Porównanie: chybienie z ignore, kula trafiająca kapsułę gracza (ta sama wysokość), stałe; test portu: podłoże, NPC, ignore z tablicą |
| `nearby.CastRenderingRayOptions` | typ | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/world.json | przecięcie z trójkątami widocznej geometrii (skinning CPU) |
| `nearby.CastRenderingRayOptions.ignore` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/world.json | przecięcie z trójkątami widocznej geometrii (skinning CPU) |
| `nearby.castRenderingRay` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/world.json | przecięcie z trójkątami widocznej geometrii (skinning CPU) |
| `nearby.asyncCastRenderingRay` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/world.json | przecięcie z trójkątami widocznej geometrii (skinning CPU) |
| `nearby.NAVIGATOR_FLAGS` | typ | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.area.` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.surface.` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.way.` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.files.` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE` | typ | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE.symmetric` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE.and` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE.Creatures.` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS` | typ | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.found.` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.position` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.navigation` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.available` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.from` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.imperfect` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.to` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.input` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.world` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.AgentBounds` | typ | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.AgentBounds.shapeType.` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.AgentBounds.halfExtents.` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.AreaCosts` | typ | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.AreaCosts.1).` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.AreaCosts.@{#NAVIGATOR_FLAGS.OpenDoor}` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.AreaCosts.@{#NAVIGATOR_FLAGS.UsePathgrid}` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FindPathOptions` | typ | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.FindPathOptions.use.` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.FindPathOptions.@{#NAVIGATOR_FLAGS}` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FindPathOptions.area.` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.FindPathOptions.allowed` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.FindPathOptions.possible.` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.NavMeshOptions` | typ | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.NavMeshOptions.use.` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.NavMeshOptions.@{#NAVIGATOR_FLAGS}` | pole | zaimplementowane | godot/tests/test_lua_ai.gd | wartości DetourNavigator |
| `nearby.FindNearestNavMeshPositionOptions` | typ | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.NavMeshOptions.around` | pole | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.findPath` | funkcja | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.findRandomPointAroundCircle` | funkcja | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.castNavigationRay` | funkcja | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |
| `nearby.findNearestNavMeshPosition` | funkcja | częściowe | godot/tests/test_lua_ai.gd | siatka portu (NavigationServer3D, jeden rozmiar agenta); agentBounds, areaCosts i UsePathgrid pomijane; castNavigationRay – ruch po powierzchni krokami siatki |

## `openmw.postprocessing`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `postprocessing.Shader` | typ | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.name` | pole | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.description` | pole | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.author` | pole | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.version` | pole | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.load` | funkcja | częściowe | godot/tests/test_lua_console.gd | port nie ma potoku post-processingu OpenMW: łańcuch pusty, load – błąd jak dla nieznalezionego shadera |
| `postprocessing.getChain` | funkcja | częściowe | godot/tests/test_lua_console.gd | port nie ma potoku post-processingu OpenMW: łańcuch pusty, load – błąd jak dla nieznalezionego shadera |
| `postprocessing.Shader.enable` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.disable` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.isEnabled` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setBool` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setInt` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setFloat` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setVector2` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setVector3` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setVector4` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setIntArray` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setFloatArray` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setVector2Array` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setVector3Array` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |
| `postprocessing.Shader.setVector4Array` | funkcja | zaimplementowane | godot/tests/test_lua_postfx.gd | techniki .omwfx na kompozytorze (shadery obliczeniowe); bez bloków vertex/compute i blend |

## `openmw.self`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `self.Self.isActive` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `self.Self.object` | pole | brak |  |  |
| `self.Self.controls` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ATTACK_TYPE` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `self.ATTACK_TYPE.NoAttack` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `self.ATTACK_TYPE.Any` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `self.ATTACK_TYPE.Chop` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `self.ATTACK_TYPE.Slash` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `self.ATTACK_TYPE.Thrust` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `self.ActorControls` | typ | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ActorControls.backward` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ActorControls.left` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ActorControls.up` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ActorControls.walk` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ActorControls.sneak` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ActorControls.jump` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.ActorControls.instead.` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
| `self.Self.enableAI` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |

## `openmw.storage`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `storage.LIFE_TIME` | pole | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.LifeTime` | typ | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.LifeTime.Persistent` | pole | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.LifeTime.GameSession` | pole | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.LifeTime.Temporary` | pole | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.globalSection` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.playerSection` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.allGlobalSections` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.allPlayerSections` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection` | typ | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.get` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.getCopy` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.subscribe` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.asTable` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.reset` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.removeOnExit` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.setLifeTime` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |
| `storage.StorageSection.set` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | components/lua/storage.cpp bez zmian; global_storage.bin / player_storage.bin w katalogu nad zapisami, zapis przy wyjściu |

## `openmw.types`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `types.Actor` | pole | brak |  |  |
| `types.Actor.getEncumbrance` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getCapacity` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getBarterGold` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.setBarterGold` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.isDead` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Actor.isDeathFinished` | funkcja | zaimplementowane | godot/tests/test_lua_lifecycle.gd | koniec animacji śmierci (notifyDied) |
| `types.Actor.getPathfindingAgentBounds` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/world.json |  |
| `types.Actor.isInActorsProcessingRange` | funkcja | zaimplementowane | godot/tests/test_lua_ai.gd | odległość od gracza ≤ zasięg przetwarzania aktorów (MWAi.processing_range) |
| `types.Actor.objectIsInstance` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.Actor.inventory` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.EQUIPMENT_SLOT` | typ | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | = `types.Actor.EQUIPMENT_SLOT` |
| `types.EQUIPMENT_SLOT.Helmet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Helmet` |
| `types.EQUIPMENT_SLOT.Cuirass` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Cuirass` |
| `types.EQUIPMENT_SLOT.Greaves` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Greaves` |
| `types.EQUIPMENT_SLOT.LeftPauldron` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.LeftPauldron` |
| `types.EQUIPMENT_SLOT.RightPauldron` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.RightPauldron` |
| `types.EQUIPMENT_SLOT.LeftGauntlet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.LeftGauntlet` |
| `types.EQUIPMENT_SLOT.RightGauntlet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.RightGauntlet` |
| `types.EQUIPMENT_SLOT.Boots` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Boots` |
| `types.EQUIPMENT_SLOT.Shirt` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Shirt` |
| `types.EQUIPMENT_SLOT.Pants` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Pants` |
| `types.EQUIPMENT_SLOT.Skirt` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Skirt` |
| `types.EQUIPMENT_SLOT.Robe` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Robe` |
| `types.EQUIPMENT_SLOT.LeftRing` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.LeftRing` |
| `types.EQUIPMENT_SLOT.RightRing` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.RightRing` |
| `types.EQUIPMENT_SLOT.Amulet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Amulet` |
| `types.EQUIPMENT_SLOT.Belt` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Belt` |
| `types.EQUIPMENT_SLOT.CarriedRight` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.CarriedRight` |
| `types.EQUIPMENT_SLOT.CarriedLeft` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.CarriedLeft` |
| `types.EQUIPMENT_SLOT.Ammunition` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.EQUIPMENT_SLOT.Ammunition` |
| `types.Actor.EQUIPMENT_SLOT` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.STANCE` | typ | częściowe |  | = `types.Actor.STANCE`; zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.STANCE.Nothing` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.STANCE.Nothing` |
| `types.STANCE.Weapon` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.STANCE.Weapon` |
| `types.STANCE.Spell` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.STANCE.Spell` |
| `types.Actor.STANCE` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Actor.canMove` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd | martwy / sparaliżowany → false |
| `types.Actor.getRunSpeed` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getWalkSpeed` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getCurrentSpeed` | funkcja | częściowe | tools/lua_compare/cases/actortypes.json | prędkość pozioma z fizyki portu (OpenMW: ustawienie ruchu); w porównaniu tylko 0 dla stojącego gracza |
| `types.Actor.isOnGround` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.isSwimming` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getStance` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.Actor.setStance` | funkcja | zaimplementowane | godot/tests/test_lua_controls.gd |  |
| `types.Actor.hasEquipped` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.EquipmentTable` | typ | brak |  |  |
| `types.Actor.getEquipment` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.Actor.setEquipment` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.Actor.getSelectedSpell` | funkcja | brak |  |  |
| `types.Actor.setSelectedSpell` | funkcja | brak |  |  |
| `types.Actor.clearSelectedCastable` | funkcja | brak |  |  |
| `types.Actor.getSelectedEnchantedItem` | funkcja | brak |  |  |
| `types.Actor.setSelectedEnchantedItem` | funkcja | brak |  |  |
| `types.Actor.activeEffects` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects` | typ | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.getEffect` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.remove` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.set` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.modify` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.Actor.activeSpells` | funkcja | brak |  |  |
| `types.ActorActiveSpells` | typ | brak |  |  |
| `types.ActorActiveSpells.isSpellActive` | funkcja | brak |  |  |
| `types.ActorActiveSpells.remove` | funkcja | brak |  |  |
| `types.ActorActiveSpells.add` | funkcja | brak |  |  |
| `types.Actor.spells` | funkcja | brak |  |  |
| `types.ActorSpells` | typ | brak |  |  |
| `types.ActorSpells.add` | funkcja | brak |  |  |
| `types.ActorSpells.remove` | funkcja | brak |  |  |
| `types.ActorSpells.clear` | funkcja | brak |  |  |
| `types.ActorSpells.canUsePower` | funkcja | brak |  |  |
| `types.SkillIncreasesForAttributeStats` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.agility` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.endurance` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.intelligence` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.luck` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.personality` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.speed` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.strength` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForAttributeStats.willpower` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForSpecializationStats` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForSpecializationStats.combat` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForSpecializationStats.magic` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.SkillIncreasesForSpecializationStats.stealth` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `types.LevelStat` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (pamięć podręczna self, StatUpdateAction, porównanie api11b); NPC – odczyt z rekordu, zapis nie zmienia mechaniki portu |
| `types.LevelStat.current` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (pamięć podręczna self, StatUpdateAction, porównanie api11b); NPC – odczyt z rekordu, zapis nie zmienia mechaniki portu |
| `types.LevelStat.progress` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (pamięć podręczna self, StatUpdateAction, porównanie api11b); NPC – odczyt z rekordu, zapis nie zmienia mechaniki portu |
| `types.LevelStat.skillIncreasesForAttribute` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (pamięć podręczna self, StatUpdateAction, porównanie api11b); NPC – odczyt z rekordu, zapis nie zmienia mechaniki portu |
| `types.LevelStat.skillIncreasesForSpecialization` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (pamięć podręczna self, StatUpdateAction, porównanie api11b); NPC – odczyt z rekordu, zapis nie zmienia mechaniki portu |
| `types.DynamicStat` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.DynamicStat.base` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.DynamicStat.current` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.DynamicStat.modifier` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.AttributeStat` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStat.base` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStat.damage` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStat.modified` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStat.modifier` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStat` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStat.base` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStat.damage` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStat.modified` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStat.modifier` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStat.progress` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AIStat` | typ | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AIStat.base` | pole | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AIStat.modifier` | pole | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AIStat.modified` | pole | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.ReputationStat` | typ | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.ReputationStat.current` | pole | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.DynamicStats` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.DynamicStats.health` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.DynamicStats.magicka` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.DynamicStats.fatigue` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | gracz – base/current/modifier; NPC – bieżące zdrowie z walki portu, reszta z rekordu |
| `types.AIStats` | typ | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AIStats.alarm` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AIStats.fight` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AIStats.flee` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AIStats.hello` | funkcja | częściowe | godot/tests/test_lua_builtin.gd | wartości z rekordu; zapis nie wpływa na AI portu |
| `types.AttributeStats` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.strength` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.intelligence` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.willpower` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.agility` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.speed` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.endurance` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.personality` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.AttributeStats.luck` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.block` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.armorer` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.mediumarmor` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.heavyarmor` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.bluntweapon` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.longblade` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.axe` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.spear` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.athletics` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.enchant` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.destruction` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.alteration` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.illusion` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.conjuration` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.mysticism` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.restoration` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.alchemy` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.unarmored` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.security` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.sneak` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.acrobatics` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.lightarmor` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.shortblade` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.marksman` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.mercantile` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.speechcraft` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.SkillStats.handtohand` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | gracz – zgodne (base/progress/modifier/damage, porównanie api11b); NPC – odczyt z rekordu, zapis poza bieżącym zdrowiem nie zmienia mechaniki portu |
| `types.ActorStats` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.ActorStats.dynamic` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.ActorStats.attributes` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.ActorStats.ai` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.ActorStats.level` | funkcja | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.Actor.stats` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.NpcStats` | typ | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.NpcStats.skills` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.NpcStats.reputation` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.Item` | pole | brak |  |  |
| `types.Item.objectIsInstance` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Item.getEnchantmentCharge` | funkcja | brak |  |  |
| `types.Item.isRestocking` | funkcja | brak |  |  |
| `types.Item.setEnchantmentCharge` | funkcja | brak |  |  |
| `types.Item.isCarriable` | funkcja | brak |  |  |
| `types.Item.itemData` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData` | typ | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData.condition` | pole | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData.enchantmentCharge` | pole | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData.soul` | pole | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.Creature` | pole | brak |  |  |
| `types.Creature.baseType` | pole | częściowe |  |  |
| `types.Creature.createRecordDraft` | funkcja | brak |  |  |
| `types.Creature.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Creature.objectIsInstance` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.CreatureTYPE` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE` |
| `types.CreatureTYPE.Creatures` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Creatures` |
| `types.CreatureTYPE.Daedra` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Daedra` |
| `types.CreatureTYPE.Undead` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Undead` |
| `types.CreatureTYPE.Humanoid` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Humanoid` |
| `types.Creature.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Creature.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.CreatureAttack` | typ | brak |  |  |
| `types.CreatureAttack.minDamage` | pole | brak |  |  |
| `types.CreatureAttack.maxDamage` | pole | brak |  |  |
| `types.CreatureRecord` | typ | brak |  |  |
| `types.CreatureRecord.id` | pole | brak |  |  |
| `types.CreatureRecord.name` | pole | brak |  |  |
| `types.CreatureRecord.baseCreature` | pole | brak |  |  |
| `types.CreatureRecord.model` | pole | brak |  |  |
| `types.CreatureRecord.mwscript` | pole | brak |  |  |
| `types.CreatureRecord.soulValue` | pole | brak |  |  |
| `types.CreatureRecord.type` | pole | brak |  |  |
| `types.CreatureRecord.baseGold` | pole | brak |  |  |
| `types.CreatureRecord.combatSkill` | pole | brak |  |  |
| `types.CreatureRecord.magicSkill` | pole | brak |  |  |
| `types.CreatureRecord.stealthSkill` | pole | brak |  |  |
| `types.CreatureRecord.attack` | pole | brak |  |  |
| `types.CreatureRecord.#boolean>` | pole | brak |  |  |
| `types.CreatureRecord.travelDestinations` | pole | brak |  |  |
| `types.CreatureRecord.canFly` | pole | brak |  |  |
| `types.CreatureRecord.canSwim` | pole | brak |  |  |
| `types.CreatureRecord.canWalk` | pole | brak |  |  |
| `types.CreatureRecord.canUseWeapons` | pole | brak |  |  |
| `types.CreatureRecord.isBiped` | pole | brak |  |  |
| `types.CreatureRecord.isAutocalc` | pole | brak |  |  |
| `types.CreatureRecord.primaryFaction` | pole | brak |  |  |
| `types.CreatureRecord.primaryFactionRank` | pole | brak |  |  |
| `types.CreatureRecord.isEssential` | pole | brak |  |  |
| `types.CreatureRecord.isRespawning` | pole | brak |  |  |
| `types.CreatureRecord.bloodType` | pole | brak |  |  |
| `types.NPC` | pole | brak |  |  |
| `types.NPC.baseType` | pole | brak |  |  |
| `types.NPC.stats` | pole | częściowe | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | jak typy statystyk |
| `types.NPC.createRecordDraft` | funkcja | brak |  |  |
| `types.NPC.records` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.NPC.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.NPC.getFactions` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.NPC.getFactionRank` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.NPC.setFactionRank` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.modifyFactionRank` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.joinFaction` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.leaveFaction` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.getFactionReputation` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json | frakcje gracza i frakcja główna NPC (stan dialogów portu); reputacja/wydalenie NPC innych niż gracz – nie przechowywane (0/false) |
| `types.NPC.setFactionReputation` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json | frakcje gracza i frakcja główna NPC (stan dialogów portu); reputacja/wydalenie NPC innych niż gracz – nie przechowywane (0/false) |
| `types.NPC.modifyFactionReputation` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json | frakcje gracza i frakcja główna NPC (stan dialogów portu); reputacja/wydalenie NPC innych niż gracz – nie przechowywane (0/false) |
| `types.NPC.expel` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json | frakcje gracza i frakcja główna NPC (stan dialogów portu); reputacja/wydalenie NPC innych niż gracz – nie przechowywane (0/false) |
| `types.NPC.clearExpelled` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json | frakcje gracza i frakcja główna NPC (stan dialogów portu); reputacja/wydalenie NPC innych niż gracz – nie przechowywane (0/false) |
| `types.NPC.isExpelled` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json | frakcje gracza i frakcja główna NPC (stan dialogów portu); reputacja/wydalenie NPC innych niż gracz – nie przechowywane (0/false) |
| `types.NPC.getDisposition` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.getBaseDisposition` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.setBaseDisposition` | funkcja | zaimplementowane | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.modifyBaseDisposition` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.classes` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | id, name, attributes, majorSkills, minorSkills, specialization, isPlayable |
| `types.Classes.records` | pole | brak |  |  |
| `types.Classes.record` | funkcja | brak |  |  |
| `types.ClassRecord` | typ | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.id` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.name` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.attributes` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.majorSkills` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.minorSkills` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.description` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.isPlayable` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.specialization` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.NPC.isWerewolf` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.NPC.setWerewolf` | funkcja | zaimplementowane | godot/scripts/mw/mw_scripts.gd |  |
| `types.NPC.record` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.NPC.races` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | id, name, skills, isPlayable, isBeast, height, weight, attributes; spells – lista id |
| `types.Races.records` | pole | brak |  |  |
| `types.Races.record` | funkcja | brak |  |  |
| `types.RaceRecord` | typ | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.id` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.name` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.description` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.#number>` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.spells` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.isPlayable` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.isBeast` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.height` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.weight` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.RaceRecord.#GenderedNumber>` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.GenderedNumber` | typ | brak |  |  |
| `types.GenderedNumber.male` | pole | brak |  |  |
| `types.GenderedNumber.female` | pole | brak |  |  |
| `types.NpcRecord` | typ | brak |  |  |
| `types.NpcRecord.id` | pole | brak |  |  |
| `types.NpcRecord.name` | pole | brak |  |  |
| `types.NpcRecord.race` | pole | brak |  |  |
| `types.NpcRecord.class` | pole | brak |  |  |
| `types.NpcRecord.model` | pole | brak |  |  |
| `types.NpcRecord.mwscript` | pole | brak |  |  |
| `types.NpcRecord.hair` | pole | brak |  |  |
| `types.NpcRecord.head` | pole | brak |  |  |
| `types.NpcRecord.baseGold` | pole | brak |  |  |
| `types.NpcRecord.baseDisposition` | pole | brak |  |  |
| `types.NpcRecord.isMale` | pole | brak |  |  |
| `types.NpcRecord.#boolean>` | pole | brak |  |  |
| `types.NpcRecord.travelDestinations` | pole | brak |  |  |
| `types.NpcRecord.isEssential` | pole | brak |  |  |
| `types.NpcRecord.isRespawning` | pole | brak |  |  |
| `types.NpcRecord.isAutocalc` | pole | brak |  |  |
| `types.NpcRecord.bloodType` | pole | brak |  |  |
| `types.TravelDestination` | typ | brak |  |  |
| `types.TravelDestination.cellId` | pole | brak |  |  |
| `types.TravelDestination.position` | pole | brak |  |  |
| `types.TravelDestination.rotation` | pole | brak |  |  |
| `types.Player` | pole | częściowe | godot/tests/test_lua_api.gd, godot/tests/test_lua_pcp.gd | tabela typu; funkcje – osobne wiersze |
| `types.PLAYER` | typ | częściowe | godot/tests/test_lua_api.gd, godot/tests/test_lua_pcp.gd | = `types.Player`; tabela typu; funkcje – osobne wiersze |
| `types.PLAYER.baseType` | pole | brak |  |  |
| `types.PLAYER.objectIsInstance` | funkcja | brak |  |  |
| `types.PLAYER.getCrimeLevel` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `types.Player.getCrimeLevel` |
| `types.PLAYER.setCrimeLevel` | funkcja | brak |  |  |
| `types.OFFENSE_TYPE_IDS` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE` |
| `types.OFFENSE_TYPE_IDS.Theft` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Theft` |
| `types.OFFENSE_TYPE_IDS.Assault` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Assault` |
| `types.OFFENSE_TYPE_IDS.Murder` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Murder` |
| `types.OFFENSE_TYPE_IDS.Trespassing` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Trespassing` |
| `types.OFFENSE_TYPE_IDS.SleepingInOwnedBed` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.SleepingInOwnedBed` |
| `types.OFFENSE_TYPE_IDS.Pickpocket` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Pickpocket` |
| `types.PLAYER.OFFENSE_TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE` |
| `types.PLAYER.isCharGenFinished` | funkcja | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | = `types.Player.isCharGenFinished`; CharGenState == -1 |
| `types.PLAYER.isTeleportingEnabled` | funkcja | brak |  |  |
| `types.PLAYER.setTeleportingEnabled` | funkcja | brak |  |  |
| `types.PLAYER.quests` | funkcja | brak |  |  |
| `types.PLAYER.addTopic` | funkcja | brak |  |  |
| `types.PLAYER.journal` | funkcja | brak |  |  |
| `types.PlayerJournal.journalTextEntries` | pole | brak |  |  |
| `types.PlayerJournal.topics` | pole | brak |  |  |
| `types.PlayerJournalTopic` | typ | brak |  |  |
| `types.PlayerJournalTopic.id` | pole | brak |  |  |
| `types.PlayerJournalTopic.name` | pole | brak |  |  |
| `types.PlayerJournalTopic.entries` | pole | brak |  |  |
| `types.PlayerJournalTopicEntry` | typ | brak |  |  |
| `types.PlayerJournalTopicEntry.text` | pole | brak |  |  |
| `types.PlayerJournalTopicEntry.actor` | pole | brak |  |  |
| `types.PlayerJournalTopicEntry.id` | pole | brak |  |  |
| `types.PlayerJournalTextEntry` | typ | brak |  |  |
| `types.PlayerJournalTextEntry.text` | pole | brak |  |  |
| `types.PlayerJournalTextEntry.questId` | pole | brak |  |  |
| `types.PlayerJournalTextEntry.day` | pole | brak |  |  |
| `types.PlayerJournalTextEntry.month` | pole | brak |  |  |
| `types.PlayerJournalTextEntry.dayOfMonth` | pole | brak |  |  |
| `types.PlayerJournalTextEntry.id` | pole | brak |  |  |
| `types.PLAYERQuest` | typ | brak |  |  |
| `types.PLAYERQuest.id` | pole | brak |  |  |
| `types.PLAYERQuest.stage` | pole | brak |  |  |
| `types.PLAYERQuest.started` | pole | brak |  |  |
| `types.PLAYERQuest.finished` | pole | brak |  |  |
| `types.PLAYERQuest.addJournalEntry` | funkcja | brak |  |  |
| `types.PLAYER.getControlSwitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `types.Player.getControlSwitch` |
| `types.PLAYER.setControlSwitch` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `types.Player.setControlSwitch` |
| `types.ControlSwitch` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.move` |
| `types.CONTROL_SWITCH` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd | = `types.Player.CONTROL_SWITCH` |
| `types.CONTROL_SWITCH.move` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.move` |
| `types.CONTROL_SWITCH.attack` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.attack` |
| `types.CONTROL_SWITCH.jump` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.jump` |
| `types.CONTROL_SWITCH.direction` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.direction` |
| `types.CONTROL_SWITCH.magic` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.magic` |
| `types.CONTROL_SWITCH.view` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.view` |
| `types.CONTROL_SWITCH.time` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.time` |
| `types.PLAYER.CONTROL_SWITCH` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd | = `types.Player.CONTROL_SWITCH` |
| `types.PLAYER.getBirthSign` | funkcja | brak |  |  |
| `types.PLAYER.setBirthSign` | funkcja | brak |  |  |
| `types.PLAYER.birthSigns` | pole | brak |  |  |
| `types.BirthSigns.records` | pole | brak |  |  |
| `types.BirthSigns.record` | funkcja | brak |  |  |
| `types.BirthSignRecord` | typ | brak |  |  |
| `types.BirthSignRecord.id` | pole | brak |  |  |
| `types.BirthSignRecord.name` | pole | brak |  |  |
| `types.BirthSignRecord.description` | pole | brak |  |  |
| `types.BirthSignRecord.texture` | pole | brak |  |  |
| `types.BirthSignRecord.spells` | pole | brak |  |  |
| `types.PLAYER.sendMenuEvent` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd | = `types.Player.sendMenuEvent` |
| `types.Armor` | pole | brak |  |  |
| `types.Armor.baseType` | pole | częściowe |  |  |
| `types.Armor.objectIsInstance` | funkcja | częściowe |  |  |
| `types.ArmorTYPE` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE` |
| `types.ArmorTYPE.Helmet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.Helmet` |
| `types.ArmorTYPE.Cuirass` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.Cuirass` |
| `types.ArmorTYPE.LPauldron` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.LPauldron` |
| `types.ArmorTYPE.RPauldron` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.RPauldron` |
| `types.ArmorTYPE.Greaves` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.Greaves` |
| `types.ArmorTYPE.Boots` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.Boots` |
| `types.ArmorTYPE.LGauntlet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.LGauntlet` |
| `types.ArmorTYPE.RGauntlet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.RGauntlet` |
| `types.ArmorTYPE.Shield` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.Shield` |
| `types.ArmorTYPE.LBracer` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.LBracer` |
| `types.ArmorTYPE.RBracer` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Armor.TYPE.RBracer` |
| `types.Armor.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Armor.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Armor.record` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.ArmorRecord` | typ | brak |  |  |
| `types.ArmorRecord.id` | pole | brak |  |  |
| `types.ArmorRecord.name` | pole | brak |  |  |
| `types.ArmorRecord.model` | pole | brak |  |  |
| `types.ArmorRecord.mwscript` | pole | brak |  |  |
| `types.ArmorRecord.icon` | pole | brak |  |  |
| `types.ArmorRecord.enchant` | pole | brak |  |  |
| `types.ArmorRecord.weight` | pole | brak |  |  |
| `types.ArmorRecord.value` | pole | brak |  |  |
| `types.ArmorRecord.type` | pole | brak |  |  |
| `types.ArmorRecord.health` | pole | brak |  |  |
| `types.ArmorRecord.baseArmor` | pole | brak |  |  |
| `types.ArmorRecord.enchantCapacity` | pole | brak |  |  |
| `types.Armor.createRecordDraft` | funkcja | brak |  |  |
| `types.Book` | pole | brak |  |  |
| `types.Book.baseType` | pole | częściowe |  |  |
| `types.Book.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Book.objectIsInstance` | funkcja | częściowe |  |  |
| `types.BookSKILL` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL` |
| `types.BookSKILL.acrobatics` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.acrobatics` |
| `types.BookSKILL.alchemy` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.alchemy` |
| `types.BookSKILL.alteration` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.alteration` |
| `types.BookSKILL.armorer` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.armorer` |
| `types.BookSKILL.athletics` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.athletics` |
| `types.BookSKILL.axe` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.axe` |
| `types.BookSKILL.block` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.block` |
| `types.BookSKILL.bluntWeapon` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.bluntWeapon` |
| `types.BookSKILL.conjuration` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.conjuration` |
| `types.BookSKILL.destruction` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.destruction` |
| `types.BookSKILL.enchant` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.enchant` |
| `types.BookSKILL.handToHand` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.handToHand` |
| `types.BookSKILL.heavyArmor` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.heavyArmor` |
| `types.BookSKILL.illusion` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.illusion` |
| `types.BookSKILL.lightArmor` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.lightArmor` |
| `types.BookSKILL.longBlade` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.longBlade` |
| `types.BookSKILL.marksman` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.marksman` |
| `types.BookSKILL.mediumArmor` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.mediumArmor` |
| `types.BookSKILL.mercantile` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.mercantile` |
| `types.BookSKILL.mysticism` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.mysticism` |
| `types.BookSKILL.restoration` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.restoration` |
| `types.BookSKILL.security` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.security` |
| `types.BookSKILL.shortBlade` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.shortBlade` |
| `types.BookSKILL.sneak` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.sneak` |
| `types.BookSKILL.spear` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.spear` |
| `types.BookSKILL.speechcraft` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.speechcraft` |
| `types.BookSKILL.unarmored` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Book.SKILL.unarmored` |
| `types.Book.SKILL` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Book.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.BookRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.icon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.enchant` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.text` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.weight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.value` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.skill` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.isScroll` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.BookRecord.enchantCapacity` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Book.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Clothing` | pole | brak |  |  |
| `types.Clothing.baseType` | pole | częściowe |  |  |
| `types.Clothing.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Clothing.objectIsInstance` | funkcja | częściowe |  |  |
| `types.ClothingTYPE` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE` |
| `types.ClothingTYPE.Amulet` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Amulet` |
| `types.ClothingTYPE.Belt` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Belt` |
| `types.ClothingTYPE.LGlove` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.LGlove` |
| `types.ClothingTYPE.Pants` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Pants` |
| `types.ClothingTYPE.RGlove` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.RGlove` |
| `types.ClothingTYPE.Ring` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Ring` |
| `types.ClothingTYPE.Robe` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Robe` |
| `types.ClothingTYPE.Shirt` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Shirt` |
| `types.ClothingTYPE.Shoes` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Shoes` |
| `types.ClothingTYPE.Skirt` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Clothing.TYPE.Skirt` |
| `types.Clothing.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Clothing.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Clothing.createRecordDraft` | funkcja | brak |  |  |
| `types.ClothingRecord` | typ | brak |  |  |
| `types.ClothingRecord.id` | pole | brak |  |  |
| `types.ClothingRecord.name` | pole | brak |  |  |
| `types.ClothingRecord.model` | pole | brak |  |  |
| `types.ClothingRecord.mwscript` | pole | brak |  |  |
| `types.ClothingRecord.icon` | pole | brak |  |  |
| `types.ClothingRecord.enchant` | pole | brak |  |  |
| `types.ClothingRecord.weight` | pole | brak |  |  |
| `types.ClothingRecord.value` | pole | brak |  |  |
| `types.ClothingRecord.type` | pole | brak |  |  |
| `types.ClothingRecord.enchantCapacity` | pole | brak |  |  |
| `types.Ingredient` | pole | brak |  |  |
| `types.Ingredient.baseType` | pole | częściowe |  |  |
| `types.Ingredient.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Ingredient.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Ingredient.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.IngredientRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.icon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.weight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.value` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.IngredientRecord.effects` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Lockable` | pole | brak |  |  |
| `types.LOCKABLE.objectIsInstance` | funkcja | brak |  |  |
| `types.LOCKABLE.getKeyRecord` | funkcja | brak |  |  |
| `types.LOCKABLE.setKeyRecord` | funkcja | brak |  |  |
| `types.LOCKABLE.getTrapSpell` | funkcja | brak |  |  |
| `types.LOCKABLE.setTrapSpell` | funkcja | brak |  |  |
| `types.LOCKABLE.getLockLevel` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd | = `types.Lockable.getLockLevel` |
| `types.LOCKABLE.isLocked` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd | = `types.Lockable.isLocked` |
| `types.LOCKABLE.lock` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.LOCKABLE.unlock` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.Light` | pole | brak |  |  |
| `types.Light.baseType` | pole | częściowe |  |  |
| `types.Light.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Light.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Light.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Light.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.LightRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.icon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.sound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.weight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.value` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.duration` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.radius` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.color` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isCarriable` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isDynamic` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isFire` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isFlicker` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isFlickerSlow` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isNegative` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isOffByDefault` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isPulse` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LightRecord.isPulseSlow` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Miscellaneous` | pole | brak |  |  |
| `types.Miscellaneous.baseType` | pole | częściowe |  |  |
| `types.Miscellaneous.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Miscellaneous.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Miscellaneous.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Miscellaneous.getSoul` | funkcja | brak |  |  |
| `types.Miscellaneous.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Miscellaneous.setSoul` | funkcja | brak |  |  |
| `types.MiscellaneousRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.icon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.weight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.value` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.MiscellaneousRecord.isKey` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Potion` | pole | brak |  |  |
| `types.Potion.baseType` | pole | częściowe |  |  |
| `types.Potion.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Potion.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Potion.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Potion.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.PotionRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.icon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.weight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.value` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.effects` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.PotionRecord.isAutocalc` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Weapon` | pole | brak |  |  |
| `types.Weapon.baseType` | pole | częściowe |  |  |
| `types.Weapon.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Weapon.objectIsInstance` | funkcja | częściowe |  |  |
| `types.WeaponTYPE` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE` |
| `types.WeaponTYPE.ShortBladeOneHand` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.ShortBladeOneHand` |
| `types.WeaponTYPE.LongBladeOneHand` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.LongBladeOneHand` |
| `types.WeaponTYPE.LongBladeTwoHand` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.LongBladeTwoHand` |
| `types.WeaponTYPE.BluntOneHand` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.BluntOneHand` |
| `types.WeaponTYPE.BluntTwoClose` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.BluntTwoClose` |
| `types.WeaponTYPE.BluntTwoWide` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.BluntTwoWide` |
| `types.WeaponTYPE.SpearTwoWide` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.SpearTwoWide` |
| `types.WeaponTYPE.AxeOneHand` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.AxeOneHand` |
| `types.WeaponTYPE.AxeTwoHand` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.AxeTwoHand` |
| `types.WeaponTYPE.MarksmanBow` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.MarksmanBow` |
| `types.WeaponTYPE.MarksmanCrossbow` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.MarksmanCrossbow` |
| `types.WeaponTYPE.MarksmanThrown` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.MarksmanThrown` |
| `types.WeaponTYPE.Arrow` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.Arrow` |
| `types.WeaponTYPE.Bolt` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Weapon.TYPE.Bolt` |
| `types.Weapon.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Weapon.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.WeaponRecord` | typ | brak |  |  |
| `types.WeaponRecord.id` | pole | brak |  |  |
| `types.WeaponRecord.name` | pole | brak |  |  |
| `types.WeaponRecord.model` | pole | brak |  |  |
| `types.WeaponRecord.mwscript` | pole | brak |  |  |
| `types.WeaponRecord.icon` | pole | brak |  |  |
| `types.WeaponRecord.enchant` | pole | brak |  |  |
| `types.WeaponRecord.isMagical` | pole | brak |  |  |
| `types.WeaponRecord.isSilver` | pole | brak |  |  |
| `types.WeaponRecord.weight` | pole | brak |  |  |
| `types.WeaponRecord.value` | pole | brak |  |  |
| `types.WeaponRecord.type` | pole | brak |  |  |
| `types.WeaponRecord.health` | pole | brak |  |  |
| `types.WeaponRecord.speed` | pole | brak |  |  |
| `types.WeaponRecord.reach` | pole | brak |  |  |
| `types.WeaponRecord.enchantCapacity` | pole | brak |  |  |
| `types.WeaponRecord.chopMinDamage` | pole | brak |  |  |
| `types.WeaponRecord.chopMaxDamage` | pole | brak |  |  |
| `types.WeaponRecord.slashMinDamage` | pole | brak |  |  |
| `types.WeaponRecord.slashMaxDamage` | pole | brak |  |  |
| `types.WeaponRecord.thrustMinDamage` | pole | brak |  |  |
| `types.WeaponRecord.thrustMaxDamage` | pole | brak |  |  |
| `types.Weapon.createRecordDraft` | funkcja | brak |  |  |
| `types.Apparatus` | pole | brak |  |  |
| `types.Apparatus.baseType` | pole | częściowe |  |  |
| `types.Apparatus.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Apparatus.objectIsInstance` | funkcja | częściowe |  |  |
| `types.ApparatusTYPE` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE` |
| `types.ApparatusTYPE.MortarPestle` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.MortarPestle` |
| `types.ApparatusTYPE.Alembic` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.Alembic` |
| `types.ApparatusTYPE.Calcinator` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.Calcinator` |
| `types.ApparatusTYPE.Retort` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.Retort` |
| `types.Apparatus.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Apparatus.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.ApparatusRecord` | typ | brak |  |  |
| `types.ApparatusRecord.id` | pole | brak |  |  |
| `types.ApparatusRecord.name` | pole | brak |  |  |
| `types.ApparatusRecord.model` | pole | brak |  |  |
| `types.ApparatusRecord.mwscript` | pole | brak |  |  |
| `types.ApparatusRecord.icon` | pole | brak |  |  |
| `types.ApparatusRecord.type` | pole | brak |  |  |
| `types.ApparatusRecord.weight` | pole | brak |  |  |
| `types.ApparatusRecord.value` | pole | brak |  |  |
| `types.ApparatusRecord.quality` | pole | brak |  |  |
| `types.Lockpick` | pole | brak |  |  |
| `types.Lockpick.baseType` | pole | częściowe |  |  |
| `types.Lockpick.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Lockpick.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Lockpick.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.LockpickRecord` | typ | brak |  |  |
| `types.LockpickRecord.id` | pole | brak |  |  |
| `types.LockpickRecord.name` | pole | brak |  |  |
| `types.LockpickRecord.model` | pole | brak |  |  |
| `types.LockpickRecord.mwscript` | pole | brak |  |  |
| `types.LockpickRecord.icon` | pole | brak |  |  |
| `types.LockpickRecord.maxCondition` | pole | brak |  |  |
| `types.LockpickRecord.weight` | pole | brak |  |  |
| `types.LockpickRecord.value` | pole | brak |  |  |
| `types.LockpickRecord.quality` | pole | brak |  |  |
| `types.Probe` | pole | brak |  |  |
| `types.Probe.baseType` | pole | częściowe |  |  |
| `types.Probe.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Probe.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Probe.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Probe.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.ProbeRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.icon` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.maxCondition` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.weight` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.value` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ProbeRecord.quality` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Repair` | pole | brak |  |  |
| `types.Repair.baseType` | pole | częściowe |  |  |
| `types.Repair.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Repair.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Repair.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.RepairRecord` | typ | brak |  |  |
| `types.RepairRecord.id` | pole | brak |  |  |
| `types.RepairRecord.name` | pole | brak |  |  |
| `types.RepairRecord.model` | pole | brak |  |  |
| `types.RepairRecord.mwscript` | pole | brak |  |  |
| `types.RepairRecord.icon` | pole | brak |  |  |
| `types.RepairRecord.maxCondition` | pole | brak |  |  |
| `types.RepairRecord.weight` | pole | brak |  |  |
| `types.RepairRecord.value` | pole | brak |  |  |
| `types.RepairRecord.quality` | pole | brak |  |  |
| `types.Activator` | pole | brak |  |  |
| `types.Activator.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Activator.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Activator.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.ActivatorRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ActivatorRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ActivatorRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ActivatorRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.ActivatorRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Activator.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Container` | pole | brak |  |  |
| `types.Container.baseType` | pole | częściowe |  |  |
| `types.Container.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Container.content` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Container.createRecordDraft` | funkcja | brak |  |  |
| `types.Container.inventory` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Container.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Container.getEncumbrance` | funkcja | brak |  |  |
| `types.Container.getCapacity` | funkcja | brak |  |  |
| `types.Container.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.ContainerRecord` | typ | brak |  |  |
| `types.ContainerRecord.id` | pole | brak |  |  |
| `types.ContainerRecord.name` | pole | brak |  |  |
| `types.ContainerRecord.model` | pole | brak |  |  |
| `types.ContainerRecord.mwscript` | pole | brak |  |  |
| `types.ContainerRecord.weight` | pole | brak |  |  |
| `types.ContainerRecord.isOrganic` | pole | brak |  |  |
| `types.ContainerRecord.isRespawning` | pole | brak |  |  |
| `types.Door` | pole | brak |  |  |
| `types.Door.baseType` | pole | częściowe |  |  |
| `types.DoorSTATE` | typ | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorSTATE.Idle` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorSTATE.Opening` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorSTATE.Closing` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.STATE` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Door.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Door.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Door.isTeleport` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.Door.destPosition` | funkcja | brak |  |  |
| `types.Door.destRotation` | funkcja | brak |  |  |
| `types.Door.destCell` | funkcja | brak |  |  |
| `types.Door.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Door.getDoorState` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.isOpen` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.isClosed` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.activateDoor` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.DoorRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.DoorRecord.name` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.DoorRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.DoorRecord.mwscript` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.DoorRecord.openSound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.DoorRecord.closeSound` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.Static` | pole | brak |  |  |
| `types.Static.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Static.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Static.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Static.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.StaticRecord` | typ | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.StaticRecord.id` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.StaticRecord.model` | pole | zaimplementowane | godot/tests/test_lua_content.gd | records.lua – pola jak types/*.cpp OpenMW 0.51 |
| `types.LevelledCreature` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledList` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledList.records` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledList.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledList.record` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledListRecord` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledListRecord.id` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledListRecord.chanceNone` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledListRecord.calculateFromAllLevels` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledListRecord.creatures` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledListRecord.getRandomId` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.LevelledListItem` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.LevelledListItem.id` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.LevelledListItem.level` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.ESM4Activator` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Ammunition` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Armor` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Book` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Clothing` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Flora` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Terminal` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Ingredient` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4ItemMod` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Light` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Miscellaneous` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4MovableStatic` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Potion` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Static` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4StaticCollection` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Weapon` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Terminal.records` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Terminal.objectIsInstance` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Terminal.record` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord` | typ | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.id` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.editorId` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.name` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.model` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.text` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.resultText` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.baseType` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.objectIsInstance` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.isTeleport` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.destPosition` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.destRotation` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.destCell` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.record` | funkcja | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.records` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord` | typ | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.id` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.name` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.model` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.openSound` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.closeSound` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |

## `openmw.ui`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `ui.TYPE` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.ALIGNMENT` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.ALIGNMENT.Start` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.ALIGNMENT.Center` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.ALIGNMENT.End` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.layers` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.TYPE.Base` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Display` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Accepts` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Can` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Displays` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Aligns` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Automatically` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.showMessage` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.CONSOLE_COLOR` | pole | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Default` | pole | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Error` | pole | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Success` | pole | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Info` | pole | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.printToConsole` | funkcja | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.setConsoleMode` | funkcja | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.setConsoleSelectedObject` | funkcja | zaimplementowane | godot/tests/test_lua_console.gd | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.screenSize` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.content` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.create` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.registerSettingsPage` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.removeSettingsPage` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions.name` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions.searchHints` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions.element` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.updateAll` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.Type` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.layer` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.name` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.props` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.events` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.content` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.template` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.external` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layout.Arbitrary` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Template` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Template.props` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Template.content` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Template.One` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Layer` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layer.name` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layer.size` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers.indexOf` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers.insertAfter` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers.insertBefore` | funkcja | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Content` | typ | brak |  |  |
| `ui.Content.__index` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Content.insert` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Content.add` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Content.indexOf` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Element` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Element.update` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Element.destroy` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Element.layout` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.MouseEvent` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.MouseEvent.position` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.MouseEvent.offset` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.MouseEvent.button` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.texture` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResource` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions.path` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions.offset` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions.size` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |

## `openmw.util`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `util.round` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.remap` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.clamp` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.normalizeAngle` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.makeReadOnly` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.makeStrictReadOnly` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.loadCode` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.bitAnd` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.bitOr` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.bitXor` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.bitNot` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.x` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.y` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.xy01` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.vector2` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.__add` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.__sub` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.__mul` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.__div` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.length` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.length2` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.normalize` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.rotate` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.dot` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.emul` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector2.ediv` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.x` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.y` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.z` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.xyz01` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.vector3` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.__add` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.__sub` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.__mul` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.__div` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.__tostring` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.length` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.length2` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.normalize` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.dot` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.cross` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.emul` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector3.ediv` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.x` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.y` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.z` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.w` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.xyzw01` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.vector4` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.__add` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.__sub` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.__mul` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.__div` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.__tostring` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.length` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.length2` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.normalize` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.dot` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.emul` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Vector4.ediv` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Box` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Box.center` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Box.halfSize` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Box.transform` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Box.vertices` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.box` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color.r` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color.g` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color.b` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color.a` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color.asRgba` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color.asRgb` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Color.asHex` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.COLOR` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.color` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.COLOR.rgba` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.COLOR.commaString` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.COLOR.rgb` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.COLOR.hex` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform.__mul` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform.inverse` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform.apply` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform.getYaw` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform.getPitch` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform.getAnglesXZ` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.Transform.getAnglesZYX` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM` | typ | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM.transform.` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM.move` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM.scale` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM.rotate` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM.rotateX` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM.rotateY` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.TRANSFORM.rotateZ` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |
| `util.transform` | pole | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian |

## `openmw.vfs`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `vfs.FileHandle` | typ | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.FileHandle.fileName` | pole | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.FileHandle.close` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.FileHandle.lines` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.FileHandle.seek` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.FileHandle.read` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.fileExists` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.open` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.lines` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.pathsWithPrefix` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |
| `vfs.type` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | apps/openmw/mwlua/vfsbindings.cpp – kopia z jawnym VFS (tools/build_mw_lua.sh) |

## `openmw.world`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `world.activeActors` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `world.players` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `world.mwscript` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `world.MWScriptFunctions` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `world.MWScriptVariables` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `world.MWScriptFunctions.getLocalScript` | funkcja | brak |  |  |
| `world.MWScriptFunctions.getGlobalVariables` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `world.MWScriptFunctions.getGlobalScript` | funkcja | brak |  |  |
| `world.MWScript` | typ | brak |  |  |
| `world.MWScript.recordId` | pole | brak |  |  |
| `world.MWScript.object` | pole | brak |  |  |
| `world.MWScript.player` | pole | brak |  |  |
| `world.MWScript.isRunning` | pole | brak |  |  |
| `world.MWScript.variables` | pole | brak |  |  |
| `world.getCellByName` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `world.getCellById` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.getExteriorCell` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `world.cells` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.getSimulationTime` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.getSimulationTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.setSimulationTimeScale` | funkcja | zaimplementowane | godot/tests/test_lua_pause.gd | Engine.time_scale |
| `world.getGameTime` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.getGameTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.setGameTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.isWorldPaused` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.pause` | funkcja | zaimplementowane | godot/tests/test_lua_pause.gd | świat, fizyka, AI, animacje stoją; MWScript i GUI działają (Engine::frame) |
| `world.unpause` | funkcja | zaimplementowane | godot/tests/test_lua_pause.gd |  |
| `world.getPausedTags` | funkcja | zaimplementowane | godot/tests/test_lua_pause.gd |  |
| `world.getObjectByFormId` | funkcja | brak |  |  |
| `world.createObject` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `world.createRecord` | funkcja | częściowe | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json | zgodne dla Activator, Book, Door, Light, Miscellaneous, Potion, Probe, Static, Spell, Enchantment; brak Armor, Clothing, Container, Creature, NPC, Weapon (brak szkiców tych typów) |
| `world.vfx` | pole | zaimplementowane | godot/tests/test_lua_combat.gd | World::spawnEffect/removeEffect (blok B) |
| `world.VFX.spawn` | funkcja | zaimplementowane | godot/tests/test_lua_combat.gd | = `world.vfx.spawn`; World::spawnEffect/removeEffect (blok B) |
| `world.VFX.remove` | funkcja | zaimplementowane | godot/tests/test_lua_combat.gd | = `world.vfx.remove`; World::spawnEffect/removeEffect (blok B) |
| `world.advanceTime` | funkcja | brak |  |  |
