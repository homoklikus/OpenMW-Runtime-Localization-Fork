# Zgodność API Lua OpenMW 0.52 – OpenMWGodot

Plik generowany: `python3 tools/lua_api_table.py` (lista symboli z dokumentacji API OpenMW 0.52 – `files/lua_api/openmw/*.lua`, stan z `tools/lua_api_status.json`). Nie edytować ręcznie.

Statusy: **oryginał** – kod OpenMW bez zmian (components/lua); **zgodne** – implementacja portu z testem regresji i porównaniem z OpenMW przez MCP; **zaimplementowane** – test regresji, bez porównania; **częściowe** – ograniczenia w uwagach; **brak**; **nie dotyczy**.

## Podsumowanie

| Moduł | Kontekst | oryginał | zgodne | zaimplementowane | częściowe | brak | nie dotyczy | razem |
|---|---|---|---|---|---|---|---|---|
| `openmw.ambient` | menu, player | 0 | 12 | 0 | 0 | 0 | 0 | 12 |
| `openmw.animation` | local | 0 | 52 | 0 | 0 | 0 | 0 | 52 |
| `openmw.async` | global, menu, local, player, load | 8 | 0 | 0 | 0 | 0 | 0 | 8 |
| `openmw.camera` | player | 0 | 49 | 1 | 0 | 0 | 0 | 50 |
| `openmw.content` | load | 0 | 38 | 19 | 0 | 0 | 0 | 57 |
| `openmw.core` | global, menu, local, player, load | 1 | 653 | 0 | 0 | 0 | 0 | 654 |
| `openmw.debug` | player | 0 | 25 | 1 | 0 | 0 | 0 | 26 |
| `openmw.input` | menu, player | 28 | 200 | 5 | 0 | 0 | 0 | 233 |
| `openmw.interfaces` | global, menu, local, player | 0 | 14 | 0 | 0 | 0 | 0 | 14 |
| `openmw.markup` | global, menu, local, player, load | 2 | 0 | 0 | 0 | 0 | 0 | 2 |
| `openmw.menu` | menu | 0 | 20 | 2 | 0 | 0 | 0 | 22 |
| `openmw.nearby` | local | 0 | 72 | 0 | 0 | 0 | 0 | 72 |
| `openmw.postprocessing` | player | 0 | 21 | 0 | 0 | 0 | 0 | 21 |
| `openmw.self` | local | 0 | 18 | 0 | 0 | 0 | 0 | 18 |
| `openmw.storage` | global, menu, local, player, load | 18 | 0 | 0 | 0 | 0 | 0 | 18 |
| `openmw.types` | global, local, player | 0 | 770 | 13 | 0 | 0 | 0 | 783 |
| `openmw.ui` | menu, player | 6 | 76 | 20 | 0 | 0 | 0 | 102 |
| `openmw.util` | global, menu, local, player, load | 100 | 0 | 0 | 0 | 0 | 0 | 100 |
| `openmw.vfs` | global, menu, local, player, load | 11 | 0 | 0 | 0 | 0 | 0 | 11 |
| `openmw.world` | global | 0 | 43 | 0 | 0 | 0 | 0 | 43 |
| **razem** | | **174** | **2063** | **61** | **0** | **0** | **0** | **2298** |

## `openmw.ambient`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `ambient.playSound` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.playSoundFile` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.stopSound` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.stopSoundFile` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | MWAudio portu |
| `ambient.isSoundPlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.isSoundFilePlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.streamMusic` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.stopMusic` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.isMusicPlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | nagranie obu silników (OpenAL „wave” / AudioEffectRecord): częstotliwość, czas, poziom względny; stany odtwarzania; streamMusic/stopMusic z music.lua |
| `ambient.say` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | MWAudio portu |
| `ambient.stopSay` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | MWAudio portu |
| `ambient.Sound.isSayActive` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/ambient.json | ambient.isSayActive |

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
| `animation.hasAnimation` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.skipAnimationThisFrame` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json | blok B: kolejka CharacterController i VFX aktora |
| `animation.getTextKeyTime` | funkcja | zgodne | tools/lua_compare/cases/combat.json | czas w pliku KF: początek wycinka klipu (mw_clip_start) + czas stanu, klucze grupy z czasami bezwzględnymi (mw_text_keys_abs); porównanie grupy 2,5–3,5 s |
| `animation.isPlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getCurrentTime` | funkcja | zgodne | tools/lua_compare/cases/combat.json | czas w pliku KF: początek wycinka klipu (mw_clip_start) + czas stanu, klucze grupy z czasami bezwzględnymi (mw_text_keys_abs); porównanie grupy 2,5–3,5 s |
| `animation.isLoopingAnimation` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.cancel` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.setLoopingEnabled` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getCompletion` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getLoopCount` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getSpeed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.setSpeed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.clearAnimationQueue` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json | blok B: kolejka CharacterController i VFX aktora |
| `animation.playQueued` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json | blok B: kolejka CharacterController i VFX aktora |
| `animation.playBlended` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.hasGroup` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.hasBone` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.getActiveGroup` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | warstwy animacji portu (MWAnimLayers – przeniesienie MWRender::Animation) |
| `animation.addGlow` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json | warstwy animacji portu, kolejka CharacterController, VFX (blok B) |
| `animation.addVfx` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json | blok B: kolejka CharacterController i VFX aktora |
| `animation.removeVfx` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json | blok B: kolejka CharacterController i VFX aktora |
| `animation.removeAllVfx` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json | blok B: kolejka CharacterController i VFX aktora |

## `openmw.async`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `async.registerTimerCallback` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newSimulationTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newGameTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newRealTimeTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newUnsavableSimulationTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newUnsavableGameTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.newUnsavableRealTimeTimer` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |
| `async.callback` | funkcja | oryginał | godot/tests/test_lua_runtime.gd | components/lua OpenMW bez zmian (timery czasu symulacji i gry) |

## `openmw.camera`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `camera.Mode` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `camera.MODE` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.Static` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/camera.json |  |
| `camera.MODE.FirstPerson` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.ThirdPerson` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.Vanity` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.MODE.Preview` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `camera.getMode` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getQueuedMode` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setMode` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.allowCharacterDeferredRotation` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.showCrosshair` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getTrackedPosition` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getPosition` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getPitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setPitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getYaw` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setYaw` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getRoll` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setRoll` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getExtraPitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setExtraPitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getExtraYaw` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setExtraYaw` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getExtraRoll` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setExtraRoll` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setProjectionOffset` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/camera.json |  |
| `camera.getProjectionOffset` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/camera.json |  |
| `camera.setStaticPosition` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/camera.json |  |
| `camera.getFirstPersonOffset` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFirstPersonOffset` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getFocalPreferredOffset` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFocalPreferredOffset` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getThirdPersonDistance` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setPreferredThirdPersonDistance` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getFocalTransitionSpeed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFocalTransitionSpeed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.instantTransition` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getCollisionType` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | bity Camera/VisualOnly – warstwy kamery; World/Door/Actor/HeightMap – klasy ciał portu (jak nearby.castRay) wykluczane z promienia i przesunięcia sfery kamery |
| `camera.setCollisionType` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | bity Camera/VisualOnly – warstwy kamery; World/Door/Actor/HeightMap – klasy ciał portu (jak nearby.castRay) wykluczane z promienia i przesunięcia sfery kamery |
| `camera.getBaseFieldOfView` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getFieldOfView` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setFieldOfView` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getBaseViewDistance` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getViewDistance` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.setViewDistance` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getViewTransform` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/camera.json |  |
| `camera.viewportToWorldVector` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.worldToViewportVector` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/camera.json | kamera gracza portu (mw_camera.gd – przeniesienie Camera i scripts/omw/camera) |
| `camera.getFocusRay` | funkcja | zaimplementowane | godot/tests/test_lua_controls.gd | MWRender::Camera portu + scripts/omw/camera (blok A) |

