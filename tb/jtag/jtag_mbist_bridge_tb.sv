// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: JTAG-to-MBIST bridge regression.

`timescale 1ns/1ps

module jtag_mbist_bridge_tb;

    localparam logic [7:0] REG_CONTROL  = 8'h00;
    localparam logic [7:0] REG_STATUS   = 8'h04;
    localparam logic [7:0] REG_FAILADR  = 8'h08;
    localparam logic [7:0] REG_EXPECTED = 8'h0c;
    localparam logic [7:0] REG_OBSERVED = 8'h10;
    localparam logic [7:0] REG_CONFIG   = 8'h14;

    logic tck;
    logic clk;
    logic trst_n = 1'b0;
    logic rst_n = 1'b0;

    logic user_capture = 1'b0;
    logic user_shift = 1'b0;
    logic user_update = 1'b0;
    logic user_tdi = 1'b0;
    logic user_tdo;

    logic reg_valid;
    logic reg_write;
    logic [7:0] reg_addr;
    logic [31:0] reg_wdata;
    logic [31:0] reg_rdata;
    logic reg_ready = 1'b1;

    logic [31:0] registers [0:5];
    integer write_count;

    logic [41:0] response;
    logic [41:0] command;

    always #10 tck = ~tck;
    always #5  clk = ~clk;

    jtag_mbist_bridge dut (
        .tck,
        .trst_n,
        .user_capture,
        .user_shift,
        .user_update,
        .user_tdi,
        .user_tdo,
        .clk,
        .rst_n,
        .reg_valid,
        .reg_write,
        .reg_addr,
        .reg_wdata,
        .reg_rdata,
        .reg_ready
    );

    function automatic integer register_index(input logic [7:0] address);
        case (address)
            REG_CONTROL:  register_index = 0;
            REG_STATUS:   register_index = 1;
            REG_FAILADR:  register_index = 2;
            REG_EXPECTED: register_index = 3;
            REG_OBSERVED: register_index = 4;
            REG_CONFIG:   register_index = 5;
            default:      register_index = -1;
        endcase
    endfunction

    always_comb begin
        reg_rdata = 32'h0;
        if (register_index(reg_addr) >= 0)
            reg_rdata = registers[register_index(reg_addr)];
    end

    // Behavioral MBIST register bank. Writes occur on the same
    // system-clock edge that samples reg_valid.
    always_ff @(posedge clk or negedge rst_n) begin
        integer index;
        if (!rst_n) begin
            registers[0] <= 32'h0;
            registers[1] <= 32'h2;
            registers[2] <= 32'h3;
            registers[3] <= 32'hffff_ffff;
            registers[4] <= 32'hffff_fffe;
            registers[5] <= 32'h4d42_2004;
            write_count <= 0;
        end else if (reg_valid && reg_write) begin
            index = register_index(reg_addr);
            if (index >= 0) begin
                registers[index] <= reg_wdata;
                write_count <= write_count + 1;
            end
        end
    end

    // One TCK cycle with USER controls.
    task automatic tck_cycle;
        begin
            @(negedge tck);
            #1;
            @(posedge tck);
            #1;
        end
    endtask

    task automatic capture_response;
        begin
            @(negedge tck);
            user_capture = 1'b1;
            @(posedge tck);
            #1;
            user_capture = 1'b0;
        end
    endtask

    task automatic shift_frame(
        input logic [41:0] frame
    );
        begin
            for (integer bit_index = 0; bit_index < 42; bit_index++) begin
                @(negedge tck);
                user_shift = 1'b1;
                user_tdi = frame[bit_index];
                @(posedge tck);
                #1;
            end

            @(negedge tck);
            user_shift = 1'b0;
            user_tdi = 1'b0;
        end
    endtask

    task automatic submit_command(
        input logic [41:0] frame
    );
        begin
            shift_frame(frame);

            @(posedge tck);
            #1;
            user_update = 1'b1;

            @(posedge tck);
            #1;
            user_update = 1'b0;
        end
    endtask

    task automatic read_response(
        output logic [41:0] frame
    );
        begin
            capture_response();

            frame = '0;
            for (integer bit_index = 0; bit_index < 42; bit_index++) begin
                @(negedge tck);
                user_shift = 1'b1;
                #1;
                frame[bit_index] = user_tdo;
                @(posedge tck);
                #1;
            end

            @(negedge tck);
            user_shift = 1'b0;
        end
    endtask

    task automatic wait_for_done;
        logic [41:0] sampled;
        integer attempts;
        begin
            attempts = 0;
            sampled = '0;

            while (!sampled[41] && attempts < 30) begin
                read_response(sampled);
                attempts = attempts + 1;
            end

            if (sampled[41] !== 1'b1)
                $fatal(1, "Timed out waiting for bridge response");

            if (sampled[7:0] !== 8'h00)
                $fatal(1, "Reserved response bits are nonzero: %h",
                       sampled[7:0]);

            response = sampled;

	    if (response[41] !== 1'b1)
                $fatal(1, "Response DONE bit is not asserted");

            if (response[7:0] !== 8'h00)
                $fatal(1, "Reserved response bits are nonzero: %h",
                       response[7:0]);
        end
    endtask

    initial begin
        $display("JTAG MBIST bridge regression starting");
        tck = 1'b0;
        clk = 1'b0;

        repeat (4) @(posedge clk);
        rst_n = 1'b1;
        trst_n = 1'b1;

        repeat (4) @(posedge tck);

        // Read CONFIG.
        command = {1'b1, 1'b0, REG_CONFIG, 32'h0};
        submit_command(command);


        repeat (10) @(posedge clk);
        #1;
        wait_for_done();

        if (response[40] !== 1'b0)
            $fatal(1, "CONFIG read returned ERROR");

        if (response[39:8] !== 32'h4d42_2004)
            $fatal(1, "CONFIG read mismatch: %h", response[39:8]);

        $display("PASS: CONFIG register read");

        // Write CONTROL.
        command = {1'b1, 1'b1, REG_CONTROL, 32'h1};
        submit_command(command);
        wait_for_done();

        if (response[40] !== 1'b0)
            $fatal(1, "CONTROL write returned ERROR");

        if (registers[0] !== 32'h1)
            $fatal(1, "CONTROL write data mismatch");

        if (write_count != 1)
            $fatal(1, "Expected one write, observed %0d", write_count);

        $display("PASS: CONTROL write and single-cycle transaction");

        // Read STATUS.
        command = {1'b1, 1'b0, REG_STATUS, 32'h0};
        submit_command(command);
        wait_for_done();

        if (response[39:8] !== 32'h2)
            $fatal(1, "STATUS read mismatch: %h", response[39:8]);

        $display("PASS: STATUS register read");

        // Reject an unsupported address.
        command = {1'b1, 1'b0, 8'hfc, 32'h0};
        submit_command(command);
        wait_for_done();

        if (response[40] !== 1'b1)
            $fatal(1, "Unsupported address was not rejected");

        $display("PASS: unsupported address rejected");

        // Reject writes to read-only diagnostic registers.
        command = {1'b1, 1'b1, REG_FAILADR, 32'h1234};
        submit_command(command);
        wait_for_done();

        if (response[40] !== 1'b1)
            $fatal(1, "Read-only register write was not rejected");

        if (write_count != 1)
            $fatal(1, "Rejected write changed write count");

        $display("PASS: read-only register write rejected");
              // VALID=0 must not launch a transaction.
        command = {1'b0, 1'b1, REG_CONTROL, 32'hdead_beef};
        submit_command(command);

        repeat (6) @(posedge clk);

        if (reg_valid !== 1'b0)
            $fatal(1, "VALID=0 unexpectedly launched a register transaction");

        if (write_count != 1 || registers[0] !== 32'h1)
            $fatal(1, "VALID=0 unexpectedly modified a register");

        $display("PASS: VALID=0 command ignored");

        // A second command must be ignored while the first is outstanding.
        reg_ready = 1'b0;

        command = {1'b1, 1'b0, REG_CONFIG, 32'h0};
        submit_command(command);

        repeat (8) @(posedge clk);

        if (dut.sys_state_q !== dut.SYS_ISSUE)
            $fatal(1, "First request did not reach SYS_ISSUE");

        // Attempt a CONTROL write while CONFIG read is still stalled.
        command = {1'b1, 1'b1, REG_CONTROL, 32'hdead_beef};
        submit_command(command);

        if (dut.sys_state_q !== dut.SYS_ISSUE)
            $fatal(1, "First request unexpectedly left SYS_ISSUE");

        reg_ready = 1'b1;
        wait_for_done();

        if (response[40] !== 1'b0 ||
            response[39:8] !== 32'h4d42_2004)
            $fatal(1, "Original CONFIG request did not complete correctly");

        if (write_count != 1 || registers[0] !== 32'h1)
            $fatal(1, "Busy-time command was unexpectedly executed");

        $display("PASS: second command ignored while request is busy");

        $display("====================================");
        // Reset both domains while a request is stalled in SYS_ISSUE.
        reg_ready = 1'b0;

        command = {1'b1, 1'b0, REG_CONFIG, 32'h0};
        submit_command(command);

        // Allow the request toggle to cross into the system domain.
        repeat (8) @(posedge clk);

        if (reg_valid !== 1'b0)
            $fatal(1, "Unexpected register transaction while reg_ready=0");

        if (dut.sys_state_q !== dut.SYS_ISSUE)
            $fatal(1, "Request did not reach SYS_ISSUE before reset");

        // Abort the outstanding request with coordinated reset.
        @(negedge tck);
        trst_n = 1'b0;
        rst_n = 1'b0;

        repeat (4) @(posedge clk);
        repeat (4) @(posedge tck);

        reg_ready = 1'b1;

        @(negedge tck);
        trst_n = 1'b1;
        rst_n = 1'b1;

        repeat (4) @(posedge tck);

        if (reg_valid !== 1'b0)
            $fatal(1, "Stale request survived coordinated reset");

        // A fresh request must work after the aborted transaction.
        command = {1'b1, 1'b0, REG_CONFIG, 32'h0};
        submit_command(command);
        wait_for_done();

        if (response[40] !== 1'b0 ||
            response[39:8] !== 32'h4d42_2004)
            $fatal(1, "Fresh CONFIG read failed after in-flight reset");

        $display("PASS: coordinated reset aborts stalled request and recovers");
        // Coordinated reset of both clock domains.
        @(negedge tck);
        trst_n = 1'b0;
        rst_n = 1'b0;

        repeat (4) @(posedge clk);
        repeat (4) @(posedge tck);

        @(negedge tck);
        trst_n = 1'b1;
        rst_n = 1'b1;

        repeat (4) @(posedge tck);

        if (reg_valid !== 1'b0)
            $fatal(1, "reg_valid remained asserted after reset");

        command = {1'b1, 1'b0, REG_CONFIG, 32'h0};
        submit_command(command);
        wait_for_done();

        if (response[40] !== 1'b0)
            $fatal(1, "CONFIG read failed after reset");

        if (response[39:8] !== 32'h4d42_2004)
            $fatal(1, "CONFIG mismatch after reset: %h",
                   response[39:8]);

        $display("PASS: coordinated reset and post-reset CONFIG read");
        $display("JTAG MBIST BRIDGE REGRESSION: PASS");
        $display("====================================");

        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "Global testbench timeout");
    end

endmodule
