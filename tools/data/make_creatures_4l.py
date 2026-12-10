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

# --- Phase 4L-II: branching evolution trees ------------------------------------------
# Each species with a tree evolves from stage 0 into ONE of three branches
# (combat / worker / exploration), then to that branch's second tier. A branch
# tier sets multipliers on the base stats, a branch skill, perks, the work
# roles it adds, an optional mount ability and its requirements (level, bond,
# items, a built habitat module). Species without a tree keep the Phase 4L
# linear evolution_options; old saves with a linear stage stay valid.
def tier(form_id, name, role, lvl, bond, cost, mult, skill, perks, work=(), mount=None, habitat=""):
    return {"form_id": form_id, "display_name": name, "role": role, "min_level": lvl, "min_bond": bond,
            "cost": [{"item_id": i, "count": c} for i, c in cost], "requires_module": habitat,
            "stat_mult": mult, "skill": skill, "perks": list(perks), "work_roles": list(work), "mount": mount}

def M(hp=1.0, atk=1.0, df=1.0, spd=1.0, work=1.0, sta=1.0):
    return {"health": hp, "attack": atk, "defense": df, "speed": spd, "work": work, "stamina": sta}

def sk(i, n, kind, cd, rng, pw):
    return {"id": i, "name": n, "kind": kind, "cooldown": cd, "range": rng, "power": pw}

def mount(kind, speed, stamina_per_s=2.0, aquatic=False, dive=False):
    return {"type": kind, "speed": speed, "stamina_per_s": stamina_per_s, "aquatic": aquatic, "dive": dive}

