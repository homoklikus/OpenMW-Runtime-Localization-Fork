"""Pisownia identyfikatorów (RefId) taka jak w OpenMW 0.51.

components/esm/stringrefid.cpp trzyma jedną pulę napisów dla wszystkich typów rekordów, bez rozróżniania wielkości
liter: obowiązuje pisownia, która pojawiła się pierwsza – w stałych C++ albo w plikach treści (dowolny podrekord
z identyfikatorem). Dlatego skrypt „Sound_Boat_Creak” ma w OpenMW pisownię dźwięku „sound_boat_creak” wczytanego
wcześniej, a stworzenie „almalexia” z Tribunala – pisownię tematu dialogu „Almalexia” z Morrowind.esm. Widoczne w Lua
(tostring rekordu, RefId::toDebugString)."""

from __future__ import annotations

# stałe globalne C++ (tworzone przed wczytaniem danych): mwclass/npc.cpp NpcParts, ContainerStore::sGoldId, loadcell.cpp
_GLOBALS = ("Swim Left", "Swim Right", "FootWaterLeft", "FootWaterRight", "FootBareLeft", "FootBareRight", "footLightLeft",
            "footLightRight", "FootMedRight", "FootMedLeft", "footHeavyLeft", "footHeavyRight", "gold_001", "sys::default")
# loadmgef.cpp: MagicEffect::WaterBreathing …
_EFFECTS = """
    WaterBreathing SwiftSwim WaterWalking Shield FireShield LightningShield FrostShield Burden Feather Jump Levitate
    SlowFall Lock Open FireDamage ShockDamage FrostDamage DrainAttribute DrainHealth DrainMagicka DrainFatigue
    DrainSkill DamageAttribute DamageHealth DamageMagicka DamageFatigue DamageSkill Poison WeaknessToFire
    WeaknessToFrost WeaknessToShock WeaknessToMagicka WeaknessToCommonDisease WeaknessToBlightDisease
    WeaknessToCorprusDisease WeaknessToPoison WeaknessToNormalWeapons DisintegrateWeapon DisintegrateArmor
    Invisibility Chameleon Light Sanctuary NightEye Charm Paralyze Silence Blind Sound CalmHumanoid CalmCreature
    FrenzyHumanoid FrenzyCreature DemoralizeHumanoid DemoralizeCreature RallyHumanoid RallyCreature Dispel Soultrap
    Telekinesis Mark Recall DivineIntervention AlmsiviIntervention DetectAnimal DetectEnchantment DetectKey
    SpellAbsorption Reflect CureCommonDisease CureBlightDisease CureCorprusDisease CurePoison CureParalyzation
    RestoreAttribute RestoreHealth RestoreMagicka RestoreFatigue RestoreSkill FortifyAttribute FortifyHealth
    FortifyMagicka FortifyFatigue FortifySkill FortifyMaximumMagicka AbsorbAttribute AbsorbHealth AbsorbMagicka
    AbsorbFatigue AbsorbSkill ResistFire ResistFrost ResistShock ResistMagicka ResistCommonDisease
    ResistBlightDisease ResistCorprusDisease ResistPoison ResistNormalWeapons ResistParalysis RemoveCurse TurnUndead
    SummonScamp SummonClannfear SummonDaedroth SummonDremora SummonAncestralGhost SummonSkeletalMinion
    SummonBonewalker SummonGreaterBonewalker SummonBonelord SummonWingedTwilight SummonHunger SummonGoldenSaint
    SummonFlameAtronach SummonFrostAtronach SummonStormAtronach FortifyAttack CommandCreature CommandHumanoid
    BoundDagger BoundLongsword BoundMace BoundBattleAxe BoundSpear BoundLongbow ExtraSpell BoundCuirass BoundHelm
    BoundBoots BoundShield BoundGloves Corprus Vampirism SummonCenturionSphere SunDamage StuntedMagicka
    SummonFabricant SummonWolf SummonBear SummonBonewolf
""".split()

# loadskil.cpp, loadattr.cpp: Skill::Block …, Attribute::Strength …
_STATS = """
    Strength Intelligence Willpower Agility Speed Endurance Personality Luck Block Armorer MediumArmor HeavyArmor
    BluntWeapon LongBlade Axe Spear Athletics Enchant Destruction Alteration Illusion Conjuration Mysticism
    Restoration Alchemy Unarmored Security Sneak Acrobatics LightArmor ShortBlade Marksman Mercantile Speechcraft
    HandToHand
""".split()

_ITEM = ("NAME", "SCRI", "ENAM")
# podrekordy czytane jako RefId (components/esm3/load*.cpp), poza NAME
_SUBS = {
    "BOOK": _ITEM, "WEAP": _ITEM, "ARMO": _ITEM + ("BNAM", "CNAM"), "CLOT": _ITEM + ("BNAM", "CNAM"), "BODY": ("NAME", "FNAM"),
    "DOOR": ("NAME", "SCRI", "SNAM", "ANAM"), "LIGH": ("NAME", "SCRI", "SNAM"), "FACT": ("NAME", "ANAM"),
    "MGEF": ("BSND", "CSND", "HSND", "ASND", "CVFX", "BVFX", "HVFX", "AVFX"), "REGN": ("NAME", "BNAM", "SNAM"),
    "LEVI": ("NAME", "INAM"), "LEVC": ("NAME", "CNAM"), "NPC_": ("NAME", "RNAM", "CNAM", "ANAM", "BNAM", "KNAM", "SCRI", "NPCO", "NPCS"),
    "CREA": ("NAME", "CNAM", "SCRI", "NPCO", "NPCS"), "CONT": ("NAME", "SCRI", "NPCO"), "RACE": ("NAME", "NPCS"),
    "BSGN": ("NAME", "NPCS"), "SNDG": ("NAME", "CNAM", "SNAM"), "SCPT": ("SCHD",),
    "INFO": ("INAM", "PNAM", "NNAM", "ONAM", "RNAM", "CNAM", "FNAM", "ANAM", "DNAM"), "SKIL": (), "LAND": (), "PGRD": ("NAME",),
}


class RefIdPool:
    def __init__(self):
        self.first: dict = {}
        for s in (*_GLOBALS, *_EFFECTS, *_STATS):
            self.first.setdefault(s.lower(), s)

    def see(self, rec) -> None:
        """Identyfikatory rekordu w kolejności podrekordów (tak jak load() w OpenMW)."""
        want = _SUBS.get(rec.type, ("NAME", "SCRI"))
        cell = rec.type == "CELL"
        if cell:
            want = ("NAME", "RGNN")
        for s in rec.subs:
            if cell and s.name in ("FRMR", "MVRF"):
                break                          # Cell::load: referencje wczytywane dopiero z komórką
            if s.name not in want:
                continue
            d = s.data[4:36] if s.name == "NPCO" else s.data[:32] if s.name == "SCHD" or (rec.type == "REGN" and s.name == "SNAM") else s.data
            z = d.find(b"\0")
            t = (d[:z] if z >= 0 else d).decode("cp1252", "replace")
            if t:
                self.first.setdefault(t.lower(), t)

    def shown(self, rid: str) -> str:
        return self.first.get(rid.lower(), rid)

    def apply(self, records: dict) -> int:
        """Pole „id” rekordów w pisowni puli; zwraca liczbę zmienionych. INFO i DIAL mają własną obsługę."""
        n = 0
        for bucket in records.values():
            for o in bucket.values():
                rid = o.get("id")
                if isinstance(rid, str) and rid:
                    s = self.shown(rid)
                    if s != rid:
                        o["id"] = s
                        n += 1
        return n