## `openmw.content`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `content.RANGE` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.activators` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ActivatorContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.apparatuses` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ApparatusContent.TYPE` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ApparatusContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.attributes` | pole | zgodne | godot/tests/test_lua_stats.gd, tools/lua_compare/cases/customstats.json | dodawanie i usuwanie atrybutów i umiejętności (API 167); zapis gry niesie ich identyfikatory |
| `content.AttributeContent.records` | pole | zgodne | godot/tests/test_lua_stats.gd, tools/lua_compare/cases/customstats.json | dodawanie i usuwanie atrybutów i umiejętności (API 167); zapis gry niesie ich identyfikatory |
| `content.books` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.BookContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.classes` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ClassContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.doors` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.DoorContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.enchantments` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.EnchantmentContent.TYPE` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.EnchantmentContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.factions` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.FactionContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.gameSettings` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.GMSTContent.getFallbacks` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.GMSTContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.globals` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.GlobalContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ingredients` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.IngredientContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.levelledCreatures` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.LevCreatureContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.levelledItems` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.LevItemContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.lights` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.LightContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.lockpicks` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.LockpickContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.magicEffects` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.MagicEffectContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.miscs` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.MiscContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.potions` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.PotionContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.probes` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.ProbeContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.races` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.RaceContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.repairs` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.RepairContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.skills` | pole | zgodne | godot/tests/test_lua_stats.gd, tools/lua_compare/cases/customstats.json | dodawanie i usuwanie atrybutów i umiejętności (API 167); zapis gry niesie ich identyfikatory |
| `content.SkillContent.records` | pole | zgodne | godot/tests/test_lua_stats.gd, tools/lua_compare/cases/customstats.json | dodawanie i usuwanie atrybutów i umiejętności (API 167); zapis gry niesie ich identyfikatory |
| `content.spells` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.SpellContent.TYPE` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.SpellContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.statics` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.StaticContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.sounds` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.SoundContent.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/content.json | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.weathers` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |
| `content.WeatherContent.records` | pole | zaimplementowane | godot/tests/test_lua_content.gd | skrypty LOAD, magazyny rekordów konwersji w pamięci (blok C) |

