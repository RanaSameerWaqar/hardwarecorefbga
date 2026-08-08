#!/usr/bin/env python3
"""Behavioral Q4 core simulator — runs demo triad program without FPGA tools."""
from __future__ import annotations

from dataclasses import dataclass, field
from enum import Enum, auto
from typing import Dict, List, Optional, Tuple

Q4 = {"B": "B", "T": "T", "R": "R", "C": "C"}
DIGIT = {"B": 0, "T": 1, "R": 2, "C": 3}
FROM_DIGIT = {0: "B", 1: "T", 2: "R", 3: "C"}
ONEHOT = {"B": "1000", "T": "0100", "R": "0010", "C": "0001"}


class Stage(Enum):
    FETCH = auto()
    VALIDATE = auto()
    DECODE = auto()
    CLASSIFY = auto()
    EXECUTE = auto()
    BRIDGE = auto()
    REGENERATE = auto()
    COMMIT = auto()
    ADVANCE = auto()
    HALT = auto()
    IDLE = auto()


ISA: Dict[str, Tuple[str, str]] = {
    "BBB": ("BEGIN_PROGRAM", "CONTROL"),
    "TBB": ("END_RETURN", "CONTROL"),
    "BBC": ("CREATE_MEM", "MEMORY"),
    "BBR": ("CREATE_PROC", "CONTROL"),
    "BTT": ("START_TRACE", "TIME"),
    "BTC": ("ATTACH_TS", "TIME"),
    "BCC": ("CREATE_CONN", "CONTEXT"),
    "BRC": ("GEN_OUTPUT", "CONTROL"),
    "CBB": ("READ_MEM", "MEMORY"),
    "CBC": ("COMPARE_CTX", "CONTEXT"),
    "CCT": ("COMPARE_TIME", "TIME"),
    "CCR": ("REVISE_CONN", "CONTEXT"),
    "CCC": ("LOCK_CTX", "CONTEXT"),
    "TTC": ("TRACK_SEQ", "TIME"),
    "TCR": ("TRANS_CTX_REG", "BRIDGE"),
    "TRC": ("CREATE_BRANCH", "CONTROL"),
    "RBB": ("REPEAT_BEGIN", "REGEN"),
    "RBC": ("REPAIR_NODE", "REGEN"),
    "RCC": ("REPAIR_CONN", "REGEN"),
    "RRT": ("REC_TIME_LOOP", "TIME"),
    "RRR": ("REGENERATE", "REGEN"),
    "RTC": ("RESOLVE_CONF", "BRIDGE"),
    "RCB": ("RETURN_RESULT", "CONTROL"),
    "BTR": ("ADD_Q4", "ARITH"),
    "BRT": ("SUB_Q4", "ARITH"),
    "TBT": ("INC_Q4", "ARITH"),
    "TBR": ("DEC_Q4", "ARITH"),
    "CTC": ("COMPARE_Q4", "ARITH"),
    "BRB": ("BRIDGE_BR", "BRIDGE"),
    "TCT": ("BRIDGE_TC", "BRIDGE"),
}

LANES = {
    "BEGIN_PROGRAM": ("B",),
    "END_RETURN": ("T", "B"),
    "CREATE_MEM": ("B", "C"),
    "START_TRACE": ("T",),
    "READ_MEM": ("C", "B"),
    "COMPARE_CTX": ("C",),
    "TRANS_CTX_REG": ("T", "C", "R"),
    "GEN_OUTPUT": ("B", "R", "C"),
}


@dataclass
class HMU:
    b: str = "B"
    t: str = "T"
    r: str = "R"
    c: str = "C"
    br: bool = False
    tc: bool = False
    tag: int = 0


