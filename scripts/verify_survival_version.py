"""Reject inconsistent Survival metadata and mismatched release tags."""
import os
from pathlib import Path

from verify_world_version import versions

def validate(values, ref_type, ref_name):
    if len(values) != 7 or set(values) != {"0.4.0"}:
        raise ValueError(f"Survival candidate version mismatch: {values}")
    if ref_type == "tag" and ref_name != "v0.4.0":
        raise ValueError("Survival candidate may only publish the exact v0.4.0 tag")

def main():
    values = versions(Path(__file__).resolve().parents[1])
    validate(values, os.environ.get("GITHUB_REF_TYPE"), os.environ.get("GITHUB_REF_NAME"))
    print("OZ_SURVIVAL_VERSION_PASS", values[0])

if __name__ == "__main__":
    main()
