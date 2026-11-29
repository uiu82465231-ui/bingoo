# First planet relay camp

Open camp.tscn and run the current scene with F6. Walk with WASD or the arrows. The orange gate blocks the middle route. Either end of the wall is open to visitors of every standing.

| Action | Rule | Result |
|---|---|---|
| E by generator | Neutral, at least 2 scrap | Spend 2 scrap once, become friendly, open shortcut |
| E by trader | Friendly, repaired generator | Receive 2 cells once |
| T by trader | Friendly, at least 1 scrap | Exchange 1 scrap for 1 cell per press |
| R by cache | Neutral or friendly | Receive 3 cells once and become hostile |

Repairing before a raid leaves the generator powered. Hostility closes trade and cancels access to any unclaimed reward. Reopening the scene starts a fresh experiment with four scrap.

## Integration after Phase 2B QA

- Inventory. Replace the in-memory scrap and cell balances in camp_rules.gd with 2B item IDs and its inventory transaction API. Check costs and available capacity before committing the debit, grant and camp-state change together.
- Travel. Place this encounter once under a stable planet/camp ID. Restore its standing and power when the landing area or chunk streams in. Keep the bypass traversable and derive the shortcut collider and visual from the restored power flag.
- Save. Add a versioned camp record keyed by the encounter ID. Store standing, power and reward_taken alongside the inventory change in one snapshot. In these rules HOSTILE means the cache has been looted. If 2B introduces other causes of hostility, store a separate looted flag. Default missing records to neutral with power off and reward unclaimed.
