#!/usr/bin/env bash
# One-time setup: clean up Hacker101CTF write-ups and git-init the repo.
# Run this FROM INSIDE the Hacker101CTF folder: bash setup_repo.sh
# (This script only creates the local git repo/commit. Push commands are
# printed separately — see the chat message.)
set -euo pipefail

echo "== Renaming challenge folders (name + difficulty, slugified) =="

declare -A RENAMES=(
  ["A little something to get you started - Trivial"]="a-little-something-to-get-you-started-trivial"
  ["Micro-CMS v1 - Easy"]="micro-cms-v1-easy"
  ["Micro-CMS v2 - Moderate"]="micro-cms-v2-moderate"
  ["Photo Gallery - Moderate"]="photo-gallery-moderate"
  ["Postbook - Easy"]="postbook-easy"
)

for old in "${!RENAMES[@]}"; do
  new="${RENAMES[$old]}"
  if [ -d "$old" ]; then
    mv "$old" "$new"
    echo "  $old -> $new"
  elif [ -d "$new" ]; then
    echo "  $new already renamed, skipping"
  else
    echo "  WARNING: could not find '$old' or '$new', skipping"
  fi
done

echo "== Writing per-challenge README.md files =="

rm -f "a-little-something-to-get-you-started-trivial/sol.txt"
cat > "a-little-something-to-get-you-started-trivial/README.md" << 'EOF'
# A Little Something to Get You Started

**Difficulty:** Trivial · **Skill(s):** Web

## My approach

First thing I do on any web challenge is check the page source before
touching anything else — a lot of "trivial" flags are just sitting
there in plain sight. That held up here: the source had an inline
style block referencing an image that isn't linked anywhere else on
the page:

```html
<style>
  body: {
    background-image: url("background.png");
  }
</style>
```

Nothing about that markup is functional — it's malformed CSS — but it
told me a file called `background.png` exists on the server and is
presumably served statically. So I requested it directly instead of
going through the page.

## Result

The image was reachable with no access control at all, and opening it
revealed the flag. The lesson I took from this one: always check what
a page *references*, not just what it *renders* — unlinked or
"decorative" resources are often not access-controlled the way the
main page is.
EOF

rm -f "micro-cms-v1-easy/sol.txt"
cat > "micro-cms-v1-easy/README.md" << 'EOF'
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
EOF

rm -f "micro-cms-v2-moderate/sol.txt"
cat > "micro-cms-v2-moderate/README.md" << 'EOF'
# Micro-CMS v2

**Difficulty:** Moderate · **Skill(s):** Web

A follow-up to v1 with authentication added — so the bug classes shift
from "no auth at all" to "auth that doesn't hold up."

## Flag 0 — SQL injection login bypass

Editing or creating pages now requires logging in, so the login form
was the obvious first target. I tried the classic single-quote probe
in both the username and password fields (`'` / `'`) and got an
internal server error back — a strong signal the input is going
straight into a SQL query unescaped.

From the error behavior, the query looked like:

```sql
SELECT password FROM admins WHERE username = '{userinput}'
```

with the app then comparing the returned password against whatever I
submitted. If I control the `SELECT`, I can just make it return a
password I already know. So I set:

```
username: ' UNION SELECT 'hello' AS PASSWORD#
password: hello
```

The `#` comments out the rest of the original query, the `UNION`
makes the query return the literal string `hello` as the password
column, and then my submitted password (`hello`) matches it. That was
enough to log in as admin without knowing any real credentials, which
unlocked a previously private page containing the first flag.

## Flag 1 — Auth check missing on the wrong HTTP method

While logged out, browsing straight to the edit-article page
(`GET`) correctly redirects to the login page — so on the surface the
route looks protected. But that's usually a sign the check was added
in one place and not consistently enforced everywhere, so I tried
resubmitting the exact same request as a `POST` instead of a `GET`.
The redirect didn't happen — the auth check was apparently only wired
up for the `GET` handler — and the `POST` went through and returned
the flag.

## Flag 2 — Confirming and exploiting the SQLi with sqlmap

Having already proven the login form was injectable by hand, I wanted
to see what else was reachable through it, so I captured the login
request and handed it to `sqlmap` to automate enumeration:

```bash
python3 sqlmap.py -r request.txt -D level2 -T admins --dump --timeless --batch
```

That dumped the `admins` table directly, including a real
username/password pair. Logging in with those actual credentials (as
opposed to the UNION trick from Flag 0) surfaced the second flag.

**Takeaway:** the same root cause — unsanitized input in the login
query — was worth exploiting twice: once manually to prove and abuse
it quickly, and once with tooling to see the full blast radius.
EOF

rm -f "photo-gallery-moderate/sol.txt"
cat > "photo-gallery-moderate/README.md" << 'EOF'
# Photo Gallery

**Difficulty:** Moderate · **Skill(s):** Web

## Status

I haven't solved this one yet — no write-up to show here. I'm keeping
the folder in the repo as a placeholder so the challenge list stays
complete, and I'll fill this in properly once I've worked through it.
EOF

rm -f "postbook-easy/sol.txt"
cat > "postbook-easy/README.md" << 'EOF'
# Postbook

**Difficulty:** Easy · **Skill(s):** Web

A small social/posting app. This one had a flag behind almost every
basic security mistake you can make in a CRUD app.

