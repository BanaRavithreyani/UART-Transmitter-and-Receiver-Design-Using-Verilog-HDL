## =============================================================================
## Constraints File : uart_top.xdc
## Target Clock     : 100 MHz (10.000 ns period)
## Note             : Board-specific PACKAGE_PIN and IOSTANDARD constraints
##                    below are documented placeholders. Uncomment and update
##                    the pin numbers to match your target Xilinx FPGA board
##                    (e.g., Basys-3, Nexys-A7, Arty-A7) before implementation.
## =============================================================================

## -----------------------------------------------------------------------------
## 1. Primary System Clock Constraint (100 MHz)
## -----------------------------------------------------------------------------
create_clock -period 10.000 -name sys_clk -waveform {0.000 5.000} [get_ports clk]

## -----------------------------------------------------------------------------
## 2. Asynchronous Input Delay / False Path for External UART RX & Control Pins
## -----------------------------------------------------------------------------
## uart_rxd is synchronized internally via a 2-flip-flop synchronizer in uart_rx.
set_false_path -from [get_ports uart_rxd]

## -----------------------------------------------------------------------------
## 3. Board-Specific Pin Assignments (Placeholders - Update for Your FPGA Board)
##    Example reference shown for Digilent Basys-3 (Artix-7 XC7A35T)
## -----------------------------------------------------------------------------
# set_property -dict { PACKAGE_PIN W5   IOSTANDARD LVCMOS33 } [get_ports clk]
# set_property -dict { PACKAGE_PIN U18  IOSTANDARD LVCMOS33 } [get_ports rst]
# set_property -dict { PACKAGE_PIN V17  IOSTANDARD LVCMOS33 } [get_ports loopback_en]
# set_property -dict { PACKAGE_PIN T18  IOSTANDARD LVCMOS33 } [get_ports tx_start]

## Parallel TX Data Switches (tx_data[7:0])
# set_property -dict { PACKAGE_PIN V16  IOSTANDARD LVCMOS33 } [get_ports {tx_data[0]}]
# set_property -dict { PACKAGE_PIN W16  IOSTANDARD LVCMOS33 } [get_ports {tx_data[1]}]
# set_property -dict { PACKAGE_PIN W17  IOSTANDARD LVCMOS33 } [get_ports {tx_data[2]}]
# set_property -dict { PACKAGE_PIN W15  IOSTANDARD LVCMOS33 } [get_ports {tx_data[3]}]
# set_property -dict { PACKAGE_PIN V15  IOSTANDARD LVCMOS33 } [get_ports {tx_data[4]}]
# set_property -dict { PACKAGE_PIN W14  IOSTANDARD LVCMOS33 } [get_ports {tx_data[5]}]
# set_property -dict { PACKAGE_PIN W13  IOSTANDARD LVCMOS33 } [get_ports {tx_data[6]}]
# set_property -dict { PACKAGE_PIN V2   IOSTANDARD LVCMOS33 } [get_ports {tx_data[7]}]

## External UART Serial Pins
# set_property -dict { PACKAGE_PIN B18  IOSTANDARD LVCMOS33 } [get_ports uart_rxd]
# set_property -dict { PACKAGE_PIN A18  IOSTANDARD LVCMOS33 } [get_ports uart_txd]

## Status & Received Data LEDs
# set_property -dict { PACKAGE_PIN U16  IOSTANDARD LVCMOS33 } [get_ports {rx_data[0]}]
# set_property -dict { PACKAGE_PIN E19  IOSTANDARD LVCMOS33 } [get_ports {rx_data[1]}]
# set_property -dict { PACKAGE_PIN U19  IOSTANDARD LVCMOS33 } [get_ports {rx_data[2]}]
# set_property -dict { PACKAGE_PIN V19  IOSTANDARD LVCMOS33 } [get_ports {rx_data[3]}]
# set_property -dict { PACKAGE_PIN W18  IOSTANDARD LVCMOS33 } [get_ports {rx_data[4]}]
# set_property -dict { PACKAGE_PIN U15  IOSTANDARD LVCMOS33 } [get_ports {rx_data[5]}]
# set_property -dict { PACKAGE_PIN U14  IOSTANDARD LVCMOS33 } [get_ports {rx_data[6]}]
# set_property -dict { PACKAGE_PIN V14  IOSTANDARD LVCMOS33 } [get_ports {rx_data[7]}]
# set_property -dict { PACKAGE_PIN V13  IOSTANDARD LVCMOS33 } [get_ports tx_busy]
# set_property -dict { PACKAGE_PIN V3   IOSTANDARD LVCMOS33 } [get_ports tx_done]
# set_property -dict { PACKAGE_PIN W3   IOSTANDARD LVCMOS33 } [get_ports data_valid]
# set_property -dict { PACKAGE_PIN U3   IOSTANDARD LVCMOS33 } [get_ports framing_error]
