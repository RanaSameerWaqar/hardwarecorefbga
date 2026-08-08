# Q4 Four-State CPU — Hardware Prototype (Artix-7)

Complete guide to this repository: what the project is, what every folder/file does, which tools you need, and how to build, simulate, and run the prototype.

---

## 1. Project overview

This project implements an **FPGA-based prototype** of the **Q4 Quad-Logic Spatial Weave CPU** — a four-state computing architecture (not binary). Logical states are:

| Symbol | Meaning |
|--------|---------|
| **B** | Base / Begin / Build |
| **T** | Time / Trace / Transition |
| **R** | Regenerate / Repeat / Repair / Resolve |
| **C** | Connect / Context / Compare |

### Goals (from client SOW / BRD)

- Validate Q4 architecture in hardware (FPGA first).
- Execute Q4 triad instructions through a **9-stage** pipeline.
- Support a **dual-mode ALU** (Numeric Base4 + Semantic BTRC).
- Provide **Bridge** logic (B↔R, T↔C), **Spatial Weave** memory, and **host control** (load / pause / reset / step / inspect).
- Coordinate with client software (QDOS / Base4 RTOS) via a USB-UART bridge.
- Hardware parts cost is client-reimbursed; this repo is the engineering deliverable (RTL + host + docs).

### What this repo delivers today (Phase 1)

| Deliverable | Status |
|-------------|--------|
| SystemVerilog Q4 CPU RTL (one-hot BTRC on Artix-7) | Done |
| 9-stage core, decoder, ALU, bridge, Spatial Weave BRAM | Done |
| UART host bridge + Python QDOS CLI | Done |
| Arty A7-35T constraints + Vivado TCL | Done |
| Behavioral Python sim + SV testbench | Done |
| Client PDF set (deduped / renamed) | Done |
| Mixed-signal DAC / comparator PCB (Phase 2) | Documented only — not in bitstream |

---

## 2. Target hardware

| Item | Value |
|------|--------|
| Board | Digilent **Arty A7-35T** |
| FPGA | AMD / Xilinx **Artix-7** `xc7a35ticsg324-1L` |
| Clock | 100 MHz (`E3`) |
| Host link | USB-UART @ **115200 8N1** |
| LEDs | Status: halt / busy / T-lane / B-lane |

Swap to another Artix-7 board by editing [`constr/arty_a7_35t.xdc`](constr/arty_a7_35t.xdc) pinouts.

---

## 3. Tools required

### Required for FPGA bitstream

| Tool | Purpose | Notes |
|------|---------|--------|
| **AMD Vivado** (ML Edition or Webpack) | Synth / place / route / bitstream | Install Artix-7 device support |
| Digilent **Arty A7-35T** board | Run hardware | USB cable for power + UART + JTAG |
| **Vivado Hardware Manager** or Digilent Adept | Program `.bit` | Built into Vivado |

