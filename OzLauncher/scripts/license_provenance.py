"""Recover original license evidence from locked crates and their recorded VCS revision.

No execution of downloaded code, archive extraction, or automatic legal clearance.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import tarfile
import tomllib
from urllib.error import HTTPError
from urllib.parse import quote, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

PENDING = {
    "alloc-stdlib": "0.3.0", "dlopen2": "0.8.2", "dlopen2_derive": "0.4.3",
    "libappindicator-sys": "0.10.0", "selectors": "0.41.0",
    "webview2-com": "0.39.1", "webview2-com-macros": "0.8.1",
    "webview2-com-sys": "0.39.1",
}
REGISTRY = "registry+https://github.com/rust-lang/crates.io-index"
# Reviewed exception: exact locked archive, recorded clean revision and path.
# This is not a general repository-name guess or a license clearance.
REVIEWED_REPOS = {
    ("libappindicator-sys", "0.10.0", "0b76d3d67eb285f611b14654cd097f52eb7e83acc2b59913147f8ac695b61149",
     "d9cfa26a20f9f1f91869d0253acd7d5adeda9999", "sys"): "tauri-apps/libappindicator-rs",
}
NAMES = ("LICENSE", "LICENSE-MIT", "LICENSE-APACHE", "LICENSE.md", "LICENSE.txt",
         "COPYING", "LICENSE-BSD", "LICENSE-MPL", "NOTICE", "COPYRIGHT")
ARCHIVE_LIMIT = 32 * 1024 * 1024
TEXT_LIMIT = 1024 * 1024

class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def download(url, limit):
    parsed = urlsplit(url)
    if parsed.scheme != "https" or parsed.netloc not in ("static.crates.io", "raw.githubusercontent.com"):
        raise ValueError("Unexpected download host")
    request = Request(url, headers={"User-Agent": "OutbreakZones-license-evidence/1"})
    try:
        with build_opener(NoRedirect()).open(request, timeout=12) as response:
            payload = response.read(limit + 1)
    except HTTPError as e:
        if e.code == 404:
            return None
        raise
    if len(payload) > limit:
        raise ValueError("Download exceeds evidence limit")
    return payload

def safe_repo(value):
    if not isinstance(value, str):
        return None
    m = re.fullmatch(r"https://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+?)(?:\.git)?/?", value)
    if not m or any(x in (".", "..") for x in m.groups()):
        return None
    return "/".join(m.groups())

def parse_archive(payload, name, version):
    prefix = f"{name}-{version}/"
    wanted = {"Cargo.toml", ".cargo_vcs_info.json"}
    found = {}
    with tarfile.open(fileobj=io.BytesIO(payload), mode="r:gz") as archive:
        count = 0
        for entry in archive:
            count += 1
            if count > 50000:
                raise ValueError("Too many archive entries")
            if not entry.name.startswith(prefix):
                continue
            path = entry.name[len(prefix):]
            if path not in wanted:
                continue
            if path in found or not entry.isfile() or entry.size > TEXT_LIMIT:
                raise ValueError("Invalid crate metadata member")
            found[path] = archive.extractfile(entry).read()
    if "Cargo.toml" not in found:
        raise ValueError("Crate manifest missing")
    manifest = tomllib.loads(found["Cargo.toml"].decode("utf-8"))["package"]
    if (manifest["name"], manifest["version"]) != (name, version):
        raise ValueError("Crate identity mismatch")
    vcs = json.loads(found[".cargo_vcs_info.json"]) if ".cargo_vcs_info.json" in found else {}
    return manifest, vcs

def upstream_paths(vcs):
    git = vcs.get("git", {})
    sha = git.get("sha1")
    if git.get("dirty") or not isinstance(sha, str) or not re.fullmatch(r"[a-f0-9]{40}", sha):
        return None, []
    path = vcs.get("path_in_vcs", "")
    if not isinstance(path, str) or "\\" in path or path.startswith("/"):
        return None, []
    parts = PurePosixPath(path).parts
    if len(parts) > 8 or any(p == ".." or not re.fullmatch(r"[A-Za-z0-9_.-]+", p) for p in parts):
        return None, []
    paths = []
    for size in range(len(parts), -1, -1):
        parent = parts[:size]
        for filename in NAMES:
            paths.append("/".join((*parent, filename)))
    return sha, paths

def collect(lock, output, fetch=download):
    output.mkdir(parents=True, exist_ok=False)
    records, cache = [], {}
    for name, version in sorted(PENDING.items()):
        key = (name, version, REGISTRY)
        expected = lock.get(key, {}).get("checksum", "")
        if not re.fullmatch(r"[a-f0-9]{64}", expected):
            raise ValueError(f"Locked checksum missing: {name}")
        crate_url = f"https://static.crates.io/crates/{name}/{name}-{version}.crate"
        archive = fetch(crate_url, ARCHIVE_LIMIT)
        if archive is None or hashlib.sha256(archive).hexdigest() != expected:
            raise ValueError(f"Locked archive checksum mismatch: {name}")
        manifest, vcs = parse_archive(archive, name, version)
        repo = safe_repo(manifest.get("repository"))
        commit, paths = upstream_paths(vcs)
        item = {"name": name, "version": version, "crate_sha256": expected,
                "crate_url": crate_url, "declared_license": manifest.get("license"),
                "repository": manifest.get("repository"), "vcs": vcs,
                "candidate_texts": [], "review_errors": []}
        # A missing repository field can only use a reviewed exact tuple.
        # Verify the upstream package identity before collecting any notices.
        if not repo and not manifest.get("repository") and commit:
            candidate = REVIEWED_REPOS.get((name, version, expected, commit, vcs.get("path_in_vcs", "")))
            if candidate:
                upstream_path = "/".join(filter(None, (vcs.get("path_in_vcs", ""), "Cargo.toml")))
                url = f"https://raw.githubusercontent.com/{candidate}/{commit}/{quote(upstream_path, safe='/')}"
                try:
                    raw = fetch(url, TEXT_LIMIT)
                    upstream = tomllib.loads(raw.decode("utf-8"))["package"] if raw else {}
                    if (upstream.get("name"), upstream.get("version"), upstream.get("license")) == (name, version, manifest.get("license")):
                        repo = candidate
                        item["repository_resolution"] = {"method": "reviewed_exact_tuple", "repository": candidate,
                                                         "manifest_url": url, "manifest_sha256": hashlib.sha256(raw).hexdigest()}
                    else:
                        item["review_errors"].append({"url": url, "error": "UpstreamIdentityMismatch"})
                except (OSError, ValueError, KeyError, TypeError, AttributeError) as e:
                    item["review_errors"].append({"url": url, "error": type(e).__name__})
        if repo and commit:
            for path in paths:
                url = f"https://raw.githubusercontent.com/{repo}/{commit}/{quote(path, safe='/')}"
                try:
                    if url not in cache:
                        cache[url] = fetch(url, TEXT_LIMIT)
                    payload = cache[url]
                except (OSError, ValueError) as e:
                    item["review_errors"].append({"url": url, "error": type(e).__name__})
                    continue
                if not payload:
                    continue
                evidence = f"{name}-{version}-{len(item['candidate_texts']):02d}.txt"
                (output / evidence).write_bytes(payload)
                item["candidate_texts"].append({"url": url, "path": path, "evidence": evidence,
                                                "sha256": hashlib.sha256(payload).hexdigest(),
                                                "size": len(payload)})
            item["status"] = "candidate_found_review_required" if item["candidate_texts"] else "unresolved"
        else:
            item["status"] = "missing_supported_clean_vcs_provenance"
        records.append(item)
        print("OZ_LICENSE_PROVENANCE", name, item["status"], len(item["candidate_texts"]))
    report = {"schema": 1, "scope": "exact locked crate archives and recorded Git revisions; candidate evidence only",
              "packages": records,
              "summary": {"archives_verified": len(records),
                          "with_upstream_candidates": sum(bool(x["candidate_texts"]) for x in records),
                          "without_upstream_candidates": sum(not x["candidate_texts"] for x in records),
                          "packages_with_fetch_errors": sum(bool(x["review_errors"]) for x in records)}}
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("OZ_LICENSE_PROVENANCE_SUMMARY", json.dumps(report["summary"], sort_keys=True))
    return report

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lock", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    records = tomllib.loads(args.lock.read_text(encoding="utf-8"))["package"]
    lock = {(p["name"], p["version"], p.get("source")): p for p in records}
    collect(lock, args.output)

if __name__ == "__main__":
    main()
