# Foundation RC1 — consolidated candidate

08/12/2026. Isolated branch foundation/rc1, not merged into main, not an official release. Inputs: #10 toolchain 4dd436e2e3fc6fe1c7e487d0fe0230549bc54b01; #15 game/export (includes #11–13) ebcf7d2b18ac5ba7ee47fd204db7fb1f621f6761; #19 launcher R5 (includes #14, #16–18) 47a2e34e8dd85c2f72ae8ceb16b9e74db80aae6d. All derived from main 3335910a467f02ed59977e8b3873f869536fa481. Compared changed file/blob sets against main: no divergent overlapping paths between three inputs. All preserve Legacy tree 2e9eb5d0cea139022b13a4c1aa01fd2d31e9d6f6. Integration commit records all input histories as parents. No other branch moved.

## Corrections on consolidated tree
- R4 Windows run 48073167602 job 147501105714: log_is_bounded FAILED, OS error 5 PermissionDenied; 10 passed, 1 failed, 1 ignored. Append-only Windows file handle could not truncate. Open writable without truncation, truncate only above limit, explicitly seek to end before writing. Existing log limit regression must pass on both OS. Local cooperative lock still required; no hostile concurrent writers supported.
- Synchronize toolchain manifest with Tauri 2.13.0, build 2.8.0 and committed lockfiles; Python minimum 3.11 for tomllib.
- Enable export and license inventory workflows on RC branch and main. Preserve tests and assets.
- R5 license evidence run 48073652386, job 147502790267: npm 62/62 and Rust 405/405 metadata, no missing license declarations or checksums; 370 Rust entries with located license/notice files, 35 without detected notice file. Direct chrono dependent: serde_with 3.25.0. These results are inventory, not legal clearance.

## Acceptance gates
1. Structure and immutable Legacy; toolchain preflight; Godot clock/movement/depth; Linux export smoke and Windows cross-export; launcher locked frontend/native builds, R2/R4 regression, 20 fixture cycles, manifest tests, license inventory. All rerun on consolidated candidate.
2. Download artifacts only from successful candidate runs, match full commit; manual Linux installation/graphical integration, ordinary exit, duplicate instance, forced stop confirmation/cancel, close prevention, marker recovery; repeated real-game cycles and measured frame time/memory. Do not use actual saves; don't start older launcher in parallel. Windows real runtime/graphical validation still outstanding.
3. Review remaining dependency warnings, actual license obligations/notices, public release trust root/signatures; legacy baseline and administrative branch protection independent outstanding. RC1 is DEV, checksum not publisher authentication. No claim of bit-for-bit reproducible binaries or full security.
4. Only after owner approval and gates: integrate to main, post-merge CI and validation. Do not merge stacked PRs independently on top of this integration without reconciling histories. No tag or release created.

Previously validated R1 launcher and game binaries remain unchanged. New candidate not yet validated.
