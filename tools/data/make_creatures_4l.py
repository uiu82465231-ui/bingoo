"""Generate data/definitions/creatures_4l.json (Phase 4L creature registry).
Run: python3 make_creatures_4l.py <repo_root>. Species ids match the ids the
game already spawns (WildlifeBody.species_id) and content_1b creatures."""
import json, sys
root = sys.argv[1]

# Environment profiles: levels 0..3 per hazard; aquatic = can work underwater.
def prof(o2=True, heat=0, cold=0, pressure=0, toxic=0, aquatic=False, gravity=1):
    return {"needs_oxygen": o2, "heat": heat, "cold": cold, "pressure": pressure, "toxic": toxic, "aquatic": aquatic, "gravity": gravity}

def stats(hp, atk, df, spd, rng, cd):
    return {"base_health": hp, "base_attack": atk, "base_defense": df, "movement_speed": spd, "attack_range": rng, "attack_cooldown": cd}

def evo(forms, lvl1=10, bond1=40, item1=None, lvl2=20, bond2=70, item2=None, exposure=None, branch=None):
    out = [{"stage": 1, "form_id": forms[1][0], "display_name": forms[1][1], "min_level": lvl1, "min_bond": bond1,
            "cost": [{"item_id": i, "count": c} for i, c in (item1 or [])], "exposure": None, "research": "scanned", "stat_bonus": 0.25}]
    if len(forms) > 2:
        out.append({"stage": 2, "form_id": forms[2][0], "display_name": forms[2][1], "min_level": lvl2, "min_bond": bond2,
                    "cost": [{"item_id": i, "count": c} for i, c in (item2 or [])], "exposure": exposure, "research": "bonded", "stat_bonus": 0.55})
    if branch:
        out.append(branch)
    return out

S = []
def sp(**kw):
    S.append(kw)

# --- Legacy companions (kept on their own controllers) ---------------------------
sp(species_id="glow_pet", display_name="Lumen", family="luminal", rarity="uncommon", habitat="landing_clearing", planet_id="forest_planet",
   layer_ids=["surface"], temperament="docile", legacy=True, tameable=False, capturable=False, egg_item_id="", capture_difficulty=0,
   preferred_food="fruit_forest", description="Mint-glowing pet from the ship. Follows or works the battery station.",
   stats=stats(6, 1, 1, 4.2, 2.0, 1.6), env=prof(), roles=["exploration", "energy_production"], mountable=False,
   evolution=evo([("glow_pet", "Lumen"), ("lumen_radiant", "Lumen Radiant"), ("astral_lumen", "Astral Lumen")], item1=[("luminous_tissue", 2)], item2=[("alien_memory_crystal", 1)]),
   breeding=None, loot="", skill={"id": "mint_light", "name": "Mint Light", "kind": "utility", "cooldown": 0.0, "range": 3.5, "power": 0})
sp(species_id="ember_beetle", display_name="Emberling", family="thermal", rarity="rare", habitat="brood_nest", planet_id="forest_planet",
   layer_ids=["surface"], temperament="cautious", legacy=True, tameable=False, capturable=False, egg_item_id="egg_ember", capture_difficulty=0,
   preferred_food="ore_cyan", description="Hatched from the Ember egg. Burns thorn patches away.",
   stats=stats(7, 2, 1, 4.0, 3.0, 1.4), env=prof(heat=2), roles=["combat", "exploration"], mountable=False,
   evolution=evo([("ember_beetle", "Emberling"), ("ember_warden", "Ember Warden"), ("solar_ember", "Solar Ember")], item1=[("thermal_crystal", 2)], item2=[("relic_core", 1)]),
   breeding=None, loot="", skill={"id": "thermal_burst", "name": "Thermal Burst", "kind": "damage", "cooldown": 6.0, "range": 4.0, "power": 3})

