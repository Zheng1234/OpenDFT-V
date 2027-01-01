// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: integrated MBIST controller and SRAM testbench.

`timescale 1ns/1ps

module mbist_top_tb;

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

    logic fault_enable = 1'b0;
    logic [ADDR_WIDTH-1:0] fault_addr = 'd3;
    logic [DATA_WIDTH-1:0] fault_mask = 32'h1;
    logic [DATA_WIDTH-1:0] stuck_value = 32'h1;

    logic transition_fault_enable = 1'b0;
    logic [ADDR_WIDTH-1:0] transition_fault_addr = 'd3;
    logic [DATA_WIDTH-1:0] transition_fault_mask = 32'h1;
    logic transition_fault_direction = 1'b0;

    mbist_top #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) dut (
        .clk,
        .rst_n,
        .reg_valid,
        .reg_write,
        .reg_addr,
        .reg_wdata,
        .reg_rdata,
        .reg_ready,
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
                $fatal(1, "timeout waiting for integrated MBIST completion");
        end
    endtask

    logic [31:0] status;
    logic [31:0] value;

    initial begin
        // Release reset.
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        repeat (2) @(negedge clk);

        // Test 1: clean integrated March C- execution.
        write_reg(8'h00, 32'h1);
        wait_for_completion(status);

        if (!status[1] || status[2] || status[0])
            $fatal(1, "integrated clean run failed: STATUS=%08x", status);

        read_reg(8'h08, value);
        if (value != 0)
            $fatal(1, "unexpected FAIL_ADDR after clean run: %08x", value);

        read_reg(8'h0c, value);
        if (value != 0)
            $fatal(1, "unexpected EXPECTED after clean run: %08x", value);

        read_reg(8'h10, value);
        if (value != 0)
            $fatal(1, "unexpected OBSERVED after clean run: %08x", value);

        $display("PASS: integrated mbist_top completed clean March C-");

        // Clear DONE before starting the next run.
        write_reg(8'h04, 32'h2);

        // Test 2: stuck-at fault through the integrated hierarchy.
        fault_enable = 1'b1;
        fault_addr = 'd3;
        fault_mask = 32'h1;
        stuck_value = 32'h1;

        write_reg(8'h00, 32'h1);
        wait_for_completion(status);

        if (!status[2] || !status[1] || status[0])
            $fatal(1, "integrated fault run did not report FAIL: STATUS=%08x",
                   status);

        read_reg(8'h08, value);
        if (value != 3)
            $fatal(1, "wrong integrated FAIL_ADDR: %08x", value);

        read_reg(8'h0c, value);
        if (value != 0)
            $fatal(1, "wrong integrated EXPECTED value: %08x", value);

        read_reg(8'h10, value);
        if (value != 1)
            $fatal(1, "wrong integrated OBSERVED value: %08x", value);

        $display("PASS: integrated mbist_top detected stuck-at fault at address 3");
        $display("ALL INTEGRATION TESTS PASSED");

        $finish;
    end

endmodule
