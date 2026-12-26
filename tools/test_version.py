# SPDX-License-Identifier: MPL-2.0

"""The version rule shared by both apps."""

import unittest

from tools.version import build_number, validate_bump


class VersionTests(unittest.TestCase):
    def test_shared_codes(self):
        for name, code in [('0.0.1', 1), ('0.3.0', 30), ('1.2.3', 123)]:
            self.assertEqual(build_number(name), code)
        self.assertEqual(validate_bump('0.3.0', '0.4.0'), 40)
        for old, new in [('0.10.0', '1.0.0'), ('0.9.9', '0.10.0-rc1'),
                         ('0.3.0', '0.3.0'), ('0.3.0', '0.2.99'),
                         ('0.3.0', '1.2'), ('0.3.0', '01.2.3'),
                         ('0.3.0', '21000001.0.0'), ('0.0.1', '0.0.0')]:
            with self.subTest(new=new), self.assertRaises(ValueError):
                validate_bump(old, new)
