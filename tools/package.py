"""Build and verify the installable Forever Glimmer archive."""
from pathlib import Path
import subprocess
import sys
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile


root = Path(__file__).resolve().parents[1]
addon = root / "ForeverGlimmer"
manifest = (addon / "ForeverGlimmer.toc").read_text(encoding="utf-8-sig")
version = next(line.split(":", 1)[1].strip() for line in manifest.splitlines()
               if line.startswith("## Version:"))
destination = root / "dist" / f"ForeverGlimmer-{version}.zip"
destination.parent.mkdir(exist_ok=True)

with tempfile.TemporaryDirectory(dir=destination.parent) as workspace:
    temporary = Path(workspace) / destination.name
    with ZipFile(temporary, "w", compression=ZIP_DEFLATED) as archive:
        for source in sorted(addon.rglob("*")):
            if source.is_file():
                archive.write(source, source.relative_to(root).as_posix())
        archive.write(root / "LICENSE", f"{addon.name}/LICENSE")
    subprocess.run([sys.executable, str(root / "tests" / "package_check.py"),
                    str(temporary)], check=True)
    temporary.replace(destination)

print(destination)
