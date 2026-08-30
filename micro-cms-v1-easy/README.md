# Micro-CMS v1

**Difficulty:** Easy · **Skill(s):** Web

A small CMS app — create pages, edit them, view them. Four flags, four
different bugs.

## Flag 0 — Broken access control on page IDs

I started by creating a couple of pages through the normal UI and
noticed the page IDs in the URL increment by one each time. That's an
obvious thing to poke at, so I started walking the ID space by hand.
One ID came back "forbidden" rather than 404 — which told me the page
exists but I'm just not allowed to view it normally, not that it
doesn't exist. Since the app exposes an `edit/<id>` route for pages I
*do* own, I tried the same pattern against the forbidden ID directly.
There was no ownership check on the edit route, so it let me straight
in — and editing/viewing that page gave me the flag.

## Flag 1 — SQL injection via the page ID

Same ID parameter, different angle: I tried breaking it with typical
SQLi probe characters in the URL. The app didn't handle it gracefully
— the response leaked data straight out of the underlying query,
including the flag. No need for a full blind/time-based injection
here; the error behavior alone was enough to confirm and exploit it.

## Flag 2 — Stored XSS in title/body

The CMS has a "Testing" page that's editable, which is basically an
invitation to try injection. I set both the title and the body to
`<h1>Hi</h1>` to check whether the fields render as HTML or get
escaped. They rendered as HTML — no sanitization on either field — so
I upgraded the payload enough to pop an `alert()`. It fired
immediately when the page loaded, confirming stored XSS, and the
challenge handed me the flag as soon as the alert executed.

## Flag 3 — Stored XSS via an event-handler attribute

Once I knew tags weren't sanitized, the obvious follow-up was: are
*attributes* sanitized either? I added a
`<button onclick="alert(1)">click me</button>` to a page. It wasn't
stripped, which means the filtering (if any) is only looking for
specific tags/keywords and not inline event handlers. That gap was
enough — the flag showed up directly in the page source next to the
injected button.

**Takeaway:** this app's input handling had no real allowlist/escaping
strategy — it was checking for some obviously bad patterns but missed
whole categories (event handler attributes, raw tag injection). Once
one XSS vector works, it's worth checking several encodings/vectors
rather than stopping at the first one.
