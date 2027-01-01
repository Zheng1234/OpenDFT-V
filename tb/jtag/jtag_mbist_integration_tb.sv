// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: end-to-end JTAG TAP to MBIST integration regression.

`timescale 1ns/1ps

module jtag_mbist_integration_tb;

    localparam logic [31:0] TEST_IDCODE = 32'h1495_11c3;
    localparam logic [3:0]  IR_MBIST    = 4'b0010;
    localparam logic [7:0]  REG_CONTROL  = 8'h00;
    localparam logic [7:0]  REG_STATUS   = 8'h04;
    localparam logic [7:0]  REG_FAILADR  = 8'h08;
    localparam logic [7:0]  REG_EXPECTED = 8'h0c;
    localparam logic [7:0]  REG_OBSERVED = 8'h10;
    localparam logic [7:0]  REG_CONFIG   = 8'h14;

    localparam logic [31:0] EXPECTED_CONFIG = 32'h4d42_2004;

    logic tck;
    logic clk;

    logic trst_n = 1'b0;
    logic rst_n  = 1'b0;

    logic tms = 1'b1;
    logic tdi = 1'b0;
    logic tdo;

    logic [3:0] instruction;
    logic user_capture;
    logic user_shift;
    logic user_update;
    logic user_tdi;
    logic user_tdo;

    logic reg_valid;
    logic reg_write;
    logic [7:0] reg_addr;
    logic [31:0] reg_wdata;
    logic [31:0] reg_rdata;
    logic reg_ready;

    logic fault_enable = 1'b0;
    logic [3:0] fault_addr = '0;
    logic [31:0] fault_mask = '0;
    logic [31:0] stuck_value = '0;

    logic transition_fault_enable = 1'b0;
    logic [3:0] transition_fault_addr = '0;
    logic [31:0] transition_fault_mask = '0;
    logic transition_fault_direction = 1'b0;

    logic sampled_tdo;
    logic [41:0] command;
    logic [41:0] received_response;
    logic [31:0] diagnostic_value;

    integer register_write_count;

    // Independent system clock. TCK is advanced by the JTAG tasks.
    always #5 clk = ~clk;

    jtag_tap #(
        .IDCODE_VALUE(TEST_IDCODE)
    ) u_tap (
        .tck,
        .trst_n,
        .tms,
        .tdi,
        .tdo,
        .instruction,
        .user_capture,
        .user_shift,
        .user_update,
        .user_tdi,
        .user_tdo
    );

    jtag_mbist_bridge u_bridge (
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

    mbist_top #(
        .ADDR_WIDTH(4),
        .DATA_WIDTH(32)
    ) u_mbist (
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

    // Count actual writes presented to the MBIST register interface.
    always @(posedge clk) begin
	if (reg_valid && reg_write)
	    register_write_count <= register_write_count + 1;
    end
    // One JTAG clock cycle.
    // TDO is sampled while TCK is low, before the rising edge.
    task automatic cycle(
        input logic tms_value,
        input logic tdi_value,
        output logic tdo_value
    );
        begin
            #5;
            tck = 1'b0;
            tms = tms_value;
            tdi = tdi_value;

            #1;
            tdo_value = tdo;

            #4;
            tck = 1'b1;

            #5;
            tck = 1'b0;
        end
    endtask

    task automatic enter_shift_ir;
        begin
            cycle(1'b1, 1'b0, sampled_tdo); // Select-DR
            cycle(1'b1, 1'b0, sampled_tdo); // Select-IR
            cycle(1'b0, 1'b0, sampled_tdo); // Capture-IR
            cycle(1'b0, 1'b0, sampled_tdo); // Shift-IR
        end
    endtask

    task automatic scan_ir(input logic [3:0] value);
        begin
            enter_shift_ir();

            for (integer n = 0; n < 4; n = n + 1)
                cycle((n == 3), value[n], sampled_tdo);

            cycle(1'b1, 1'b0, sampled_tdo); // Update-IR
            cycle(1'b0, 1'b0, sampled_tdo); // Run-Test/Idle

            if (instruction !== value)
                $fatal(1, "IR mismatch: expected %h got %h",
                       value, instruction);
        end
    endtask

    task automatic enter_shift_dr;
        begin
            cycle(1'b1, 1'b0, sampled_tdo); // Select-DR
            cycle(1'b0, 1'b0, sampled_tdo); // Capture-DR
            cycle(1'b0, 1'b0, sampled_tdo); // Shift-DR
        end
    endtask

    // Submit a 42-bit command through the actual TAP.
    // Frame is shifted LSB first.
    task automatic submit_command(input logic [41:0] frame);
        begin
            enter_shift_dr();

            for (integer n = 0; n < 42; n = n + 1)
                cycle((n == 41), frame[n], sampled_tdo);

            cycle(1'b1, 1'b0, sampled_tdo); // Update-DR
            cycle(1'b0, 1'b0, sampled_tdo); // Run-Test/Idle
        end
    endtask

    // Capture and shift out the 42-bit response.
    task automatic read_response(output logic [41:0] frame);
        begin
            enter_shift_dr();

            for (integer n = 0; n < 42; n = n + 1) begin
                cycle((n == 41), 1'b0, sampled_tdo);
                frame[n] = sampled_tdo;
            end

            cycle(1'b1, 1'b0, sampled_tdo); // Update-DR
            cycle(1'b0, 1'b0, sampled_tdo); // Run-Test/Idle
        end
    endtask

    // Poll the bridge response until DONE is asserted.
    // Each poll performs one complete 42-bit response scan.
    task automatic wait_for_bridge_done(output logic [41:0] frame);
        integer attempts;
        begin
            attempts = 0;
            frame = '0;

            while ((frame[41] !== 1'b1) && (attempts < 30)) begin
                read_response(frame);
                attempts = attempts + 1;
            end

            if (frame[41] !== 1'b1)
                $fatal(1, "Timed out waiting for JTAG bridge response");
        end
    endtask

    // Read one MBIST register through the complete JTAG path.
    task automatic read_mbist_register(
        input logic [7:0] address,
        output logic [31:0] value
    );
        logic [41:0] response;
        begin
            command = {1'b1, 1'b0, address, 32'h0000_0000};
            submit_command(command);
	    wait_for_bridge_done(response);

            if (response[41] !== 1'b1)
                $fatal(1, "Register read at %h did not complete", address);

            if (response[40] !== 1'b0)
                $fatal(1, "Register read at %h returned ERROR", address);

	    if (response[7:0] !== 8'h00)
                $fatal(1, "Register read at %h returned nonzero reserved bits",
                       address);

            value = response[39:8];
        end
    endtask

    initial begin
        $display("JTAG-to-MBIST integration regression starting");
        tck = 1'b0;
        clk = 1'b0;
        register_write_count = 0;

        // Assert both resets.
        tck = 1'b0;
        trst_n = 1'b0;
        rst_n = 1'b0;

        repeat (4) cycle(1'b1, 1'b0, sampled_tdo);
        repeat (4) @(posedge clk);

        // Release resets.
        #1;
        trst_n = 1'b1;
        rst_n = 1'b1;

        cycle(1'b0, 1'b0, sampled_tdo); // Run-Test/Idle

        if (instruction !== 4'b0001)
            $fatal(1, "TAP reset instruction is not IDCODE");

        $display("PASS: TAP reset");

        // Select the MBIST USER data register.
        scan_ir(IR_MBIST);

        if (instruction !== IR_MBIST)
            $fatal(1, "MBIST instruction selection failed");

        $display("PASS: MBIST instruction selected");

        // Read CONFIG: VALID=1, WRITE=0, ADDRESS=0x14, DATA=0.
        command = {1'b1, 1'b0, REG_CONFIG, 32'h0000_0000};

        submit_command(command);

        $display("INFO: CONFIG read command submitted");

        // Allow request synchronization, register access, and
        // acknowledgement synchronization to complete.
        wait_for_bridge_done(received_response);

        if (received_response[41] !== 1'b1)
            $fatal(1, "Response DONE bit not set: %h",
                   received_response);

        if (received_response[40] !== 1'b0)
            $fatal(1, "CONFIG read returned ERROR: %h",
                   received_response);

        if (received_response[39:8] !== EXPECTED_CONFIG)
            $fatal(1, "CONFIG mismatch: expected %h got %h",
                   EXPECTED_CONFIG, received_response[39:8]);

        if (received_response[7:0] !== 8'h00)
            $fatal(1, "Response reserved bits are not zero");

        $display("PASS: CONFIG read through TAP, bridge, and MBIST");
        $display("      CONFIG = %h", received_response[39:8]);

        // A read-only JTAG scan must not cause any MBIST register write.
        if (register_write_count != 0)
            $fatal(1, "Unexpected MBIST register writes: %0d",
                   register_write_count);

        $display("PASS: No unintended MBIST register writes");

        // Start the actual March C- MBIST operation through JTAG.
        command = {1'b1, 1'b1, 8'h00, 32'h0000_0001};

        submit_command(command);
        wait_for_bridge_done(received_response);

        if (received_response[41] !== 1'b1)
            $fatal(1, "CONTROL write was not acknowledged");

        if (received_response[40] !== 1'b0)
            $fatal(1, "CONTROL write returned ERROR");

        $display("PASS: MBIST START command acknowledged through JTAG");

        // Allow the 16-word March C- sequence to finish.
        repeat (1000) @(posedge clk);

        // Read STATUS through the same JTAG/CDC path.
        command = {1'b1, 1'b0, 8'h04, 32'h0000_0000};

        submit_command(command);
        wait_for_bridge_done(received_response);

        if (received_response[41] !== 1'b1)
            $fatal(1, "STATUS read response DONE bit not set");

        if (received_response[40] !== 1'b0)
            $fatal(1, "STATUS read returned ERROR");

        if (received_response[39:8] !== 32'h0000_0002)
            $fatal(1, "Unexpected MBIST STATUS: expected 00000002 got %h",
                   received_response[39:8]);

        $display("PASS: March C- completed successfully through JTAG");
        $display("      STATUS = %h", received_response[39:8]);

        if (register_write_count != 1)
            $fatal(1, "Expected exactly one MBIST register write, got %0d",
                   register_write_count);

        $display("PASS: Exactly one MBIST START register write");

        // ------------------------------------------------------------
        // Second run: detect a stuck-at-1 fault through JTAG.
        // Address 3, data bit 0 is forced to logic 1.
        // ------------------------------------------------------------
        fault_enable = 1'b1;
        fault_addr = 4'd3;
        fault_mask = 32'h0000_0001;
        stuck_value = 32'h0000_0001;

        // Start MBIST through the JTAG USER register.
        command = {1'b1, 1'b1, REG_CONTROL, 32'h0000_0001};
        submit_command(command);

        wait_for_bridge_done(received_response);
        if (received_response[41] !== 1'b1 ||
            received_response[40] !== 1'b0)
            $fatal(1, "Fault-test START command failed: %h",
                   received_response);

        $display("PASS: Fault-test START command acknowledged through JTAG");

        // Allow March C- to detect the injected fault and finish.
        repeat (1000) @(posedge clk);

        // Verify failure status through JTAG.
        read_mbist_register(REG_STATUS, diagnostic_value);

        if (diagnostic_value !== 32'h0000_0006)
            $fatal(1, "Expected STATUS 00000006, got %h",
                   diagnostic_value);

        $display("PASS: MBIST reports DONE and FAIL through JTAG");

        // Verify the failing memory address.
        read_mbist_register(REG_FAILADR, diagnostic_value);

        if (diagnostic_value !== 32'h0000_0003)
            $fatal(1, "Expected FAILADR 00000003, got %h",
                   diagnostic_value);

        $display("PASS: FAILADR identifies address 3");

        // Verify the expected data at the point of failure.
        read_mbist_register(REG_EXPECTED, diagnostic_value);

        if (diagnostic_value !== 32'h0000_0000)
            $fatal(1, "Expected EXPECTED 00000000, got %h",
                   diagnostic_value);

        // Verify the observed data returned by the fault model.
        read_mbist_register(REG_OBSERVED, diagnostic_value);

        if (diagnostic_value !== 32'h0000_0001)
            $fatal(1, "Expected OBSERVED 00000001, got %h",
                   diagnostic_value);

        $display("PASS: Expected/observed data diagnostics match fault");
        $display("      EXPECTED = 00000000");
        $display("      OBSERVED = 00000001");

        if (register_write_count != 2)
            $fatal(1, "Expected exactly two START writes across both runs, got %0d",
                   register_write_count);

        $display("PASS: Exactly two MBIST START writes across both runs");

        $display("========================================");
        $display("JTAG MBIST INTEGRATION REGRESSION: PASS");
        $display("========================================");

        $finish;
    end

endmodule
