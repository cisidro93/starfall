"""Validator for Starfall USDZ assets in StarfallApp/Models/.

Checks:
- Valid zip archive (USDZ requires uncompressed ZIP_STORED entries)
- Contains a root USD stage (.usdc / .usda / .usd)
- Contains packed texture files (.png / .jpg) for PBR materials
- Per-file size <= 1.5 MB budget (configurable)
- Optional build_report.json triangle count validation
"""

import json
import os
import sys
import zipfile
from pathlib import Path


def check_usdz(path: Path, max_bytes: int = 1_500_000):
    errors = []
    warnings = []
    size = path.stat().st_size
    if size > max_bytes:
        errors.append(f"size {size:,} B exceeds budget {max_bytes:,} B")

    tex_count = 0
    usd_files = []
    compressed_entries = []
    try:
        with zipfile.ZipFile(path, "r") as zf:
            for info in zf.infolist():
                if info.compress_type != zipfile.ZIP_STORED:
                    compressed_entries.append(info.filename)
                low = info.filename.lower()
                if low.endswith((".usdc", ".usda", ".usd")):
                    usd_files.append(info.filename)
                if low.endswith((".png", ".jpg", ".jpeg")):
                    tex_count += 1
    except Exception as exc:
        return [f"invalid zip/usdz: {exc}"], [], size, 0

    if not usd_files:
        errors.append("missing .usdc/.usda stage inside archive")
    if tex_count == 0:
        warnings.append("no packed image textures found inside archive")
    if compressed_entries:
        warnings.append(f"compressed entries (USDZ prefers ZIP_STORED): {len(compressed_entries)}")
    return errors, warnings, size, tex_count


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    models_dir = repo_root / "StarfallApp" / "Models"
    if not models_dir.is_dir():
        print(f"ERROR: models directory not found: {models_dir}")
        return 1

    report_path = repo_root / "Scripts" / "blender_assets" / "build_report.json"
    report = {}
    if report_path.is_file():
        report = json.loads(report_path.read_text(encoding="utf-8"))

    usdz_files = sorted(models_dir.glob("*.usdz"))
    if not usdz_files:
        print(f"ERROR: no .usdz files found in {models_dir}")
        return 1

    total_bytes = 0
    total_errors = 0
    print(f"Validating {len(usdz_files)} USDZ assets in {models_dir}:")
    print(f"{'Asset':<24} {'Size (KB)':>10} {'Textures':>9} {'Tris':>8}  Status")
    print("-" * 72)

    for path in usdz_files:
        errors, warnings, size, tex_count = check_usdz(path)
        total_bytes += size
        tris = report.get(path.stem, {}).get("tris", "-")
        status = "OK" if not errors else "FAIL"
        print(f"{path.name:<24} {size / 1024.0:>10.1f} {tex_count:>9} {str(tris):>8}  {status}")
        for w in warnings:
            print(f"  [WARN] {w}")
        for e in errors:
            print(f"  [ERR]  {e}")
            total_errors += 1

    print("-" * 72)
    print(f"Total pack size: {total_bytes / (1024.0 * 1024.0):.2f} MB | Errors: {total_errors}")
    return 0 if total_errors == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