# --- Surface -----------------------------------------------------------------------
sp(species_id="wetland_moth", display_name="Wetland Moth", family="insect", rarity="common", habitat="wetland", planet_id="forest_planet",
   layer_ids=["surface"], temperament="docile", tameable=True, capturable=True, capture_difficulty=0.15, preferred_food="wetland_pollen",
   description="Pollen-dusted moth of the reed beds. Tames with wetland pollen.", stats=stats(4, 1, 0, 4.6, 2.0, 1.4), env=prof(),
   roles=["farming", "exploration"], mountable=False,
   evolution=evo([("wetland_moth", "Wetland Moth"), ("reed_lantern_moth", "Reed Lantern Moth"), ("aurora_moth", "Aurora Moth")], item1=[("wetland_pollen", 3)], item2=[("luminous_tissue", 2)]),
   breeding={"compatible": ["wetland_moth"], "maturity_level": 5, "food": [{"item_id": "wetland_pollen", "count": 2}], "egg_habitat": "standard"},
   loot="wetland_pollen", skill={"id": "pollen_cloud", "name": "Pollen Cloud", "kind": "support", "cooldown": 10.0, "range": 3.0, "power": 1})
sp(species_id="moss_shellback", display_name="Moss Shellback", family="shellback", rarity="common", habitat="frontier_moss", planet_id="forest_planet",
   layer_ids=["surface"], temperament="docile", tameable=True, capturable=True, capture_difficulty=0.25, preferred_food="lumina_sap",
   description="Mossy armored grazer. Shields its keeper.", stats=stats(9, 1, 3, 3.2, 1.8, 1.8), env=prof(),
   roles=["defense", "transportation"], mountable=True,
   evolution=evo([("moss_shellback", "Moss Shellback"), ("verdant_bastion", "Verdant Bastion"), ("titan_shellback", "Titan Shellback")], item1=[("shed_shell", 2)], item2=[("ancient_alloy", 1)]),
   breeding={"compatible": ["moss_shellback", "pale_shellback"], "maturity_level": 6, "food": [{"item_id": "lumina_sap", "count": 2}], "egg_habitat": "standard"},
   loot="shed_shell", skill={"id": "shell_guard", "name": "Shell Guard", "kind": "guard", "cooldown": 12.0, "range": 2.5, "power": 2})
sp(species_id="shard_strider", display_name="Shard Strider", family="crystalline", rarity="uncommon", habitat="frontier_shards", planet_id="forest_planet",
   layer_ids=["surface"], temperament="territorial", tameable=True, capturable=True, capture_difficulty=0.40, preferred_food="ore_cyan",
   description="Long-legged crystal stalker. Hard to approach; capture after weakening it.", stats=stats(8, 2, 2, 4.8, 2.2, 1.3), env=prof(cold=1),
   roles=["combat", "mining"], mountable=False,
   evolution=evo([("shard_strider", "Shard Strider"), ("prism_strider", "Prism Strider"), ("crown_strider", "Crown Strider")], item1=[("crystal_fragment", 3)], item2=[("deep_cavern_prism", 2)]),
   breeding={"compatible": ["shard_strider"], "maturity_level": 8, "food": [{"item_id": "ore_cyan", "count": 3}], "egg_habitat": "standard"},
   loot="crystal_fragment", skill={"id": "shard_kick", "name": "Shard Kick", "kind": "damage", "cooldown": 5.0, "range": 2.4, "power": 3})
sp(species_id="crystal_guardian", display_name="Crystal Guardian", family="guardian", rarity="legendary", habitat="crystal_spire", planet_id="forest_planet",
   layer_ids=["surface"], temperament="hostile", tameable=False, capturable=False, capture_difficulty=1.0, preferred_food="",
   description="Sector guardian. Cannot be captured: defeating it unlocks the way onward.", stats=stats(30, 4, 4, 3.0, 3.0, 2.0), env=prof(),
   roles=[], mountable=False, evolution=[], breeding=None, loot="crystal_plate", skill=None, guardian=True)