SHELL_GUARD = sk("shell_shield", "Shell Shield", "guard", 12.0, 2.5, 3)
TREES = {
 "moss_shellback": {
  "combat": [tier("armored_shellback", "Armored Shellback", "combat", 8, 35, [("shed_shell", 3)], M(1.45, 1.15, 1.6, 0.9, 0.8), SHELL_GUARD, ["guard_player", "taunt"]),
             tier("bastion_shellback", "Bastion Shellback", "combat", 16, 60, [("chitin_plate", 2), ("ancient_alloy", 1)], M(2.0, 1.3, 2.2, 0.85, 0.8),
                  sk("bastion_slam", "Bastion Slam", "damage", 9.0, 3.0, 5), ["guard_player", "taunt", "knockback"], habitat="creature_habitat")],
  "worker": [tier("terra_shellback", "Terra Shellback", "worker", 8, 35, [("basalt_core", 3)], M(1.25, 0.9, 1.3, 0.95, 1.35), sk("mining_sense", "Mining Sense", "utility", 14.0, 8.0, 0),
                  ["dig", "carry_plus"], work=["miner", "transporter"], mount=mount("ground", 6.4, 1.5)),
             tier("titan_excavator", "Titan Excavator", "worker", 16, 60, [("refined_alloy", 2), ("dense_mineral_core", 1)], M(1.6, 1.0, 1.5, 0.9, 1.8),
                  sk("seismic_dig", "Seismic Dig", "utility", 18.0, 4.0, 0), ["dig", "carry_plus", "heavy_load"], work=["miner", "transporter", "processor_assistant"],
                  mount=mount("ground", 6.0, 1.2), habitat="creature_habitat")],
  "exploration": [tier("aquatic_shellback", "Aquatic Shellback", "exploration", 8, 35, [("luminescent_pearl", 2)], M(1.2, 1.0, 1.2, 1.15, 1.0), sk("water_scout", "Water Scout", "utility", 12.0, 10.0, 0),
                  ["swim_fast", "aquatic"], work=["water_carrier"], mount=mount("aquatic", 5.0, 1.8, aquatic=True)),
                  tier("tideback", "Tideback", "exploration", 16, 60, [("deepwater_fiber", 2), ("pressure_shell", 1)], M(1.45, 1.05, 1.35, 1.3, 1.0),
                  sk("tide_surge", "Tide Surge", "support", 14.0, 4.0, 2), ["swim_fast", "aquatic", "dive_carry"], work=["water_carrier", "research_assistant"],
                  mount=mount("aquatic", 6.4, 1.4, aquatic=True, dive=True), habitat="creature_habitat")],
 },
 "prism_crawler": {
  "combat": [tier("crystal_defender", "Crystal Defender", "combat", 8, 30, [("cavern_prism", 3)], M(1.35, 1.25, 1.4), sk("crystal_pulse", "Crystal Pulse", "damage", 8.0, 4.5, 4), ["guard_player"]),
             tier("crystal_citadel", "Crystal Citadel", "combat", 16, 55, [("deep_cavern_prism", 2), ("crystal_plate", 1)], M(1.8, 1.45, 1.9), sk("prism_barrage", "Prism Barrage", "damage", 10.0, 5.5, 6), ["guard_player", "reflect"], habitat="creature_habitat")],
  "worker": [tier("gem_prospector", "Gem Prospector", "worker", 8, 30, [("crystal_fragment", 3)], M(1.1, 0.9, 1.1, 1.0, 1.4), sk("mining_sense", "Mining Sense", "utility", 14.0, 8.0, 0), ["dig", "gem_finder"], work=["miner", "research_assistant"]),
             tier("geode_harvester", "Geode Harvester", "worker", 16, 55, [("deep_cavern_prism", 2), ("refined_alloy", 1)], M(1.3, 1.0, 1.3, 1.0, 1.85), sk("geode_crack", "Geode Crack", "utility", 16.0, 3.0, 0), ["dig", "gem_finder", "rich_vein"], work=["miner", "processor_assistant"], habitat="creature_habitat")],
  "exploration": [tier("prism_scout", "Prism Scout", "exploration", 8, 30, [("cave_crystal_dust", 3)], M(1.0, 1.0, 1.0, 1.3), sk("prism_flare", "Prism Flare", "utility", 10.0, 9.0, 0), ["cave_light", "scout"], work=["research_assistant"]),
                  tier("prism_pathfinder", "Prism Pathfinder", "exploration", 16, 55, [("alien_memory_crystal", 1), ("cavern_prism", 2)], M(1.15, 1.1, 1.1, 1.5), sk("bioluminescent_guide", "Bioluminescent Guide", "utility", 12.0, 12.0, 0), ["cave_light", "scout", "path_sense"], work=["research_assistant"], habitat="creature_habitat")],
 },
 "root_weaver": {
  "combat": [tier("thorn_weaver", "Thorn Weaver", "combat", 8, 30, [("root_fiber", 4)], M(1.2, 1.35, 1.1), sk("root_binding", "Root Binding", "control", 9.0, 4.0, 3), ["snare"]),
             tier("briar_sovereign", "Briar Sovereign", "combat", 16, 55, [("mycelium_cluster", 3), ("venom_sac", 1)], M(1.55, 1.6, 1.3), sk("bramble_cage", "Bramble Cage", "control", 11.0, 5.0, 5), ["snare", "poison"], habitat="creature_habitat")],
  "worker": [tier("fiber_weaver", "Fiber Weaver", "worker", 8, 30, [("bio_filament", 3)], M(1.1, 0.9, 1.0, 1.0, 1.4), sk("silk_bundle", "Silk Bundle", "utility", 14.0, 3.0, 0), ["weave"], work=["harvester", "lumber_worker", "farmer"]),
             tier("loom_matriarch", "Loom Matriarch", "worker", 16, 55, [("fiber_weave", 2), ("treated_timber", 2)], M(1.3, 1.0, 1.2, 1.0, 1.8), sk("canopy_harvest", "Canopy Harvest", "utility", 16.0, 4.0, 0), ["weave", "bumper_crop"], work=["harvester", "lumber_worker", "farmer", "processor_assistant"], habitat="creature_habitat")],
  "exploration": [tier("canopy_weaver", "Canopy Weaver", "exploration", 8, 30, [("alien_wood", 4)], M(1.0, 1.0, 1.0, 1.3), sk("web_line", "Web Line", "utility", 10.0, 8.0, 0), ["climb", "scout"], work=["research_assistant"]),
                  tier("canopy_strider", "Canopy Strider", "exploration", 16, 55, [("treated_timber", 2), ("luminous_tissue", 2)], M(1.2, 1.1, 1.1, 1.5), sk("treetop_survey", "Treetop Survey", "utility", 14.0, 14.0, 0), ["climb", "scout", "path_sense"], work=["research_assistant"], habitat="creature_habitat")],
 },
 "lantern_stalker": {
  "combat": [tier("luminous_hunter", "Luminous Hunter", "combat", 10, 35, [("abyssal_resin", 2)], M(1.25, 1.45, 1.1, 1.1), sk("luminous_pounce", "Luminous Pounce", "damage", 6.0, 3.5, 6), ["ambush"]),
             tier("radiant_predator", "Radiant Predator", "combat", 18, 60, [("leviathan_scale", 1), ("abyssal_resin", 2)], M(1.6, 1.8, 1.3, 1.15), sk("radiant_lunge", "Radiant Lunge", "damage", 7.0, 4.0, 8), ["ambush", "blind"], habitat="creature_habitat")],
  "worker": [tier("energy_weaver", "Energy Weaver", "worker", 10, 35, [("luminous_tissue", 3)], M(1.1, 1.0, 1.0, 1.0, 1.3), sk("energy_thread", "Energy Thread", "support", 14.0, 4.0, 0), ["power_boost"], work=["processor_assistant", "research_assistant"]),
             tier("current_weaver", "Current Weaver", "worker", 18, 60, [("deepwater_crystal", 1), ("bio_fuel_cell", 2)], M(1.25, 1.0, 1.1, 1.0, 1.7), sk("current_loop", "Current Loop", "support", 16.0, 5.0, 0), ["power_boost", "overclock"], work=["processor_assistant", "research_assistant"], habitat="creature_habitat")],
  "exploration": [tier("depth_guide", "Depth Guide", "exploration", 10, 35, [("luminescent_pearl", 3)], M(1.1, 1.0, 1.0, 1.25), sk("bioluminescent_guide", "Bioluminescent Guide", "utility", 12.0, 12.0, 0), ["cave_light", "aquatic"], work=["research_assistant"]),
                  tier("abyss_guide", "Abyss Guide", "exploration", 18, 60, [("deepwater_fiber", 2), ("alien_memory_crystal", 1)], M(1.3, 1.1, 1.15, 1.45), sk("deep_beacon", "Deep Beacon", "utility", 14.0, 16.0, 0), ["cave_light", "aquatic", "path_sense"], work=["research_assistant"], mount=mount("aquatic", 5.8, 1.6, aquatic=True, dive=True), habitat="creature_habitat")],
 },
 "hollow_grazer": {
  "combat": [tier("bulwark_grazer", "Bulwark Grazer", "combat", 8, 35, [("root_fiber", 3)], M(1.5, 1.2, 1.4, 0.95), sk("horn_charge", "Horn Charge", "damage", 9.0, 3.0, 4), ["guard_player", "knockback"]),
             tier("ironhide_grazer", "Ironhide Grazer", "combat", 16, 60, [("obsidian_alloy", 1), ("chitin_plate", 2)], M(2.0, 1.35, 1.9, 0.95), sk("stampede", "Stampede", "damage", 12.0, 4.0, 6), ["guard_player", "knockback"], habitat="creature_habitat")],
  "worker": [tier("pack_grazer", "Pack Grazer", "worker", 8, 35, [("lumina_sap", 4)], M(1.3, 0.9, 1.2, 1.0, 1.35), sk("pack_haul", "Pack Haul", "utility", 0.0, 0.0, 0), ["carry_plus"], work=["transporter", "harvester", "farmer"], mount=mount("ground", 6.6, 1.3)),
             tier("caravan_titan", "Caravan Titan", "worker", 16, 60, [("treated_timber", 3), ("refined_alloy", 1)], M(1.7, 1.0, 1.4, 1.0, 1.75), sk("caravan_march", "Caravan March", "utility", 0.0, 0.0, 0), ["carry_plus", "heavy_load"], work=["transporter", "harvester", "farmer", "water_carrier"], mount=mount("ground", 6.2, 1.0), habitat="creature_habitat")],
  "exploration": [tier("trail_grazer", "Trail Grazer", "exploration", 8, 35, [("mycelium_cluster", 3)], M(1.2, 1.0, 1.1, 1.25), sk("trail_sense", "Trail Sense", "utility", 12.0, 10.0, 0), ["scout", "sure_footed"], work=["research_assistant"], mount=mount("cave", 6.8, 1.6)),
                  tier("cavern_strider", "Cavern Strider", "exploration", 16, 60, [("cave_crystal_dust", 3), ("luminous_tissue", 2)], M(1.4, 1.05, 1.2, 1.45), sk("bioluminescent_guide", "Bioluminescent Guide", "utility", 12.0, 12.0, 0), ["scout", "sure_footed", "cave_light"], work=["research_assistant"], mount=mount("cave", 7.4, 1.3), habitat="creature_habitat")],
 },
 "shard_strider": {
  "combat": [tier("blade_strider", "Blade Strider", "combat", 10, 35, [("crystal_fragment", 4)], M(1.2, 1.45, 1.15, 1.05), sk("shard_kick", "Shard Kick", "damage", 5.0, 2.6, 5), ["pierce"]),
             tier("crown_blade", "Crown Blade", "combat", 18, 60, [("crystal_plate", 2), ("titan_shard", 1)], M(1.5, 1.8, 1.35, 1.1), sk("crown_rend", "Crown Rend", "damage", 6.0, 3.0, 7), ["pierce", "bleed"], habitat="creature_habitat")],
  "worker": [tier("quarry_strider", "Quarry Strider", "worker", 10, 35, [("basalt_core", 3)], M(1.15, 1.0, 1.15, 1.0, 1.35), sk("mining_sense", "Mining Sense", "utility", 14.0, 8.0, 0), ["dig"], work=["miner", "transporter"]),
             tier("lode_strider", "Lode Strider", "worker", 18, 60, [("refined_alloy", 2), ("deep_cavern_prism", 1)], M(1.35, 1.05, 1.3, 1.0, 1.75), sk("lode_sense", "Lode Sense", "utility", 16.0, 10.0, 0), ["dig", "rich_vein"], work=["miner", "transporter", "processor_assistant"], habitat="creature_habitat")],
  "exploration": [tier("swift_strider", "Swift Strider", "exploration", 10, 35, [("bio_filament", 3)], M(1.05, 1.0, 1.0, 1.35), sk("dash_leap", "Dash Leap", "utility", 8.0, 6.0, 0), ["scout", "sprinter"], work=["research_assistant"], mount=mount("ground", 7.6, 2.0)),
                  tier("wind_strider", "Wind Strider", "exploration", 18, 60, [("crystal_plate", 1), ("luminous_tissue", 2)], M(1.25, 1.1, 1.1, 1.6), sk("gale_run", "Gale Run", "utility", 10.0, 8.0, 0), ["scout", "sprinter", "path_sense"], work=["research_assistant"], mount=mount("ground", 8.4, 1.6), habitat="creature_habitat")],
 },
}

