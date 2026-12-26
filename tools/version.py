# SPDX-License-Identifier: MPL-2.0

"""The one version of both apps, kept in VERSION.

Usage: python3 -m tools.version bump 0.4.0 | sync | check | code
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# The largest versionCode Google Play accepts.
MAX_CODE = 2_100_000_000
SETTINGS = ("MARKETING_VERSION", "CURRENT_PROJECT_VERSION")
PROJECT = "ios/Meiri Hanzi.xcodeproj/project.pbxproj"
PLISTS = ("ios/App/Info.plist", "ios/Widget/Info.plist")


def build_number(version: str) -> int:
    """The version without its dots, such as 30 for 0.3.0."""
    part = r"(0|[1-9][0-9]*)"
    if not re.fullmatch(rf"{part}\.{part}\.{part}", version):
        raise ValueError(f"{version!r} is not MAJOR.MINOR.PATCH")
    code = int(version.replace(".", ""))
    if not 0 < code <= MAX_CODE:
        raise ValueError(f"{version}: build number {code} must be 1 to {MAX_CODE}")
    return code


def validate_bump(current: str, requested: str) -> int:
    """The build number of `requested`, which must follow `current` in both orders."""
    old, new = build_number(current), build_number(requested)
    before, after = (tuple(map(int, v.split("."))) for v in (current, requested))
    if after <= before or new <= old:
        raise ValueError(
            f"{requested} (build {new}) must be later than {current} (build {old})"
        )
    return new


def read_version(root: Path) -> str:
    return (root / "VERSION").read_text(encoding="utf-8").removesuffix("\n")


def expected(version: str) -> dict[str, str]:
    return dict(zip(SETTINGS, (version, str(build_number(version)))))


def sync(root: Path) -> None:
    """Write the version and build number into the XcodeGen spec."""
    spec = root / "ios/project.yml"
    text = spec.read_text(encoding="utf-8")
    for name, value in expected(read_version(root)).items():
        text, count = re.subn(rf'(?m)^(\s*{name}: ).*$', rf'\g<1>"{value}"', text)
        if count != 1:
            raise ValueError(f"ios/project.yml: expected one {name}, found {count}")
    spec.write_text(text, encoding="utf-8", newline="\n")


def check(root: Path) -> list[str]:
    """What disagrees with VERSION. Reads only."""
    values = expected(read_version(root))
    spec = (root / "ios/project.yml").read_text(encoding="utf-8")
    project = (root / PROJECT).read_text(encoding="utf-8")
    problems = []
    for name, value in values.items():
        # Once in the spec and once per project configuration, so no target overrides it.
        for path, found, count in (
            ("ios/project.yml", re.findall(rf'(?m)^\s*{name}: "?(.*?)"?\s*$', spec), 1),
            (PROJECT, re.findall(rf'\b{name} = "?(.*?)"?;', project), 2),
        ):
            if found != [value] * count:
                problems.append(f"{path}: {name} is {found}, expected {[value] * count}")
    for path in PLISTS:
        plist = (root / path).read_text(encoding="utf-8")
        for key, name in zip(("CFBundleShortVersionString", "CFBundleVersion"), SETTINGS):
            if not re.search(rf"<key>{key}</key>\s*<string>\$\({name}\)</string>", plist):
                problems.append(f"{path}: {key} must be $({name})")
    return problems


def bump(root: Path, requested: str) -> None:
    validate_bump(read_version(root), requested)
    # Everything XcodeGen may write, so a failed run leaves no half bump.
    paths = [root / "VERSION", root / "ios/project.yml"]
    paths += [root / path for path in PLISTS]
    paths += (root / "ios").glob("*/*.entitlements")
    paths += [p for p in (root / "ios/Meiri Hanzi.xcodeproj").rglob("*") if p.is_file()]
    originals = {path: path.read_bytes() for path in paths}
    try:
        (root / "VERSION").write_text(f"{requested}\n", encoding="utf-8", newline="\n")
        subprocess.run(["just", "project"], cwd=root, check=True)
    except BaseException:
        for path, data in originals.items():
            path.write_bytes(data)
        raise


def main() -> None:
    match sys.argv[1:]:
        case ["bump", requested]:
            bump(ROOT, requested)
        case ["sync"]:
            sync(ROOT)
        case ["code"]:
            print(build_number(read_version(ROOT)))
        case ["check"]:
            if problems := check(ROOT):
                sys.exit("\n".join(problems))
        case _:
            sys.exit(__doc__)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