Suggested install: [Vivado Download](https://www.xilinx.com/support/download.html) → select Artix-7.

### Required for host PC control

| Tool | Purpose |
|------|---------|
| **Python 3.10+** | Run QDOS UART CLI and behavioral sim |
| **pyserial** | Serial port I/O (`pip install -r host/requirements.txt`) |
| Windows Device Manager / `mode` | Find COM port (e.g. `COM5`) |

### Optional (simulation / CI)

| Tool | Purpose |
|------|---------|
| Vivado **xsim** | Run [`sim/tb_q4_core.sv`](sim/tb_q4_core.sv) |
| Icarus Verilog / Verilator | Open-source RTL sim (if installed) |
| **Python only** | [`sim/run_q4_sim.py`](sim/run_q4_sim.py) — no FPGA tools needed |

### Optional (Phase 2 mixed-signal — later)

| Tool / gear | Purpose |
|-------------|---------|
| STM32 / MCU or FPGA boot manager | SPI Flash → DAC load path |
| Precision DAC + comparator array | Native voltage B/T/R/C |
| Oscilloscope / logic analyzer | Guard-band and hand-off debug |
| KiCad / Altium | Bootloader PCB schematics |
| LTspice | Analog front-end simulation |

### Not required for Phase 1

- PCIe / Ethernet stack  
- ASIC / custom silicon  
- Full Base4 RTOS (client software team)  

---

## 4. Repository structure

```
Hardware Setup/
├── README.md                 ← this file
├── docs/
│   └── ARCHITECTURE.md       ← short architecture summary
├── pdfs/                     ← client reference PDFs (cleaned)
├── rtl/                      ← SystemVerilog design
│   ├── filelist.f            ← Vivado / Verilator file order
│   ├── pkg/q4_pkg.sv         ← types, one-hot, opcodes, commands
│   ├── core/                 ← CPU pipeline + ALU + bridge + decoder
│   ├── mem/                  ← Spatial Weave BRAM + address generator
│   ├── host/                 ← UART + host command bridge
│   └── top/q4_arty_a7_top.sv ← board top-level
├── constr/
│   ├── arty_a7_35t.xdc       ← pin / clock constraints
│   └── vivado_synth.tcl      ← batch synthesis script
├── sim/
│   ├── tb_q4_core.sv         ← RTL testbench (demo program)
│   └── run_q4_sim.py         ← Python behavioral twin (no Vivado)
├── host/
│   ├── qdos.py               ← QDOS-like UART CLI
│   └── requirements.txt      ← pyserial
└── programs/
    └── demo_triads.q4        ← demo instruction list
```

---

## 5. File-by-file reference

### Documentation & client PDFs

| File | Description |
|------|-------------|
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | State map, pipeline, blocks, Phase-2 note |
| [`pdfs/Q4_BRD_Four-State_CPU_Prototype_v1.0_2026-07-22.pdf`](pdfs/Q4_BRD_Four-State_CPU_Prototype_v1.0_2026-07-22.pdf) | Business Requirements Document (modules, stack, success criteria) |
| [`pdfs/Q4_SOW_Software_and_Hardware_2026-07-18.pdf`](pdfs/Q4_SOW_Software_and_Hardware_2026-07-18.pdf) | Scope of Work (roles, voltage model, deliverables) |
| [`pdfs/Q4_Quad_Logic_Computing_V0.1_pp62-122_2026-07-17.pdf`](pdfs/Q4_Quad_Logic_Computing_V0.1_pp62-122_2026-07-17.pdf) | Architecture / ISA / VM guidance (pages 62–122) |
| [`pdfs/Q4_HIL_Bootloader_10-Day_Sprint_Plan.pdf`](pdfs/Q4_HIL_Bootloader_10-Day_Sprint_Plan.pdf) | HIL & bootloader 10-day sprint plan |
| [`pdfs/Q4_Mixed_Signal_Bootloader_Architecture_Guide.pdf`](pdfs/Q4_Mixed_Signal_Bootloader_Architecture_Guide.pdf) | SPI → DAC → comparator → `BOOT_COMPLETE` guide |

### RTL — package & core

| File | Description |
|------|-------------|
| [`rtl/pkg/q4_pkg.sv`](rtl/pkg/q4_pkg.sv) | `q4_t` one-hot types, triad packing, 9 stages, opcodes, QSR/HMU structs, UART command bytes, voltage constants (mV) |
| [`rtl/core/q4_decoder.sv`](rtl/core/q4_decoder.sv) | Triad → opcode / category / B-T-R-C lane enables (starter 64-slot ISA) |
| [`rtl/core/q4_alu.sv`](rtl/core/q4_alu.sv) | Dual-mode ALU: Numeric Base4 + Semantic BTRC |
| [`rtl/core/q4_bridge.sv`](rtl/core/q4_bridge.sv) | B↔R and T↔C bridge transforms |
| [`rtl/core/q4_core.sv`](rtl/core/q4_core.sv) | Register file + 9-stage FSM + execute/commit/advance |

### RTL — memory & host

| File | Description |
|------|-------------|
| [`rtl/mem/q4_spatial_addr.sv`](rtl/mem/q4_spatial_addr.sv) | Sequence / strand / layer → BRAM address (Hilbert-ready interleave) |
| [`rtl/mem/q4_memory.sv`](rtl/mem/q4_memory.sv) | Dual-port HMU weave BRAM + instruction memory |
| [`rtl/host/uart_tx.sv`](rtl/host/uart_tx.sv) | UART transmitter 8N1 |
| [`rtl/host/uart_rx.sv`](rtl/host/uart_rx.sv) | UART receiver 8N1 |
| [`rtl/host/q4_host_bridge.sv`](rtl/host/q4_host_bridge.sv) | Command parser: LOAD/RUN/PAUSE/RESET/STEP/REGS/MEM/DIAG/RESULT |
| [`rtl/top/q4_arty_a7_top.sv`](rtl/top/q4_arty_a7_top.sv) | Wires clock, reset, UART, LEDs, core, memory, host |
| [`rtl/filelist.f`](rtl/filelist.f) | Ordered source list for tools |

### Constraints, sim, host, programs

| File | Description |
|------|-------------|
| [`constr/arty_a7_35t.xdc`](constr/arty_a7_35t.xdc) | Clock, reset, UART, LED pins |
| [`constr/vivado_synth.tcl`](constr/vivado_synth.tcl) | Batch create project + synth |
| [`sim/tb_q4_core.sv`](sim/tb_q4_core.sv) | Loads demo triads into ROM, runs until HALT |
| [`sim/run_q4_sim.py`](sim/run_q4_sim.py) | Same demo in pure Python (works without Vivado) |
| [`host/qdos.py`](host/qdos.py) | Interactive / `--demo` UART controller |
| [`host/requirements.txt`](host/requirements.txt) | `pyserial>=3.5` |
| [`programs/demo_triads.q4`](programs/demo_triads.q4) | `BBB BBC BTT CBB CBC TCR BRC TBB` |

---

## 6. Q4 state encoding

### On FPGA (Phase 1 — digital one-hot)

Per SOW FPGA guidance (binary-safe tracing):

| State | One-hot | Digit (Base4) |
|-------|---------|---------------|
| B | `1000` | 0 |
| T | `0100` | 1 |
| R | `0010` | 2 |
| C | `0001` | 3 |
| INVALID | `0000` | — |

### Physical voltage model (Phase 2 — SOW / BRD authority)

Envelope **0 V – 2.6 V** with ~**0.2 V** guard bands:

| State | Valid band | Nominal |
|-------|------------|---------|
| B | 0.1 – 0.5 V | **0.3 V** |
| T | 0.8 – 1.2 V | **1.0 V** |
| R | 1.5 – 1.9 V | **1.7 V** |
| C | 2.2 – 2.6 V | **2.4 V** |

> Note: the mixed-signal bootloader PDF shows alternate DAC levels (0.4 / 1.2 / 2.0 / 2.8 V). This repo treats **SOW/BRD** as authoritative until the client confirms otherwise.

---

## 7. CPU architecture

### Nine-stage execution loop

```
Fetch → Validate → Decode → Classify → Execute → Bridge → Regenerate → Commit → Advance
```

Then either fetch the next triad, idle (single-step), or **HALT**.

### Major blocks

```
Host (PC / QDOS)
    │ UART 115200
    ▼
q4_host_bridge ──► imem load / run / step / peek
    │
    ▼
q4_core (9-stage) ◄── q4_decoder / q4_alu / q4_bridge
    │
    ├── Instruction memory (triads)
    └── Spatial Weave HMU BRAM ◄── q4_spatial_addr
```

### Registers

| Register | Role |
|----------|------|
| QR0–QR3 | General Q4 data cells |
| QIR | Current triad instruction |
| QIP | Instruction pointer |
| QSR | Status (valid, bridge, halt, …) |
| QBR / QMR / QAR | Bridge / memory / address helpers |

### Dual-mode ALU

- **Numeric** (`CMD 0x10`): Base4 ADD / SUB / INC / DEC / COMPARE  
- **Semantic** (`CMD 0x11`): BTRC symbolic transitions (e.g. T+R → regeneration)

### Bridge processor

- **B ↔ R** — base ↔ regeneration path  
- **T ↔ C** — time ↔ context path  

### Spatial Weave memory

Each **HMU** word stores `{B, T, R, C, br_bridge, tc_bridge, tag}`.  
Addresses are generated from sequence + strand + layer (interleaved map; Hilbert-ready).

---

## 8. Instruction set (starter)

Instructions are **3-symbol triads** (`4³ = 64` possible slots). Documented starter set includes:

| Triad | Operation |
|-------|-----------|
| BBB | Begin program |
| TBB | End / return to base (HALT) |
| BBC | Create memory node |
| BBR | Create process |
| BTT | Start time trace |
| BTC | Attach timestamp |
| BCC | Create connection |
| BRC | Generate output |
| CBB | Read memory |
| CBC | Compare within context |
| CCT | Compare across time |
| CCR | Revise connection |
| CCC | Lock context |
| TTC | Track sequence |
| TCR | Transition context → regenerate |
| TRC | Create branch |
| RBB | Repeat from beginning |
| RBC / RCC | Repair node / connection |
| RRT | Recursive time loop |
| RRR | Regenerate |
| RTC | Resolve conflict |
| RCB | Return calculated result |
| BTR / BRT / TBT / TBR / CTC | ALU helpers |
| BRB / TCT | Explicit bridge BR / TC |

Unused valid triads decode as **NOP**.

### Demo program

```
BBB BBC BTT CBB CBC TCR BRC TBB
```

Expected: begin → create HMU → time trace → read/compare → bridge regen → output → **HALT**.

---

## 9. Host UART protocol

Baud: **115200**, format **8N1**.

### Commands (host → FPGA)

| Byte | Name | Payload / response |
|------|------|--------------------|
| `0x01` | LOAD | `N`, then `N` bytes (1 byte per triad) |
| `0x02` | RUN | — |
| `0x03` | PAUSE | — |
| `0x04` | RESET | soft-reset core |
| `0x05` | STEP | one instruction |
| `0x06` | REGS | → 9 bytes (QR0–3, QIR, QIP, QSR, stage) |
| `0x07` | MEM | → 6 bytes (HMU peek) |
| `0x08` | DIAG | → 4 bytes (magic, halt, stage, QIP) |
| `0x09` | RESULT | → 2 bytes (QR3, halt) |
| `0x10` | Numeric ALU mode | — |
| `0x11` | Semantic ALU mode | — |

### Triad byte packing (LOAD)

Each instruction byte:

```
[7:6]=A digit  [5:4]=B digit  [3:2]=C digit  [1:0]=00
digits: B=0 T=1 R=2 C=3
```

Example: `BBB` → `0x00`, `TBB` → `0x40` (T=1 in bits [7:6]).

---

## 10. How to run — step by step

### A. No FPGA tools (behavioral sim) — works now

```bash
cd "C:\Users\ranas\OneDrive\Desktop\Hardware Setup"
python sim/run_q4_sim.py
```

You should see the demo trace and `PASS: demo program reached HALT`.

### B. Host CLI dependencies

```bash
cd "C:\Users\ranas\OneDrive\Desktop\Hardware Setup"
pip install -r host/requirements.txt
```

### C. Vivado GUI build

1. Open Vivado → **Create Project** → RTL project.  
2. Part: **`xc7a35ticsg324-1L`**.  
3. Add all files listed in [`rtl/filelist.f`](rtl/filelist.f).  
4. Add constraints [`constr/arty_a7_35t.xdc`](constr/arty_a7_35t.xdc).  
5. Set top module: **`q4_arty_a7_top`**.  
6. Run **Synthesis** → **Implementation** → **Generate Bitstream**.  
7. Open Hardware Manager → program the Arty A7.

### D. Vivado batch synth

From a **Vivado Tcl Shell** (or `vivado -mode batch`):

```tcl
cd {C:/Users/ranas/OneDrive/Desktop/Hardware Setup/constr}
source vivado_synth.tcl
```

### E. RTL simulation (Vivado xsim)

1. Add [`sim/tb_q4_core.sv`](sim/tb_q4_core.sv) as sim top (do not need board UART for this TB).  
2. Include package + core + mem sources.  
3. Run simulation until `$display("PASS: ...")`.

### F. Control hardware from PC

1. Plug Arty USB (UART shows as COMx).  
2. Run:

```bash
python host/qdos.py -p COM5
```

3. Interactive commands:

```
QDOS> LOAD BBB BBC BTT CBB CBC TCR BRC TBB
QDOS> RUN
QDOS> DIAG
QDOS> REGS
QDOS> RESULT
```

Or one-shot:

```bash
python host/qdos.py -p COM5 --demo
```

---

## 11. LED meanings (Arty)

| LED bit | Meaning |
|---------|---------|
| `[3]` | Halted |
| `[2]` | Busy (in pipeline) |
| `[1]` | T-lane active |
| `[0]` | B-lane active |

---

## 12. Development phases

| Phase | Focus | In this repo |
|-------|--------|--------------|
| **1 — FPGA digital** | One-hot Q4 CPU + UART host | **Yes** |
| **2 — Mixed-signal HIL** | SPI Flash → DAC → comparators → `BOOT_COMPLETE` | Specs in `pdfs/` only |
| **3 — Native multi-level** | True four-voltage logic / silicon path | Future R&D |

Staged path from client docs: software VM → FPGA one-hot → lab DAC/comparators → native four-level hardware.

---

## 13. Success criteria (prototype)

The Phase-1 build is successful when:

1. Demo triad program reaches **HALT** in sim and/or on FPGA.  
2. Host can **LOAD / STEP / RUN / REGS / MEM / DIAG**.  
3. One-hot BTRC encoding and 9-stage loop behave as specified.  
4. Vivado produces a bitstream for **Arty A7-35T**.  
5. Docs clearly separate digital encoding vs Phase-2 voltage bands.

---

## 14. Team coordination (from SOW)

| Track | Focus | This repo |
|-------|--------|-----------|
| FPGA / RTL | Pipeline, registers, BRAM, one-hot | Primary |
| Systems software | QDOS / drivers / RTOS | UART CLI stub (`host/qdos.py`) |
| Mixed-signal | DAC / comparators / bootloader | Phase 2 (PDF only) |
| Architect / math | Hilbert map, restoration algorithms | Spatial addr + regenerate stage stubs |

---

## 15. Troubleshooting

| Problem | What to try |
|---------|-------------|
| `python` / `pyserial` missing | Install Python 3; `pip install -r host/requirements.txt` |
| Vivado / `vivado` not on PATH | Use Vivado Tcl Shell, or add Vivado `bin` to PATH |
| Wrong COM port | Device Manager → Ports (COM & LPT) |
| No UART response | Confirm bitstream programmed; baud 115200; correct RX/TX pins in XDC |
| Sim timeout / no HALT | Ensure demo ends with `TBB`; check reset released |
| Voltage confusion | Use SOW 0.3/1.0/1.7/2.4 V for Phase 2; FPGA uses one-hot only |

---

## 16. Quick command cheat sheet

```bash
# Behavioral demo (no FPGA)
python sim/run_q4_sim.py

# Host dependencies
pip install -r host/requirements.txt

# Hardware QDOS
python host/qdos.py -p COM5
python host/qdos.py -p COM5 --demo
```

```tcl
# Vivado batch (from constr/)
source vivado_synth.tcl
```

---

## 17. License / confidentiality

Client materials in `pdfs/` are marked **confidential** (© Robby Joshi / project sponsors). Treat this workspace as proprietary engineering work product unless the client states otherwise.

---

*Last updated for the Artix-7 Phase-1 prototype in this repository. For deeper architecture notes see [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).*
