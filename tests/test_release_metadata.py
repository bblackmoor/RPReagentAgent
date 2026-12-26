"""Release metadata regression tests using isolated real Git repositories."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from zipfile import ZipFile

HERE = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("release", HERE / "scripts/validate_release.py")
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


class VersionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.original_root = release.ROOT
        release.ROOT = self.root
        self.addCleanup(setattr, release, "ROOT", self.original_root)
        self.git("init", "-q")
        self.git("config", "user.name", "Release test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "core.autocrlf", "false")
        self.git("config", "commit.gpgsign", "false")
        self.git("config", "core.hooksPath", ".test-no-hooks")
        self.write(release.TOC, "## Version: 0.1.1\ncore/Core.lua\n")
        self.write(release.CHANGELOG, "# RP Reagent Agent Changelog\n\n## 0.1.1 — Initial\n\n- Original notes.\n")
        self.write("RPReagentAgent/core/Core.lua", "-- initial\n")
        self.git("add", ".")
        self.git("commit", "-qm", "Initial")

    def git(self, *args):
        result = subprocess.run(["git", *args], cwd=self.root, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout.strip()

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("w", encoding="utf-8", newline="\n") as stream:
            stream.write(text)

    def staged_change(self):
        self.write("RPReagentAgent/core/Core.lua", "-- updated\n")
        self.git("add", "RPReagentAgent/core/Core.lua")

    def check_version(self, expected):
        self.assertEqual(release.validate(release.index(release.TOC), release.index(release.CHANGELOG))[0], expected)

    def test_automatic_count_and_generated_notes(self):
        self.staged_change()
        self.assertEqual(release.prepare(), "0.1.2")
        self.check_version("0.1.2")
        self.assertIn("- Update \x60RPReagentAgent/core/Core.lua\x60.", release.index(release.CHANGELOG))
        self.assertIn("- Original notes.", release.index(release.CHANGELOG))
        self.assertNotIn(b"\r\n", (self.root / release.TOC).read_bytes())
        self.assertEqual(self.git("diff", "--name-only"), "")
        self.git("commit", "-qm", "Prepared")
        self.assertEqual(self.git("rev-list", "--count", "HEAD"), "2")
        self.write("RPReagentAgent/core/Core.lua", "-- next change\n")
        self.git("add", "RPReagentAgent/core/Core.lua")
        self.assertEqual(release.prepare(), "0.1.3")

    def test_handwritten_unreleased_notes(self):
        self.staged_change()
        old = release.read(release.CHANGELOG)
        self.write(release.CHANGELOG, old.replace("## 0.1.1", "## Unreleased — Next\n\n- Handwritten.\n\n## 0.1.1", 1))
        self.git("add", release.CHANGELOG)
        self.assertEqual(release.prepare(), "0.1.2")
        self.assertIn("## 0.1.2 — Next", release.index(release.CHANGELOG))
        self.assertIn("- Handwritten.", release.index(release.CHANGELOG))
        self.assertIn("- Original notes.", release.index(release.CHANGELOG))

    def test_explicit_matching_version_preserved(self):
        self.staged_change()
        self.write(release.TOC, "## Version: 0.2.42\ncore/Core.lua\n")
        self.write(release.CHANGELOG, "## 0.2.42 — Manual build\n\n- Custom notes.\n\n" + release.read(release.CHANGELOG))
        self.git("add", release.TOC, release.CHANGELOG)
        self.assertEqual(release.prepare(), "0.2.42")

    def test_repeated_preparation_is_idempotent(self):
        self.staged_change()
        self.assertEqual(release.prepare(), "0.1.2")
        prepared = release.index(release.CHANGELOG)
        self.assertEqual(release.prepare(), "0.1.2")
        self.assertEqual(release.index(release.CHANGELOG), prepared)

    def test_partial_metadata_edits_rejected(self):
        self.staged_change()
        self.write(release.CHANGELOG, release.read(release.CHANGELOG) + "\n- Unstaged.\n")
        with self.assertRaisesRegex(ValueError, "unstaged"):
            release.prepare()
        self.check_version("0.1.1")
        self.assertIn("Unstaged", release.read(release.CHANGELOG))
        self.assertNotIn("Unstaged", release.index(release.CHANGELOG))

    def test_tagged_notes_immutable(self):
        self.git("tag", "v0.1.1")
        self.staged_change()
        self.write(release.CHANGELOG, release.read(release.CHANGELOG).replace("Original notes.", "Rewritten."))
        self.git("add", release.CHANGELOG)
        with self.assertRaisesRegex(ValueError, "Tagged changelog"):
            release.prepare()

    def test_existing_tag_rejected(self):
        self.git("tag", "v0.1.2")
        self.staged_change()
        with self.assertRaisesRegex(ValueError, "already has a release tag"):
            release.prepare()

    def test_shallow_history_rejected(self):
        old = self.root
        with tempfile.TemporaryDirectory() as target:
            subprocess.run(["git", "clone", "--depth", "1", old.as_uri(), target], check=True,
                           capture_output=True)
            release.ROOT = Path(target)
            try:
                self.staged_change_at(Path(target))
                with self.assertRaisesRegex(ValueError, "full Git history"):
                    release.prepare()
            finally:
                release.ROOT = old

    def staged_change_at(self, root):
        (root / "RPReagentAgent/core/Core.lua").write_text("-- changed\n", encoding="utf-8")
        subprocess.run(["git", "add", "RPReagentAgent/core/Core.lua"], cwd=root, check=True)

    def test_mismatched_metadata_and_tag_rejected(self):
        toc = release.read(release.TOC)
        notes = release.read(release.CHANGELOG)
        with self.assertRaisesRegex(ValueError, "must match"):
            release.validate(toc, notes.replace("0.1.1", "0.1.2"))
        with self.assertRaisesRegex(ValueError, "Tag must"):
            release.validate(toc, notes, "refs/tags/v0.1.2")

    def test_package_requires_media(self):
        for name in ("LICENSE", "README.md"):
            self.write(name, "test payload")
        toc = release.read(release.TOC)
        with self.assertRaisesRegex(ValueError, "Missing addon media directory"):
            release.expected_files(toc)
        (self.root / "RPReagentAgent/media").mkdir()
        with self.assertRaisesRegex(ValueError, "Empty addon media directory"):
            release.expected_files(toc)

    def test_package_manifest_and_byte_validation(self):
        for name in ("LICENSE", "README.md", "RPReagentAgent/media/icon.tga"):
            self.write(name, "test payload")
        toc = release.read(release.TOC)
        expected = release.expected_files(toc)
        self.assertEqual(set(expected), {
            "RPReagentAgent/RPReagentAgent.toc",
            "RPReagentAgent/core/Core.lua",
            "RPReagentAgent/media/icon.tga",
            "RPReagentAgent/CHANGELOG.md",
            "RPReagentAgent/LICENSE",
            "RPReagentAgent/README.md",
        })
        self.assertEqual(expected["RPReagentAgent/media/icon.tga"], b"test payload")
        path = self.root / "test.zip"
        with ZipFile(path, "w") as archive:
            for name, data in expected.items():
                archive.writestr(name, data)
        release.verify_archive(path, toc)
        with ZipFile(path, "a") as archive:
            archive.writestr("RPReagentAgent/tests/test.lua", "not runtime")
        with self.assertRaisesRegex(ValueError, "manifest"):
            release.verify_archive(path, toc)


if __name__ == "__main__":
    unittest.main()
