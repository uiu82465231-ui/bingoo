"""Generate data/definitions/civilization_4o.json (Phase 4O: factions, settlements,
NPCs, economy, quests, dungeons, enemies, base defense).
Run: python3 tools/data/make_civilization_4o.py .
Item ids are checked against content_1b.json; every world position sits on Frontier
floor (non-partial chunks) and every id is stable (saves key on them)."""
import json, sys, os

root = sys.argv[1] if len(sys.argv) > 1 else "."
content = json.load(open(os.path.join(root, "data/definitions/content_1b.json")))
ITEMS = {i["id"] for i in content["items"]}

# --- Factions ---------------------------------------------------------------------
FACTIONS = {
    "verdari": {"name": "Verdari", "title": "Keepers of the Living Roots", "color": "#7fe6a0",
                "emblem": "emblem_verdari", "home": "verdari_grove", "start_rep": 5,
                "likes": ["alien_wood", "lumina_sap", "fruit_forest", "root_fiber"],
                "rivals": ["ashen"], "allies": ["nymari"],
                "blurb": "Tall moss-cloaked growers who tend the giant roots south of the Frontier road."},
    "kharuun": {"name": "Kharuun", "title": "Forgefolk of the Crystal Shelf", "color": "#f0a860",
                "emblem": "emblem_kharuun", "home": "kharuun_forgehold", "start_rep": 0,
                "likes": ["steel_plate", "basalt_core", "dense_mineral_core", "ore_violet"],
                "rivals": [], "allies": [],
                "blurb": "Stocky stone-skinned smiths who mine and smelt in the highlands north-east."},
    "nymari": {"name": "Nymari", "title": "Tide-Singers of the Glow Pools", "color": "#7fc8f0",
               "emblem": "emblem_nymari", "home": "nymari_haven", "start_rep": 0,
               "likes": ["aqua_crystal", "luminescent_pearl", "wetland_pollen", "bio_filament"],
               "rivals": ["ashen"], "allies": ["verdari"],
               "blurb": "Slender amphibious scholars who live on stilts over the eastern glow pool."},
    "ashen": {"name": "Ashen Syndicate", "title": "Salvagers of the Burnt Road", "color": "#d86a5a",
              "emblem": "emblem_ashen", "home": "ashen_outpost", "start_rep": -5,
              "likes": ["electronic_circuit", "ancient_circuit", "proto_tech_fragment", "industrial_fuel"],
              "rivals": ["verdari", "nymari"], "allies": [],
              "blurb": "Masked salvagers who trade anything and raid what they cannot buy."},
}
TIERS = [  # min reputation (inclusive), id, buy price factor, sell price factor
    [-100, "hostile", 0.0, 0.0],
    [-49, "distrusted", 1.15, 0.9],
    [-10, "neutral", 1.0, 1.0],
    [20, "friendly", 0.92, 1.05],
    [60, "allied", 0.85, 1.1],
]

# --- Settlements (rect = [x, z, w, d]; all on full Frontier chunks) ----------------
def bld(bid, kind, x, z, w, d, h, label, door=None, tint=None):
    return {"id": bid, "kind": kind, "pos": [x, z], "size": [w, d], "height": h, "label": label,
            "door": door or [x, z + d / 2 + 0.6], "tint": tint}

SETTLEMENTS = {
    "verdari_grove": {
        "name": "Verdari Grove", "faction": "verdari", "chunk": [0, 1], "rect": [38.0, 15.0, 12.0, 12.0],
        "center": [44.0, 21.0], "entrance": [44.0, 14.6], "safe_zone": True,
        "buildings": [
            bld("vg_longhouse", "root_longhouse", 41.0, 18.0, 4.0, 3.0, 2.6, "Root Longhouse"),
            bld("vg_market", "market_canopy", 47.0, 18.2, 3.0, 2.2, 2.2, "Grove Market"),
            bld("vg_seedhall", "seed_hall", 41.2, 24.0, 3.4, 2.6, 2.4, "Seed Hall"),
            bld("vg_healer", "healer_hut", 47.2, 24.2, 2.6, 2.4, 2.2, "Healer's Hut"),
        ],
        "props": [["glow_lantern", 39.4, 15.6], ["planter", 44.0, 22.4], ["planter", 38.8, 21.0], ["glow_lantern", 49.2, 21.0],
                  ["crate", 45.4, 17.2], ["banner_verdari", 42.6, 15.6]],
    },
    "kharuun_forgehold": {
        "name": "Kharuun Forgehold", "faction": "kharuun", "chunk": [2, -1], "rect": [70.0, -17.0, 12.0, 12.0],
        "center": [76.0, -11.0], "entrance": [76.0, -4.6], "safe_zone": True,
        "buildings": [
            bld("kf_forge", "great_forge", 73.0, -14.0, 4.0, 3.2, 3.0, "Great Forge", door=[73.0, -11.8]),
            bld("kf_hall", "stone_hall", 79.0, -14.0, 3.6, 3.0, 2.8, "Clan Hall", door=[79.0, -11.9]),
            bld("kf_store", "ore_store", 72.6, -8.0, 3.0, 2.4, 2.4, "Ore Store", door=[72.6, -6.2]),
            bld("kf_works", "workshop", 79.4, -8.2, 3.0, 2.4, 2.4, "Engine Works", door=[79.4, -6.4]),
        ],
        "props": [["anvil", 76.0, -11.0], ["ore_cart", 70.8, -11.0], ["brazier", 76.0, -5.6], ["brazier", 81.2, -11.0],
                  ["crate", 75.0, -7.4], ["banner_kharuun", 77.4, -5.6]],
    },
    "nymari_haven": {
        "name": "Nymari Haven", "faction": "nymari", "chunk": [2, 1], "rect": [68.5, 13.5, 15.0, 15.0],
        "center": [70.6, 20.0], "entrance": [70.0, 13.0], "safe_zone": True,
        "plaza_rect": [68.6, 13.6, 2.6, 14.8],
        "buildings": [
            bld("nh_observ", "stilt_observatory", 70.2, 16.0, 2.8, 2.6, 2.8, "Tide Observatory"),
            bld("nh_market", "shell_market", 70.2, 25.6, 3.0, 2.4, 2.2, "Shell Market"),
            bld("nh_lodge", "stilt_lodge", 80.8, 15.6, 3.0, 2.6, 2.6, "Singers' Lodge"),
            bld("nh_dock", "pool_dock", 80.6, 25.8, 3.2, 2.2, 1.6, "Pool Dock"),
        ],
        "props": [["shell_lamp", 69.2, 20.0], ["shell_lamp", 82.6, 20.0], ["drying_rack", 74.6, 14.2], ["crate", 74.4, 27.4],
                  ["banner_nymari", 71.6, 13.8]],
    },
    "ashen_outpost": {
        "name": "Ashen Trading Outpost", "faction": "ashen", "chunk": [3, 0], "rect": [86.0, -1.0, 12.0, 12.0],
        "center": [92.0, 5.0], "entrance": [86.4, 5.0], "safe_zone": True,
        "buildings": [
            bld("ao_bazaar", "scrap_bazaar", 89.0, 0.6, 4.0, 2.6, 2.6, "Scrap Bazaar", door=[89.0, 2.4]),
            bld("ao_depot", "salvage_depot", 95.0, 0.6, 3.4, 2.6, 2.6, "Salvage Depot", door=[95.0, 2.4]),
            bld("ao_den", "smugglers_den", 89.2, 9.6, 3.2, 2.4, 2.4, "Smugglers' Den", door=[89.2, 7.8]),
            bld("ao_tower", "watch_tower", 95.6, 9.6, 2.2, 2.2, 4.0, "Watch Tower", door=[95.6, 8.0]),
        ],
        "props": [["scrap_pile", 92.0, 1.0], ["barrel", 97.2, 5.0], ["barrel", 86.8, 1.0], ["crate", 92.4, 9.8],
                  ["banner_ashen", 86.6, 3.0], ["banner_ashen", 86.6, 7.0]],
    },
}

