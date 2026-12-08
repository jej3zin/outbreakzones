# Foundation audit — Launcher R2

Date: 08/12/2026. Baseline launcher 52814bb3f05d69829ae15e42b210e6a1144419fd; game ebcf7d2b18ac5ba7ee47fd204db7fb1f621f6761. Owner reported 8/8 launcher + 13/13 integrated checks on EndeavourOS. This is manual evidence, not local logs or performance measurements. Preserve tested artifact and original PR #14 head.

## Findings from source review

| ID | Severity | Finding | Disposition |
|---|---|---|---|
| R2-01 | P1 | Executable presence is accepted without required OzGame.pck; empty file and missing Unix execute bits not rejected. | Patch and regression tests in this PR. Presence still not proof of integrity. |
| R2-02 | P1 | Stop confirmation not bound to a particular execution. An old confirmation can affect a later game process. | Bind to session-monotonic run ID in Rust and React; reject stale confirmation; tests. |
| R2-03 | P1 | CI resolves new transitive dependencies every run (lockfiles present only in artifacts). R1 failure demonstrates compatibility risk. | Retrieve reviewed package-lock.json and Cargo.lock from validated artifact, commit them, change CI to npm ci/cargo --locked without regeneration. Pending. |
| R2-04 | P1 | No signed release manifest or executable/pack hash verification by launcher. | DEV only, no official distribution. Separate release gate; do not equate file presence or CI SHA256 with authentication. |
| R2-05 | P1 | One child per instance; a second launcher or abnormal launcher termination may leave independent game processes. | Global process ownership/locking and crash recovery design pending. Do not claim global singleton. |
| R2-06 | P2 | Process stdout/stderr discarded, reducing incident diagnostics. | Structured bounded logs and retention policy pending. |
| R2-07 | P2 | Close prevented while child active but graphical close/force-stop confirmation behavior not covered in owner checklist. | Local regression after CI, only scenario without saves. |
| R2-08 | P1 | CVE/license review of resolved dependencies not performed. | Lockfiles and reproducible scan required; do not infer safety from compilation. |

## Validation scope
Added checks for missing/empty PCK, Unix execute permission, linked pack, stale run token after restart. Existing process tests still run; these are fixture processes, not real game launch. CI results pending. No change to actual Godot build or previously tested launcher artifact. No new dependencies, release or merge.

## Consolidation order
1. Audit fixes, reproducible lockfiles and dependency/security review.
2. Consolidated candidate tree covering toolchain #10, core #11, movement #12, depth #13, launcher #14, export #15 and audit increment. Preserve Legacy tree.
3. Cross-platform build/CI, local lifecycle tests (including cancellation/forced stop), quantitative performance and Windows graphical check.
4. Owner homologation, merge in dependency order, post-merge validation. No automatic release. Legacy full baseline and administrative protection remain independent outstanding items.
