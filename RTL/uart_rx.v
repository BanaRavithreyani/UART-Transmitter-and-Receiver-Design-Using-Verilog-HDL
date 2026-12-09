// =============================================================================
// Module Name : uart_rx
// Description : Parameterized UART Receiver (8N1 format: 1 Start, 8 Data,
//               No Parity, 1 Stop bit). Uses a 2-flip-flop synchronizer for
//               asynchronous serial input, falling-edge start-bit detection,
//               center-bit sampling, stop-bit verification, and framing-error
//               reporting.
// Standard    : Verilog-2001 (Synthesizable, Xilinx Vivado compatible)
// =============================================================================

`timescale 1ns / 1ps

module uart_rx #(
    parameter CLK_FREQ  = 100_000_000, // System clock frequency in Hz (100 MHz)
    parameter BAUD_RATE = 9600         // Target UART baud rate in bps
)(
    input  wire       clk,             // System clock
    input  wire       rst,             // Active-high synchronous reset
    input  wire       rx_serial,       // Asynchronous serial UART input
    output reg  [7:0] rx_data,         // 8-bit received parallel data
    output reg        data_valid,      // One-clock-cycle pulse on valid byte
    output reg        framing_error    // High if stop bit is invalid (0)
);

    // -------------------------------------------------------------------------
    // Baud Rate Timing Calculation
    // CLKS_PER_BIT  = 100,000,000 / 9600 = 10416 clock cycles per bit
    // HALF_BIT_CLKS = 10416 / 2 = 5208 clock cycles (center of bit)
    // -------------------------------------------------------------------------
    localparam integer CLKS_PER_BIT  = CLK_FREQ / BAUD_RATE;
    localparam integer HALF_BIT_CLKS = CLKS_PER_BIT / 2;

    // -------------------------------------------------------------------------
    // FSM State Encoding
    // -------------------------------------------------------------------------
    localparam [1:0] STATE_IDLE  = 2'b00;
    localparam [1:0] STATE_START = 2'b01;
    localparam [1:0] STATE_DATA  = 2'b10;
    localparam [1:0] STATE_STOP  = 2'b11;

    // -------------------------------------------------------------------------
    // Two-Flip-Flop Synchronizer & Edge Detection Registers
    // -------------------------------------------------------------------------
    reg rx_sync_1;                     // First synchronizer flip-flop
    reg rx_sync_2;                     // Second synchronizer flip-flop (safe)
    reg rx_prev;                       // Delayed sample for falling-edge detect

    wire start_falling_edge;
    assign start_falling_edge = (rx_prev == 1'b1) && (rx_sync_2 == 1'b0);

    // -------------------------------------------------------------------------
    // Receiver FSM & Data Registers
    // -------------------------------------------------------------------------
    reg [1:0]  state;                  // Current FSM state
    reg [15:0] clk_count;              // Baud timing counter
    reg [2:0]  bit_index;              // Tracks received data bit (0 to 7)
    reg [7:0]  rx_shift;               // Temporary shift/assembly register

    // -------------------------------------------------------------------------
    // Two-Flip-Flop Synchronizer to Prevent Metastability
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            rx_sync_1 <= 1'b1;
            rx_sync_2 <= 1'b1;
            rx_prev   <= 1'b1;
        end else begin
            rx_sync_1 <= rx_serial;
            rx_sync_2 <= rx_sync_1;
            rx_prev   <= rx_sync_2;
        end
    end

    // -------------------------------------------------------------------------
    // Receiver FSM with Center-Bit Sampling
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state         <= STATE_IDLE;
            clk_count     <= 16'd0;
            bit_index     <= 3'd0;
            rx_shift      <= 8'd0;
            rx_data       <= 8'd0;
            data_valid    <= 1'b0;
            framing_error <= 1'b0;
        end else begin
            // Default: data_valid is a single-clock-cycle pulse
            data_valid <= 1'b0;

            case (state)
                // -------------------------------------------------------------
                // IDLE: Wait for falling edge (1 -> 0) of the start bit
                // -------------------------------------------------------------
                STATE_IDLE: begin
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;

                    if (start_falling_edge) begin
                        framing_error <= 1'b0; // Clear previous error on new frame
                        state         <= STATE_START;
                    end
                end

                // -------------------------------------------------------------
                // START: Wait half a bit period and verify start bit is still 0
                // -------------------------------------------------------------
                STATE_START: begin
                    if (clk_count < HALF_BIT_CLKS - 1) begin
                        clk_count <= clk_count + 16'd1;
                    end else begin
                        clk_count <= 16'd0;
                        if (rx_sync_2 == 1'b0) begin
                            // Valid start bit confirmed at bit center
                            state <= STATE_DATA;
                        end else begin
                            // Glitch detected; return to IDLE
                            state <= STATE_IDLE;
                        end
                    end
                end

                // -------------------------------------------------------------
                // DATA: Wait 1 full bit period to sample center of each data bit
                //       LSB (bit 0) is received first through MSB (bit 7)
                // -------------------------------------------------------------
                STATE_DATA: begin
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 16'd1;
                    end else begin
                        clk_count           <= 16'd0;
                        rx_shift[bit_index] <= rx_sync_2;

                        if (bit_index < 3'd7) begin
                            bit_index <= bit_index + 3'd1;
                        end else begin
                            bit_index <= 3'd0;
                            state     <= STATE_STOP;
                        end
                    end
                end

                // -------------------------------------------------------------
                // STOP: Sample center of stop bit and verify it is logic HIGH
                // -------------------------------------------------------------
                STATE_STOP: begin
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 16'd1;
                    end else begin
                        clk_count <= 16'd0;
                        if (rx_sync_2 == 1'b1) begin
                            rx_data       <= rx_shift;
                            data_valid    <= 1'b1;
                            framing_error <= 1'b0;
                        end else begin
                            // Invalid stop bit (0 instead of 1)
                            data_valid    <= 1'b0;
                            framing_error <= 1'b1;
                        end
                        state <= STATE_IDLE;
                    end
                end

                // -------------------------------------------------------------
                // Safe recovery for any undefined state
                // -------------------------------------------------------------
                default: begin
                    state     <= STATE_IDLE;
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;
                end
            endcase
        end
    end

endmodule
