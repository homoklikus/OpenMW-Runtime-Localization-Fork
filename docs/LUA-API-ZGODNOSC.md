# Zgodność API Lua OpenMW 0.51 – OpenMWGodot

Plik generowany: `python3 tools/lua_api_table.py` (lista symboli z dokumentacji API OpenMW 0.51 – `files/lua_api/openmw/*.lua`, stan z `tools/lua_api_status.json`). Nie edytować ręcznie.

Statusy: **oryginał** – kod OpenMW bez zmian (components/lua); **zgodne** – implementacja portu z testem regresji i porównaniem z OpenMW przez MCP; **zaimplementowane** – test regresji, bez porównania; **częściowe** – ograniczenia w uwagach; **brak**; **nie dotyczy**.

## Podsumowanie

| Moduł | Kontekst | oryginał | zgodne | zaimplementowane | częściowe | brak | nie dotyczy | razem |
|---|---|---|---|---|---|---|---|---|
| `openmw.ambient` | menu, player | 0 | 0 | 0 | 0 | 12 | 0 | 12 |
| `openmw.animation` | local | 0 | 0 | 0 | 0 | 51 | 0 | 51 |
| `openmw.async` | global, menu, local, player, load | 6 | 0 | 0 | 0 | 0 | 0 | 6 |
| `openmw.camera` | player | 0 | 0 | 0 | 0 | 49 | 0 | 49 |
| `openmw.content` | load | 0 | 0 | 0 | 0 | 34 | 0 | 34 |
| `openmw.core` | global, menu, local, player, load | 0 | 12 | 30 | 26 | 554 | 0 | 622 |
| `openmw.debug` | player | 0 | 0 | 0 | 0 | 27 | 0 | 27 |
| `openmw.input` | menu, player | 0 | 0 | 0 | 0 | 233 | 0 | 233 |
| `openmw.interfaces` | global, menu, local, player | 0 | 0 | 0 | 0 | 12 | 0 | 12 |
| `openmw.markup` | global, menu, local, player, load | 0 | 0 | 0 | 0 | 2 | 0 | 2 |
| `openmw.menu` | menu | 0 | 0 | 0 | 0 | 20 | 0 | 20 |
| `openmw.nearby` | local | 0 | 0 | 2 | 4 | 66 | 0 | 72 |
| `openmw.postprocessing` | player | 0 | 0 | 0 | 0 | 21 | 0 | 21 |
| `openmw.self` | local | 0 | 0 | 1 | 0 | 17 | 0 | 18 |
| `openmw.storage` | global, menu, local, player, load | 0 | 0 | 0 | 0 | 18 | 0 | 18 |
| `openmw.types` | global, local, player | 0 | 7 | 4 | 76 | 694 | 0 | 781 |
| `openmw.ui` | menu, player | 0 | 0 | 0 | 0 | 72 | 0 | 72 |
| `openmw.util` | global, menu, local, player, load | 100 | 0 | 0 | 0 | 0 | 0 | 100 |
| `openmw.vfs` | global, menu, local, player, load | 0 | 0 | 0 | 0 | 11 | 0 | 11 |
| `openmw.world` | global | 0 | 2 | 7 | 12 | 14 | 0 | 35 |
| **razem** | | **106** | **21** | **44** | **118** | **1907** | **0** | **2196** |

## `openmw.ambient`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `ambient.playSound` | funkcja | brak |  |  |
| `ambient.playSoundFile` | funkcja | brak |  |  |
| `ambient.stopSound` | funkcja | brak |  |  |
| `ambient.stopSoundFile` | funkcja | brak |  |  |
| `ambient.isSoundPlaying` | funkcja | brak |  |  |
| `ambient.isSoundFilePlaying` | funkcja | brak |  |  |
| `ambient.streamMusic` | funkcja | brak |  |  |
| `ambient.stopMusic` | funkcja | brak |  |  |
| `ambient.isMusicPlaying` | funkcja | brak |  |  |
| `ambient.say` | funkcja | brak |  |  |
| `ambient.stopSay` | funkcja | brak |  |  |
| `ambient.Sound.isSayActive` | funkcja | brak |  |  |

## `openmw.animation`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `animation.PRIORITY` | pole | brak |  |  |
| `animation.Priority` | typ | brak |  |  |
| `animation.Priority.Default` | pole | brak |  |  |
| `animation.Priority.WeaponLowerBody` | pole | brak |  |  |
| `animation.Priority.SneakIdleLowerBody` | pole | brak |  |  |
| `animation.Priority.SwimIdle` | pole | brak |  |  |
| `animation.Priority.Jump` | pole | brak |  |  |
| `animation.Priority.Movement` | pole | brak |  |  |
| `animation.Priority.Hit` | pole | brak |  |  |
| `animation.Priority.Weapon` | pole | brak |  |  |
| `animation.Priority.Block` | pole | brak |  |  |
| `animation.Priority.Knockdown` | pole | brak |  |  |
| `animation.Priority.Torch` | pole | brak |  |  |
| `animation.Priority.Storm` | pole | brak |  |  |
| `animation.Priority.Death` | pole | brak |  |  |
| `animation.Priority.Scripted` | pole | brak |  |  |
| `animation.BLEND_MASK` | pole | brak |  |  |
| `animation.BlendMask` | typ | brak |  |  |
| `animation.BlendMask.LowerBody` | pole | brak |  |  |
| `animation.BlendMask.Torso` | pole | brak |  |  |
| `animation.BlendMask.LeftArm` | pole | brak |  |  |
| `animation.BlendMask.RightArm` | pole | brak |  |  |
| `animation.BlendMask.UpperBody` | pole | brak |  |  |
| `animation.BlendMask.All` | pole | brak |  |  |
| `animation.BONE_GROUP` | pole | brak |  |  |
| `animation.BoneGroup` | typ | brak |  |  |
| `animation.BoneGroup.LowerBody` | pole | brak |  |  |
| `animation.BoneGroup.Torso` | pole | brak |  |  |
| `animation.BoneGroup.LeftArm` | pole | brak |  |  |
| `animation.BoneGroup.RightArm` | pole | brak |  |  |
| `animation.hasAnimation` | funkcja | brak |  |  |
| `animation.skipAnimationThisFrame` | funkcja | brak |  |  |
| `animation.getTextKeyTime` | funkcja | brak |  |  |
| `animation.isPlaying` | funkcja | brak |  |  |
| `animation.getCurrentTime` | funkcja | brak |  |  |
| `animation.isLoopingAnimation` | funkcja | brak |  |  |
| `animation.cancel` | funkcja | brak |  |  |
| `animation.setLoopingEnabled` | funkcja | brak |  |  |
| `animation.getCompletion` | funkcja | brak |  |  |
| `animation.getLoopCount` | funkcja | brak |  |  |
| `animation.getSpeed` | funkcja | brak |  |  |
| `animation.setSpeed` | funkcja | brak |  |  |
| `animation.clearAnimationQueue` | funkcja | brak |  |  |
| `animation.playQueued` | funkcja | brak |  |  |
| `animation.playBlended` | funkcja | brak |  |  |
| `animation.hasGroup` | funkcja | brak |  |  |
| `animation.hasBone` | funkcja | brak |  |  |
| `animation.getActiveGroup` | funkcja | brak |  |  |
| `animation.addVfx` | funkcja | brak |  |  |
| `animation.removeVfx` | funkcja | brak |  |  |
| `animation.removeAllVfx` | funkcja | brak |  |  |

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
| `camera.Mode` | typ | brak |  |  |
| `camera.MODE` | typ | brak |  |  |
| `camera.MODE.Static` | pole | brak |  |  |
| `camera.MODE.FirstPerson` | pole | brak |  |  |
| `camera.MODE.ThirdPerson` | pole | brak |  |  |
| `camera.MODE.Vanity` | pole | brak |  |  |
| `camera.MODE.Preview` | pole | brak |  |  |
| `camera.getMode` | funkcja | brak |  |  |
| `camera.getQueuedMode` | funkcja | brak |  |  |
| `camera.setMode` | funkcja | brak |  |  |
| `camera.allowCharacterDeferredRotation` | funkcja | brak |  |  |
| `camera.showCrosshair` | funkcja | brak |  |  |
| `camera.getTrackedPosition` | funkcja | brak |  |  |
| `camera.getPosition` | funkcja | brak |  |  |
| `camera.getPitch` | funkcja | brak |  |  |
| `camera.setPitch` | funkcja | brak |  |  |
| `camera.getYaw` | funkcja | brak |  |  |
| `camera.setYaw` | funkcja | brak |  |  |
| `camera.getRoll` | funkcja | brak |  |  |
| `camera.setRoll` | funkcja | brak |  |  |
| `camera.getExtraPitch` | funkcja | brak |  |  |
| `camera.setExtraPitch` | funkcja | brak |  |  |
| `camera.getExtraYaw` | funkcja | brak |  |  |
| `camera.setExtraYaw` | funkcja | brak |  |  |
| `camera.getExtraRoll` | funkcja | brak |  |  |
| `camera.setExtraRoll` | funkcja | brak |  |  |
| `camera.setProjectionOffset` | funkcja | brak |  |  |
| `camera.getProjectionOffset` | funkcja | brak |  |  |
| `camera.setStaticPosition` | funkcja | brak |  |  |
| `camera.getFirstPersonOffset` | funkcja | brak |  |  |
| `camera.setFirstPersonOffset` | funkcja | brak |  |  |
| `camera.getFocalPreferredOffset` | funkcja | brak |  |  |
| `camera.setFocalPreferredOffset` | funkcja | brak |  |  |
| `camera.getThirdPersonDistance` | funkcja | brak |  |  |
| `camera.setPreferredThirdPersonDistance` | funkcja | brak |  |  |
| `camera.getFocalTransitionSpeed` | funkcja | brak |  |  |
| `camera.setFocalTransitionSpeed` | funkcja | brak |  |  |
| `camera.instantTransition` | funkcja | brak |  |  |
| `camera.getCollisionType` | funkcja | brak |  |  |
| `camera.setCollisionType` | funkcja | brak |  |  |
| `camera.getBaseFieldOfView` | funkcja | brak |  |  |
| `camera.getFieldOfView` | funkcja | brak |  |  |
| `camera.setFieldOfView` | funkcja | brak |  |  |
| `camera.getBaseViewDistance` | funkcja | brak |  |  |
| `camera.getViewDistance` | funkcja | brak |  |  |
| `camera.setViewDistance` | funkcja | brak |  |  |
| `camera.getViewTransform` | funkcja | brak |  |  |
| `camera.viewportToWorldVector` | funkcja | brak |  |  |
| `camera.worldToViewportVector` | funkcja | brak |  |  |

## `openmw.content`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `content.RANGE` | pole | brak |  |  |
| `content.activators` | pole | brak |  |  |
| `content.ActivatorContent.records` | pole | brak |  |  |
| `content.books` | pole | brak |  |  |
| `content.BookContent.records` | pole | brak |  |  |
| `content.doors` | pole | brak |  |  |
| `content.DoorContent.records` | pole | brak |  |  |
| `content.enchantments` | pole | brak |  |  |
| `content.EnchantmentContent.TYPE` | pole | brak |  |  |
| `content.EnchantmentContent.records` | pole | brak |  |  |
| `content.gameSettings` | pole | brak |  |  |
| `content.GMSTContent.getFallbacks` | funkcja | brak |  |  |
| `content.GMSTContent.records` | pole | brak |  |  |
| `content.globals` | pole | brak |  |  |
| `content.GlobalContent.records` | pole | brak |  |  |
| `content.ingredients` | pole | brak |  |  |
| `content.IngredientContent.records` | pole | brak |  |  |
| `content.lights` | pole | brak |  |  |
| `content.LightContent.records` | pole | brak |  |  |
| `content.magicEffects` | pole | brak |  |  |
| `content.MagicEffectContent.records` | pole | brak |  |  |
| `content.miscs` | pole | brak |  |  |
| `content.MiscContent.records` | pole | brak |  |  |
| `content.potions` | pole | brak |  |  |
| `content.PotionContent.records` | pole | brak |  |  |
| `content.probes` | pole | brak |  |  |
| `content.ProbeContent.records` | pole | brak |  |  |
| `content.spells` | pole | brak |  |  |
| `content.SpellContent.TYPE` | pole | brak |  |  |
| `content.SpellContent.records` | pole | brak |  |  |
| `content.statics` | pole | brak |  |  |
| `content.StaticContent.records` | pole | brak |  |  |
| `content.sounds` | pole | brak |  |  |
| `content.SoundContent.records` | pole | brak |  |  |

