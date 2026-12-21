"""Exercise the 1998 compiler and interpreter in a 32-bit x86 machine."""

import re
import unittest
from pathlib import Path

from machine import Machine


def compile_script(*lines):
    """ASL uses DOS carriage returns to separate statements."""
    source = "".join(line + "\r\n" for line in lines).encode("ascii")
    return Machine("asl", source)


def expected_screen(text):
    """Build the expected top 11 VGA rows from the original font sheet."""
    order = Path("interpreter/FONT.INC").read_text(encoding="ascii")
    glyphs = "".join(re.findall(r"db '([^']+)'", order))
    sheet = Path("interpreter/courier.fnt").read_text(encoding="ascii")
    pixels = bytes(map(int, re.findall(r"\d+", sheet.split("DB", 1)[1])))
    screen = bytearray(320 * 11)
    for i, char in enumerate(text):
        for y in range(11):
            src = 625 * y + glyphs.index(char) * 7
            pos = 320 * y + i * 7
            screen[pos:pos + 7] = pixels[src:src + 7]
    return bytes(screen)


class CompilerTests(unittest.TestCase):
    def test_original_sample(self):
        result = Machine("asl", Path("compiler/test.cge").read_bytes())
        self.assertEqual(result.output, Path("interpreter/TEST.BIN").read_bytes())

    def test_compiler_archive_sample(self):
        # Reconstructed input for the separate 17-byte file in ASL.ZIP.
        result = compile_script("if.coords(0,40,40,40)", "exit", "else", "endif")
        self.assertEqual(result.output, Path("compiler/TEST.BIN").read_bytes())

    def test_named_variable_and_little_endian_argument(self):
        result = compile_script("init.var(Score)", "set.var(score,513)", "inc.var(SCORE)")
        self.assertEqual(result.output, bytes.fromhex("0d000000 09 0000 0102 0a 0000 ff"))

    def test_undeclared_item(self):
        result = compile_script("get.item(key)")
        self.assertIn(b"Variable has not been initialized (001)", result.messages)
        self.assertFalse(result.output)

    def test_unknown_command_on_second_line(self):
        result = compile_script('print("Hello")', "nonsense")
        self.assertIn(b"Illegal command encountered (002)", result.messages)
        self.assertFalse(result.output)


class InterpreterTests(unittest.TestCase):
    def test_inclusive_coordinates(self):
        sample = Path("interpreter/TEST.BIN").read_bytes()
        for pos in [(0, 0), (20, 15), (40, 40)]:
            with self.subTest(mouse=pos):
                result = Machine("cage", sample, pos)
                self.assertEqual(result.frames, [expected_screen("Yes! You found it :-)")])

    def test_outside_rectangle(self):
        sample = Path("interpreter/TEST.BIN").read_bytes()
        for pos in [(41, 0), (0, 41), (319, 199)]:
            with self.subTest(mouse=pos):
                result = Machine("cage", sample, pos)
                self.assertEqual(result.frames, [expected_screen("Find the magic spot.")])

    def test_compile_and_execute_flag_script(self):
        for op, text in [("set.flag", "On"), ("reset.flag", "Off")]:
            with self.subTest(op=op):
                result = compile_script(
                    "init.flag(done)", f"{op}(done)", "if.set(done)",
                    'print("On")', "else", 'print("Off")', "endif",
                )
                run = Machine("cage", bytes(result.output))
                self.assertEqual(run.frames, [expected_screen(text)])


if __name__ == "__main__":
    unittest.main()
