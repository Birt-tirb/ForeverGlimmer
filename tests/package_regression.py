"""Exercise the release tools in disposable copies, leaving dist/ untouched."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]


class PackageTests(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)
        self.addon = self.root / "ForeverGlimmer"
        shutil.copytree(ROOT / "ForeverGlimmer", self.addon)
        for name in ("LICENSE", "tools/package.py", "tests/package_check.py"):
            (self.root / name).parent.mkdir(exist_ok=True)
            shutil.copyfile(ROOT / name, self.root / name)

    def run_tool(self, script, *args, error=None):
        result = subprocess.run([sys.executable, "-O", script, *args], cwd=self.root,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if error is None:
            self.assertEqual(result.returncode, 0, result.stdout)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn(error, result.stdout)

    def build(self):
        self.run_tool("tools/package.py")
        archive, = (self.root / "dist").glob("*.zip")
        return archive

    def test_unexpected_local_files_stay_private(self):
        (self.addon / "scratch.txt").write_text("local notes")
        (self.addon / "Art" / "draft.tga").write_bytes(b"draft")
        (self.addon / "Sounds" / "draft.ogg").write_bytes(b"draft")
        archive = self.build()
        with ZipFile(archive) as package:
            self.assertEqual(len(package.namelist()), 73)
            self.assertIn("ForeverGlimmer/Treasures.lua", package.namelist())
            self.assertIn("ForeverGlimmer/Art/mail.tga", package.namelist())
            for level in range(10, 101, 10):
                self.assertIn(f"ForeverGlimmer/Sounds/treasure-{level}.ogg", package.namelist())
            self.assertNotIn("ForeverGlimmer/scratch.txt", package.namelist())
            self.assertNotIn("ForeverGlimmer/Art/draft.tga", package.namelist())
            self.assertNotIn("ForeverGlimmer/Sounds/draft.ogg", package.namelist())
        with ZipFile(archive, "a") as package:
            package.write(self.addon / "scratch.txt", "ForeverGlimmer/scratch.txt")
        self.run_tool("tests/package_check.py", archive, error="scratch.txt")

    def test_missing_sources_do_not_replace_a_good_build(self):
        archive = self.build()
        original = archive.read_bytes()
        for name in ("QuestSources.lua", "QuestData-GPL.txt", "QuestData-NOTICE.md",
                     "Treasures.lua", "QuestKills.lua", "Sounds.lua", "Sounds/herb-10.ogg", "Sounds/ore-100.ogg",
                     "Sounds/treasure-60.ogg", "Art/loot.tga", "Art/mail.tga", "README.md", "../LICENSE"):
            with self.subTest(name=name):
                source = self.addon / name
                content = source.read_bytes()
                source.unlink()
                self.run_tool("tools/package.py", error=source.name)
                self.run_tool("tests/package_check.py", archive, error=source.name)
                self.assertEqual(archive.read_bytes(), original)
                source.write_bytes(content)

    def test_mail_cannot_reuse_the_interact_icon(self):
        art = self.addon / "Art"
        shutil.copyfile(art / "interact.tga", art / "mail.tga")
        self.run_tool("tools/package.py", error="Duplicate glyphs")
        self.assertFalse(list((self.root / "dist").glob("*.zip")))

    def test_reject_invalid_or_duplicate_audio(self):
        sounds = self.addon / "Sounds"
        for name in ("ore-30.ogg", "treasure-30.ogg"):
            with self.subTest(name=name):
                sound = sounds / name
                original = sound.read_bytes()
                sound.write_bytes(original[:-1])
                self.run_tool("tools/package.py", error="Truncated Ogg page")
                shutil.copyfile(sounds / "herb-40.ogg", sound)
                self.run_tool("tools/package.py", error="Duplicate alert audio")
                self.assertFalse(list((self.root / "dist").glob("*.zip")))
                sound.write_bytes(original)

    def test_toc_cannot_silently_drop_a_module(self):
        toc = self.addon / "ForeverGlimmer.toc"
        toc.write_bytes(toc.read_bytes().replace(b"QuestKills.lua", b""))
        self.run_tool("tools/package.py", error="TOC module list")
        self.assertFalse(list((self.root / "dist").glob("*.zip")))

    def test_incomplete_archive_fails_independent_check(self):
        archive = self.build()
        partial = self.root / "partial.zip"
        for missing in ("ForeverGlimmer/QuestKills.lua", "ForeverGlimmer/Art/mail.tga",
                        "ForeverGlimmer/Sounds/treasure-100.ogg"):
            with self.subTest(missing=missing):
                with ZipFile(archive) as package, ZipFile(partial, "w") as output:
                    for name in package.namelist():
                        if name != missing:
                            output.writestr(name, package.read(name))
                self.run_tool("tests/package_check.py", partial, error=missing)


if __name__ == "__main__":
    unittest.main()
