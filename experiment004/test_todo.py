import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch
import todo


class TodoTests(unittest.TestCase):
    def test_persistence(self):
        with tempfile.TemporaryDirectory() as folder:
            def cli(*args):
                return subprocess.run([sys.executable, todo.__file__, *args], cwd=folder,
                    capture_output=True, encoding="utf-8", env=dict(os.environ, PYTHONUTF8="1"))
            self.assertNotEqual(cli("add", "   ").returncode, 0)
            titles = ["Buy milk", "O'Brien; -- ? 漢字", ' Keep "quotes" ']
            for title in titles:
                result = cli("add", title)
                self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(cli("list").stdout, "".join(
                f"{i}. {t}\n" for i, t in enumerate(titles, 1)))
            db = sqlite3.connect(Path(folder) / "todos.db")

            try:
                self.assertEqual(db.execute("SELECT title FROM todos ORDER BY id").fetchall(),
                                 [(t,) for t in titles])
            finally:
                db.close()

    def test_binding(self):
        for title in ["milk", "O'Brien; -- ?", "🔑"]:
            db = Mock()
            todo.add(db, title)
            db.execute.assert_called_once_with("INSERT INTO todos (title) VALUES (?)", (title,))

    def test_reject_changed_plan(self):
        for packet in (b"", b"\x02milk", b"\x01bread"):
            db = Mock()
            with patch("todo.subprocess.check_output", return_value=packet):
                with self.assertRaises(ValueError):
                    todo.add(db, "milk")
            db.execute.assert_not_called()
