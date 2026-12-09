# UART Transmitter and Receiver Design Using Verilog HDL

A clean, synthesizable **Verilog-2001** implementation of a **Universal Asynchronous Receiver/Transmitter (UART)** operating in **8N1** format (8 data bits, no parity, 1 stop bit) at **100 MHz system clock** and **9600 baud** (parameterized). Designed for **Xilinx Vivado** synthesis, RTL simulation, and FPGA deployment.

---

## Table of Contents
1. [Project Title](#uart-transmitter-and-receiver-design-using-verilog-hdl)
2. [Introduction](#2-introduction)
3. [Problem Statement](#3-problem-statement)
4. [Objectives](#4-objectives)
5. [UART Communication Overview](#5-uart-communication-overview)
6. [UART Frame Format](#6-uart-frame-format)
7. [Block Diagram](#7-block-diagram)
8. [System Architecture](#8-system-architecture)
9. [Module Description](#9-module-description)
10. [FSM Explanation](#10-fsm-explanation)
11. [Baud Rate Calculation](#11-baud-rate-calculation)
12. [Tools and Technologies](#12-tools-and-technologies)
13. [Project Folder Structure](#13-project-folder-structure)
14. [Simulation Procedure](#14-simulation-procedure)
15. [Test Cases](#15-test-cases)
16. [Simulation Results](#16-simulation-results)
17. [Waveform Analysis](#17-waveform-analysis)
18. [Applications](#18-applications)
19. [Advantages](#19-advantages)
20. [Limitations](#20-limitations)
21. [Conclusion](#21-conclusion)

---

## 2. Introduction
Serial communication reduces pin count and wiring complexity compared to parallel buses. **UART (Universal Asynchronous Receiver/Transmitter)** is one of the most widely used serial protocols in embedded systems, microcontrollers, and FPGA-to-PC interfaces. Because UART is asynchronous (no shared clock line), reliable data recovery requires accurate baud-rate timing, metastability protection on the receive line, and center-bit sampling.

This project implements a modular, beginner-friendly, **Verilog-2001** UART transceiver (`uart_tx`, `uart_rx`, and `uart_top`) accompanied by a self-checking testbench (`uart_tb`) and Vivado XDC constraints (`uart_top.xdc`).

---

## 3. Problem Statement
Digital systems such as FPGAs process data internally in parallel bytes (8 bits wide), whereas external serial interfaces (such as USB-to-UART bridges and serial terminals) transmit and receive 1 bit at a time without a shared clock. A synthesizable RTL hardware controller is required to:
- Serialize 8-bit parallel data into standard 8N1 UART frames with precise baud timing.
- Safely synchronize an asynchronous serial input to the local 100 MHz FPGA clock domain.
- Recover 8-bit parallel bytes accurately using center-bit sampling and detect invalid stop bits (framing errors).

---

## 4. Objectives
- Design and implement a parameterized **UART Transmitter** (`uart_tx.v`) using a 4-state FSM (`IDLE`, `START`, `DATA`, `STOP`).
- Design and implement a parameterized **UART Receiver** (`uart_rx.v`) with a 2-flip-flop synchronizer, falling-edge start-bit detector, center-bit sampler, and framing-error flag.
- Integrate both modules in a **Top-Level Transceiver** (`uart_top.v`) with an internal loopback multiplexer for self-testing.
- Develop a self-checking **Verilog Testbench** (`uart_tb.v`) covering standard patterns, back-to-back frames, reset recovery, and invalid stop-bit error injection.
- Maintain clean, synthesizable **Verilog-2001** RTL compatible with **Xilinx Vivado**.

---

## 5. UART Communication Overview
- **Asynchronous:** No clock signal is transmitted between sender and receiver. Both sides are configured to the same **baud rate** (9600 bps).
- **Serial:** Bits travel sequentially over a single wire (`uart_txd` for transmit, `uart_rxd` for receive).
- **Full-Duplex:** Independent TX and RX modules allow simultaneous transmission and reception.
- **Clock-Enable Timing:** Rather than generating a separate divided clock (which causes clock-domain crossing and routing skew in FPGAs), both `uart_tx` and `uart_rx` run on the single 100 MHz system clock and use integer counters to time bit boundaries.

---

## 6. UART Frame Format
This design implements the **8N1** frame format (**10 bits total per byte**):

```text
Idle      Start   D0    D1    D2    D3    D4    D5    D6    D7   Stop   Idle
─────┐         ┌─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬──────┬──────
  1  │    0    │ LSB │     │     │     │     │     │     │ MSB │  1   │  1
     └─────────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┘
      |<---------------- 10-bit UART Frame (9600 8N1) ---------------->|
```

1. **Idle State (`1`):** Line remains logic HIGH when no transfer is active.
2. **Start Bit (`0`):** Logic LOW for 1 bit period to signal the start of a frame.
3. **Data Bits (`D0`–`D7`):** 8 data bits sent **LSB first** (`bit 0` through `bit 7`).
4. **Stop Bit (`1`):** Logic HIGH for 1 bit period to return the line to idle and allow framing validation.

---

## 7. Block Diagram

![UART System Block Diagram](Documentation/block_diagram.png)

```text
          8-BIT TRANSMIT DATA (tx_data[7:0], tx_start)
                               |
                               v
                   +-----------------------+
                   |   UART TRANSMITTER    |
                   |       (uart_tx)       |
                   | - FSM Control         |---> tx_busy, tx_done
                   | - 8-bit Latch/Shift   |
                   | - Baud Counter        |
                   +-----------------------+
                               |
                       tx_serial_internal ──────> uart_txd (External TX Pin)
                               |
                               v
                   +-----------------------+
    uart_rxd ----->| 0    Loopback MUX     |<--- loopback_en
                   | 1                     |
                   +-----------------------+
                               |
                         rx_serial_mux
                               |
                               v
                   +-----------------------+
                   |     UART RECEIVER     |
                   |       (uart_rx)       |
                   | - 2-FF Synchronizer   |
                   | - Edge Detector       |---> rx_data[7:0]
                   | - FSM & Center Sample |---> data_valid, framing_error
                   +-----------------------+
```

---

## 8. System Architecture
The top-level module `uart_top` wraps `uart_tx` and `uart_rx` under a single synchronous clock (`clk`) and active-high synchronous reset (`rst`):
- **Internal Loopback (`loopback_en = 1`):** Connects `uart_tx`'s serial output (`tx_serial_internal`) directly to `uart_rx`'s serial input (`rx_serial_mux`) for internal verification without external jumpers.
- **Normal External Mode (`loopback_en = 0`):** Routes the external `uart_rxd` pin to `uart_rx` while driving `uart_txd` from `uart_tx`.

---

## 9. Module Description

| File | Module | Role | Key Signals |
| :--- | :--- | :--- | :--- |
| [uart_tx.v](RTL/uart_tx.v) | `uart_tx` | Parallel-to-serial transmitter | `tx_start`, `tx_data[7:0]`, `tx_serial`, `tx_busy`, `tx_done` |
| [uart_rx.v](RTL/uart_rx.v) | `uart_rx` | Serial-to-parallel receiver with 2-FF sync & framing check | `rx_serial`, `rx_data[7:0]`, `data_valid`, `framing_error` |
| [uart_top.v](RTL/uart_top.v) | `uart_top` | Integrates TX, RX, and loopback multiplexer | `loopback_en`, `uart_txd`, `uart_rxd` |
| [uart_tb.v](Testbench/uart_tb.v) | `uart_tb` | Self-checking testbench with VCD waveform dump | `total_tests`, `passed_tests`, `failed_tests` |
| [uart_top.xdc](Constraints/uart_top.xdc) | — | 100 MHz clock constraint & pin placeholders | `create_clock`, `set_false_path` |

---

## 10. FSM Explanation

### Transmitter FSM (`uart_tx`)
```mermaid
stateDiagram-v2
    [*] --> STATE_IDLE : rst=1
    STATE_IDLE --> STATE_START : tx_start == 1
    STATE_START --> STATE_DATA : clk_count == CLKS_PER_BIT - 1
    STATE_DATA --> STATE_DATA : bit_index < 7
    STATE_DATA --> STATE_STOP : bit_index == 7 & bit period complete
    STATE_STOP --> STATE_IDLE : clk_count == CLKS_PER_BIT - 1 (tx_done=1)
```
- **STATE_IDLE (`2'b00`):** Drives `tx_serial = 1`, `tx_busy = 0`. Waits for `tx_start = 1`, latches `tx_data` into `data_buf`, sets `tx_busy = 1`.
- **STATE_START (`2'b01`):** Drives `tx_serial = 0` for `CLKS_PER_BIT` cycles.
- **STATE_DATA (`2'b10`):** Drives `data_buf[bit_index]` for `bit_index = 0..7` (LSB first), each held for `CLKS_PER_BIT` cycles.
- **STATE_STOP (`2'b11`):** Drives `tx_serial = 1` for `CLKS_PER_BIT` cycles, then pulses `tx_done = 1` for 1 clock cycle and returns to `STATE_IDLE`.

### Receiver FSM (`uart_rx`)
```mermaid
stateDiagram-v2
    [*] --> STATE_IDLE : rst=1
    STATE_IDLE --> STATE_START : start_falling_edge (1 -> 0)
    STATE_START --> STATE_DATA : midpoint sample == 0
    STATE_START --> STATE_IDLE : midpoint sample == 1 (glitch)
    STATE_DATA --> STATE_DATA : bit_index < 7
    STATE_DATA --> STATE_STOP : bit_index == 7 & bit sampled
    STATE_STOP --> STATE_IDLE : stop bit sampled (data_valid or framing_error)
```
- **2-FF Synchronizer:** `rx_serial -> rx_sync_1 -> rx_sync_2` prevents metastability from asynchronous inputs; `rx_prev` stores the previous `rx_sync_2` value to detect a `1 -> 0` falling edge.
- **STATE_START (`2'b01`):** Waits `HALF_BIT_CLKS` (`CLKS_PER_BIT / 2`) cycles to verify the start bit is still `0` at its midpoint. Rejects noise glitches back to `STATE_IDLE`.
- **STATE_DATA (`2'b10`):** Waits `CLKS_PER_BIT` cycles per bit so each sample occurs at the exact middle of `D0` through `D7`.
- **STATE_STOP (`2'b11`):** Samples the middle of the stop bit. If `1`, updates `rx_data` and pulses `data_valid = 1` for 1 cycle; if `0`, sets `framing_error = 1` without asserting `data_valid`.

---

## 11. Baud Rate Calculation

- **Hardware Default Parameters:** `CLK_FREQ = 100_000_000` Hz (100 MHz), `BAUD_RATE = 9600` bps
- **Integer Clock Divider:**
  $$\text{CLKS\_PER\_BIT} = \left\lfloor \frac{100{,}000{,}000}{9600} \right\rfloor = 10{,}416 \text{ clock cycles/bit}$$
- **Half-Bit Sample Point (RX):**
  $$\text{HALF\_BIT\_CLKS} = \frac{10{,}416}{2} = 5{,}208 \text{ clock cycles}$$
- **Actual Baud Rate:**
  $$\text{Actual Baud} = \frac{100{,}000{,}000}{10{,}416} \approx 9600.6144 \text{ bps}$$
- **Baud Rate Error:**
  $$\text{Error} = \frac{9600.6144 - 9600}{9600} \times 100\% \approx +0.0064\%$$
  *(Well within standard UART tolerance of $\pm 2\%$.)*

> **Simulation Speedup Note:** In `Testbench/uart_tb.v`, `BAUD_RATE` is overridden to `6_250_000` (`CLKS_PER_BIT = 16`) so each 10-bit frame completes in `1.6 us` instead of `1.04 ms`, while the RTL hardware defaults remain `100 MHz` and `9600 baud`.

---

## 12. Tools and Technologies
- **Hardware Description Language:** Verilog HDL (IEEE 1364-2001)
- **Target EDA Tool:** Xilinx Vivado (RTL Synthesis, Implementation, XSim)
- **Alternative Open-Source Simulation:** Icarus Verilog (`iverilog` / `vvp`) + GTKWave
- **Version Control:** Git & GitHub

---

## 13. Project Folder Structure

```text
UART-Transmitter-Receiver/
├── RTL/
│   ├── uart_tx.v
│   ├── uart_rx.v
│   └── uart_top.v
├── Testbench/
│   └── uart_tb.v
├── Constraints/
│   └── uart_top.xdc
├── Simulation/
│   └── README.md
├── Documentation/
│   ├── block_diagram.png
│   └── project_report.md
├── README.md
├── .gitignore
└── LICENSE
```

---

## 14. Simulation Procedure

### Option A: Xilinx Vivado Simulator (Command Line or GUI)
From inside `UART-Transmitter-Receiver/`:
```powershell
xvlog RTL/uart_tx.v RTL/uart_rx.v RTL/uart_top.v Testbench/uart_tb.v
xelab uart_tb -debug typical -s uart_sim
xsim uart_sim -runall
```
Or in **Vivado GUI**: Create RTL Project → Add `RTL/*.v`, `Testbench/uart_tb.v`, and `Constraints/uart_top.xdc` → Click **Run Simulation → Run Behavioral Simulation**.

### Option B: Icarus Verilog + GTKWave
```powershell
iverilog -g2001 -o Simulation/uart_sim.vvp RTL/uart_tx.v RTL/uart_rx.v RTL/uart_top.v Testbench/uart_tb.v
vvp Simulation/uart_sim.vvp
gtkwave uart_tb.vcd
```

---

## 15. Test Cases

| Test # | Test Case | Mode | Expected Behavior |
| :---: | :--- | :--- | :--- |
| 1 | Initial Reset State | Loopback | `uart_txd=1`, `tx_busy=0`, `tx_done=0`, `rx_data=8'h00`, `data_valid=0`, `framing_error=0` |
| 2 | Transmit & Receive `8'h55` (`0101_0101`) | Loopback | `rx_data == 8'h55`, 1-cycle `data_valid` & `tx_done`, `framing_error=0` |
| 3 | Transmit & Receive `8'hA3` (`1010_0011`) | Loopback | `rx_data == 8'hA3`, 1-cycle `data_valid` & `tx_done`, `framing_error=0` |
| 4 | Transmit & Receive `8'h00` (`0000_0000`) | Loopback | `rx_data == 8'h00`, 1-cycle `data_valid` & `tx_done`, `framing_error=0` |
| 5 | Transmit & Receive `8'hFF` (`1111_1111`) | Loopback | `rx_data == 8'hFF`, 1-cycle `data_valid` & `tx_done`, `framing_error=0` |
| 6 | Transmit & Receive `8'hA5` (`1010_0101`) | Loopback | `rx_data == 8'hA5`, 1-cycle `data_valid` & `tx_done`, `framing_error=0` |
| 7 | Transmit & Receive `8'h3C` (`0011_1100`) | Loopback | `rx_data == 8'h3C`, 1-cycle `data_valid` & `tx_done`, `framing_error=0` |
| 8 | Back-to-Back Frames (`8'h5A` → `8'hC3`) | Loopback | Both bytes received sequentially without idle gap |
| 9 | Mid-Frame Reset & Recovery (`8'hE7`) | Loopback | Reset aborts active frame cleanly; subsequent `8'hE7` passes |
| 10 | Invalid Stop Bit (`8'h69`, stop=`0`) | External RX | `framing_error=1`, `data_valid=0`, `rx_data` does not latch corrupt byte |
| 11 | Valid External RX Recovery (`8'h96`) | External RX | `framing_error` clears to `0`, `rx_data == 8'h96` |

---

## 16. Simulation Results
> **Execution Status:** Local simulation has **not yet been executed** on this workstation because neither Xilinx Vivado (`xvlog`/`xsim`) nor Icarus Verilog (`iverilog`/`vvp`) is currently installed in this environment. Follow [Section 14](#14-simulation-procedure) after opening the project in Vivado or installing Icarus Verilog to generate actual console output and `Simulation/waveform.png`.

---

## 17. Waveform Analysis
When inspecting `uart_tb.vcd` in GTKWave or Vivado XSim, verify the following signals:
1. **`tx_start` & `tx_busy`:** `tx_busy` rises immediately after `tx_start` and remains HIGH across Start (1 bit), Data (8 bits), and Stop (1 bit).
2. **`uart_txd` Bit Order:** For `8'hA3` (`1010_0011`), `uart_txd` outputs `0` (Start), then `1, 1, 0, 0, 0, 1, 0, 1` (LSB `D0` first to MSB `D7` last), then `1` (Stop).
3. **`rx_sync_1` / `rx_sync_2`:** Delayed by 2 system clock cycles relative to `uart_txd` / `uart_rxd`.
4. **`data_valid` vs `tx_done`:** Because `uart_rx` samples the stop bit at its midpoint (`9.5` bit periods) while `uart_tx` finishes driving the stop bit at `10.0` bit periods, `data_valid` pulses 1 clock cycle slightly before `tx_done`.
5. **`framing_error`:** Asserts HIGH during Test 10 when the stop bit is driven LOW (`0`), and clears automatically when the next valid frame begins in Test 11.

---

## 18. Applications
- FPGA-to-PC serial debugging and telemetry over USB-UART bridges
- Interfacing FPGAs with GPS modules, Bluetooth (HC-05), GSM modems, and microcontrollers
- Low-speed industrial sensor and console interfaces

---

## 19. Advantages
- Minimal pin count (only 2 data wires: `TX` and `RX`)
- Simple, deterministic FSM design with low FPGA LUT/FF resource usage
- Single-clock synchronous RTL avoids multi-clock domain crossing hazards
- Parameterized `CLK_FREQ` and `BAUD_RATE` for easy reuse across FPGA boards

---

## 20. Limitations
- Fixed `8N1` frame format (no runtime-configurable parity or 2 stop bits)
- Point-to-point protocol only (does not support multi-master addressing like I2C or SPI chip-selects)
- No internal FIFO buffer (`tx_data` / `rx_data` hold 1 byte at a time)

---

## 21. Conclusion
This project delivers a complete, synthesizable **Verilog-2001** UART Transmitter and Receiver system tailored for Xilinx Vivado and FPGA implementation. It demonstrates fundamental VLSI RTL concepts including Finite State Machines (FSMs), clock-enable baud timing, 2-flip-flop metastability synchronization, center-bit sampling, framing-error detection, and self-checking testbench design.
