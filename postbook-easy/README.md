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
