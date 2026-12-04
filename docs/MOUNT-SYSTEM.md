# Mount System (Phase 4L-II)

Mountable forms (branch tiers with a `mount` block): Terra Shellback / Titan Excavator / Pack Grazer /
Caravan Titan / Swift & Wind Strider (ground), Trail Grazer / Cavern Strider (cave), Aquatic Shellback
(aquatic, swims) and Tideback / Abyss Guide (aquatic, can dive).

1. Craft a saddle (workbench → Pet gear): **Riding Saddle** (ground, cave) or **Aquatic Saddle** (aquatic).
2. Equipment tab → Fit saddle (wrong type is refused; removing returns it to the bag).
3. Make the creature the active companion, stand within 2.5 m, press **E** (only when nothing else is the E
   target; the HUD shows `[E] Ride`). WASD moves at the mount's speed (`PlayerController.mount_scale`);
   ground mounts are 1.3–1.9× walking speed. **E** again gets off; the mount steps aside onto clear floor.
4. Riding spends mount stamina while moving (recovers a little when standing). Below 10 stamina the rider
   gets off.
5. Thrown off: a non-aquatic mount entering water, a non-diving mount when you dive, missing environment
   gear for the region, the explorer downed or entering a vehicle. Aquatic mounts are slow on land
   (walking speed) and fast in the water.
6. Riding is not saved (like driving). A save while riding stores the explorer on foot.
