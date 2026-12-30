from shelf import store
from tests import ShelfTestCase


class StoreTest(ShelfTestCase):
    def test_no_file_is_an_empty_shelf(self):
        self.assertEqual(store.load(), {"to_read": [], "done": []})

    def test_load_returns_what_was_saved(self):
        shelf = {"to_read": [{"title": "L'Étranger", "author": "Albert Camus"}], "done": []}
        store.save(shelf)
        self.assertEqual(store.load(), shelf)