## `openmw.core`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `core.API_REVISION` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/api11b.json, tools/lua_compare/cases/constants.json | 167 (OpenMW 0.52.0) |
| `core.quit` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.sendGlobalEvent` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.getSimulationTime` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.getSimulationTimeScale` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.getGameTime` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.getGameTimeScale` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.isWorldPaused` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.getRealTime` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.getRealFrameDuration` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/localapi.json |  |
| `core.getGMST` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/api11b.json | rekordy GMST + domyślne z esmfallbacks.lua |
| `core.getGameDifficulty` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.l10n` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua/l10n.cpp, components/l10n (ICU 70.1 z filtrem danych OpenMW); GMST z rekordów, fallbacków i esmfallbacks.lua |
| `core.contentFiles` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.ContentFiles` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.ContentFiles.list` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.ContentFiles.indexOf` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.ContentFiles.has` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.getFormId` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.GameObject` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.id` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.contentFile` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.enabled` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.saveState` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.GameObject.position` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.scale` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.GameObject.rotation` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.GameObject.startingCell` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.GameObject.startingPosition` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.GameObject.startingRotation` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.GameObject.owner` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.GameObject.cell` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.parentContainer` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.type` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.count` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.recordId` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.globalVariable` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.ObjectOwner` | typ | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.ObjectOwner.recordId` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.ObjectOwner.factionId` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.ObjectOwner.factionRank` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.GameObject.isValid` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.sendEvent` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.activateBy` | funkcja | zgodne | tools/lua_compare/cases/activation.json, tools/lua_compare/cases/partials.json | I.Activation, Door::activate |
| `core.GameObject.addScript` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.hasScript` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.removeScript` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.setScale` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.setSaveState` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.GameObject.teleport` | funkcja | zgodne | godot/tests/test_lua_lifecycle.gd, godot/tests/test_lua_teleport.gd, tools/lua_compare/cases/partials.json | w komórce, gracz między komórkami, obiekt świata do innej komórki (World::moveObject – ten sam obiekt, stan w zapisie) |
| `core.TeleportOptions` | typ | zgodne | godot/tests/test_lua_lifecycle.gd, godot/tests/test_lua_teleport.gd, tools/lua_compare/cases/partials.json | w komórce, gracz między komórkami, obiekt świata do innej komórki (World::moveObject – ten sam obiekt, stan w zapisie) |
| `core.TeleportOptions.rotation` | pole | zgodne | godot/tests/test_lua_lifecycle.gd, godot/tests/test_lua_teleport.gd, tools/lua_compare/cases/partials.json | w komórce, gracz między komórkami, obiekt świata do innej komórki (World::moveObject – ten sam obiekt, stan w zapisie) |
| `core.TeleportOptions.onGround` | pole | zgodne | godot/tests/test_lua_lifecycle.gd, godot/tests/test_lua_teleport.gd, tools/lua_compare/cases/partials.json | w komórce, gracz między komórkami, obiekt świata do innej komórki (World::moveObject – ten sam obiekt, stan w zapisie) |
| `core.GameObject.moveInto` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.remove` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.split` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.GameObject.getBoundingBox` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.ObjectList` | typ | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.Cell` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Cell.name` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.displayName` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.id` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Cell.region` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.isExterior` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Cell.isQuasiExterior` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.gridX` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Cell.gridY` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Cell.worldSpaceId` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Cell.hasWater` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.waterLevel` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.hasSky` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.hasBeenLoaded` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.Cell.pathGrid` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.Cell.hasTag` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.isInSameSpace` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Cell.getAll` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.PathGrid` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGrid.getPoints` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint.autoGenerated` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint.relativePosition` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.PathGridPoint.connections` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.ActiveSpell` | typ | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.name` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.id` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.item` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.caster` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.fromEquipment` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.temporary` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.affectsBaseValues` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.stackable` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.activeSpellId` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpell.effects` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect` | typ | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.index` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.affectedSkill` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.affectedAttribute` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.id` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.name` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.magnitudeThisFrame` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.minMagnitude` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.maxMagnitude` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.duration` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.ActiveSpellEffect.durationLeft` | pole | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `core.Magic.ENCHANTMENT_TYPE` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.CastOnce` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.CastOnStrike` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.CastOnUse` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.EnchantmentType.ConstantEffect` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment.id` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment.type` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment.autocalcFlag` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment.isAutocalc` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment.cost` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment.charge` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Enchantment.effects` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Inventory` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Inventory.countOf` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Inventory.getAll` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | pojemnik nieotwierany (isResolved = false): tylko przedmioty stałe, jak fillNonRandom (audit_respawn) |
| `core.Inventory.find` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `core.Inventory.resolve` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Inventory.isResolved` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.Inventory.findAll` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `core.land` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.Land.getHeightAt` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.Land.getTextureAt` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `core.magic` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json | pakiet core.magic |
| `core.Magic.RANGE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.SpellRange` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellRange.Self` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellRange.Touch` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellRange.Target` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.Magic.EFFECT_TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.MagicEffectId` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WaterBreathing` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SwiftSwim` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WaterWalking` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Shield` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FireShield` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.LightningShield` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrostShield` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Burden` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Feather` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Jump` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Levitate` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SlowFall` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Lock` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Open` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FireDamage` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ShockDamage` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrostDamage` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainAttribute` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainHealth` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainFatigue` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DrainSkill` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageAttribute` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageHealth` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageFatigue` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DamageSkill` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Poison` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToFire` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToFrost` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToShock` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToCommonDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToBlightDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToCorprusDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToPoison` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.WeaknessToNormalWeapons` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DisintegrateWeapon` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DisintegrateArmor` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Invisibility` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Chameleon` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Light` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Sanctuary` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.NightEye` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Charm` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Paralyze` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Silence` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Blind` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Sound` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CalmHumanoid` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CalmCreature` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrenzyHumanoid` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FrenzyCreature` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DemoralizeHumanoid` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DemoralizeCreature` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RallyHumanoid` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RallyCreature` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Dispel` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Soultrap` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Telekinesis` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Mark` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Recall` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DivineIntervention` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AlmsiviIntervention` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DetectAnimal` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DetectEnchantment` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.DetectKey` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SpellAbsorption` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Reflect` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureCommonDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureBlightDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureCorprusDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CurePoison` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CureParalyzation` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreAttribute` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreHealth` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreFatigue` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RestoreSkill` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyAttribute` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyHealth` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyFatigue` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifySkill` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyMaximumMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbAttribute` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbHealth` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbFatigue` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.AbsorbSkill` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistFire` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistFrost` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistShock` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistCommonDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistBlightDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistCorprusDisease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistPoison` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistNormalWeapons` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ResistParalysis` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.RemoveCurse` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.TurnUndead` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonScamp` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonClannfear` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonDaedroth` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonDremora` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonAncestralGhost` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonSkeletalMinion` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBonewalker` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonGreaterBonewalker` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBonelord` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonWingedTwilight` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonHunger` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonGoldenSaint` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonFlameAtronach` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonFrostAtronach` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonStormAtronach` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.FortifyAttack` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CommandCreature` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.CommandHumanoid` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundDagger` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundLongsword` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundMace` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundBattleAxe` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundSpear` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundLongbow` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.ExtraSpell` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundCuirass` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundHelm` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundBoots` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundShield` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.BoundGloves` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Corprus` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.Vampirism` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonCenturionSphere` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SunDamage` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.StuntedMagicka` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonFabricant` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonWolf` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBear` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonBonewolf` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonCreature04` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectId.SummonCreature05` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.Magic.SPELL_TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `core.SpellType` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellType.Spell` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellType.Ability` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellType.Blight` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellType.Disease` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellType.Curse` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.SpellType.Power` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/constants.json | records.lua (magictypebindings.cpp) |
| `core.Magic.spells` | pole | zgodne | godot/tests/test_lua_content.gd |  |
| `core.Spells.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `core.Spells.recordId.` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Magic.effects` | pole | zgodne | godot/tests/test_lua_content.gd |  |
| `core.Effects.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Magic.enchantments` | pole | zgodne | godot/tests/test_lua_content.gd |  |
| `core.Enchantments.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `core.Enchantments.records` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.id` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.name` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.type` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.cost` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.effects` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.alwaysSucceedFlag` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.starterSpellFlag` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.autocalcFlag` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.Spell.isAutocalc` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.id` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.icon` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.name` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.description` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.school` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.baseCost` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.color` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.harmful` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.continuousVfx` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasDuration` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasMagnitude` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.isAppliedOnce` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.casterLinked` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.nonRecastable` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.particle` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.castStatic` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hitStatic` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.areaStatic` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.bolt` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.castSound` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hitSound` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.areaSound` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.boltSound` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasAttribute` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.hasSkill` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.onSelf` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.onTouch` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.onTarget` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.unreflectable` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.allowsSpellmaking` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.allowsEnchanting` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.negativeLight` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffect.speed` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams` | typ | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.effect` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.id` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.affectedSkill` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.affectedAttribute` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.range` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.area` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.magnitudeMin` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.magnitudeMax` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.duration` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.MagicEffectWithParams.index` | pole | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/coreapi.json | records.lua (magictypebindings.cpp) |
| `core.ActiveEffect` | typ | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.affectedSkill` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.affectedAttribute` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.id` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.name` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.magnitude` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.magnitudeBase` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.ActiveEffect.magnitudeModifier` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `core.sound` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | typ/pole pomocnicze dokumentacji – core.sound.* |
| `core.Sound.isEnabled` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.playSound3d` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.playSoundFile3d` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.stopSound3d` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.stopSoundFile3d` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.isSoundPlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.isSoundFilePlaying` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.say` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.stopSay` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.Sound.isSayActive` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.SoundRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SoundRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SoundRecord.fileName` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SoundRecord.volume` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SoundRecord.minRange` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SoundRecord.maxRange` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.Sound.recordId.` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json |  |
| `core.stats` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `core.Stats.Attribute` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Attribute` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Attribute.records` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute.records`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Attribute.record` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Attribute.record`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Stats.Skill` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Skill` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Skill.records` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill.records`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.Skill.record` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | = `core.stats.Skill.record`; Attribute/Skill: id, name (GMST), description, icon, attribute, specialization, skillGain, school |
| `core.AttributeRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.AttributeRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.AttributeRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.AttributeRecord.description` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.AttributeRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.AttributeRecord.werewolfValue` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.description` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.specialization` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.school` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.attribute` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.skillGain` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.SkillRecord.werewolfValue` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData.areaSound` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData.boltSound` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData.castSound` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData.failureSound` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData.hitSound` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MagicSchoolData.autoCalcMax` | pole | zgodne | tools/lua_compare/cases/records.json |  |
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
| `core.regions` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.Regions.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.mapColor` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.sleepList` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.sounds` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.weatherProbabilities` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.setProbability` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionRecord.resetProbability` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionSoundRef` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionSoundRef.soundId` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.RegionSoundRef.chance` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.factions` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.Factions.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord.ranks` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord.#number>` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord.attributes` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord.skills` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRecord.hidden` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRank` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRank.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRank.attributeValues` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRank.primarySkillValue` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRank.favouredSkillValue` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRank.factionReputation` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.FactionRank.factionReaction` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.mwscripts` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MWScripts.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MWScriptRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MWScriptRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.MWScriptRecord.text` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `core.weather` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.recordId.` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE` | typ | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.Full` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.Full`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.WaningGibbous` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.WaningGibbous`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.ThirdQuarter` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.ThirdQuarter`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.WaningCrescent` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.WaningCrescent`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.New` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.New`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.WaxingCrescent` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.WaxingCrescent`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.FirstQuarter` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.FirstQuarter`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.MOON_PHASE.WaxingGibbous` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | = `core.Weather.MOON_PHASE.WaxingGibbous`; MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.MOON_PHASE` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Moon` | typ | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.Moon.name` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.Moon.phase` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.Moon.phaseValue` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.Moon.alpha` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `core.Weather.getCurrentMoons` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getCurrent` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getNext` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getTransition` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.changeWeather` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getCurrentSunLightDirection` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getCurrentSunVisibility` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getCurrentSunPercentage` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getCurrentWindSpeed` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.Weather.getCurrentStormDirection` | funkcja | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord` | typ | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.recordId` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.scriptId` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.name` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.windSpeed` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.cloudSpeed` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.cloudTexture` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.cloudsMaximumPercent` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.isStorm` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.stormDirection` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.glareView` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainSpeed` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainEntranceSpeed` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainEffect` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainMaxRaindrops` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainDiameter` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainMaxHeight` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainMinHeight` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.rainLoopSoundID` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.thunderSoundID` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.ambientLoopSoundID` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.particleEffect` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.distantLandFogFactor` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.distantLandFogOffset` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.sunDiscSunsetColor` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.landFogDepth` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.skyColor` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.ambientColor` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.fogColor` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.sunColor` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.transitionDelta` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.thunderFrequency` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.thunderThreshold` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.flashDecrement` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.stormParticleRotation` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.hasRipples` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.isOccluded` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.WeatherRecord.canUseTorches` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorFloat` | typ | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorFloat.sunrise` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorFloat.sunset` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorFloat.day` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorFloat.night` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorColor` | typ | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorColor.sunrise` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorColor.sunset` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorColor.day` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |
| `core.TimeOfDayInterpolatorColor.night` | pole | zgodne | godot/tests/test_lua_weather.gd, tools/lua_compare/cases/weather.json | MWWorld::Weather portu (MWWeather.wx) – zmiany działają w obliczeniach pogody, opadach, dźwiękach, wietrze, animacji burzy (idlestorm) i uniformach postprocessingu; distantLandFog* jak OpenMW przy [Fog] use distant fog = false (port nie ma tego trybu) |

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
| `debug.toggleRenderMode` | funkcja | zgodne | godot/tests/test_lua_nav.gd, godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json | wszystkie tryby RenderingManager::toggleRenderMode: CollisionDebug, Wireframe, Pathgrid, Water, Scene jak konsola; NavMesh (wielokąty siatki portu, kolory areaToCol/heatToColor, brzegi, połączenia drzwi i ścieżek), ActorsPaths (drogi AI i walce agenta), RecastMesh (geometria wejściowa wypieku, kolor wg nachylenia – bez tekstury kratki) |
| `debug.toggleGodMode` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.isGodMode` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.toggleAI` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.isAIEnabled` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.toggleCollision` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.isCollisionEnabled` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.toggleMWScript` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.isMWScriptEnabled` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json |  |
| `debug.reloadLua` | funkcja | zgodne | godot/tests/test_lua_reload.gd, tools/lua_compare/cases/reload.json | LuaManager::reloadAllScripts po klatce: dane skryptów i pamięć zachowane, interfejs Lua wyczyszczony |
| `debug.takeScreenshot` | funkcja | zaimplementowane | godot/tests/test_lua_ui052.gd | ta sama funkcja co klawisz F12 |
| `debug.NAV_MESH_RENDER_MODE` | typ | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.NAV_MESH_RENDER_MODE.AreaType` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.NAV_MESH_RENDER_MODE.UpdateFrequency` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `debug.setNavMeshRenderMode` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | AreaType – kolor obszaru Recast; UpdateFrequency – ciepło wg liczby wypieków komórki (sól kafla Detour) |
| `debug.setShaderHotReloadEnabled` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | PostProcessor::mEnableLiveReload – techniki .omwfx |
| `debug.triggerShaderReload` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | PostProcessor::triggerShaderReload – techniki .omwfx (shadery sceny portu są wbudowane w Godota) |

## `openmw.input`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `input.isIdle` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isActionPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isKeyPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isControllerButtonPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isShiftPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isCtrlPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isAltPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isSuperPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.isMouseButtonPressed` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getMouseMoveX` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getMouseMoveY` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getAxisValue` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/inputev.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.getKeyName` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | stałe SDL2 2.30 jak w inputbindings.cpp; nazwy klawiszy z SDL_scancode_names |
| `input.getControlSwitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
| `input.setControlSwitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/localapi.json | stan klawiatury/myszy/kontrolera i akcji gry portu (InputMap) |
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
| `input.TouchEvent` | typ | zaimplementowane | godot/tests/test_lua_touch.gd | TouchpadEvent; zdarzenia z touchpadów kontrolerów (Input.get_joy_touchpad_* Godota, różnice klatek) |
| `input.TouchEvent.page).` | pole | zaimplementowane | godot/tests/test_lua_touch.gd | device, finger, position, pressure |
| `input.TouchEvent.multitouch).` | pole | zaimplementowane | godot/tests/test_lua_touch.gd | device, finger, position, pressure |
| `input.TouchEvent.corner),` | pole | zaimplementowane | godot/tests/test_lua_touch.gd | device, finger, position, pressure |
| `input.TouchEvent.finger.` | pole | zaimplementowane | godot/tests/test_lua_touch.gd | device, finger, position, pressure |
| `input.ActionType` | typ | oryginał | godot/tests/test_lua_builtin.gd | input.ACTION_TYPE (components/lua/inputactions) |
| `input.ACTION_TYPE` | typ | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ACTION_TYPE.Boolean` | pole | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ACTION_TYPE.Number` | pole | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ACTION_TYPE.Range` | pole | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/constants.json | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.ActionInfo` | typ | oryginał | godot/tests/test_lua_builtin.gd | components/lua/inputactions.cpp (rejestry akcji i wyzwalaczy) bez zmian |
| `input.Actioninfo.key` | pole | oryginał | godot/tests/test_lua_builtin.gd | LuaUtil::InputAction::Info (components/lua/inputactions) |
| `input.Actioninfo.type` | pole | oryginał | godot/tests/test_lua_builtin.gd | LuaUtil::InputAction::Info (components/lua/inputactions) |
| `input.Actioninfo.keys` | pole | oryginał | godot/tests/test_lua_builtin.gd | LuaUtil::InputAction::Info (components/lua/inputactions) |
| `input.Actioninfo.name` | pole | oryginał | godot/tests/test_lua_builtin.gd | LuaUtil::InputAction::Info (components/lua/inputactions) |
| `input.Actioninfo.description` | pole | oryginał | godot/tests/test_lua_builtin.gd | LuaUtil::InputAction::Info (components/lua/inputactions) |
| `input.Actioninfo.action` | pole | oryginał | godot/tests/test_lua_builtin.gd | LuaUtil::InputAction::Info (components/lua/inputactions) |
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
| `interfaces.Activation` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.AnimationController` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.AI` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.Camera` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.Combat` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.MWUI` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.Projectiles` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.Settings` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.UI` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.ItemUsage` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.SkillProgression` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.SpellCasting` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.Crimes` | pole | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |
| `interfaces.__index` | funkcja | zgodne | godot/mwlua/builtin_scripts.json, tools/lua_compare/cases/controls.json, tools/lua_compare/cases/combat.json, tools/lua_compare/cases/api11b.json | wszystkie 36 wbudowanych skryptów OpenMW 0.51 (files/data, files/data-mw) włączone – interfejsy z oryginalnych skryptów (I.Settings, I.MWUI, I.UI, I.SkillProgression, I.AI, I.Camera, I.Controls, I.GamepadControls, I.Combat, I.Activation, I.ItemUsage, I.Crimes, I.AnimationController, I.Music …); lista zablokowanych pusta |

