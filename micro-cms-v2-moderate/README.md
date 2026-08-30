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
