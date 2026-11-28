"""Check source, preview, gallery and collection count agreement."""
from collections import Counter
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
readme = (root / "README.md").read_text()
studies = sorted(p.relative_to(root) for p in root.glob("*/lib/*.glsl")
                 if not p.name.startswith("00_"))
cells = Counter(re.findall(r'<a href="([^"]+\.glsl)"><img src="([^"]+)"', readme))
expected = Counter((p.as_posix(), f"previews/{p.parts[0]}/{p.stem}.jpg") for p in studies)
errors = []
if cells != expected:
    errors.append(f"Missing or incorrect cells: {expected - cells}; unexpected: {cells - expected}")
images = {p.relative_to(root).as_posix() for p in (root / "previews").glob("*/*.jpg")}
if images != {image for _, image in expected}:
    errors.append("Preview files differ from study inventory")
if not re.search(rf"^{len(studies)} procedural 3D studies\b", readme, re.M):
    errors.append("README total differs from study inventory")
counts = Counter(p.parts[0] for p in studies)
rows = re.findall(r"^\| \[([^\]]+)\]\(#[^)]+\) \| (\d+) \|", readme, re.M)
if counts != {name.lower(): int(count) for name, count in rows}:
    errors.append("README collection counts differ from study inventory")
if errors:
    sys.exit("\n".join(errors))
print(f"Verified {len(studies)} studies across {len(counts)} collections.")