## `openmw.markup`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `markup.decodeYaml` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua/yamlloader.cpp (yaml-cpp w wersji OpenMW) + markupbindings z jawnym VFS |
| `markup.loadYaml` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua/yamlloader.cpp (yaml-cpp w wersji OpenMW) + markupbindings z jawnym VFS |

## `openmw.menu`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `menu.STATE` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.STATE.NoGame` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.STATE.Running` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.STATE.Ended` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getState` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.NewGameOptions` | typ | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.NewGameOptions.bypass` | pole | zaimplementowane | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.newGame` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.loadGame` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.deleteGame` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getCurrentSaveDir` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.saveGame` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.description` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.playerName` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.playerLevel` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.timePlayed` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.creationTime` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.SaveInfo.contentFiles` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getSaves` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.getAllSaves` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |
| `menu.quit` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/menu.json | StateManager portu (stan, nowa gra, zapisy postaci); onStateChanged przy noGame/gameLoaded/endGame |

## `openmw.nearby`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `nearby.activators` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `nearby.actors` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/localapi.json |  |
| `nearby.containers` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `nearby.doors` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `nearby.items` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `nearby.players` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/localapi.json |  |
| `nearby.getObjectByFormId` | funkcja | zgodne | tools/lua_compare/cases/types_d.json, tools/lua_compare/cases/localapi.json | ta sama funkcja co world.getObjectByFormId (obiekt lokalny); porównanie w kontekście globalnym |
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
| `nearby.NAVIGATOR_FLAGS` | typ | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.area.` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.surface.` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.way.` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.NAVIGATOR_FLAGS.files.` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE` | typ | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE.symmetric` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE.and` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.COLLISION_SHAPE_TYPE.Creatures.` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS` | typ | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.found.` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.position` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.navigation` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.available` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.from` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.imperfect` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.to` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.input` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.FIND_PATH_STATUS.world` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/constants.json | wartości DetourNavigator |
| `nearby.AgentBounds` | typ | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.AgentBounds.shapeType.` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.AgentBounds.halfExtents.` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.AreaCosts` | typ | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.AreaCosts.1).` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.AreaCosts.@{#NAVIGATOR_FLAGS.OpenDoor}` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json | wartości DetourNavigator |
| `nearby.AreaCosts.@{#NAVIGATOR_FLAGS.UsePathgrid}` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json | wartości DetourNavigator |
| `nearby.FindPathOptions` | typ | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.FindPathOptions.use.` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.FindPathOptions.@{#NAVIGATOR_FLAGS}` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json | wartości DetourNavigator |
| `nearby.FindPathOptions.area.` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.FindPathOptions.allowed` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.FindPathOptions.possible.` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.NavMeshOptions` | typ | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.NavMeshOptions.use.` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.NavMeshOptions.@{#NAVIGATOR_FLAGS}` | pole | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json | wartości DetourNavigator |
| `nearby.FindNearestNavMeshPositionOptions` | typ | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.NavMeshOptions.around` | pole | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.findPath` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.findRandomPointAroundCircle` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |
| `nearby.castNavigationRay` | funkcja | zgodne | tools/lua_compare/cases/world.json, godot/tests/test_lua_nav.gd | DetourNavigator::raycast: wielokąt startowy w półwymiarach agenta, przejście przez wielokąty siatki portu wzdłuż odcinka (najwyżej 16), wynik – najbliższy punkt ostatniego wielokąta do końca odcinka; flagi i granice agenta jak findPath |
| `nearby.findNearestNavMeshPosition` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/localapi.json | MWNavmesh: siatka dla granic agenta (warianty komórki – wnętrza: granice aktorów sceny, świat: domyślne, inne → NavMeshNotFound/StartPolygonNotFound w budowie), koszty obszarów (mapy zapytań z kosztami regionów i połączeń: podłoże/woda/drzwi/siatka ścieżek), flagi Walk/Swim/OpenDoor/UsePathgrid jako warstwy nawigacji; test test_lua_nav (porównanie z OpenMW niemożliwe 1:1 – inna implementacja rastra siatki) |

## `openmw.postprocessing`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `postprocessing.Shader` | typ | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.name` | pole | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.description` | pole | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.author` | pole | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.version` | pole | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.load` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.getChain` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.enable` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.disable` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.isEnabled` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setBool` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setInt` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setFloat` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setVector2` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setVector3` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setVector4` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setIntArray` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setFloatArray` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setVector2Array` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setVector3Array` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |
| `postprocessing.Shader.setVector4Array` | funkcja | zgodne | godot/tests/test_lua_postfx.gd, tools/lua_compare/cases/localapi.json | techniki .omwfx na kompozytorze: przebiegi rastrowe (shader wierzchołków własny albo domyślny, fragmenty, mieszanie blend), nagłówek Fx::Pass (OMW_*, omw_Get*: głębia, położenie w świecie MW, normalne pass_normals, zniekształcenia, adaptacja oka HDR – LuminanceCalculator, światła pass_lights), bufory wymiany i mResolve jak PingPongCanvas, render targety (format, filtry, zawijanie, mipmapy, clear_color), samplery 1D/2D/3D z VFS; bloki compute odrzucane (OpenMW 0.51 ich nie wykonuje); test_lua_postfx (35) |

## `openmw.self`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `self.isActive` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/localapi.json |  |
| `self.object` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `self.controls` | pole | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |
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
| `self.enableAI` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/controls.json | Actors::updateLuaControls (blok A) |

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
| `types.Actor` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Actor.getEncumbrance` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getCapacity` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getBarterGold` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.setBarterGold` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.isDead` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Actor.isDeathFinished` | funkcja | zgodne | godot/tests/test_lua_lifecycle.gd, tools/lua_compare/cases/localapi.json | koniec animacji śmierci (notifyDied) |
| `types.Actor.getPathfindingAgentBounds` | funkcja | zgodne | godot/tests/test_lua_nav.gd, tools/lua_compare/cases/world.json |  |
| `types.Actor.isInActorsProcessingRange` | funkcja | zgodne | godot/tests/test_lua_ai.gd, tools/lua_compare/cases/localapi.json | odległość od gracza ≤ zasięg przetwarzania aktorów (MWAi.processing_range) |
| `types.Actor.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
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
| `types.STANCE` | typ | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.STANCE.Nothing` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.STANCE.Nothing` |
| `types.STANCE.Weapon` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.STANCE.Weapon` |
| `types.STANCE.Spell` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Actor.STANCE.Spell` |
| `types.Actor.STANCE` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Actor.canMove` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/localapi.json | martwy / sparaliżowany → false |
| `types.Actor.getRunSpeed` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getWalkSpeed` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getCurrentSpeed` | funkcja | zgodne | tools/lua_compare/cases/controls.json | Actor::getCurrentSpeed: getMaxSpeed (chód/bieg bez skradania/pływanie/lewitacja; 0 – paraliż, powalenie, śmierć) × min(/ruch/, 1), × 0,75 w bok; porównanie: chód naprzód = getWalkSpeed, ruch w bok 0,75 |
| `types.Actor.isOnGround` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.isSwimming` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.Actor.getStance` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/localapi.json |  |
| `types.Actor.setStance` | funkcja | zgodne | godot/tests/test_lua_controls.gd, tools/lua_compare/cases/localapi.json |  |
| `types.Actor.setKnockedDown` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.Actor.getKnockedDown` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.Actor.setHitRecovery` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.Actor.getHitRecovery` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.Actor.hasEquipped` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/localapi.json |  |
| `types.EquipmentTable` | typ | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | typ/pole pomocnicze dokumentacji – types.Actor.getEquipment |
| `types.Actor.getEquipment` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.Actor.setEquipment` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.Actor.getSelectedSpell` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.Actor.setSelectedSpell` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.Actor.clearSelectedCastable` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.Actor.getSelectedEnchantedItem` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/localapi.json | gracz: wybór przedmiotu w oknie magii |
| `types.Actor.setSelectedEnchantedItem` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/localapi.json | gracz: wybór przedmiotu w oknie magii |
| `types.Actor.activeEffects` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects` | typ | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.getEffect` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.remove` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.set` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.ActorActiveEffects.modify` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | MagicEffects aktora portu (czary, ekwipunek, modifyBase); nazwa i klucz pairs jak EffectKey::toString (GMST); remove – ActiveSpells::purgeEffect portu (wszystkie argumenty) |
| `types.Actor.activeSpells` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorActiveSpells` | typ | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorActiveSpells.isSpellActive` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorActiveSpells.getByActiveSpellId` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorActiveSpells.remove` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorActiveSpells.add` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json | Flag_Lua/Flag_Temporary, stackable; ignoreReflect/ignoreSpellAbsorption/ignoreResistances jako flagi efektu w applyProtections i odpornościach; składnik – rollIngredientEffect celu dla każdego indeksu (miejsce IRDT), błąd „Index out of range”, quiet – bez komunikatu sNotifyMessage50 |
| `types.Actor.spells` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorSpells` | typ | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorSpells.add` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorSpells.remove` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorSpells.clear` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
| `types.ActorSpells.canUsePower` | funkcja | zgodne | godot/tests/test_lua_spells.gd, tools/lua_compare/cases/spells.json |  |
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
| `types.LevelStat` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.LevelStat.current` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.LevelStat.progress` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.LevelStat.skillIncreasesForAttribute` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.LevelStat.skillIncreasesForSpecialization` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.DynamicStat` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.DynamicStat.base` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.DynamicStat.current` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.DynamicStat.modifier` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStat` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStat.base` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStat.damage` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStat.modified` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStat.modifier` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStat` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStat.base` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStat.damage` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStat.modified` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStat.modifier` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStat.progress` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AIStat` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AIStat.base` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AIStat.modifier` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AIStat.modified` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.ReputationStat` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.ReputationStat.current` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.DynamicStats` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.DynamicStats.health` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.DynamicStats.magicka` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.DynamicStats.fatigue` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AIStats` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AIStats.alarm` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AIStats.fight` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AIStats.flee` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AIStats.hello` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | NPC: podstawa jak SetFight/ModFight (stan rozmów), modyfikator efektów, reputacja z iAutoRepFacMod/iAutoRepLevMod; zapis tylko z własnego skryptu lokalnego (jak OpenMW) |
| `types.AttributeStats` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.strength` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.intelligence` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.willpower` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.agility` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.speed` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.endurance` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.personality` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.AttributeStats.luck` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.block` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.armorer` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.mediumarmor` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.heavyarmor` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.bluntweapon` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.longblade` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.axe` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.spear` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.athletics` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.enchant` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.destruction` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.alteration` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.illusion` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.conjuration` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.mysticism` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.restoration` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.alchemy` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.unarmored` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.security` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.sneak` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.acrobatics` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.lightarmor` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.shortblade` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.marksman` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.mercantile` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.speechcraft` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.SkillStats.handtohand` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.ActorStats` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.ActorStats.dynamic` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.ActorStats.attributes` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.ActorStats.ai` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.ActorStats.level` | funkcja | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.Actor.stats` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.NpcStats` | typ | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.NpcStats.skills` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.NpcStats.reputation` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.Item` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Item.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Item.getEnchantmentCharge` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Item.isRestocking` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, godot/tests/test_trade.gd, tools/lua_compare/cases/localapi.json | NPCO z liczbą ujemną – stos uzupełniany kupca (handel nie zmniejsza zapasu) |
| `types.Item.setEnchantmentCharge` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Item.isCarriable` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | typ/pole pomocnicze dokumentacji – types.NPC.objectIsInstance |
| `types.Item.itemData` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData` | typ | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData.condition` | pole | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData.enchantmentCharge` | pole | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.ItemData.soul` | pole | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.Item.levelledItems` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledList` | typ | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledList.createRecordDraft` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledList.records` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledList.record` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledListRecord` | typ | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledListRecord.id` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledListRecord.chanceNone` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledListRecord.calculateFromAllLevels` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledListRecord.calculateForEach` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledListRecord.items` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.ItemLevelledListRecord.getRandomId` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.Creature` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Creature.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Creature.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_drafts.gd, tools/lua_compare/cases/drafts.json | szablon, pola, walidacja frakcji i rangi, usługi; world.createRecord i createObject nowego aktora |
| `types.Creature.records` | pole | zgodne | tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie pola rekordu (w tym servicesOffered, travelDestinations, attack) |
| `types.Creature.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.CreatureTYPE` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE` |
| `types.CreatureTYPE.Creatures` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Creatures` |
| `types.CreatureTYPE.Daedra` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Daedra` |
| `types.CreatureTYPE.Undead` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Undead` |
| `types.CreatureTYPE.Humanoid` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Creature.TYPE.Humanoid` |
| `types.Creature.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Creature.record` | funkcja | zgodne | tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie pola rekordu (w tym servicesOffered, travelDestinations, attack) |
| `types.CreatureAttack` | typ | zgodne | tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie pola rekordu (w tym servicesOffered, travelDestinations, attack) |
| `types.CreatureAttack.minDamage` | pole | zgodne | tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie pola rekordu (w tym servicesOffered, travelDestinations, attack) |
| `types.CreatureAttack.maxDamage` | pole | zgodne | tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie pola rekordu (w tym servicesOffered, travelDestinations, attack) |
| `types.CreatureRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.baseCreature` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.soulValue` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.type` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.baseGold` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.combatSkill` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.magicSkill` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.stealthSkill` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.attack` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.#boolean>` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.travelDestinations` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.canFly` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.canSwim` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.canWalk` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.canUseWeapons` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.isBiped` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.isEssential` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.isPersistent` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.isRespawning` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.CreatureRecord.bloodType` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NPC` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.NPC.baseType` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | typ/pole pomocnicze dokumentacji – types.NPC.objectIsInstance |
| `types.NPC.stats` | pole | zgodne | tools/lua_compare/cases/npcstats.json, tools/lua_compare/cases/api11b.json, godot/tests/test_lua_api.gd | gracz i NPC/stworzenie: base/modifier/damage/progress/current zapisywane w mechanice portu (warstwa MWScript: walka, magia, AI); kolejność zapisów StatUpdateAction jak std::map<CachedStat>; porównania api11b i npcstats |
| `types.NPC.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_drafts.gd, tools/lua_compare/cases/drafts.json | szablon, pola, walidacja frakcji i rangi, usługi; world.createRecord i createObject nowego aktora |
| `types.NPC.records` | pole | zgodne | tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie pola rekordu (w tym servicesOffered, travelDestinations, attack) |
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
| `types.NPC.setBaseDisposition` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/coreapi.json |  |
| `types.NPC.modifyBaseDisposition` | funkcja | zgodne | tools/lua_compare/cases/actortypes.json |  |
| `types.NPC.classes` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | id, name, attributes, majorSkills, minorSkills, specialization, isPlayable |
| `types.Classes.records` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | typ/pole pomocnicze dokumentacji – types.NPC.classes |
| `types.Classes.record` | funkcja | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | typ/pole pomocnicze dokumentacji – types.NPC.classes |
| `types.ClassRecord` | typ | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.id` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.name` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.attributes` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.majorSkills` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.minorSkills` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.description` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.isPlayable` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.ClassRecord.specialization` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json |  |
| `types.NPC.isWerewolf` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.NPC.setWerewolf` | funkcja | zgodne | godot/scripts/mw/mw_scripts.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.NPC.record` | funkcja | zgodne | tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie pola rekordu (w tym servicesOffered, travelDestinations, attack) |
| `types.NPC.races` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | id, name, skills, isPlayable, isBeast, height, weight, attributes; spells – lista id |
| `types.Races.records` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | typ/pole pomocnicze dokumentacji – types.NPC.races |
| `types.Races.record` | funkcja | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | typ/pole pomocnicze dokumentacji – types.NPC.races |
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
| `types.GenderedNumber` | typ | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | typ/pole pomocnicze dokumentacji – types.NPC.races |
| `types.GenderedNumber.male` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | typ/pole pomocnicze dokumentacji – types.NPC.races |
| `types.GenderedNumber.female` | pole | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/api11b.json | typ/pole pomocnicze dokumentacji – types.NPC.races |
| `types.NpcRecord` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.race` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.class` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.hair` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.head` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.primaryFaction` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.primaryFactionRank` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.baseGold` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.baseDisposition` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.isMale` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.#boolean>` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.travelDestinations` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.isEssential` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.isRespawning` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.isPersistent` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.isAutocalc` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.NpcRecord.bloodType` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.TravelDestination` | typ | zgodne | tools/lua_compare/cases/records.json |  |
| `types.TravelDestination.cellId` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.TravelDestination.position` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.TravelDestination.rotation` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Player` | pole | zgodne | tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/types_d.json | tabela typu (tostring, baseType, objectIsInstance) jak OpenMW; funkcje – osobne wiersze |
| `types.PLAYER` | typ | zgodne | tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/types_d.json | = `types.Player`; tabela typu (tostring, baseType, objectIsInstance) jak OpenMW; funkcje – osobne wiersze |
| `types.PLAYER.baseType` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | typ/pole pomocnicze dokumentacji – types.NPC.objectIsInstance |
| `types.PLAYER.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | typ/pole pomocnicze dokumentacji – types.NPC.objectIsInstance |
| `types.PLAYER.getCrimeLevel` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.PLAYER.setCrimeLevel` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Player.setCrimeLevel` |
| `types.OFFENSE_TYPE_IDS` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE` |
| `types.OFFENSE_TYPE_IDS.Theft` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Theft` |
| `types.OFFENSE_TYPE_IDS.Assault` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Assault` |
| `types.OFFENSE_TYPE_IDS.Murder` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Murder` |
| `types.OFFENSE_TYPE_IDS.Trespassing` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Trespassing` |
| `types.OFFENSE_TYPE_IDS.SleepingInOwnedBed` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.SleepingInOwnedBed` |
| `types.OFFENSE_TYPE_IDS.Pickpocket` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE.Pickpocket` |
| `types.PLAYER.OFFENSE_TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.OFFENSE_TYPE` |
| `types.PLAYER.isCharGenFinished` | funkcja | zgodne | godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | = `types.Player.isCharGenFinished`; CharGenState == -1 |
| `types.PLAYER.isTeleportingEnabled` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Player.isTeleportingEnabled` |
| `types.PLAYER.setTeleportingEnabled` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Player.setTeleportingEnabled` |
| `types.PLAYER.quests` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json | = `types.Player.quests` |
| `types.PLAYER.addTopic` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Player.addTopic` |
| `types.PLAYER.journal` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json | = `types.Player.journal` |
| `types.PlayerJournal.journalTextEntries` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournal.topics` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopic` | typ | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopic.id` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopic.name` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopic.entries` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopicEntry` | typ | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopicEntry.text` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopicEntry.actor` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTopicEntry.id` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTextEntry` | typ | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTextEntry.text` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTextEntry.questId` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTextEntry.day` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTextEntry.month` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTextEntry.dayOfMonth` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PlayerJournalTextEntry.id` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PLAYERQuest` | typ | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PLAYERQuest.id` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PLAYERQuest.stage` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PLAYERQuest.started` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PLAYERQuest.finished` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PLAYERQuest.addJournalEntry` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/journal.json |  |
| `types.PLAYER.getControlSwitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.PLAYER.setControlSwitch` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.ControlSwitch` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.move` |
| `types.CONTROL_SWITCH` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.CONTROL_SWITCH.move` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.move` |
| `types.CONTROL_SWITCH.attack` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.attack` |
| `types.CONTROL_SWITCH.jump` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.jump` |
| `types.CONTROL_SWITCH.direction` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.direction` |
| `types.CONTROL_SWITCH.magic` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.magic` |
| `types.CONTROL_SWITCH.view` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.view` |
| `types.CONTROL_SWITCH.time` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Player.CONTROL_SWITCH.time` |
| `types.PLAYER.CONTROL_SWITCH` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.PLAYER.getBirthSign` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Player.getBirthSign` |
| `types.PLAYER.setBirthSign` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Player.setBirthSign` |
| `types.PLAYER.birthSigns` | pole | zgodne | tools/lua_compare/cases/records.json | = `types.Player.birthSigns` |
| `types.BirthSigns.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.BirthSigns.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.BirthSignRecord` | typ | zgodne | tools/lua_compare/cases/records.json | texture: katalog textures/ i .dds bez sprawdzania VFS (OpenMW wraca do .tga, gdy jest tylko .tga) |
| `types.BirthSignRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json | texture: katalog textures/ i .dds bez sprawdzania VFS (OpenMW wraca do .tga, gdy jest tylko .tga) |
| `types.BirthSignRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json | texture: katalog textures/ i .dds bez sprawdzania VFS (OpenMW wraca do .tga, gdy jest tylko .tga) |
| `types.BirthSignRecord.description` | pole | zgodne | tools/lua_compare/cases/records.json | texture: katalog textures/ i .dds bez sprawdzania VFS (OpenMW wraca do .tga, gdy jest tylko .tga) |
| `types.BirthSignRecord.texture` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_types_d.gd | Misc::ResourceHelpers::correctTexturePath ze spisem obrazów VFS z konwersji (world/vfs_images.json): .dds, oryginalne rozszerzenie, plik w textures/; ikony (correctIconPath) i tekstury pogody tak samo |
| `types.BirthSignRecord.spells` | pole | zgodne | tools/lua_compare/cases/records.json | texture: katalog textures/ i .dds bez sprawdzania VFS (OpenMW wraca do .tga, gdy jest tylko .tga) |
| `types.PLAYER.sendMenuEvent` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.Armor` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Armor.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Armor.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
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
| `types.Armor.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Armor.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Armor.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.ArmorRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.enchant` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.type` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.health` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.baseArmor` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ArmorRecord.enchantCapacity` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Armor.createRecordDraft` | funkcja | zgodne | tools/lua_compare/cases/world.json |  |
| `types.BodyPart` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPart.records` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPart.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord` | typ | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord.id` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord.race` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord.model` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord.isFemale` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord.isPlayable` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord.isVampire` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.BodyPartRecord.type` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.Book` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Book.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Book.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Book.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Book.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.BookRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.enchant` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.text` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.skill` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.isScroll` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.BookRecord.enchantCapacity` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Book.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Clothing` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Clothing.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Clothing.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Clothing.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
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
| `types.Clothing.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Clothing.createRecordDraft` | funkcja | zgodne | tools/lua_compare/cases/world.json |  |
| `types.ClothingRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.enchant` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.type` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ClothingRecord.enchantCapacity` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Ingredient` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Ingredient.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Ingredient.createRecordDraft` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `types.Ingredient.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Ingredient.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Ingredient.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.IngredientRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.IngredientRecord.effects` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Lockable` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.LOCKABLE.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json | typ/pole pomocnicze dokumentacji – types.NPC.objectIsInstance |
| `types.LOCKABLE.getKeyRecord` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Lockable.getKeyRecord` |
| `types.LOCKABLE.setKeyRecord` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Lockable.setKeyRecord` |
| `types.LOCKABLE.getTrapSpell` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Lockable.getTrapSpell` |
| `types.LOCKABLE.setTrapSpell` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json | = `types.Lockable.setTrapSpell` |
| `types.LOCKABLE.getLockLevel` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.LOCKABLE.isLocked` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.LOCKABLE.lock` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.LOCKABLE.unlock` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/combat.json |  |
| `types.Light` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Light.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Light.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Light.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Light.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Light.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.LightRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.sound` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.duration` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.radius` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.color` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isCarriable` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isDynamic` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isFire` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isFlicker` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isFlickerSlow` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isNegative` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isOffByDefault` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isPulse` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LightRecord.isPulseSlow` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Miscellaneous` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Miscellaneous.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Miscellaneous.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Miscellaneous.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Miscellaneous.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Miscellaneous.getSoul` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Miscellaneous.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Miscellaneous.setSoul` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.MiscellaneousRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.MiscellaneousRecord.isKey` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Potion` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Potion.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Potion.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Potion.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Potion.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Potion.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.PotionRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.effects` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.PotionRecord.isAutocalc` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Weapon` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Weapon.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Weapon.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Weapon.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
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
| `types.Weapon.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.WeaponRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.enchant` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.isMagical` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.isSilver` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.type` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.health` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.speed` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.reach` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.enchantCapacity` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.chopMinDamage` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.chopMaxDamage` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.slashMinDamage` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.slashMaxDamage` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.thrustMinDamage` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.WeaponRecord.thrustMaxDamage` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Weapon.createRecordDraft` | funkcja | zgodne | tools/lua_compare/cases/world.json |  |
| `types.Apparatus` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Apparatus.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Apparatus.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Apparatus.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.ApparatusTYPE` | typ | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE` |
| `types.ApparatusTYPE.MortarPestle` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.MortarPestle` |
| `types.ApparatusTYPE.Alembic` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.Alembic` |
| `types.ApparatusTYPE.Calcinator` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.Calcinator` |
| `types.ApparatusTYPE.Retort` | pole | zgodne | tools/lua_compare/cases/constants.json | = `types.Apparatus.TYPE.Retort` |
| `types.Apparatus.TYPE` | pole | zgodne | tools/lua_compare/cases/constants.json |  |
| `types.Apparatus.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.ApparatusRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.type` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ApparatusRecord.quality` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Lockpick` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Lockpick.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Lockpick.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Lockpick.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Lockpick.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.LockpickRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.maxCondition` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LockpickRecord.quality` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Probe` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Probe.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Probe.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Probe.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Probe.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Probe.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.ProbeRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.maxCondition` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ProbeRecord.quality` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Repair` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Repair.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Repair.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Repair.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Repair.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.RepairRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.icon` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.maxCondition` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.value` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.RepairRecord.quality` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Activator` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Activator.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Activator.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Activator.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.ActivatorRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ActivatorRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ActivatorRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ActivatorRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ActivatorRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Activator.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Container` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Container.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Container.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Container.content` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Container.createRecordDraft` | funkcja | zgodne | tools/lua_compare/cases/world.json |  |
| `types.Container.inventory` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Container.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Container.getEncumbrance` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Container.getCapacity` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Container.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.ContainerRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ContainerRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ContainerRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ContainerRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ContainerRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ContainerRecord.weight` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ContainerRecord.isOrganic` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.ContainerRecord.isRespawning` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Door` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Door.baseType` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.DoorSTATE` | typ | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorSTATE.Idle` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorSTATE.Opening` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorSTATE.Closing` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.STATE` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Door.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Door.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Door.isTeleport` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `types.Door.destPosition` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Door.destRotation` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Door.destCell` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `types.Door.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Door.getDoorState` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.isOpen` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.isClosed` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.Door.activateDoor` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | stany drzwi portu (MWDoors) |
| `types.DoorRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.DoorRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.DoorRecord.name` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.DoorRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.DoorRecord.mwscript` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.DoorRecord.openSound` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.DoorRecord.closeSound` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.Static` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/actortypes.json, tools/lua_compare/cases/drafts.json | tabela typu tylko do odczytu, tostring = nazwa typu (types.cpp addType) |
| `types.Static.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_content.gd, tools/lua_compare/cases/world.json |  |
| `types.Static.records` | pole | zgodne | tools/lua_compare/cases/records.json |  |
| `types.Static.objectIsInstance` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.Static.record` | funkcja | zgodne | tools/lua_compare/cases/records.json |  |
| `types.StaticRecord` | typ | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.StaticRecord.id` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.StaticRecord.model` | pole | zgodne | tools/lua_compare/cases/records.json, godot/tests/test_lua_content.gd |  |
| `types.LevelledCreature` | pole | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledList` | typ | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
| `types.CreatureLevelledList.createRecordDraft` | funkcja | zgodne | godot/tests/test_lua_cells.gd, tools/lua_compare/cases/world.json |  |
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
| `types.ESM4Activator` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Ammunition` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Armor` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Book` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Clothing` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Flora` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Terminal` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Ingredient` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4ItemMod` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Light` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Miscellaneous` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4MovableStatic` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Potion` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Static` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4StaticCollection` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Weapon` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Terminal.records` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Terminal.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.ESM4Terminal.record` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord` | typ | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.id` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.editorId` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.name` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.model` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.text` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4TerminalRecord.resultText` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.baseType` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.ESM4Door.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `types.ESM4Door.isTeleport` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.destPosition` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.destRotation` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.destCell` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.record` | funkcja | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4Door.records` | pole | zgodne | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json, tools/lua_compare/cases/coreapi.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord` | typ | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.id` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.name` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.model` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.openSound` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |
| `types.ESM4DoorRecord.closeSound` | pole | zaimplementowane | godot/tests/test_lua_activation.gd, tools/lua_compare/cases/activation.json | port wczytuje tylko ESM3: brak obiektów i rekordów ESM4 (jak OpenMW bez plików ESM4) |

## `openmw.ui`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `ui.CursorMode` | typ | zgodne | tools/lua_compare/cases/api052.json |  |
| `ui.CursorMode.The` | pole | zgodne | tools/lua_compare/cases/api052.json |  |
| `ui.setCursorMode` | funkcja | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.getCursorMode` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `ui.setCursorPosition` | funkcja | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.getCursorPosition` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `ui.setCursorVisible` | funkcja | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.getCursorVisible` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `ui.setCursor` | funkcja | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.getCursor` | funkcja | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.TYPE` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.ALIGNMENT` | typ | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.ALIGNMENT.Start` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.ALIGNMENT.Center` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.ALIGNMENT.End` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | Start = 0, Center = 1, End = 2 (LuaUi::Alignment) – wcześniej nazwy; błąd znaleziony porównaniem |
| `ui.layers` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.TYPE.Base` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Display` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Accepts` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Can` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Displays` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Aligns` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.TYPE.Automatically` | pole | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.showMessage` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.CONSOLE_COLOR` | pole | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Default` | pole | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Error` | pole | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Success` | pole | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.CONSOLE_COLOR.Info` | pole | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.printToConsole` | funkcja | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.setConsoleMode` | funkcja | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.setConsoleSelectedObject` | funkcja | zgodne | godot/tests/test_lua_console.gd, tools/lua_compare/cases/localapi.json | konsola portu (mw_console.gd), tryby Lua z wbudowanych console/*.lua |
| `ui.screenSize` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json |  |
| `ui.content` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.create` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.getElements` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `ui.registerSettingsPage` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.removeSettingsPage` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions.name` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions.searchHints` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.SettingsPageOptions.element` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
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
| `ui.Layer` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layer.name` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layer.size` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers.indexOf` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers.insertAfter` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Layers.insertBefore` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/localapi.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.Content` | typ | oryginał | godot/tests/test_lua_builtin.gd | components/lua_ui/content.lua |
| `ui.Content.__index` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Content.insert` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Content.add` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Content.indexOf` | funkcja | oryginał | godot/tests/test_lua_builtin.gd, tools/lua_compare/cases/api11b.json | components/lua_ui/content.lua bez zmian |
| `ui.Element` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Element.update` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Element.destroy` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.Element.layout` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.MouseEvent` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/inputev.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.MouseEvent.position` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/inputev.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.MouseEvent.offset` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/inputev.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.MouseEvent.button` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json, tools/lua_compare/cases/inputev.json | element.cpp przeniesiony do Lua (szablony, gniazda, zdarzenia z propagacją, updateChildren/updateCoord przy budowie); widżety w Godocie (mw_lua_ui.gd); warstwy openmw_layers.xml przeplecione z oknami portu. Układ okna PCP porównany ze zrzutem OpenMW 0.51 (pcp) – zgodny poza teksturami gry i metryką czcionki (±3 px) |
| `ui.MouseWheelEvent` | typ | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.MouseWheelEvent.position` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.MouseWheelEvent.delta` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.texture` | funkcja | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResource` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResource.path` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResource.offset` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResource.size` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions` | typ | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions.path` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions.offset` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.TextureResourceOptions.size` | pole | zgodne | godot/tests/test_lua_builtin.gd, godot/tests/test_lua_pcp.gd, tools/lua_compare/cases/pcp.json | element.cpp przeniesiony do Lua; widżety Godota (mw_lua_ui.gd) z przycinaniem do rodzica jak MyGUI; warstwy openmw_layers.xml przeplecione z oknami portu. Okno PCP z teksturami testowymi porównane automatycznie ze zrzutem OpenMW 0.51 (pcp shot_check: średnia różnica 12,1, piksele > 40: 7,3 %) |
| `ui.cursor` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `ui.CursorResource` | typ | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResource.name` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResource.path` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResource.size` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResource.hotspot` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResource.rotation` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResourceOptions` | typ | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResourceOptions.name` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResourceOptions.path` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResourceOptions.size` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResourceOptions.hotspot` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |
| `ui.CursorResourceOptions.rotation` | pole | zaimplementowane | godot/tests/test_lua_ui052.gd |  |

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
| `world.players` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.mwscript` | pole | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.MWScriptFunctions` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.MWScriptVariables` | typ | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.MWScriptFunctions.getLocalScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScriptFunctions.runLocalScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScriptFunctions.pauseLocalScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScriptFunctions.resumeLocalScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScriptFunctions.getGlobalVariables` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.MWScriptFunctions.getGlobalScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScriptFunctions.startGlobalScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScriptFunctions.stopGlobalScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScriptFunctions.runResultScript` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScript` | typ | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScript.recordId` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScript.object` | pole | zgodne | tools/lua_compare/cases/types_d.json | lokalny – obiekt skryptu; globalny – cel StartScript (GlobalScriptDesc::mTarget, także ImplicitRef skryptu lokalnego) |
| `world.MWScript.player` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScript.isRunning` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.MWScript.variables` | pole | zgodne | godot/tests/test_lua_types_d.gd, tools/lua_compare/cases/types_d.json |  |
| `world.getCellByName` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.getCellById` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.getExteriorCell` | funkcja | zgodne | godot/tests/test_lua_api.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.cells` | pole | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.getSimulationTime` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.getSimulationTimeScale` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.setSimulationTimeScale` | funkcja | zgodne | godot/tests/test_lua_pause.gd, tools/lua_compare/cases/coreapi.json | Engine.time_scale |
| `world.getGameTime` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.getGameTimeScale` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.setGameTimeScale` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.isWorldPaused` | funkcja | zgodne | tools/lua_compare/cases/partials.json | porównanie z OpenMW (przypadek partials) |
| `world.pause` | funkcja | zgodne | godot/tests/test_lua_pause.gd, tools/lua_compare/cases/coreapi.json | świat, fizyka, AI, animacje stoją; MWScript i GUI działają (Engine::frame) |
| `world.unpause` | funkcja | zgodne | godot/tests/test_lua_pause.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.getPausedTags` | funkcja | zgodne | godot/tests/test_lua_pause.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.getObjectsInRange` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `world.getObjectByFormId` | funkcja | zgodne | tools/lua_compare/cases/types_d.json |  |
| `world.getObjectsByRecordId` | funkcja | zgodne | tools/lua_compare/cases/api052.json |  |
| `world.createObject` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `world.createRecord` | funkcja | zgodne | tools/lua_compare/cases/world.json, tools/lua_compare/cases/records.json, tools/lua_compare/cases/drafts.json | wszystkie typy z createRecordDraft (także Spell, Enchantment, NPC, Creature) |
| `world.vfx` | pole | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/coreapi.json | World::spawnEffect/removeEffect (blok B) |
| `world.VFX.spawn` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.VFX.remove` | funkcja | zgodne | godot/tests/test_lua_combat.gd, tools/lua_compare/cases/coreapi.json |  |
| `world.advanceTime` | funkcja | zgodne | godot/tests/test_lua_types_d.gd, godot/tests/test_fast_forward.gd, tools/lua_compare/cases/types_d.json | kalendarz, pora dnia, pogoda, ładowanie przedmiotów (czas / skala czasu), fastForwardAi |
