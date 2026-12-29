"""Cross-check SQL byte contracts against the C harness's three inputs."""
from pathlib import Path
import re

rattle = Path("src/main.rt").read_text()
model = Path("harness.c").read_text()
for name, operation in [("init", "init"), ("insert", "add"), ("list", "list")]:
    literal = re.search(r'char ' + name + r'\[\] = "([^"\\]+)";', model).group(1)
    contract = re.search(r'fn todo_' + operation + r'\([^;]+?sql.now ≡ \[ ([0-9, ]+) \]', rattle)
    if bytes(map(int, contract.group(1).split(","))) != literal.encode() + (
            b"" if operation == "add" else b"\0"):
        raise SystemExit(f"Different SQL in the {operation} contract and C harness")
print("All three SQL contracts agree with the model checker inputs.")
