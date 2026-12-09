// =============================================================================
// Module Name : uart_top
// Description : Top-level UART Transceiver integrating uart_tx and uart_rx
//               with parameterized clock frequency and baud rate, external
//               serial TX/RX pins, and an internal loopback multiplexer for
//               self-test and functional verification.
// Standard    : Verilog-2001 (Synthesizable, Xilinx Vivado compatible)
// =============================================================================

`timescale 1ns / 1ps

module uart_top #(
    parameter CLK_FREQ  = 100_000_000, // System clock frequency in Hz (100 MHz)
    parameter BAUD_RATE = 9600         // UART baud rate in bps (9600 default)
)(
    input  wire       clk,             // System clock
    input  wire       rst,             // Active-high synchronous reset
    input  wire       loopback_en,     // 1 = internal TX->RX loopback, 0 = external RX
    input  wire       tx_start,        // Start transmit strobe
    input  wire [7:0] tx_data,         // Parallel byte to transmit
    input  wire       uart_rxd,        // External UART serial receive pin
    output wire       uart_txd,        // External UART serial transmit pin
    output wire       tx_busy,         // Transmitter busy status
    output wire       tx_done,         // Transmitter 1-cycle done pulse
    output wire [7:0] rx_data,         // Parallel received byte
    output wire       data_valid,      // Receiver 1-cycle valid data pulse
    output wire       framing_error    // Receiver framing error flag
);

    // -------------------------------------------------------------------------
    // Internal Serial Signals
    // -------------------------------------------------------------------------
    wire tx_serial_internal;
    wire rx_serial_mux;

    // External TX pin always reflects the transmitter output
    assign uart_txd = tx_serial_internal;

    // Loopback mux: selects internal TX output or external RX pin
    assign rx_serial_mux = (loopback_en == 1'b1) ? tx_serial_internal : uart_rxd;

    // -------------------------------------------------------------------------
    // UART Transmitter Instance
    // -------------------------------------------------------------------------
    uart_tx #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) u_uart_tx (
        .clk       (clk),
        .rst       (rst),
        .tx_start  (tx_start),
        .tx_data   (tx_data),
        .tx_serial (tx_serial_internal),
        .tx_busy   (tx_busy),
        .tx_done   (tx_done)
    );

    // -------------------------------------------------------------------------
    // UART Receiver Instance
    // -------------------------------------------------------------------------
    uart_rx #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) u_uart_rx (
        .clk           (clk),
        .rst           (rst),
        .rx_serial     (rx_serial_mux),
        .rx_data       (rx_data),
        .data_valid    (data_valid),
        .framing_error (framing_error)
    );

endmodule
