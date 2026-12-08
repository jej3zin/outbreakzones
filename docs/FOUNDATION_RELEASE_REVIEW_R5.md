# Foundation R5 — distribution review and owner acceptance

R4 signature CI 48122625887: 18/18 tests passed with disposable keys; PR signature workflow 48122637513 passed. R3 exact head 43207d1e88c8ea6f8aa3ad3e58b4ae00e71a52a5 export push 48120812635 and PR 48120828052 passed; launcher push 48120812571 passed. R4 current native PR export and launcher still running at review. R3 artifact 16195646883 inspected: 1114 ZIP entries, CRC valid, Rust 277/246, npm 4, Godot 2. Five distinct MPL-2.0 packages on each platform: cssparser 0.38.0, cssparser-macros 0.7.1, dtoa-short 0.3.5, option-ext 0.2.0, selectors 0.41.0.

R5 prepares review ZIPs with per-target Rust notice mappings and exact npm/Godot notices; fetches original registry archives for every MPL-declared package and checks bytes against Cargo.lock. No extraction, no build or execution of downloaded source. Synthetic tests exercise copy and rejected hash. Review status remains false; must still inspect applicable obligations and actual shipped components, retain notices and arrange source availability. This is not a signed distribution, and the source archive is limited to the identified Rust MPL packages. No production key in CI.

## Start owner homologation now (DEV, not release)

Use matching R3 **push** artifacts (not PR merge artifacts):
- Linux game: https://github.com/jej3zin/outbreakzones/actions/runs/48120812635/artifacts/16195327176
- Linux launcher: https://github.com/jej3zin/outbreakzones/actions/runs/48120812571/artifacts/16196121613
- Windows game: https://github.com/jej3zin/outbreakzones/actions/runs/48120812635/artifacts/16195451970
- Windows launcher: https://github.com/jej3zin/outbreakzones/actions/runs/48120812571/artifacts/16195348430

Extract separately, verify SHA256SUMS.txt before execution; on Linux use an isolated XDG_DATA_HOME directory, install OzGame and PCK to com.outbreakzones.ozlauncher/versions/foundation inside it. chmod +x game and launcher. No overwrite of existing profile. Check movement, sprint, crouch, collision, depth/occlusion, zoom, clock, normal exit/restart, duplicate launcher, close protection, force-stop cancellation/confirmation. Record hardware/OS, revision, PASS/FAIL and errors. Windows graphical acceptance requires Windows runtime and isolated profile or VM; Linux cannot prove it. Compare exact final runtime and artifact bytes or repeat acceptance if changed. The signing tools do not alter game or launcher runtime. R5 CI pending.

Remaining blockers: final content review and acceptance of distribution obligations, local acceptance, final revision CI/merge approval, owner-controlled signature and publication. No merge or release. World remains paused.
