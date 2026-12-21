"""Minimal DOS services used by ASL and one frame of the CAGE demo."""

from pathlib import Path
from struct import unpack_from

from unicorn import Uc, UC_ARCH_X86, UC_HOOK_INSN, UC_HOOK_INTR, UC_MODE_32
from unicorn.x86_const import (
    UC_X86_INS_IN, UC_X86_REG_AH, UC_X86_REG_AX, UC_X86_REG_BX,
    UC_X86_REG_CX, UC_X86_REG_DL, UC_X86_REG_DX, UC_X86_REG_EAX,
    UC_X86_REG_EBX, UC_X86_REG_ECX, UC_X86_REG_EDX, UC_X86_REG_EFLAGS,
    UC_X86_REG_ESI, UC_X86_REG_ESP,
)

BASE = 0x100000
PSP = 0x10000
VGA = 0xA0000


class Machine:
    def __init__(self, program, source, mouse=(0, 0)):
        self.filename = b"TEST.CGE" if program == "asl" else b"TEST.BIN"
        self.source = source
        self.mouse = mouse
        self.output = bytearray()
        self.messages = bytearray()
        self.frames = []
        self.exited = False
        self.retrace = 0

        image = Path(f"build/{program}.bin").read_bytes()
        entry, = unpack_from("<I", image)
        cpu = Uc(UC_ARCH_X86, UC_MODE_32)
        cpu.mem_map(0, 0x200000)
        cpu.mem_write(BASE, image)
        cpu.reg_write(UC_X86_REG_ESP, 0x1ffff0)
        tail = b" " + self.filename
        cpu.mem_write(PSP + 0x80, bytes([len(tail)]) + tail + b"\r")
        cpu.hook_add(UC_HOOK_INTR, self.interrupt)
        cpu.hook_add(UC_HOOK_INSN, self.input_port, None, 1, 0, UC_X86_INS_IN)
        cpu.emu_start(entry, BASE + len(image), count=1_000_000)
        if not self.exited:
            raise AssertionError("Program did not return to DOS within the instruction limit")

    def input_port(self, cpu, port, size, _):
        if port == 0x3da:  # Simulate vertical retrace.
            self.retrace ^= 8
            return self.retrace
        if port == 0x60:
            return 1  # Escape after one frame
        raise AssertionError(f"Unexpected port {port:#x}")

    def interrupt(self, cpu, number, _):
        ax = cpu.reg_read(UC_X86_REG_AX)
        if number == 0x31 and ax == 0xee02:
            cpu.reg_write(UC_X86_REG_ESI, PSP)
            cpu.reg_write(UC_X86_REG_EBX, 0)
        elif number == 0x21:
            self.dos(cpu)
        elif number == 0x10 and ax in (3, 0x13):
            pass  # Video mode selection
        elif number == 0x33 and ax == 1:
            pass  # Show mouse cursor
        elif number == 0x33 and ax == 3:
            cpu.reg_write(UC_X86_REG_CX, self.mouse[0] * 2)
            cpu.reg_write(UC_X86_REG_DX, self.mouse[1])
            cpu.reg_write(UC_X86_REG_BX, 0)
        elif number == 0x16 and ax >> 8 == 0:
            # PRINT waits for a key after writing directly to VGA memory.
            self.frames.append(bytes(cpu.mem_read(VGA, 320 * 11)))
        else:
            raise AssertionError(f"Unexpected interrupt {number:#x}, AX={ax:#x}")

    def dos(self, cpu):
        # All DOS file operations are in memory.
        ah = cpu.reg_read(UC_X86_REG_AH)
        ptr = cpu.reg_read(UC_X86_REG_EDX)
        count = cpu.reg_read(UC_X86_REG_ECX)
        cpu.reg_write(UC_X86_REG_EFLAGS, cpu.reg_read(UC_X86_REG_EFLAGS) & ~1)
        if ah == 9:
            self.messages += cpu.mem_read(ptr, 256).split(b"$", 1)[0]
        elif ah == 2:
            self.messages.append(cpu.reg_read(UC_X86_REG_DL))
        elif ah in (0x3d, 0x3c):
            name = cpu.mem_read(ptr, 128).split(b"\0", 1)[0]
            expected = self.filename if ah == 0x3d else b"TEST.BIN"
            if name != expected:
                raise AssertionError(f"Unexpected DOS filename {name!r}")
            cpu.reg_write(UC_X86_REG_EAX, 5 if ah == 0x3d else 6)
        elif ah == 0x3f:
            data = self.source[:count]
            cpu.mem_write(ptr, data)
            cpu.reg_write(UC_X86_REG_EAX, len(data))
        elif ah == 0x40:
            self.output += cpu.mem_read(ptr, count)
            cpu.reg_write(UC_X86_REG_EAX, count)
        elif ah == 0x4c:
            self.exited = True
            cpu.emu_stop()
        else:
            raise AssertionError(f"Unexpected DOS service {ah:#x}")
