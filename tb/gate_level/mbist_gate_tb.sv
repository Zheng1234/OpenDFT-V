// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: synthesized-controller gate-level integration testbench.

`timescale 1ns/1ps

module mbist_gate_tb;

    localparam int ADDR_WIDTH = 4;
    localparam int DATA_WIDTH = 32;

    logic clk = 1'b0;
    logic rst_n = 1'b0;

    always #5 clk = ~clk;

    logic reg_valid = 1'b0;
    logic reg_write = 1'b0;
    logic [7:0] reg_addr = '0;
    logic [31:0] reg_wdata = '0;
    logic [31:0] reg_rdata;
    logic reg_ready;

    logic mem_req;
    logic mem_we;
    logic [ADDR_WIDTH-1:0] mem_addr;
    logic [DATA_WIDTH-1:0] mem_wdata;
    logic [DATA_WIDTH-1:0] mem_rdata;

    logic fault_enable = 1'b0;
    logic [ADDR_WIDTH-1:0] fault_addr = 'd3;
    logic [DATA_WIDTH-1:0] fault_mask = 32'h1;
    logic [DATA_WIDTH-1:0] stuck_value = 32'h1;

    logic transition_fault_enable = 1'b0;
    logic [ADDR_WIDTH-1:0] transition_fault_addr = 'd3;
    logic [DATA_WIDTH-1:0] transition_fault_mask = 32'h1;
    logic transition_fault_direction = 1'b0;

    mbist_controller dut (
        .clk,
        .rst_n,
        .reg_valid,
        .reg_write,
        .reg_addr,
        .reg_wdata,
        .reg_rdata,
        .reg_ready,
        .mem_req,
        .mem_we,
        .mem_addr,
        .mem_wdata,
        .mem_rdata
    );

    sram_model #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) sram (
        .clk,
        .req(mem_req),
        .we(mem_we),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .rdata(mem_rdata),
        .fault_enable,
        .fault_addr,
        .fault_mask,
        .stuck_value,
        .transition_fault_enable,
        .transition_fault_addr,
        .transition_fault_mask,
        .transition_fault_direction
    );

    task automatic write_reg(
        input logic [7:0] address,
        input logic [31:0] value
    );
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

    task automatic read_reg(
        input logic [7:0] address,
        output logic [31:0] value
    );
        begin
            @(negedge clk);
            reg_addr = address;

            #1;
            if (reg_ready !== 1'b1)
                $fatal(1, "register interface not ready during read");

            value = reg_rdata;
        end
    endtask

    task automatic wait_for_completion(
        output logic [31:0] status
    );
        integer cycles;
        begin
            cycles = 0;
            status = '0;

            while (!status[1] && !status[2] && cycles < 1000) begin
                read_reg(8'h04, status);
                cycles = cycles + 1;
            end

            if (cycles >= 1000)
                $fatal(1, "timeout waiting for gate-level MBIST completion");
        end
    endtask

    logic [31:0] status;
    logic [31:0] value;

    initial begin
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        repeat (2) @(negedge clk);

        // Test 1: clean March C- execution.
        write_reg(8'h00, 32'h1);
        wait_for_completion(status);

        if (!status[1] || status[2] || status[0])
            $fatal(1, "gate-level clean run failed: STATUS=%08x", status);

        read_reg(8'h08, value);
        if (value != 0)
            $fatal(1, "unexpected FAIL_ADDR: %08x", value);

        read_reg(8'h0c, value);
        if (value != 0)
            $fatal(1, "unexpected EXPECTED: %08x", value);

        read_reg(8'h10, value);
        if (value != 0)
            $fatal(1, "unexpected OBSERVED: %08x", value);

        $display("PASS: synthesized controller completed clean March C-");

        // Clear DONE before the next run.
        write_reg(8'h04, 32'h2);

        // Test 2: stuck-at fault detection.
        fault_enable = 1'b1;
        fault_addr = 'd3;
        fault_mask = 32'h1;
        stuck_value = 32'h1;

        write_reg(8'h00, 32'h1);
        wait_for_completion(status);

        if (!status[2] || status[1] || status[0])
            $fatal(1, "gate-level fault run did not report FAIL: STATUS=%08x",
                   status);

        read_reg(8'h08, value);
        if (value != 3)
            $fatal(1, "wrong FAIL_ADDR: %08x", value);

        read_reg(8'h0c, value);
        if (value != 0)
            $fatal(1, "wrong EXPECTED value: %08x", value);

        read_reg(8'h10, value);
        if (value != 1)
            $fatal(1, "wrong OBSERVED value: %08x", value);

        $display("PASS: synthesized controller detected stuck-at fault at address 3");

        // Test 3: detect a slow-to-rise transition fault.
        fault_enable = 1'b0;
        transition_fault_enable = 1'b1;
        transition_fault_addr = 'd3;
        transition_fault_mask = 32'h1;
        transition_fault_direction = 1'b0;

        write_reg(8'h04, 32'h4);
        write_reg(8'h00, 32'h1);
        wait_for_completion(status);

        if (!status[2] || status[1] || status[0])
            $fatal(1, "slow-to-rise fault not detected: STATUS=%08x",
                   status);

        read_reg(8'h08, value);
        if (value != 3)
            $fatal(1, "wrong slow-to-rise FAIL_ADDR: %08x", value);

        read_reg(8'h0c, value);
        if (value != 32'hffff_ffff)
            $fatal(1, "wrong slow-to-rise EXPECTED: %08x", value);

        read_reg(8'h10, value);
        if (value != 32'hffff_fffe)
            $fatal(1, "wrong slow-to-rise OBSERVED: %08x", value);

        $display("PASS: synthesized controller detected slow-to-rise fault");

        // Test 4: detect a slow-to-fall transition fault.
        transition_fault_direction = 1'b1;

        write_reg(8'h04, 32'h4);
        write_reg(8'h00, 32'h1);
        wait_for_completion(status);

        if (!status[2] || status[1] || status[0])
            $fatal(1, "slow-to-fall fault not detected: STATUS=%08x",
                   status);

        read_reg(8'h08, value);
        if (value != 3)
            $fatal(1, "wrong slow-to-fall FAIL_ADDR: %08x", value);

        read_reg(8'h0c, value);
        if (value != 0)
            $fatal(1, "wrong slow-to-fall EXPECTED: %08x", value);

        read_reg(8'h10, value);
        if (value != 1)
            $fatal(1, "wrong slow-to-fall OBSERVED: %08x", value);

        $display("PASS: synthesized controller detected slow-to-fall fault");

        // Test 5: abort an active MBIST run.
        fault_enable = 1'b0;
        transition_fault_enable = 1'b0;

        write_reg(8'h00, 32'h1);

        if (mem_req !== 1'b1)
            $fatal(1, "MBIST did not enter active memory-request state");

        write_reg(8'h00, 32'h2);
        read_reg(8'h04, status);

        if (!status[3] || status[0] || status[1] || status[2])
            $fatal(1, "abort status incorrect: STATUS=%08x", status);

        if (mem_req !== 1'b0)
            $fatal(1, "memory request remained active after abort");

        $display("PASS: synthesized controller aborted an active MBIST run");

        // Clear ABORTED before the reset test.
        write_reg(8'h04, 32'h8);

        // Test 6: asynchronous reset during an active MBIST run.
        write_reg(8'h00, 32'h1);

        if (mem_req !== 1'b1)
            $fatal(1, "MBIST did not start before asynchronous reset");

        #1 rst_n = 1'b0;
        #1;

        if (mem_req !== 1'b0)
            $fatal(1, "memory request remained active after reset");

        read_reg(8'h04, status);

        if (status[3:0] !== 4'b0000)
            $fatal(1, "status not cleared by asynchronous reset: %08x",
                   status);

        read_reg(8'h08, value);
        if (value != 0)
            $fatal(1, "FAIL_ADDR not cleared by reset: %08x", value);

        read_reg(8'h0c, value);
        if (value != 0)
            $fatal(1, "EXPECTED not cleared by reset: %08x", value);

        read_reg(8'h10, value);
        if (value != 0)
            $fatal(1, "OBSERVED not cleared by reset: %08x", value);

        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        $display("PASS: synthesized controller asynchronously reset during MBIST");
        $display("ALL GATE-LEVEL INTEGRATION TESTS PASSED");

        $finish;
    end

endmodule
