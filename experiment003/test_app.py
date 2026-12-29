"""HTTP-level tests for the experiment003 Todo server."""

from __future__ import annotations

import http.client
import sqlite3
import sys
import tempfile
import threading
import unittest
from contextlib import contextmanager
from pathlib import Path
from unittest import mock
from urllib.parse import urlencode

PROJECT_DIR = Path(__file__).resolve().parent
if str(PROJECT_DIR) not in sys.path:
    sys.path.insert(0, str(PROJECT_DIR))

import app  # noqa: E402


def http_call(
    port: int,
    method: str,
    path: str = "/",
    body: bytes | None = None,
    headers: dict[str, str] | None = None,
) -> tuple[int, dict[str, str], str]:
    connection = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
    try:
        connection.request(method, path, body=body, headers=headers or {})
        response = connection.getresponse()
        payload = response.read()
        response_headers = {key.lower(): value for key, value in response.getheaders()}
        return response.status, response_headers, payload.decode("utf-8", "replace")
    finally:
        connection.close()


def post_form(
    port: int,
    fields: dict[str, str] | list[tuple[str, str]] | None = None,
    *,
    raw_body: str | bytes | None = None,
    content_type: str | None = "application/x-www-form-urlencoded",
) -> tuple[int, dict[str, str], str]:
    if raw_body is None:
        raw_body = urlencode(fields or [], doseq=True)
    body = raw_body.encode("utf-8") if isinstance(raw_body, str) else raw_body
    headers: dict[str, str] = {}
    if content_type is not None:
        headers["Content-Type"] = content_type
    return http_call(port, "POST", "/", body=body, headers=headers)


class ServerHarness:
    def __init__(self, db_path: Path) -> None:
        self.httpd = app.create_server(host="127.0.0.1", port=0, db_path=db_path)
        self.port = self.httpd.server_address[1]
        self.thread = threading.Thread(
            target=self.httpd.serve_forever,
            kwargs={"poll_interval": 0.01},
            daemon=True,
        )
        self.thread.start()

    def stop(self) -> None:
        self.httpd.shutdown()
        self.httpd.server_close()
        self.thread.join(timeout=5)


@contextmanager
def running_server(db_path: Path):
    harness = ServerHarness(db_path)
    try:
        yield harness
    finally:
        harness.stop()


class RecordingConnection:
    def __init__(self, inner: sqlite3.Connection, calls: list[tuple[str, object]]) -> None:
        self._inner = inner
        self._calls = calls

    def execute(self, sql: str, parameters: tuple[object, ...] = ()):
        self._calls.append((sql, parameters))
        return self._inner.execute(sql, parameters)

    def commit(self) -> None:
        self._inner.commit()

    def close(self) -> None:
        self._inner.close()


class TodoAppTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp_dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp_dir.cleanup)
        self.db_path = Path(self.temp_dir.name) / "todos.sqlite3"

    def test_add_list_and_persistence_across_restart(self) -> None:
        with running_server(self.db_path) as server:
            status, headers, page = http_call(server.port, "GET")
            self.assertEqual(status, 200)
            self.assertIn("text/html", headers["content-type"])
            self.assertIn("charset=utf-8", headers["content-type"].lower())
            self.assertIn('method="post"', page)
            self.assertIn("No todos yet.", page)

            status, headers, _ = post_form(server.port, {"title": "Zebra first"})
            self.assertEqual(status, 303)
            self.assertEqual(headers.get("location"), "/")

            status, _, _ = post_form(server.port, {"title": "Omega second"})
            self.assertEqual(status, 303)

            status, _, page = http_call(server.port, "GET")
            self.assertEqual(status, 200)
            self.assertLess(page.index("Zebra first"), page.index("Omega second"))

        self.assertTrue(self.db_path.is_file())

        with running_server(self.db_path) as server:
            status, _, page = http_call(server.port, "GET")
            self.assertEqual(status, 200)
            self.assertIn("Zebra first", page)
            self.assertIn("Omega second", page)
            self.assertLess(page.index("Zebra first"), page.index("Omega second"))

            status, _, _ = post_form(server.port, {"title": "Third after restart"})
            self.assertEqual(status, 303)
            status, _, page = http_call(server.port, "GET")
            self.assertEqual(status, 200)
            self.assertLess(page.index("Omega second"), page.index("Third after restart"))

    def test_special_text_is_html_escaped(self) -> None:
        title = "<script>alert(\"x & 'y'\")</script> café 漢字"
        expected = (
            "&lt;script&gt;alert(&quot;x &amp; &#x27;y&#x27;&quot;)&lt;/script&gt; "
            "café 漢字"
        )
        with running_server(self.db_path) as server:
            status, _, _ = post_form(server.port, {"title": title})
            self.assertEqual(status, 303)

            status, _, page = http_call(server.port, "GET")
            self.assertEqual(status, 200)
            self.assertIn(f"<li>{expected}</li>", page)
            self.assertNotIn("<script>alert", page)

    def test_rejects_blank_and_malformed_forms(self) -> None:
        with running_server(self.db_path) as server:
            invalid_forms: list[dict[str, object]] = [
                {"fields": {"title": ""}},
                {"fields": {"title": "   \t\n"}},
                {"fields": {"other": "Not inserted"}},
                {"fields": [("title", "a"), ("title", "b")]},
                {"fields": [("title", "ok"), ("extra", "1")]},
                {"raw_body": "garbage"},
                {"raw_body": "title=%FF"},
                {"raw_body": "title=%ZZ"},
                {"raw_body": b"title=\xff"},
                {"raw_body": "title=Not%20inserted", "content_type": "text/plain"},
                {"raw_body": "title=Not%20inserted", "content_type": None},
            ]
            for case in invalid_forms:
                with self.subTest(case=case):
                    status, _, _ = post_form(
                        server.port,
                        case.get("fields"),  # type: ignore[arg-type]
                        raw_body=case.get("raw_body"),  # type: ignore[arg-type]
                        content_type=case.get("content_type", "application/x-www-form-urlencoded"),  # type: ignore[arg-type]
                    )
                    self.assertEqual(status, 400)

            status, _, _ = http_call(
                server.port,
                "POST",
                "/",
                body=b"title=Not%20inserted",
                headers={
                    "Content-Type": "application/x-www-form-urlencoded",
                    "Content-Length": "not-a-number",
                },
            )
            self.assertEqual(status, 400)

            status, _, page = http_call(server.port, "GET")
            self.assertEqual(status, 200)
            self.assertIn("No todos yet.", page)
            self.assertNotIn("Not inserted", page)
            self.assertNotIn("Not%20inserted", page)

            status, _, _ = post_form(server.port, {"title": "Valid after errors"})
            self.assertEqual(status, 303)
            status, _, page = http_call(server.port, "GET")
            self.assertIn("Valid after errors", page)

    def test_execute_boundary_records_sql_and_parameters(self) -> None:
        queries = app.load_queries()
        self.assertTrue({"init", "add", "list"}.issubset(queries))

        with running_server(self.db_path) as server:
            status, _, _ = post_form(server.port, {"title": "Baseline"})
            self.assertEqual(status, 303)

            marker = "Robert'); DROP TABLE todos;-- <script>"
            calls: list[tuple[str, object]] = []

            def recording_connect(db_path: Path | None = None):
                path = app.DB_PATH if db_path is None else Path(db_path)
                return RecordingConnection(sqlite3.connect(path), calls)

            with mock.patch.object(app, "connect_db", recording_connect):
                status, _, _ = post_form(server.port, {"title": marker})
                self.assertEqual(status, 303)
                status, _, page = http_call(server.port, "GET")
                self.assertEqual(status, 200)

            add_calls = [(sql, params) for sql, params in calls if sql == queries["add"]]
            self.assertEqual(len(add_calls), 1)
            add_sql, add_params = add_calls[0]
            self.assertIsInstance(add_params, tuple)
            self.assertEqual(add_params, (marker,))
            self.assertNotIn(marker, add_sql)

            list_calls = [(sql, params) for sql, params in calls if sql == queries["list"]]
            self.assertGreaterEqual(len(list_calls), 1)
            for _, params in list_calls:
                self.assertIsInstance(params, tuple)
                self.assertEqual(params, ())

            for sql, _ in calls:
                self.assertNotIn(marker, sql)

            self.assertIn("Baseline", page)
            self.assertIn("&lt;script&gt;", page)
            self.assertNotIn("<script>", page)

    def test_unknown_path_and_method_errors(self) -> None:
        with running_server(self.db_path) as server:
            status, _, _ = http_call(server.port, "GET", "/missing")
            self.assertEqual(status, 404)

            status, headers, _ = http_call(server.port, "PUT", "/", body=b"")
            self.assertEqual(status, 405)
            self.assertEqual(headers.get("allow"), "GET, POST")


if __name__ == "__main__":
    unittest.main()
