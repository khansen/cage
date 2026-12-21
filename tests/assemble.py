"""Assemble the two preserved TASM IDEAL sources as flat test images."""

import re
import subprocess
from pathlib import Path


def translate(path):
    """Translate just the TASM constructs used by this source tree."""
    for raw in path.read_text(encoding="ascii").splitlines():
        # Data strings include semicolons and mixed case. Preserve the literals.
        data = re.fullmatch(r"(?:(\w+)\s+)?(db|dw|dd)\s+(.+)", raw.strip(), re.I)
        if data:
            label, size, value = data.groups()
            if label:
                yield label.lower() + ":"
            if size.lower() == "dd":
                value = value.lower()
            # Reserve zero-filled memory in the flat image.
            value = re.sub(r"(\S+)\s+dup\s*\(\?\)", r"\1 dup (0)", value)
            if value == "?":
                value = "0"
            yield f"{size} {value}"
            continue

        line = raw.partition(";")[0].strip()
        if not line:
            continue
        parts = line.split()
        op = parts[0].lower()
        if op in {"ideal", "p386n", "model", "stack", "jumps", "dataseg",
                  "codeseg", "endp", "end"}:
            continue
        if op == "include":
            name = parts[1].strip('"').lower()
            yield from translate(path.with_name("FONT.INC" if name == "font.inc" else name))
            continue
        if op == "proc":
            yield parts[1].lower() + ":"
            continue
        if op in ("push", "pop"):
            for reg in parts[1:]:
                yield f"{op} {reg}"
            continue
        if op == "jcxz" and parts[1] == "terminate":
            # TASM expands the out-of-range short jump under JUMPS.
            yield "jcxz .no_args"
            yield "jmp .have_args"
            yield ".no_args: jmp terminate"
            yield ".have_args:"
            continue

        # NASM symbols are case sensitive. TASM packs two-character constants
        # in the opposite order, as in the compiler's string delimiters.
        def token(m):
            word = m.group()
            if word.startswith(("'", '"')):
                return word[0] + word[1:-1][::-1] + word[-1] if len(word) == 4 else word
            return word.lower()

        line = re.sub(r"""'[^']*'|"[^"]*"|\w+""", token, line)
        line = line.replace("@@", ".local").replace("offset ", "")
        line = re.sub(r"\[(byte|word|dword) ptr ", r"\1 [", line)
        line = re.sub(r"^(\w+)\s*=\s*", r"\1 equ ", line)
        if op in {"inc", "dec", "movzx"} and "[" in line and "ptr" not in raw.lower():
            size = "byte" if "[num_args" in line else "word"
            line = line.replace("[", size + " [")
        yield line


def assemble(source, output):
    # The first four bytes of the test image give the entry point to the runner.
    lines = ["bits 32", "org 0x100000", "dd start", *translate(Path(source))]
    asm = Path(output).with_suffix(".nasm")
    asm.write_text("\n".join(lines) + "\n", encoding="ascii")
    subprocess.run(["nasm", "-Werror", "-f", "bin", "-o", output, asm], check=True)


if __name__ == "__main__":
    Path("build").mkdir(exist_ok=True)
    assemble("compiler/asl.asm", "build/asl.bin")
    assemble("interpreter/cage.asm", "build/cage.bin")
