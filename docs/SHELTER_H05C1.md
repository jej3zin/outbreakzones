# Shelter H05c1 — Territorial stock and daily maintenance (DEV)

## Scope
This is a tested domain foundation, deliberately not attached to the playable scene or checkpoint codec.
The current schema 5/6, legacy readers, scheduling and manual repair commands remain unchanged.
No production save can lose stock because the new adapter is not yet activated.

- Each existing territorial identity has an independent, initially empty inventory.
- Deposits and withdrawals transfer actual catalog items to/from the authoritative player pack.
- Only a living owner physically inside the claimed base may transfer stock. Abandonment reserves
  the identity and inventory, but blocks access and automatic repairs until reclamation.
- The single structure authority retains HP, gate state, geometry revision, and destruction.
- Each elapsed day must be processed exactly once by the future trusted scheduler, replacing—not
  supplementing—the ordinary global wear call. Skips, repeats and paused processing are rejected.
- Stable ordering (floor, row, column) resolves scarce repair materials without RNG or insertion-order dependence.
- Only surviving structures in claimed bases receive repairs, with the existing material type and repair quantity.
- Snapshot schema 1 is detached and validates known base identities, sorted unique IDs,
  matching day, inventory limits and canonical nonempty stock rows before atomic replacement.

## Provisional balance
Normal deterioration is the existing 2 HP/day; abandoned structures lose 5 HP/day.
Automatic repair occurs after daily wear if at least 25 HP are missing and one appropriate item
is present in that base. It restores at most 25 HP. No other base or player's pack pays implicitly;
destroyed structures are never resurrected. Stock uses the existing item catalog and provisional limits
of 75 kg and 100 L per base. Abstract access requires being inside the territory; physical stash interaction,
NPC labor and final balancing are outside this increment.

## Validation
`godot --headless --path OzGame --script res://tests/test_shelter_base_maintenance.gd`
expects `OZ_SHELTER_BASE_MAINTENANCE_PASS`. The fixture covers resource conservation, separation,
invalid transactions, abandonment and reclamation, calendar synchronization, deterministic repair priority,
corrupted restore attempts, destruction, pause and terminal owner access. CI uses the existing pinned
Godot version and rejects script/engine errors.

## Next
Bind the single maintenance authority to the existing scheduler and the actual Survival supplies,
persist both day and stock with a backward-compatible composite checkpoint; then connect player
stock commands/HUD and F5/F9 regression. Structural upgrades and final balance remain separate.
