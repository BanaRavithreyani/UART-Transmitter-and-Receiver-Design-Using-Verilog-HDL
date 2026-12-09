# Project Report: UART Transmitter and Receiver Design Using Verilog HDL

**Domain:** VLSI Design / RTL Design / FPGA Prototyping  
**Language:** Verilog HDL (IEEE 1364-2001)  
**Target Tool:** Xilinx Vivado  
**Default Configuration:** 100 MHz System Clock | 9600 Baud | 8N1 Format  

---

## 1. Abstract
This report documents the RTL architecture, finite state machine (FSM) design, timing calculations, FPGA constraint strategy, and verification testbench for an asynchronous **UART (Universal Asynchronous Receiver/Transmitter)** implemented in synthesizable **Verilog-2001**. The design separates transmission (`uart_tx`) and reception (`uart_rx`) under a parameterized top-level wrapper (`uart_top`) featuring an internal loopback path for functional verification.

---

## 2. Protocol & Timing Analysis

### 2.1 Asynchronous 8N1 Frame
Each transmitted byte is encapsulated in a 10-bit serial frame:
- **1 Start Bit:** Logic `0` (alerts the receiver via a `1 -> 0` falling edge)
- **8 Data Bits:** Transmitted **LSB first** (`bit 0` to `bit 7`)
- **0 Parity Bits:** None (`N`)
- **1 Stop Bit:** Logic `1` (restores idle state and validates frame alignment)

### 2.2 Integer Clock Divider & Error Analysis
Instead of generating a separate divided clock signal (which introduces clock skew and timing-closure issues on FPGAs), both modules operate strictly on `posedge clk` (`100 MHz`, $T_{\text{clk}} = 10\text{ ns}$) and use integer clock counters as bit-period enables:

- $\text{CLKS\_PER\_BIT} = \lfloor 100{,}000{,}000 / 9600 \rfloor = 10{,}416$ cycles
- $\text{Actual Bit Period} = 10{,}416 \times 10\text{ ns} = 104.16\ \mu\text{s}$
- $\text{Actual Baud Rate} = 1 / 104.16\ \mu\text{s} \approx 9600.6144\text{ bps}$
- $\text{Baud Error} = +0.0064\%$ (negligible compared to the standard $\pm 2\%$ UART sampling margin)

For center-bit sampling in `uart_rx`:
- $\text{HALF\_BIT\_CLKS} = \text{CLKS\_PER\_BIT} / 2 = 5{,}208$ cycles

---

## 3. Detailed Module Walkthrough (Interview Reference)

### 3.1 UART Transmitter ([uart_tx.v](../RTL/uart_tx.v))

#### Purpose
Converts an 8-bit parallel byte (`tx_data`) into an asynchronous serial bitstream (`tx_serial`) when `tx_start` is asserted.

#### Ports
| Signal | Direction | Width | Description |
| :--- | :---: | :---: | :--- |
| `clk` | Input | 1 | 100 MHz system clock |
| `rst` | Input | 1 | Active-high synchronous reset |
| `tx_start` | Input | 1 | Triggers transmission when FSM is in `STATE_IDLE` |
| `tx_data` | Input | 8 | Parallel input byte |
| `tx_serial` | Output | 1 | Registered serial output (idles at `1'b1`) |
| `tx_busy` | Output | 1 | High throughout Start, Data, and Stop states |
| `tx_done` | Output | 1 | Single-clock-cycle pulse upon completing Stop bit |

#### Internal Registers
- `state[1:0]`: Holds current FSM state (`STATE_IDLE`, `STATE_START`, `STATE_DATA`, `STATE_STOP`).
- `clk_count[15:0]`: Counts `0` to `CLKS_PER_BIT - 1` for each bit duration.
- `bit_index[2:0]`: Indexes `0` to `7` so `data_buf[bit_index]` sends LSB first.
- `data_buf[7:0]`: Latches `tx_data` when `tx_start` is sampled, protecting the frame if external inputs change mid-transfer.

#### Working Procedure
1. On `rst = 1`, `tx_serial` resets to `1'b1` (UART idle state), `tx_busy` and `tx_done` clear to `0`, and `state` enters `STATE_IDLE`.
2. When `tx_start == 1` in `STATE_IDLE`, `tx_data` is latched into `data_buf`, `tx_busy` goes high, and FSM moves to `STATE_START`.
3. `STATE_START` holds `tx_serial = 0` for `CLKS_PER_BIT` cycles, then transitions to `STATE_DATA`.
4. `STATE_DATA` outputs `data_buf[0]` through `data_buf[7]` sequentially, holding each bit for `CLKS_PER_BIT` cycles.
5. `STATE_STOP` holds `tx_serial = 1` for `CLKS_PER_BIT` cycles, pulses `tx_done = 1` for 1 clock cycle, clears `tx_busy = 0`, and returns to `STATE_IDLE`.

