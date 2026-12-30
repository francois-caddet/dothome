"""Titles as text: ordering and shortening."""

import re


def sort_key(title):
    words = title.casefold().split()
    if len(words) > 1 and words[0] in ("a", "an", "the"):
        words = words[1:]
    parts = re.split(r"(\d+)", " ".join(words))
    return [int(part) if part.isdecimal() else part for part in parts]


def short(title, width):
    """Return the title, cut to at most `width` characters with an ellipsis at the end."""
    if len(title) <= width:
        return title
    return title[: width - 1].rstrip() + "…"
