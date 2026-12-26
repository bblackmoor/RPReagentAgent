#!/usr/bin/env python3
"""Prepare commit-count versions and validate/build RPReagentAgent releases."""
import argparse
from datetime import date
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
ADDON = "RPReagentAgent"
TOC = f"{ADDON}/{ADDON}.toc"
CHANGELOG = "CHANGELOG.md"
VERSION = re.compile(r"^## Version: ([0-9]+\.[0-9]+\.[0-9]+)[ \t]*$", re.M)
HEADING = re.compile(r"^## (Unreleased|[0-9]+\.[0-9]+\.[0-9]+)(?:[ \t]+[—-][ \t]+[^\n]*)?[ \t]*$", re.M)
SECTION = re.compile(r"^## ", re.M)


def require(condition, explanation):
    if not condition:
        raise ValueError(explanation)


def git(*args, optional=False):
    result = subprocess.run(["git", *args], cwd=ROOT, capture_output=True,
                            encoding="utf-8", check=False)
    if result.returncode:
        if optional:
            return None
        raise ValueError(f"Git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def write(path, text):
    target = ROOT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8", newline="\n")


def index(path):
    return git("show", f":{path}")


def first_section(notes):
    start = SECTION.search(notes)
    require(start, "Changelog must have a first level-two release heading")
    heading = HEADING.match(notes, start.start())
    require(heading, "First changelog heading must be a version or Unreleased")
    next_section = SECTION.search(notes, heading.end())
    end = next_section.start() if next_section else len(notes)
    return heading, end


def validate(toc, changelog, ref=""):
    matches = list(VERSION.finditer(toc))
    require(len(matches) == 1, "TOC must have one numeric three-part Version field")
    version = matches[0].group(1)
    heading, end = first_section(changelog)
    require(heading.group(1) == version,
            f"First changelog entry must match TOC version {version}")
    require(changelog[heading.end():end].strip(), "Release notes must not be empty")
    if ref.startswith("refs/tags/"):
        require(ref == f"refs/tags/v{version}", f"Tag must be v{version}")
    return version, changelog[heading.start():end].strip() + "\n"


def numbered_sections(notes):
    result = {}
    for heading in HEADING.finditer(notes):
        version = heading.group(1)
        if version == "Unreleased":
            continue
        following = SECTION.search(notes, heading.end())
        end = following.start() if following else len(notes)
        require(version not in result, f"Duplicate changelog version {version}")
        result[version] = notes[heading.start():end].strip()
    return result


def tagged(version):
    return any(git("rev-parse", "--verify", "--quiet", f"refs/tags/{prefix}{version}",
                   optional=True) is not None for prefix in ("v", "v."))


def protect_released_notes(old, new):
    previous, current = numbered_sections(old), numbered_sections(new)
    for version, notes in previous.items():
        if current.get(version) != notes and tagged(version):
            raise ValueError(f"Tagged changelog entry {version} cannot be changed")


def changes_note():
    fields = git("diff", "--cached", "--name-status", "--no-renames", "-z").split("\0")
    if fields and fields[-1] == "":
        fields.pop()
    require(len(fields) > 0 and len(fields) % 2 == 0, "Stage changes before committing")
    notes = []
    for status, path in zip(fields[::2], fields[1::2]):
        if path in (TOC, CHANGELOG):
            continue
        action = {"A": "Add", "D": "Remove"}.get(status, "Update")
        escaped = path.replace("\n", "\\n").replace("\r", "\\r")
        delimiter = "\x60" * (1 + max((len(m) for m in re.findall(r"\x60+", escaped)), default=0))
        quoted = f"{delimiter} {escaped} {delimiter}" if "\x60" in escaped else f"{delimiter}{escaped}{delimiter}"
        notes.append(f"- {action} {quoted}.")
    return "\n".join(notes) or "- Update release metadata."


def next_count():
    require(git("rev-parse", "--is-shallow-repository").strip() == "false",
            "Fetch the full Git history before preparing a commit-count version")
    head = git("rev-parse", "--verify", "--quiet", "HEAD", optional=True)
    if head is None:
        return 1
    heads = ["HEAD"]
    merge_file = Path(git("rev-parse", "--git-path", "MERGE_HEAD").strip())
    if not merge_file.is_absolute():
        merge_file = ROOT / merge_file
    if merge_file.is_file():
        heads += merge_file.read_text(encoding="ascii").split()
    return int(git("rev-list", "--count", *heads).strip()) + 1


def prepare():
    staged_toc, staged_notes = index(TOC), index(CHANGELOG)
    for name, contents in ((TOC, staged_toc), (CHANGELOG, staged_notes)):
        require(read(name) == contents, f"Stage or stash unstaged changes in {name} first")
    version_field = VERSION.search(staged_toc)
    require(version_field, "TOC must contain a numeric three-part version")
    current = version_field.group(1)
    heading, end = first_section(staged_notes)
    old_toc = (git("show", f"HEAD:{TOC}", optional=True)
               or git("show", f"HEAD:{ADDON}.toc", optional=True) or "")
    old_notes = git("show", f"HEAD:{CHANGELOG}", optional=True) or ""
    old_version = VERSION.search(old_toc)
    protect_released_notes(old_notes, staged_notes)
    generated = changes_note()
    build = next_count()

    # Explicit, matching numeric metadata is preserved, as in RP Emote Menu.
    if (heading.group(1) == current and old_version
            and current != old_version.group(1)):
        require(not tagged(current), f"Build {current} already has a release tag")
        return validate(staged_toc, staged_notes)[0]

    version = f"{current.rsplit('.', 1)[0]}.{build}"
    require(not tagged(version), f"Build {version} already has a release tag")
    toc = VERSION.sub(f"## Version: {version}", staged_toc, count=1)
    handwritten = (heading.group(1) == "Unreleased" or
                   (staged_notes != old_notes and heading.group(1) == current
                    and not tagged(current)))
    if handwritten:
        # Replace only this heading's version, preserving its descriptive title.
        notes = (staged_notes[:heading.start(1)] + version +
                 staged_notes[heading.end(1):])
        new_heading, new_end = first_section(notes)
        if not notes[new_heading.end():new_end].strip():
            notes = notes[:new_heading.end()] + "\n\n" + generated + "\n\n" + notes[new_end:]
    else:
        # Keep the existing document title and all previous entries byte-for-byte.
        start = heading.start()
        notes = (staged_notes[:start] + f"## {version} — {date.today().isoformat()}\n\n"
                 + generated + "\n\n" + staged_notes[start:])
    validate(toc, notes)
    protect_released_notes(old_notes, notes)
    write(TOC, toc)
    write(CHANGELOG, notes)
    git("add", "--", TOC, CHANGELOG)
    return version


def expected_files(toc):
    addon_root = ROOT / ADDON
    files = {name: ROOT / name for name in (CHANGELOG, "LICENSE", "README.md")}
    files[f"{ADDON}.toc"] = ROOT / TOC
    for line in toc.splitlines():
        line = line.strip().replace("\\", "/")
        if not line or line.startswith("#"):
            continue
        path = PurePosixPath(line)
        require(not path.is_absolute() and ".." not in path.parts and ":" not in line,
                f"Unsafe TOC path: {line}")
        files[path.as_posix()] = addon_root / path
    media = addon_root / "media"
    require(media.is_dir(), f"Missing addon media directory: {media}")
    media_files = [p for p in media.rglob("*") if p.is_file()]
    require(media_files, f"Empty addon media directory: {media}")
    for path in media_files:
        files[path.relative_to(addon_root).as_posix()] = path
    for name, source in files.items():
        require(source.is_file(), f"Missing addon file: {source}")
    return {f"{ADDON}/{name}": files[name].read_bytes() for name in sorted(files)}


def verify_archive(path, toc):
    expected = expected_files(toc)
    with ZipFile(path) as archive:
        names = [item.filename for item in archive.infolist() if not item.is_dir()]
        require(len(names) == len(set(names)), "Duplicate paths in ZIP")
        require(set(names) == set(expected), "ZIP contents differ from the addon manifest")
        for name, source in expected.items():
            require(archive.read(name) == source, f"Packaged file differs: {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--prepare-staged", action="store_true")
    mode.add_argument("--staged", action="store_true")
    mode.add_argument("--package", action="store_true")
    mode.add_argument("--archive", type=Path)
    args = parser.parse_args()
    if args.prepare_staged:
        print(prepare())
        return
    if args.staged:
        print(validate(index(TOC), index(CHANGELOG))[0])
        return
    toc = read(TOC)
    version, notes = validate(toc, read(CHANGELOG), os.environ.get("GITHUB_REF", ""))
    write("dist/release-notes.md", notes)
    if args.package:
        path = ROOT / "dist" / f"{ADDON}-{version}.zip"
        with ZipFile(path, "w", compression=ZIP_DEFLATED) as archive:
            for name, payload in expected_files(toc).items():
                archive.writestr(name, payload)
        verify_archive(path, toc)
        print(path)
    elif args.archive:
        verify_archive(args.archive, toc)
        print(f"Verified {args.archive.name}")
    else:
        print(version)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as error:
        print(f"Release validation failed: {error}", file=sys.stderr)
        sys.exit(1)