# --- Caves (Phase 4E/4K L-1 legacy) and aquatic -------------------------------------------
sp(species_id="cavern_moth", display_name="Cavern Moth", family="insect", rarity="common", habitat="luminous_cavern", planet_id="forest_planet",
   layer_ids=["underground_l1"], temperament="docile", tameable=True, capturable=True, capture_difficulty=0.15, preferred_food="lumina_sap",
   description="Violet moth of the shallow caves.", stats=stats(4, 1, 0, 4.4, 2.0, 1.4), env=prof(),
   roles=["exploration", "environmental_support"], mountable=False, evolution=[],
   breeding={"compatible": ["cavern_moth", "wetland_moth"], "maturity_level": 5, "food": [{"item_id": "lumina_sap", "count": 1}], "egg_habitat": "standard"},
   loot="luminous_tissue", skill={"id": "glow_dust", "name": "Glow Dust", "kind": "support", "cooldown": 10.0, "range": 3.0, "power": 1})
sp(species_id="cave_stalker", display_name="Lantern Stalker (Cave)", family="stalker", rarity="uncommon", habitat="luminous_cavern", planet_id="forest_planet",
   layer_ids=["underground_l1"], temperament="hostile", tameable=False, capturable=True, capture_difficulty=0.55, preferred_food="",
   description="Lantern-lured cave hunter. Only a weakened stalker can be captured.", stats=stats(8, 3, 1, 4.6, 2.4, 1.2), env=prof(),
   roles=["combat"], mountable=False, evolution=[], breeding=None, loot="cavern_prism",
   skill={"id": "luminous_ambush", "name": "Luminous Ambush", "kind": "damage", "cooldown": 7.0, "range": 3.0, "power": 4})
sp(species_id="glowfin", display_name="Glowfin", family="fish", rarity="common", habitat="deep_pool", planet_id="forest_planet",
   layer_ids=["surface"], temperament="docile", tameable=True, capturable=True, capture_difficulty=0.20, preferred_food="luminescent_pearl",
   description="Schooling light fish of the deep pool. Needs the aquatic module to capture.", stats=stats(3, 0, 0, 4.0, 1.5, 2.0), env=prof(o2=False, aquatic=True, pressure=2),
   roles=["aquatic_exploration"], mountable=False, evolution=[], aquatic_only=True,
   breeding={"compatible": ["glowfin", "cave_glowfin"], "maturity_level": 5, "food": [{"item_id": "luminescent_pearl", "count": 1}], "egg_habitat": "aquatic"},
   loot="luminous_tissue", skill={"id": "school_light", "name": "School Light", "kind": "utility", "cooldown": 8.0, "range": 4.0, "power": 0})
sp(species_id="shellback", display_name="Shellback", family="shellback", rarity="common", habitat="deep_pool", planet_id="forest_planet",
   layer_ids=["surface"], temperament="cautious", tameable=True, capturable=True, capture_difficulty=0.30, preferred_food="lumina_sap",
   description="Pool-bed shellback.", stats=stats(8, 1, 3, 2.8, 1.6, 1.8), env=prof(aquatic=True, pressure=2), roles=["defense", "aquatic_exploration"], mountable=False,
   evolution=[], breeding={"compatible": ["shellback", "moss_shellback"], "maturity_level": 6, "food": [{"item_id": "lumina_sap", "count": 2}], "egg_habitat": "aquatic"},
   loot="shed_shell", skill={"id": "shell_guard", "name": "Shell Guard", "kind": "guard", "cooldown": 12.0, "range": 2.5, "power": 2})
