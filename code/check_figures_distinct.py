"""Assert that every exported figure is a distinct image.

Why this exists
---------------
Stata's `graph export "f.png"` with no `name()` exports *the current graph*.
If the graph a block intended to build never came into existence, the export
still returns rc=0 and silently writes whatever graph was last in memory under
the new filename. Verified 2026-09-09: a bare export after a failed build wrote
a byte-identical copy of the previous figure (rc=0), while the same export with
`name()` failed loudly with rc=693.

That failure mode put the wrong image under four Supplementary Figure captions
in the 2026-09-08 build (S4/S5 identical, S8/S10/S12 identical) and nothing in
the pipeline noticed, because `run.do` exited clean.

Two byte-identical PNGs under two different figure names is therefore treated
as a build failure, not a curiosity.

Usage
-----
    python code/check_figures_distinct.py
    python code/check_figures_distinct.py --root . --json report.json

Exit status is 0 when every figure is distinct, 1 otherwise.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from collections import defaultdict
from pathlib import Path

# Directories scanned for exported figures, relative to the package root.
FIGURE_DIRS = (
    Path("results") / "main" / "figures",
    Path("results") / "si" / "figures",
)

IMAGE_SUFFIXES = {".png", ".tif", ".tiff", ".eps", ".pdf"}


def digest(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def collect(root: Path) -> dict[str, list[Path]]:
    """Map each image digest to the figure files carrying it."""
    by_digest: dict[str, list[Path]] = defaultdict(list)
    for rel_dir in FIGURE_DIRS:
        directory = root / rel_dir
        if not directory.is_dir():
            continue
        for path in sorted(directory.iterdir()):
            if path.is_file() and path.suffix.lower() in IMAGE_SUFFIXES:
                by_digest[digest(path)].append(path.relative_to(root))
    return by_digest


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--root",
        default=Path(__file__).resolve().parent.parent,
        type=Path,
        help="Replication package root (default: parent of this script's directory)",
    )
    parser.add_argument("--json", type=Path, help="Optional path for a machine-readable report")
    args = parser.parse_args(argv)

    root = args.root.resolve()
    by_digest = collect(root)

    if not by_digest:
        print(f"FAIL: no figures found under {root}. Checked: "
              + ", ".join(str(d) for d in FIGURE_DIRS))
        return 1

    total = sum(len(paths) for paths in by_digest.values())
    collisions = {d: paths for d, paths in by_digest.items() if len(paths) > 1}

    if args.json:
        args.json.write_text(
            json.dumps(
                {
                    "root": str(root),
                    "figures_checked": total,
                    "distinct_images": len(by_digest),
                    "collisions": [
                        {"sha256": d, "files": [str(p) for p in paths]}
                        for d, paths in sorted(collisions.items())
                    ],
                },
                indent=2,
            ),
            encoding="utf-8",
        )

    if not collisions:
        print(f"PASS: {total} figures, {len(by_digest)} distinct images.")
        return 0

    affected = sum(len(paths) for paths in collisions.values())
    print(f"FAIL: {total} figures but only {len(by_digest)} distinct images.")
    print(f"      {affected} files share an image with another figure.\n")
    for d, paths in sorted(collisions.items(), key=lambda kv: str(kv[1][0])):
        print(f"  sha256 {d[:16]} shared by {len(paths)} files:")
        for path in paths:
            print(f"      {path.as_posix()}")
        print()
    print("Each group above is one graph exported under several names. The usual")
    print("cause is a graph build that failed while `graph export` still wrote the")
    print("previous graph. Give the graph an explicit name() and export with")
    print("name(), so a missing graph fails loudly instead of exporting the wrong one.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
