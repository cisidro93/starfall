#!/usr/bin/env python3
"""Diff-only CI guardrail for Starfall Phase 1+.

Checks newly added lines in unified diffs for:
  1. Blocking UI regressions in StarfallApp/UI/*.swift (excluding StarfallTheme.swift).
  2. Non-blocking advisory warnings in *.swift files (third-party IP terms, new files > 500 lines).

Python 3 standard library only (compatible with Python 3.9+ and 3.12).
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import os
import re
import subprocess
import sys
from typing import Dict, List, Optional, Sequence, Set, Tuple


NEW_SWIFT_FILE_LINE_LIMIT = 500

RAINBOW_COLOR_NAMES = (
    "red",
    "orange",
    "yellow",
    "green",
    "mint",
    "teal",
    "cyan",
    "blue",
    "indigo",
    "purple",
    "pink",
    "brown",
)
_RAINBOW_ALT = "|".join(RAINBOW_COLOR_NAMES)

RE_COLOR_DOT_NAME = re.compile(rf"\bColor\.({_RAINBOW_ALT})\b")
RE_MODIFIER_DOT_NAME = re.compile(
    rf"\.(foregroundStyle|foregroundColor|tint|stroke|strokeBorder|fill|background)"
    rf"\s*\(\s*\.({_RAINBOW_ALT})\b"
)
RE_COLOR_RAW_INIT = re.compile(r"\bColor\s*\(\s*(?:red\s*:|hue\s*:|\.sRGB)")
RE_SYSTEM_FONT_SIZE = re.compile(
    r"(?:\.font\s*\(\s*\.system|\bFont\.system)\s*\(\s*size\s*:"
)
RE_SHADOW_CALL = re.compile(r"\.shadow\s*\(")
RE_CORNER_RADIUS = re.compile(
    r"(?:\bcornerRadius\s*:|\.cornerRadius\s*\()\s*([0-9]+(?:\.[0-9]+)?)"
)
ALLOWED_CORNER_RADII = {0.0, 2.0, 4.0}
RE_HEAVY_BLUR = re.compile(
    r"(?:\.(?:ultraThinMaterial|thinMaterial|regularMaterial|thickMaterial|ultraThickMaterial)\b|\bUIBlurEffect\b)"
)

def _brand_pattern(body: str) -> re.Pattern[str]:
    return re.compile(
        rf"(?:\b|(?<=(?-i:[a-z]))){body}(?:\b|(?=(?-i:[A-Z])))",
        re.IGNORECASE,
    )


THIRD_PARTY_BRAND_PATTERNS: Tuple[Tuple[str, re.Pattern[str]], ...] = (
    ("Elite Dangerous", _brand_pattern(r"Elite\s+Dangerous")),
    ("Frontier Developments", _brand_pattern(r"Frontier\s+Developments")),
    ("FrameShiftDrive", _brand_pattern(r"Frame\s*Shift\s*Drive")),
    ("WitchSpace", _brand_pattern(r"Witch[\s-]*Space")),
    ("Thargoid", _brand_pattern(r"Thargoid")),
    ("Galnet", _brand_pattern(r"Galnet")),
    ("Sidewinder", _brand_pattern(r"Sidewinder")),
    ("Anaconda", _brand_pattern(r"Anaconda")),
    ("FerDeLance", _brand_pattern(r"Fer[\s-]*De[\s-]*Lance")),
    ("Caldari", _brand_pattern(r"Caldari")),
    ("Gallente", _brand_pattern(r"Gallente")),
    ("Amarr", _brand_pattern(r"Amarr")),
    ("Minmatar", _brand_pattern(r"Minmatar")),
    ("EVEOverview", _brand_pattern(r"EVE[\s_]*Overview")),
    ("EVE Online", _brand_pattern(r"EVE\s+Online")),
    ("Roberts Space Industries", _brand_pattern(r"Roberts\s+Space\s+Industries")),
    ("Star Citizen", _brand_pattern(r"Star\s+Citizen")),
    ("No Man's Sky", _brand_pattern(r"No\s+Man's\s+Sky")),
    ("Everspace", _brand_pattern(r"Everspace")),
)

RE_HUNK_HEADER = re.compile(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@")


@dataclass(frozen=True)
class Finding:
    severity: str  # "ERROR" or "WARNING"
    rule: str
    path: str
    line: int
    message: str


@dataclass(frozen=True)
class AddedLine:
    path: str
    line_no: int
    text: str


@dataclass(frozen=True)
class DiffSummary:
    added_lines_count: int
    files_count: int
    errors: List[Finding]
    warnings: List[Finding]


def normalize_path(path: str) -> str:
    cleaned = path.strip()
    if len(cleaned) >= 2 and cleaned.startswith('"') and cleaned.endswith('"'):
        cleaned = cleaned[1:-1]
    cleaned = cleaned.replace("\\", "/")
    if cleaned.startswith("./"):
        cleaned = cleaned[2:]
    return cleaned


def is_ui_swift_file(path: str) -> bool:
    norm = normalize_path(path)
    return (
        norm.startswith("StarfallApp/UI/")
        and norm.endswith(".swift")
        and norm != "StarfallApp/UI/StarfallTheme.swift"
    )


def is_swift_file(path: str) -> bool:
    return normalize_path(path).endswith(".swift")


def run_git(args: Sequence[str], cwd: Optional[str] = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", "-c", "core.quotepath=false", *args],
        cwd=cwd,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )


def git_ref_exists(ref: str, cwd: Optional[str] = None) -> bool:
    proc = run_git(["rev-parse", "--verify", ref], cwd=cwd)
    return proc.returncode == 0


def git_rev_parse(ref: str, cwd: Optional[str] = None) -> Optional[str]:
    proc = run_git(["rev-parse", "--verify", ref], cwd=cwd)
    if proc.returncode != 0:
        return None
    return proc.stdout.strip()


def synthesize_untracked_diff(repo_root: str, rel_path: str) -> str:
    norm = normalize_path(rel_path)
    fs_path = os.path.join(repo_root, rel_path)
    try:
        with open(fs_path, "r", encoding="utf-8", errors="replace") as handle:
            content = handle.read()
    except OSError as exc:
        print(f"[WARNING] Unable to read untracked file '{norm}': {exc}", file=sys.stderr)
        return ""

    lines = content.splitlines()
    header = [
        f"diff --git a/{norm} b/{norm}",
        "new file mode 100644",
        "--- /dev/null",
        f"+++ b/{norm}",
    ]
    if not lines:
        return "\n".join(header) + "\n"
    header.append(f"@@ -0,0 +1,{len(lines)} @@")
    body = [f"+{line}" for line in lines]
    return "\n".join(header + body) + "\n"


def parse_porcelain_status(status_output: str) -> Tuple[bool, List[str]]:
    has_tracked_modifications = False
    untracked_swift_files: List[str] = []

    for raw_line in status_output.splitlines():
        if not raw_line or len(raw_line) < 4:
            continue
        code = raw_line[:2]
        path_part = raw_line[3:].strip()
        if code == "!!":
            continue
        if code == "??":
            norm = normalize_path(path_part)
            if norm.endswith(".swift"):
                untracked_swift_files.append(norm)
        else:
            has_tracked_modifications = True

    return has_tracked_modifications, untracked_swift_files


def collect_diff_text(
    base_ref: Optional[str],
    staged: bool,
    cwd: Optional[str] = None,
) -> Tuple[str, str]:
    """Return (diff_text, mode_description), exiting non-zero on invalid git refs/errors."""
    if staged:
        proc = run_git(
            ["diff", "--cached", "--unified=0", "--no-color", "--diff-filter=ACMR"],
            cwd=cwd,
        )
        if proc.returncode != 0:
            raise RuntimeError(f"git diff --cached failed: {proc.stderr.strip()}")
        return proc.stdout, "staged changes"

    if base_ref is not None:
        if not git_ref_exists(base_ref, cwd=cwd):
            raise RuntimeError(
                f"Invalid --base ref '{base_ref}': git rev-parse --verify failed."
            )
        proc = run_git(
            ["diff", "--unified=0", "--no-color", "--diff-filter=ACMR", f"{base_ref}...HEAD"],
            cwd=cwd,
        )
        if proc.returncode != 0:
            fallback = run_git(
                ["diff", "--unified=0", "--no-color", "--diff-filter=ACMR", f"{base_ref}..HEAD"],
                cwd=cwd,
            )
            if fallback.returncode != 0:
                raise RuntimeError(
                    f"git diff against '{base_ref}' failed: {fallback.stderr.strip() or proc.stderr.strip()}"
                )
            return fallback.stdout, f"{base_ref}..HEAD"
        return proc.stdout, f"{base_ref}...HEAD"

    # Default mode: inspect working tree if tracked modifications OR untracked *.swift exist
    status_proc = run_git(["status", "--porcelain", "-uall"], cwd=cwd)
    if status_proc.returncode != 0:
        raise RuntimeError(f"git status --porcelain failed: {status_proc.stderr.strip()}")

    has_tracked, untracked_swift = parse_porcelain_status(status_proc.stdout)
    if has_tracked or untracked_swift:
        repo_root = cwd or os.getcwd()
        top_proc = run_git(["rev-parse", "--show-toplevel"], cwd=cwd)
        if top_proc.returncode == 0 and top_proc.stdout.strip():
            repo_root = top_proc.stdout.strip()

        diff_parts: List[str] = []
        if has_tracked:
            head_diff = run_git(
                ["diff", "--unified=0", "--no-color", "--diff-filter=ACMR", "HEAD"],
                cwd=cwd,
            )
            if head_diff.returncode != 0:
                raise RuntimeError(f"git diff HEAD failed: {head_diff.stderr.strip()}")
            if head_diff.stdout:
                diff_parts.append(head_diff.stdout)

        for rel_path in untracked_swift:
            synth = synthesize_untracked_diff(repo_root, rel_path)
            if synth:
                diff_parts.append(synth)

        return "\n".join(diff_parts), "working tree (HEAD + untracked *.swift)"

    head_sha = git_rev_parse("HEAD", cwd=cwd)
    origin_main_sha = git_rev_parse("origin/main", cwd=cwd)
    if origin_main_sha is not None and head_sha is not None and origin_main_sha != head_sha:
        proc = run_git(
            ["diff", "--unified=0", "--no-color", "--diff-filter=ACMR", "origin/main...HEAD"],
            cwd=cwd,
        )
        if proc.returncode == 0:
            return proc.stdout, "origin/main...HEAD"

    if git_ref_exists("HEAD~1", cwd=cwd):
        proc = run_git(
            ["diff", "--unified=0", "--no-color", "--diff-filter=ACMR", "HEAD~1...HEAD"],
            cwd=cwd,
        )
        if proc.returncode != 0:
            raise RuntimeError(f"git diff HEAD~1...HEAD failed: {proc.stderr.strip()}")
        return proc.stdout, "HEAD~1...HEAD"

    return "", "empty (no diff base available)"


def parse_unified_diff(
    diff_text: str,
) -> Tuple[List[AddedLine], Dict[str, int], Set[str]]:
    """Parse unified diff returning (added_lines, added_count_by_file, new_swift_files)."""
    added_lines: List[AddedLine] = []
    added_count_by_file: Dict[str, int] = {}
    new_swift_files: Set[str] = set()

    current_file: Optional[str] = None
    is_new_file = False
    in_hunk = False
    remaining_old = 0
    remaining_new = 0
    current_line_no = 0

    for raw_line in diff_text.splitlines():
        if in_hunk and (remaining_old > 0 or remaining_new > 0):
            if raw_line.startswith("\\"):
                continue
            if raw_line.startswith("+"):
                if current_file is not None:
                    added_lines.append(
                        AddedLine(path=current_file, line_no=current_line_no, text=raw_line[1:])
                    )
                    added_count_by_file[current_file] = added_count_by_file.get(current_file, 0) + 1
                current_line_no += 1
                if remaining_new > 0:
                    remaining_new -= 1
                if remaining_old == 0 and remaining_new == 0:
                    in_hunk = False
                continue
            if raw_line.startswith("-"):
                if remaining_old > 0:
                    remaining_old -= 1
                if remaining_old == 0 and remaining_new == 0:
                    in_hunk = False
                continue
            if raw_line.startswith(" "):
                current_line_no += 1
                if remaining_old > 0:
                    remaining_old -= 1
                if remaining_new > 0:
                    remaining_new -= 1
                if remaining_old == 0 and remaining_new == 0:
                    in_hunk = False
                continue
            # Unexpected non-hunk line ends the hunk defensively
            in_hunk = False

        if raw_line.startswith("diff --git "):
            current_file = None
            is_new_file = False
            in_hunk = False
            remaining_old = 0
            remaining_new = 0
            current_line_no = 0
        elif raw_line.startswith("new file mode "):
            is_new_file = True
        elif raw_line == "--- /dev/null":
            is_new_file = True
        elif raw_line == "+++ /dev/null":
            current_file = None
            in_hunk = False
        elif raw_line.startswith("+++ "):
            target = raw_line[4:].strip()
            if target.startswith('"') and target.endswith('"'):
                target = target[1:-1]
            if target.startswith("b/"):
                target = target[2:]
            current_file = normalize_path(target)
            if is_new_file and is_swift_file(current_file):
                new_swift_files.add(current_file)
            in_hunk = False
        else:
            hunk_match = RE_HUNK_HEADER.match(raw_line)
            if hunk_match:
                remaining_old = int(hunk_match.group(2)) if hunk_match.group(2) is not None else 1
                remaining_new = int(hunk_match.group(4)) if hunk_match.group(4) is not None else 1
                current_line_no = int(hunk_match.group(3))
                in_hunk = remaining_old > 0 or remaining_new > 0

    return added_lines, added_count_by_file, new_swift_files


def analyze_diff(diff_text: str) -> DiffSummary:
    added_lines, added_count_by_file, new_swift_files = parse_unified_diff(diff_text)
    errors: List[Finding] = []
    warnings: List[Finding] = []

    for item in added_lines:
        path = item.path
        if not is_swift_file(path):
            continue

        stripped = item.text.lstrip()
        if stripped.startswith("//"):
            continue

        if is_ui_swift_file(path):
            # 1. Raw rainbow colors
            match = RE_COLOR_DOT_NAME.search(item.text)
            if match:
                errors.append(
                    Finding(
                        severity="ERROR",
                        rule="raw-rainbow-color",
                        path=path,
                        line=item.line_no,
                        message=f"Raw rainbow color 'Color.{match.group(1)}' is forbidden in StarfallApp/UI/; use StarfallTheme.Colors.",
                    )
                )
            else:
                mod_match = RE_MODIFIER_DOT_NAME.search(item.text)
                if mod_match:
                    errors.append(
                        Finding(
                            severity="ERROR",
                            rule="raw-rainbow-color",
                            path=path,
                            line=item.line_no,
                            message=(
                                f"Raw shorthand rainbow color '.{mod_match.group(1)}(.{mod_match.group(2)})' "
                                "is forbidden in StarfallApp/UI/; use StarfallTheme.Colors."
                            ),
                        )
                    )
                else:
                    raw_init_match = RE_COLOR_RAW_INIT.search(item.text)
                    if raw_init_match:
                        errors.append(
                            Finding(
                                severity="ERROR",
                                rule="raw-rainbow-color",
                                path=path,
                                line=item.line_no,
                                message="Raw Color(red:/hue:/.sRGB) initializer is forbidden in StarfallApp/UI/; use StarfallTheme.Colors.",
                            )
                        )

            # 2. Raw system font sizing
            if RE_SYSTEM_FONT_SIZE.search(item.text):
                errors.append(
                    Finding(
                        severity="ERROR",
                        rule="raw-system-font-size",
                        path=path,
                        line=item.line_no,
                        message="Raw system font sizing (.font(.system(size:)) / Font.system(size:)) is forbidden in StarfallApp/UI/; use StarfallTheme.Typography.",
                    )
                )

            # 3. Shadow glow halos
            if RE_SHADOW_CALL.search(item.text):
                errors.append(
                    Finding(
                        severity="ERROR",
                        rule="shadow-glow-ban",
                        path=path,
                        line=item.line_no,
                        message="'.shadow(' glow halos are forbidden in StarfallApp/UI/.",
                    )
                )

            # 4. Non-token corner radii
            for radius_match in RE_CORNER_RADIUS.finditer(item.text):
                raw_val = radius_match.group(1)
                try:
                    numeric_val = float(raw_val)
                except ValueError:
                    continue
                if numeric_val not in ALLOWED_CORNER_RADII:
                    errors.append(
                        Finding(
                            severity="ERROR",
                            rule="non-token-corner-radius",
                            path=path,
                            line=item.line_no,
                            message=(
                                f"Corner radius '{raw_val}' is outside allowed 3-radii tokens {{0, 2, 4}}; "
                                "use StarfallTheme.Radius (none=0, tight=2, panel=4)."
                            ),
                        )
                    )

            # 5. Heavy blur materials
            blur_match = RE_HEAVY_BLUR.search(item.text)
            if blur_match:
                errors.append(
                    Finding(
                        severity="ERROR",
                        rule="blur-material-ban",
                        path=path,
                        line=item.line_no,
                        message=f"Blur material '{blur_match.group(0)}' is forbidden in StarfallApp/UI/; use StarfallTheme.Colors.panelBackground(isHUD:).",
                    )
                )

        # Advisory warning 1: Third-party IP / brand hits in *.swift
        for brand_label, brand_regex in THIRD_PARTY_BRAND_PATTERNS:
            if brand_regex.search(item.text):
                warnings.append(
                    Finding(
                        severity="WARNING",
                        rule="third-party-ip-term",
                        path=path,
                        line=item.line_no,
                        message=(
                            f"Third-party franchise/IP term '{brand_label}' detected in Swift code; "
                            "prefer original Starfall glossary terminology for new code/UI."
                        ),
                    )
                )
                break

    # Advisory warning 2: Newly added Swift file > 500 lines
    for swift_path in sorted(new_swift_files):
        line_count = added_count_by_file.get(swift_path, 0)
        if line_count > NEW_SWIFT_FILE_LINE_LIMIT:
            warnings.append(
                Finding(
                    severity="WARNING",
                    rule="new-swift-file-over-500-lines",
                    path=swift_path,
                    line=1,
                    message=(
                        f"Newly added Swift file '{swift_path}' has {line_count} added lines "
                        f"(exceeds {NEW_SWIFT_FILE_LINE_LIMIT}-line ceiling)."
                    ),
                )
            )

    return DiffSummary(
        added_lines_count=len(added_lines),
        files_count=len(added_count_by_file),
        errors=errors,
        warnings=warnings,
    )


def format_finding(finding: Finding) -> str:
    return f"[{finding.severity}] {finding.path}:{finding.line} ({finding.rule}): {finding.message}"


def make_synthetic_diff(
    path: str,
    added: Sequence[str],
    removed: Sequence[str] = (),
    context: Sequence[str] = (),
    new_file: bool = False,
) -> str:
    norm = normalize_path(path)
    lines = [f"diff --git a/{norm} b/{norm}"]
    if new_file:
        lines.append("new file mode 100644")
        lines.append("--- /dev/null")
    else:
        lines.append(f"--- a/{norm}")
    lines.append(f"+++ b/{norm}")

    old_count = len(removed) + len(context)
    new_count = len(added) + len(context)
    old_start = 0 if new_file else 10
    new_start = 1 if new_file else 10
    lines.append(f"@@ -{old_start},{old_count} +{new_start},{new_count} @@")
    for c in context:
        lines.append(f" {c}")
    for r in removed:
        lines.append(f"-{r}")
    for a in added:
        lines.append(f"+{a}")
    return "\n".join(lines) + "\n"


def run_self_test() -> int:
    tests_run = 0
    failures: List[str] = []

    def check(name: str, condition: bool, detail: str = "") -> None:
        nonlocal tests_run
        tests_run += 1
        if not condition:
            failures.append(f"FAIL [{name}]: {detail}")

    # 1. Raw rainbow colors (positive & negative)
    rainbow_pos = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=[
            "let a = Color.orange",
            "Text(\"X\").foregroundStyle(.cyan)",
            "Text(\"Y\").foregroundColor(.red)",
            "Button(\"Z\") {}.tint(.purple)",
            "RoundedRectangle(cornerRadius: 2).stroke(.yellow)",
            "RoundedRectangle(cornerRadius: 2).strokeBorder(.pink)",
            "Circle().fill(.mint)",
            "Text(\"B\").background(.blue)",
            "let c1 = Color(red: 1, green: 0, blue: 0)",
            "let c2 = Color(hue: 0.5, saturation: 1, brightness: 1)",
            "let c3 = Color(.sRGB, red: 0.1, green: 0.2, blue: 0.3, opacity: 1)",
        ],
    )
    res = analyze_diff(rainbow_pos)
    check(
        "rainbow-positive",
        len(res.errors) == 11 and all(e.rule == "raw-rainbow-color" for e in res.errors),
        f"expected 11 raw-rainbow-color errors, got {len(res.errors)}: {res.errors}",
    )

    rainbow_neg = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=[
            "let a = Color.clear",
            "let b = Color.black",
            "let c = Color.white",
            "let d = StarfallTheme.Colors.statusAlert",
            "Text(\"X\").foregroundStyle(StarfallTheme.Colors.inkPrimary)",
            "Text(\"Y\").background(StarfallTheme.Colors.panelSurface)",
            "Text(\"Z\").foregroundStyle(.primary)",
            "RoundedRectangle(cornerRadius: StarfallTheme.Radius.panel).stroke(StarfallTheme.Colors.hairline)",
        ],
    )
    res = analyze_diff(rainbow_neg)
    check(
        "rainbow-negative",
        len(res.errors) == 0 and len(res.warnings) == 0,
        f"unexpected findings: errors={res.errors}, warnings={res.warnings}",
    )

    # 2. System font sizing (positive & negative)
    font_pos = make_synthetic_diff(
        "StarfallApp/UI/Subdir/SubView.swift",
        added=[
            "Text(\"A\").font(.system(size: 14, weight: .bold))",
            "let f = Font.system(size: 16)",
        ],
    )
    res = analyze_diff(font_pos)
    check(
        "system-font-subdir-positive",
        len(res.errors) == 2 and all(e.rule == "raw-system-font-size" for e in res.errors),
        f"expected 2 raw-system-font-size errors in subdir, got {res.errors}",
    )

    font_neg = make_synthetic_diff(
        "StarfallApp/UI/Subdir/SubView.swift",
        added=[
            "Text(\"A\").font(StarfallTheme.Typography.body)",
            "Text(\"B\").font(.headline)",
        ],
    )
    res = analyze_diff(font_neg)
    check("system-font-negative", len(res.errors) == 0, f"unexpected errors: {res.errors}")

    # 3. Shadow glow halos
    shadow_pos = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=["Panel().shadow(color: StarfallTheme.Colors.focusRing, radius: 6)"],
    )
    res = analyze_diff(shadow_pos)
    check(
        "shadow-positive",
        len(res.errors) == 1 and res.errors[0].rule == "shadow-glow-ban",
        f"expected 1 shadow-glow-ban error, got {res.errors}",
    )

    shadow_neg = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=["let shadowOffset: CGFloat = 0"],
    )
    res = analyze_diff(shadow_neg)
    check("shadow-negative", len(res.errors) == 0, f"unexpected errors: {res.errors}")

    # 4. Corner radius tokens {0, 2, 4}
    radius_pos = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=[
            "RoundedRectangle(cornerRadius: 6)",
            "RoundedRectangle(cornerRadius: 8.0)",
            "Text(\"X\").cornerRadius(12)",
            "Text(\"Y\").cornerRadius(18.5)",
        ],
    )
    res = analyze_diff(radius_pos)
    check(
        "corner-radius-positive",
        len(res.errors) == 4 and all(e.rule == "non-token-corner-radius" for e in res.errors),
        f"expected 4 non-token-corner-radius errors, got {res.errors}",
    )

    radius_neg = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=[
            "RoundedRectangle(cornerRadius: 0)",
            "RoundedRectangle(cornerRadius: 0.0)",
            "RoundedRectangle(cornerRadius: 2)",
            "RoundedRectangle(cornerRadius: 2.0)",
            "RoundedRectangle(cornerRadius: 4)",
            "RoundedRectangle(cornerRadius: 4.0)",
            "Text(\"X\").cornerRadius(2)",
            "RoundedRectangle(cornerRadius: StarfallTheme.Radius.panel)",
        ],
    )
    res = analyze_diff(radius_neg)
    check("corner-radius-negative", len(res.errors) == 0, f"unexpected errors: {res.errors}")

    # 5. Heavy blur materials
    blur_pos = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=[
            "Rectangle().background(.ultraThinMaterial)",
            "Rectangle().background(.thinMaterial)",
            "Rectangle().background(.regularMaterial)",
            "Rectangle().background(.thickMaterial)",
            "Rectangle().background(.ultraThickMaterial)",
            "let effect = UIBlurEffect(style: .dark)",
        ],
    )
    res = analyze_diff(blur_pos)
    check(
        "blur-material-positive",
        len(res.errors) == 6 and all(e.rule == "blur-material-ban" for e in res.errors),
        f"expected 6 blur-material-ban errors, got {res.errors}",
    )

    blur_neg = make_synthetic_diff(
        "StarfallApp/UI/TestView.swift",
        added=["Rectangle().background(StarfallTheme.Colors.panelBackground(isHUD: true))"],
    )
    res = analyze_diff(blur_neg)
    check("blur-material-negative", len(res.errors) == 0, f"unexpected errors: {res.errors}")

    # 6. StarfallTheme.swift exemption
    theme_exempt = make_synthetic_diff(
        "StarfallApp/UI/StarfallTheme.swift",
        added=[
            "Color(.sRGB, red: 0.5, green: 0.5, blue: 0.5, opacity: 1.0)",
            "static let panel = Font.system(size: 14)",
        ],
    )
    res = analyze_diff(theme_exempt)
    check(
        "starfall-theme-exempt",
        len(res.errors) == 0 and len(res.warnings) == 0,
        f"StarfallTheme.swift should be exempt from UI blocking rules, got {res.errors}",
    )

    # 7. Comment-line ignoring & diff-only isolation (removed/context lines ignored)
    comment_and_isolation = make_synthetic_diff(
        "StarfallApp/UI/FlightHUDView.swift",
        added=[
            "// Legacy note: avoid Color.orange, .shadow(radius: 6), .ultraThinMaterial, cornerRadius: 12",
            "/// Doc: Font.system(size: 14) is banned",
            "let safe = StarfallTheme.Colors.accentSteel",
        ],
        removed=[
            "Text(\"Old\").foregroundColor(.orange).shadow(radius: 8)",
            "RoundedRectangle(cornerRadius: 16).background(.ultraThinMaterial)",
        ],
        context=[
            "Text(\"Untouched\").font(.system(size: 12)).foregroundColor(.cyan)",
        ],
    )
    res = analyze_diff(comment_and_isolation)
    check(
        "comment-and-diff-only-isolation",
        len(res.errors) == 0 and len(res.warnings) == 0 and res.added_lines_count == 3,
        f"expected 0 errors/warnings and 3 added lines, got {res}",
    )

    # 8. Non-UI Swift file is NOT blocked by UI rules, and Markdown/Python produce 0 warnings
    non_ui_swift = make_synthetic_diff(
        "StarfallApp/Scene/SpaceSceneView.swift",
        added=["let debugColor = Color.red"],
    )
    res = analyze_diff(non_ui_swift)
    check(
        "non-ui-swift-not-blocked",
        len(res.errors) == 0 and len(res.warnings) == 0,
        f"non-UI Swift file should not fail UI rules, got {res}",
    )

    docs_and_scripts = (
        make_synthetic_diff(
            "DESIGN.md",
            added=["# North Star: Elite Dangerous meets The Expanse; avoid FrameShiftDrive"],
            new_file=True,
        )
        + make_synthetic_diff(
            "Scripts/helper.py",
            added=["TERMS = ['Elite Dangerous', 'Thargoid']"] * 510,
            new_file=True,
        )
    )
    res = analyze_diff(docs_and_scripts)
    check(
        "docs-and-scripts-zero-warnings",
        len(res.errors) == 0 and len(res.warnings) == 0,
        f"docs/scripts must yield 0 errors & 0 warnings, got {res}",
    )

    # 9. Advisory warnings: third-party IP hits & >500-line new Swift file (both exit 0)
    ip_diff = make_synthetic_diff(
        "StarfallApp/Core/LoreHelper.swift",
        added=[
            "let title = \"Elite Dangerous Tribute\"",
            "struct FrameShiftDriveConfig {}",
            "let ship = \"Anaconda\"",
        ],
    )
    res = analyze_diff(ip_diff)
    check(
        "advisory-third-party-ip",
        len(res.errors) == 0 and len(res.warnings) == 3,
        f"expected 0 errors and 3 IP warnings, got errors={res.errors}, warnings={res.warnings}",
    )

    large_swift_500 = make_synthetic_diff(
        "StarfallApp/UI/Exact500View.swift",
        added=[f"let line{i} = {i}" for i in range(500)],
        new_file=True,
    )
    res_500 = analyze_diff(large_swift_500)
    check(
        "new-swift-500-allowed",
        len(res_500.errors) == 0 and len(res_500.warnings) == 0,
        f"500-line new Swift file should yield 0 warnings, got {res_500.warnings}",
    )

    large_swift_501 = make_synthetic_diff(
        "StarfallApp/UI/TooLargeView.swift",
        added=[f"let line{i} = {i}" for i in range(501)],
        new_file=True,
    )
    res_501 = analyze_diff(large_swift_501)
    check(
        "advisory-new-swift-over-500",
        len(res_501.errors) == 0
        and len(res_501.warnings) == 1
        and res_501.warnings[0].rule == "new-swift-file-over-500-lines",
        f"501-line new Swift file should emit 1 warning and 0 errors, got {res_501}",
    )

    # 10. Exit code semantics check
    check(
        "exit-code-semantics",
        (1 if len(analyze_diff(shadow_pos).errors) > 0 else 0) == 1
        and (1 if len(analyze_diff(large_swift_501).errors) > 0 else 0) == 0,
        "exit code semantics mismatch between blocking error and advisory warning",
    )

    if failures:
        for failure in failures:
            print(failure, file=sys.stderr)
        print(f"Self-test FAILED: {len(failures)}/{tests_run} checks failed.", file=sys.stderr)
        return 1

    print(f"Self-test PASSED: {tests_run}/{tests_run} checks passed.")
    return 0


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Starfall diff-only CI guardrail for UI purity and Swift advisories."
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--base",
        metavar="REF",
        help="Compare <REF>...HEAD (verifies <REF> exists via git rev-parse --verify).",
    )
    mode.add_argument(
        "--staged",
        action="store_true",
        help="Inspect staged changes (git diff --cached).",
    )
    mode.add_argument(
        "--self-test",
        action="store_true",
        help="Run built-in unit tests against synthetic diffs and exit.",
    )
    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    if args.self_test:
        return run_self_test()

    try:
        diff_text, mode_desc = collect_diff_text(base_ref=args.base, staged=args.staged)
    except RuntimeError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 2

    summary = analyze_diff(diff_text)

    for err in summary.errors:
        print(format_finding(err))
    for warn in summary.warnings:
        print(format_finding(warn))

    print(
        f"Checked {summary.added_lines_count} added lines across {summary.files_count} files "
        f"[{mode_desc}]: {len(summary.errors)} errors, {len(summary.warnings)} warnings"
    )
    return 1 if summary.errors else 0


if __name__ == "__main__":
    sys.exit(main())
