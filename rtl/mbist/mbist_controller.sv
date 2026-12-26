// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: vendor-neutral SRAM MBIST reference controller.
// One-cycle synchronous-read SRAM interface; see docs/mvp-spec.md.
module mbist_controller #(
    parameter int unsigned ADDR_WIDTH = 4,
    parameter int unsigned DATA_WIDTH = 32
) (
    input  logic                     clk,
    input  logic                     rst_n,

    // Simple 32-bit register interface. ready is permanently asserted.
    input  logic                     reg_valid,
    input  logic                     reg_write,
    input  logic [7:0]               reg_addr,
    input  logic [31:0]              reg_wdata,
    output logic [31:0]              reg_rdata,
    output logic                     reg_ready,

    // Single-port SRAM interface. Reads return data one clock after request.
    output logic                     mem_req,
    output logic                     mem_we,
    output logic [ADDR_WIDTH-1:0]    mem_addr,
    output logic [DATA_WIDTH-1:0]    mem_wdata,
    input  logic [DATA_WIDTH-1:0]    mem_rdata
);
    localparam logic [7:0] REG_CONTROL  = 8'h00;
    localparam logic [7:0] REG_STATUS   = 8'h04;
    localparam logic [7:0] REG_FAILADR  = 8'h08;
    localparam logic [7:0] REG_EXPECTED = 8'h0c;
    localparam logic [7:0] REG_OBSERVED = 8'h10;
    localparam logic [7:0] REG_CONFIG   = 8'h14;

    typedef enum logic [1:0] {ST_IDLE, ST_ISSUE, ST_CHECK, ST_DONE} state_t;
    state_t state_q;

    logic [2:0] phase_q; // 0..7: expanded directional March C- elements
    logic       op_q;    // 0 or 1 within an element
    logic [ADDR_WIDTH-1:0] addr_q;

    logic busy_q, done_q, fail_q, aborted_q;
    logic [ADDR_WIDTH-1:0] fail_addr_q;
    logic [DATA_WIDTH-1:0] expected_q, observed_q;
    logic is_read;
    logic [DATA_WIDTH-1:0] pattern;
    logic phase_descending;
    logic phase_last_op;

    // March C- sequence, expanded into directional phases:
    // 0: up   (w0)       1: down (w0)
    // 2: up   (r0,w1)    3: up   (r1,w0)
    // 4: down (r0,w1)    5: down (r1,w0)
    // 6: up   (r0)       7: down (r0)
    always_comb begin
        is_read = (phase_q >= 3'd2) && (phase_q <= 3'd7) && (op_q == 1'b0);
        case (phase_q)
            3'd2, 3'd4: pattern = '1; // write-one operation
            default:    pattern = '0; // write-zero operation or read-only phase
        endcase
        phase_descending = (phase_q == 3'd1) || (phase_q == 3'd4) ||
                           (phase_q == 3'd5) || (phase_q == 3'd7);
        phase_last_op = ((phase_q == 3'd0) || (phase_q == 3'd1) ||
                         (phase_q == 3'd6) || (phase_q == 3'd7)) ?
                        (op_q == 1'b0) : (op_q == 1'b1);
    end

    // SRAM command is asserted for the ISSUE cycle only.
    always_comb begin
        mem_req   = 1'b0;
        mem_we    = 1'b0;
        mem_addr  = addr_q;
        mem_wdata = pattern;
        if (state_q == ST_ISSUE) begin
            mem_req = 1'b1;
            mem_we  = !is_read;
        end
    end

    assign reg_ready = 1'b1;

    always_comb begin
        reg_rdata = 32'h0;
        unique case (reg_addr)
            REG_STATUS: begin
                reg_rdata[0] = busy_q;
                reg_rdata[1] = done_q;
                reg_rdata[2] = fail_q;
                reg_rdata[3] = aborted_q;
            end
            REG_FAILADR:  reg_rdata = {{(32-ADDR_WIDTH){1'b0}}, fail_addr_q};
            REG_EXPECTED: reg_rdata = expected_q;
            REG_OBSERVED: reg_rdata = observed_q;
            REG_CONFIG: begin
                reg_rdata[7:0]   = ADDR_WIDTH[7:0];
                reg_rdata[15:8]  = DATA_WIDTH[7:0];
                reg_rdata[31:16] = 16'h4d42; // ASCII "MB"
            end
            default: reg_rdata = 32'h0;
        endcase
    end

    // Advance to the next operation/address/element after a successful
    // write or read. Called only from the sequential process.
    task automatic advance_sequence;
        begin
            if (!phase_last_op) begin
                op_q <= 1'b1;
                state_q <= ST_ISSUE;
            end else begin
                op_q <= 1'b0;
                if ((!phase_descending && (addr_q == {ADDR_WIDTH{1'b1}})) ||
                    ( phase_descending && (addr_q == '0))) begin
                    if (phase_q == 3'd7) begin
                        state_q <= ST_DONE;
                        busy_q <= 1'b0;
                        done_q <= 1'b1;
                    end else begin
                        phase_q <= phase_q + 3'd1;
                        case (phase_q + 3'd1)
                            3'd1, 3'd4, 3'd5, 3'd7: addr_q <= {ADDR_WIDTH{1'b1}};
                            default:                addr_q <= '0;
                        endcase
                        state_q <= ST_ISSUE;
                    end
                end else begin
                    addr_q <= phase_descending ? (addr_q - 1'b1) : (addr_q + 1'b1);
                    state_q <= ST_ISSUE;
                end
            end
        end
    endtask

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q      <= ST_IDLE;
            phase_q      <= '0;
            op_q         <= 1'b0;
            addr_q       <= '0;
            busy_q       <= 1'b0;
            done_q       <= 1'b0;
            fail_q       <= 1'b0;
            aborted_q    <= 1'b0;
            fail_addr_q  <= '0;
            expected_q   <= '0;
            observed_q   <= '0;
        end else begin
            // Register writes. START and ABORT are write-one pulses.
            if (reg_valid && reg_write) begin
                if (reg_addr == REG_CONTROL) begin
                    if (reg_wdata[1] && busy_q) begin
                        state_q   <= ST_IDLE;
                        busy_q    <= 1'b0;
                        aborted_q <= 1'b1;
                    end else if (reg_wdata[0] && !busy_q) begin
                        state_q     <= ST_ISSUE;
                        phase_q     <= 3'd0;
                        op_q        <= 1'b0;
                        addr_q      <= '0;
                        busy_q      <= 1'b1;
                        done_q      <= 1'b0;
                        fail_q      <= 1'b0;
                        aborted_q   <= 1'b0;
                        fail_addr_q <= '0;
                        expected_q  <= '0;
                        observed_q  <= '0;
                    end
                end else if (reg_addr == REG_STATUS) begin
                    if (reg_wdata[1]) done_q    <= 1'b0;
                    if (reg_wdata[2]) fail_q    <= 1'b0;
                    if (reg_wdata[3]) aborted_q <= 1'b0;
                end
            end

            if (!(reg_valid && reg_write && (reg_addr == REG_CONTROL) &&
                  reg_wdata[1] && busy_q)) begin
            case (state_q)
                ST_IDLE: begin
                    // Wait for software START.
                end
                ST_ISSUE: begin
                    if (is_read)
                        state_q <= ST_CHECK;
                    else
                        advance_sequence();
                end
                ST_CHECK: begin
                    if (mem_rdata != ((phase_q == 3'd3 || phase_q == 3'd5) ?
                                      {DATA_WIDTH{1'b1}} : {DATA_WIDTH{1'b0}})) begin
                        fail_q      <= 1'b1;
                        busy_q      <= 1'b0;
                        state_q     <= ST_DONE;
                        fail_addr_q <= addr_q;
                        expected_q  <= (phase_q == 3'd3 || phase_q == 3'd5) ?
                                       {DATA_WIDTH{1'b1}} : {DATA_WIDTH{1'b0}};
                        observed_q  <= mem_rdata;
                    end else begin
                        advance_sequence();
                    end
                end
                ST_DONE: begin
                    // DONE/FAIL remain latched until a new START or W1C.
                end
                default: state_q <= ST_IDLE;
            endcase
            end
        end
    end
endmodule
