# Shelter H06b — Playable power and immutable schema 9 (DEV)

## Runtime
One power adapter is configured only after the actual Survival maintenance authority. The same
simulation advances the one clock. Before each tick the authority and slot alignment are checked;
after a successful Survival tick the ordinary midnight maintenance runs first, then any completed
power interval settles exactly once at its boundary. Neither a foreign session, a bare tick nor pause
can advance this profile. Legacy Outbreak/Survival and previous Shelter-domain fixtures remain
unchanged without an attached power grid.

## DEV controls and presentation
Inside a claimed base on the ground floor, awake and alive:
- I installs solar (3 scrap from the local base stock).
- O installs a battery (2 scrap from the local base stock).
- P installs a lamp (1 wood and 1 scrap from the local base stock).
- L requests lamp on/off.
Existing 7/8/9 stock controls provide the materials; no direct pack debit or free equipment.
Commands are queued and revalidated after the authoritative physical sample.
HUD displays equipment status (- absent, ~ pending, + active), charge out of 24 units, lamp request
and the **last completed** interval's generation and served indicator. Successful commands show
that the change becomes effective at the next interval. All units and bindings are provisional.
These are abstract local infrastructure devices; physical placement, actual light rendering,
wiring, other appliances, public grid and final balance are not implemented here.

## Persistence
Schema 9 wraps complete schema 8 and the validated power snapshot. Canonical fixed-width rows:
territory ID, installed/active masks, charge, generation and three boolean flags. Header holds
the settled slot. Explicit generation, version, bounds, nested schema and SHA-256 verification.
Reads schema 5/6/7/8; migration initializes empty grids on the recorded slot. F5 appends schema 9,
F9 stages and swaps all domains together, old readers refuse newer generations, and existing
corruption recovery is retained. No legacy file overwrites.

## Verification
- Power checkpoint suite: 58 checks including 18,000 genuine one-tick Survival scheduler advances,
  noon activation without retroactive production, deterministic climate output, midnight execution
  order, four legacy formats, canonical binary and corruption/recovery.
- Power scene suite: 24 checks with real queued keyboard commands, stock debit, truthful HUD and
  bounds, remote/abandoned access rejection, F5/F9 atomic state and death recovery.
- Updated Shelter scene: 65 checks including schema 8 migration.
- Local headless source snapshot (Godot 4.8): 20 Shelter suites plus three Survival/Outbreak suites,
  1,842 checks, zero failures. Seven unavailable binary PNG assets were represented by temporary
  local-only placeholders; none included in this PR. Pinned Godot 4.7.2 CI runs with original assets.
- Graphical homologation on the user's GPU remains pending.

Next: H06c agricultural domain, followed by playable/save integration and H07 final homologation.