@dataclass
class CPU:
    imem: List[str]
    qip: int = 0
    qir: str = "BBB"
    qr: List[str] = field(default_factory=lambda: ["B", "B", "B", "B"])
    qsr: Dict[str, bool] = field(
        default_factory=lambda: {
            "valid": False,
            "invalid": False,
            "bridge_active": False,
            "time_trace_active": False,
            "regeneration_active": False,
            "context_locked": False,
            "error": False,
            "halt": False,
        }
    )
    weave: Dict[int, HMU] = field(default_factory=dict)
    hmu_next: int = 1
    br_active: bool = False
    tc_active: bool = False
    stage: Stage = Stage.IDLE
    opcode: str = "NOP"
    category: str = "CONTROL"
    lanes: Tuple[str, ...] = ()
    trace: List[str] = field(default_factory=list)
    semantic: bool = False

    def log(self, msg: str) -> None:
        line = f"QIP {self.qip:04d} | QIR {self.qir} | {msg}"
        self.trace.append(line)
        print(line)

    def decode(self) -> None:
        op, cat = ISA.get(self.qir, ("NOP", "CONTROL"))
        self.opcode, self.category = op, cat
        self.lanes = LANES.get(op, ())

    def spatial_addr(self, seq: int, strand: str = "B") -> int:
        s = DIGIT[strand]
        return ((seq & 0x1F) << 3) | (s & 0x7)

    def run_until_halt(self, max_instr: int = 64) -> None:
        self.stage = Stage.FETCH
        for _ in range(max_instr * 9 + 9):
            if self.stage == Stage.HALT or self.qsr["halt"]:
                self.stage = Stage.HALT
                break
            self.step_stage()
        print(f"STATUS: {'HALT' if self.qsr['halt'] else self.stage.name}")

    def step_stage(self) -> None:
        s = self.stage
        if s == Stage.FETCH:
            if self.qip >= len(self.imem):
                self.qsr["halt"] = True
                self.stage = Stage.HALT
                return
            self.qir = self.imem[self.qip]
            self.stage = Stage.VALIDATE
        elif s == Stage.VALIDATE:
            if len(self.qir) != 3 or any(c not in DIGIT for c in self.qir):
                self.qsr["invalid"] = True
                self.qsr["error"] = True
                self.stage = Stage.HALT
            else:
                self.qsr["valid"] = True
                self.stage = Stage.DECODE
        elif s == Stage.DECODE:
            self.decode()
            self.stage = Stage.CLASSIFY
        elif s == Stage.CLASSIFY:
            if self.category == "TIME":
                self.qsr["time_trace_active"] = True
            if self.category == "REGEN":
                self.qsr["regeneration_active"] = True
            self.stage = Stage.EXECUTE
        elif s == Stage.EXECUTE:
            self.execute()
            self.stage = Stage.BRIDGE
        elif s == Stage.BRIDGE:
            if self.opcode in ("BRIDGE_BR", "CREATE_MEM", "REGENERATE", "REPAIR_NODE"):
                self.br_active = True
                self.qsr["bridge_active"] = True
            if self.opcode in ("BRIDGE_TC", "ATTACH_TS", "TRANS_CTX_REG", "COMPARE_TIME"):
                self.tc_active = True
                self.qsr["bridge_active"] = True
            self.stage = Stage.REGENERATE
        elif s == Stage.REGENERATE:
            for i, v in enumerate(self.qr):
                if v not in DIGIT:
                    self.qr[i] = "B"
            self.stage = Stage.COMMIT
        elif s == Stage.COMMIT:
            if self.opcode == "CREATE_MEM":
                addr = self.spatial_addr(self.hmu_next, "B")
                self.weave[addr] = HMU(
                    b="B", t="T", r="R", c="C",
                    br=self.br_active, tc=self.tc_active, tag=self.hmu_next & 0x3F
                )
                self.hmu_next += 1
            self.stage = Stage.ADVANCE
        elif s == Stage.ADVANCE:
            if self.opcode == "END_RETURN" or self.qsr["halt"]:
                self.qsr["halt"] = True
                self.stage = Stage.HALT
            elif self.opcode == "REPEAT_BEGIN":
                self.qip = 0
                self.stage = Stage.FETCH
            else:
                self.qip += 1
                self.stage = Stage.FETCH
        else:
            self.stage = Stage.HALT

    def execute(self) -> None:
        op = self.opcode
        if op == "BEGIN_PROGRAM":
            self.qr[0] = "B"
            self.qsr["halt"] = False
            self.log("BEGIN_PROGRAM")
        elif op == "END_RETURN":
            self.qsr["halt"] = True
            self.log("RETURN_TO_BASE")
        elif op == "CREATE_MEM":
            self.log("CREATE_MEMORY_NODE")
        elif op == "START_TRACE":
            self.qr[2] = "T"
            self.qsr["time_trace_active"] = True
            self.log("START_TIME_TRACE")
        elif op == "READ_MEM":
            # read newest HMU if any
            if self.weave:
                h = self.weave[max(self.weave)]
                self.qr[3] = h.c
            self.log("READ_MEMORY")
        elif op == "COMPARE_CTX":
            self.qr[1] = "C" if self.qr[0] == self.qr[3] else "T"
            self.log("COMPARE_CONTEXT")
        elif op == "TRANS_CTX_REG":
            self.qr[0] = "R"
            self.log("TRANSITION_CONTEXT_REGENERATE")
        elif op == "GEN_OUTPUT":
            self.qr[3] = self.qr[0]
            self.log("GENERATE_OUTPUT")
        elif op == "ADD_Q4":
            a, b = DIGIT[self.qr[0]], DIGIT[self.qr[1]]
            self.qr[0] = FROM_DIGIT[(a + b) % 4]
            self.log(f"ADD_Q4 -> {self.qr[0]}")
        else:
            self.log(op)


def dump_regs(cpu: CPU) -> None:
    print("REGISTERS")
    for i, v in enumerate(cpu.qr):
        print(f"QR{i} = {v} ({ONEHOT[v]})")
    print(f"QIR = {cpu.qir}")
    print(f"QIP = {cpu.qip:04d}")
    print(f"QSR = {'HALT' if cpu.qsr['halt'] else 'ACTIVE'}")
    print(f"QBR = B_R:{'ACTIVE' if cpu.br_active else 'OFF'} / T_C:{'ACTIVE' if cpu.tc_active else 'OFF'}")


def dump_mem(cpu: CPU) -> None:
    print("MEMORY MAP")
    if not cpu.weave:
        print("(empty)")
        return
    for addr, h in sorted(cpu.weave.items()):
        print(f"HMU@{addr}")
        print(f"  B={h.b} T={h.t} R={h.r} C={h.c} BR={h.br} TC={h.tc} tag={h.tag}")


DEMO = "BBB BBC BTT CBB CBC TCR BRC TBB"


def main() -> int:
    prog = DEMO.split()
    print("Q4 behavioral sim (Artix-7 RTL twin)")
    print(f"LOAD {DEMO}")
    print("RUN")
    cpu = CPU(imem=prog)
    cpu.run_until_halt()
    dump_regs(cpu)
    dump_mem(cpu)
    assert cpu.qsr["halt"], "Expected HALT"
    assert cpu.trace[0].endswith("BEGIN_PROGRAM")
    assert any("CREATE_MEMORY_NODE" in t for t in cpu.trace)
    assert any("RETURN_TO_BASE" in t for t in cpu.trace)
    print("PASS: demo program reached HALT")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
