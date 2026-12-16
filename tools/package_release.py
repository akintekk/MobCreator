#!/usr/bin/env python3
"""Package the MobCreator public release from a local Git tag."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

PASS_MARKER = "MOBCREATOR_PUBLIC_PACKAGE_PASS"
FAIL_MARKER = "MOBCREATOR_PUBLIC_PACKAGE_FAIL"
REPO_ROOT = Path(__file__).resolve().parent.parent
ROOT_FILES = ("README.md", "LICENSE")
REQUIRED_FILES = ROOT_FILES + (
    "addons/mobcreator/plugin.cfg",
    "addons/mobcreator/assets/icons/LUCIDE_LICENSE.txt",
)
EXCLUDED_PARTS = {".git", ".godot", "staging", "dist", "__pycache__", "fixtures", "test_fixtures"}
EXCLUDED_SUFFIXES = (".pyc", ".tmp", ".zip", ".translation")
PRIVATE_PATH_MARKERS = (
    "tests/passive_npc_", "templates/npc.gd", "combat_alerts", "combat_alert_telegraph",
    "combo_defense_profile", "combo_resonance_burst", "repulse_reaction",
    "status_effect_indicator", "status_effect_icon_set",
)


class PackageError(Exception):
    pass


def git(*args: str) -> bytes:
    result = subprocess.run(
        ["git", "-C", str(REPO_ROOT), *args],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False,
    )
    if result.returncode != 0:
        raise PackageError(result.stderr.decode("utf-8", "replace").strip() or "git failed")
    return result.stdout


def resolve_tag(tag: str) -> str:
    if not tag or tag.startswith("-"):
        raise PackageError("invalid tag: %r" % tag)
    try:
        git("show-ref", "--verify", "--quiet", "refs/tags/" + tag)
        return git("rev-parse", "--verify", tag + "^{commit}").decode().strip()
    except PackageError:
        raise PackageError("unknown local tag: " + tag) from None


def selected_paths(commit: str) -> list[str]:
    names = [p for p in git("ls-tree", "-r", "-z", "--name-only", commit).decode("utf-8").split("\0") if p]
    private = [p for p in names if any(marker in p for marker in PRIVATE_PATH_MARKERS)]
    if private:
        raise PackageError("private resource in tag: " + ", ".join(private))
    paths = []
    for path in names:
        if path in ROOT_FILES:
            paths.append(path)
        elif path.startswith("addons/mobcreator/"):
            if any(part in EXCLUDED_PARTS for part in path.split("/")):
                continue
            if path.endswith(EXCLUDED_SUFFIXES):
                continue
            paths.append(path)
    missing = [p for p in REQUIRED_FILES if p not in paths]
    if missing:
        raise PackageError("tag is missing required file(s): " + ", ".join(missing))
    return sorted(paths)


def validate_output(output: Path) -> None:
    if output.exists() or output.is_symlink():
        raise PackageError("output already exists: " + str(output))
    resolved_root = REPO_ROOT.resolve()
    if output == resolved_root or resolved_root in output.parents:
        raise PackageError("output destination is inside tracked source: " + str(output))
    if not output.parent.is_dir():
        raise PackageError("output directory does not exist: " + str(output.parent))


def write_zip(commit: str, paths: list[str], output: Path) -> str:
    fd, tmp_name = tempfile.mkstemp(dir=str(output.parent), prefix=".mobcreator-", suffix=".part")
    os.close(fd)
    tmp = Path(tmp_name)
    try:
        with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
            for path in paths:
                info = zipfile.ZipInfo(path, date_time=(1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                info.external_attr = 0o100644 << 16
                archive.writestr(info, git("cat-file", "blob", commit + ":" + path))
        digest = hashlib.sha256(tmp.read_bytes()).hexdigest()
        os.chmod(tmp, 0o644)
        os.replace(tmp, output)
        return digest
    except BaseException:
        tmp.unlink(missing_ok=True)
        raise


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print("usage: python3 tools/package_release.py <tag> <output.zip>", file=sys.stderr)
        return 2
    tag = argv[1]
    output = Path(argv[2]).expanduser().resolve()
    try:
        if not (REPO_ROOT / ".git").exists():
            raise PackageError("not a standalone Git checkout: " + str(REPO_ROOT))
        commit = resolve_tag(tag)
        paths = selected_paths(commit)
        validate_output(output)
        digest = write_zip(commit, paths, output)
    except (PackageError, OSError, zipfile.BadZipFile) as error:
        print(FAIL_MARKER + ": " + str(error), file=sys.stderr)
        return 1
    print(PASS_MARKER)
    print("SHA256: " + digest)
    print("TAG: %s (%s)" % (tag, commit))
    print("OUTPUT: " + str(output))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
