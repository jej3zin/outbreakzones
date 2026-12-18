# Shelter H05c2 — Playable territorial maintenance (DEV)

## Runtime
The Shelter opt-in preview attaches exactly one maintenance instance after the Survival session
and authoritative structure/territory adapters are ready. The instance uses the actual live pack.
The scheduler invokes its daily operation instead of ordinary wear, exactly once at the day boundary.
Other profiles retain their previous behavior. A paused session cannot advance upkeep. A foreign
Survival session or a bare active simulation tick cannot advance the maintenance-enabled clock.
The session cannot replace supplies after attachment; restore stages an independent complete session.

## DEV controls
While physically inside a claimed base and awake, use **7** to cycle the selected item, **8** to
deposit one unit, and **9** to withdraw one unit. The HUD reports the selected local stock quantity.
The commands use the existing bounded queue and run after the authoritative player position sample.
Items include wood, stone, scrap, food, water, bandage and cloth. Selection is presentation only;
it resets to wood when a save is loaded. Abandoned or remote territory cannot transfer supplies.
B/N and construction/repair commands retain their prior behavior. Abandoned bases still wear
faster; automatic repairs consume their own base stock only when claimed. The H05c1 balance remains provisional.

## Persistence
Schema 7 wraps canonical schema 6 and maintenance schema 1; fixed-size bounded item rows and
SHA-256 digest, no Variant deserialization or implicit inventory minting. Readers accept legacy
schema 5 and 6, which migrate with empty stock on the saved game day. F5 explicitly appends an
immutable generation in the same isolated Shelter profile. F9 atomically replaces all validated
domains together. Old readers refuse newer generations; corruption recovery follows the existing
store policy. No rewrite or downgrade.

## Verification
- New maintenance checkpoint fixture: 52 checks, including midnight, pause, actual resource
  conservation, schema 5/6 migration, exact binary roundtrip, malformed rows and disk recovery.
- Updated Shelter scene fixture: 52 checks, including queued commands, HUD, pack/stock restoration,
  rejected corrupt state, death and F5/F9.
- Local headless regressions run with Godot 4.8 and a source snapshot; the seven original PNG
  resources could not be materialized by the text connector, so temporary test-only icon
  placeholders were used locally. No image or placeholder is included in this PR. Pinned CI
  tests the original repository assets and Godot 4.7.2.
- Full graphical/user-hardware homologation remains pending.

## Follow-up
Structural reinforcement/upgrades are a distinct next increment. Energy and agriculture are not
part of this change.