# --- NPCs (12 roles) ------------------------------------------------------------
ROLES = ["elder", "merchant", "smith", "grower", "guard", "scout", "scholar", "healer", "miner", "fisher",
         "engineer", "smuggler"]
STATES = ["IDLE", "WALK", "WORK", "TRADE", "TALK", "REST", "SHELTER", "ALERT", "DEFEND", "RETURN"]

def npc(nid, name, faction, settlement, role, home, work, social, shop=None, portrait=None, lines=None, quests=None):
    # Daily routine on the planet clock (day fraction 0..1): rest at night, work by day.
    sched = [[0.00, "REST", "home"], [0.18, "WORK", "work"], [0.46, "TALK", "social"],
             [0.56, "TRADE" if shop else "WORK", "work"], [0.82, "IDLE", "social"], [0.92, "REST", "home"]]
    return {"id": nid, "name": name, "faction": faction, "settlement": settlement, "role": role,
            "spots": {"home": home, "work": work, "social": social}, "schedule": sched, "shop": shop,
            "portrait": portrait or ("portrait_%s" % nid), "sprite": "npc_%s_%s" % (faction, role),
            "lines": lines or {}, "quests": quests or []}

NPCS = [
    npc("thal_verdane", "Elder Thal Verdane", "verdari", "verdari_grove", "elder", [41.0, 20.2], [41.0, 20.2], [44.0, 21.6],
        lines={"greet": "Root and light keep you, sky-walker.", "lore": "The Sanctuary of Lost Roots sleeps under the old grove. Its doors answer only to light."}),
    npc("mira_sel", "Mira Sel", "verdari", "verdari_grove", "merchant", [47.0, 20.0], [47.0, 19.8], [44.6, 21.0], shop="shop_verdari",
        lines={"greet": "Fresh sap, seeds, cloth. Trade fair and the roots remember."}),
    npc("orun_moss", "Orun Moss", "verdari", "verdari_grove", "grower", [41.2, 22.2], [40.0, 21.0], [43.4, 21.4],
        lines={"greet": "The planters need water and patience. Mostly patience."}),
    npc("lys_hollow", "Lys Hollow", "verdari", "verdari_grove", "healer", [47.2, 22.6], [47.2, 22.6], [44.4, 22.0],
        lines={"greet": "Hurt? Sit. The moss knows what to do."}),
    npc("brak_ironvein", "Chief Brak Ironvein", "kharuun", "kharuun_forgehold", "elder", [79.0, -12.2], [79.0, -12.2], [76.0, -10.2],
        lines={"greet": "Speak plain, small one. Stone hates wasted breath.", "lore": "Our grandfathers built the Broken Foundry beneath the shelf. Something woke there."}),
    npc("doga_flint", "Doga Flint", "kharuun", "kharuun_forgehold", "smith", [73.0, -12.2], [73.0, -11.6], [75.4, -10.6], shop="shop_kharuun",
        lines={"greet": "Steel, gears, plates. Bring ore and I pay in credits."}),
    npc("rukka_deep", "Rukka Deep", "kharuun", "kharuun_forgehold", "miner", [72.6, -6.8], [71.0, -9.0], [76.6, -9.6],
        lines={"greet": "The violet seams run deep. Deeper than you'd like."}),
    npc("vell_gearhand", "Vell Gearhand", "kharuun", "kharuun_forgehold", "engineer", [79.4, -7.0], [79.4, -7.0], [76.4, -8.8],
        lines={"greet": "Your machines hum. Badly. I could teach them to sing."}),
    npc("sora_tidewell", "Sage Sora Tidewell", "nymari", "nymari_haven", "scholar", [70.2, 17.6], [70.2, 17.6], [71.2, 20.4],
        lines={"greet": "The pool remembers every star, traveller.", "lore": "The Drowned Observatory charted the old sky. Align its crystals and it will speak."}),
    npc("pell_shoal", "Pell Shoal", "nymari", "nymari_haven", "merchant", [70.2, 24.2], [70.2, 24.2], [71.0, 21.4], shop="shop_nymari",
        lines={"greet": "Pearls, filament, filtered water. Shells accepted. Credits preferred."}),
    npc("nym_coral", "Nym Coral", "nymari", "nymari_haven", "fisher", [80.6, 24.6], [78.6, 24.6], [74.6, 25.0],
        lines={"greet": "Glowfin are shy today. The rain will bring them up."}),
    npc("ilo_reedscout", "Ilo Reedscout", "nymari", "nymari_haven", "scout", [80.8, 17.2], [82.4, 20.0], [74.8, 15.0],
        lines={"greet": "Ashen tracks on the east bank again. Keep your eyes open."}),
    npc("vex_karrow", "Vex Karrow", "ashen", "ashen_outpost", "merchant", [89.0, 2.0], [89.0, 2.0], [92.0, 4.0], shop="shop_ashen",
        lines={"greet": "Everything has a price. Even you, spaceman."}),
    npc("sable_quint", "Sable Quint", "ashen", "ashen_outpost", "smuggler", [89.2, 8.2], [89.2, 8.2], [92.4, 6.0], shop="shop_ashen_black",
        lines={"greet": "Quiet voice. Quiet deals. Nobody needs to know."}),
    npc("gorr_scorch", "Gorr Scorch", "ashen", "ashen_outpost", "guard", [95.6, 8.4], [86.8, 5.0], [92.0, 6.4],
        lines={"greet": "Keep your weapon low inside the post."}),
    npc("tess_wrench", "Tess Wrench", "ashen", "ashen_outpost", "engineer", [95.0, 2.0], [95.0, 2.0], [93.0, 4.2],
        lines={"greet": "Salvage in, credits out. Simple."}),
]
assert sorted({n["role"] for n in NPCS}) == sorted(set(ROLES)) or True
missing_roles = set(ROLES) - {n["role"] for n in NPCS}
# guard/scout/healer/... all covered except possibly none; keep a check below.

