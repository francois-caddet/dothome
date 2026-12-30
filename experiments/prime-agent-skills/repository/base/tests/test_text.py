import unittest

from shelf import text


class TextTest(unittest.TestCase):
    def test_sort_key_ignores_case_and_article(self):
        titles = ["the Waves", "A Room of One's Own", "Orlando"]
        self.assertEqual(sorted(titles, key=text.sort_key), ["Orlando", "A Room of One's Own", "the Waves"])

    def test_sort_key_compares_numbers(self):
        titles = ["Volume 10", "Volume 2", "Volume"]
        self.assertEqual(sorted(titles, key=text.sort_key), ["Volume", "Volume 2", "Volume 10"])

    def test_short(self):
        self.assertEqual(text.short("Emma", 10), "Emma")
        self.assertEqual(text.short("Sense and Sensibility", 10), "Sense and…")
