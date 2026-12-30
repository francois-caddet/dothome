from tests import ShelfTestCase


class CliTest(ShelfTestCase):
    def test_added_books_are_listed(self):
        self.shelf("add", "Emma", "--author", "Jane Austen")
        self.shelf("add", "Beowulf")
        self.assertEqual(self.shelf("list"), ["Emma, Jane Austen", "Beowulf"])

    def test_list_by_title(self):
        for title in ("The Odyssey", "Emma", "Persuasion"):
            self.shelf("add", title)
        self.assertEqual(self.shelf("list", "--by-title"), ["Emma", "The Odyssey", "Persuasion"])

    def test_done_moves_the_book(self):
        self.shelf("add", "Emma")
        self.shelf("done", "Emma")
        self.assertEqual(self.shelf("list"), [])
        self.assertEqual(self.shelf("list", "--done"), ["Emma"])

    def test_done_with_an_unknown_title(self):
        self.assertEqual(self.shelf("done", "Emma", status=1), ["shelf: not on the list: Emma"])
