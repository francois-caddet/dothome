from tests import ShelfTestCase


class UndoTest(ShelfTestCase):
    def test_nothing_to_undo(self):
        self.assertEqual(self.shelf("undo", status=1), ["shelf: nothing to undo"])

    def test_undo_add(self):
        self.shelf("add", "Emma")
        self.shelf("add", "Beowulf")
        self.assertEqual(self.shelf("undo"), ["Undone: Beowulf"])
        self.assertEqual(self.shelf("list"), ["Emma"])

    def test_undo_done(self):
        self.shelf("add", "Emma")
        self.shelf("done", "Emma")
        self.assertEqual(self.shelf("undo"), ["Undone: Emma"])
        self.assertEqual(self.shelf("list"), ["Emma"])
        self.assertEqual(self.shelf("list", "--done"), [])

    def test_undo_done_keeps_the_place(self):
        for title in ("Emma", "Beowulf", "Orlando"):
            self.shelf("add", title)
        self.shelf("done", "Beowulf")
        self.shelf("undo")
        self.assertEqual(self.shelf("list"), ["Emma", "Beowulf", "Orlando"])
