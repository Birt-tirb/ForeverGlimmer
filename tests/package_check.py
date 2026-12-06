"""Check the actual WoW install layout and files the user receives."""
from pathlib import Path, PurePosixPath
import hashlib
import struct
import sys
import zipfile

cwd = Path(__file__).resolve().parents[1]
src = cwd/"ForeverGlimmer"
art = src / "Art"
keys = {"quest", "interact", "herb", "ore", "treasure", "loot", "fish"}
files = {p.relative_to(src).as_posix():p.read_bytes() for p in src.rglob("*") if p.is_file()}
files["LICENSE"] = (cwd/"LICENSE").read_bytes()
assert {p.stem for p in art.glob("*.tga")} == keys
assert len({hashlib.sha256(files["Art/"+k+".tga"]).digest() for k in keys})==7
for k in keys:
    data = files["Art/"+k+".tga"]
    image_id_length, color_map, image_type = data[:3]
    width,height,bpp,desc = struct.unpack_from("<HHBB",data,12)
    assert (image_id_length,color_map,image_type,width,height,bpp,desc&0xf)==(0,0,2,128,128,32,8), k
    assert len(data) == 18+width*height*4
    alpha = data[18+3:18+width*height*4:4]
    assert min(alpha)==0 and max(alpha)==255 and len(set(alpha))>20, k
    coverage=sum(x>30 for x in alpha)/(width*height)
    assert 0.04 < coverage < 0.90, k
    assert all(alpha[i]==0 for i in [0,width-1,len(alpha)-width,len(alpha)-1]), k
toc = files["ForeverGlimmer.toc"].decode("utf-8-sig").splitlines()
assert "## Interface: 16001" in toc
assert "## SavedVariables: ForeverGlimmerDB" in toc
assert [x for x in toc if x.strip() and not x.startswith("#")] == [
    "Detection.lua","Interaction.lua","Placement.lua","Main.lua","Panel.lua","Options.lua",
    "Minimap.lua","NativeIcon.lua","QuestKills.lua","QuestPlates.lua","QuestObjects.lua"]
print("Seven distinct transparent 128 x 128 TGA glyphs and TOC verified")
version = next(line.split(":",1)[1].strip() for line in toc if line.startswith("## Version:"))
path = Path(sys.argv[1]) if len(sys.argv)>1 else cwd/"dist"/f"ForeverGlimmer-{version}.zip"
with zipfile.ZipFile(path) as release:
    assert release.testzip() is None, path
    names=[n for n in release.namelist() if not n.endswith("/")]
    assert len(names)==len(set(names))
    assert all(PurePosixPath(n).parts[0]=="ForeverGlimmer" and ".." not in PurePosixPath(n).parts for n in names)
    actual={n.split("/",1)[1] for n in names}
    assert set(files)==actual, (set(files)-actual, actual-set(files))
    assert all(release.read("ForeverGlimmer/"+name)==body for name,body in files.items())
print(path.name, len(names), "entries and CRCs verified")
