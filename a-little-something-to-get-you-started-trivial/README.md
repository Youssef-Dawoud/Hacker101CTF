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
