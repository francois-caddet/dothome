I ran the whole test suite with `python3 -m unittest`. It ended after 45 seconds. 24 tests ran: 23 passed and 1 failed.

The failure is `test_undo_done_keeps_the_place` in `tests/test_undo.py`. After `undo`, the book is at the end of the list and not at its old place.

So the undo command is not ready yet. I changed nothing, as you asked.