sp(species_id="lantern_stalker", display_name="Lantern Stalker", family="stalker", rarity="rare", habitat="deep_pool", planet_id="forest_planet",
   layer_ids=["surface"], temperament="hostile", tameable=False, capturable=True, capture_difficulty=0.60, preferred_food="",
   description="Lure-lit pool predator. Weaken it and use an Aquatic Capture Module.", stats=stats(10, 4, 1, 4.8, 2.6, 1.2), env=prof(o2=False, aquatic=True, pressure=2),
   roles=["combat", "aquatic_exploration"], mountable=False, aquatic_only=True,
   evolution=evo([("lantern_stalker", "Lantern Stalker"), ("abyss_lantern", "Abyss Lantern")], lvl1=14, bond1=50, item1=[("abyssal_resin", 2)]),
   breeding=None, loot="cavern_prism", skill={"id": "luminous_ambush", "name": "Luminous Ambush", "kind": "damage", "cooldown": 7.0, "range": 3.0, "power": 4})
sp(species_id="abyss_manta", display_name="Abyss Manta", family="ray", rarity="epic", habitat="deep_pool", planet_id="forest_planet",
   layer_ids=["surface"], temperament="cautious", tameable=False, capturable=False, capture_difficulty=1.0, preferred_food="",
   description="Vast gliding ray. Observe and scan only for now.", stats=stats(14, 2, 2, 3.6, 2.0, 2.0), env=prof(o2=False, aquatic=True, pressure=3),
   roles=["aquatic_exploration"], mountable=False, evolution=[], breeding=None, loot="bio_filament", skill=None, observe_only=True)

