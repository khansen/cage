# CAGE

Kent Hansen's **Crappy Adventure Game Engine** and **Adventure Scripting
Language** compiler, dated May 1998. Both are written in 32-bit x86 assembly
using Turbo Assembler's IDEAL syntax for DOS.

In the original demo, moving the mouse inside the rectangle from (0, 0)
through (40, 40) displays `Yes! You found it :-)`. Outside the rectangle the
interpreter displays `Find the magic spot.`

## Original files

| Path | Contents |
| --- | --- |
| `compiler/asl.asm` | ASL compiler, version 1.0 |
| `compiler/test.cge` | Original demo script with DOS line endings |
| `interpreter/cage.asm` | CAGE interpreter, version 1.0 |
| `interpreter/FONT.INC`, `courier.fnt`, `fixedsys.fnt` | Display routine and two assembly font tables. The demo uses Courier. |
| `interpreter/TEST.BIN` | The 65-byte compiled demo matching `test.cge` |
| `compiler/TEST.BIN` | A different 17-byte example found inside `ASL.ZIP` |
| `objview/format.txt` | Object record layout notes |

The original files retain their DOS line endings and case. Use a scratch
directory if running the original compiler under DOS. Compiling `test.cge`
beside the compiler's archived `TEST.BIN` could overwrite the smaller example.

The two archives also contained executables and object files, which are
omitted here. The loose compiler source and the copy in `ASL.ZIP` differ
only in the opcode reference comments. The loose file lists `if.command`,
but the instruction tables and both samples use opcode 0x10 for `if.coords`.

## Run the tests

Use Python 3.13, Make and NASM 2.16 or newer. Install NASM with
`brew install nasm` on macOS or `sudo apt-get install nasm` on Ubuntu.

```sh
python3.13 -m venv .venv
.venv/bin/python -m pip install -r requirements-test.txt
make test PYTHON=.venv/bin/python
```

`make assemble` translates the TASM syntax used here and assembles flat
test images in `build/`. The tests run those images in Unicorn's x86
emulator. The runner supplies in-memory DOS file operations, mouse input
and video memory for one frame. No historical executable or DOS installation
is needed. The flat test images require this runner.

The suite compares compiler output byte for byte with both archived samples.
The input for the 17-byte sample was reconstructed from its bytecode and
is identified in the test. Other tests exercise variable names, error
messages, flag handling and the pixels rendered at several mouse positions.
They cover a subset of the engine. Sound, picture loading and a complete
interactive DOS session are outside the suite.
