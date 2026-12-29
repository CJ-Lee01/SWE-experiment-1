"""Add or list todos in the current directory."""
import sqlite3
import subprocess
import sys
from contextlib import closing
from pathlib import Path

SCHEMA = "CREATE TABLE IF NOT EXISTS todos (id INTEGER PRIMARY KEY, title TEXT NOT NULL)"
INSERT = "INSERT INTO todos (title) VALUES (?)"
LIST = "SELECT id, title FROM todos ORDER BY id"


def add(db, title):
    packet = subprocess.check_output([Path(__file__).with_name("plan.exe"), title])
    if packet != b"\x01" + title.encode("utf-8"):
        raise ValueError("Unexpected statement ID or changed binding")
    db.execute(INSERT, (packet[1:].decode("utf-8"),))


def main(args):
    if args != ["list"] and not (len(args) == 2 and args[0] == "add" and args[1].strip()):
        sys.exit('Usage: python todo.py add "Buy milk" | python todo.py list')
    with closing(sqlite3.connect("todos.db")) as db, db:
        db.execute(SCHEMA)
        if args[0] == "add":
            add(db, args[1])
            print("Added.")
        else:
            for number, title in db.execute(LIST):
                print(f"{number}. {title}")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (sqlite3.Error, OSError, subprocess.CalledProcessError, ValueError) as error:
        sys.exit(f"Todo error: {error}")