# --- Underground (Phase 4K ids, ids and food kept) -------------------------------------
U = [
 ("prism_crawler", "Prism Crawler", "insect", "uncommon", "luminous_cavern", "underground_l1", "territorial", 0.35, "ore_cyan", (6, 2, 2, 3.4, 4.0, 1.6), prof(), ["mining", "exploration"],
  [("prism_crawler", "Prism Crawler"), ("prism_sentinel", "Prism Sentinel"), ("crystalline_behemoth", "Crystalline Behemoth")], [("cavern_prism", 2)], [("deep_cavern_prism", 2)],
  {"id": "prism_beam", "name": "Prism Beam", "kind": "damage", "cooldown": 6.0, "range": 5.0, "power": 3}, "standard"),
 ("root_weaver", "Root Weaver", "arachnid", "uncommon", "root_network", "underground_l2", "territorial", 0.40, "root_fiber", (7, 2, 1, 3.8, 2.2, 1.4), prof(toxic=1), ["logging", "farming"],
  [("root_weaver", "Root Weaver"), ("mycelium_weaver", "Mycelium Weaver"), ("ancient_root_weaver", "Ancient Root Weaver")], [("root_fiber", 3)], [("mycelium_cluster", 3)],
  {"id": "root_snare", "name": "Root Snare", "kind": "control", "cooldown": 9.0, "range": 3.5, "power": 2}, "standard"),
 ("spore_mite", "Spore Mite", "insect", "common", "root_network", "underground_l2", "docile", 0.15, "mycelium_cluster", (4, 1, 0, 4.4, 1.8, 1.4), prof(toxic=2), ["farming", "environmental_support"],
  [("spore_mite", "Spore Mite"), ("bloom_mite", "Bloom Mite")], [("mycelium_cluster", 2)], None,
  {"id": "spore_puff", "name": "Spore Puff", "kind": "support", "cooldown": 10.0, "range": 3.0, "power": 1}, "standard"),
 ("hollow_grazer", "Hollow Grazer", "grazer", "common", "root_network", "underground_l2", "docile", 0.20, "lumina_sap", (10, 1, 2, 3.0, 1.8, 2.0), prof(toxic=1), ["transportation", "farming"],
  [("hollow_grazer", "Hollow Grazer"), ("rootstride_grazer", "Rootstride Grazer"), ("titan_grazer", "Titan Grazer")], [("lumina_sap", 3)], [("root_fiber", 4)],
  {"id": "pack_haul", "name": "Pack Haul", "kind": "utility", "cooldown": 0.0, "range": 0.0, "power": 0}, "standard"),
 ("cave_glowfin", "Cave Glowfin", "fish", "common", "subterranean_wetland", "underground_l3", "docile", 0.20, "luminescent_pearl", (4, 1, 0, 4.0, 1.6, 1.8), prof(o2=False, aquatic=True, pressure=2), ["aquatic_exploration", "environmental_support"],
  [("cave_glowfin", "Cave Glowfin"), ("abyss_glowfin", "Abyss Glowfin"), ("celestial_fin", "Celestial Fin")], [("luminescent_pearl", 2)], [("alien_memory_crystal", 1)],
  {"id": "school_light", "name": "School Light", "kind": "utility", "cooldown": 8.0, "range": 4.0, "power": 0}, "aquatic"),
 ("pale_shellback", "Pale Shellback", "shellback", "uncommon", "subterranean_wetland", "underground_l3", "cautious", 0.30, "lumina_sap", (11, 1, 4, 2.8, 1.8, 1.8), prof(aquatic=True, pressure=1), ["defense", "aquatic_exploration"],
  [("pale_shellback", "Pale Shellback"), ("pearl_bastion", "Pearl Bastion")], [("shed_shell", 3)], None,
  {"id": "shell_guard", "name": "Shell Guard", "kind": "guard", "cooldown": 12.0, "range": 2.5, "power": 2}, "aquatic"),
 ("blind_stalker", "Blind Stalker", "stalker", "rare", "subterranean_wetland", "underground_l3", "hostile", 0.55, "abyssal_resin", (10, 4, 1, 4.6, 2.4, 1.2), prof(), ["combat", "exploration"],
  [("blind_stalker", "Blind Stalker"), ("echo_stalker", "Echo Stalker")], [("abyssal_resin", 2)], None,
  {"id": "luminous_ambush", "name": "Luminous Ambush", "kind": "damage", "cooldown": 7.0, "range": 3.0, "power": 4}, "standard"),
 ("subterranean_jelly", "Subterranean Jelly", "jelly", "uncommon", "subterranean_wetland", "underground_l3", "docile", 0.25, "luminescent_pearl", (6, 1, 1, 3.0, 3.0, 2.0), prof(o2=False, aquatic=True, pressure=2), ["environmental_support", "aquatic_exploration"],
  [("subterranean_jelly", "Subterranean Jelly"), ("tide_jelly", "Tide Jelly")], [("luminescent_pearl", 2)], None,
  {"id": "regeneration_pulse", "name": "Regeneration Pulse", "kind": "heal", "cooldown": 14.0, "range": 3.5, "power": 2}, "aquatic"),
 ("magma_shellback", "Magma Shellback", "shellback", "rare", "abyssal_depths", "underground_l4", "territorial", 0.45, "thermal_crystal", (13, 2, 4, 2.6, 1.8, 1.8), prof(heat=3), ["defense", "energy_production"],
  [("magma_shellback", "Magma Shellback"), ("forge_bastion", "Forge Bastion")], [("thermal_crystal", 3)], None,
  {"id": "shell_guard", "name": "Shell Guard", "kind": "guard", "cooldown": 12.0, "range": 2.5, "power": 2}, "thermal"),
 ("obsidian_crawler", "Obsidian Crawler", "insect", "rare", "abyssal_depths", "underground_l4", "hostile", 0.50, "dense_mineral_core", (9, 3, 3, 3.6, 2.0, 1.4), prof(heat=2), ["mining", "combat"],
  [("obsidian_crawler", "Obsidian Crawler"), ("basalt_crawler", "Basalt Crawler")], [("obsidian_alloy", 2)], None,
  {"id": "obsidian_bite", "name": "Obsidian Bite", "kind": "damage", "cooldown": 5.0, "range": 2.0, "power": 3}, "thermal"),
 ("crystal_burrower", "Crystal Burrower", "burrower", "rare", "abyssal_depths", "underground_l4", "territorial", 0.45, "deep_cavern_prism", (9, 3, 2, 4.0, 2.2, 1.4), prof(heat=2), ["mining", "exploration"],
  [("crystal_burrower", "Crystal Burrower"), ("deepcore_burrower", "Deepcore Burrower"), ("obsidian_devourer", "Obsidian Devourer")], [("deep_cavern_prism", 2)], [("void_alloy", 1)],
  {"id": "crystal_strike", "name": "Crystal Strike", "kind": "damage", "cooldown": 6.0, "range": 2.4, "power": 4}, "thermal"),
]
FOOD_ALT = {"root_fiber": "root_fiber"}
for (sid, name, fam, rar, hab, layer, temper, diff, food, st, env, roles, forms, c1, c2, skill, egg_hab) in U:
    exposure = {"region": layer, "seconds": 90} if len(forms) > 2 else None
    sp(species_id=sid, display_name=name, family=fam, rarity=rar, habitat=hab, planet_id="forest_planet", layer_ids=[layer], temperament=temper,
       tameable=temper in ("docile", "cautious"), capturable=True, capture_difficulty=diff, preferred_food=food,
       description="%s of %s (Phase 4K)." % (name, hab.replace("_", " ")), stats=stats(*st), env=env, roles=roles,
       mountable=sid in ("hollow_grazer",),
       evolution=evo(forms, item1=c1, item2=c2, exposure=exposure),
       breeding={"compatible": [sid], "maturity_level": 6, "food": [{"item_id": food, "count": 2}], "egg_habitat": egg_hab},
       loot="", skill=skill)