## `openmw.core`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `core.API_REVISION` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.quit` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.sendGlobalEvent` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getSimulationTime` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getSimulationTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.getGameTime` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getGameTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.isWorldPaused` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getRealTime` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.getRealFrameDuration` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getGMST` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getGameDifficulty` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.l10n` | funkcja | brak |  |  |
| `core.contentFiles` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles.list` | pole | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles.indexOf` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.ContentFiles.has` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.getFormId` | funkcja | brak |  |  |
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
| `core.GameObject.setScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.teleport` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.TeleportOptions` | typ | brak |  |  |
| `core.TeleportOptions.rotation` | pole | brak |  |  |
| `core.TeleportOptions.onGround` | pole | brak |  |  |
| `core.GameObject.moveInto` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.remove` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.GameObject.split` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.GameObject.getBoundingBox` | funkcja | brak |  |  |
| `core.ObjectList` | typ | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.Cell` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Cell.name` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.displayName` | pole | brak |  |  |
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
| `core.Cell.pathGrid` | pole | brak |  |  |
| `core.Cell.hasTag` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.isInSameSpace` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Cell.getAll` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.PathGrid` | typ | brak |  |  |
| `core.PathGrid.getPoints` | funkcja | brak |  |  |
| `core.PathGridPoint` | typ | brak |  |  |
| `core.PathGridPoint.autoGenerated` | pole | brak |  |  |
| `core.PathGridPoint.relativePosition` | pole | brak |  |  |
| `core.PathGridPoint.connections` | pole | brak |  |  |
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
| `core.Magic.ENCHANTMENT_TYPE` | pole | brak |  |  |
| `core.EnchantmentType` | typ | brak |  |  |
| `core.EnchantmentType.CastOnce` | pole | brak |  |  |
| `core.EnchantmentType.CastOnStrike` | pole | brak |  |  |
| `core.EnchantmentType.CastOnUse` | pole | brak |  |  |
| `core.EnchantmentType.ConstantEffect` | pole | brak |  |  |
| `core.Enchantment` | typ | brak |  |  |
| `core.Enchantment.id` | pole | brak |  |  |
| `core.Enchantment.type` | pole | brak |  |  |
| `core.Enchantment.autocalcFlag` | pole | brak |  |  |
| `core.Enchantment.isAutocalc` | pole | brak |  |  |
| `core.Enchantment.cost` | pole | brak |  |  |
| `core.Enchantment.charge` | pole | brak |  |  |
| `core.Enchantment.effects` | pole | brak |  |  |
| `core.Inventory` | typ | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Inventory.countOf` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Inventory.getAll` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `core.Inventory.find` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `core.Inventory.resolve` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Inventory.isResolved` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.Inventory.findAll` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `core.land` | pole | brak |  |  |
| `core.Land.getHeightAt` | funkcja | brak |  |  |
| `core.Land.getTextureAt` | funkcja | brak |  |  |
| `core.magic` | pole | brak |  |  |
| `core.Magic.RANGE` | pole | brak |  |  |
| `core.SpellRange` | typ | brak |  |  |
| `core.SpellRange.Self` | pole | brak |  |  |
| `core.SpellRange.Touch` | pole | brak |  |  |
| `core.SpellRange.Target` | pole | brak |  |  |
| `core.Magic.EFFECT_TYPE` | pole | brak |  |  |
| `core.MagicEffectId` | typ | brak |  |  |
| `core.MagicEffectId.WaterBreathing` | pole | brak |  |  |
| `core.MagicEffectId.SwiftSwim` | pole | brak |  |  |
| `core.MagicEffectId.WaterWalking` | pole | brak |  |  |
| `core.MagicEffectId.Shield` | pole | brak |  |  |
| `core.MagicEffectId.FireShield` | pole | brak |  |  |
| `core.MagicEffectId.LightningShield` | pole | brak |  |  |
| `core.MagicEffectId.FrostShield` | pole | brak |  |  |
| `core.MagicEffectId.Burden` | pole | brak |  |  |
| `core.MagicEffectId.Feather` | pole | brak |  |  |
| `core.MagicEffectId.Jump` | pole | brak |  |  |
| `core.MagicEffectId.Levitate` | pole | brak |  |  |
| `core.MagicEffectId.SlowFall` | pole | brak |  |  |
| `core.MagicEffectId.Lock` | pole | brak |  |  |
| `core.MagicEffectId.Open` | pole | brak |  |  |
| `core.MagicEffectId.FireDamage` | pole | brak |  |  |
| `core.MagicEffectId.ShockDamage` | pole | brak |  |  |
| `core.MagicEffectId.FrostDamage` | pole | brak |  |  |
| `core.MagicEffectId.DrainAttribute` | pole | brak |  |  |
| `core.MagicEffectId.DrainHealth` | pole | brak |  |  |
| `core.MagicEffectId.DrainMagicka` | pole | brak |  |  |
| `core.MagicEffectId.DrainFatigue` | pole | brak |  |  |
| `core.MagicEffectId.DrainSkill` | pole | brak |  |  |
| `core.MagicEffectId.DamageAttribute` | pole | brak |  |  |
| `core.MagicEffectId.DamageHealth` | pole | brak |  |  |
| `core.MagicEffectId.DamageMagicka` | pole | brak |  |  |
| `core.MagicEffectId.DamageFatigue` | pole | brak |  |  |
| `core.MagicEffectId.DamageSkill` | pole | brak |  |  |
| `core.MagicEffectId.Poison` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToFire` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToFrost` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToShock` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToMagicka` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToCommonDisease` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToBlightDisease` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToCorprusDisease` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToPoison` | pole | brak |  |  |
| `core.MagicEffectId.WeaknessToNormalWeapons` | pole | brak |  |  |
| `core.MagicEffectId.DisintegrateWeapon` | pole | brak |  |  |
| `core.MagicEffectId.DisintegrateArmor` | pole | brak |  |  |
| `core.MagicEffectId.Invisibility` | pole | brak |  |  |
| `core.MagicEffectId.Chameleon` | pole | brak |  |  |
| `core.MagicEffectId.Light` | pole | brak |  |  |
| `core.MagicEffectId.Sanctuary` | pole | brak |  |  |
| `core.MagicEffectId.NightEye` | pole | brak |  |  |
| `core.MagicEffectId.Charm` | pole | brak |  |  |
| `core.MagicEffectId.Paralyze` | pole | brak |  |  |
| `core.MagicEffectId.Silence` | pole | brak |  |  |
| `core.MagicEffectId.Blind` | pole | brak |  |  |
| `core.MagicEffectId.Sound` | pole | brak |  |  |
| `core.MagicEffectId.CalmHumanoid` | pole | brak |  |  |
| `core.MagicEffectId.CalmCreature` | pole | brak |  |  |
| `core.MagicEffectId.FrenzyHumanoid` | pole | brak |  |  |
| `core.MagicEffectId.FrenzyCreature` | pole | brak |  |  |
| `core.MagicEffectId.DemoralizeHumanoid` | pole | brak |  |  |
| `core.MagicEffectId.DemoralizeCreature` | pole | brak |  |  |
| `core.MagicEffectId.RallyHumanoid` | pole | brak |  |  |
| `core.MagicEffectId.RallyCreature` | pole | brak |  |  |
| `core.MagicEffectId.Dispel` | pole | brak |  |  |
| `core.MagicEffectId.Soultrap` | pole | brak |  |  |
| `core.MagicEffectId.Telekinesis` | pole | brak |  |  |
| `core.MagicEffectId.Mark` | pole | brak |  |  |
| `core.MagicEffectId.Recall` | pole | brak |  |  |
| `core.MagicEffectId.DivineIntervention` | pole | brak |  |  |
| `core.MagicEffectId.AlmsiviIntervention` | pole | brak |  |  |
| `core.MagicEffectId.DetectAnimal` | pole | brak |  |  |
| `core.MagicEffectId.DetectEnchantment` | pole | brak |  |  |
| `core.MagicEffectId.DetectKey` | pole | brak |  |  |
| `core.MagicEffectId.SpellAbsorption` | pole | brak |  |  |
| `core.MagicEffectId.Reflect` | pole | brak |  |  |
| `core.MagicEffectId.CureCommonDisease` | pole | brak |  |  |
| `core.MagicEffectId.CureBlightDisease` | pole | brak |  |  |
| `core.MagicEffectId.CureCorprusDisease` | pole | brak |  |  |
| `core.MagicEffectId.CurePoison` | pole | brak |  |  |
| `core.MagicEffectId.CureParalyzation` | pole | brak |  |  |
| `core.MagicEffectId.RestoreAttribute` | pole | brak |  |  |
| `core.MagicEffectId.RestoreHealth` | pole | brak |  |  |
| `core.MagicEffectId.RestoreMagicka` | pole | brak |  |  |
| `core.MagicEffectId.RestoreFatigue` | pole | brak |  |  |
| `core.MagicEffectId.RestoreSkill` | pole | brak |  |  |
| `core.MagicEffectId.FortifyAttribute` | pole | brak |  |  |
| `core.MagicEffectId.FortifyHealth` | pole | brak |  |  |
| `core.MagicEffectId.FortifyMagicka` | pole | brak |  |  |
| `core.MagicEffectId.FortifyFatigue` | pole | brak |  |  |
| `core.MagicEffectId.FortifySkill` | pole | brak |  |  |
| `core.MagicEffectId.FortifyMaximumMagicka` | pole | brak |  |  |
| `core.MagicEffectId.AbsorbAttribute` | pole | brak |  |  |
| `core.MagicEffectId.AbsorbHealth` | pole | brak |  |  |
| `core.MagicEffectId.AbsorbMagicka` | pole | brak |  |  |
| `core.MagicEffectId.AbsorbFatigue` | pole | brak |  |  |
| `core.MagicEffectId.AbsorbSkill` | pole | brak |  |  |
| `core.MagicEffectId.ResistFire` | pole | brak |  |  |
| `core.MagicEffectId.ResistFrost` | pole | brak |  |  |
| `core.MagicEffectId.ResistShock` | pole | brak |  |  |
| `core.MagicEffectId.ResistMagicka` | pole | brak |  |  |
| `core.MagicEffectId.ResistCommonDisease` | pole | brak |  |  |
| `core.MagicEffectId.ResistBlightDisease` | pole | brak |  |  |
| `core.MagicEffectId.ResistCorprusDisease` | pole | brak |  |  |
| `core.MagicEffectId.ResistPoison` | pole | brak |  |  |
| `core.MagicEffectId.ResistNormalWeapons` | pole | brak |  |  |
| `core.MagicEffectId.ResistParalysis` | pole | brak |  |  |
| `core.MagicEffectId.RemoveCurse` | pole | brak |  |  |
| `core.MagicEffectId.TurnUndead` | pole | brak |  |  |
| `core.MagicEffectId.SummonScamp` | pole | brak |  |  |
| `core.MagicEffectId.SummonClannfear` | pole | brak |  |  |
| `core.MagicEffectId.SummonDaedroth` | pole | brak |  |  |
| `core.MagicEffectId.SummonDremora` | pole | brak |  |  |
| `core.MagicEffectId.SummonAncestralGhost` | pole | brak |  |  |
| `core.MagicEffectId.SummonSkeletalMinion` | pole | brak |  |  |
| `core.MagicEffectId.SummonBonewalker` | pole | brak |  |  |
| `core.MagicEffectId.SummonGreaterBonewalker` | pole | brak |  |  |
| `core.MagicEffectId.SummonBonelord` | pole | brak |  |  |
| `core.MagicEffectId.SummonWingedTwilight` | pole | brak |  |  |
| `core.MagicEffectId.SummonHunger` | pole | brak |  |  |
| `core.MagicEffectId.SummonGoldenSaint` | pole | brak |  |  |
| `core.MagicEffectId.SummonFlameAtronach` | pole | brak |  |  |
| `core.MagicEffectId.SummonFrostAtronach` | pole | brak |  |  |
| `core.MagicEffectId.SummonStormAtronach` | pole | brak |  |  |
| `core.MagicEffectId.FortifyAttack` | pole | brak |  |  |
| `core.MagicEffectId.CommandCreature` | pole | brak |  |  |
| `core.MagicEffectId.CommandHumanoid` | pole | brak |  |  |
| `core.MagicEffectId.BoundDagger` | pole | brak |  |  |
| `core.MagicEffectId.BoundLongsword` | pole | brak |  |  |
| `core.MagicEffectId.BoundMace` | pole | brak |  |  |
| `core.MagicEffectId.BoundBattleAxe` | pole | brak |  |  |
| `core.MagicEffectId.BoundSpear` | pole | brak |  |  |
| `core.MagicEffectId.BoundLongbow` | pole | brak |  |  |
| `core.MagicEffectId.ExtraSpell` | pole | brak |  |  |
| `core.MagicEffectId.BoundCuirass` | pole | brak |  |  |
| `core.MagicEffectId.BoundHelm` | pole | brak |  |  |
| `core.MagicEffectId.BoundBoots` | pole | brak |  |  |
| `core.MagicEffectId.BoundShield` | pole | brak |  |  |
| `core.MagicEffectId.BoundGloves` | pole | brak |  |  |
| `core.MagicEffectId.Corprus` | pole | brak |  |  |
| `core.MagicEffectId.Vampirism` | pole | brak |  |  |
| `core.MagicEffectId.SummonCenturionSphere` | pole | brak |  |  |
| `core.MagicEffectId.SunDamage` | pole | brak |  |  |
| `core.MagicEffectId.StuntedMagicka` | pole | brak |  |  |
| `core.MagicEffectId.SummonFabricant` | pole | brak |  |  |
| `core.MagicEffectId.SummonWolf` | pole | brak |  |  |
| `core.MagicEffectId.SummonBear` | pole | brak |  |  |
| `core.MagicEffectId.SummonBonewolf` | pole | brak |  |  |
| `core.MagicEffectId.SummonCreature04` | pole | brak |  |  |
| `core.MagicEffectId.SummonCreature05` | pole | brak |  |  |
| `core.Magic.SPELL_TYPE` | pole | brak |  |  |
| `core.SpellType` | typ | brak |  |  |
| `core.SpellType.Spell` | pole | brak |  |  |
| `core.SpellType.Ability` | pole | brak |  |  |
| `core.SpellType.Blight` | pole | brak |  |  |
| `core.SpellType.Disease` | pole | brak |  |  |
| `core.SpellType.Curse` | pole | brak |  |  |
| `core.SpellType.Power` | pole | brak |  |  |
| `core.Magic.spells` | pole | brak |  |  |
| `core.Spells.createRecordDraft` | funkcja | brak |  |  |
| `core.Spells.recordId.` | pole | brak |  |  |
| `core.Magic.effects` | pole | brak |  |  |
| `core.Effects.records` | pole | brak |  |  |
| `core.Magic.enchantments` | pole | brak |  |  |
| `core.Enchantments.createRecordDraft` | funkcja | brak |  |  |
| `core.Enchantments.records` | pole | brak |  |  |
| `core.Spell` | typ | brak |  |  |
| `core.Spell.id` | pole | brak |  |  |
| `core.Spell.name` | pole | brak |  |  |
| `core.Spell.type` | pole | brak |  |  |
| `core.Spell.cost` | pole | brak |  |  |
| `core.Spell.effects` | pole | brak |  |  |
| `core.Spell.alwaysSucceedFlag` | pole | brak |  |  |
| `core.Spell.starterSpellFlag` | pole | brak |  |  |
| `core.Spell.autocalcFlag` | pole | brak |  |  |
| `core.Spell.isAutocalc` | pole | brak |  |  |
| `core.MagicEffect` | typ | brak |  |  |
| `core.MagicEffect.id` | pole | brak |  |  |
| `core.MagicEffect.icon` | pole | brak |  |  |
| `core.MagicEffect.name` | pole | brak |  |  |
| `core.MagicEffect.description` | pole | brak |  |  |
| `core.MagicEffect.school` | pole | brak |  |  |
| `core.MagicEffect.baseCost` | pole | brak |  |  |
| `core.MagicEffect.color` | pole | brak |  |  |
| `core.MagicEffect.harmful` | pole | brak |  |  |
| `core.MagicEffect.continuousVfx` | pole | brak |  |  |
| `core.MagicEffect.hasDuration` | pole | brak |  |  |
| `core.MagicEffect.hasMagnitude` | pole | brak |  |  |
| `core.MagicEffect.isAppliedOnce` | pole | brak |  |  |
| `core.MagicEffect.casterLinked` | pole | brak |  |  |
| `core.MagicEffect.nonRecastable` | pole | brak |  |  |
| `core.MagicEffect.particle` | pole | brak |  |  |
| `core.MagicEffect.castStatic` | pole | brak |  |  |
| `core.MagicEffect.hitStatic` | pole | brak |  |  |
| `core.MagicEffect.areaStatic` | pole | brak |  |  |
| `core.MagicEffect.bolt` | pole | brak |  |  |
| `core.MagicEffect.castSound` | pole | brak |  |  |
| `core.MagicEffect.hitSound` | pole | brak |  |  |
| `core.MagicEffect.areaSound` | pole | brak |  |  |
| `core.MagicEffect.boltSound` | pole | brak |  |  |
| `core.MagicEffect.hasAttribute` | pole | brak |  |  |
| `core.MagicEffect.hasSkill` | pole | brak |  |  |
| `core.MagicEffect.onSelf` | pole | brak |  |  |
| `core.MagicEffect.onTouch` | pole | brak |  |  |
| `core.MagicEffect.onTarget` | pole | brak |  |  |
| `core.MagicEffect.unreflectable` | pole | brak |  |  |
| `core.MagicEffect.allowsSpellmaking` | pole | brak |  |  |
| `core.MagicEffect.allowsEnchanting` | pole | brak |  |  |
| `core.MagicEffect.negativeLight` | pole | brak |  |  |
| `core.MagicEffect.speed` | pole | brak |  |  |
| `core.MagicEffectWithParams` | typ | brak |  |  |
| `core.MagicEffectWithParams.effect` | pole | brak |  |  |
| `core.MagicEffectWithParams.id` | pole | brak |  |  |
| `core.MagicEffectWithParams.affectedSkill` | pole | brak |  |  |
| `core.MagicEffectWithParams.affectedAttribute` | pole | brak |  |  |
| `core.MagicEffectWithParams.range` | pole | brak |  |  |
| `core.MagicEffectWithParams.area` | pole | brak |  |  |
| `core.MagicEffectWithParams.magnitudeMin` | pole | brak |  |  |
| `core.MagicEffectWithParams.magnitudeMax` | pole | brak |  |  |
| `core.MagicEffectWithParams.duration` | pole | brak |  |  |
| `core.MagicEffectWithParams.index` | pole | brak |  |  |
| `core.ActiveEffect` | typ | brak |  |  |
| `core.ActiveEffect.affectedSkill` | pole | brak |  |  |
| `core.ActiveEffect.affectedAttribute` | pole | brak |  |  |
| `core.ActiveEffect.id` | pole | brak |  |  |
| `core.ActiveEffect.name` | pole | brak |  |  |
| `core.ActiveEffect.magnitude` | pole | brak |  |  |
| `core.ActiveEffect.magnitudeBase` | pole | brak |  |  |
| `core.ActiveEffect.magnitudeModifier` | pole | brak |  |  |
| `core.sound` | pole | brak |  |  |
| `core.Sound.isEnabled` | funkcja | brak |  |  |
| `core.Sound.playSound3d` | funkcja | brak |  |  |
| `core.Sound.playSoundFile3d` | funkcja | brak |  |  |
| `core.Sound.stopSound3d` | funkcja | brak |  |  |
| `core.Sound.stopSoundFile3d` | funkcja | brak |  |  |
| `core.Sound.isSoundPlaying` | funkcja | brak |  |  |
| `core.Sound.isSoundFilePlaying` | funkcja | brak |  |  |
| `core.Sound.say` | funkcja | brak |  |  |
| `core.Sound.stopSay` | funkcja | brak |  |  |
| `core.Sound.isSayActive` | funkcja | brak |  |  |
| `core.SoundRecord` | typ | brak |  |  |
| `core.SoundRecord.id` | pole | brak |  |  |
| `core.SoundRecord.fileName` | pole | brak |  |  |
| `core.SoundRecord.volume` | pole | brak |  |  |
| `core.SoundRecord.minRange` | pole | brak |  |  |
| `core.SoundRecord.maxRange` | pole | brak |  |  |
| `core.Sound.recordId.` | pole | brak |  |  |
| `core.stats` | pole | brak |  |  |
| `core.Stats.Attribute` | pole | brak |  |  |
| `core.Attribute` | typ | brak |  |  |
| `core.Attribute.records` | pole | brak |  |  |
| `core.Attribute.record` | funkcja | brak |  |  |
| `core.Stats.Skill` | pole | brak |  |  |
| `core.Skill` | typ | brak |  |  |
| `core.Skill.records` | pole | brak |  |  |
| `core.Skill.record` | funkcja | brak |  |  |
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
| `core.dialogue` | pole | brak |  |  |
| `core.Dialogue.journal` | pole | brak |  |  |
| `core.Dialogue.topic` | pole | brak |  |  |
| `core.Dialogue.voice` | pole | brak |  |  |
| `core.Dialogue.greeting` | pole | brak |  |  |
| `core.Dialogue.persuasion` | pole | brak |  |  |
| `core.DialogueRecords.records` | pole | brak |  |  |
| `core.DialogueRecord` | typ | brak |  |  |
| `core.DialogueRecord.id` | pole | brak |  |  |
| `core.DialogueRecord.name` | pole | brak |  |  |
| `core.DialogueRecord.questName` | pole | brak |  |  |
| `core.DialogueRecord.infos` | pole | brak |  |  |
| `core.DialogueRecordInfo` | typ | brak |  |  |
| `core.DialogueRecordInfo.id` | pole | brak |  |  |
| `core.DialogueRecordInfo.text` | pole | brak |  |  |
| `core.DialogueRecordInfo.questStage` | pole | brak |  |  |
| `core.DialogueRecordInfo.isQuestFinished` | pole | brak |  |  |
| `core.DialogueRecordInfo.isQuestRestart` | pole | brak |  |  |
| `core.DialogueRecordInfo.isQuestName` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterActorFaction` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterActorId` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterActorRace` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterActorClass` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterActorFactionRank` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterPlayerCell` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterActorDisposition` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterActorGender` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterPlayerFaction` | pole | brak |  |  |
| `core.DialogueRecordInfo.filterPlayerFactionRank` | pole | brak |  |  |
| `core.DialogueRecordInfo.sound` | pole | brak |  |  |
| `core.DialogueRecordInfo.resultScript` | pole | brak |  |  |
| `core.DialogueRecordInfo.conditions` | pole | brak |  |  |
| `core.DialogueInfoCondition` | typ | brak |  |  |
| `core.DialogueInfoCondition.operator` | pole | brak |  |  |
| `core.DialogueInfoCondition.type` | pole | brak |  |  |
| `core.DialogueInfoCondition.value` | pole | brak |  |  |
| `core.DialogueInfoCondition.recordId` | pole | brak |  |  |
| `core.DialogueInfoCondition.variableName` | pole | brak |  |  |
| `core.DialogueInfoCondition.cellName` | pole | brak |  |  |
| `core.Dialogue.CONDITION_OPERATOR` | pole | brak |  |  |
| `core.DialogueConditionOperator` | typ | brak |  |  |
| `core.DialogueConditionOperator.Equal` | pole | brak |  |  |
| `core.DialogueConditionOperator.NotEqual` | pole | brak |  |  |
| `core.DialogueConditionOperator.Greater` | pole | brak |  |  |
| `core.DialogueConditionOperator.GreaterEqual` | pole | brak |  |  |
| `core.DialogueConditionOperator.Less` | pole | brak |  |  |
| `core.DialogueConditionOperator.LessEqual` | pole | brak |  |  |
| `core.Dialogue.CONDITION_TYPE` | pole | brak |  |  |
| `core.DialogueConditionType` | typ | brak |  |  |
| `core.DialogueConditionType.FacReactionLowest` | pole | brak |  |  |
| `core.DialogueConditionType.FacReactionHighest` | pole | brak |  |  |
| `core.DialogueConditionType.RankRequirement` | pole | brak |  |  |
| `core.DialogueConditionType.Reputation` | pole | brak |  |  |
| `core.DialogueConditionType.HealthPercent` | pole | brak |  |  |
| `core.DialogueConditionType.PcReputation` | pole | brak |  |  |
| `core.DialogueConditionType.PcLevel` | pole | brak |  |  |
| `core.DialogueConditionType.PcHealthPercent` | pole | brak |  |  |
| `core.DialogueConditionType.PcMagicka` | pole | brak |  |  |
| `core.DialogueConditionType.PcFatigue` | pole | brak |  |  |
| `core.DialogueConditionType.PcStrength` | pole | brak |  |  |
| `core.DialogueConditionType.PcBlock` | pole | brak |  |  |
| `core.DialogueConditionType.PcArmorer` | pole | brak |  |  |
| `core.DialogueConditionType.PcMediumArmor` | pole | brak |  |  |
| `core.DialogueConditionType.PcHeavyArmor` | pole | brak |  |  |
| `core.DialogueConditionType.PcBluntWeapon` | pole | brak |  |  |
| `core.DialogueConditionType.PcLongBlade` | pole | brak |  |  |
| `core.DialogueConditionType.PcAxe` | pole | brak |  |  |
| `core.DialogueConditionType.PcSpear` | pole | brak |  |  |
| `core.DialogueConditionType.PcAthletics` | pole | brak |  |  |
| `core.DialogueConditionType.PcEnchant` | pole | brak |  |  |
| `core.DialogueConditionType.PcDestruction` | pole | brak |  |  |
| `core.DialogueConditionType.PcAlteration` | pole | brak |  |  |
| `core.DialogueConditionType.PcIllusion` | pole | brak |  |  |
| `core.DialogueConditionType.PcConjuration` | pole | brak |  |  |
| `core.DialogueConditionType.PcMysticism` | pole | brak |  |  |
| `core.DialogueConditionType.PcRestoration` | pole | brak |  |  |
| `core.DialogueConditionType.PcAlchemy` | pole | brak |  |  |
| `core.DialogueConditionType.PcUnarmored` | pole | brak |  |  |
| `core.DialogueConditionType.PcSecurity` | pole | brak |  |  |
| `core.DialogueConditionType.PcSneak` | pole | brak |  |  |
| `core.DialogueConditionType.PcAcrobatics` | pole | brak |  |  |
| `core.DialogueConditionType.PcLightArmor` | pole | brak |  |  |
| `core.DialogueConditionType.PcShortBlade` | pole | brak |  |  |
| `core.DialogueConditionType.PcMarksman` | pole | brak |  |  |
| `core.DialogueConditionType.PcMercantile` | pole | brak |  |  |
| `core.DialogueConditionType.PcSpeechcraft` | pole | brak |  |  |
| `core.DialogueConditionType.PcHandToHand` | pole | brak |  |  |
| `core.DialogueConditionType.PcGender` | pole | brak |  |  |
| `core.DialogueConditionType.PcExpelled` | pole | brak |  |  |
| `core.DialogueConditionType.PcCommonDisease` | pole | brak |  |  |
| `core.DialogueConditionType.PcBlightDisease` | pole | brak |  |  |
| `core.DialogueConditionType.PcClothingModifier` | pole | brak |  |  |
| `core.DialogueConditionType.PcCrimeLevel` | pole | brak |  |  |
| `core.DialogueConditionType.SameGender` | pole | brak |  |  |
| `core.DialogueConditionType.SameRace` | pole | brak |  |  |
| `core.DialogueConditionType.SameFaction` | pole | brak |  |  |
| `core.DialogueConditionType.FactionRankDifference` | pole | brak |  |  |
| `core.DialogueConditionType.Detected` | pole | brak |  |  |
| `core.DialogueConditionType.Alarmed` | pole | brak |  |  |
| `core.DialogueConditionType.Choice` | pole | brak |  |  |
| `core.DialogueConditionType.PcIntelligence` | pole | brak |  |  |
| `core.DialogueConditionType.PcWillpower` | pole | brak |  |  |
| `core.DialogueConditionType.PcAgility` | pole | brak |  |  |
| `core.DialogueConditionType.PcSpeed` | pole | brak |  |  |
| `core.DialogueConditionType.PcEndurance` | pole | brak |  |  |
| `core.DialogueConditionType.PcPersonality` | pole | brak |  |  |
| `core.DialogueConditionType.PcLuck` | pole | brak |  |  |
| `core.DialogueConditionType.PcCorprus` | pole | brak |  |  |
| `core.DialogueConditionType.Weather` | pole | brak |  |  |
| `core.DialogueConditionType.PcVampire` | pole | brak |  |  |
| `core.DialogueConditionType.Level` | pole | brak |  |  |
| `core.DialogueConditionType.Attacked` | pole | brak |  |  |
| `core.DialogueConditionType.TalkedToPc` | pole | brak |  |  |
| `core.DialogueConditionType.PcHealth` | pole | brak |  |  |
| `core.DialogueConditionType.CreatureTarget` | pole | brak |  |  |
| `core.DialogueConditionType.FriendHit` | pole | brak |  |  |
| `core.DialogueConditionType.Fight` | pole | brak |  |  |
| `core.DialogueConditionType.Hello` | pole | brak |  |  |
| `core.DialogueConditionType.Alarm` | pole | brak |  |  |
| `core.DialogueConditionType.Flee` | pole | brak |  |  |
| `core.DialogueConditionType.ShouldAttack` | pole | brak |  |  |
| `core.DialogueConditionType.Werewolf` | pole | brak |  |  |
| `core.DialogueConditionType.PcWerewolfKills` | pole | brak |  |  |
| `core.DialogueConditionType.Global` | pole | brak |  |  |
| `core.DialogueConditionType.Local` | pole | brak |  |  |
| `core.DialogueConditionType.Journal` | pole | brak |  |  |
| `core.DialogueConditionType.Item` | pole | brak |  |  |
| `core.DialogueConditionType.Dead` | pole | brak |  |  |
| `core.DialogueConditionType.NotId` | pole | brak |  |  |
| `core.DialogueConditionType.NotFaction` | pole | brak |  |  |
| `core.DialogueConditionType.NotClass` | pole | brak |  |  |
| `core.DialogueConditionType.NotRace` | pole | brak |  |  |
| `core.DialogueConditionType.NotCell` | pole | brak |  |  |
| `core.DialogueConditionType.NotLocal` | pole | brak |  |  |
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
| `debug.RENDER_MODE` | typ | brak |  |  |
| `debug.RENDER_MODE.CollisionDebug` | pole | brak |  |  |
| `debug.RENDER_MODE.Wireframe` | pole | brak |  |  |
| `debug.RENDER_MODE.Pathgrid` | pole | brak |  |  |
| `debug.RENDER_MODE.Water` | pole | brak |  |  |
| `debug.RENDER_MODE.Scene` | pole | brak |  |  |
| `debug.RENDER_MODE.NavMesh` | pole | brak |  |  |
| `debug.RENDER_MODE.ActorsPaths` | pole | brak |  |  |
| `debug.RENDER_MODE.RecastMesh` | pole | brak |  |  |
| `debug.Debug.RENDER_MODE` | pole | brak |  |  |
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
| `debug.NAV_MESH_RENDER_MODE` | typ | brak |  |  |
| `debug.NAV_MESH_RENDER_MODE.AreaType` | pole | brak |  |  |
| `debug.NAV_MESH_RENDER_MODE.UpdateFrequency` | pole | brak |  |  |
| `debug.Debug.NAV_MESH_RENDER_MODE` | pole | brak |  |  |
| `debug.Debug.setNavMeshRenderMode` | funkcja | brak |  |  |
| `debug.Debug.setShaderHotReloadEnabled` | funkcja | brak |  |  |
| `debug.Debug.triggerShaderReload` | funkcja | brak |  |  |

## `openmw.input`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `input.isIdle` | funkcja | brak |  |  |
| `input.isActionPressed` | funkcja | brak |  |  |
| `input.isKeyPressed` | funkcja | brak |  |  |
| `input.isControllerButtonPressed` | funkcja | brak |  |  |
| `input.isShiftPressed` | funkcja | brak |  |  |
| `input.isCtrlPressed` | funkcja | brak |  |  |
| `input.isAltPressed` | funkcja | brak |  |  |
| `input.isSuperPressed` | funkcja | brak |  |  |
| `input.isMouseButtonPressed` | funkcja | brak |  |  |
| `input.getMouseMoveX` | funkcja | brak |  |  |
| `input.getMouseMoveY` | funkcja | brak |  |  |
| `input.getAxisValue` | funkcja | brak |  |  |
| `input.getKeyName` | funkcja | brak |  |  |
| `input.getControlSwitch` | funkcja | brak |  |  |
| `input.setControlSwitch` | funkcja | brak |  |  |
| `input.ControlSwitch` | typ | brak |  |  |
| `input.CONTROL_SWITCH` | typ | brak |  |  |
| `input.CONTROL_SWITCH.move` | pole | brak |  |  |
| `input.CONTROL_SWITCH.attack` | pole | brak |  |  |
| `input.CONTROL_SWITCH.jump` | pole | brak |  |  |
| `input.CONTROL_SWITCH.direction` | pole | brak |  |  |
| `input.CONTROL_SWITCH.magic` | pole | brak |  |  |
| `input.CONTROL_SWITCH.view` | pole | brak |  |  |
| `input.CONTROL_SWITCH.time` | pole | brak |  |  |
| `input.ACTION` | typ | brak |  |  |
| `input.ACTION.GameMenu` | pole | brak |  |  |
| `input.ACTION.Screenshot` | pole | brak |  |  |
| `input.ACTION.Inventory` | pole | brak |  |  |
| `input.ACTION.Console` | pole | brak |  |  |
| `input.ACTION.MoveLeft` | pole | brak |  |  |
| `input.ACTION.MoveRight` | pole | brak |  |  |
| `input.ACTION.MoveForward` | pole | brak |  |  |
| `input.ACTION.MoveBackward` | pole | brak |  |  |
| `input.ACTION.Activate` | pole | brak |  |  |
| `input.ACTION.Use` | pole | brak |  |  |
| `input.ACTION.Jump` | pole | brak |  |  |
| `input.ACTION.AutoMove` | pole | brak |  |  |
| `input.ACTION.Journal` | pole | brak |  |  |
| `input.ACTION.Run` | pole | brak |  |  |
| `input.ACTION.CycleSpellLeft` | pole | brak |  |  |
| `input.ACTION.CycleSpellRight` | pole | brak |  |  |
| `input.ACTION.CycleWeaponLeft` | pole | brak |  |  |
| `input.ACTION.CycleWeaponRight` | pole | brak |  |  |
| `input.ACTION.AlwaysRun` | pole | brak |  |  |
| `input.ACTION.Sneak` | pole | brak |  |  |
| `input.ACTION.QuickSave` | pole | brak |  |  |
| `input.ACTION.QuickLoad` | pole | brak |  |  |
| `input.ACTION.QuickMenu` | pole | brak |  |  |
| `input.ACTION.ToggleWeapon` | pole | brak |  |  |
| `input.ACTION.ToggleSpell` | pole | brak |  |  |
| `input.ACTION.TogglePOV` | pole | brak |  |  |
| `input.ACTION.QuickKey1` | pole | brak |  |  |
| `input.ACTION.QuickKey2` | pole | brak |  |  |
| `input.ACTION.QuickKey3` | pole | brak |  |  |
| `input.ACTION.QuickKey4` | pole | brak |  |  |
| `input.ACTION.QuickKey5` | pole | brak |  |  |
| `input.ACTION.QuickKey6` | pole | brak |  |  |
| `input.ACTION.QuickKey7` | pole | brak |  |  |
| `input.ACTION.QuickKey8` | pole | brak |  |  |
| `input.ACTION.QuickKey9` | pole | brak |  |  |
| `input.ACTION.QuickKey10` | pole | brak |  |  |
| `input.ACTION.QuickKeysMenu` | pole | brak |  |  |
| `input.ACTION.ToggleHUD` | pole | brak |  |  |
| `input.ACTION.ToggleDebug` | pole | brak |  |  |
| `input.ACTION.ZoomIn` | pole | brak |  |  |
| `input.ACTION.ZoomOut` | pole | brak |  |  |
| `input.ACTION.TogglePostProcessorHUD` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON` | typ | brak |  |  |
| `input.CONTROLLER_BUTTON.A` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.B` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.X` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Y` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Back` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Guide` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Start` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.LeftStick` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.RightStick` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.LeftShoulder` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.RightShoulder` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.DPadUp` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.DPadDown` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.DPadLeft` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.DPadRight` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Misc1` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Paddle1` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Paddle2` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Paddle3` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Paddle4` | pole | brak |  |  |
| `input.CONTROLLER_BUTTON.Touchpad` | pole | brak |  |  |
| `input.CONTROLLER_AXIS` | typ | brak |  |  |
| `input.CONTROLLER_AXIS.1)` | pole | brak |  |  |
| `input.CONTROLLER_AXIS.menu)` | pole | brak |  |  |
| `input.KeyCode` | typ | brak |  |  |
| `input.KEY` | typ | brak |  |  |
| `input.KEY._0` | pole | brak |  |  |
| `input.KEY._1` | pole | brak |  |  |
| `input.KEY._2` | pole | brak |  |  |
| `input.KEY._3` | pole | brak |  |  |
| `input.KEY._4` | pole | brak |  |  |
| `input.KEY._5` | pole | brak |  |  |
| `input.KEY._6` | pole | brak |  |  |
| `input.KEY._7` | pole | brak |  |  |
| `input.KEY._8` | pole | brak |  |  |
| `input.KEY._9` | pole | brak |  |  |
| `input.KEY.NP_0` | pole | brak |  |  |
| `input.KEY.NP_1` | pole | brak |  |  |
| `input.KEY.NP_2` | pole | brak |  |  |
| `input.KEY.NP_3` | pole | brak |  |  |
| `input.KEY.NP_4` | pole | brak |  |  |
| `input.KEY.NP_5` | pole | brak |  |  |
| `input.KEY.NP_6` | pole | brak |  |  |
| `input.KEY.NP_7` | pole | brak |  |  |
| `input.KEY.NP_8` | pole | brak |  |  |
| `input.KEY.NP_9` | pole | brak |  |  |
| `input.KEY.NP_Divide` | pole | brak |  |  |
| `input.KEY.NP_Enter` | pole | brak |  |  |
| `input.KEY.NP_Minus` | pole | brak |  |  |
| `input.KEY.NP_Multiply` | pole | brak |  |  |
| `input.KEY.NP_Delete` | pole | brak |  |  |
| `input.KEY.NP_Plus` | pole | brak |  |  |
| `input.KEY.F1` | pole | brak |  |  |
| `input.KEY.F2` | pole | brak |  |  |
| `input.KEY.F3` | pole | brak |  |  |
| `input.KEY.F4` | pole | brak |  |  |
| `input.KEY.F5` | pole | brak |  |  |
| `input.KEY.F6` | pole | brak |  |  |
| `input.KEY.F7` | pole | brak |  |  |
| `input.KEY.F8` | pole | brak |  |  |
| `input.KEY.F9` | pole | brak |  |  |
| `input.KEY.F10` | pole | brak |  |  |
| `input.KEY.F11` | pole | brak |  |  |
| `input.KEY.F12` | pole | brak |  |  |
| `input.KEY.A` | pole | brak |  |  |
| `input.KEY.B` | pole | brak |  |  |
| `input.KEY.C` | pole | brak |  |  |
| `input.KEY.D` | pole | brak |  |  |
| `input.KEY.E` | pole | brak |  |  |
| `input.KEY.F` | pole | brak |  |  |
| `input.KEY.G` | pole | brak |  |  |
| `input.KEY.H` | pole | brak |  |  |
| `input.KEY.I` | pole | brak |  |  |
| `input.KEY.J` | pole | brak |  |  |
| `input.KEY.K` | pole | brak |  |  |
| `input.KEY.L` | pole | brak |  |  |
| `input.KEY.M` | pole | brak |  |  |
| `input.KEY.N` | pole | brak |  |  |
| `input.KEY.O` | pole | brak |  |  |
| `input.KEY.P` | pole | brak |  |  |
| `input.KEY.Q` | pole | brak |  |  |
| `input.KEY.R` | pole | brak |  |  |
| `input.KEY.S` | pole | brak |  |  |
| `input.KEY.T` | pole | brak |  |  |
| `input.KEY.U` | pole | brak |  |  |
| `input.KEY.V` | pole | brak |  |  |
| `input.KEY.W` | pole | brak |  |  |
| `input.KEY.X` | pole | brak |  |  |
| `input.KEY.Y` | pole | brak |  |  |
| `input.KEY.Z` | pole | brak |  |  |
| `input.KEY.LeftArrow` | pole | brak |  |  |
| `input.KEY.RightArrow` | pole | brak |  |  |
| `input.KEY.UpArrow` | pole | brak |  |  |
| `input.KEY.DownArrow` | pole | brak |  |  |
| `input.KEY.LeftAlt` | pole | brak |  |  |
| `input.KEY.LeftCtrl` | pole | brak |  |  |
| `input.KEY.LeftBracket` | pole | brak |  |  |
| `input.KEY.LeftSuper` | pole | brak |  |  |
| `input.KEY.LeftShift` | pole | brak |  |  |
| `input.KEY.RightAlt` | pole | brak |  |  |
| `input.KEY.RightCtrl` | pole | brak |  |  |
| `input.KEY.RightBracket` | pole | brak |  |  |
| `input.KEY.RightSuper` | pole | brak |  |  |
| `input.KEY.RightShift` | pole | brak |  |  |
| `input.KEY.Apostrophe` | pole | brak |  |  |
| `input.KEY.BackSlash` | pole | brak |  |  |
| `input.KEY.Backspace` | pole | brak |  |  |
| `input.KEY.CapsLock` | pole | brak |  |  |
| `input.KEY.Comma` | pole | brak |  |  |
| `input.KEY.Delete` | pole | brak |  |  |
| `input.KEY.End` | pole | brak |  |  |
| `input.KEY.Enter` | pole | brak |  |  |
| `input.KEY.Equals` | pole | brak |  |  |
| `input.KEY.Escape` | pole | brak |  |  |
| `input.KEY.Home` | pole | brak |  |  |
| `input.KEY.Insert` | pole | brak |  |  |
| `input.KEY.Minus` | pole | brak |  |  |
| `input.KEY.NumLock` | pole | brak |  |  |
| `input.KEY.PageDown` | pole | brak |  |  |
| `input.KEY.PageUp` | pole | brak |  |  |
| `input.KEY.Pause` | pole | brak |  |  |
| `input.KEY.Period` | pole | brak |  |  |
| `input.KEY.PrintScreen` | pole | brak |  |  |
| `input.KEY.ScrollLock` | pole | brak |  |  |
| `input.KEY.Semicolon` | pole | brak |  |  |
| `input.KEY.Slash` | pole | brak |  |  |
| `input.KEY.Space` | pole | brak |  |  |
| `input.KEY.Tab` | pole | brak |  |  |
| `input.KeyboardEvent` | typ | brak |  |  |
| `input.KeyboardEvent.otherwise).` | pole | brak |  |  |
| `input.KeyboardEvent.code.` | pole | brak |  |  |
| `input.KeyboardEvent.pressed.` | pole | brak |  |  |
| `input.TouchEvent` | typ | brak |  |  |
| `input.TouchEvent.page).` | pole | brak |  |  |
| `input.TouchEvent.multitouch).` | pole | brak |  |  |
| `input.TouchEvent.corner),` | pole | brak |  |  |
| `input.TouchEvent.finger.` | pole | brak |  |  |
| `input.ActionType` | typ | brak |  |  |
| `input.ACTION_TYPE` | typ | brak |  |  |
| `input.ACTION_TYPE.Boolean` | pole | brak |  |  |
| `input.ACTION_TYPE.Number` | pole | brak |  |  |
| `input.ACTION_TYPE.Range` | pole | brak |  |  |
| `input.ActionInfo` | typ | brak |  |  |
| `input.Actioninfo.key` | pole | brak |  |  |
| `input.Actioninfo.type` | pole | brak |  |  |
| `input.Actioninfo.keys` | pole | brak |  |  |
| `input.Actioninfo.name` | pole | brak |  |  |
| `input.Actioninfo.description` | pole | brak |  |  |
| `input.Actioninfo.action` | pole | brak |  |  |
| `input.actions` | pole | brak |  |  |
| `input.registerAction` | funkcja | brak |  |  |
| `input.bindAction` | funkcja | brak |  |  |
| `input.registerActionHandler` | funkcja | brak |  |  |
| `input.getBooleanActionValue` | funkcja | brak |  |  |
| `input.getNumberActionValue` | funkcja | brak |  |  |
| `input.getRangeActionValue` | funkcja | brak |  |  |
| `input.TriggerInfo` | typ | brak |  |  |
| `input.TriggerInfo.key` | pole | brak |  |  |
| `input.TriggerInfo.keys` | pole | brak |  |  |
| `input.TriggerInfo.name` | pole | brak |  |  |
| `input.TriggerInfo.description` | pole | brak |  |  |
| `input.triggers` | pole | brak |  |  |
| `input.registerTrigger` | funkcja | brak |  |  |
| `input.registerTriggerHandler` | funkcja | brak |  |  |
| `input.activateTrigger` | funkcja | brak |  |  |

## `openmw.interfaces`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `interfaces.Activation` | pole | brak |  |  |
| `interfaces.AnimationController` | pole | brak |  |  |
| `interfaces.AI` | pole | brak |  |  |
| `interfaces.Camera` | pole | brak |  |  |
| `interfaces.Combat` | pole | brak |  |  |
| `interfaces.MWUI` | pole | brak |  |  |
| `interfaces.Settings` | pole | brak |  |  |
| `interfaces.UI` | pole | brak |  |  |
| `interfaces.ItemUsage` | pole | brak |  |  |
| `interfaces.SkillProgression` | pole | brak |  |  |
| `interfaces.Crimes` | pole | brak |  |  |
| `interfaces.__index` | funkcja | brak |  |  |

## `openmw.markup`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `markup.decodeYaml` | funkcja | brak |  |  |
| `markup.loadYaml` | funkcja | brak |  |  |

## `openmw.menu`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `menu.STATE` | typ | brak |  |  |
| `menu.STATE.NoGame` | pole | brak |  |  |
| `menu.STATE.Running` | pole | brak |  |  |
| `menu.STATE.Ended` | pole | brak |  |  |
| `menu.getState` | funkcja | brak |  |  |
| `menu.newGame` | funkcja | brak |  |  |
| `menu.loadGame` | funkcja | brak |  |  |
| `menu.deleteGame` | funkcja | brak |  |  |
| `menu.getCurrentSaveDir` | funkcja | brak |  |  |
| `menu.saveGame` | funkcja | brak |  |  |
| `menu.SaveInfo` | typ | brak |  |  |
| `menu.SaveInfo.description` | pole | brak |  |  |
| `menu.SaveInfo.playerName` | pole | brak |  |  |
| `menu.SaveInfo.playerLevel` | pole | brak |  |  |
| `menu.SaveInfo.timePlayed` | pole | brak |  |  |
| `menu.SaveInfo.creationTime` | pole | brak |  |  |
| `menu.SaveInfo.contentFiles` | pole | brak |  |  |
| `menu.getSaves` | funkcja | brak |  |  |
| `menu.getAllSaves` | funkcja | brak |  |  |
| `menu.quit` | funkcja | brak |  |  |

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
| `nearby.COLLISION_TYPE` | typ | brak |  |  |
| `nearby.COLLISION_TYPE.World` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.Door` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.Actor` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.HeightMap` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.Projectile` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.Water` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.World+Door+Actor+HeightMap` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.World+Door+Actor+HeightMap+Projectile+Water` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.camera` | pole | brak |  |  |
| `nearby.COLLISION_TYPE.world` | pole | brak |  |  |
| `nearby.RayCastingResult` | typ | brak |  |  |
| `nearby.RayCastingResult.(true/false)` | pole | brak |  |  |
| `nearby.RayCastingResult.collision)` | pole | brak |  |  |
| `nearby.RayCastingResult.nil)` | pole | brak |  |  |
| `nearby.CastRayOptions` | typ | brak |  |  |
| `nearby.CastRayOptions.ignore` | pole | brak |  |  |
| `nearby.CastRayOptions.collisionType` | pole | brak |  |  |
| `nearby.CastRayOptions.radius` | pole | brak |  |  |
| `nearby.castRay` | funkcja | brak |  |  |
| `nearby.CastRenderingRayOptions` | typ | brak |  |  |
| `nearby.CastRenderingRayOptions.ignore` | pole | brak |  |  |
| `nearby.castRenderingRay` | funkcja | brak |  |  |
| `nearby.asyncCastRenderingRay` | funkcja | brak |  |  |
| `nearby.NAVIGATOR_FLAGS` | typ | brak |  |  |
| `nearby.NAVIGATOR_FLAGS.area.` | pole | brak |  |  |
| `nearby.NAVIGATOR_FLAGS.surface.` | pole | brak |  |  |
| `nearby.NAVIGATOR_FLAGS.way.` | pole | brak |  |  |
| `nearby.NAVIGATOR_FLAGS.files.` | pole | brak |  |  |
| `nearby.COLLISION_SHAPE_TYPE` | typ | brak |  |  |
| `nearby.COLLISION_SHAPE_TYPE.symmetric` | pole | brak |  |  |
| `nearby.COLLISION_SHAPE_TYPE.and` | pole | brak |  |  |
| `nearby.COLLISION_SHAPE_TYPE.Creatures.` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS` | typ | brak |  |  |
| `nearby.FIND_PATH_STATUS.found.` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.position` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.navigation` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.available` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.from` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.imperfect` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.to` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.input` | pole | brak |  |  |
| `nearby.FIND_PATH_STATUS.world` | pole | brak |  |  |
| `nearby.AgentBounds` | typ | brak |  |  |
| `nearby.AgentBounds.shapeType.` | pole | brak |  |  |
| `nearby.AgentBounds.halfExtents.` | pole | brak |  |  |
| `nearby.AreaCosts` | typ | brak |  |  |
| `nearby.AreaCosts.1).` | pole | brak |  |  |
| `nearby.AreaCosts.@{#NAVIGATOR_FLAGS.OpenDoor}` | pole | brak |  |  |
| `nearby.AreaCosts.@{#NAVIGATOR_FLAGS.UsePathgrid}` | pole | brak |  |  |
| `nearby.FindPathOptions` | typ | brak |  |  |
| `nearby.FindPathOptions.use.` | pole | brak |  |  |
| `nearby.FindPathOptions.@{#NAVIGATOR_FLAGS}` | pole | brak |  |  |
| `nearby.FindPathOptions.area.` | pole | brak |  |  |
| `nearby.FindPathOptions.allowed` | pole | brak |  |  |
| `nearby.FindPathOptions.possible.` | pole | brak |  |  |
| `nearby.NavMeshOptions` | typ | brak |  |  |
| `nearby.NavMeshOptions.use.` | pole | brak |  |  |
| `nearby.NavMeshOptions.@{#NAVIGATOR_FLAGS}` | pole | brak |  |  |
| `nearby.FindNearestNavMeshPositionOptions` | typ | brak |  |  |
| `nearby.NavMeshOptions.around` | pole | brak |  |  |
| `nearby.findPath` | funkcja | brak |  |  |
| `nearby.findRandomPointAroundCircle` | funkcja | brak |  |  |
| `nearby.castNavigationRay` | funkcja | brak |  |  |
| `nearby.findNearestNavMeshPosition` | funkcja | brak |  |  |

## `openmw.postprocessing`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `postprocessing.Shader` | typ | brak |  |  |
| `postprocessing.Shader.name` | pole | brak |  |  |
| `postprocessing.Shader.description` | pole | brak |  |  |
| `postprocessing.Shader.author` | pole | brak |  |  |
| `postprocessing.Shader.version` | pole | brak |  |  |
| `postprocessing.load` | funkcja | brak |  |  |
| `postprocessing.getChain` | funkcja | brak |  |  |
| `postprocessing.Shader.enable` | funkcja | brak |  |  |
| `postprocessing.Shader.disable` | funkcja | brak |  |  |
| `postprocessing.Shader.isEnabled` | funkcja | brak |  |  |
| `postprocessing.Shader.setBool` | funkcja | brak |  |  |
| `postprocessing.Shader.setInt` | funkcja | brak |  |  |
| `postprocessing.Shader.setFloat` | funkcja | brak |  |  |
| `postprocessing.Shader.setVector2` | funkcja | brak |  |  |
| `postprocessing.Shader.setVector3` | funkcja | brak |  |  |
| `postprocessing.Shader.setVector4` | funkcja | brak |  |  |
| `postprocessing.Shader.setIntArray` | funkcja | brak |  |  |
| `postprocessing.Shader.setFloatArray` | funkcja | brak |  |  |
| `postprocessing.Shader.setVector2Array` | funkcja | brak |  |  |
| `postprocessing.Shader.setVector3Array` | funkcja | brak |  |  |
| `postprocessing.Shader.setVector4Array` | funkcja | brak |  |  |

## `openmw.self`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `self.Self.isActive` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `self.Self.object` | pole | brak |  |  |
| `self.Self.controls` | pole | brak |  |  |
| `self.ATTACK_TYPE` | typ | brak |  |  |
| `self.ATTACK_TYPE.NoAttack` | pole | brak |  |  |
| `self.ATTACK_TYPE.Any` | pole | brak |  |  |
| `self.ATTACK_TYPE.Chop` | pole | brak |  |  |
| `self.ATTACK_TYPE.Slash` | pole | brak |  |  |
| `self.ATTACK_TYPE.Thrust` | pole | brak |  |  |
| `self.ActorControls` | typ | brak |  |  |
| `self.ActorControls.backward` | pole | brak |  |  |
| `self.ActorControls.left` | pole | brak |  |  |
| `self.ActorControls.up` | pole | brak |  |  |
| `self.ActorControls.walk` | pole | brak |  |  |
| `self.ActorControls.sneak` | pole | brak |  |  |
| `self.ActorControls.jump` | pole | brak |  |  |
| `self.ActorControls.instead.` | pole | brak |  |  |
| `self.Self.enableAI` | funkcja | brak |  |  |

## `openmw.storage`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `storage.LIFE_TIME` | pole | brak |  |  |
| `storage.LifeTime` | typ | brak |  |  |
| `storage.LifeTime.Persistent` | pole | brak |  |  |
| `storage.LifeTime.GameSession` | pole | brak |  |  |
| `storage.LifeTime.Temporary` | pole | brak |  |  |
| `storage.globalSection` | funkcja | brak |  |  |
| `storage.playerSection` | funkcja | brak |  |  |
| `storage.allGlobalSections` | funkcja | brak |  |  |
| `storage.allPlayerSections` | funkcja | brak |  |  |
| `storage.StorageSection` | typ | brak |  |  |
| `storage.StorageSection.get` | funkcja | brak |  |  |
| `storage.StorageSection.getCopy` | funkcja | brak |  |  |
| `storage.StorageSection.subscribe` | funkcja | brak |  |  |
| `storage.StorageSection.asTable` | funkcja | brak |  |  |
| `storage.StorageSection.reset` | funkcja | brak |  |  |
| `storage.StorageSection.removeOnExit` | funkcja | brak |  |  |
| `storage.StorageSection.setLifeTime` | funkcja | brak |  |  |
| `storage.StorageSection.set` | funkcja | brak |  |  |

## `openmw.types`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `types.Actor` | pole | brak |  |  |
| `types.Actor.getEncumbrance` | funkcja | brak |  |  |
| `types.Actor.getCapacity` | funkcja | brak |  |  |
| `types.Actor.getBarterGold` | funkcja | brak |  |  |
| `types.Actor.setBarterGold` | funkcja | brak |  |  |
| `types.Actor.isDead` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Actor.isDeathFinished` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Actor.getPathfindingAgentBounds` | funkcja | brak |  |  |
| `types.Actor.isInActorsProcessingRange` | funkcja | brak |  |  |
| `types.Actor.objectIsInstance` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.Actor.inventory` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.EQUIPMENT_SLOT` | typ | brak |  |  |
| `types.EQUIPMENT_SLOT.Helmet` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Cuirass` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Greaves` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.LeftPauldron` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.RightPauldron` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.LeftGauntlet` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.RightGauntlet` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Boots` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Shirt` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Pants` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Skirt` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Robe` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.LeftRing` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.RightRing` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Amulet` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Belt` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.CarriedRight` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.CarriedLeft` | pole | brak |  |  |
| `types.EQUIPMENT_SLOT.Ammunition` | pole | brak |  |  |
| `types.Actor.EQUIPMENT_SLOT` | pole | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.STANCE` | typ | brak |  |  |
| `types.STANCE.Nothing` | pole | brak |  |  |
| `types.STANCE.Weapon` | pole | brak |  |  |
| `types.STANCE.Spell` | pole | brak |  |  |
| `types.Actor.STANCE` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Actor.canMove` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Actor.getRunSpeed` | funkcja | brak |  |  |
| `types.Actor.getWalkSpeed` | funkcja | brak |  |  |
| `types.Actor.getCurrentSpeed` | funkcja | brak |  |  |
| `types.Actor.isOnGround` | funkcja | brak |  |  |
| `types.Actor.isSwimming` | funkcja | brak |  |  |
| `types.Actor.getStance` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Actor.setStance` | funkcja | brak |  |  |
| `types.Actor.hasEquipped` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.EquipmentTable` | typ | brak |  |  |
| `types.Actor.getEquipment` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.Actor.setEquipment` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.Actor.getSelectedSpell` | funkcja | brak |  |  |
| `types.Actor.setSelectedSpell` | funkcja | brak |  |  |
| `types.Actor.clearSelectedCastable` | funkcja | brak |  |  |
| `types.Actor.getSelectedEnchantedItem` | funkcja | brak |  |  |
| `types.Actor.setSelectedEnchantedItem` | funkcja | brak |  |  |
| `types.Actor.activeEffects` | funkcja | brak |  |  |
| `types.ActorActiveEffects` | typ | brak |  |  |
| `types.ActorActiveEffects.getEffect` | funkcja | brak |  |  |
| `types.ActorActiveEffects.remove` | funkcja | brak |  |  |
| `types.ActorActiveEffects.set` | funkcja | brak |  |  |
| `types.ActorActiveEffects.modify` | funkcja | brak |  |  |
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
| `types.SkillIncreasesForAttributeStats` | typ | brak |  |  |
| `types.SkillIncreasesForAttributeStats.agility` | pole | brak |  |  |
| `types.SkillIncreasesForAttributeStats.endurance` | pole | brak |  |  |
| `types.SkillIncreasesForAttributeStats.intelligence` | pole | brak |  |  |
| `types.SkillIncreasesForAttributeStats.luck` | pole | brak |  |  |
| `types.SkillIncreasesForAttributeStats.personality` | pole | brak |  |  |
| `types.SkillIncreasesForAttributeStats.speed` | pole | brak |  |  |
| `types.SkillIncreasesForAttributeStats.strength` | pole | brak |  |  |
| `types.SkillIncreasesForAttributeStats.willpower` | pole | brak |  |  |
| `types.SkillIncreasesForSpecializationStats` | typ | brak |  |  |
| `types.SkillIncreasesForSpecializationStats.combat` | pole | brak |  |  |
| `types.SkillIncreasesForSpecializationStats.magic` | pole | brak |  |  |
| `types.SkillIncreasesForSpecializationStats.stealth` | pole | brak |  |  |
| `types.LevelStat` | typ | brak |  |  |
| `types.LevelStat.current` | pole | brak |  |  |
| `types.LevelStat.progress` | pole | brak |  |  |
| `types.LevelStat.skillIncreasesForAttribute` | pole | brak |  |  |
| `types.LevelStat.skillIncreasesForSpecialization` | pole | brak |  |  |
| `types.DynamicStat` | typ | brak |  |  |
| `types.DynamicStat.base` | pole | brak |  |  |
| `types.DynamicStat.current` | pole | brak |  |  |
| `types.DynamicStat.modifier` | pole | brak |  |  |
| `types.AttributeStat` | typ | brak |  |  |
| `types.AttributeStat.base` | pole | brak |  |  |
| `types.AttributeStat.damage` | pole | brak |  |  |
| `types.AttributeStat.modified` | pole | brak |  |  |
| `types.AttributeStat.modifier` | pole | brak |  |  |
| `types.SkillStat` | typ | brak |  |  |
| `types.SkillStat.base` | pole | brak |  |  |
| `types.SkillStat.damage` | pole | brak |  |  |
| `types.SkillStat.modified` | pole | brak |  |  |
| `types.SkillStat.modifier` | pole | brak |  |  |
| `types.SkillStat.progress` | pole | brak |  |  |
| `types.AIStat` | typ | brak |  |  |
| `types.AIStat.base` | pole | brak |  |  |
| `types.AIStat.modifier` | pole | brak |  |  |
| `types.AIStat.modified` | pole | brak |  |  |
| `types.ReputationStat` | typ | brak |  |  |
| `types.ReputationStat.current` | pole | brak |  |  |
| `types.DynamicStats` | typ | brak |  |  |
| `types.DynamicStats.health` | funkcja | brak |  |  |
| `types.DynamicStats.magicka` | funkcja | brak |  |  |
| `types.DynamicStats.fatigue` | funkcja | brak |  |  |
| `types.AIStats` | typ | brak |  |  |
| `types.AIStats.alarm` | funkcja | brak |  |  |
| `types.AIStats.fight` | funkcja | brak |  |  |
| `types.AIStats.flee` | funkcja | brak |  |  |
| `types.AIStats.hello` | funkcja | brak |  |  |
| `types.AttributeStats` | typ | brak |  |  |
| `types.AttributeStats.strength` | funkcja | brak |  |  |
| `types.AttributeStats.intelligence` | funkcja | brak |  |  |
| `types.AttributeStats.willpower` | funkcja | brak |  |  |
| `types.AttributeStats.agility` | funkcja | brak |  |  |
| `types.AttributeStats.speed` | funkcja | brak |  |  |
| `types.AttributeStats.endurance` | funkcja | brak |  |  |
| `types.AttributeStats.personality` | funkcja | brak |  |  |
| `types.AttributeStats.luck` | funkcja | brak |  |  |
| `types.SkillStats` | typ | brak |  |  |
| `types.SkillStats.block` | funkcja | brak |  |  |
| `types.SkillStats.armorer` | funkcja | brak |  |  |
| `types.SkillStats.mediumarmor` | funkcja | brak |  |  |
| `types.SkillStats.heavyarmor` | funkcja | brak |  |  |
| `types.SkillStats.bluntweapon` | funkcja | brak |  |  |
| `types.SkillStats.longblade` | funkcja | brak |  |  |
| `types.SkillStats.axe` | funkcja | brak |  |  |
| `types.SkillStats.spear` | funkcja | brak |  |  |
| `types.SkillStats.athletics` | funkcja | brak |  |  |
| `types.SkillStats.enchant` | funkcja | brak |  |  |
| `types.SkillStats.destruction` | funkcja | brak |  |  |
| `types.SkillStats.alteration` | funkcja | brak |  |  |
| `types.SkillStats.illusion` | funkcja | brak |  |  |
| `types.SkillStats.conjuration` | funkcja | brak |  |  |
| `types.SkillStats.mysticism` | funkcja | brak |  |  |
| `types.SkillStats.restoration` | funkcja | brak |  |  |
| `types.SkillStats.alchemy` | funkcja | brak |  |  |
| `types.SkillStats.unarmored` | funkcja | brak |  |  |
| `types.SkillStats.security` | funkcja | brak |  |  |
| `types.SkillStats.sneak` | funkcja | brak |  |  |
| `types.SkillStats.acrobatics` | funkcja | brak |  |  |
| `types.SkillStats.lightarmor` | funkcja | brak |  |  |
| `types.SkillStats.shortblade` | funkcja | brak |  |  |
| `types.SkillStats.marksman` | funkcja | brak |  |  |
| `types.SkillStats.mercantile` | funkcja | brak |  |  |
| `types.SkillStats.speechcraft` | funkcja | brak |  |  |
| `types.SkillStats.handtohand` | funkcja | brak |  |  |
| `types.ActorStats` | typ | brak |  |  |
| `types.ActorStats.dynamic` | pole | brak |  |  |
| `types.ActorStats.attributes` | pole | brak |  |  |
| `types.ActorStats.ai` | pole | brak |  |  |
| `types.ActorStats.level` | funkcja | brak |  |  |
| `types.Actor.stats` | pole | brak |  |  |
| `types.NpcStats` | typ | brak |  |  |
| `types.NpcStats.skills` | pole | brak |  |  |
| `types.NpcStats.reputation` | pole | brak |  |  |
| `types.Item` | pole | brak |  |  |
| `types.Item.objectIsInstance` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Item.getEnchantmentCharge` | funkcja | brak |  |  |
| `types.Item.isRestocking` | funkcja | brak |  |  |
| `types.Item.setEnchantmentCharge` | funkcja | brak |  |  |
| `types.Item.isCarriable` | funkcja | brak |  |  |
| `types.Item.itemData` | funkcja | brak |  |  |
| `types.ItemData` | typ | brak |  |  |
| `types.ItemData.condition` | pole | brak |  |  |
| `types.ItemData.enchantmentCharge` | pole | brak |  |  |
| `types.ItemData.soul` | pole | brak |  |  |
| `types.Creature` | pole | brak |  |  |
| `types.Creature.baseType` | pole | częściowe |  |  |
| `types.Creature.createRecordDraft` | funkcja | brak |  |  |
| `types.Creature.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Creature.objectIsInstance` | funkcja | zaimplementowane | godot/tests/test_lua_api.gd |  |
| `types.CreatureTYPE` | typ | brak |  |  |
| `types.CreatureTYPE.Creatures` | pole | brak |  |  |
| `types.CreatureTYPE.Daedra` | pole | brak |  |  |
| `types.CreatureTYPE.Undead` | pole | brak |  |  |
| `types.CreatureTYPE.Humanoid` | pole | brak |  |  |
| `types.Creature.TYPE` | pole | brak |  |  |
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
| `types.NPC.stats` | pole | brak |  |  |
| `types.NPC.createRecordDraft` | funkcja | brak |  |  |
| `types.NPC.records` | pole | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.NPC.objectIsInstance` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.NPC.getFactions` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.NPC.getFactionRank` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `types.NPC.setFactionRank` | funkcja | brak |  |  |
| `types.NPC.modifyFactionRank` | funkcja | brak |  |  |
| `types.NPC.joinFaction` | funkcja | brak |  |  |
| `types.NPC.leaveFaction` | funkcja | brak |  |  |
| `types.NPC.getFactionReputation` | funkcja | brak |  |  |
| `types.NPC.setFactionReputation` | funkcja | brak |  |  |
| `types.NPC.modifyFactionReputation` | funkcja | brak |  |  |
| `types.NPC.expel` | funkcja | brak |  |  |
| `types.NPC.clearExpelled` | funkcja | brak |  |  |
| `types.NPC.isExpelled` | funkcja | brak |  |  |
| `types.NPC.getDisposition` | funkcja | brak |  |  |
| `types.NPC.getBaseDisposition` | funkcja | brak |  |  |
| `types.NPC.setBaseDisposition` | funkcja | brak |  |  |
| `types.NPC.modifyBaseDisposition` | funkcja | brak |  |  |
| `types.NPC.classes` | pole | brak |  |  |
| `types.Classes.records` | pole | brak |  |  |
| `types.Classes.record` | funkcja | brak |  |  |
| `types.ClassRecord` | typ | brak |  |  |
| `types.ClassRecord.id` | pole | brak |  |  |
| `types.ClassRecord.name` | pole | brak |  |  |
| `types.ClassRecord.attributes` | pole | brak |  |  |
| `types.ClassRecord.majorSkills` | pole | brak |  |  |
| `types.ClassRecord.minorSkills` | pole | brak |  |  |
| `types.ClassRecord.description` | pole | brak |  |  |
| `types.ClassRecord.isPlayable` | pole | brak |  |  |
| `types.ClassRecord.specialization` | pole | brak |  |  |
| `types.NPC.isWerewolf` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.NPC.setWerewolf` | funkcja | brak |  |  |
| `types.NPC.record` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.NPC.races` | pole | brak |  |  |
| `types.Races.records` | pole | brak |  |  |
| `types.Races.record` | funkcja | brak |  |  |
| `types.RaceRecord` | typ | brak |  |  |
| `types.RaceRecord.id` | pole | brak |  |  |
| `types.RaceRecord.name` | pole | brak |  |  |
| `types.RaceRecord.description` | pole | brak |  |  |
| `types.RaceRecord.#number>` | pole | brak |  |  |
| `types.RaceRecord.spells` | pole | brak |  |  |
| `types.RaceRecord.isPlayable` | pole | brak |  |  |
| `types.RaceRecord.isBeast` | pole | brak |  |  |
| `types.RaceRecord.height` | pole | brak |  |  |
| `types.RaceRecord.weight` | pole | brak |  |  |
| `types.RaceRecord.#GenderedNumber>` | pole | brak |  |  |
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
| `types.Player` | pole | brak |  |  |
| `types.PLAYER` | typ | brak |  |  |
| `types.PLAYER.baseType` | pole | brak |  |  |
| `types.PLAYER.objectIsInstance` | funkcja | brak |  |  |
| `types.PLAYER.getCrimeLevel` | funkcja | brak |  |  |
| `types.PLAYER.setCrimeLevel` | funkcja | brak |  |  |
| `types.OFFENSE_TYPE_IDS` | typ | brak |  |  |
| `types.OFFENSE_TYPE_IDS.Theft` | pole | brak |  |  |
| `types.OFFENSE_TYPE_IDS.Assault` | pole | brak |  |  |
| `types.OFFENSE_TYPE_IDS.Murder` | pole | brak |  |  |
| `types.OFFENSE_TYPE_IDS.Trespassing` | pole | brak |  |  |
| `types.OFFENSE_TYPE_IDS.SleepingInOwnedBed` | pole | brak |  |  |
| `types.OFFENSE_TYPE_IDS.Pickpocket` | pole | brak |  |  |
| `types.PLAYER.OFFENSE_TYPE` | pole | brak |  |  |
| `types.PLAYER.isCharGenFinished` | funkcja | brak |  |  |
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
| `types.PLAYER.getControlSwitch` | funkcja | brak |  |  |
| `types.PLAYER.setControlSwitch` | funkcja | brak |  |  |
| `types.ControlSwitch` | typ | brak |  |  |
| `types.CONTROL_SWITCH` | typ | brak |  |  |
| `types.CONTROL_SWITCH.move` | pole | brak |  |  |
| `types.CONTROL_SWITCH.attack` | pole | brak |  |  |
| `types.CONTROL_SWITCH.jump` | pole | brak |  |  |
| `types.CONTROL_SWITCH.direction` | pole | brak |  |  |
| `types.CONTROL_SWITCH.magic` | pole | brak |  |  |
| `types.CONTROL_SWITCH.view` | pole | brak |  |  |
| `types.CONTROL_SWITCH.time` | pole | brak |  |  |
| `types.PLAYER.CONTROL_SWITCH` | pole | brak |  |  |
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
| `types.PLAYER.sendMenuEvent` | funkcja | brak |  |  |
| `types.Armor` | pole | brak |  |  |
| `types.Armor.baseType` | pole | częściowe |  |  |
| `types.Armor.objectIsInstance` | funkcja | częściowe |  |  |
| `types.ArmorTYPE` | typ | brak |  |  |
| `types.ArmorTYPE.Helmet` | pole | brak |  |  |
| `types.ArmorTYPE.Cuirass` | pole | brak |  |  |
| `types.ArmorTYPE.LPauldron` | pole | brak |  |  |
| `types.ArmorTYPE.RPauldron` | pole | brak |  |  |
| `types.ArmorTYPE.Greaves` | pole | brak |  |  |
| `types.ArmorTYPE.Boots` | pole | brak |  |  |
| `types.ArmorTYPE.LGauntlet` | pole | brak |  |  |
| `types.ArmorTYPE.RGauntlet` | pole | brak |  |  |
| `types.ArmorTYPE.Shield` | pole | brak |  |  |
| `types.ArmorTYPE.LBracer` | pole | brak |  |  |
| `types.ArmorTYPE.RBracer` | pole | brak |  |  |
| `types.Armor.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Armor.TYPE` | pole | brak |  |  |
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
| `types.BookSKILL` | typ | brak |  |  |
| `types.BookSKILL.acrobatics` | pole | brak |  |  |
| `types.BookSKILL.alchemy` | pole | brak |  |  |
| `types.BookSKILL.alteration` | pole | brak |  |  |
| `types.BookSKILL.armorer` | pole | brak |  |  |
| `types.BookSKILL.athletics` | pole | brak |  |  |
| `types.BookSKILL.axe` | pole | brak |  |  |
| `types.BookSKILL.block` | pole | brak |  |  |
| `types.BookSKILL.bluntWeapon` | pole | brak |  |  |
| `types.BookSKILL.conjuration` | pole | brak |  |  |
| `types.BookSKILL.destruction` | pole | brak |  |  |
| `types.BookSKILL.enchant` | pole | brak |  |  |
| `types.BookSKILL.handToHand` | pole | brak |  |  |
| `types.BookSKILL.heavyArmor` | pole | brak |  |  |
| `types.BookSKILL.illusion` | pole | brak |  |  |
| `types.BookSKILL.lightArmor` | pole | brak |  |  |
| `types.BookSKILL.longBlade` | pole | brak |  |  |
| `types.BookSKILL.marksman` | pole | brak |  |  |
| `types.BookSKILL.mediumArmor` | pole | brak |  |  |
| `types.BookSKILL.mercantile` | pole | brak |  |  |
| `types.BookSKILL.mysticism` | pole | brak |  |  |
| `types.BookSKILL.restoration` | pole | brak |  |  |
| `types.BookSKILL.security` | pole | brak |  |  |
| `types.BookSKILL.shortBlade` | pole | brak |  |  |
| `types.BookSKILL.sneak` | pole | brak |  |  |
| `types.BookSKILL.spear` | pole | brak |  |  |
| `types.BookSKILL.speechcraft` | pole | brak |  |  |
| `types.BookSKILL.unarmored` | pole | brak |  |  |
| `types.Book.SKILL` | pole | brak |  |  |
| `types.Book.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.BookRecord` | typ | brak |  |  |
| `types.BookRecord.id` | pole | brak |  |  |
| `types.BookRecord.name` | pole | brak |  |  |
| `types.BookRecord.model` | pole | brak |  |  |
| `types.BookRecord.mwscript` | pole | brak |  |  |
| `types.BookRecord.icon` | pole | brak |  |  |
| `types.BookRecord.enchant` | pole | brak |  |  |
| `types.BookRecord.text` | pole | brak |  |  |
| `types.BookRecord.weight` | pole | brak |  |  |
| `types.BookRecord.value` | pole | brak |  |  |
| `types.BookRecord.skill` | pole | brak |  |  |
| `types.BookRecord.isScroll` | pole | brak |  |  |
| `types.BookRecord.enchantCapacity` | pole | brak |  |  |
| `types.Book.createRecordDraft` | funkcja | brak |  |  |
| `types.Clothing` | pole | brak |  |  |
| `types.Clothing.baseType` | pole | częściowe |  |  |
| `types.Clothing.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Clothing.objectIsInstance` | funkcja | częściowe |  |  |
| `types.ClothingTYPE` | typ | brak |  |  |
| `types.ClothingTYPE.Amulet` | pole | brak |  |  |
| `types.ClothingTYPE.Belt` | pole | brak |  |  |
| `types.ClothingTYPE.LGlove` | pole | brak |  |  |
| `types.ClothingTYPE.Pants` | pole | brak |  |  |
| `types.ClothingTYPE.RGlove` | pole | brak |  |  |
| `types.ClothingTYPE.Ring` | pole | brak |  |  |
| `types.ClothingTYPE.Robe` | pole | brak |  |  |
| `types.ClothingTYPE.Shirt` | pole | brak |  |  |
| `types.ClothingTYPE.Shoes` | pole | brak |  |  |
| `types.ClothingTYPE.Skirt` | pole | brak |  |  |
| `types.Clothing.TYPE` | pole | brak |  |  |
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
| `types.IngredientRecord` | typ | brak |  |  |
| `types.IngredientRecord.id` | pole | brak |  |  |
| `types.IngredientRecord.name` | pole | brak |  |  |
| `types.IngredientRecord.model` | pole | brak |  |  |
| `types.IngredientRecord.mwscript` | pole | brak |  |  |
| `types.IngredientRecord.icon` | pole | brak |  |  |
| `types.IngredientRecord.weight` | pole | brak |  |  |
| `types.IngredientRecord.value` | pole | brak |  |  |
| `types.IngredientRecord.effects` | pole | brak |  |  |
| `types.Lockable` | pole | brak |  |  |
| `types.LOCKABLE.objectIsInstance` | funkcja | brak |  |  |
| `types.LOCKABLE.getKeyRecord` | funkcja | brak |  |  |
| `types.LOCKABLE.setKeyRecord` | funkcja | brak |  |  |
| `types.LOCKABLE.getTrapSpell` | funkcja | brak |  |  |
| `types.LOCKABLE.setTrapSpell` | funkcja | brak |  |  |
| `types.LOCKABLE.getLockLevel` | funkcja | brak |  |  |
| `types.LOCKABLE.isLocked` | funkcja | brak |  |  |
| `types.LOCKABLE.lock` | funkcja | brak |  |  |
| `types.LOCKABLE.unlock` | funkcja | brak |  |  |
| `types.Light` | pole | brak |  |  |
| `types.Light.baseType` | pole | częściowe |  |  |
| `types.Light.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Light.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Light.createRecordDraft` | funkcja | brak |  |  |
| `types.Light.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.LightRecord` | typ | brak |  |  |
| `types.LightRecord.id` | pole | brak |  |  |
| `types.LightRecord.name` | pole | brak |  |  |
| `types.LightRecord.model` | pole | brak |  |  |
| `types.LightRecord.mwscript` | pole | brak |  |  |
| `types.LightRecord.icon` | pole | brak |  |  |
| `types.LightRecord.sound` | pole | brak |  |  |
| `types.LightRecord.weight` | pole | brak |  |  |
| `types.LightRecord.value` | pole | brak |  |  |
| `types.LightRecord.duration` | pole | brak |  |  |
| `types.LightRecord.radius` | pole | brak |  |  |
| `types.LightRecord.color` | pole | brak |  |  |
| `types.LightRecord.isCarriable` | pole | brak |  |  |
| `types.LightRecord.isDynamic` | pole | brak |  |  |
| `types.LightRecord.isFire` | pole | brak |  |  |
| `types.LightRecord.isFlicker` | pole | brak |  |  |
| `types.LightRecord.isFlickerSlow` | pole | brak |  |  |
| `types.LightRecord.isNegative` | pole | brak |  |  |
| `types.LightRecord.isOffByDefault` | pole | brak |  |  |
| `types.LightRecord.isPulse` | pole | brak |  |  |
| `types.LightRecord.isPulseSlow` | pole | brak |  |  |
| `types.Miscellaneous` | pole | brak |  |  |
| `types.Miscellaneous.baseType` | pole | częściowe |  |  |
| `types.Miscellaneous.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Miscellaneous.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Miscellaneous.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Miscellaneous.getSoul` | funkcja | brak |  |  |
| `types.Miscellaneous.createRecordDraft` | funkcja | brak |  |  |
| `types.Miscellaneous.setSoul` | funkcja | brak |  |  |
| `types.MiscellaneousRecord` | typ | brak |  |  |
| `types.MiscellaneousRecord.id` | pole | brak |  |  |
| `types.MiscellaneousRecord.name` | pole | brak |  |  |
| `types.MiscellaneousRecord.model` | pole | brak |  |  |
| `types.MiscellaneousRecord.mwscript` | pole | brak |  |  |
| `types.MiscellaneousRecord.icon` | pole | brak |  |  |
| `types.MiscellaneousRecord.weight` | pole | brak |  |  |
| `types.MiscellaneousRecord.value` | pole | brak |  |  |
| `types.MiscellaneousRecord.isKey` | pole | brak |  |  |
| `types.Potion` | pole | brak |  |  |
| `types.Potion.baseType` | pole | częściowe |  |  |
| `types.Potion.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Potion.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Potion.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Potion.createRecordDraft` | funkcja | brak |  |  |
| `types.PotionRecord` | typ | brak |  |  |
| `types.PotionRecord.id` | pole | brak |  |  |
| `types.PotionRecord.name` | pole | brak |  |  |
| `types.PotionRecord.model` | pole | brak |  |  |
| `types.PotionRecord.mwscript` | pole | brak |  |  |
| `types.PotionRecord.icon` | pole | brak |  |  |
| `types.PotionRecord.weight` | pole | brak |  |  |
| `types.PotionRecord.value` | pole | brak |  |  |
| `types.PotionRecord.effects` | pole | brak |  |  |
| `types.PotionRecord.isAutocalc` | pole | brak |  |  |
| `types.Weapon` | pole | brak |  |  |
| `types.Weapon.baseType` | pole | częściowe |  |  |
| `types.Weapon.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Weapon.objectIsInstance` | funkcja | częściowe |  |  |
| `types.WeaponTYPE` | typ | brak |  |  |
| `types.WeaponTYPE.ShortBladeOneHand` | pole | brak |  |  |
| `types.WeaponTYPE.LongBladeOneHand` | pole | brak |  |  |
| `types.WeaponTYPE.LongBladeTwoHand` | pole | brak |  |  |
| `types.WeaponTYPE.BluntOneHand` | pole | brak |  |  |
| `types.WeaponTYPE.BluntTwoClose` | pole | brak |  |  |
| `types.WeaponTYPE.BluntTwoWide` | pole | brak |  |  |
| `types.WeaponTYPE.SpearTwoWide` | pole | brak |  |  |
| `types.WeaponTYPE.AxeOneHand` | pole | brak |  |  |
| `types.WeaponTYPE.AxeTwoHand` | pole | brak |  |  |
| `types.WeaponTYPE.MarksmanBow` | pole | brak |  |  |
| `types.WeaponTYPE.MarksmanCrossbow` | pole | brak |  |  |
| `types.WeaponTYPE.MarksmanThrown` | pole | brak |  |  |
| `types.WeaponTYPE.Arrow` | pole | brak |  |  |
| `types.WeaponTYPE.Bolt` | pole | brak |  |  |
| `types.Weapon.TYPE` | pole | brak |  |  |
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
| `types.ApparatusTYPE` | typ | brak |  |  |
| `types.ApparatusTYPE.MortarPestle` | pole | brak |  |  |
| `types.ApparatusTYPE.Alembic` | pole | brak |  |  |
| `types.ApparatusTYPE.Calcinator` | pole | brak |  |  |
| `types.ApparatusTYPE.Retort` | pole | brak |  |  |
| `types.Apparatus.TYPE` | pole | brak |  |  |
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
| `types.Probe.createRecordDraft` | funkcja | brak |  |  |
| `types.Probe.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Probe.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Probe.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.ProbeRecord` | typ | brak |  |  |
| `types.ProbeRecord.id` | pole | brak |  |  |
| `types.ProbeRecord.name` | pole | brak |  |  |
| `types.ProbeRecord.model` | pole | brak |  |  |
| `types.ProbeRecord.mwscript` | pole | brak |  |  |
| `types.ProbeRecord.icon` | pole | brak |  |  |
| `types.ProbeRecord.maxCondition` | pole | brak |  |  |
| `types.ProbeRecord.weight` | pole | brak |  |  |
| `types.ProbeRecord.value` | pole | brak |  |  |
| `types.ProbeRecord.quality` | pole | brak |  |  |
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
| `types.ActivatorRecord` | typ | brak |  |  |
| `types.ActivatorRecord.id` | pole | brak |  |  |
| `types.ActivatorRecord.name` | pole | brak |  |  |
| `types.ActivatorRecord.model` | pole | brak |  |  |
| `types.ActivatorRecord.mwscript` | pole | brak |  |  |
| `types.Activator.createRecordDraft` | funkcja | brak |  |  |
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
| `types.DoorSTATE` | typ | brak |  |  |
| `types.DoorSTATE.Idle` | pole | brak |  |  |
| `types.DoorSTATE.Opening` | pole | brak |  |  |
| `types.DoorSTATE.Closing` | pole | brak |  |  |
| `types.Door.STATE` | pole | brak |  |  |
| `types.Door.createRecordDraft` | funkcja | brak |  |  |
| `types.Door.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Door.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Door.isTeleport` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `types.Door.destPosition` | funkcja | brak |  |  |
| `types.Door.destRotation` | funkcja | brak |  |  |
| `types.Door.destCell` | funkcja | brak |  |  |
| `types.Door.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Door.getDoorState` | funkcja | brak |  |  |
| `types.Door.isOpen` | funkcja | brak |  |  |
| `types.Door.isClosed` | funkcja | brak |  |  |
| `types.Door.activateDoor` | funkcja | brak |  |  |
| `types.DoorRecord` | typ | brak |  |  |
| `types.DoorRecord.id` | pole | brak |  |  |
| `types.DoorRecord.name` | pole | brak |  |  |
| `types.DoorRecord.model` | pole | brak |  |  |
| `types.DoorRecord.mwscript` | pole | brak |  |  |
| `types.DoorRecord.openSound` | pole | brak |  |  |
| `types.DoorRecord.closeSound` | pole | brak |  |  |
| `types.Static` | pole | brak |  |  |
| `types.Static.createRecordDraft` | funkcja | brak |  |  |
| `types.Static.records` | pole | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.Static.objectIsInstance` | funkcja | częściowe |  |  |
| `types.Static.record` | funkcja | częściowe |  | rekord: podzbiór pól (id, name, model, icon, mwscript, weight, value, enchant, type …) |
| `types.StaticRecord` | typ | brak |  |  |
| `types.StaticRecord.id` | pole | brak |  |  |
| `types.StaticRecord.model` | pole | brak |  |  |
| `types.LevelledCreature` | pole | brak |  |  |
| `types.CreatureLevelledList` | typ | brak |  |  |
| `types.CreatureLevelledList.records` | pole | brak |  |  |
| `types.CreatureLevelledList.objectIsInstance` | funkcja | brak |  |  |
| `types.CreatureLevelledList.record` | funkcja | brak |  |  |
| `types.CreatureLevelledListRecord` | typ | brak |  |  |
| `types.CreatureLevelledListRecord.id` | pole | brak |  |  |
| `types.CreatureLevelledListRecord.chanceNone` | pole | brak |  |  |
| `types.CreatureLevelledListRecord.calculateFromAllLevels` | pole | brak |  |  |
| `types.CreatureLevelledListRecord.creatures` | pole | brak |  |  |
| `types.CreatureLevelledListRecord.getRandomId` | funkcja | brak |  |  |
| `types.LevelledListItem` | typ | brak |  |  |
| `types.LevelledListItem.id` | pole | brak |  |  |
| `types.LevelledListItem.level` | pole | brak |  |  |
| `types.ESM4Activator` | pole | brak |  |  |
| `types.ESM4Ammunition` | pole | brak |  |  |
| `types.ESM4Armor` | pole | brak |  |  |
| `types.ESM4Book` | pole | brak |  |  |
| `types.ESM4Clothing` | pole | brak |  |  |
| `types.ESM4Door` | pole | brak |  |  |
| `types.ESM4Flora` | pole | brak |  |  |
| `types.ESM4Terminal` | pole | brak |  |  |
| `types.ESM4Ingredient` | pole | brak |  |  |
| `types.ESM4ItemMod` | pole | brak |  |  |
| `types.ESM4Light` | pole | brak |  |  |
| `types.ESM4Miscellaneous` | pole | brak |  |  |
| `types.ESM4MovableStatic` | pole | brak |  |  |
| `types.ESM4Potion` | pole | brak |  |  |
| `types.ESM4Static` | pole | brak |  |  |
| `types.ESM4StaticCollection` | pole | brak |  |  |
| `types.ESM4Weapon` | pole | brak |  |  |
| `types.ESM4Terminal.records` | pole | brak |  |  |
| `types.ESM4Terminal.objectIsInstance` | funkcja | brak |  |  |
| `types.ESM4Terminal.record` | funkcja | brak |  |  |
| `types.ESM4TerminalRecord` | typ | brak |  |  |
| `types.ESM4TerminalRecord.id` | pole | brak |  |  |
| `types.ESM4TerminalRecord.editorId` | pole | brak |  |  |
| `types.ESM4TerminalRecord.name` | pole | brak |  |  |
| `types.ESM4TerminalRecord.model` | pole | brak |  |  |
| `types.ESM4TerminalRecord.text` | pole | brak |  |  |
| `types.ESM4TerminalRecord.resultText` | pole | brak |  |  |
| `types.ESM4Door.baseType` | pole | brak |  |  |
| `types.ESM4Door.objectIsInstance` | funkcja | brak |  |  |
| `types.ESM4Door.isTeleport` | funkcja | brak |  |  |
| `types.ESM4Door.destPosition` | funkcja | brak |  |  |
| `types.ESM4Door.destRotation` | funkcja | brak |  |  |
| `types.ESM4Door.destCell` | funkcja | brak |  |  |
| `types.ESM4Door.record` | funkcja | brak |  |  |
| `types.ESM4Door.records` | pole | brak |  |  |
| `types.ESM4DoorRecord` | typ | brak |  |  |
| `types.ESM4DoorRecord.id` | pole | brak |  |  |
| `types.ESM4DoorRecord.name` | pole | brak |  |  |
| `types.ESM4DoorRecord.model` | pole | brak |  |  |
| `types.ESM4DoorRecord.openSound` | pole | brak |  |  |
| `types.ESM4DoorRecord.closeSound` | pole | brak |  |  |

## `openmw.ui`

| Symbol | Rodzaj | Status | Test | Uwagi |
|---|---|---|---|---|
| `ui.TYPE` | pole | brak |  |  |
| `ui.ALIGNMENT` | typ | brak |  |  |
| `ui.ALIGNMENT.Start` | pole | brak |  |  |
| `ui.ALIGNMENT.Center` | pole | brak |  |  |
| `ui.ALIGNMENT.End` | pole | brak |  |  |
| `ui.layers` | pole | brak |  |  |
| `ui.TYPE.Base` | pole | brak |  |  |
| `ui.TYPE.Display` | pole | brak |  |  |
| `ui.TYPE.Accepts` | pole | brak |  |  |
| `ui.TYPE.Can` | pole | brak |  |  |
| `ui.TYPE.Displays` | pole | brak |  |  |
| `ui.TYPE.Aligns` | pole | brak |  |  |
| `ui.TYPE.Automatically` | pole | brak |  |  |
| `ui.showMessage` | funkcja | brak |  |  |
| `ui.CONSOLE_COLOR` | pole | brak |  |  |
| `ui.CONSOLE_COLOR.Default` | pole | brak |  |  |
| `ui.CONSOLE_COLOR.Error` | pole | brak |  |  |
| `ui.CONSOLE_COLOR.Success` | pole | brak |  |  |
| `ui.CONSOLE_COLOR.Info` | pole | brak |  |  |
| `ui.printToConsole` | funkcja | brak |  |  |
| `ui.setConsoleMode` | funkcja | brak |  |  |
| `ui.setConsoleSelectedObject` | funkcja | brak |  |  |
| `ui.screenSize` | funkcja | brak |  |  |
| `ui.content` | funkcja | brak |  |  |
| `ui.create` | funkcja | brak |  |  |
| `ui.registerSettingsPage` | funkcja | brak |  |  |
| `ui.removeSettingsPage` | funkcja | brak |  |  |
| `ui.SettingsPageOptions` | typ | brak |  |  |
| `ui.SettingsPageOptions.name` | pole | brak |  |  |
| `ui.SettingsPageOptions.searchHints` | pole | brak |  |  |
| `ui.SettingsPageOptions.element` | pole | brak |  |  |
| `ui.updateAll` | funkcja | brak |  |  |
| `ui.Layout` | typ | brak |  |  |
| `ui.Layout.Type` | pole | brak |  |  |
| `ui.Layout.layer` | pole | brak |  |  |
| `ui.Layout.name` | pole | brak |  |  |
| `ui.Layout.props` | pole | brak |  |  |
| `ui.Layout.events` | pole | brak |  |  |
| `ui.Layout.content` | pole | brak |  |  |
| `ui.Layout.template` | pole | brak |  |  |
| `ui.Layout.external` | pole | brak |  |  |
| `ui.Layout.Arbitrary` | pole | brak |  |  |
| `ui.Template` | typ | brak |  |  |
| `ui.Template.props` | pole | brak |  |  |
| `ui.Template.content` | pole | brak |  |  |
| `ui.Template.One` | pole | brak |  |  |
| `ui.Layer` | typ | brak |  |  |
| `ui.Layer.name` | pole | brak |  |  |
| `ui.Layer.size` | pole | brak |  |  |
| `ui.Layers` | typ | brak |  |  |
| `ui.Layers.indexOf` | funkcja | brak |  |  |
| `ui.Layers.insertAfter` | funkcja | brak |  |  |
| `ui.Layers.insertBefore` | funkcja | brak |  |  |
| `ui.Content` | typ | brak |  |  |
| `ui.Content.__index` | funkcja | brak |  |  |
| `ui.Content.insert` | funkcja | brak |  |  |
| `ui.Content.add` | funkcja | brak |  |  |
| `ui.Content.indexOf` | funkcja | brak |  |  |
| `ui.Element` | typ | brak |  |  |
| `ui.Element.update` | funkcja | brak |  |  |
| `ui.Element.destroy` | funkcja | brak |  |  |
| `ui.Element.layout` | pole | brak |  |  |
| `ui.MouseEvent` | typ | brak |  |  |
| `ui.MouseEvent.position` | pole | brak |  |  |
| `ui.MouseEvent.offset` | pole | brak |  |  |
| `ui.MouseEvent.button` | pole | brak |  |  |
| `ui.texture` | funkcja | brak |  |  |
| `ui.TextureResource` | typ | brak |  |  |
| `ui.TextureResourceOptions` | typ | brak |  |  |
| `ui.TextureResourceOptions.path` | pole | brak |  |  |
| `ui.TextureResourceOptions.offset` | pole | brak |  |  |
| `ui.TextureResourceOptions.size` | pole | brak |  |  |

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
| `vfs.FileHandle` | typ | brak |  |  |
| `vfs.FileHandle.fileName` | pole | brak |  |  |
| `vfs.FileHandle.close` | funkcja | brak |  |  |
| `vfs.FileHandle.lines` | funkcja | brak |  |  |
| `vfs.FileHandle.seek` | funkcja | brak |  |  |
| `vfs.FileHandle.read` | funkcja | brak |  |  |
| `vfs.fileExists` | funkcja | brak |  |  |
| `vfs.open` | funkcja | brak |  |  |
| `vfs.lines` | funkcja | brak |  |  |
| `vfs.pathsWithPrefix` | funkcja | brak |  |  |
| `vfs.type` | funkcja | brak |  |  |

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
| `world.setSimulationTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.getGameTime` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.getGameTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.setGameTimeScale` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.isWorldPaused` | funkcja | częściowe |  | zaimplementowane według kodu OpenMW, bez testu regresji lub z uproszczeniem (np. rekordy – podzbiór pól, isDead/isDeathFinished – jedna flaga, stance/canMove – brak w porcie) |
| `world.pause` | funkcja | częściowe |  | znaczniki pauzy zapamiętywane i Lua widzi pauzę; gra (fizyka, AI) nie jest wstrzymywana |
| `world.unpause` | funkcja | częściowe |  | znaczniki pauzy zapamiętywane i Lua widzi pauzę; gra (fizyka, AI) nie jest wstrzymywana |
| `world.getPausedTags` | funkcja | częściowe |  | znaczniki pauzy zapamiętywane i Lua widzi pauzę; gra (fizyka, AI) nie jest wstrzymywana |
| `world.getObjectByFormId` | funkcja | brak |  |  |
| `world.createObject` | funkcja | zgodne | godot/tests/test_lua_api.gd, godot/tests/test_lua_mta.gd, tools/lua_compare/cases/mta_equipment.json |  |
| `world.createRecord` | funkcja | brak |  |  |
| `world.vfx` | pole | brak |  |  |
| `world.VFX.spawn` | funkcja | brak |  |  |
| `world.VFX.remove` | funkcja | brak |  |  |
| `world.advanceTime` | funkcja | brak |  |  |
