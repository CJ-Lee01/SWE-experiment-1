# Experiment 003 · Add-only todos

From this directory, run `python app.py` and open http://127.0.0.1:8000/.
Python 3.13 includes all the runtime dependencies. The local demo stores
one shared list in `todos.db` beside the script. Anyone who can reach it
can read and append. There are no accounts, edits, completion flags or deletes.

## Check the experiment

With elan and Lean 4.37.1 installed, run `python verify.py`. It checks
Security.lean and Html.lean, regenerates the SQL and HTML escape table in a temporary directory, compares it
with queries.json and html-escapes.json, and runs the HTTP and SQLite tests. To intentionally
refresh the checked-in SQL after reviewing a change, run
`lean +leanprover/lean4:v4.37.1 --run Security.lean`.

## What is proved?

For any fixed operation and any two Lean strings, the SQL source sent by
the modeled plan is identical. The insert must also be exactly
`INSERT INTO todos (title) VALUES (?)` with the supplied title as the
sole bound value. This second clause rules out a builder that simply
discards the title. Initialization and listing take no parameters.

The title in the model is the decoded, trimmed form value. The application
rejects blank titles and form bodies over 64 KiB. The HTTP route selects
the operation. No request field selects a query.

Lean generates the statement strings used by Python. The proof ends at
the modeled call. We trust the local files, the Python adapter to pass
the parameters separately, and SQLite to treat bound text as data.
Integration tests check that boundary on examples. They do not extend
the theorem to the Python runtime or database engine.

## XSS prevention in HTML text

The page inserts titles inside li elements and error messages inside p
elements. For these ordinary HTML text positions, Html.lean proves that
every escaped string is free of literal less-than signs. This prevents
the value from starting a tag or closing its enclosing element. A character
reference such as &lt; produces text during HTML parsing and is never
reparsed as a tag by this page.

Lean emits html-escapes.json and proves that characters outside its keys
pass through unchanged. Python applies the table once with str.translate.
Regenerate it with `lean +leanprover/lean4:v4.37.1 --run Html.lean`.

The proof assumes a trusted template, correct Python translation and
standard HTML parsing. It does not cover attributes, URLs, CSS, JavaScript
or later reinterpretation of text as HTML. test_xss.py compares parsed
structure and recovered text after restart and on validation errors using
Python's HTMLParser. It also checks the script-blocking policy header.
Browser execution and policy enforcement are outside these tests.
