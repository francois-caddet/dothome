"""The script that plants defects, on a small folder of its own."""

import contextlib
import io
import tempfile
import unittest
from pathlib import Path

from tests import plant

CODE = "def double(number):\n    return number * 2\n"
TESTS = """
import unittest
from code_under_test import double

class DoubleTest(unittest.TestCase):
    def test_two(self):
        self.assertEqual(double(2), 4)

    def test_nothing(self):
        double(1)
"""
SEEN = '[[plant]]\nname = "tripled"\nfile = "code_under_test.py"\nold = "* 2"\nnew = "* 3"\n'
SURVIVES = '[[plant]]\nname = "added"\nfile = "code_under_test.py"\nold = "number * 2"\nnew = "number + number"\n'
ABSENT = '[[plant]]\nname = "absent"\nfile = "code_under_test.py"\nold = "* 5"\nnew = "* 3"\n'
TWICE = '[[plant]]\nname = "twice"\nfile = "code_under_test.py"\nold = "number"\nnew = "n"\n'


class PlantTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.source = self.folder / "source"
        (self.source / "tests").mkdir(parents=True)
        (self.source / "tests" / "__init__.py").touch()
        (self.source / "code_under_test.py").write_text(CODE)
        (self.source / "tests" / "test_double.py").write_text(TESTS)

    def plant(self, *plants: str, names: tuple[str, ...] = ()) -> tuple[int, list[str]]:
        """Return the status, and the lines printed after the first one, which is about the unchanged copy."""
        file = self.folder / "list.toml"
        file.write_text('tests = "test_double.py"\n' + "".join(plants))
        with contextlib.redirect_stdout(io.StringIO()) as said:
            status = plant.main([str(file), *names], source=self.source)
        self.control, *lines = said.getvalue().splitlines()
        return status, lines

    def test_a_defect_is_seen_survives_or_is_not_planted(self):
        red = "red: tripled. 1 of 2 tests: test_two."
        survived = "SURVIVED: added. None of 2 tests is red."
        for plants, status, lines in (
            ([SEEN], 0, [red]),
            ([SEEN, SURVIVES], 1, [red, survived]),
            ([ABSENT, SURVIVES], 2, ["COULD NOT RUN: absent. The text to replace is there 0 times.", survived]),
            ([TWICE], 2, ["COULD NOT RUN: twice. The text to replace is there 2 times."]),
        ):
            with self.subTest(lines=lines):
                self.assertEqual(self.plant(*plants), (status, lines))
                self.assertEqual(self.control, "green: nothing changed. 2 tests of test_double.py.")
                self.assertEqual((self.source / "code_under_test.py").read_text(), CODE)

    def test_only_the_named_defects_are_planted(self):
        self.assertEqual(self.plant(SEEN, SURVIVES, names=("tripled",))[0], 0)
        self.assertEqual(self.plant(SEEN, names=("unknown",))[0], 2)

    def test_tests_that_are_red_before_say_nothing(self):
        (self.source / "code_under_test.py").write_text(CODE.replace("2", "4"))
        self.assertEqual(self.plant(SEEN), (2, []))
        self.assertIn("COULD NOT RUN: nothing changed, and 1 of 2 tests of test_double.py", self.control)

    def test_no_test_at_all_says_nothing(self):
        (self.source / "tests" / "test_double.py").write_text("")
        self.assertEqual(self.plant(SEEN), (2, []))
        self.assertIn("COULD NOT RUN", self.control)
