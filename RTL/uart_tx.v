// =============================================================================
// Module Name : uart_tx
// Description : Parameterized UART Transmitter (8N1 format: 1 Start, 8 Data,
//               No Parity, 1 Stop bit). Transmits 8-bit parallel data serially
//               starting with LSB first using a 4-state Moore/Mealy FSM and
//               an internal clock-enable baud counter.
// Standard    : Verilog-2001 (Synthesizable, Xilinx Vivado compatible)
// =============================================================================

`timescale 1ns / 1ps

module uart_tx #(
    parameter CLK_FREQ  = 100_000_000, // System clock frequency in Hz (100 MHz)
    parameter BAUD_RATE = 9600         // Target UART baud rate in bps
)(
    input  wire       clk,             // System clock
    input  wire       rst,             // Active-high synchronous reset
    input  wire       tx_start,        // Pulse/signal to start transmission
    input  wire [7:0] tx_data,         // 8-bit parallel input data
    output reg        tx_serial,       // Serial UART output (idle high)
    output reg        tx_busy,         // High while transmission is active
    output reg        tx_done          // One-clock-cycle pulse when frame completes
);

    // -------------------------------------------------------------------------
    // Baud Rate Timing Calculation
    // CLKS_PER_BIT = 100,000,000 / 9600 = 10416 clock cycles per bit
    // Actual baud  = 100,000,000 / 10416 = 9600.61 bps (+0.0064% error)
    // -------------------------------------------------------------------------
    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    // -------------------------------------------------------------------------
    // FSM State Encoding
    // -------------------------------------------------------------------------
    localparam [1:0] STATE_IDLE  = 2'b00;
    localparam [1:0] STATE_START = 2'b01;
    localparam [1:0] STATE_DATA  = 2'b10;
    localparam [1:0] STATE_STOP  = 2'b11;

    // -------------------------------------------------------------------------
    // Internal Registers
    // -------------------------------------------------------------------------
    reg [1:0]  state;                  // Current FSM state
    reg [15:0] clk_count;              // Clock cycle counter for 1 bit period
    reg [2:0]  bit_index;              // Tracks current data bit (0 to 7)
    reg [7:0]  data_buf;               // Latched copy of tx_data during frame

    // -------------------------------------------------------------------------
    // Sequential FSM and Registered Outputs (glitch-free external TX output)
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state     <= STATE_IDLE;
            tx_serial <= 1'b1;         // UART line idles at logic HIGH
            tx_busy   <= 1'b0;
            tx_done   <= 1'b0;
            clk_count <= 16'd0;
            bit_index <= 3'd0;
            data_buf  <= 8'd0;
        end else begin
            // Default: tx_done stays low unless asserted for 1 cycle at STOP end
            tx_done <= 1'b0;

            case (state)
                // -------------------------------------------------------------
                // IDLE: Wait for tx_start while keeping serial line HIGH
                // -------------------------------------------------------------
                STATE_IDLE: begin
                    tx_serial <= 1'b1;
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;

                    if (tx_start == 1'b1) begin
                        tx_busy  <= 1'b1;
                        data_buf <= tx_data; // Latch input byte safely
                        state    <= STATE_START;
                    end else begin
                        tx_busy  <= 1'b0;
                    end
                end

                // -------------------------------------------------------------
                // START: Drive serial line LOW (0) for 1 full bit period
                // -------------------------------------------------------------
                STATE_START: begin
                    tx_serial <= 1'b0;
                    tx_busy   <= 1'b1;

                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 16'd1;
                    end else begin
                        clk_count <= 16'd0;
                        state     <= STATE_DATA;
                    end
                end

                // -------------------------------------------------------------
                // DATA: Transmit 8 data bits serially, LSB first (bit 0 -> 7)
                // -------------------------------------------------------------
                STATE_DATA: begin
                    tx_serial <= data_buf[bit_index];
                    tx_busy   <= 1'b1;

                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 16'd1;
                    end else begin
                        clk_count <= 16'd0;
                        if (bit_index < 3'd7) begin
                            bit_index <= bit_index + 3'd1;
                        end else begin
                            bit_index <= 3'd0;
                            state     <= STATE_STOP;
                        end
                    end
                end

                // -------------------------------------------------------------
                // STOP: Drive serial line HIGH (1) for 1 full bit period
                // -------------------------------------------------------------
                STATE_STOP: begin
                    tx_serial <= 1'b1;
                    tx_busy   <= 1'b1;

                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 16'd1;
                    end else begin
                        clk_count <= 16'd0;
                        tx_done   <= 1'b1; // 1-cycle completion pulse
                        tx_busy   <= 1'b0;
                        state     <= STATE_IDLE;
                    end
                end

                // -------------------------------------------------------------
                // Safe recovery for any undefined state
                // -------------------------------------------------------------
                default: begin
                    state     <= STATE_IDLE;
                    tx_serial <= 1'b1;
                    tx_busy   <= 1'b0;
                    tx_done   <= 1'b0;
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;
                end
            endcase
        end
    end

endmodule