TAME = {"wetland_moth": 30, "moss_shellback": 40, "hollow_grazer": 40, "spore_mite": 30, "cave_glowfin": 30, "pale_shellback": 45, "subterranean_jelly": 35,
        "cavern_moth": 30, "glowfin": 30, "shellback": 40}
# Base (stage 0) work roles by family; branches add more (Phase 4L-II).
WORK_BY_FAMILY = {"insect": ["harvester", "research_assistant"], "shellback": ["transporter", "guard"], "crystalline": ["miner", "guard"],
                  "stalker": ["guard"], "fish": ["water_carrier"], "arachnid": ["harvester", "lumber_worker"], "grazer": ["transporter", "farmer"],
                  "jelly": ["water_carrier", "research_assistant"], "burrower": ["miner"]}
# Habitat kind a species needs to rest and breed comfortably.
HABITAT_KIND = {"surface": "forest", "underground_l1": "cavern", "underground_l2": "cavern", "underground_l3": "aquatic", "underground_l4": "thermal", "underground_l5": "cavern"}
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
        "evolution_tree": TREES.get(sid),
        "work_roles": WORK_BY_FAMILY.get(s["family"], []) if not s.get("legacy") and s.get("capturable") else [],
        "habitat_kind": HABITAT_KIND.get(s["layer_ids"][0], "forest") if not s.get("aquatic_only") else "aquatic",
        "sprite_manifest": {"source": "existing_wildlife_sprite", "species_id": sid},
        "animation_manifest": {"states": ["idle", "move", "attack", "downed"], "driver": "procedural_bob"},
    }
    species[sid] = rec