## Flag 0 — Weak default credentials

After signing up for my own account, I noticed a `user` account
already existed. Since so many demo/test apps ship with throwaway
credentials, I just tried the obvious password — `password` — against
it. It worked, and logging in as that account handed me the first
flag immediately.

## Flag 1 — IDOR on post IDs

Browsing my own posts, I noticed posts with IDs `1` and `3` but
nothing referencing `2`. A gap like that usually means the post
exists but isn't linked anywhere I can see — i.e. it's "private" only
in the sense that there's no UI link to it. I requested `id=2`
directly and got the post (and the flag) with no ownership check at
all.

## Flag 2 — Parameter tampering on post creation

Looking at the "create post" form's HTML, I noticed it submits the
author's user ID as a hidden field rather than deriving it
server-side from the session. That's a red flag for IDOR/impersonation,
so I intercepted the request and swapped that ID for another user's
ID before submitting. The app trusted the client-supplied value and
created the post under someone else's identity, which is what
unlocked this flag.

## Flag 3 — Content discovery on a paginated view

Some challenges hide a flag on a specific, unlinked page rather than
behind a logic bug, so I brute-forced the `id` parameter on the
gallery/view endpoint with `dirb`:

```bash
dirb https://<instance>.ctf.hacker101.com/index.php?page=view.php&id=
```

That walked through IDs until it turned up a page that stood out from
the rest — page `945` — which contained the flag.

## Flag 4 — IDOR on the edit endpoint

Same root idea as Flag 2, but on editing instead of creating: the edit
page takes a post ID and, like the create form, doesn't verify the
current user actually owns that post. Pointing the edit page at a post
ID belonging to someone else let me modify it, and doing so revealed
the flag.

## Flag 5 — Predictable session cookies (MD5 of user ID)

I looked at the session cookie values instead of just the app's pages,
and noticed they were suspiciously short and hex-looking:

```
c81e728d9d4c2f636f067f89cc14862c
eccbc87e4b5ce2fe28308fd9f2a7baf3
```

That length/format screamed "MD5 hash," so I hashed small integers to
check. MD5 of `2` matches one of the cookies I'd seen, confirming the
session token is just `md5(user_id)` with nothing to make it
unpredictable — no server-side secret, no randomness. Computing the
MD5 of user ID `1` produced a valid session cookie for that user and
the flag came with it.

## Flag 6 — Predictable delete token (MD5 of post ID)

Once I'd seen one MD5-of-ID pattern in this app, I checked whether the
same shortcut was used elsewhere — and it was. The token sent when
deleting a post,

```
a87ff679a2f3e71d9181a67b7542122c
```

is `md5(post_id)`, not a real per-request token. Computing the hash
for post ID `1` and sending it as the delete token deleted that post
and surfaced the flag in the resulting redirect URL.

**Takeaway:** this challenge was less about one deep bug and more
about a consistent pattern across the whole app — nothing was
verified server-side (ownership, session identity, delete
authorization), it was all "if the client sends a plausible-looking
ID, trust it." Once that pattern clicked after Flag 2, the rest of the
flags were mostly about noticing where else the same shortcut had been
taken.
EOF

echo "== Writing top-level README.md =="
cat > "README.md" << 'EOF'
# Hacker101 CTF Write-ups

Personal write-ups for challenges from the
[Hacker101 CTF](https://ctf.hacker101.com/), a free platform for
learning web/application security run by HackerOne. Each folder is
one challenge, named after the challenge itself plus its difficulty,
and documents how I actually approached and solved it — not just the
final payload, but the reasoning that got me there.

Flag values themselves are omitted since every player's CTF instance
is randomized per-session — only the methodology is documented here.

## Skills

Every challenge below is tagged with the skill area(s) it exercises.
So far everything I've solved has been pure **Web** exploitation
(injection, access control, session handling, etc.), but Hacker101 has
challenges further along that combine multiple skill areas (e.g. Web +
Crypto, Web + Binary). Rather than restructure the repo later, each
challenge's README carries a `Skill(s):` line now, so future
multi-skill challenges just get more tags listed there instead of
needing a different layout.

## Challenges

| Challenge | Difficulty | Skill(s) | Write-up |
|---|---|---|---|
| A Little Something to Get You Started | Trivial | Web | [README](a-little-something-to-get-you-started-trivial/README.md) |
| Micro-CMS v1 | Easy | Web | [README](micro-cms-v1-easy/README.md) |
| Micro-CMS v2 | Moderate | Web | [README](micro-cms-v2-moderate/README.md) |
| Photo Gallery | Moderate | Web | [README](photo-gallery-moderate/README.md) *(not yet solved)* |
| Postbook | Easy | Web | [README](postbook-easy/README.md) |
EOF

echo "== Writing .gitignore =="
cat > ".gitignore" << 'EOF'
.DS_Store
Thumbs.db
*.swp
EOF

echo "== Initializing git repo and committing =="
if [ ! -d .git ]; then
  git init
fi
git add -A
git commit -m "Add Hacker101 CTF write-ups" || echo "(nothing to commit)"

echo
echo "== Done. Local repo is ready. =="
echo "Push commands are provided separately — see the chat message."

# clean up this script since it's a one-time setup helper
rm -- "$0"
