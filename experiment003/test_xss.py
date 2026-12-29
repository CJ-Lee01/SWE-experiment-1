"""Structure and inert-text checks for markup-like todo titles."""

from __future__ import annotations

import tempfile
import unittest
from html.parser import HTMLParser
from pathlib import Path

from test_app import http_call, post_form, running_server

ORDINARY_TITLE = "Ordinary todo"
MARKUP_TITLE = (
    '<em>inert</em> &amp; &#x27; &quot; "double" \'single\' café 漢字 🚀'
)


class _PageParser(HTMLParser):
    """Record tag/attribute structure and recover literal <li> text."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.structure: list[tuple[str, str, tuple[tuple[str, str | None], ...]]] = []
        self.li_texts: list[str] = []
        self._li_parts: list[str] | None = None

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.structure.append(("start", tag, tuple(attrs)))
        if tag == "li":
            self._li_parts = []

    def handle_startendtag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.structure.append(("empty", tag, tuple(attrs)))

    def handle_endtag(self, tag: str) -> None:
        self.structure.append(("end", tag, ()))
        if tag == "li" and self._li_parts is not None:
            self.li_texts.append("".join(self._li_parts))
            self._li_parts = None

    def handle_data(self, data: str) -> None:
        if self._li_parts is not None:
            self._li_parts.append(data)


def _parse(page: str) -> _PageParser:
    parser = _PageParser()
    parser.feed(page)
    parser.close()
    return parser


class XssStructureTests(unittest.TestCase):
    def setUp(self) -> None:
        temp_dir = tempfile.TemporaryDirectory()
        self.addCleanup(temp_dir.cleanup)
        self.ordinary_db = Path(temp_dir.name) / "ordinary.sqlite3"
        self.markup_db = Path(temp_dir.name) / "markup.sqlite3"

    def test_script_policy(self) -> None:
        with running_server(self.ordinary_db) as server:
            for _, headers, _ in (http_call(server.port, "GET"),
                                  post_form(server.port, {"title": ""})):
                directives = headers["content-security-policy"].split("; ")
                self.assertIn("script-src 'none'", directives)

    def test_get_after_restart_matches_ordinary_structure_and_exact_text(self) -> None:
        with running_server(self.ordinary_db) as server:
            self.assertEqual(post_form(server.port, {"title": ORDINARY_TITLE})[0], 303)
            status, _, ordinary_page = http_call(server.port, "GET")
            self.assertEqual(status, 200)

        with running_server(self.markup_db) as server:
            self.assertEqual(post_form(server.port, {"title": MARKUP_TITLE})[0], 303)
            status, _, first_page = http_call(server.port, "GET")
            self.assertEqual(status, 200)

        with running_server(self.markup_db) as server:
            status, _, restarted_page = http_call(server.port, "GET")
            self.assertEqual(status, 200)

        ordinary = _parse(ordinary_page)
        first = _parse(first_page)
        restarted = _parse(restarted_page)
        self.assertEqual(ordinary.li_texts, [ORDINARY_TITLE])
        self.assertEqual(first.li_texts, [MARKUP_TITLE])
        self.assertEqual(restarted.li_texts, [MARKUP_TITLE])
        self.assertEqual(first.structure, ordinary.structure)
        self.assertEqual(restarted.structure, ordinary.structure)
        self.assertNotIn("<em>", restarted_page)

    def test_400_form_response_matches_ordinary_structure_and_exact_text(self) -> None:
        with running_server(self.ordinary_db) as server:
            self.assertEqual(post_form(server.port, {"title": ORDINARY_TITLE})[0], 303)
            status, _, ordinary_page = post_form(server.port, {"title": ""})
            self.assertEqual(status, 400)

        with running_server(self.markup_db) as server:
            self.assertEqual(post_form(server.port, {"title": MARKUP_TITLE})[0], 303)
            status, _, page = post_form(server.port, {"title": ""})
            self.assertEqual(status, 400)

        ordinary = _parse(ordinary_page)
        markup = _parse(page)
        self.assertEqual(ordinary.li_texts, [ORDINARY_TITLE])
        self.assertEqual(markup.li_texts, [MARKUP_TITLE])
        self.assertEqual(markup.structure, ordinary.structure)
        self.assertIn("Title cannot be blank.", page)
        self.assertNotIn("<em>", page)


if __name__ == "__main__":
    unittest.main()
