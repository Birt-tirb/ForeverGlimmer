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


def vorbis_audio(name, data):
    # Check whole Ogg pages, excluding serial numbers, checksums and Vorbis
    # metadata when comparing alerts. Different tags can hide duplicate audio.
    at = flags = 0
    audio = bytearray()
    while at < len(data):
        require(data[at:at+5] == b"OggS\x00" and at + 27 <= len(data), f"Invalid Ogg page: {name}")
        flags, granule = struct.unpack_from("<Bq", data, at+5)
        start = at + 27 + data[at+26]
        end = start + sum(data[at+27:start])
        require(end <= len(data), f"Truncated Ogg page: {name}")
        if at == 0:
            require(flags == 2 and data[start:end].startswith(b"\x01vorbis"), f"Invalid Vorbis header: {name}")
        elif flags & 4:
            require(end == len(data) and granule > 0, f"Invalid Ogg ending: {name}")
        # Vorbis audio packets start on a new page after the setup header.
        if granule > 0:
            audio.extend(data[start:end])
        at = end
    require(audio and flags & 4, f"Missing Vorbis audio or ending: {name}")
    return hashlib.sha256(audio).digest()


root = Path(__file__).resolve().parents[1]
src = root / "ForeverGlimmer"
# Keep this contract independent of the builder and the source directory contents.
modules = [
    "Treasures.lua", "Detection.lua", "Interaction.lua", "Placement.lua", "Sounds.lua", "Main.lua",
    "Panel.lua", "Options.lua",
    "Minimap.lua", "NativeIcon.lua", "QuestKills.lua", "QuestPlates.lua", "QuestSources.lua", "QuestObjects.lua",
]
icons = [f"Art/{key}.tga" for key in ("quest", "interact", "herb", "ore", "treasure", "loot", "fish", "mail")]
icons += [path.replace(".tga", suffix + ".tga") for path in icons for suffix in ("-badge", "-gem")]
sounds = [f"Sounds/{kind}-{level}.ogg"
          for kind in ("herb", "ore", "treasure") for level in range(10, 101, 10)]
files = {}
for name in ["ForeverGlimmer.toc", "README.md", "LICENSE", "QuestData-GPL.txt", "QuestData-NOTICE.md", *modules, *icons, *sounds]:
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

require(len({hashlib.sha256(files[name]).digest() for name in icons}) == len(icons), "Duplicate glyphs")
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
print(len(icons), "distinct transparent 128 x 128 TGA glyphs and TOC verified")

require(len({vorbis_audio(name, files[name]) for name in sounds}) == 30, "Duplicate alert audio")
print(len(sounds), "distinct Ogg Vorbis alerts for herbs, ore and treasure verified")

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
