"""The commands of shelf."""

import argparse
import sys

from shelf import lock, store, text, undo

TITLE_WIDTH = 50


def add(arguments):
    shelf = store.load()
    if find(shelf["to_read"], arguments.title):
        return fail(f"already on the list: {arguments.title}")
    shelf["to_read"].append({"title": arguments.title, "author": arguments.author})
    shelf["last"] = "add"
    store.save(shelf)
    print(f"Added: {arguments.title}")
    return 0


def show(arguments):
    books = store.load()["done" if arguments.done else "to_read"]
    if arguments.by_title:
        books = sorted(books, key=lambda book: text.sort_key(book["title"]))
    for book in books:
        author = f", {book['author']}" if book["author"] else ""
        print(text.short(book["title"], TITLE_WIDTH) + author)
    return 0


def done(arguments):
    shelf = store.load()
    book = find(shelf["to_read"], arguments.title)
    if not book:
        return fail(f"not on the list: {arguments.title}")
    shelf["to_read"].remove(book)
    shelf["done"].append(book)
    shelf["last"] = "done"
    store.save(shelf)
    print(f"Done: {arguments.title}")
    return 0


def undo_last(arguments):
    shelf = store.load()
    title = undo.undo(shelf)
    if title is None:
        return fail("nothing to undo")
    store.save(shelf)
    print(f"Undone: {title}")
    return 0


def find(books, title):
    return next((book for book in books if book["title"] == title), None)


def fail(message):
    print(f"shelf: {message}", file=sys.stderr)
    return 1


def parser():
    top = argparse.ArgumentParser(prog="shelf", description="A reading list on the command line.")
    commands = top.add_subparsers(required=True, metavar="COMMAND")

    command = commands.add_parser("add", help="put a book on the list")
    command.add_argument("title")
    command.add_argument("--author")
    command.set_defaults(run=add)

    command = commands.add_parser("list", help="show the books")
    command.add_argument("--by-title", action="store_true", help="sort them by title")
    command.add_argument("--done", action="store_true", help="show the books already read")
    command.set_defaults(run=show)

    command = commands.add_parser("done", help="mark a book as read")
    command.add_argument("title")
    command.set_defaults(run=done)

    command = commands.add_parser("undo", help="take back the last add or done")
    command.set_defaults(run=undo_last)

    return top


def main(argv=None):
    arguments = parser().parse_args(argv)
    try:
        with lock.held(store.path()):
            return arguments.run(arguments)
    except lock.Busy:
        return fail("another command is still running, try again later")
