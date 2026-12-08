# Foundation RC2 — consolidated validation candidate

08/12/2026. New isolated branch foundation/rc2, draft candidate for main. Ancestor a7283435edaed0d285460875e6e5d91676e504fd contains RC1 #20 and stacked #21–25. No existing branch has been moved, main remains 3335910a467f02ed59977e8b3873f869536fa481. Legacy tree 2e9eb5d0cea139022b13a4c1aa01fd2d31e9d6f6 unchanged. npm lock acf02841463648af4c412ef92e7134d7f52e2b28 and Cargo lock 2dcad1ad43f41a5a7b33e041ef5c1e28c621970e preserved. This commit changes workflow triggers and evidence documentation only.

## Evidence inherited (not new RC2 validation)
- RC1: 12/12 workflows PASS on original commit; native Linux/Windows launcher, Godot exports and headless smoke.
- #21: 140 real headless cycles approved (60 Linux / 80 Windows), 7 forced stops. Same-revision downstream export gate approved on PR. Linux headless 1800 frames requested, 30.29 s, sampled RSS peak 77.11 MiB, mean CPU 1.4% of one core.
- #22: both graphics/soak jobs passed with Dummy audio and Xvfb/llvmpipe, FHD window, 640x360 internal viewport, cap 60, VSync off. Mean FPS ~60, p95 16.705/16.746 ms, 1% low 58.89/58.75, no >=100 ms stalls; 301 s soak, peak sampled RSS 252.52/252.95 MiB, median growth +1.75/+2.00 MiB. Both Windows downstream jobs passed. Both overall export runs later cancelled during Linux downstream, so do not count entire #22 pipeline as PASS. RC2 reruns complete gate.
- #23: target license graph 277 Linux, 246 Windows; 8 distinct unresolved notice candidates, all declarations present.
- #24: 8/8 original crate archive checksums verified, 6 upstream candidate notice texts recovered, 2 unresolved (libappindicator-sys, selectors). Candidate text review and npm/Godot/native runtime obligations remain open.
- #25: 14/14 signature proof tests on both push 48095323527 and PR 48095371420, total 28 test executions, all PASS. Test-only Ed25519/OpenSSL, not runtime integration or production key.

## RC2 required gates
Run structure, toolchain, core, native export + graphical benchmark/soak + same-run real lifecycle, locked launcher builds, license review, signature proof. All seven workflow families are explicitly enabled for the RC2 push and PR to main; no historical artifact IDs. A cancelled run remains incomplete, not a pass. Check exact head and merge tree before accepting evidence.
 
## Local acceptance after CI
Use matching RC2 artifacts; preserve previous binaries and use a clean DEV location or back up prior foundation installation. Verify hashes before running. Linux graphical game/launcher: ordinary start/exit/restart, duplicate instance, stop cancellation/confirmation, close protection, recovery marker and logs. Test 3 FHD idle benchmark repeats, record renderer/adapter, frame time p95/p99, 1% low and settings; measure RAM/CPU and GPU/VRAM on actual hardware. Windows graphical runtime still pending. Longer sessions and world scenarios require additional testing. No actual save data.
 
## Release boundary and decisions
This is a source integration candidate, not public release or production installation. Review remaining notices, legal obligations, chrono maintenance warning, legacy baseline, administrative branch protections, runtime signing/trust root, rollback persistence, atomic installation and platform validation. The Ed25519 proof does not secure already-downloaded DEV builds. Owner must approve production signing policy and merge. No official key/tag/release, no main merge. Can continue World development in an isolated branch after Foundation technical baseline while retaining release gates. Do not merge stacked PRs independently on top of RC2 without reconciling ancestry.
