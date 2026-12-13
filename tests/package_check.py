"""Check the actual WoW install layout and files the user receives."""
import hashlib
from pathlib import Path
import stat
import struct
import sys
import zipfile


def require(condition, detail):
    # This script also gates releases when Python optimisation is enabled.
    if not condition:
        raise ValueError(detail)


root = Path(__file__).resolve().parents[1]
src = root / "ForeverGlimmer"
# Keep this contract independent of the builder and the source directory contents.
modules = [
    "Detection.lua", "Interaction.lua", "Placement.lua", "Main.lua", "Panel.lua", "Options.lua",
    "Minimap.lua", "NativeIcon.lua", "QuestKills.lua", "QuestPlates.lua", "QuestObjects.lua",
]
icons = [f"Art/{key}.tga" for key in ("quest", "interact", "herb", "ore", "treasure", "loot", "fish")]
files = {}
for name in ["ForeverGlimmer.toc", "README.md", "LICENSE", *modules, *icons]:
    source = root / "LICENSE" if name == "LICENSE" else src / name
    require(source.is_file() and source.resolve() == source, f"Missing or linked release file: {name}")
    files[name] = source.read_bytes()
    require(files[name], f"Empty release file: {name}")

toc = files["ForeverGlimmer.toc"].decode("utf-8-sig").splitlines()
require("## Interface: 16001" in toc, "Unexpected interface version")
require("## SavedVariables: ForeverGlimmerDB" in toc, "Missing saved variables")
require([line for line in toc if line.strip() and not line.startswith("#")] == modules,
        "Unexpected TOC module list or load order")
version, = [line.split(":", 1)[1].strip() for line in toc if line.startswith("## Version:")]

require(len({hashlib.sha256(files[name]).digest() for name in icons}) == 7, "Duplicate glyphs")
for name in icons:
    data = files[name]
    require(len(data) == 18 + 128 * 128 * 4, f"Unexpected TGA size: {name}")
    width, height, bpp, desc = struct.unpack_from("<HHBB", data, 12)
    require(data[:3] == bytes((0, 0, 2)) and (width, height, bpp, desc & 0xf) == (128, 128, 32, 8),
            f"Unexpected TGA format: {name}")
    alpha = data[21::4]
    require(min(alpha) == 0 and max(alpha) == 255 and len(set(alpha)) > 20, f"Invalid alpha: {name}")
    coverage = sum(x > 30 for x in alpha) / (width * height)
    require(0.04 < coverage < 0.90, f"Unexpected glyph coverage: {name}")
    require(all(alpha[i] == 0 for i in (0, width - 1, len(alpha) - width, len(alpha) - 1)),
            f"Opaque corner: {name}")
print("Seven distinct transparent 128 x 128 TGA glyphs and TOC verified")

path = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "dist" / f"ForeverGlimmer-{version}.zip"
with zipfile.ZipFile(path) as release:
    expected = {f"ForeverGlimmer/{name}": body for name, body in files.items()}
    names = release.namelist()
    require(len(names) == len(set(names)), "Duplicate ZIP entries")
    actual = set(names)
    require(actual == expected.keys(), f"Unexpected or missing ZIP entries: {actual ^ expected.keys()}")
    for info in release.infolist():
        body = expected[info.filename]
        require(not stat.S_ISLNK(info.external_attr >> 16), f"Linked ZIP entry: {info.filename}")
        # Reading each complete member also verifies its CRC.
        require(info.file_size == len(body) and release.read(info) == body,
                f"ZIP contents differ from source: {info.filename}")
print(path.name, len(names), "entries and CRCs verified")
