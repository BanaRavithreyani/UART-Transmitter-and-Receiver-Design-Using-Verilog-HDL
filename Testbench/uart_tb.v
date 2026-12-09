// =============================================================================
// Testbench   : uart_tb
// Description : Self-checking Verilog-2001 testbench for uart_top.
//               Uses a reduced baud divider (CLKS_PER_BIT = 16) for fast
//               simulation while hardware default parameters remain 100 MHz
//               and 9600 baud.
//               Verifies:
//                 1. Reset behavior (initial reset & mid-frame reset recovery)
//                 2. Loopback transmission & reception of required test bytes:
//                    8'h55, 8'hA3, 8'h00, 8'hFF, 8'hA5, 8'h3C
//                 3. Back-to-back transmissions without idle gaps
//                 4. Invalid stop-bit injection & framing_error detection
//                 5. Recovery to normal reception after framing error
// Standard    : Verilog-2001
// =============================================================================

`timescale 1ns / 1ps

module uart_tb;

    // -------------------------------------------------------------------------
    // Simulation Parameters (100 MHz clock, CLKS_PER_BIT = 16 for fast sim)
    // -------------------------------------------------------------------------
    localparam integer TB_CLK_FREQ  = 100_000_000;
    localparam integer TB_BAUD_RATE = 6_250_000; // 100M / 6.25M = 16 clks/bit
    localparam integer CLKS_PER_BIT = TB_CLK_FREQ / TB_BAUD_RATE;
    localparam integer CLK_PERIOD   = 10;        // 10 ns = 100 MHz

    // -------------------------------------------------------------------------
    // Testbench Signals
    // -------------------------------------------------------------------------
    reg        clk;
    reg        rst;
    reg        loopback_en;
    reg        tx_start;
    reg  [7:0] tx_data;
    reg        uart_rxd;

    wire       uart_txd;
    wire       tx_busy;
    wire       tx_done;
    wire [7:0] rx_data;
    wire       data_valid;
    wire       framing_error;

    integer    total_tests;
    integer    passed_tests;
    integer    failed_tests;

    // -------------------------------------------------------------------------
    // Device Under Test (DUT) Instantiation
    // -------------------------------------------------------------------------
    uart_top #(
        .CLK_FREQ  (TB_CLK_FREQ),
        .BAUD_RATE (TB_BAUD_RATE)
    ) uut (
        .clk           (clk),
        .rst           (rst),
        .loopback_en   (loopback_en),
        .tx_start      (tx_start),
        .tx_data       (tx_data),
        .uart_rxd      (uart_rxd),
        .uart_txd      (uart_txd),
        .tx_busy       (tx_busy),
        .tx_done       (tx_done),
        .rx_data       (rx_data),
        .data_valid    (data_valid),
        .framing_error (framing_error)
    );

    // -------------------------------------------------------------------------
    // 100 MHz Clock Generation (10 ns period)
    // -------------------------------------------------------------------------
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end

    // -------------------------------------------------------------------------
    // Helper Task: Report Test Result
    // -------------------------------------------------------------------------
    task report_result;
        input         cond;
        input [8*64-1:0] test_name;
        begin
            total_tests = total_tests + 1;
            if (cond) begin
                passed_tests = passed_tests + 1;
                $display("[PASS] %0s (time = %0t ns)", test_name, $time);
            end else begin
                failed_tests = failed_tests + 1;
                $display("[FAIL] %0s (time = %0t ns)", test_name, $time);
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Helper Task: Send 1 Byte via Loopback and Verify TX & RX Handshake
    // -------------------------------------------------------------------------
    task test_loopback_byte;
        input [7:0] byte_to_send;
        reg   [7:0] captured_rx;
        reg         seen_busy;
        integer     valid_count;
        integer     done_count;
        integer     timeout;
        reg         pass_flag;
        begin
            captured_rx = 8'h00;
            seen_busy   = 1'b0;
            valid_count = 0;
            done_count  = 0;
            timeout     = 0;

            @(negedge clk);
            tx_data  = byte_to_send;
            tx_start = 1'b1;

            @(negedge clk);
            tx_start = 1'b0;

            // Monitor full 10-bit UART frame + margin
            while ((done_count == 0 || timeout < (CLKS_PER_BIT * 11)) && (timeout < 400)) begin
                @(posedge clk);
                if (tx_busy) begin
                    seen_busy = 1'b1;
                end
                if (data_valid) begin
                    valid_count = valid_count + 1;
                    captured_rx = rx_data;
                end
                if (tx_done) begin
                    done_count = done_count + 1;
                end
                timeout = timeout + 1;
                if (done_count > 0 && valid_count > 0 && timeout >= (CLKS_PER_BIT * 10 + 4)) begin
                    timeout = 400; // Exit cleanly after checking 1-cycle pulse width
                end
            end

            pass_flag = (seen_busy == 1'b1) &&
                        (valid_count == 1) &&
                        (done_count == 1) &&
                        (captured_rx === byte_to_send) &&
                        (framing_error == 1'b0) &&
                        (tx_busy == 1'b0);

            total_tests = total_tests + 1;
            if (pass_flag) begin
                passed_tests = passed_tests + 1;
                $display("[PASS] Loopback TX=0x%02H -> RX=0x%02H | valid_pulses=%0d done_pulses=%0d framing_err=%b (time=%0t ns)",
                         byte_to_send, captured_rx, valid_count, done_count, framing_error, $time);
            end else begin
                failed_tests = failed_tests + 1;
                $display("[FAIL] Loopback TX=0x%02H -> RX=0x%02H | busy=%b valid_pulses=%0d done_pulses=%0d framing_err=%b (time=%0t ns)",
                         byte_to_send, captured_rx, seen_busy, valid_count, done_count, framing_error, $time);
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Helper Task: Drive External Serial Frame on uart_rxd (for Stop-Bit Test)
    // -------------------------------------------------------------------------
    task send_external_uart_frame;
        input [7:0] data_byte;
        input       stop_bit_val;
        integer     i;
        begin
            // Start bit (0)
            uart_rxd = 1'b0;
            repeat (CLKS_PER_BIT) @(posedge clk);

            // 8 Data bits (LSB first)
            for (i = 0; i < 8; i = i + 1) begin
                uart_rxd = data_byte[i];
                repeat (CLKS_PER_BIT) @(posedge clk);
            end

            // Stop bit (1 for valid, 0 for framing error injection)
            uart_rxd = stop_bit_val;
            repeat (CLKS_PER_BIT) @(posedge clk);

            // Return line to IDLE (1)
            uart_rxd = 1'b1;
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    // -------------------------------------------------------------------------
    // Main Verification Sequence
    // -------------------------------------------------------------------------
    integer b2b_valid_count;
    reg [7:0] b2b_rx1;
    reg [7:0] b2b_rx2;

    initial begin
        // Enable VCD waveform dump for GTKWave / simulation evidence
        $dumpfile("uart_tb.vcd");
        $dumpvars(0, uart_tb);

        total_tests  = 0;
        passed_tests = 0;
        failed_tests = 0;

        // Initialize inputs
        rst         = 1'b1;
        loopback_en = 1'b1;
        tx_start    = 1'b0;
        tx_data     = 8'h00;
        uart_rxd    = 1'b1;

        $display("=================================================================");
        $display(" UART TRANSMITTER & RECEIVER VERIFICATION STARTED");
        $display(" TB_CLK_FREQ = %0d Hz | TB_BAUD_RATE = %0d bps | CLKS_PER_BIT = %0d",
                 TB_CLK_FREQ, TB_BAUD_RATE, CLKS_PER_BIT);
        $display("=================================================================");

        // ---------------------------------------------------------------------
        // TEST 1: Initial Reset Verification
        // ---------------------------------------------------------------------
        repeat (5) @(posedge clk);
        report_result((uart_txd === 1'b1) && (tx_busy === 1'b0) && (tx_done === 1'b0) &&
                      (rx_data === 8'h00) && (data_valid === 1'b0) && (framing_error === 1'b0),
                      "Initial Reset State Check");

        @(negedge clk);
        rst = 1'b0;
        repeat (4) @(posedge clk);

        // ---------------------------------------------------------------------
        // TEST 2 - 7: Required Data Patterns via Internal Loopback
        // ---------------------------------------------------------------------
        test_loopback_byte(8'h55);
        test_loopback_byte(8'hA3);
        test_loopback_byte(8'h00);
        test_loopback_byte(8'hFF);
        test_loopback_byte(8'hA5);
        test_loopback_byte(8'h3C);

        // ---------------------------------------------------------------------
        // TEST 8: Back-to-Back Transmission (8'h5A followed immediately by 8'hC3)
        // ---------------------------------------------------------------------
        b2b_valid_count = 0;
        b2b_rx1         = 8'h00;
        b2b_rx2         = 8'h00;

        @(negedge clk);
        tx_data  = 8'h5A;
        tx_start = 1'b1;
        @(negedge clk);
        tx_start = 1'b0;

        // Wait for first frame's tx_done while capturing data_valid
        while (!tx_done) begin
            @(posedge clk);
            if (data_valid) begin
                b2b_valid_count = b2b_valid_count + 1;
                b2b_rx1         = rx_data;
            end
        end

        // Immediately trigger second byte on the very next cycle
        @(negedge clk);
        tx_data  = 8'hC3;
        tx_start = 1'b1;
        @(negedge clk);
        tx_start = 1'b0;

        while (!tx_done) begin
            @(posedge clk);
            if (data_valid) begin
                b2b_valid_count = b2b_valid_count + 1;
                if (b2b_valid_count == 1) b2b_rx1 = rx_data;
                else                      b2b_rx2 = rx_data;
            end
        end
        repeat (4) @(posedge clk);

        report_result((b2b_valid_count == 2) && (b2b_rx1 === 8'h5A) && (b2b_rx2 === 8'hC3),
                      "Back-to-Back Transmission (0x5A -> 0xC3)");

        // ---------------------------------------------------------------------
        // TEST 9: Mid-Transmission Reset Recovery
        // ---------------------------------------------------------------------
        @(negedge clk);
        tx_data  = 8'h7E;
        tx_start = 1'b1;
        @(negedge clk);
        tx_start = 1'b0;

        // Wait halfway through frame then assert reset
        repeat (CLKS_PER_BIT * 3) @(posedge clk);
        rst = 1'b1;
        repeat (3) @(posedge clk);
        report_result((uart_txd === 1'b1) && (tx_busy === 1'b0) && (data_valid === 1'b0),
                      "Mid-Transmission Reset Assertion");

        @(negedge clk);
        rst = 1'b0;
        repeat (4) @(posedge clk);

        // Confirm normal operation after reset recovery
        test_loopback_byte(8'hE7);

        // ---------------------------------------------------------------------
        // TEST 10: Invalid Stop-Bit Detection (External RX Framing Error)
        // ---------------------------------------------------------------------
        loopback_en = 1'b0;
        uart_rxd    = 1'b1;
        repeat (CLKS_PER_BIT * 2) @(posedge clk);

        // Send 8'h69 with invalid stop bit (0 instead of 1)
        send_external_uart_frame(8'h69, 1'b0);

        report_result((framing_error === 1'b1) && (data_valid === 1'b0) && (rx_data !== 8'h69),
                      "Invalid Stop-Bit Framing Error Detection");

        // ---------------------------------------------------------------------
        // TEST 11: Recovery with Valid External Frame After Framing Error
        // ---------------------------------------------------------------------
        send_external_uart_frame(8'h96, 1'b1);

        report_result((framing_error === 1'b0) && (rx_data === 8'h96),
                      "Valid External RX Recovery After Framing Error (0x96)");

        // ---------------------------------------------------------------------
        // Final Summary
        // ---------------------------------------------------------------------
        $display("=================================================================");
        $display(" SIMULATION SUMMARY: Total=%0d | Passed=%0d | Failed=%0d",
                 total_tests, passed_tests, failed_tests);
        $display("=================================================================");

        if (failed_tests == 0) begin
            $display(" ALL TESTS PASSED SUCCESSFULLY!");
        end else begin
            $display(" SOME TESTS FAILED! CHECK WAVEFORMS.");
        end

        $finish;
    end

endmodule
