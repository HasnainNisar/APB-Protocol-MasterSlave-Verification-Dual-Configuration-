# APB Protocol Master/Slave Testbench Lab (Dual Configuration)

A SystemVerilog/Verilog lab implementing the **APB (Advanced Peripheral Bus)** protocol from *both* sides of
the interface — once with the master in the testbench and the slave in synthesizable RTL, and once with the
roles reversed. Both configurations support **variable wait-state insertion** and drive **PSLVERR** based on
address decoding, and both were functionally simulated in ModelSim and synthesized in Quartus Prime.

## Overview

| | |
|---|---|
| **Protocol** | APB (Advanced Peripheral Bus) |
| **Address width** | 4-bit (16 addressable locations) |
| **Data width** | 32-bit |
| **Simulator** | ModelSim — Intel FPGA Starter Edition |
| **Synthesis target** | Cyclone V SoC, 5CSEMA5F31C6 (Intel Quartus Prime) |
| **Test sequence** | WRITE followed by READ, for every address 0–15 |
| **Extra credit** | `PSLVERR = 1` whenever `PADDR >= 4`, else `0` |
| **Result** | All 16 read-backs verified OK in both configurations; both RTL modules synthesized with 0 errors |

## Two Configurations, One Protocol

| | Master | Slave |
|---|---|---|
| **Part 1** | Testbench (behavioral, `apb_write`/`apb_read` tasks) | **RTL** (`part1_apb_slave.v`) — synthesizable, variable wait states, PSLVERR logic |
| **Part 2** | **RTL** (`part2_apb_master.v`) — synthesizable FSM | Testbench (behavioral process) — variable wait states, same PSLVERR rule |

Verifying the protocol from both directions exercises the handshake logic on each side independently: Part 1
proves the slave's RTL correctly handles wait-state insertion and address decoding under testbench-driven
stimulus; Part 2 proves the master's RTL FSM correctly waits out `PREADY` and interprets `PSLVERR` when driven
by an external (testbench) slave with unpredictable timing.

```
APB_Lab/
 ├── Part1/
 │   ├── part1_apb_slave.v        ← RTL slave, variable wait states + PSLVERR
 │   └── part1_apb_master_tb.v    ← TB master with reusable read/write tasks
 └── Part2/
     ├── part2_apb_master.v       ← RTL master FSM
     └── part2_apb_slave_tb.v     ← TB slave process, variable wait states + PSLVERR
```

## Protocol Handshake

Both parts follow the standard APB two-phase transfer:

1. **SETUP phase** — `PSEL = 1`, `PENABLE = 0`, address/control lines driven.
2. **ACCESS phase** — `PENABLE = 1` asserted the following cycle; the slave holds `PREADY = 0` for as many
   cycles as its (variable) wait-state count requires, then asserts `PREADY = 1` to complete the transfer.
3. **PSLVERR** — asserted (`1`) whenever `PADDR >= 4` during the ACCESS phase, and deasserted (`0`) otherwise,
   demonstrating basic address-range error decoding on top of the base protocol.

The slave's wait-state generator inserts a variable number of idle cycles before asserting `PREADY`, modeling
a realistic, non-zero-latency peripheral rather than a trivial always-ready slave.

## Test Methodology

- A 16×32-bit memory array (matching the 4-bit address range) backs the slave storage in both parts.
- For every address `0` through `15`: a **WRITE** is issued with a driven data value, immediately followed by
  a **READ** to the same address.
- Each read-back is checked against the originally written value and logged as `OK` on a match.
- `PSLVERR` behavior is checked implicitly by observing it toggle to `1` exactly at `PADDR >= 4` in the
  transcript/waveform.

## Results

**Part 1 (TB master → RTL slave):** all 16 write/read pairs completed successfully, `PSLVERR` correctly low
for addresses 0–3 and high for addresses 4–15, confirmed in both the transcript log and waveform capture.

**Part 2 (RTL master → TB slave):** identical 16/16 write/read verification, with the RTL master FSM
correctly respecting the testbench slave's variable `PREADY` timing and reading back the matching `PSLVERR`
value on each transfer.

**Synthesis:** both `part1_apb_slave.v` and `part2_apb_master.v` compiled successfully in Quartus Prime
(Cyclone V, 5CSEMA5F31C6) with 0 errors, confirming both RTL modules are fully synthesizable — not just
simulation-only models.

## How to Run (ModelSim)

```tcl
# Part 1
vlib work
vlog Part1/part1_apb_slave.v Part1/part1_apb_master_tb.v
vsim -gui work.part1_apb_master_tb
add wave -r /*
run -all

# Part 2
vlib work
vlog Part2/part2_apb_master.v Part2/part2_apb_slave_tb.v
vsim -gui work.part2_apb_slave_tb
add wave -r /*
run -all
```

## Screenshots

![Part 1 Transcript](screenshots/part1_transcript.jpeg)
*Part 1 — ModelSim transcript: WRITE followed by READ for addresses 0–15, PSLVERR low for addr < 4 and high for addr >= 4, each READ confirmed OK against the written data.*

![Part 1 Waveform](screenshots/part1_waveform.png)
*Part 1 — waveform of PCLK, PRESETn, PSEL, PENABLE, PWRITE, PADDR, PWDATA, PRDATA, PREADY, PSLVERR, showing the SETUP/ACCESS phases and wait-state insertion by the RTL slave.*

![Part 2 Transcript](screenshots/part2_transcript.jpeg)
*Part 2 — ModelSim transcript: same write/read sweep across addresses 0–15, now driven by the RTL master against the testbench slave, with PSLVERR toggling at address 4 and all reads OK.*

![Part 2 Waveform](screenshots/part2_waveform.png)
*Part 2 — waveform of the same APB signal set, generated by the RTL master FSM while the testbench slave process inserts variable wait states and drives PSLVERR.*

![Part 1 Slave RTL Synthesis](screenshots/part1_slave_quartus_synthesis.jpeg)
*Quartus Prime compilation flow summary for the Part 1 RTL slave (`part1_apb_slave.v`) — 0 errors, confirming synthesizability.*

![Part 2 Master RTL Synthesis](screenshots/part2_master_quartus_synthesis.jpeg)
*Quartus Prime compilation flow summary for the Part 2 RTL master (`part2_apb_master.v`) — 0 errors, confirming synthesizability.*

## Key Concepts Demonstrated

- APB protocol handshake (SETUP/ACCESS phases) implemented and verified from both the master and slave side
- Variable wait-state modeling for realistic peripheral response timing
- Address-based error signaling (`PSLVERR`) via simple range decoding
- Synthesizable RTL design for both an APB slave and an APB master FSM (Verilog)
- Reusable behavioral master tasks (`apb_write`, `apb_read`) for protocol-level testbench stimulus
- Cross-verification methodology: same test sequence and checks applied in two mirrored configurations
- RTL synthesizability confirmed independently of functional simulation (Quartus Prime, Cyclone V)
