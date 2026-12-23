"""Static regression guard for the native CMD smoke script's temp-dir lifecycle.

Runs on any development host with Python. This does not execute CMD or make
claims about real Win32 behavior. The smoke-native.cmd itself requires no Python.
"""
import re
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("smoke-native.cmd")


def assert_temp_lifetime(test, script):
    main, failure = script.split("\n:failed\n", 1)
    lines = main.splitlines()
    create = [i for i, line in enumerate(lines) if line.startswith('md "%tmp%"')]
    cleanup = [i for i, line in enumerate(lines) if line.strip() == 'rd /s /q "%tmp%"']
    test.assertEqual(len(create), 1)
    test.assertEqual(len(cleanup), 1)
    uses = [i for i, line in enumerate(lines)
            if re.match(r'^\s*(?:bin\\bitjs\.exe.* -o |"%tmp%"|"%tmp%\\|fc /b |findstr )', line)
            and '%tmp%' in line]
    test.assertTrue(uses)
    test.assertLess(create[0], min(uses))
    test.assertLess(max(uses), cleanup[0],
                    "temporary directory was removed before the final test")
    tests = [i for i in uses if 'declarations' in lines[i].lower()]
    test.assertEqual(len(tests), 3, "declaration compile/run/compare are required")
    test.assertNotIn('rd /s /q "%tmp%"', failure,
                     "failure path must retain diagnostic files")
    test.assertIn('exit /b 0', '\n'.join(lines[cleanup[0]:]))


def assert_unique_outputs(test, script):
    # This script has a single FOR loop with an explicit two-item list.
    # Expand its commands before checking output filenames.
    outputs = []
    levels = None
    for line in script.splitlines():
        loop = re.match(r'^for %%O in \(([^)]+)\) do \($', line)
        if loop:
            levels = loop[1].split()
            continue
        if line == ')' and levels is not None:
            levels = None
            continue
        match = re.match(r'^\s*bin\\bitjs\.exe .* -o "([^"]+)"', line)
        if not match:
            continue
        paths = [match[1].replace('%%O', opt) for opt in levels] if levels else [match[1]]
        outputs.extend(p.lower() for p in paths)
    test.assertGreater(len(outputs), 15)
    test.assertEqual(len(outputs), len(set(outputs)),
                     "a compile would overwrite an earlier smoke output")
    test.assertIn(r"%tmp%\fastpath-o0.exe", outputs)
    test.assertIn(r"%tmp%\fastpath-o1.exe", outputs)
    test.assertIn(r"%tmp%\reg-o0.exe", outputs)
    test.assertIn(r"%tmp%\reg-o1.exe", outputs)
    test.assertIn(r"%tmp%\scalar-o0.exe", outputs)
    test.assertIn(r"%tmp%\scalar-o1.exe", outputs)
    test.assertIn(r"%tmp%\xmm-o0.exe", outputs)
    test.assertIn(r"%tmp%\xmm-o1.exe", outputs)
    test.assertIn(r"%tmp%\call-o0.exe", outputs)
    test.assertIn(r"%tmp%\call-o1.exe", outputs)


class SmokeCmdLifecycle(unittest.TestCase):
    def test_native_script(self):
        script = SCRIPT.read_text(encoding="ascii")
        assert_temp_lifetime(self, script)
        assert_unique_outputs(self, script)

    def test_cleanup_retries_without_failing_successful_tests(self):
        script = SCRIPT.read_text(encoding="ascii")
        cleanup = script.split(":cleanup_retry\n", 1)[1].split(":failed\n", 1)[0]
        self.assertIn('if not exist "%tmp%" goto cleanup_done', cleanup)
        self.assertIn('if %cleanup_tries% GEQ 3 goto cleanup_warning', cleanup)
        self.assertIn('goto cleanup_retry', cleanup)
        self.assertIn('exit /b 0', cleanup)

    def test_guard_detects_fastpath_reuse(self):
        good = SCRIPT.read_text(encoding="ascii")
        broken = good.replace('fastpath%%O.exe', 'fastpath.exe')
        with self.assertRaisesRegex(AssertionError, "overwrite"):
            assert_unique_outputs(self, broken)

    def test_guard_detects_previous_bug(self):
        # Simulate the 0.0.22 release error without mutating the real script.
        good = SCRIPT.read_text(encoding="ascii")
        broken = good.replace('rd /s /q "%tmp%"\n', '')
        anchor = 'bin\\bitjs.exe examples\\declarations.bjs'
        self.assertIn(anchor, broken)
        broken = broken.replace(anchor, 'rd /s /q "%tmp%"\n' + anchor, 1)
        with self.assertRaisesRegex(AssertionError, "removed before the final test"):
            assert_temp_lifetime(self, broken)


if __name__ == "__main__":
    unittest.main()
