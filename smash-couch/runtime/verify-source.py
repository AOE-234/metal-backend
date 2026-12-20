#!/usr/bin/env python3
"""Compare a reconstructed Ryubing source folder with a published record."""

import argparse
import hashlib
import json
from pathlib import Path


def read_manifest(path: Path) -> dict[str, str]:
    record = json.loads(path.read_text(encoding="utf-8"))
    if record.get("format") == "smash-couch-public-test-script-v1":
        if path.name != "PUBLIC-SOURCE.json":
            raise ValueError("Use PUBLIC-SOURCE.json for the portable test script.")
        files = read_manifest(path.with_name("SOURCE-MANIFEST.json"))
        script = "tests/couch-window/build-and-run.sh"
        if script not in files or tree_hash(files) != record["original_tree_sha256"]:
            raise ValueError("The original source record does not match this public copy.")
        files[script] = record["test_script_sha256"]
    elif record.get("format") == "smash-couch-59-delta-v1":
        base = Path(__file__).with_name("r21") / "SOURCE-MANIFEST.json"
        files = read_manifest(base)
        if tree_hash(files) != record["base_source_tree_sha256"]:
            raise ValueError("The r21 source record does not match this version.")
        files.update(record["changed_files"])
    else:
        files = record["files"]
    if len(files) != record.get("source_file_count", len(files)):
        raise ValueError("The source record has the wrong number of files.")
    if tree_hash(files) != record["source_tree_sha256"]:
        raise ValueError("The source record does not match its checksum.")
    return files


def tree_hash(files: dict[str, str]) -> str:
    tree = hashlib.sha256()
    for name, digest in sorted(files.items()):
        tree.update(name.encode() + b"\0" + bytes.fromhex(digest) + b"\n")
    return tree.hexdigest()


def file_hash(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def compare(manifest: Path, source: Path) -> None:
    expected = read_manifest(manifest)
    root = source.resolve(strict=True)
    if not root.is_dir():
        raise ValueError("Choose an unpacked source folder.")
    actual: dict[str, str] = {}
    for path in root.rglob("*"):
        rel = path.relative_to(root)
        if any(part in {".git", "bin", "obj"} for part in rel.parts):
            continue
        if path.is_symlink():
            raise ValueError(f"Unexpected link in the source folder at {rel.as_posix()}")
        if path.is_file():
            actual[rel.as_posix()] = file_hash(path)
        elif not path.is_dir():
            raise ValueError(f"Unexpected item at {rel.as_posix()}")
    missing = sorted(expected.keys() - actual.keys())
    extra = sorted(actual.keys() - expected.keys())
    changed = sorted(p for p in actual.keys() & expected.keys() if actual[p] != expected[p])
    if missing or extra or changed:
        print(json.dumps({"missing": missing, "extra": extra, "changed": changed}))
        raise SystemExit("This folder does not match the selected version.")
    digest = tree_hash(actual)
    if digest != tree_hash(expected):
        raise ValueError("The source folder does not match its checksum.")
    print(json.dumps({"source_match": True, "files": len(actual), "tree_sha256": digest}))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path, help="Source record for this version")
    parser.add_argument("source", type=Path, help="Folder containing Ryujinx.sln")
    args = parser.parse_args()
    try:
        compare(args.manifest, args.source)
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
        parser.exit(1, f"Could not check the source folder. {exc}\n")


if __name__ == "__main__":
    main()
