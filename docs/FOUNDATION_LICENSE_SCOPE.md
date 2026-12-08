# Foundation — targeted license review

Base: 120a381326bf6b24bf2c70922736ea52ab8f1c28. The existing RC1 license inventory (run 48074283779, artifact 16172174112) was recovered and ZIP integrity checked. It covers 405 Rust crates and 62 npm entries. All have declarations/checksums. The 35 Rust records with no root-level notice candidate are listed below; this is not a finding of unlicensed code.

| Package | Version | Declared license |
|---|---|---|
| alloc-stdlib | 0.3.0 | BSD-3-Clause |
| block2 | 0.6.2 | MIT |
| dispatch2 | 0.3.1 | Zlib OR Apache-2.0 OR MIT |
| dlopen2 | 0.8.2 | MIT |
| dlopen2_derive | 0.4.3 | MIT |
| jni-sys-macros | 0.4.1 | MIT OR Apache-2.0 |
| libappindicator-sys | 0.10.0 | Apache-2.0 OR MIT |
| ndk | 0.9.0 | MIT OR Apache-2.0 |
| ndk-context | 0.1.1 | MIT OR Apache-2.0 |
| ndk-sys | 0.6.0+11769913 | MIT OR Apache-2.0 |
| objc2 | 0.6.5 | MIT |
| objc2-app-kit | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-cloud-kit | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-core-data | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-core-foundation | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-core-graphics | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-core-image | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-core-location | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-core-text | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-encode | 4.1.0 | MIT |
| objc2-exception-helper | 0.1.1 | Zlib OR Apache-2.0 OR MIT |
| objc2-foundation | 0.3.2 | MIT |
| objc2-io-surface | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-quartz-core | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-ui-kit | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-user-notifications | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| objc2-web-kit | 0.3.2 | Zlib OR Apache-2.0 OR MIT |
| r-efi | 5.3.0 | MIT OR Apache-2.0 OR LGPL-2.1-or-later |
| r-efi | 7.2.0 | MIT OR Apache-2.0 OR LGPL-2.1-or-later |
| selectors | 0.41.0 | MPL-2.0 |
| webview2-com | 0.39.1 | MIT |
| webview2-com-macros | 0.8.1 | MIT |
| webview2-com-sys | 0.39.1 | MIT |
| winapi-i686-pc-windows-gnu | 0.4.0 | MIT/Apache-2.0 |
| winapi-x86_64-pc-windows-gnu | 0.4.0 | MIT/Apache-2.0 |

New CI review: resolve actual selected release feature custom-protocol with locked Cargo metadata filtered for Linux GNU and Windows MSVC; traverse normal/build dependency edges, excluding dev-only edges. Validate lock membership and checksums. Inspect root notices, declared license file and nested candidates when no root match. Preserve original candidate bytes and hashes in CI evidence directories. Four fixture tests cover reachability, nested notices, path escape and incomplete graph. Review results pending. Scope is conservative dependency graph, not exact binary link manifest; target filtering and host build dependencies may differ from actual compilation. Missing files remain review items, not silently exempted. Candidate file names alone do not prove complete legal obligations. Rust/npm/Godot and native runtime redistribution review and production signing remain open; no license conclusion for legacy assets. No runtime changes, no release, no merge.
