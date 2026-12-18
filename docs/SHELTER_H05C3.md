# Shelter H05c3 — Structural reinforcement (DEV)

## Playable action
Use **U** over an existing barricade, wall or gate while awake and physically inside its claimed base.
The actual player position, ground floor, reach, clear line, live ownership and pack are revalidated
through the same trusted command queue. Claiming or selecting a remote base does not grant access.
A cyan cursor denotes a reinforcement. Existing collision and gate-open state remain unchanged.
The DEV status label is sized to fit above the location footer in the 640x360 internal viewport.

## Provisional balancing
A structure accepts one reinforcement. Barricade: 2 scrap; wall: 2 stone + 1 scrap;
gate: 1 wood + 2 scrap. Debit the exact player pack only after validating the action.
Reinforcement reduces direct impact damage by up to 25% (round resulting damage up).
It does not raise HP, heal an existing wound, eliminate successful hits or alter environmental
wear. Repairs and the resource-funded daily maintenance use the same original HP authority.
Destruction removes the reinforcement; rebuilding requires the regular recipe and starts
unreinforced. No free materials or automatic repairs are added. This is not final difficulty.

## Checkpoint
Schema 8 wraps schema 7 and a sorted unique, bounded array of reinforced ground cells.
No duplicate HP, kind, gate state, inventory, or territorial authority. All rows must refer to
existing structures within a claimed or abandoned territorial identity. Immutable binary generations
use explicit fixed-width x/y records and the existing digest, generation and recovery policy.
Schema 5/6/7 readers migrate to empty reinforcement data. F5 writes schema 8 explicitly and
F9 restores all domains together. No legacy file rewriting or silent downgrade.

## Testing
- Dedicated reinforcement fixture: 82 checks, including genuine infected AI structural attacks,
  exact material costs, no healing, normal wear, destruction/rebuild, remote and abandoned access,
  canonical restore, legacy reads, invalid binary rows and immutable generation recovery.
- Updated Shelter scene fixture: 63 checks, including queued U, cyan cursor state, F5/F9,
  corrupt reinforcement rejection and HUD bounds.
- Local Godot 4.8 headless source-snapshot regressions: original seven PNG assets are unavailable
  through the text connector, so local tests use temporary test-only placeholders. All committed
  source files were verified against the parent Git blob SHAs; no temporary images are committed.
- The pinned Godot 4.7.2 CI runs against original repository assets. Graphical validation on the
  user's GPU remains separate.

Next: H06 energy and agriculture; H07 final Shelter homologation.
