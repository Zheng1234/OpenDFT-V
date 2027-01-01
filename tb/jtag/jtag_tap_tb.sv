// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: standalone JTAG TAP serial regression.

`timescale 1ns/1ps
module jtag_tap_tb;

    localparam logic [31:0] TEST_IDCODE = 32'h1495_11c3;

    logic tck = 1'b0;
    logic trst_n = 1'b0;
    logic tms = 1'b1;
    logic tdi = 1'b0;
    logic tdo;

    logic [3:0] instruction;
    logic user_capture;
    logic user_shift;
    logic user_update;
    logic user_tdi;
    logic user_tdo = 1'b0;

    logic sampled_tdo;
    logic [31:0] received_idcode;
    logic [3:0] received_ir;
    integer i;

    jtag_tap #(
        .IDCODE_VALUE(TEST_IDCODE)
    ) dut (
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

    // TDO changes on falling TCK and is sampled before the next rising edge.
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

            // Sample the bit prepared by the previous falling edge.
            #1;
            tdo_value = tdo;

            // Rising edge advances the TAP and shifts the selected register.
            #4;
            tck = 1'b1;

            #5;
            tck = 1'b0;
        end
    endtask

    // Navigate from Run-Test/Idle to Shift-IR.
    task automatic enter_shift_ir;
        begin
            cycle(1'b1, 1'b0, sampled_tdo); // Select-DR
            cycle(1'b1, 1'b0, sampled_tdo); // Select-IR
            cycle(1'b0, 1'b0, sampled_tdo); // Capture-IR
            cycle(1'b0, 1'b0, sampled_tdo); // Shift-IR
        end
    endtask

    // Shift a four-bit instruction, least-significant bit first.
    task automatic scan_ir(
        input logic [3:0] value
    );
        begin
            enter_shift_ir();

            for (integer n = 0; n < 4; n = n + 1) begin
                // Sample the final bit while transitioning to Exit1-IR.
                cycle((n == 3), value[n], sampled_tdo);
                received_ir[n] = sampled_tdo;
            end

            // Exit1-IR -> Update-IR -> Run-Test/Idle.
            cycle(1'b1, 1'b0, sampled_tdo);
            cycle(1'b0, 1'b0, sampled_tdo);

            if (instruction !== value)
                $fatal(1, "IR mismatch: expected %h got %h",
                       value, instruction);
        end
    endtask

    // Enter Shift-DR from Run-Test/Idle.
    task automatic enter_shift_dr;
        begin
            cycle(1'b1, 1'b0, sampled_tdo); // Select-DR
            cycle(1'b0, 1'b0, sampled_tdo); // Capture-DR
            cycle(1'b0, 1'b0, sampled_tdo); // Shift-DR
        end
    endtask

    initial begin
        $display("JTAG TAP regression starting");

        // Test reset.
        tck = 1'b0;
        trst_n = 1'b0;
        repeat (2) cycle(1'b1, 1'b0, sampled_tdo);
        #2;
        trst_n = 1'b1;

        cycle(1'b0, 1'b0, sampled_tdo); // Run-Test/Idle

        if (instruction !== 4'b0001)
            $fatal(1, "Reset instruction is not IDCODE");

        $display("PASS: TAP reset and default IDCODE instruction");

        // Read IDCODE.
        enter_shift_dr();

        received_idcode = '0;

        for (i = 0; i < 32; i = i + 1) begin
            // Sample the final bit while transitioning to Exit1-DR.
            cycle((i == 31), 1'b0, sampled_tdo);
            received_idcode[i] = sampled_tdo;
        end

        // Exit1-DR -> Update-DR -> Run-Test/Idle.
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b0, 1'b0, sampled_tdo);

        if (received_idcode !== TEST_IDCODE)
            $fatal(1, "IDCODE mismatch: expected %h got %h",
                   TEST_IDCODE, received_idcode);

        $display("PASS: IDCODE serial readback = %h", received_idcode);

        // Select MBIST instruction.
        scan_ir(4'b0010);

        if (instruction !== 4'b0010)
            $fatal(1, "MBIST instruction selection failed");

        $display("PASS: MBIST instruction selection");

        // Select BYPASS instruction.
        scan_ir(4'b1111);

        if (instruction !== 4'b1111)
            $fatal(1, "BYPASS instruction selection failed");

        $display("PASS: BYPASS instruction selection");

        // Verify one-bit BYPASS register.
        enter_shift_dr();

        // Capture-DR initializes BYPASS to zero.
        cycle(1'b0, 1'b0, sampled_tdo);

        // First shifted-out bit must be zero.
        if (sampled_tdo !== 1'b0)
            $fatal(1, "BYPASS initial value should be zero");

        // Shift in a one.
        cycle(1'b0, 1'b1, sampled_tdo);

        // The previous input bit must now appear at TDO.
        if (sampled_tdo !== 1'b0)
            $fatal(1, "BYPASS first shifted bit mismatch");

        cycle(1'b0, 1'b0, sampled_tdo);

        if (sampled_tdo !== 1'b1)
            $fatal(1, "BYPASS did not return shifted input");

        // Return to idle.
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b0, 1'b0, sampled_tdo);

        $display("PASS: BYPASS one-bit serial operation");

        // Unsupported instruction policy: select the one-bit BYPASS path.
        scan_ir(4'b0000);

        if (instruction !== 4'b0000)
            $fatal(1, "Unsupported instruction selection failed");

        enter_shift_dr();

        // Capture-DR initializes the fallback BYPASS register to zero.
        cycle(1'b0, 1'b0, sampled_tdo);

        if (sampled_tdo !== 1'b0)
            $fatal(1, "Unsupported instruction BYPASS initial value mismatch");

        cycle(1'b0, 1'b1, sampled_tdo);

        if (sampled_tdo !== 1'b0)
            $fatal(1, "Unsupported instruction BYPASS first bit mismatch");

        cycle(1'b0, 1'b0, sampled_tdo);

        if (sampled_tdo !== 1'b1)
            $fatal(1, "Unsupported instruction did not use BYPASS");

        $display("PASS: unsupported instruction selects BYPASS");

        // Pause-DR must preserve the BYPASS shift-register contents.
        // Return from the previous Shift-DR test to Run-Test/Idle.
        cycle(1'b1, 1'b0, sampled_tdo); // Exit1-DR
        cycle(1'b1, 1'b0, sampled_tdo); // Update-DR
        cycle(1'b0, 1'b0, sampled_tdo); // Run-Test/Idle

        scan_ir(4'b1111);
        enter_shift_dr();

        // Capture zero, then shift in one.
        cycle(1'b0, 1'b0, sampled_tdo);
        cycle(1'b0, 1'b1, sampled_tdo);

        // SHIFT_DR -> EXIT1_DR -> PAUSE_DR.
        cycle(1'b1, 1'b1, sampled_tdo); // Final SHIFT_DR edge retains one
        cycle(1'b0, 1'b0, sampled_tdo);

        // Remain paused for multiple TCK cycles.
        repeat (3) begin
            cycle(1'b0, 1'b0, sampled_tdo);
        end

        // PAUSE_DR -> EXIT2_DR -> SHIFT_DR.
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b0, 1'b0, sampled_tdo);

        // The retained one must still be present at TDO.
        cycle(1'b0, 1'b0, sampled_tdo);

        if (sampled_tdo !== 1'b1)
            $fatal(1, "BYPASS data was not retained through Pause-DR");

        // Leave Shift-DR through Update-DR and return to idle.
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b0, 1'b0, sampled_tdo);

        $display("PASS: Pause-DR and Exit2-DR resume");

        // Pause-IR must preserve the instruction shift register.
        scan_ir(4'b0010);

        // Shift the first two LSB-first bits of BYPASS (1, 1).
        enter_shift_ir();
        cycle(1'b0, 1'b1, sampled_tdo);
        cycle(1'b0, 1'b1, sampled_tdo);

        // SHIFT_IR -> EXIT1_IR -> PAUSE_IR.
        cycle(1'b1, 1'b1, sampled_tdo); // Final bit shifted before Pause-IR
        cycle(1'b0, 1'b0, sampled_tdo);

        // Remain paused without shifting.
        repeat (3)
            cycle(1'b0, 1'b0, sampled_tdo);

        // PAUSE_IR -> EXIT2_IR -> SHIFT_IR.
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b0, 1'b0, sampled_tdo);

        // Complete the remaining two bits of 1111.
        cycle(1'b0, 1'b1, sampled_tdo);
        cycle(1'b1, 1'b1, sampled_tdo);

        // Exit1-IR -> Update-IR -> Run-Test/Idle.
        cycle(1'b1, 1'b0, sampled_tdo);
        cycle(1'b0, 1'b0, sampled_tdo);

        if (instruction !== 4'b1111)
            $fatal(1, "IR shift register was not retained through Pause-IR");

        $display("PASS: Pause-IR and Exit2-IR resume");
              // TMS-driven Test-Logic-Reset must restore the default IDCODE.
        scan_ir(4'b0010);

        if (instruction !== 4'b0010)
            $fatal(1, "MBIST setup for TMS reset failed");

        repeat (5)
            cycle(1'b1, 1'b0, sampled_tdo);

        if (instruction !== 4'b0001)
            $fatal(1, "TMS reset did not restore IDCODE instruction");

        cycle(1'b0, 1'b0, sampled_tdo);

        $display("PASS: TMS-driven reset restores IDCODE");

        $display("==================================");
        $display("JTAG TAP REGRESSION: PASS");
        $display("==================================");

        $finish;
    end

endmodule
