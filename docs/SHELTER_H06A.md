# Shelter H06a — Local power domain (DEV)

## Scope
Domain foundation for one independent electrical system per territorial identity; no scene,
scheduler attachment or production checkpoint change yet. The future session must attach exactly
one grid authority to its real maintenance stock after restore. Current saves are unchanged.

Three optional devices per base: a solar source, a battery and a lamp. Installation consumes the
exact local base stock rather than minting items or borrowing from another base. The player must
be alive and physically within a claimed base. Failed, remote, duplicate, paused or abandoned
commands cannot debit stock. Existing installed systems continue running when a base is abandoned;
the owner cannot interact again until reclaiming it.

## Provisional DEV balance
Solar costs 3 scrap, battery 2 scrap, lamp 1 wood + 1 scrap. These are abstract recipes and
energy units, not electrical engineering or final balance. Each completed four-hour daylight slot
(08:00–20:00) produces 12/6/3 units in clear/cloudy/rain-or-fog conditions. The climate is the
same deterministic world model. A lamp requests 4 units per slot; it is supplied only when the
full demand is available. Solar can directly supply the lamp, excess is stored only with a battery,
and charge is capped at 24. Excess energy is discarded. There is no fuel, public grid, wiring,
physical installation geometry, real illumination or other appliances in this increment.

## Time and storage
Commands queue desired equipment/switch state for the following full interval. Settlement uses
the equipment already active before the interval ended; a late installation cannot collect past
sunlight. The trusted caller must settle each exact boundary once, after the ordinary day maintenance
at midnight. Repeated, paused, late or missed slots are refused. No second clock or random state.
`generated` and `served` are results for the last completed slot, not a claim of real-time light.
The detached schema-1 snapshot validates current slot, known sorted unique base identities, installed
and active masks, boolean switches, bounded charge and climate-consistent previous generation.
No stock is created or refunded by restoring this state.

## Verification
New isolated power fixture: 88 checks, covering actual stock debit, no retroactive generation,
direct solar vs stored energy, night supply, charge capacity, remote/abandoned/dead actor rejection,
pause, exact slots, midnight order, corrupted snapshots, independent restoration and deterministic
continuation. All 18 Shelter headless suites plus three Survival/Outbreak suites passed in the local
Godot 4.8 source snapshot (1,758 checks, zero failures). Seven local test-only temporary PNG
placeholders were needed because of binary connector limitations; none included in the PR.
Pinned CI uses real repository assets and Godot 4.7.2.

## Next
H06b: attach the unique power adapter to the real scheduler and stock, persist it in a compatible
checkpoint, provide playable commands and honest last-slot status. H06c: agriculture with actual
resource inputs, calendar and climate, then playable/persistent integration and H07 homologation.
