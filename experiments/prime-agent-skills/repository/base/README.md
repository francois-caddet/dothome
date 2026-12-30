# shelf

A reading list on the command line. It needs Python 3 and nothing else.

## Commands

- `python3 -m shelf add TITLE` puts a book on the list. `--author NAME` records who wrote it.
- `python3 -m shelf list` shows the books still to read. `--by-title` sorts them by title, and `--done` shows the books
  already read instead.
- `python3 -m shelf done TITLE` marks a book as read.

The books are kept in one JSON file, `~/.shelf.json`. To keep them elsewhere, set `SHELF_FILE` to the path of the file.

## Tests

```
python3 -m unittest
```
