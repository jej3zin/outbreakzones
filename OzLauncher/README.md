# OzLauncher — Foundation F07

Independent Tauri 2 / Rust / React / TypeScript application. Development-only native launch contract, no HTTP server or shell plugin. No dependency on Legacy, NEXUS or network at runtime.

## Local setup
After reviewing and authorizing dependencies, install the candidate Node/Rust toolchain and native Tauri prerequisites (https://v2.tauri.app/start/prerequisites/). From OzLauncher: `npm install --package-lock-only --ignore-scripts`, `npm ci`, `npm run build`, `npm run tauri dev`. These may require network. Exact direct versions are candidates, transitive lockfiles generated in CI are not yet committed. Verify security/licences and commit lockfiles before homologation. Bundle disabled; no release or installer.

The UI shows the fixed executable path under the OS-specific Tauri app data directory: versions/foundation/OzGame (Linux) or OzGame.exe (Windows). Copy a trusted, compatible exported Godot development build with its required accompanying files into that directory only after F03 export templates are validated. On Linux set executable permission. No exported binary exists in this PR. Do not copy or run Legacy. Presence of a regular file is **not** an integrity guarantee; production launch must require signed manifest/hash verification. Local directory is a developer trust boundary, not security against another same-user process or file substitution.

## Scope and process rules
- Frontend uses only game_status, start_game, force_stop_game; no arbitrary executable path or shell arguments, only main window. Backend resolves fixed path, rejects symlinks in version subtree and canonical path outside expected location. No network API.
- One child per launcher instance guarded by mutex; polling observes exit and PID. Duplicate launch rejected. Normal exit by closing OzGame; forced termination requires explicit UI confirmation, does not guarantee save preservation. Window close blocked while child runs; no global single-instance lock, process-tree supervision or crash reattachment yet. Abrupt launcher exit may leave the game running independently. Do not call this a production installer.
- Status and errors are displayed; process stdio discarded to avoid pipe blockage (structured logs pending). No telemetry.
- Tests use a controlled test-binary child, not a real OzGame export. CI builds React and Rust on Linux/Windows; no GUI smoke or packaging until validated. Placeholder visual/icon only; no final art.
- Future tasks: signed manifest, staged install/repair, lockfiles, singleton/locking, graceful shutdown protocol, logs, SQLite settings, real Godot export integration and smoke.
- Issue #8, dependent on F03 (#4/PR #10) and F04 (#5/PR #11). Branch independent from game code; no merged dependencies claimed.