data = {
  "version": 2,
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
    "spore_rebreather": {"toxic": 2, "breathes": ["spore_haze"]},
    "spore_filter_collar": {"toxic": 2, "breathes": ["spore_haze"]},
    "oxygen_support_module": {"aquatic": True, "pressure": 2},
    "cave_navigation_light": {"light": 3.0}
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
    {"nest_id": "nest_thermal_a", "kind": "thermal", "species_id": "magma_shellback", "layer_id": "underground_l4", "position": None, "eggs_max": 1, "regen_s": 480, "guardian_species": "magma_shellback"},
    # Phase 4M: one nest in the underwater regions (Shallow Glow Reef floor, reached by diving).
    {"nest_id": "nest_reef_a", "kind": "reef", "species_id": "glowfin", "layer_id": "surface", "position": [51.0, 0.0, -46.4], "eggs_max": 1, "regen_s": 360, "guardian_species": ""}
  ],
  "traits": {
    "strong": {"attack": 0.12}, "swift": {"speed": 0.12}, "enduring": {"health": 0.12, "stamina": 0.10},
    "efficient_worker": {"work": 0.20}, "calm": {"bond_gain": 0.25}, "aggressive": {"attack": 0.08, "defense": -0.04},
    "heat_adapted": {"heat": 1}, "aquatic_adapted": {"aquatic": True}, "low_oxygen_tolerance": {"toxic": 1},
    "brave": {"attack": 0.10, "label": "Brave"}, "gentle": {"bond_gain": 0.30, "label": "Gentle"},
    "industrious": {"work": 0.15, "label": "Industrious"}, "nimble": {"speed": 0.10, "label": "Nimble"},
    "hardy": {"heat": 1, "cold": 1, "health": 0.05, "label": "Hardy"}, "curious": {"xp_gain": 0.15, "label": "Curious"},
    "adaptable": {"hunger_rate": -0.20, "label": "Adaptable"}, "efficient": {"work_stamina": -0.25, "label": "Efficient"},
    "luminous": {"light": 2.5, "label": "Luminous"}, "territorial": {"guard_defense": 0.20, "defense": 0.05, "label": "Territorial"}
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
  "base_jobs": {
    "_note": "Phase 4L-II base jobs (CompanionAdvanced). target = outpost module the creature works at; yields round-robin into the nearest Field Storage on the same layer within work_radius_m.",
    "miner": {"label": "Miner", "target": "field_storage", "cycle_s": 40, "stamina": 12, "yields": ["ore_cyan", "ore_cyan", "basalt_core"]},
    "harvester": {"label": "Harvester", "target": "field_storage", "cycle_s": 40, "stamina": 10, "yields": ["lumina_sap", "bio_filament"]},
    "lumber_worker": {"label": "Lumber Worker", "target": "field_storage", "cycle_s": 45, "stamina": 12, "yields": ["alien_wood"]},
    "transporter": {"label": "Transporter", "target": "processor", "cycle_s": 20, "stamina": 8, "yields": []},
    "processor_assistant": {"label": "Processor Assistant", "target": "processor", "cycle_s": 0, "stamina": 4, "speedup": 0.35, "yields": []},
    "farmer": {"label": "Farmer", "target": "grow_bed", "cycle_s": 30, "stamina": 8, "yields": []},
    "water_carrier": {"label": "Water Carrier", "target": "water_condenser", "cycle_s": 30, "stamina": 8, "yields": ["water_clean"]},
    "guard": {"label": "Guard", "target": "creature_habitat", "cycle_s": 0, "stamina": 2, "yields": []},
    "research_assistant": {"label": "Research Assistant", "target": "creature_habitat", "cycle_s": 90, "stamina": 6, "yields": []}
  },
  "habitat_modules": {
    "feeding_station": {"label": "Feeding Station", "radius_m": 9.0, "food_slots": 4},
    "companion_rest_pad": {"label": "Companion Rest Pad", "radius_m": 6.0, "stamina_regen_mult": 2.0},
    "creature_habitat": {"label": "Creature Habitat", "radius_m": 9.0, "capacity": 4},
    "breeding_habitat": {"label": "Breeding Habitat", "radius_m": 6.0},
    "advanced_incubator": {"label": "Advanced Incubator", "extra_slots": 2, "modules": ["aquatic", "thermal"]},
    "creature_medical_station": {"label": "Creature Medical Station", "radius_m": 8.0, "recover_mult": 3.0}
  },
  "mount_gear": {
    "riding_saddle": {"types": ["ground", "cave"]},
    "aquatic_saddle": {"types": ["aquatic"]}
  },
  "tuning": {
    "roster_base_capacity": 6, "roster_per_module": 2, "roster_max_modules": 3,
    "max_level": 30, "xp_base": 40, "xp_exponent": 1.35,
    "growth_per_level": {"health": 0.08, "attack": 0.06, "defense": 0.05, "speed": 0.01, "work": 0.03, "stamina": 0.04},
    "xp": {"assist_hit": 4, "assist_kill": 25, "work_cycle": 20, "new_region": 30, "training": 10, "feed": 2},
    "bond": {"feed_preferred": 8, "feed_other": 3, "explore_minute": 1, "combat_kill": 3, "rest_minute": 1, "training": 4, "skill_use": 1},
    "hunger_per_min_active": 6.0, "hunger_per_min_worker": 4.0, "hunger_per_min_resting": 1.5,
    "stamina_regen_per_s": 4.0, "stamina_max": 100, "skill_stamina_cost": 20,
    "morale_decay_per_s": 0.1, "morale_recovery_per_s": 0.2, "morale_care_hunger_min": 50,
    "downed_recover_s": 45, "downed_revive_hp_fraction": 0.4,
    "incubator_base_slots": 2, "incubator_energy_per_cell_s": 180,
    "breeding_s": 120, "trait_mutation_chance": 0.15, "max_traits": 3, "max_trait_bonus": 0.35,
    "capture_wary_s": 20, "capture_wary_penalty": 0.15, "capture_hp_weight": 0.45, "capture_bond_weight": 0.20,
    "branch_stage_bonus": [0.0, 0.0, 0.0], "max_trait_bonus_per_key": 0.35, "work_radius_m": 14.0,
    "carry_per_trip": 2, "carry_per_trip_plus": 4, "habitat_bond_per_min": 1, "feed_station_hunger_refill": 40,
    "medkit_revive_hp_fraction": 0.75, "breeding_generation_max": 99,
    "mount_mount_range_m": 2.5, "mount_stamina_regen_per_s": 3.0, "mount_min_stamina": 10,
    "scan_lock_s": 1.4, "scan_range_m": 12.0, "feed_range_m": 3.0, "capture_range_m": 9.0, "trust_per_feed": 10, "tame_trust_default": 30
  }
}
open(f"{root}/data/definitions/creatures_4l.json", "w").write(json.dumps(data, indent=1) + "\n")
full = [k for k, v in species.items() if v["capturable"] and not v["legacy_controller"] and v["evolution_options"] and v["breeding_rules"]]
print(len(species), "species;", len(full), "with capture+evolution+breeding:", full)
