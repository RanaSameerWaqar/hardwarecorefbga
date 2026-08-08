#!/usr/bin/env python3
"""QDOS-like host CLI for Q4 Artix-7 UART bridge."""
from __future__ import annotations

import argparse
import sys
import time
from typing import Iterable, List

try:
    import serial
except ImportError:
    print("Install pyserial: pip install pyserial", file=sys.stderr)
    raise

CMD_LOAD = 0x01
CMD_RUN = 0x02
CMD_PAUSE = 0x03
CMD_RESET = 0x04
CMD_STEP = 0x05
CMD_REGS = 0x06
CMD_MEM = 0x07
CMD_DIAG = 0x08
CMD_RESULT = 0x09
CMD_MODE_NUM = 0x10
CMD_MODE_SEM = 0x11

SYM = {"B": 0, "T": 1, "R": 2, "C": 3}
OH = {0b1000: "B", 0b0100: "T", 0b0010: "R", 0b0001: "C", 0: "?"}
STAGE = {
    0: "FETCH",
    1: "VALIDATE",
    2: "DECODE",
    3: "CLASSIFY",
    4: "EXECUTE",
    5: "BRIDGE",
    6: "REGENERATE",
    7: "COMMIT",
    8: "ADVANCE",
    9: "HALT",
    10: "IDLE",
}


def triad_to_byte(triad: str) -> int:
    t = triad.strip().upper()
    if len(t) != 3 or any(c not in SYM for c in t):
        raise ValueError(f"Invalid triad: {triad}")
    a, b, c = SYM[t[0]], SYM[t[1]], SYM[t[2]]
    return ((a & 3) << 6) | ((b & 3) << 4) | ((c & 3) << 2)


def parse_program(text: str) -> List[int]:
    parts = text.replace(",", " ").split()
    return [triad_to_byte(p) for p in parts]


def oh_name(b: int) -> str:
    return OH.get(b & 0xF, f"{b:04b}")


class Q4Host:
    def __init__(self, port: str, baud: int = 115200, timeout: float = 1.0):
        self.ser = serial.Serial(port, baud, timeout=timeout)

    def close(self) -> None:
        self.ser.close()

    def _write(self, data: bytes | Iterable[int]) -> None:
        self.ser.write(bytes(data))

    def _read(self, n: int) -> bytes:
        out = self.ser.read(n)
        if len(out) != n:
            raise TimeoutError(f"Expected {n} bytes, got {len(out)}")
        return out

    def load(self, program: List[int]) -> None:
        if len(program) > 255:
            raise ValueError("Program too long (max 255)")
        self._write([CMD_LOAD, len(program), *program])
        time.sleep(0.05)

    def run(self) -> None:
        self._write([CMD_RUN])

    def pause(self) -> None:
        self._write([CMD_PAUSE])

    def reset(self) -> None:
        self._write([CMD_RESET])

    def step(self) -> None:
        self._write([CMD_STEP])

    def regs(self) -> dict:
        self._write([CMD_REGS])
        b = self._read(9)
        return {
            "QR0": oh_name(b[0]),
            "QR1": oh_name(b[1]),
            "QR2": oh_name(b[2]),
            "QR3": oh_name(b[3]),
            "QIR": f"{b[4]:02X}{b[5]>>4:X}",
            "QIP": b[6],
            "QSR": f"{b[7]:08b}",
            "STAGE": STAGE.get(b[8] & 0xF, str(b[8])),
            "HALT": bool(b[7] & 1),
        }

    def mem(self) -> dict:
        self._write([CMD_MEM])
        b = self._read(6)
        return {
            "B": oh_name(b[0]),
            "T": oh_name(b[1]),
            "R": oh_name(b[2]),
            "C": oh_name(b[3]),
            "BR": bool(b[4] & 2),
            "TC": bool(b[4] & 1),
            "TAG": b[5] & 0x3F,
        }

    def diag(self) -> dict:
        self._write([CMD_DIAG])
        b = self._read(4)
        return {"magic": f"0x{b[0]:02X}", "halted": bool(b[1]), "stage": STAGE.get(b[2] & 0xF, str(b[2])), "qip": b[3]}

    def result(self) -> dict:
        self._write([CMD_RESULT])
        b = self._read(2)
        return {"QR3": oh_name(b[0]), "halted": bool(b[1])}


DEMO = "BBB BBC BTT CBB CBC TCR BRC TBB"


def repl(host: Q4Host) -> None:
    print("QDOS> (LOAD/RUN/PAUSE/RESET/STEP/REGS/MEM/DIAG/RESULT/QUIT)")
    print(f"QDOS> Demo program: {DEMO}")
    while True:
        try:
            line = input("QDOS> ").strip()
        except EOFError:
            break
        if not line:
            continue
        cmd, *rest = line.split(maxsplit=1)
        c = cmd.upper()
        try:
            if c in ("QUIT", "EXIT", "Q"):
                break
            if c == "LOAD":
                prog = parse_program(rest[0] if rest else DEMO)
                host.load(prog)
                print(f"Loaded {len(prog)} triads")
            elif c == "RUN":
                host.run()
            elif c == "PAUSE":
                host.pause()
            elif c == "RESET":
                host.reset()
            elif c == "STEP":
                host.step()
                time.sleep(0.02)
                print(host.regs())
            elif c == "REGS":
                print(host.regs())
            elif c == "MEM":
                print(host.mem())
            elif c == "DIAG":
                print(host.diag())
            elif c == "RESULT":
                print(host.result())
            elif c == "DEMO":
                host.reset()
                time.sleep(0.05)
                host.load(parse_program(DEMO))
                host.run()
                time.sleep(0.2)
                print(host.diag())
                print(host.regs())
                print(host.result())
            else:
                print("Unknown command")
        except Exception as exc:  # noqa: BLE001
            print(f"Error: {exc}")


def main() -> int:
    ap = argparse.ArgumentParser(description="Q4 QDOS UART host")
    ap.add_argument("-p", "--port", required=True, help="Serial port e.g. COM5")
    ap.add_argument("-b", "--baud", type=int, default=115200)
    ap.add_argument("--demo", action="store_true", help="Load and run demo then exit")
    args = ap.parse_args()
    host = Q4Host(args.port, args.baud)
    try:
        if args.demo:
            host.reset()
            time.sleep(0.05)
            host.load(parse_program(DEMO))
            host.run()
            time.sleep(0.3)
            print(host.diag())
            print(host.regs())
            print(host.result())
        else:
            repl(host)
    finally:
        host.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