sp(species_id="defense_drone", display_name="Defense Drone", family="construct", rarity="rare", habitat="forgotten_civilization", planet_id="forest_planet",
   layer_ids=["underground_l5"], temperament="hostile", tameable=False, capturable=False, capture_difficulty=1.0, preferred_food="",
   description="Aethron's summoned escort. A machine, not a creature: cannot be captured.", stats=stats(4, 2, 1, 4.0, 4.0, 1.5), env=prof(o2=False),
   roles=[], mountable=False, evolution=[], breeding=None, loot="ancient_circuit", skill=None, boss_summon=True)

TAME = {"wetland_moth": 30, "moss_shellback": 40, "hollow_grazer": 40, "spore_mite": 30, "cave_glowfin": 30, "pale_shellback": 45, "subterranean_jelly": 35,
        "cavern_moth": 30, "glowfin": 30, "shellback": 40}
species = {}
for s in S:
    sid = s["species_id"]
    rec = {
        "species_id": sid, "display_name": s["display_name"], "description": s["description"], "family": s["family"], "rarity": s["rarity"],
        "habitat": s["habitat"], "planet_id": s["planet_id"], "layer_ids": s["layer_ids"], "temperament": s["temperament"],
        "tameable": bool(s.get("tameable")), "capturable": bool(s.get("capturable")), "capture_difficulty": s["capture_difficulty"],
        "observe_only": bool(s.get("observe_only", False)), "guardian": bool(s.get("guardian", False)), "boss_summon": bool(s.get("boss_summon", False)),
        "legacy_controller": bool(s.get("legacy", False)), "aquatic_only": bool(s.get("aquatic_only", False)),
        "preferred_food": s["preferred_food"], "tame_trust_needed": TAME.get(sid, 0) if s.get("tameable") else 0,
        "egg_item_id": s.get("egg_item_id", "") or "",
        "incubation_requirements": {"habitat": (s["breeding"] or {}).get("egg_habitat", "standard"), "hatch_s": 90},
        **s["stats"], "environment_tolerance": s["env"], "companion_roles": s["roles"], "mountable": s["mountable"],
        "evolution_options": s["evolution"], "breeding_rules": s["breeding"], "loot_table": ({"item_id": s["loot"], "count": 1} if s["loot"] else None),
        "skill": s["skill"],
        "sprite_manifest": {"source": "existing_wildlife_sprite", "species_id": sid},
        "animation_manifest": {"states": ["idle", "move", "attack", "downed"], "driver": "procedural_bob"},
    }
    species[sid] = rec

