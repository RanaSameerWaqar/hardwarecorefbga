# Q4 Architecture (Artix-7 Prototype)

## State model
| Symbol | Meaning | One-hot | SOW voltage (nominal) |
|--------|---------|---------|------------------------|
| B | Base / Begin / Build | `1000` | 0.3 V |
| T | Time / Trace / Transition | `0100` | 1.0 V |
| R | Regenerate / Repeat / Repair | `0010` | 1.7 V |
| C | Connect / Context / Compare | `0001` | 2.4 V |

Guard bands (~0.2 V) apply to Phase-2 mixed-signal; FPGA uses discrete one-hot only.

## Nine-stage loop
Fetch → Validate → Decode → Classify → Execute → Bridge → Regenerate → Commit → Advance

## Blocks
- **Triad decoder** — 3-cell instruction → opcode / category / B-T-R-C lane enables
- **Dual-mode ALU** — Numeric Base4 and Semantic BTRC (`CMD 0x10` / `0x11`)
- **Bridge processor** — B↔R and T↔C paths
- **Spatial address generator** — sequence/strand/layer → BRAM address (Hilbert-ready interleave)
- **HMU BRAM** — `{B,T,R,C, br_bridge, tc_bridge, tag}`
- **Host bridge** — UART APIs: load, run, pause, reset, step, regs, mem, diag, result

## Registers
QR0–QR3, QIR, QIP, QSR, QBR, QMR, QAR (QAR strand cell used for Spatial Weave)

## Phase-2 stubs
Mixed-signal bootloader (SPI → DAC → comparators → `BOOT_COMPLETE`) is documented in `pdfs/Q4_Mixed_Signal_Bootloader_Architecture_Guide.pdf` and is **not** in this bitstream.