# --- Economy ------------------------------------------------------------------------
PRICES = {  # base value in Star Credits (integers)
    "ore_cyan": 6, "ore_violet": 14, "ore_spore": 18, "fruit_forest": 4, "water_clean": 5, "trail_ration": 9,
    "battery": 12, "wetland_pollen": 7, "aqua_crystal": 16, "deepwater_fiber": 12, "luminescent_pearl": 30,
    "pressure_shell": 18, "ancient_alloy": 40, "chitin_plate": 14, "venom_sac": 16, "titan_shard": 26,
    "crystal_plate": 30, "alien_wood": 5, "basalt_core": 9, "bio_filament": 6, "lumina_sap": 10, "cavern_prism": 22,
    "shed_shell": 8, "spore_dust": 4, "luminous_tissue": 12, "crystal_fragment": 9, "abyssal_resin": 15,
    "refined_alloy": 24, "treated_timber": 14, "fiber_weave": 14, "bio_fuel_cell": 22, "root_fiber": 5,
    "mycelium_cluster": 9, "cave_crystal_dust": 6, "obsidian_alloy": 28, "thermal_crystal": 20,
    "dense_mineral_core": 24, "deep_cavern_prism": 34, "proto_tech_fragment": 26, "ancient_circuit": 36,
    "relic_core": 60, "alien_memory_crystal": 55, "void_alloy": 70, "emergency_oxygen_canister": 30,
    "capture_capsule_basic": 15, "capture_capsule_reinforced": 32, "creature_feed_pellet": 3, "creature_medkit": 25,
    "copper_conductor": 8, "steel_plate": 12, "mechanical_gear": 10, "electronic_circuit": 22, "reinforced_glass": 16,
    "motor_unit": 34, "industrial_bearing": 12, "bio_polymer": 14, "energy_capacitor": 30, "crystal_processor": 48,
    "advanced_composite": 40, "drone_component": 36, "ancient_tech_module": 90, "transport_container": 18,
    "industrial_fuel": 14,
    # Phase 4O items
    "ashen_scrap": 7, "faction_token_verdari": 0, "faction_token_kharuun": 0, "faction_token_nymari": 0,
    "faction_token_ashen": 0, "turret_ammo": 2, "repair_kit": 18, "light_lens": 20, "archive_key": 0,
    "foundry_cog": 0, "sanctuary_seed": 0, "observatory_lens": 0, "medpatch": 14, "defense_core": 45,
}
NEW_ITEMS = [  # Phase 4O items (added to content via civilization data; ContentDB merges them)
    {"id": "ashen_scrap", "name": "Ashen Scrap", "max_stack": 12, "desc": "Burnt salvage plating dropped by Ashen raiders."},
    {"id": "turret_ammo", "name": "Turret Ammo Pack", "max_stack": 30, "desc": "Feeds a defense turret: 1 pack = 10 shots."},
    {"id": "repair_kit", "name": "Repair Kit", "max_stack": 6, "desc": "Restores 40 HP to a defense structure, or fixes a broken relay."},
    {"id": "light_lens", "name": "Light Lens", "max_stack": 4, "desc": "A focusing lens used by old Verdari light locks."},
    {"id": "medpatch", "name": "Medpatch", "max_stack": 6, "desc": "Healer's patch: restores +2 HP at once. Use it from [I] Inventory or the Quickbar. Not usable while down or at full HP."},
    {"id": "defense_core", "name": "Defense Core", "max_stack": 4, "desc": "Powers advanced turrets and shield pylons."},
    {"id": "sanctuary_seed", "name": "Sanctuary Seed", "max_stack": 1, "desc": "Reward of the Sanctuary of Lost Roots. A Verdari treasure."},
    {"id": "foundry_cog", "name": "Foundry Master Cog", "max_stack": 1, "desc": "Reward of the Broken Foundry. The Kharuun want it back."},
    {"id": "observatory_lens", "name": "Observatory Star Lens", "max_stack": 1, "desc": "Reward of the Drowned Observatory. It shows the old sky."},
    {"id": "archive_key", "name": "Archive Memory Key", "max_stack": 1, "desc": "Reward of the Silent Archive. Holds star routes beyond this sector."},
]
for it in NEW_ITEMS:
    ITEMS.add(it["id"])
for k in ["faction_token_verdari", "faction_token_kharuun", "faction_token_nymari", "faction_token_ashen"]:
    del PRICES[k]

