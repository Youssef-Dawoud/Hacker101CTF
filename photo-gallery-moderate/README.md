# Photo Gallery

**Difficulty:** Moderate · **Skill(s):** Web

## Flag 0 — SQL injection leading to arbitrary file read

Looking at the page source, I noticed images were being loaded via a
request like `fetch?id=3` — an `id` parameter shaped exactly like
something that gets dropped straight into a query, so that's where I
focused first.

The challenge hint mentioned the app runs on the
`uwsgi-nginx-flask-docker` base image, which told me two things: the
backend is Python/Flask, and there's a good chance the entrypoint file
is named `main.py`. Combining that with the injectable `id` parameter,
I tried:

```
id=500 UNION SELECT 'main.py'
```

`id=500` doesn't match any real row, so the original half of the query
returns nothing — but the `UNION SELECT 'main.py'` forces the result
set to contain that literal string instead. Since the app appears to
take whatever comes back from the query and use it directly to locate
and serve a file, feeding it a filename instead of a real image
reference turned this SQL injection into an arbitrary file read. The
response came back as the contents of the app's own `main.py`, and the
flag was sitting right there in the source.

**Takeaway:** the vulnerability wasn't just "unsanitized input" in the
abstract — the interesting part was that the query result was trusted
enough to be used as a filesystem path afterward, which is what turned
a fairly ordinary UNION-based SQLi into full source disclosure.

## Status

Flag 0 is solved. Still working through the rest of this challenge —
I'll add more flags here as I get them.
