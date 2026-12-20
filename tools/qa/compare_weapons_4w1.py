#!/usr/bin/env python3
"""Phase 4W-01A: before / after tables from measure_weapons_4w1.gd JSON (markdown to stdout, CSV next to the JSON).
   python3 tools/qa/compare_weapons_4w1.py docs/data/weapon_measure_4w1_before.json docs/data/weapon_measure_4w1_after.json
"""
import csv, json, os, sys

NAMES = {"pulse_rifle": "Pulse Rifle", "plasma_shotgun": "Plasma Shotgun", "crystal_resonance_weapon": "Crystal Resonance Lance",
         "venom_pulse_weapon": "Venom Pulse Rifle", "arc_blaster": "Arc Blaster", "plasma_blade": "Plasma Blade",
         "tidal_pulse_weapon": "Tidal Pulse Cannon"}


def rows(d, key):
    v = d["scenarios"].get(key)
    return v if isinstance(v, list) else []


def by_weapon(rs):
    return {r["weapon"]: r for r in rs}


def main():
    b = json.load(open(sys.argv[1]))
    a = json.load(open(sys.argv[2]))
    out = []
    csv_rows = []
    for key, title in [("guardian_vespara_4m", "Vespara (large target, armour 1.0), 4 m (Blade 2.6 m)"),
                       ("guardian_vespara_weak_point", "Vespara, weak point open"),
                       ("ordinary_static_4m", "Ordinary enemy (1B PrototypeEnemy), static, 4 m (Blade 2.4 m) - HP units"),
                       ("ordinary_moving_4m", "Ordinary enemy moving 2 m/s sideways - HP units"),
                       ("guardian_kryolith_4m", "Kryolith (armour 0.65), 4 m"),
                       ("guardian_neravoss_underwater_4m", "Neravoss underwater (armour 0.85), 4 m"),
                       ("stale_guardian_bonus_pulse_rifle", "Pulse Rifle fired while Venom is the selected Guardian weapon")]:
        bb, aa = by_weapon(rows(b, key)), by_weapon(rows(a, key))
        if not aa:
            continue
        out.append(f"\n**{title}**\n")
        out.append("| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |")
        out.append("|---|---:|---|---|---|---|---:|")
        for w, ra in aa.items():
            rb = bb.get(w, {})
            out.append("| %s | %s | %s -> %s | %s -> %s | %s -> %s | %s -> %s | %s |" % (
                NAMES.get(w, w), ra["configured_interval_ms"], rb.get("interval_mean_ms", "-"), ra["interval_mean_ms"],
                rb.get("shots_per_s_steady", "-"), ra["shots_per_s_steady"], rb.get("damage_per_trigger_mean", "-"),
                ra["damage_per_trigger_mean"], rb.get("trigger_dps", "-"), ra["trigger_dps"], ra.get("other_damage_during", 0)))
            csv_rows.append([key, w, rb.get("interval_mean_ms"), ra["interval_mean_ms"], rb.get("shots_per_s_steady"), ra["shots_per_s_steady"],
                             rb.get("damage_per_trigger_mean"), ra["damage_per_trigger_mean"], rb.get("trigger_dps"), ra["trigger_dps"],
                             ra.get("other_damage_during", 0), ra["shots"], ra["duration_s"]])
    for key, title in [("shotgun_spread_vespara", "Shotgun vs distance, Vespara"), ("shotgun_spread_ordinary", "Shotgun vs distance, ordinary enemy (HP units)")]:
        rb, ra = rows(b, key), rows(a, key)
        if not ra:
            continue
        out.append(f"\n**{title}**\n")
        out.append("| Distance m | dmg/trigger before -> after | triggers that hit (after) | trigger DPS before -> after |")
        out.append("|---:|---|---|---|")
        for i, r in enumerate(ra):
            o = rb[i] if i < len(rb) else {}
            out.append("| %s | %s -> %s | %s / %s | %s -> %s |" % (r["distance_m"], o.get("damage_per_trigger_mean", "-"), r["damage_per_trigger_mean"],
                       r["triggers_that_hit"], r["shots"], o.get("trigger_dps", "-"), r["trigger_dps"]))
            csv_rows.append([key + "@" + str(r["distance_m"]), "plasma_shotgun", o.get("interval_mean_ms"), r["interval_mean_ms"], o.get("shots_per_s_steady"),
                             r["shots_per_s_steady"], o.get("damage_per_trigger_mean"), r["damage_per_trigger_mean"], o.get("trigger_dps"), r["trigger_dps"],
                             r.get("other_damage_during", 0), r["shots"], r["duration_s"]])
    print("\n".join(out))
    path = os.path.join(os.path.dirname(sys.argv[2]), "weapon_measure_4w1_compare.csv")
    with open(path, "w", newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["scenario", "weapon", "interval_ms_before", "interval_ms_after", "shots_per_s_before", "shots_per_s_after",
                     "dmg_per_trigger_before", "dmg_per_trigger_after", "trigger_dps_before", "trigger_dps_after", "dot_during_after", "shots_after", "duration_s"])
        wr.writerows(csv_rows)


if __name__ == "__main__":
    main()
