`timescale 1ns / 1ps
// Dual-port Spatial Weave memory: port A = CPU, port B = host
module q4_memory
  import q4_pkg::*;
(
  input  logic                  clk,
  input  logic                  rst_n,
  // CPU port
  input  logic [MEM_ADDR_W-1:0] cpu_addr_i,
  input  logic                  cpu_we_i,
  input  hmu_t                  cpu_wdata_i,
  output hmu_t                  cpu_rdata_o,
  // Instruction ROM/RAM (linear program store, separate from HMU weave)
  input  logic [MEM_ADDR_W-1:0] imem_addr_i,
  input  logic                  imem_we_i,
  input  triad_t                imem_wdata_i,
  output triad_t                imem_rdata_o,
  // Host port for HMU inspect/load
  input  logic [MEM_ADDR_W-1:0] host_addr_i,
  input  logic                  host_we_i,
  input  hmu_t                  host_wdata_i,
  output hmu_t                  host_rdata_o
);
  hmu_t   weave [0:MEM_DEPTH-1];
  triad_t imem  [0:MEM_DEPTH-1];

  integer i;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (i = 0; i < MEM_DEPTH; i++) begin
        weave[i] <= '0;
        imem[i]  <= '0;
      end
    end else begin
      if (cpu_we_i)  weave[cpu_addr_i]  <= cpu_wdata_i;
      if (host_we_i) weave[host_addr_i] <= host_wdata_i;
      if (imem_we_i) imem[imem_addr_i]  <= imem_wdata_i;
    end
  end

  assign cpu_rdata_o  = weave[cpu_addr_i];
  assign host_rdata_o = weave[host_addr_i];
  assign imem_rdata_o = imem[imem_addr_i];
endmodule
