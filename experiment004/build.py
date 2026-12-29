"""Compile the executable subset of src/lib.rt with Rust, without proof checking."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parent
source = (root / "src/lib.rt").read_text(encoding="utf-8")
body = "\n".join(line for line in source.splitlines()
                 if not line.strip().startswith(("#[total]", "ensures ")))
adapter = """
fn main() {
    use std::io::Write;
    let title = std::env::args().nth(1).unwrap();
    let (id, value) = plan(title.as_bytes());
    let mut out = std::io::stdout().lock();
    out.write_all(&[id]).unwrap();
    out.write_all(value).unwrap();
}
"""
subprocess.run(["rustc", "--edition=2021", "-", "-o", "plan.exe"],
               input=(body + adapter).encode(), cwd=root, check=True)
