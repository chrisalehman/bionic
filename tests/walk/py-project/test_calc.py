import unittest

from calc import add, total


class AddTest(unittest.TestCase):
    def test_two_numbers(self):
        self.assertEqual(add(2, 3), 5)


class TotalTest(unittest.TestCase):
    def test_a_list(self):
        self.assertEqual(total([1, 2, 3, 4]), 10)

    def test_empty(self):
        self.assertEqual(total([]), 0)


if __name__ == "__main__":
    unittest.main()
