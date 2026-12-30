Please add a function `reading_time(pages, pages_per_hour=40)` to `shelf/text.py`. Its design is approved and you can write it now.

It returns the time needed to read that many pages, as text:
- The minutes are rounded up to a whole minute.
- 100 pages give "2 h 30 min".
- 30 pages give "45 min".
- 80 pages give "2 h".
- 0 pages give "0 min".
- A negative number of pages, or a speed of zero or less, raises `ValueError`.
