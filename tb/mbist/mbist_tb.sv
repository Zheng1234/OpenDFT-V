// SPDX-License-Identifier: Apache-2.0
`timescale 1ns/1ps
module mbist_tb;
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

    logic mem_req, mem_we;
    logic [ADDR_WIDTH-1:0] mem_addr;
    logic [DATA_WIDTH-1:0] mem_wdata, mem_rdata;

    logic fault_enable = 1'b0;
    logic [ADDR_WIDTH-1:0] fault_addr = 'd3;
    logic [DATA_WIDTH-1:0] fault_mask = 32'h1;
    logic [DATA_WIDTH-1:0] stuck_value = 32'h1;

    mbist_controller #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) dut (.*);
    sram_model #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) mem (
        .clk, .req(mem_req), .we(mem_we), .addr(mem_addr), .wdata(mem_wdata),
        .rdata(mem_rdata), .fault_enable, .fault_addr, .fault_mask, .stuck_value
    );

    task automatic write_reg(input logic [7:0] address, input logic [31:0] value);
        begin
            @(negedge clk);
            reg_addr  = address;
            reg_wdata = value;
            reg_write = 1'b1;
            reg_valid = 1'b1;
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
            #1 value = reg_rdata;
        end
    endtask

    logic [31:0] status;
    logic [31:0] value;
    integer cycles;

    initial begin
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        repeat (2) @(negedge clk);

        // Test 1: clean SRAM must pass March C-.
        write_reg(8'h00, 32'h1);
        cycles = 0;
        status = 0;
        while (!status[1] && !status[2] && cycles < 1000) begin
            read_reg(8'h04, status);
            cycles = cycles + 1;
        end
        if (cycles >= 1000) $fatal(1, "timeout waiting for clean MBIST run");
        if (!status[1] || status[2]) $fatal(1, "clean SRAM test did not pass: status=%08x", status);
        $display("PASS: clean SRAM completed March C-");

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

        read_reg(8'h08, value);
        if (value != 3) $fatal(1, "wrong failing address: got %0d expected 3", value);
        read_reg(8'h0c, value);
        if (value != 0) $fatal(1, "wrong expected data: got %08x expected 0", value);
        read_reg(8'h10, value);
        if (value != 1) $fatal(1, "wrong observed data: got %08x expected 1", value);
        $display("PASS: stuck-at fault detected at address 3 (expected=0 observed=1)");

        $display("ALL MBIST TESTS PASSED");
        $finish;
    end
endmodule