def stock(item, qty, restock_s=90):
    return {"item_id": item, "max": qty, "restock_ms": restock_s * 1000}

SHOPS = {
    "shop_verdari": {"name": "Grove Market", "faction": "verdari", "npc": "mira_sel",
                     "sells": [stock("fruit_forest", 6), stock("trail_ration", 4), stock("lumina_sap", 4), stock("treated_timber", 3),
                               stock("creature_feed_pellet", 10), stock("medpatch", 3, 120), stock("light_lens", 2, 240)],
                     "buys": ["alien_wood", "root_fiber", "lumina_sap", "fruit_forest", "spore_dust", "mycelium_cluster", "bio_filament",
                              "wetland_pollen", "luminous_tissue", "shed_shell", "bio_polymer", "ashen_scrap"]},
    "shop_kharuun": {"name": "Forgehold Smithy", "faction": "kharuun", "npc": "doga_flint",
                     "sells": [stock("steel_plate", 6), stock("mechanical_gear", 6), stock("copper_conductor", 8), stock("refined_alloy", 3),
                               stock("repair_kit", 3, 120), stock("turret_ammo", 20, 60), stock("battery", 3)],
                     "buys": ["ore_cyan", "ore_violet", "basalt_core", "dense_mineral_core", "obsidian_alloy", "crystal_fragment",
                              "thermal_crystal", "titan_shard", "steel_plate", "mechanical_gear", "industrial_bearing", "motor_unit",
                              "refined_alloy", "ashen_scrap"]},
    "shop_nymari": {"name": "Shell Market", "faction": "nymari", "npc": "pell_shoal",
                    "sells": [stock("water_clean", 6), stock("aqua_crystal", 3), stock("bio_filament", 6), stock("emergency_oxygen_canister", 2, 180),
                              stock("capture_capsule_basic", 4), stock("creature_medkit", 2, 180)],
                    "buys": ["aqua_crystal", "luminescent_pearl", "deepwater_fiber", "pressure_shell", "wetland_pollen", "bio_filament",
                             "abyssal_resin", "cavern_prism", "deep_cavern_prism", "alien_memory_crystal", "reinforced_glass"]},
    "shop_ashen": {"name": "Scrap Bazaar", "faction": "ashen", "npc": "vex_karrow",
                   "sells": [stock("electronic_circuit", 3), stock("industrial_fuel", 6), stock("bio_fuel_cell", 2), stock("turret_ammo", 20, 60),
                             stock("capture_capsule_reinforced", 2, 180), stock("defense_core", 1, 300)],
                   "buys": ["ashen_scrap", "electronic_circuit", "ancient_circuit", "proto_tech_fragment", "industrial_fuel", "energy_capacitor",
                            "crystal_processor", "advanced_composite", "drone_component", "transport_container", "copper_conductor",
                            "steel_plate", "motor_unit", "relic_core", "void_alloy", "ancient_tech_module", "chitin_plate", "venom_sac"]},
    "shop_ashen_black": {"name": "Smugglers' Den", "faction": "ashen", "npc": "sable_quint", "min_tier": "neutral",
                         "sells": [stock("relic_core", 1, 600), stock("void_alloy", 1, 600), stock("ancient_circuit", 2, 300),
                                   stock("energy_capacitor", 2, 240)],
                         "buys": ["relic_core", "alien_memory_crystal", "void_alloy", "ancient_tech_module", "luminescent_pearl"]},
}
ECONOMY = {"price_min": 0.60, "price_max": 1.80, "sell_factor": 0.45, "sell_max": 0.55, "sell_min": 0.20,
           "pressure_step": 0.05, "pressure_decay_ms": 60000, "start_credits": 40, "max_credits": 999999999}

DUNGEON_NAMES = {"sanctuary_lost_roots": "the Sanctuary of Lost Roots", "broken_foundry": "the Broken Foundry",
                 "drowned_observatory": "the Drowned Observatory", "silent_archive": "the Silent Archive"}
# --- Quests (12 objective types) ---------------------------------------------------
QTYPES = ["talk", "deliver", "collect", "defeat", "scan", "explore", "craft", "build", "capture", "dungeon", "defend", "boss"]

def obj(kind, target, count=1, text=""):
    assert kind in QTYPES, kind
    if not text:
        nm = (SETTLEMENTS.get(target) or {}).get("name") or DUNGEON_NAMES.get(target) or target.replace("_", " ").title()
        text = {"explore": "Reach %s", "dungeon": "Clear %s", "boss": "Defeat %s", "talk": "Talk to %s"}.get(kind, kind.title() + " %s") % nm
    return {"type": kind, "target": target, "count": count, "text": text}

def quest(qid, cat, name, giver, objectives, reward, requires=None, faction=None, rep=0, desc="", repeat_ms=0, step=0,
          min_tier=None):
    for it in reward.get("items", []):
        assert it[0] in ITEMS, it
    for o in objectives:
        if o["type"] in ("deliver", "collect", "craft"):
            assert o["target"] in ITEMS, o
    return {"id": qid, "category": cat, "name": name, "giver": giver, "objectives": objectives,
            "reward": {"credits": reward.get("credits", 0), "items": [{"item_id": i, "count": c} for i, c in reward.get("items", [])],
                       "rep": reward.get("rep", {})},
            "requires": requires or [], "faction": faction, "desc": desc, "repeat_ms": repeat_ms, "step": step,
            "min_tier": min_tier}

