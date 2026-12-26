// SPDX-License-Identifier: Apache-2.0
// Behavioral single-port synchronous-read SRAM with optional stuck-at fault.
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
    input  logic [DATA_WIDTH-1:0] stuck_value
);
    localparam int unsigned DEPTH = 1 << ADDR_WIDTH;
    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    always_ff @(posedge clk) begin
        if (req) begin
            if (we) begin
                if (fault_enable && (addr == fault_addr))
                    mem[addr] <= (wdata & ~fault_mask) | (stuck_value & fault_mask);
                else
                    mem[addr] <= wdata;
            end else begin
                if (fault_enable && (addr == fault_addr))
                    rdata <= (mem[addr] & ~fault_mask) | (stuck_value & fault_mask);
                else
                    rdata <= mem[addr];
            end
        end
    end
endmodule
