// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: IEEE 1149.1 JTAG TAP controller.
//
// Scope:
// - 16-state TAP controller
// - 4-bit instruction register
// - IDCODE, MBIST and BYPASS instructions
// - External user data-register interface
// - No boundary-scan EXTEST implementation

module jtag_tap #(
    parameter logic [31:0] IDCODE_VALUE = 32'h0000_0001
) (
    input  logic       tck,
    input  logic       trst_n,
    input  logic       tms,
    input  logic       tdi,
    output logic       tdo,

    // Selected instruction
    output logic [3:0] instruction,

    // External user data-register interface
    output logic       user_capture,
    output logic       user_shift,
    output logic       user_update,
    output logic       user_tdi,
    input  logic       user_tdo
);

    timeunit 1ns;
    timeprecision 1ps;
    localparam logic [3:0] IR_IDCODE = 4'b0001;
    localparam logic [3:0] IR_MBIST  = 4'b0010;
    localparam logic [3:0] IR_BYPASS = 4'b1111;

    typedef enum logic [3:0] {
        TEST_LOGIC_RESET = 4'd0,
        RUN_TEST_IDLE    = 4'd1,
        SELECT_DR_SCAN   = 4'd2,
        CAPTURE_DR       = 4'd3,
        SHIFT_DR         = 4'd4,
        EXIT1_DR          = 4'd5,
        PAUSE_DR          = 4'd6,
        EXIT2_DR          = 4'd7,
        UPDATE_DR         = 4'd8,
        SELECT_IR_SCAN    = 4'd9,
        CAPTURE_IR        = 4'd10,
        SHIFT_IR          = 4'd11,
        EXIT1_IR          = 4'd12,
        PAUSE_IR          = 4'd13,
        EXIT2_IR          = 4'd14,
        UPDATE_IR         = 4'd15
    } tap_state_t;

    tap_state_t state_q;

    logic [3:0]  ir_shift_q;
    logic [3:0]  ir_q;

    logic [31:0] idcode_shift_q;
    logic        bypass_q;

    logic        tdo_q;

    assign instruction = ir_q;
    assign user_tdi = tdi;
    assign tdo = tdo_q;

    // External user DR control signals.
    assign user_capture = (state_q == CAPTURE_DR) &&
                          (ir_q == IR_MBIST);

    assign user_shift = (state_q == SHIFT_DR) &&
                        (ir_q == IR_MBIST);

    assign user_update = (state_q == UPDATE_DR) &&
                         (ir_q == IR_MBIST);

    // TAP state transitions and internal register operations.
    always_ff @(posedge tck or negedge trst_n) begin
        if (!trst_n) begin
            state_q        <= TEST_LOGIC_RESET;
            ir_q           <= IR_IDCODE;
            ir_shift_q     <= 4'b0001;
            idcode_shift_q <= IDCODE_VALUE;
            bypass_q       <= 1'b0;
        end else begin

            // TAP state machine.
            case (state_q)
                TEST_LOGIC_RESET:
                    state_q <= tms ? TEST_LOGIC_RESET : RUN_TEST_IDLE;

                RUN_TEST_IDLE:
                    state_q <= tms ? SELECT_DR_SCAN : RUN_TEST_IDLE;

                SELECT_DR_SCAN:
                    state_q <= tms ? SELECT_IR_SCAN : CAPTURE_DR;

                CAPTURE_DR:
                    state_q <= tms ? EXIT1_DR : SHIFT_DR;

                SHIFT_DR:
                    state_q <= tms ? EXIT1_DR : SHIFT_DR;

                EXIT1_DR:
                    state_q <= tms ? UPDATE_DR : PAUSE_DR;

                PAUSE_DR:
                    state_q <= tms ? EXIT2_DR : PAUSE_DR;

                EXIT2_DR:
                    state_q <= tms ? UPDATE_DR : SHIFT_DR;

                UPDATE_DR:
                    state_q <= tms ? SELECT_DR_SCAN : RUN_TEST_IDLE;

                SELECT_IR_SCAN:
                    state_q <= tms ? TEST_LOGIC_RESET : CAPTURE_IR;

                CAPTURE_IR:
                    state_q <= tms ? EXIT1_IR : SHIFT_IR;

                SHIFT_IR:
                    state_q <= tms ? EXIT1_IR : SHIFT_IR;

                EXIT1_IR:
                    state_q <= tms ? UPDATE_IR : PAUSE_IR;

                PAUSE_IR:
                    state_q <= tms ? EXIT2_IR : PAUSE_IR;

                EXIT2_IR:
                    state_q <= tms ? UPDATE_IR : SHIFT_IR;

                UPDATE_IR:
                    state_q <= tms ? SELECT_DR_SCAN : RUN_TEST_IDLE;

                default:
                    state_q <= TEST_LOGIC_RESET;
            endcase

	    // Instruction register.
            // Entering Test-Logic-Reset through TMS selects IDCODE.
            if ((state_q == SELECT_IR_SCAN) && tms) begin
                ir_q       <= IR_IDCODE;
                ir_shift_q <= 4'b0001;
            end else if (state_q == CAPTURE_IR) begin
                ir_shift_q <= 4'b0001;
            end else if (state_q == SHIFT_IR) begin
                ir_shift_q <= {tdi, ir_shift_q[3:1]};
            end else if (state_q == UPDATE_IR) begin
                ir_q <= ir_shift_q;
            end

            // IDCODE and BYPASS data registers.
            if (state_q == CAPTURE_DR) begin
                if (ir_q == IR_IDCODE)
                    idcode_shift_q <= IDCODE_VALUE;
                else if (ir_q != IR_MBIST)
                    bypass_q <= 1'b0;
            end else if (state_q == SHIFT_DR) begin
                if (ir_q == IR_IDCODE)
                    idcode_shift_q <= {tdi, idcode_shift_q[31:1]};
                else if (ir_q != IR_MBIST)
                    bypass_q <= tdi;
            end
        end
    end

    // TDO changes on falling TCK, allowing the host to sample it
    // on the following rising edge.
    always_ff @(negedge tck or negedge trst_n) begin
        if (!trst_n) begin
            tdo_q <= 1'b0;
        end else begin
            if (state_q == SHIFT_IR) begin
                tdo_q <= ir_shift_q[0];
            end else if (state_q == SHIFT_DR) begin
                case (ir_q)
                    IR_IDCODE:
                        tdo_q <= idcode_shift_q[0];

                    IR_BYPASS:
                        tdo_q <= bypass_q;

                    IR_MBIST:
                        tdo_q <= user_tdo;

                    default:
                        tdo_q <= bypass_q;
                endcase
            end else begin
                tdo_q <= 1'b0;
            end
        end
    end

endmodule
