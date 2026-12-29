"""Check both Lean proofs, generated artifacts and HTTP integration."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parent
version = (root / "lean-toolchain").read_text().strip()
with tempfile.TemporaryDirectory() as temp:
    for source, artifact in [
        ("Security.lean", "queries.json"),
        ("Html.lean", "html-escapes.json"),
    ]:
        subprocess.run(
            ["lean", "+" + version, "-DwarningAsError=true", "--run", str(root / source)],
            cwd=temp, check=True,
        )
        generated = json.loads((Path(temp) / artifact).read_text(encoding="utf-8"))
        if generated != json.loads((root / artifact).read_text(encoding="utf-8")):
            sys.exit(f"{artifact} differs from {source}. Review changes and regenerate.")
subprocess.run([sys.executable, "-m", "unittest", "-v", "test_app", "test_xss"],
               cwd=root, check=True)
