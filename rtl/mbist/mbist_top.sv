// SPDX-License-Identifier: Apache-2.0
// OpenDFT-V: integrated MBIST controller and behavioral SRAM reference model.

module mbist_top #(
    parameter int unsigned ADDR_WIDTH = 4,
    parameter int unsigned DATA_WIDTH = 32
) (
    input  logic                  clk,
    input  logic                  rst_n,

    // Register interface
    input  logic                  reg_valid,
    input  logic                  reg_write,
    input  logic [7:0]            reg_addr,
    input  logic [31:0]           reg_wdata,
    output logic [31:0]           reg_rdata,
    output logic                 reg_ready,

    // Behavioral SRAM fault-injection controls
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

    logic                  mem_req;
    logic                  mem_we;
    logic [ADDR_WIDTH-1:0] mem_addr;
    logic [DATA_WIDTH-1:0] mem_wdata;
    logic [DATA_WIDTH-1:0] mem_rdata;

    mbist_controller #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) u_controller (
        .clk,
        .rst_n,
        .reg_valid,
        .reg_write,
        .reg_addr,
        .reg_wdata,
        .reg_rdata,
        .reg_ready,
        .mem_req,
        .mem_we,
        .mem_addr,
        .mem_wdata,
        .mem_rdata
    );

    sram_model #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) u_sram (
        .clk,
        .req(mem_req),
        .we(mem_we),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .rdata(mem_rdata),
        .fault_enable,
        .fault_addr,
        .fault_mask,
        .stuck_value,
        .transition_fault_enable,
        .transition_fault_addr,
        .transition_fault_mask,
        .transition_fault_direction
    );

endmodule
