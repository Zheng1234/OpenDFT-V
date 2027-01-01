// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: JTAG USER-register to MBIST register bridge.
//
// Fixed 42-bit command frame, shifted LSB first:
//   [41]    VALID
//   [40]    WRITE
//   [39:32] ADDRESS
//   [31:0]  DATA
//
// Fixed 42-bit response frame, shifted LSB first:
//   [41]    DONE
//   [40]    ERROR
//   [39:8]  READ_DATA
//   [7:0]   RESERVED
//
// TCK and MBIST clk are independent clock domains. A toggle-based
// request/acknowledge handshake transfers commands and responses.
// The multi-bit command and response buses remain stable while their
// associated control toggles cross the clock boundary.

module jtag_mbist_bridge (
    // JTAG TCK domain
    input  logic        tck,
    input  logic        trst_n,
    input  logic        user_capture,
    input  logic        user_shift,
    input  logic        user_update,
    input  logic        user_tdi,
    output logic        user_tdo,

    // MBIST system-clock domain
    input  logic        clk,
    input  logic        rst_n,

    output logic        reg_valid,
    output logic        reg_write,
    output logic [7:0]  reg_addr,
    output logic [31:0] reg_wdata,
    input  logic [31:0] reg_rdata,
    input  logic        reg_ready
);

    timeunit 1ns;
    timeprecision 1ps;

    localparam int unsigned FRAME_WIDTH = 42;

    localparam logic [7:0] REG_CONTROL  = 8'h00;
    localparam logic [7:0] REG_STATUS   = 8'h04;
    localparam logic [7:0] REG_FAILADR  = 8'h08;
    localparam logic [7:0] REG_EXPECTED = 8'h0c;
    localparam logic [7:0] REG_OBSERVED = 8'h10;
    localparam logic [7:0] REG_CONFIG   = 8'h14;

    typedef enum logic [1:0] {
        SYS_IDLE,
        SYS_ISSUE,
        SYS_COMPLETE
    } sys_state_t;

    // ----------------------------------------------------------------
    // TCK-domain serial register and request handshake
    // ----------------------------------------------------------------

    logic [FRAME_WIDTH-1:0] shift_q;
    logic [FRAME_WIDTH-1:0] command_hold_q;
    logic [FRAME_WIDTH-1:0] response_hold_sys;

    logic req_toggle_tck;
    logic ack_sync1_tck;
    logic ack_sync2_tck;

    logic [FRAME_WIDTH-1:0] response_hold_tck;

    wire request_busy_tck = (req_toggle_tck != ack_sync2_tck);

    assign user_tdo = shift_q[0];

    always_ff @(posedge tck or negedge trst_n) begin
        if (!trst_n) begin
            shift_q          <= '0;
            command_hold_q   <= '0;
            req_toggle_tck   <= 1'b0;
            ack_sync1_tck    <= 1'b0;
            ack_sync2_tck    <= 1'b0;
            response_hold_tck <= '0;
        end else begin
            // Synchronize acknowledgement into the TCK domain.
            ack_sync1_tck <= ack_toggle_sys;
            ack_sync2_tck <= ack_sync1_tck;

            // The response bus is stable before its acknowledgement
            // toggle arrives. Sample it only after the handshake ends.
            if (!request_busy_tck)
                response_hold_tck <= response_hold_sys;

            if (user_capture) begin
                shift_q <= response_hold_tck;
            end else if (user_shift) begin
                shift_q <= {user_tdi, shift_q[FRAME_WIDTH-1:1]};
            end

            // Update-DR submits a command only when VALID is set and
            // no earlier command is outstanding.
            if (user_update &&
                shift_q[41] &&
                !request_busy_tck) begin
                command_hold_q <= shift_q;
                req_toggle_tck <= ~req_toggle_tck;

                // Invalidate the previous response while the new
                // command is outstanding.
                response_hold_tck[41] <= 1'b0;
            end
        end
    end

    // ----------------------------------------------------------------
    // System-clock-domain request synchronizer and command execution
    // ----------------------------------------------------------------

    logic req_sync1_sys;
    logic req_sync2_sys;
    logic ack_toggle_sys;

    logic [FRAME_WIDTH-1:0] command_sys_q;
    logic [FRAME_WIDTH-1:0] response_sys_q;

    sys_state_t sys_state_q;

    assign response_hold_sys = response_sys_q;

    function automatic logic address_supported(input logic [7:0] address);
        case (address)
            REG_CONTROL,
            REG_STATUS,
            REG_FAILADR,
            REG_EXPECTED,
            REG_OBSERVED,
            REG_CONFIG: address_supported = 1'b1;
            default:    address_supported = 1'b0;
        endcase
    endfunction

    function automatic logic write_supported(input logic [7:0] address);
        case (address)
            REG_CONTROL,
            REG_STATUS: write_supported = 1'b1;
            default:    write_supported = 1'b0;
        endcase
    endfunction

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            req_sync1_sys <= 1'b0;
            req_sync2_sys <= 1'b0;
            ack_toggle_sys <= 1'b0;

            command_sys_q <= '0;
            response_sys_q <= '0;

            sys_state_q <= SYS_IDLE;

            reg_valid <= 1'b0;
            reg_write <= 1'b0;
            reg_addr  <= '0;
            reg_wdata <= '0;
        end else begin
            // Synchronize request toggle into the system-clock domain.
            req_sync1_sys <= req_toggle_tck;
            req_sync2_sys <= req_sync1_sys;

            // Default to no register transaction. SYS_ISSUE raises
            // reg_valid for exactly one system-clock cycle.
            reg_valid <= 1'b0;

            case (sys_state_q)
                SYS_IDLE: begin
                    if (req_sync2_sys != ack_toggle_sys) begin
                        // The command bus has been stable since the
                        // request toggle was launched in the TCK domain.
                        command_sys_q <= command_hold_q;

                        reg_write <= command_hold_q[40];
                        reg_addr  <= command_hold_q[39:32];
                        reg_wdata <= command_hold_q[31:0];

                        sys_state_q <= SYS_ISSUE;
                    end
                end

                SYS_ISSUE: begin
                    // Drive register data from the system-domain copy.
                    reg_wdata <= command_sys_q[31:0];

                    if (command_sys_q[41]) begin
                        if (address_supported(command_sys_q[39:32]) &&
                            (!command_sys_q[40] ||
                             write_supported(command_sys_q[39:32]))) begin

                            if (reg_ready) begin
                                reg_valid <= 1'b1;

                                // reg_rdata is combinational from the
                                // address established in SYS_IDLE.
                                response_sys_q <= {
                                    1'b1,
                                    1'b0,
                                    command_sys_q[40] ? 32'h0 : reg_rdata,
                                    8'h00
                                };

                                sys_state_q <= SYS_COMPLETE;
                            end
                        end else begin
                            // Unsupported address or illegal write.
                            response_sys_q <= {
                                1'b1, 1'b1, 32'h0, 8'h00
                            };
                            sys_state_q <= SYS_COMPLETE;
                        end
                    end else begin
                        // Defensive handling: VALID should have been
                        // checked before the request was launched.
                        response_sys_q <= {
                            1'b1, 1'b1, 32'h0, 8'h00
                        };
                        sys_state_q <= SYS_COMPLETE;
                    end
                end

                SYS_COMPLETE: begin
                    // The MBIST controller sampled reg_valid on the
                    // preceding edge. Release the request and acknowledge.
                    reg_valid <= 1'b0;
                    ack_toggle_sys <= req_sync2_sys;
                    sys_state_q <= SYS_IDLE;
                end

                default: begin
                    sys_state_q <= SYS_IDLE;
                end
            endcase
        end
    end

endmodule
