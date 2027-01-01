// SPDX-License-Identifier: Apache-2.0
`timescale 1ns/1ps
module mbist_tb;
    localparam int ADDR_WIDTH = 4;
    localparam int DATA_WIDTH = 32;

    logic clk;
    logic rst_n = 1'b0;
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    logic reg_valid = 1'b0;
    logic reg_write = 1'b0;
    logic [7:0] reg_addr = '0;
    logic [31:0] reg_wdata = '0;
    logic [31:0] reg_rdata;
    logic reg_ready;

    logic mem_req, mem_we;
    logic [ADDR_WIDTH-1:0] mem_addr;
    logic [DATA_WIDTH-1:0] mem_wdata, mem_rdata;

    logic fault_enable = 1'b0;
    logic [ADDR_WIDTH-1:0] fault_addr = 'd3;
    logic [DATA_WIDTH-1:0] fault_mask = 32'h1;
    logic [DATA_WIDTH-1:0] stuck_value = 32'h1;

    logic transition_fault_enable = 1'b0;
    logic [ADDR_WIDTH-1:0] transition_fault_addr = 'd3;
    logic [DATA_WIDTH-1:0] transition_fault_mask = 32'h1;
    logic transition_fault_direction = 1'b0;

    mbist_controller #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) dut (.*);
    sram_model #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) u_sram (
        .clk, .req(mem_req), .we(mem_we), .addr(mem_addr), .wdata(mem_wdata),
        .rdata(mem_rdata), .fault_enable, .fault_addr, .fault_mask, .stuck_value,
        .transition_fault_enable, .transition_fault_addr,
        .transition_fault_mask, .transition_fault_direction
    );

    task automatic write_reg(input logic [7:0] address, input logic [31:0] value);
        begin
            @(negedge clk);
            reg_addr  = address;
            reg_wdata = value;
            reg_write = 1'b1;
            reg_valid = 1'b1;
            #1;
            if (reg_ready !== 1'b1)
                $fatal(1, "register interface not ready during write");
            @(negedge clk);
            reg_valid = 1'b0;
            reg_write = 1'b0;
            reg_wdata = '0;
        end
    endtask

    task automatic read_reg(input logic [7:0] address, output logic [31:0] value);
        begin
            @(negedge clk);
            reg_addr = address;
            #1;
            if (reg_ready !== 1'b1)
                $fatal(1, "register interface not ready during read");
            value = reg_rdata;
        end
    endtask

    logic [31:0] status;
    logic [31:0] value;
    integer cycles;
    integer mem_transactions;
    integer transactions_before;
    integer transactions_after_abort;

    localparam int NUM_WORDS = (1 << ADDR_WIDTH);
    localparam int NUM_TXNS  = 10 * NUM_WORDS;

    logic expected_we [0:NUM_TXNS-1];
    logic [ADDR_WIDTH-1:0] expected_addr [0:NUM_TXNS-1];
    logic [DATA_WIDTH-1:0] expected_wdata [0:NUM_TXNS-1];

    integer expected_count;
    integer trace_index;
    logic trace_enable;
    logic monitor_enable;

    // Append one expected SRAM transaction.
    task automatic add_expected(
        input logic exp_we,
        input logic [ADDR_WIDTH-1:0] exp_addr,
        input logic [DATA_WIDTH-1:0] exp_data
    );
        begin
            expected_we[expected_count] = exp_we;
            expected_addr[expected_count] = exp_addr;
            expected_wdata[expected_count] = exp_data;
            expected_count = expected_count + 1;
        end
    endtask

    // Generate the reference March C- transaction sequence.
    task automatic append_word(
        input integer phase,
        input logic [ADDR_WIDTH-1:0] address
    );
        begin
            case (phase)
                0: add_expected(1'b1, address, '0);          // M0: w0
                1: begin                                     // M1: r0,w1
                    add_expected(1'b0, address, '0);
                    add_expected(1'b1, address, '1);
                end
                2: begin                                     // M2: r1,w0
                    add_expected(1'b0, address, '1);
                    add_expected(1'b1, address, '0);
                end
                3: begin                                     // M3: r0,w1
                    add_expected(1'b0, address, '0);
                    add_expected(1'b1, address, '1);
                end
                4: begin                                     // M4: r1,w0
                    add_expected(1'b0, address, '1);
                    add_expected(1'b1, address, '0);
                end
                5: add_expected(1'b0, address, '0);          // M5: r0
                default: $fatal(1, "invalid expected March phase");
            endcase
        end
    endtask

    // Count and verify every accepted SRAM request.
    always @(posedge clk) begin
        if (monitor_enable && mem_req) begin
            mem_transactions <= mem_transactions + 1;

            if (trace_enable) begin
                if (trace_index >= expected_count)
                    $fatal(1, "unexpected extra SRAM transaction");

                if ((mem_addr !== expected_addr[trace_index]) ||
                    (mem_we   !== expected_we[trace_index])) begin
                    $fatal(1, "trace mismatch at transaction %0d: got addr=%0d we=%0b, expected addr=%0d we=%0b",
                        trace_index, mem_addr, mem_we,
                        expected_addr[trace_index], expected_we[trace_index]);
                end

                if (mem_we &&
                    (mem_wdata !== expected_wdata[trace_index])) begin
                    $fatal(1, "write-data mismatch at transaction %0d: got=%08x expected=%08x",
                        trace_index, mem_wdata,
                        expected_wdata[trace_index]);
                end

                trace_index <= trace_index + 1;
            end
        end
    end

    initial begin
        expected_count = 0;
        trace_index = 0;
        trace_enable = 1'b0;
        monitor_enable = 1'b0;
        mem_transactions = 0;

        // M0, M1, M2: ascending address order.
        // M3, M4: descending address order.
        // M5: ascending address order.
        for (integer phase = 0; phase < 6; phase = phase + 1) begin
            if ((phase == 3) || (phase == 4)) begin
                for (integer address = NUM_WORDS-1;
                     address >= 0; address = address - 1)
                    append_word(phase, ADDR_WIDTH'(address));
            end else begin
                for (integer address = 0;
                     address < NUM_WORDS; address = address + 1)
                    append_word(phase, ADDR_WIDTH'(address));
            end
        end

        if (expected_count != NUM_TXNS)
            $fatal(1, "reference trace has %0d entries, expected %0d",
                   expected_count, NUM_TXNS);

        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        monitor_enable = 1'b1;
        repeat (2) @(negedge clk);

        // Test 1: clean SRAM must pass March C-.
        transactions_before = mem_transactions;
        trace_index = 0;
        trace_enable = 1'b1;
        write_reg(8'h00, 32'h1);
        cycles = 0;
        status = 0;
        while (!status[1] && !status[2] && cycles < 1000) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        if (cycles >= 1000) $fatal(1, "timeout waiting for clean MBIST run");
        if (status[0] || !status[1] || status[2])
            $fatal(1, "clean SRAM test did not pass: status=%08x", status);

        trace_enable = 1'b0;

        if (trace_index != NUM_TXNS)
            $fatal(1, "incomplete March C- trace: got %0d expected %0d",
                   trace_index, NUM_TXNS);

        $display("PASS: March C- transaction trace verified (%0d requests)",
                 trace_index);

        if ((mem_transactions - transactions_before) !=
            (10 * (1 << ADDR_WIDTH)))
            $fatal(1, "wrong March C- transaction count: got %0d expected %0d",
                   mem_transactions - transactions_before,
                   10 * (1 << ADDR_WIDTH));
        $display("PASS: clean SRAM completed March C-");
        $display("PASS: March C- used %0d memory transactions",
                 mem_transactions - transactions_before);

        // Test 2: inject a stuck-at-1 fault on bit 0 at word address 3.
        fault_enable = 1'b1;
        write_reg(8'h00, 32'h1);
        cycles = 0;
        status = 0;
        while (!status[2] && cycles < 1000) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        if (cycles >= 1000) $fatal(1, "timeout waiting for injected-fault detection");
        if (!status[2]) $fatal(1, "injected stuck-at fault was not detected");
        if (status[0] || !status[1])
            $fatal(1, "fault test did not terminate correctly: status=%08x", status);

        read_reg(8'h08, value);
        if (value != 3) $fatal(1, "wrong failing address: got %0d expected 3", value);
        read_reg(8'h0c, value);
        if (value != 0) $fatal(1, "wrong expected data: got %08x expected 0", value);
        read_reg(8'h10, value);
        if (value != 1) $fatal(1, "wrong observed data: got %08x expected 1", value);
        $display("PASS: stuck-at fault detected at address 3 (expected=0 observed=1)");

        // Test 3: slow-to-rise transition fault (0 -> 1 blocked).
        fault_enable = 1'b0;
        transition_fault_enable = 1'b1;
        transition_fault_direction = 1'b0;
        write_reg(8'h00, 32'h1);
        cycles = 0;
        status = 0;
        while (!status[2] && cycles < 1000) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        if (cycles >= 1000) $fatal(1, "timeout waiting for slow-to-rise detection");
        if (!status[2]) $fatal(1, "slow-to-rise transition fault was not detected");
        read_reg(8'h08, value);
        if (value != 3) $fatal(1, "slow-to-rise: wrong failing address %0d", value);
        read_reg(8'h0c, value);
        if (value != 32'hffffffff) $fatal(1, "slow-to-rise: wrong expected data %08x", value);
        read_reg(8'h10, value);
        if (value != 32'hfffffffe) $fatal(1, "slow-to-rise: wrong observed data %08x", value);
        $display("PASS: slow-to-rise transition fault detected at address 3");

        // Test 4: slow-to-fall transition fault (1 -> 0 blocked).
        transition_fault_direction = 1'b1;
        write_reg(8'h00, 32'h1);
        cycles = 0;
        status = 0;
        while (!status[2] && cycles < 1000) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        if (cycles >= 1000) $fatal(1, "timeout waiting for slow-to-fall detection");
        if (!status[2]) $fatal(1, "slow-to-fall transition fault was not detected");
        read_reg(8'h08, value);
        if (value != 3) $fatal(1, "slow-to-fall: wrong failing address %0d", value);
        read_reg(8'h0c, value);
        if (value != 0) $fatal(1, "slow-to-fall: wrong expected data %08x", value);
        read_reg(8'h10, value);
        if (value != 1) $fatal(1, "slow-to-fall: wrong observed data %08x", value);
        $display("PASS: slow-to-fall transition fault detected at address 3");

        transition_fault_enable = 1'b0;

        // Test 5: abort an active MBIST run.
        fault_enable = 1'b0;
        transactions_before = mem_transactions;

        write_reg(8'h00, 32'h1);

        cycles = 0;
        status = 0;
        while (!status[0] && cycles < 100) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end

        if (!status[0])
            $fatal(1, "MBIST did not enter BUSY state before abort");

        // Allow the active test to issue several SRAM requests.
        repeat (3) @(negedge clk);

        if (mem_transactions <= transactions_before)
            $fatal(1, "MBIST issued no SRAM requests before abort");

        // CONTROL bit 1 requests abort.
        write_reg(8'h00, 32'h2);

        read_reg(8'h04, status);
        if (status[0] || !status[3] || status[1] || status[2])
            $fatal(1, "incorrect status after abort: status=%08x", status);

        // No additional SRAM requests should occur after abort acceptance.
        transactions_after_abort = mem_transactions;
        repeat (3) @(negedge clk);

        if (mem_transactions != transactions_after_abort)
            $fatal(1, "SRAM requests continued after abort");

        $display("PASS: active MBIST run aborted; no further SRAM requests");

        // Test 6: START while BUSY must be ignored.
        fault_enable = 1'b0;
        transactions_before = mem_transactions;
        trace_index = 0;
        trace_enable = 1'b1;

        write_reg(8'h00, 32'h1);

        // Wait until the controller reports BUSY.
        cycles = 0;
        status = 0;
        while (!status[0] && cycles < 100) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        if (!status[0])
            $fatal(1, "MBIST did not enter BUSY before second START");

        // Let the first run make progress, then issue another START.
        repeat (3) @(negedge clk);
        write_reg(8'h00, 32'h1);

        read_reg(8'h04, status);
        if (!status[0] || status[3])
            $fatal(1, "START while BUSY changed controller state: status=%08x",
                   status);

        // The original run must finish with its complete reference trace.
        cycles = 0;
        while (!status[1] && !status[2] && cycles < 1000) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        trace_enable = 1'b0;

        if (cycles >= 1000)
            $fatal(1, "timeout waiting for MBIST after START-while-BUSY");
        if (!status[1] || status[2])
            $fatal(1, "MBIST did not complete normally after START-while-BUSY: status=%08x",
                   status);
        if (trace_index != NUM_TXNS)
            $fatal(1, "START while BUSY altered transaction trace: got %0d expected %0d",
                   trace_index, NUM_TXNS);
        if ((mem_transactions - transactions_before) != NUM_TXNS)
            $fatal(1, "START while BUSY altered transaction count: got %0d expected %0d",
                   mem_transactions - transactions_before, NUM_TXNS);

        $display("PASS: START while BUSY ignored; original run completed (%0d requests)",
                 trace_index);

        // Test 7: asynchronous reset during an active MBIST run.
        fault_enable = 1'b0;
        trace_enable = 1'b0;
        transactions_before = mem_transactions;

        write_reg(8'h00, 32'h1);

        cycles = 0;
        status = 0;
        while (!status[0] && cycles < 100) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        if (!status[0])
            $fatal(1, "MBIST did not enter BUSY before reset");

        repeat (3) @(negedge clk);

        if (mem_transactions <= transactions_before)
            $fatal(1, "MBIST issued no SRAM requests before reset");

        // Assert reset asynchronously and verify all status/diagnostic registers.
        @(negedge clk);
        rst_n = 1'b0;
        #1;

        read_reg(8'h04, status);
        if (status != 0)
            $fatal(1, "reset did not clear status: %08x", status);

        read_reg(8'h08, value);
        if (value != 0)
            $fatal(1, "reset did not clear FAIL_ADDR: %08x", value);

        read_reg(8'h0c, value);
        if (value != 0)
            $fatal(1, "reset did not clear EXPECTED: %08x", value);

        read_reg(8'h10, value);
        if (value != 0)
            $fatal(1, "reset did not clear OBSERVED: %08x", value);

        transactions_after_abort = mem_transactions;
        repeat (3) @(negedge clk);

        if (mem_transactions != transactions_after_abort)
            $fatal(1, "SRAM requests continued while reset was asserted");

        // Release reset and verify the controller remains idle.
        rst_n = 1'b1;
        repeat (2) @(negedge clk);
        read_reg(8'h04, status);

        if (status != 0)
            $fatal(1, "controller did not remain idle after reset release: %08x",
                   status);

        $display("PASS: asynchronous reset cleared state and stopped SRAM requests");

        $display("ALL MBIST TESTS PASSED");
        $finish;
    end
endmodule
