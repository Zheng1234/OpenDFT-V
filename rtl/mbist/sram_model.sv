// SPDX-License-Identifier: Apache-2.0
// Behavioral single-port synchronous-read SRAM with optional fault models.

module sram_model #(
    parameter int unsigned ADDR_WIDTH = 4,
    parameter int unsigned DATA_WIDTH = 32
) (
    input  logic                  clk,
    input  logic                  req,
    input  logic                  we,
    input  logic [ADDR_WIDTH-1:0] addr,
    input  logic [DATA_WIDTH-1:0] wdata,
    output logic [DATA_WIDTH-1:0] rdata,

    input  logic                  fault_enable,
    input  logic [ADDR_WIDTH-1:0] fault_addr,
    input  logic [DATA_WIDTH-1:0] fault_mask,
    input  logic [DATA_WIDTH-1:0] stuck_value,

    input  logic                  transition_fault_enable,
    input  logic [ADDR_WIDTH-1:0] transition_fault_addr,
    input  logic [DATA_WIDTH-1:0] transition_fault_mask,
    input  logic                  transition_fault_direction
);
    timeunit 1ns;
    timeprecision 1ps;

    localparam int unsigned DEPTH = 1 << ADDR_WIDTH;
    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    logic [DATA_WIDTH-1:0] old_word;
    logic [DATA_WIDTH-1:0] blocked_mask;

    always_comb begin
        old_word = mem[addr];

        if (transition_fault_direction)
            blocked_mask = transition_fault_mask &
                           old_word & ~wdata;
        else
            blocked_mask = transition_fault_mask &
                           ~old_word & wdata;
    end

    always_ff @(posedge clk) begin
        if (req) begin
            if (we) begin
                if (fault_enable && (addr == fault_addr)) begin
                    mem[addr] <= (wdata & ~fault_mask) |
                                 (stuck_value & fault_mask);
                end else if (transition_fault_enable &&
                             (addr == transition_fault_addr)) begin
                    // Retain old values for selected blocked transitions.
                    mem[addr] <= (wdata & ~blocked_mask) |
                                 (old_word & blocked_mask);
                end else begin
                    mem[addr] <= wdata;
                end
            end else begin
                if (fault_enable && (addr == fault_addr))
                    rdata <= (mem[addr] & ~fault_mask) |
                             (stuck_value & fault_mask);
                else
                    rdata <= mem[addr];
            end
        end
    end
endmodule