---

### 3.2 UART Receiver ([uart_rx.v](../RTL/uart_rx.v))

#### Purpose
Synchronizes an asynchronous serial input (`rx_serial`), detects the start bit, samples all 8 data bits at their midpoints, validates the stop bit, and outputs the reconstructed byte (`rx_data`).

#### Ports
| Signal | Direction | Width | Description |
| :--- | :---: | :---: | :--- |
| `clk` | Input | 1 | 100 MHz system clock |
| `rst` | Input | 1 | Active-high synchronous reset |
| `rx_serial` | Input | 1 | Asynchronous serial input line |
| `rx_data` | Output | 8 | Validated 8-bit received parallel byte |
| `data_valid` | Output | 1 | Single-clock-cycle pulse when a valid byte is ready |
| `framing_error` | Output | 1 | Asserted if sampled stop bit is `0` instead of `1` |

#### Key Design Elements
1. **Two-Flip-Flop Synchronizer (`rx_sync_1`, `rx_sync_2`):** Prevents metastability when an external asynchronous signal transitions near `posedge clk`.
2. **Falling-Edge Detector (`rx_prev`):** Computes `start_falling_edge = (rx_prev == 1'b1) && (rx_sync_2 == 1'b0)` to trigger start-bit reception cleanly on a `1 -> 0` transition.
3. **Center-Bit Sampling:** Waiting `HALF_BIT_CLKS` in `STATE_START` places the sampling instant at the midpoint of the start bit; subsequent `CLKS_PER_BIT` waits in `STATE_DATA` and `STATE_STOP` keep every sample centered away from bit edges.
4. **Stop-Bit Validation:** If `rx_sync_2 == 1'b1` at the stop-bit midpoint, `rx_shift` transfers to `rx_data` and `data_valid` pulses for 1 clock cycle. Otherwise, `framing_error` asserts HIGH and `rx_data` is preserved untouched.

---

### 3.3 UART Top Module ([uart_top.v](../RTL/uart_top.v))
Instantiates `uart_tx` and `uart_rx` sharing `CLK_FREQ` and `BAUD_RATE` parameters, and implements a 2:1 loopback multiplexer controlled by `loopback_en`:
- `loopback_en = 1`: `rx_serial_mux` receives `tx_serial_internal` (internal self-test).
- `loopback_en = 0`: `rx_serial_mux` receives external `uart_rxd`.

---

## 4. Constraints Strategy ([uart_top.xdc](../Constraints/uart_top.xdc))
- Defines a 100 MHz primary clock (`create_clock -period 10.000 [get_ports clk]`).
- Applies `set_false_path -from [get_ports uart_rxd]` because `uart_rxd` is asynchronous and passes through a dedicated 2-FF synchronizer inside `uart_rx`.
- Includes commented Digilent Basys-3 pin assignment templates ready to customize for any Xilinx Artix-7/Zynq board.

---

## 5. Verification Strategy ([uart_tb.v](../Testbench/uart_tb.v))
The self-checking testbench overrides `BAUD_RATE` to `6_250_000` (`CLKS_PER_BIT = 16`) so 11 comprehensive tests run quickly while exercising the exact same RTL state machines:
1. Initial reset check
2. Loopback tests for `8'h55`, `8'hA3`, `8'h00`, `8'hFF`, `8'hA5`, `8'h3C` (verifying `tx_busy`, 1-cycle `data_valid`, 1-cycle `tx_done`, `framing_error == 0`, and byte equality)
3. Back-to-back transmission (`8'h5A` immediately followed by `8'hC3`)
4. Mid-frame synchronous reset assertion and post-reset recovery (`8'hE7`)
5. External invalid stop-bit injection (`8'h69` with stop bit `0`) confirming `framing_error == 1` and `data_valid == 0`
6. Recovery with a valid external frame (`8'h96`) clearing `framing_error`

> **Execution Note:** Simulation has not yet been executed locally because Xilinx Vivado / Icarus Verilog is not installed on this workstation. Run the simulation commands listed in [README.md](../README.md) to verify execution and generate `uart_tb.vcd` / `Simulation/waveform.png`.

---

## 6. Common Interview Questions Covered by This Design
1. **Why use a 2-FF synchronizer on `rx_serial`?** To reduce the probability of metastability propagating into the receiver FSM when `rx_serial` changes near the FPGA clock edge.
2. **Why sample at the middle of each bit?** Bit edges experience rise/fall times and jitter; sampling at 50% of the bit period maximizes noise immunity and clock-drift tolerance.
3. **Why use clock-enable counters instead of generating a divided 9600 Hz clock?** Generated clocks in FPGA logic create separate clock domains, routing skew, and hold-time violations; a single 100 MHz clock with enable counters keeps the design fully synchronous.
4. **Why register `tx_serial` in `uart_tx`?** Registering the output eliminates combinational glitches on the external TX pin.