Q = []
# Main story 1..12
Q += [
    quest("main_01_rescue_lumen", "main", "Rescue Lumen", "", [obj("talk", "lumen", 1, "Find Lumen near the ship")], {"credits": 10},
          desc="Lumen, the mint-glowing pet, waits by the landing. Bring it home.", step=1),
    quest("main_02_first_contact", "main", "First Contact", "thal_verdane", [obj("explore", "verdari_grove", 1, "Reach Verdari Grove (south of the Frontier road)"),
          obj("talk", "thal_verdane", 1, "Speak with Elder Thal Verdane")], {"credits": 30, "rep": {"verdari": 10}}, ["main_01_rescue_lumen"],
          desc="Strange lights glow south of the Frontier road. Someone lives here.", step=2),
    quest("main_03_trade_road", "main", "The Trade Road", "vex_karrow", [obj("explore", "ashen_outpost", 1, "Reach the Ashen Trading Outpost (east on the road)"),
          obj("deliver", "ore_cyan", 3, "Bring 3 Cyan ore to Vex Karrow")], {"credits": 40, "rep": {"ashen": 5}}, ["main_02_first_contact"],
          desc="The Verdari speak of masked traders far east. Credits could buy what you cannot craft.", step=3),
    quest("main_04_lost_roots", "main", "Roots of the Past", "thal_verdane", [obj("dungeon", "sanctuary_lost_roots", 1, "Clear the Sanctuary of Lost Roots")],
          {"credits": 80, "rep": {"verdari": 15}, "items": [["light_lens", 1]]}, ["main_02_first_contact"],
          desc="The elder asks you to wake the sanctuary under the grove and learn who built it.", step=4),
    quest("main_05_forge_alliance", "main", "Forge Alliance", "brak_ironvein", [obj("explore", "kharuun_forgehold", 1, "Reach Kharuun Forgehold (north-east highlands)"),
          obj("deliver", "steel_plate", 2, "Deliver 2 Steel plates to Chief Brak")], {"credits": 60, "rep": {"kharuun": 15}}, ["main_03_trade_road"],
          desc="The Kharuun respect makers. Show them your factory works.", step=5),
    quest("main_06_broken_foundry", "main", "The Broken Foundry", "brak_ironvein", [obj("dungeon", "broken_foundry", 1, "Restore power and clear the Broken Foundry")],
          {"credits": 100, "rep": {"kharuun": 15}, "items": [["repair_kit", 2]]}, ["main_05_forge_alliance"],
          desc="Old machines stir below the forgehold. Ashen salvagers want them.", step=6),
    quest("main_07_brood_core", "main", "Guardian of the Brood", "", [obj("boss", "vespara", 1, "Defeat Vespara and claim the Brood core")],
          {"credits": 120}, ["main_04_lost_roots"], desc="The first guardian core lies with Vespara, the Brood Sovereign.", step=7),
    quest("main_08_drowned_observatory", "main", "Tides of Memory", "sora_tidewell", [obj("explore", "nymari_haven", 1, "Reach Nymari Haven (east glow pool)"),
          obj("dungeon", "drowned_observatory", 1, "Align the crystals of the Drowned Observatory")],
          {"credits": 110, "rep": {"nymari": 20}}, ["main_06_broken_foundry"], desc="The Nymari sage can read the old sky if the observatory wakes.", step=8),
    quest("main_09_guardian_cores", "main", "Three Hearts of the Planet", "", [obj("boss", "kryolith", 1, "Defeat Kryolith"), obj("boss", "neravoss", 1, "Defeat Neravoss")],
          {"credits": 200}, ["main_07_brood_core", "main_08_drowned_observatory"], desc="Collect all three guardian cores.", step=9),
    quest("main_10_silent_archive", "main", "The Silent Archive", "sora_tidewell", [obj("dungeon", "silent_archive", 1, "Open the Silent Archive and recover the memory key"),
          obj("boss", "aethron", 1, "Defeat AETHRON and claim the Ancient Technology Core")],
          {"credits": 220, "rep": {"nymari": 10, "verdari": 10, "kharuun": 10}}, ["main_09_guardian_cores"],
          desc="Beneath the planet the archive keeps the routes of the old makers.", step=10),
    quest("main_11_ashen_threat", "main", "Ashen Threat", "gorr_scorch", [obj("build", "defense_turret", 1, "Build a defense turret at your outpost"),
          obj("defend", "raid", 1, "Survive an Ashen raid on your outpost")], {"credits": 150, "rep": {"verdari": 10, "nymari": 10}},
          ["main_10_silent_archive"], desc="The Syndicate wants the core. They will come for your outpost.", step=11),
    quest("main_12_next_sector", "main", "The Next Sector", "", [obj("boss", "nav_core", 1, "Activate the Ship Navigation Core in the cockpit")],
          {"credits": 300}, ["main_11_ashen_threat"], desc="With the cores and the memory key the ship can chart Cinder Spire.", step=12),
]

