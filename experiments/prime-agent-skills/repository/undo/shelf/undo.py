"""Taking back the last command that changed the books."""


def undo(shelf):
    """Take back the last `add` or `done`. Return the title of its book, or None if there is nothing to undo."""
    last = shelf.pop("last", None)
    if last == "add":
        book = shelf["to_read"].pop()
    elif last == "done":
        book = shelf["done"].pop()
        shelf["to_read"].append(book)
    else:
        return None
    return book["title"]
