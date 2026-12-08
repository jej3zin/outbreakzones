# Release distribution policy (owner approved 2026-12-08)

Every public release must include OzGame and OzLauncher for Linux and Windows x86_64. Source archives alone are not a homologated release.

Required gates:
- Build both applications from the exact release revision using locked toolchains.
- Run existing core, native export, graphics, lifecycle, launcher and signature contract checks; reject failed, skipped or cancelled required jobs.
- Package game executable with its PCK, and launcher with its required runtime instructions. Generate SHA-256 checksums and verify downloaded packages.
- Validate native runtime on each target; do not confuse cross-compilation with runtime validation.
- Publish only after all mandatory checks pass, using a draft release until assets are attached and verified. Restrict release write permission to the publication job.
- Preserve existing tags and release assets; do not silently replace binaries or move tags.
- Production signing and third-party notices remain subject to the existing Foundation release boundary. Checksums are not signatures.

## Existing release v0.1.0
The published release has no attached application assets. Existing CI uploads developer artifacts with a 14-day retention period, not release assets. Repair must build from the exact v0.1.0 tag and verify the gates above; if the tagged source cannot satisfy them, issue a new corrective version rather than retagging.

## Implementation acceptance
Four independently downloadable packages (game and launcher on Linux and Windows), checksums, exact revision provenance, no publication after failed validation, and an explicit recovery procedure. Portable packages are acceptable as an initial distribution format only with documented native dependencies; installers require separate validation.

## Production configuration and recovery
Create the protected GitHub environment production-release, restrict deployment to release tags, and configure owner review if supported. Set OZ_RELEASE_APPROVED_SHA only to the full exact validated tag commit. Set OZ_DISTRIBUTION_CLEARED_SHA to that same commit only after documented license obligations, actual target runtime acceptance and production signing policy are satisfied. The variables are manual attestations, not automatic proof of these conditions. Do not set them for the PR merge-test revision. Existing public releases are deliberately rejected by this workflow. A failed draft upload may leave partial assets; inspect and clean only the draft with owner authorization before retrying. Never move v0.1.0. A corrective v0.1.1 tag requires synchronized product versions and validation of the final revision. No production signing or license clearance is claimed by CI.
