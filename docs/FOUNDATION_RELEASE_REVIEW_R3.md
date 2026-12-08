# Foundation — R3 npm and Godot notice review

R2 7ad1c375: both license workflows passed (48119057271, 48119073966). Actual log OZ_RUST_NOTICE_REVIEW confirms 277 Linux and 246 Windows dependencies with text candidates, zero incomplete scans or missing texts in consolidation; one MPL reference-only entry per target. No legal clearance implied.

R3 collects all non-dev npm lock packages (currently @tauri-apps/api 2.13.0, react and react-dom 19.3.1, scheduler 0.28.0), validates SHA-512 archive integrity and exact manifest identity, retains notice bytes, does not extract archives or execute install scripts. Tests reject wrong integrity, identity, unsafe paths and missing notices. Build-time tooling is not automatically classified as shipped, and generated bundle license banners/embedded helper code still require review.

Godot 4.7.2-stable source commit ed1daf0bf001b61586d9930840f2f1394092c079; LICENSE.txt blob 0e3ba08d6b2e8cf435241829c96f10b74e4356fe, COPYRIGHT.txt blob 758917ae4c861384e9596e2271534a4534859d87. Collect exact bytes, verify Git blob identity, record SHA-256. The source copyright inventory is conservative, not a binary-specific mapping. Runtime dependencies supplied by the OS (WebKitGTK 4.1/WebView2) must be distinguished from bundled libraries. No third-party runtime installer in Foundation.

Remaining: review collected text/obligations and actual binary/package contents, include notices and corresponding MPL source with final packages, production signature using owner-controlled key, local acceptance, merge. CI for R3 pending. No change to runtime, no publish, no World advancement.
