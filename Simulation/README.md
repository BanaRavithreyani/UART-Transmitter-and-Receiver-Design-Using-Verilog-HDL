# Simulation & Waveform Capture Instructions

This directory is reserved for actual simulation artifacts (`.vvp`, `.vcd`, and captured `waveform.png` screenshots).  
No fabricated waveform images are included.

## Steps to Generate Actual Waveform Evidence

### Using Icarus Verilog + GTKWave
```powershell
cd UART-Transmitter-Receiver
iverilog -g2001 -o Simulation/uart_sim.vvp RTL/uart_tx.v RTL/uart_rx.v RTL/uart_top.v Testbench/uart_tb.v
vvp Simulation/uart_sim.vvp
gtkwave uart_tb.vcd
```
Capture a screenshot of the GTKWave window showing `clk`, `rst`, `tx_start`, `tx_data`, `uart_txd`, `tx_busy`, `tx_done`, `rx_data`, `data_valid`, and `framing_error`, and save it here as `Simulation/waveform.png`.

### Using Xilinx Vivado XSim
```powershell
cd UART-Transmitter-Receiver
xvlog RTL/uart_tx.v RTL/uart_rx.v RTL/uart_top.v Testbench/uart_tb.v
xelab uart_tb -debug typical -s uart_sim
xsim uart_sim -gui
```
Run the simulation (`run all`), inspect the behavioral waveform window, and export the waveform screenshot as `Simulation/waveform.png`.