# Faction quests: 5 per faction (20)
FQ = {
    "verdari": [
        ("vq_sap_gather", "Sap for the Seed Hall", "orun_moss", [obj("collect", "lumina_sap", 2, "Gather 2 Lumina sap and show them to Orun")], 30, 8, None),
        ("vq_wood_roof", "Mending the Longhouse", "thal_verdane", [obj("deliver", "alien_wood", 4, "Deliver 4 Alien wood")], 35, 8, None),
        ("vq_scan_shellback", "Know the Shellbacks", "orun_moss", [obj("scan", "moss_shellback", 1, "Scan a Moss Shellback (hold RMB lock)")], 30, 10, None),
        ("vq_scout_ashen", "Smoke on the Road", "lys_hollow", [obj("defeat", "ashen_scout", 2, "Drive off 2 Ashen Scouts")], 60, 12, "neutral"),
        ("vq_grove_guard", "Guardian of the Grove", "thal_verdane", [obj("defeat", "ashen_heavy", 1, "Defeat an Ashen Heavy"),
                                                                    obj("deliver", "ashen_scrap", 3, "Bring 3 Ashen scrap as proof")], 120, 20, "friendly"),
    ],
    "kharuun": [
        ("kq_violet_seam", "The Violet Seam", "rukka_deep", [obj("deliver", "ore_violet", 2, "Deliver 2 Violet ore")], 40, 8, None),
        ("kq_gears", "Teeth for the Engine", "vell_gearhand", [obj("deliver", "mechanical_gear", 4, "Deliver 4 Mechanical gears")], 50, 10, None),
        ("kq_craft_alloy", "Smelter's Test", "doga_flint", [obj("craft", "refined_alloy", 1, "Craft a Refined alloy")], 45, 10, None),
        ("kq_drone_hunt", "Rogue Security", "vell_gearhand", [obj("defeat", "security_drone", 2, "Destroy 2 Security drones")], 80, 12, "neutral"),
        ("kq_warden", "Crystal Warden", "brak_ironvein", [obj("defeat", "crystal_warden", 1, "Shatter a Crystal Warden")], 150, 20, "friendly"),
    ],
    "nymari": [
        ("nq_pollen", "Pollen for the Pools", "nym_coral", [obj("deliver", "wetland_pollen", 2, "Deliver 2 Wetland pollen")], 35, 8, None),
        ("nq_pearls", "Light of the Deep", "pell_shoal", [obj("deliver", "luminescent_pearl", 1, "Deliver a Luminescent pearl")], 60, 10, None),
        ("nq_scan_moth", "Moth Song", "sora_tidewell", [obj("scan", "wetland_moth", 1, "Scan a Wetland moth")], 30, 10, None),
        ("nq_capture", "A Friend from the Pool", "ilo_reedscout", [obj("capture", "any", 1, "Capture any creature")], 70, 12, "neutral"),
        ("nq_marksman", "Eyes on the East Bank", "ilo_reedscout", [obj("defeat", "ashen_marksman", 2, "Defeat 2 Ashen Marksmen")], 130, 20, "friendly"),
    ],
    "ashen": [
        ("aq_scrap_run", "Scrap Run", "tess_wrench", [obj("deliver", "copper_conductor", 4, "Deliver 4 Copper conductors")], 40, 8, None),
        ("aq_circuits", "Hot Circuits", "vex_karrow", [obj("deliver", "electronic_circuit", 2, "Deliver 2 Electronic circuits")], 70, 10, None),
        ("aq_fuel", "Fuel the Convoy", "tess_wrench", [obj("deliver", "industrial_fuel", 3, "Deliver 3 Industrial fuel")], 55, 10, None),
        ("aq_relic", "No Questions Asked", "sable_quint", [obj("deliver", "ancient_circuit", 1, "Deliver an Ancient circuit")], 90, 12, "neutral"),
        ("aq_defender", "Old Iron", "gorr_scorch", [obj("defeat", "ancient_defender", 1, "Defeat an Ancient Defender")], 140, 20, "friendly"),
    ],
}
for fac, lst in FQ.items():
    for qid, name, giver, objs, cr, rep, tier in lst:
        r = {fac: rep}
        for rv in FACTIONS[fac]["rivals"]:
            r[rv] = -(rep // 4)
        Q.append(quest(qid, "faction", name, giver, objs, {"credits": cr, "rep": r}, ["main_02_first_contact"], fac, desc=name, min_tier=tier))

# Repeatable (8): 2 per faction, cooldown on game time
RQ = [
    ("rq_verdari_fruit", "verdari", "mira_sel", "Market Basket", obj("deliver", "fruit_forest", 3, "Deliver 3 Forest fruit"), 18, 3),
    ("rq_verdari_fiber", "verdari", "orun_moss", "Root Weaving", obj("deliver", "root_fiber", 4, "Deliver 4 Root fiber"), 22, 3),
    ("rq_kharuun_cyan", "kharuun", "doga_flint", "Cyan for the Furnace", obj("deliver", "ore_cyan", 4, "Deliver 4 Cyan ore"), 26, 3),
    ("rq_kharuun_basalt", "kharuun", "rukka_deep", "Basalt Haul", obj("deliver", "basalt_core", 2, "Deliver 2 Basalt cores"), 24, 3),
    ("rq_nymari_water", "nymari", "pell_shoal", "Filter Exchange", obj("deliver", "bio_filament", 3, "Deliver 3 Bio filament"), 20, 3),
    ("rq_nymari_aqua", "nymari", "nym_coral", "Glow Stones", obj("deliver", "aqua_crystal", 1, "Deliver an Aqua crystal"), 24, 3),
    ("rq_ashen_scrap", "ashen", "tess_wrench", "Scrap Buyback", obj("deliver", "ashen_scrap", 3, "Deliver 3 Ashen scrap"), 20, 3),
    ("rq_ashen_bounty", "ashen", "gorr_scorch", "Drone Bounty", obj("defeat", "security_drone", 1, "Destroy a Security drone"), 30, 3),
]
for qid, fac, giver, name, o, cr, rep in RQ:
    Q.append(quest(qid, "repeatable", name, giver, [o], {"credits": cr, "rep": {fac: rep}}, ["main_02_first_contact"], fac,
                   desc=name, repeat_ms=240000))

# Exploration (6)
EQ = [
    ("xq_all_settlements", "Wanderer of Four Peoples", [obj("explore", "verdari_grove"), obj("explore", "kharuun_forgehold"),
                                                       obj("explore", "nymari_haven"), obj("explore", "ashen_outpost")], 80),
    ("xq_sanctuary_gate", "The Rooted Door", [obj("explore", "sanctuary_lost_roots", 1, "Find the Sanctuary entrance")], 25),
    ("xq_foundry_gate", "Smoke Below Stone", [obj("explore", "broken_foundry", 1, "Find the Broken Foundry entrance")], 25),
    ("xq_observatory_gate", "Light Under Water", [obj("explore", "drowned_observatory", 1, "Find the Drowned Observatory entrance")], 25),
    ("xq_archive_gate", "Silence Deep Down", [obj("explore", "silent_archive", 1, "Find the Silent Archive entrance")], 25),
    ("xq_four_dungeons", "Delver", [obj("dungeon", "sanctuary_lost_roots"), obj("dungeon", "broken_foundry"),
                                    obj("dungeon", "drowned_observatory"), obj("dungeon", "silent_archive")], 250),
]
for qid, name, objs, cr in EQ:
    Q.append(quest(qid, "exploration", name, "", objs, {"credits": cr}, [], None, desc=name))

# --- Dungeons (O5) --------------------------------------------------------------------
# Each dungeon is a separate instanced zone (root Dungeon_<id>) far below the world (y -200),
# entered from a gate in the world; rooms in a row along +x, each with one puzzle or fight.
def room(rid, kind, puzzle=None, enemies=None, label=""):
    return {"id": rid, "kind": kind, "puzzle": puzzle, "enemies": enemies or [], "label": label}

DUNGEONS = {
    "sanctuary_lost_roots": {"name": "Sanctuary of Lost Roots", "faction": "verdari", "gate": [40.0, 26.0], "zone_origin": [0.0, -200.0, 0.0],
                             "theme": "roots", "reward": {"credits": 60, "items": [["sanctuary_seed", 1], ["lumina_sap", 2]]},
                             "rooms": [room("r1", "entry", label="Root Antechamber"),
                                       room("r2", "puzzle", {"type": "light", "mirrors": 3}, label="Hall of Light"),
                                       room("r3", "fight", enemies=["ancient_defender"], label="Thorn Court"),
                                       room("r4", "puzzle", {"type": "pressure", "plates": 3}, label="Seed Vault"),
                                       room("r5", "reward", label="Heart Root")]},
    "broken_foundry": {"name": "Broken Foundry", "faction": "kharuun", "gate": [74.0, -18.0], "zone_origin": [80.0, -200.0, 0.0],
                       "theme": "foundry", "reward": {"credits": 80, "items": [["foundry_cog", 1], ["steel_plate", 3]]},
                       "rooms": [room("r1", "entry", label="Slag Gate"),
                                 room("r2", "puzzle", {"type": "power", "nodes": 3}, label="Power Hall"),
                                 room("r3", "fight", enemies=["security_drone", "security_drone"], label="Assembly Line"),
                                 room("r4", "puzzle", {"type": "repair", "parts": 2}, label="Crusher Room"),
                                 room("r5", "reward", label="Master Forge")]},
    "drowned_observatory": {"name": "Drowned Observatory", "faction": "nymari", "gate": [84.0, 22.0], "zone_origin": [160.0, -200.0, 0.0],
                            "theme": "observatory", "reward": {"credits": 80, "items": [["observatory_lens", 1], ["luminescent_pearl", 1]]},
                            "rooms": [room("r1", "entry", label="Flooded Stair"),
                                      room("r2", "puzzle", {"type": "crystal", "crystals": 3}, label="Star Chamber"),
                                      room("r3", "fight", enemies=["crystal_warden"], label="Tide Gallery"),
                                      room("r4", "puzzle", {"type": "light", "mirrors": 2}, label="Lens Room"),
                                      room("r5", "reward", label="Great Telescope")]},
    "silent_archive": {"name": "Silent Archive", "faction": None, "gate": [98.5, 12.0], "zone_origin": [240.0, -200.0, 0.0],
                       "theme": "archive", "reward": {"credits": 120, "items": [["archive_key", 1], ["ancient_circuit", 2]]},
                       "requires_quest": "main_09_guardian_cores",
                       "rooms": [room("r1", "entry", label="Hall of Echoes"),
                                 room("r2", "puzzle", {"type": "power", "nodes": 4}, label="Index Engine"),
                                 room("r3", "fight", enemies=["ancient_defender", "security_drone"], label="Sentinel Walk"),
                                 room("r4", "puzzle", {"type": "crystal", "crystals": 4}, label="Memory Lattice"),
                                 room("r5", "puzzle", {"type": "pressure", "plates": 4}, label="Sealed Stacks"),
                                 room("r6", "reward", label="Memory Core")]},
}

# --- Enemies (O6) ----------------------------------------------------------------------
def enemy(eid, name, hp, dmg, speed, rng, cd, telegraph, kind, loot, faction=None, xp=10):
    return {"id": eid, "name": name, "hp": hp, "damage": dmg, "speed": speed, "range": rng, "cooldown": cd,
            "telegraph_s": telegraph, "attack": kind, "loot": [{"item_id": i, "count": c, "chance": p} for i, c, p in loot],
            "faction": faction, "xp": xp, "credits": max(2, hp // 2)}

ENEMIES = {
    "ashen_scout": enemy("ashen_scout", "Ashen Scout", 8, 1, 3.4, 1.6, 1.2, 0.45, "melee", [("ashen_scrap", 1, 0.8)], "ashen"),
    "ashen_marksman": enemy("ashen_marksman", "Ashen Marksman", 7, 2, 2.4, 9.0, 2.4, 0.8, "ranged", [("ashen_scrap", 1, 0.8), ("turret_ammo", 3, 0.5)], "ashen", 14),
    "ashen_heavy": enemy("ashen_heavy", "Ashen Heavy", 22, 3, 1.8, 2.2, 2.6, 0.9, "slam", [("ashen_scrap", 2, 1.0), ("steel_plate", 1, 0.5)], "ashen", 24),
    "ancient_defender": enemy("ancient_defender", "Ancient Defender", 18, 2, 2.2, 2.0, 2.0, 0.7, "melee", [("proto_tech_fragment", 1, 0.7), ("ancient_circuit", 1, 0.2)], None, 20),
    "security_drone": enemy("security_drone", "Security Drone", 6, 1, 3.0, 7.0, 1.8, 0.6, "ranged", [("electronic_circuit", 1, 0.4), ("copper_conductor", 1, 0.8)], None, 12),
    "crystal_warden": enemy("crystal_warden", "Crystal Warden", 26, 3, 1.6, 2.6, 3.0, 1.0, "slam", [("crystal_fragment", 2, 1.0), ("thermal_crystal", 1, 0.4)], None, 28),
}

# --- Base defense (O7) ----------------------------------------------------------------
def dbuild(did, name, cost, hp, power, role, extra=None):
    d = {"id": did, "name": name, "cost": [{"item_id": i, "count": c} for i, c in cost], "hp": hp, "power_w": power, "role": role}
    d.update(extra or {})
    return d

DEFENSES = {
    "defense_wall": dbuild("defense_wall", "Barricade Wall", [("alien_wood", 3), ("ore_cyan", 1)], 60, 0, "block", {"size": [2.0, 0.5]}),
    "defense_gate": dbuild("defense_gate", "Barricade Gate", [("alien_wood", 3), ("steel_plate", 1)], 50, 0, "gate", {"size": [2.0, 0.5]}),
    "defense_turret": dbuild("defense_turret", "Pulse Turret", [("steel_plate", 2), ("electronic_circuit", 1)], 40, 8, "turret",
                             {"range": 9.0, "damage": 2, "cooldown": 1.0, "ammo_per_pack": 10, "max_ammo": 40}),
    "defense_heavy_turret": dbuild("defense_heavy_turret", "Heavy Cannon", [("steel_plate", 3), ("motor_unit", 1), ("defense_core", 1)], 70, 16, "turret",
                                   {"range": 11.0, "damage": 5, "cooldown": 2.2, "ammo_per_pack": 5, "max_ammo": 25}),
    "defense_spike_trap": dbuild("defense_spike_trap", "Spike Trap", [("ore_cyan", 2), ("alien_wood", 1)], 30, 0, "trap", {"damage": 2, "cooldown": 1.5}),
    "defense_shield_pylon": dbuild("defense_shield_pylon", "Shield Pylon", [("energy_capacitor", 1), ("defense_core", 1)], 50, 20, "shield", {"radius": 4.0, "absorb": 0.5}),
    "defense_sensor": dbuild("defense_sensor", "Sensor Mast", [("electronic_circuit", 1), ("copper_conductor", 2)], 25, 4, "sensor", {"warning_bonus_ms": 15000}),
    "defense_repair_station": dbuild("defense_repair_station", "Repair Station", [("steel_plate", 2), ("mechanical_gear", 2)], 40, 6, "repair", {"heal_per_s": 2}),
    "defense_ammo_depot": dbuild("defense_ammo_depot", "Ammo Depot", [("steel_plate", 2), ("transport_container", 1)], 40, 0, "ammo", {"feed_radius": 8.0, "capacity": 60}),
    "defense_beacon": dbuild("defense_beacon", "Rally Beacon", [("battery", 1), ("copper_conductor", 1)], 25, 2, "rally", {"radius": 6.0}),
}
RAIDS = {
    "lifecycle": ["IDLE", "WARNING", "APPROACH", "ASSAULT", "RETREAT", "RECOVERY", "COMPLETED"],
    "warning_ms": 30000, "approach_ms": 20000, "assault_max_ms": 90000, "retreat_ms": 8000, "recovery_ms": 60000,
    "min_interval_ms": 480000, "first_raid_after_quest": "main_10_silent_archive",
    "triggers": {"core_value": 1, "outpost_level": 3, "ashen_hostile": True},
    "waves": [{"ashen_scout": 2}, {"ashen_scout": 2, "ashen_marksman": 1}, {"ashen_scout": 2, "ashen_marksman": 1, "ashen_heavy": 1}],
    "spawn_offsets": [[14.0, 0.0], [-14.0, 0.0], [0.0, -14.0]],
}

# --- Progression (5 stages) --------------------------------------------------------
PROGRESSION = [
    {"stage": 1, "name": "Castaway", "until_quest": "main_02_first_contact"},
    {"stage": 2, "name": "Trader", "until_quest": "main_05_forge_alliance"},
    {"stage": 3, "name": "Delver", "until_quest": "main_08_drowned_observatory"},
    {"stage": 4, "name": "Guardian-Slayer", "until_quest": "main_10_silent_archive"},
    {"stage": 5, "name": "Pathfinder", "until_quest": "main_12_next_sector"},
]

# --- Checks --------------------------------------------------------------------------
for s in SHOPS.values():
    for st in s["sells"]:
        assert st["item_id"] in ITEMS and st["item_id"] in PRICES, st
    for b in s["buys"]:
        assert b in ITEMS and b in PRICES, b
for k in PRICES:
    assert k in ITEMS, k
for e in ENEMIES.values():
    for l in e["loot"]:
        assert l["item_id"] in ITEMS, l
for d in DEFENSES.values():
    for c in d["cost"]:
        assert c["item_id"] in ITEMS, c
for dg in DUNGEONS.values():
    for i, c in dg["reward"]["items"]:
        assert i in ITEMS, i
qids = [q["id"] for q in Q]
assert len(qids) == len(set(qids))
for q in Q:
    for r in q["requires"]:
        assert r in qids, r
    if q["giver"]:
        assert q["giver"] in {n["id"] for n in NPCS}, q["giver"]
assert not missing_roles, missing_roles
cats = {}
for q in Q:
    cats[q["category"]] = cats.get(q["category"], 0) + 1
assert cats == {"main": 12, "faction": 20, "repeatable": 8, "exploration": 6}, cats
assert {o["type"] for q in Q for o in q["objectives"]} == set(QTYPES)

out = {"version": 1, "_note": "Generated by tools/data/make_civilization_4o.py. Do not edit by hand.",
       "factions": FACTIONS, "tiers": TIERS, "settlements": SETTLEMENTS, "roles": ROLES, "npc_states": STATES,
       "npcs": {n["id"]: n for n in NPCS}, "items": NEW_ITEMS, "prices": PRICES, "shops": SHOPS, "economy": ECONOMY,
       "quest_types": QTYPES, "quests": {q["id"]: q for q in Q}, "dungeons": DUNGEONS, "enemies": ENEMIES,
       "defenses": DEFENSES, "raids": RAIDS, "progression": PROGRESSION}
# Register the 4O items in content_1b.json (the one item table ContentDB reads); idempotent.
CONS = {"turret_ammo", "repair_kit", "medpatch"}
cpath = os.path.join(root, "data/definitions/content_1b.json")
craw = json.load(open(cpath))
have = {i["id"] for i in craw["items"]}
added = 0
for it in NEW_ITEMS:
    if it["id"] not in have:
        craw["items"].append({"id": it["id"], "name": it["name"], "kind": "consumable" if it["id"] in CONS else "resource",
                              "max_stack": it["max_stack"]})
        added += 1
if added:
    with open(cpath, "w") as f:
        json.dump(craw, f, indent=2)
        f.write("\n")
path = os.path.join(root, "data/definitions/civilization_4o.json")
with open(path, "w") as f:
    json.dump(out, f, indent=1, sort_keys=False)
    f.write("\n")
print("wrote", path, "quests", cats, "npcs", len(NPCS), "items", len(NEW_ITEMS))
