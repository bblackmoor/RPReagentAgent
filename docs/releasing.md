# Versioning and releases

RPReagentAgent follows the commit-count convention used by RP Emote Menu.
The first two version components identify the version series (currently 0.1).
The third normally equals the number of commits reachable from the new commit.

## One-time setup for each clone

Use a full clone, not a shallow checkout, with Python 3 available. Enable the
tracked hook in the repository:

    git config --local core.hooksPath .githooks
    git config --get core.hooksPath

The second command should display .githooks. Git does not automatically enable
hooks merely because they are tracked.

## Ordinary commits

Edit, stage, and commit normally. The pre-commit hook calculates the next
build number, automatically creates a changelog entry from the staged file
changes, updates the TOC, stages both metadata files, and validates the result.
It protects tagged changelog entries, rejects already-used release tags and
rejects unstaged changes to either metadata file. Metadata and hooks use LF
line endings on Windows.

To supply descriptive notes, stage a first release heading such as
`## Unreleased — Improved transfer handling` with its notes. The hook changes
only that heading to the next build number. An explicitly staged matching
numeric TOC version and changelog entry also provides an override, just as in
RP Emote Menu. Do not amend or rewrite published builds; history changes and
parallel branches can affect commit counts. GitHub web or API commits do not
run local hooks.

Manual preparation and validation:

    python scripts/validate_release.py --prepare-staged
    python scripts/validate_release.py --staged

On Windows, use py -3 if Python is available through the launcher instead.

## Builds and releases

A push to main, pull request, or manual GitHub Actions run validates metadata,
runs Python and Lua regression tests, checks Lua syntax, and produces an
installable RPReagentAgent-<version>.zip with a single top-level addon folder
plus the current release notes. No external packager or dependencies are
required.

To build the identical kind of ZIP locally:

    python scripts/validate_release.py --package

The ZIP is verified against the TOC runtime files and `media/` in
`RPReagentAgent/`, plus the root README, changelog and license. It has a
single top-level addon folder; test scripts and Git metadata are excluded.

To publish a GitHub release, wait for the build of the intended commit to pass,
then create and push an annotated tag named v followed by the exact TOC
version. For example, for version 0.1.4:

    git tag -a v0.1.4 -m "RP Reagent Agent 0.1.4"
    git push origin v0.1.4

Never move existing release tags. Only a matching version tag push invokes
publication; ordinary pushes and manual runs produce artifacts. No CurseForge
upload is configured for this fork.