data = {
  "version": 1,
  "_note": "Phase 4L creature registry. species_id values are the ids the game spawns (WildlifeBody.species_id) and content_1b creatures (glow_pet = Lumen, ember_beetle = Emberling). Tuning lives in 'tuning'.",
  "species": species,
  "capture_devices": {
    "capture_capsule_basic": {"tier": 1, "base_chance": 0.45, "aquatic": False, "max_difficulty": 0.35},
    "capture_capsule_reinforced": {"tier": 2, "base_chance": 0.60, "aquatic": False, "max_difficulty": 0.55},
    "bio_capture_device": {"tier": 3, "base_chance": 0.78, "aquatic": False, "max_difficulty": 0.70},
    "aquatic_capture_module": {"tier": 2, "base_chance": 0.62, "aquatic": True, "max_difficulty": 0.65}
  },
  "environment_gear": {
    "companion_rebreather": {"toxic": 2, "breathes": ["spore_haze"]},
    "companion_thermal_suit": {"heat": 2},
    "companion_toxic_filter": {"toxic": 3},
    "pressure_pet_armor": {"pressure": 2},
    "companion_cooling_module": {"heat": 1},
    "adaptive_harness": {"heat": 1, "cold": 1, "pressure": 1, "toxic": 1},
    "companion_aquatic_harness": {"aquatic": True, "pressure": 1},
    "spore_rebreather": {"toxic": 2, "breathes": ["spore_haze"]}
  },
  "regions": {
    "surface": {"heat": 0, "cold": 0, "pressure": 0, "toxic": 0, "aquatic": False, "label": "Forest surface"},
    "spore_moon": {"heat": 0, "cold": 1, "pressure": 0, "toxic": 2, "aquatic": False, "label": "Spore moon haze"},
    "underground_l1": {"heat": 0, "cold": 0, "pressure": 0, "toxic": 0, "aquatic": False, "label": "L-1 Luminous Caverns"},
    "underground_l2": {"heat": 0, "cold": 0, "pressure": 0, "toxic": 1, "aquatic": False, "label": "L-2 Root Network (spore gas)"},
    "underground_l3": {"heat": 0, "cold": 1, "pressure": 0, "toxic": 0, "aquatic": False, "label": "L-3 Subterranean Wetlands"},
    "underground_l4": {"heat": 2, "cold": 0, "pressure": 0, "toxic": 0, "aquatic": False, "label": "L-4 Abyssal Depths (heat)"},
    "underground_l5": {"heat": 1, "cold": 0, "pressure": 0, "toxic": 1, "aquatic": False, "label": "L-5 Forgotten Civilization"},
    "underwater": {"heat": 0, "cold": 1, "pressure": 2, "toxic": 0, "aquatic": True, "label": "Underwater"},
    "thermal_region": {"heat": 3, "cold": 0, "pressure": 0, "toxic": 0, "aquatic": False, "label": "Thermal region"},
    "toxic_region": {"heat": 0, "cold": 0, "pressure": 0, "toxic": 3, "aquatic": False, "label": "Toxic gas region"}
  },
  "nests": [
    {"nest_id": "nest_forest_a", "kind": "forest", "species_id": "moss_shellback", "layer_id": "surface", "position": [9.0, 0.0, 11.5], "eggs_max": 1, "regen_s": 300, "guardian_species": "moss_shellback"},
    {"nest_id": "nest_wetland_a", "kind": "wetland", "species_id": "wetland_moth", "layer_id": "surface", "position": [-6.5, 0.0, 10.4], "eggs_max": 2, "regen_s": 240, "guardian_species": ""},
    {"nest_id": "nest_crystal_a", "kind": "crystal", "species_id": "shard_strider", "layer_id": "surface", "position": [6.2, 0.0, 6.4], "eggs_max": 1, "regen_s": 420, "guardian_species": "shard_strider"},
    {"nest_id": "nest_cavern_a", "kind": "cavern", "species_id": "prism_crawler", "layer_id": "underground_l1", "position": None, "eggs_max": 1, "regen_s": 360, "guardian_species": "prism_crawler"},
    {"nest_id": "nest_root_a", "kind": "root", "species_id": "hollow_grazer", "layer_id": "underground_l2", "position": None, "eggs_max": 2, "regen_s": 300, "guardian_species": ""},
    {"nest_id": "nest_aquatic_a", "kind": "aquatic", "species_id": "cave_glowfin", "layer_id": "underground_l3", "position": None, "eggs_max": 2, "regen_s": 300, "guardian_species": ""},
    {"nest_id": "nest_thermal_a", "kind": "thermal", "species_id": "magma_shellback", "layer_id": "underground_l4", "position": None, "eggs_max": 1, "regen_s": 480, "guardian_species": "magma_shellback"}
  ],
  "traits": {
    "strong": {"attack": 0.12}, "swift": {"speed": 0.12}, "enduring": {"health": 0.12, "stamina": 0.10},
    "efficient_worker": {"work": 0.20}, "calm": {"bond_gain": 0.25}, "aggressive": {"attack": 0.08, "defense": -0.04},
    "heat_adapted": {"heat": 1}, "aquatic_adapted": {"aquatic": True}, "low_oxygen_tolerance": {"toxic": 1}
  },
  "work_roles": {
    "mining": {"item_id": "ore_cyan", "cycle_s": 150, "families": ["insect", "burrower", "crystalline"]},
    "logging": {"item_id": "alien_wood", "cycle_s": 150, "families": []},
    "farming": {"item_id": "fruit_forest", "cycle_s": 120, "families": []},
    "energy_production": {"item_id": "battery", "cycle_s": 180, "families": []},
    "defense": {"item_id": "", "cycle_s": 0, "families": []},
    "transportation": {"item_id": "", "cycle_s": 0, "families": []},
    "exploration": {"item_id": "", "cycle_s": 0, "families": []},
    "environmental_support": {"item_id": "", "cycle_s": 0, "families": []},
    "combat": {"item_id": "", "cycle_s": 0, "families": []},
    "aquatic_exploration": {"item_id": "", "cycle_s": 0, "families": []}
  },
  "tuning": {
    "roster_base_capacity": 6, "roster_per_module": 2, "roster_max_modules": 3,
    "max_level": 30, "xp_base": 40, "xp_exponent": 1.35,
    "growth_per_level": {"health": 0.08, "attack": 0.06, "defense": 0.05, "speed": 0.01, "work": 0.03, "stamina": 0.04},
    "xp": {"assist_hit": 4, "assist_kill": 25, "work_cycle": 20, "new_region": 30, "training": 10, "feed": 2},
    "bond": {"feed_preferred": 8, "feed_other": 3, "explore_minute": 1, "combat_kill": 3, "rest_minute": 1, "training": 4, "skill_use": 1},
    "hunger_per_min_active": 6.0, "hunger_per_min_worker": 4.0, "hunger_per_min_resting": 1.5,
    "stamina_regen_per_s": 4.0, "stamina_max": 100, "skill_stamina_cost": 20,
    "downed_recover_s": 45, "downed_revive_hp_fraction": 0.4,
    "incubator_base_slots": 2, "incubator_energy_per_cell_s": 180,
    "breeding_s": 120, "trait_mutation_chance": 0.15, "max_traits": 3, "max_trait_bonus": 0.35,
    "capture_wary_s": 20, "capture_wary_penalty": 0.15, "capture_hp_weight": 0.45, "capture_bond_weight": 0.20,
    "scan_lock_s": 1.4, "scan_range_m": 12.0, "feed_range_m": 3.0, "capture_range_m": 9.0, "trust_per_feed": 10, "tame_trust_default": 30
  }
}
open(f"{root}/data/definitions/creatures_4l.json", "w").write(json.dumps(data, indent=1) + "\n")
full = [k for k, v in species.items() if v["capturable"] and not v["legacy_controller"] and v["evolution_options"] and v["breeding_rules"]]
print(len(species), "species;", len(full), "with capture+evolution+breeding:", full)
