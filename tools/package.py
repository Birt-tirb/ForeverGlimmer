"""Build and verify the installable Forever Glimmer archive."""
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile


root = Path(__file__).resolve().parents[1]
addon = root / "ForeverGlimmer"
manifest = (addon / "ForeverGlimmer.toc").read_text(encoding="utf-8-sig").splitlines()
version, = [line.split(":", 1)[1].strip() for line in manifest if line.startswith("## Version:")]
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
    raise ValueError("Expected a numeric major.minor.patch version in ForeverGlimmer.toc")

# Only stage modules named in the TOC and the addon's fixed resources. The
# independent archive check also verifies the full, ordered module list.
modules = [line.strip() for line in manifest if line.strip() and not line.startswith("#")]
if not all(re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*\.lua", name) for name in modules):
    raise ValueError("Expected plain Lua module names in ForeverGlimmer.toc")
icons = ("fish", "herb", "interact", "loot", "mail", "ore", "quest", "treasure")
icons = tuple(key + suffix for key in icons for suffix in ("", "-badge", "-gem"))
sources = {name: addon / name for name in ("ForeverGlimmer.toc", "README.md", *modules)}
sources.update({f"Art/{key}.tga": addon / "Art" / f"{key}.tga" for key in icons})
for kind in ("herb", "ore", "treasure"):
    for level in range(10, 101, 10):
        sound = f"Sounds/{kind}-{level}.ogg"
        sources[sound] = addon / sound
sources["LICENSE"] = root / "LICENSE"
for name in ("QuestData-GPL.txt", "QuestData-NOTICE.md"):
    sources[name] = addon / name
for source in sources.values():
    if not source.is_file() or source.resolve() != source or not source.stat().st_size:
        raise ValueError(f"Missing, linked or empty release file: {source.relative_to(root)}")

destination = root / "dist" / f"ForeverGlimmer-{version}.zip"
destination.parent.mkdir(exist_ok=True)

with tempfile.TemporaryDirectory(dir=destination.parent) as workspace:
    temporary = Path(workspace) / destination.name
    with ZipFile(temporary, "w", compression=ZIP_DEFLATED) as archive:
        for name, source in sorted(sources.items()):
            archive.write(source, f"{addon.name}/{name}")
    subprocess.run([sys.executable, str(root / "tests" / "package_check.py"),
                    str(temporary)], check=True)
    temporary.replace(destination)

print(destination)
