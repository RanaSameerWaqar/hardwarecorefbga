`timescale 1ns / 1ps
// Digilent Arty A7-35T top-level for Q4 Four-State CPU prototype
module q4_arty_a7_top
  import q4_pkg::*;
(
  input  logic clk,       // 100 MHz
  input  logic ck_rst,    // active-low board reset (BTN0 / ck_rst)
  input  logic uart_rxd_out,
  output logic uart_txd_in,
  output logic [3:0] led
);
  logic rst_n;
  logic soft_reset;
  logic sys_rst_n;

  // Board reset is active-low on Arty ck_rst
  assign rst_n     = ck_rst;
  assign sys_rst_n = rst_n & ~soft_reset;

  logic       rx_valid;
  logic [7:0] rx_data;
  logic       tx_wr, tx_busy;
  logic [7:0] tx_data;

  logic run, pause, step, semantic_mode;
  logic [MEM_ADDR_W-1:0] host_imem_addr;
  logic                  host_imem_we;
  triad_t                host_imem_wdata;

  logic [MEM_ADDR_W-1:0] cpu_imem_addr;
  triad_t                imem_rdata;

  logic [MEM_ADDR_W-1:0] cpu_mem_addr, host_mem_addr;
  logic                  cpu_mem_we;
  hmu_t                  cpu_mem_wdata, cpu_mem_rdata, host_mem_rdata;

  stage_t stage;
  triad_t qir;
  logic [MEM_ADDR_W-1:0] qip;
  qsr_t qsr;
  q4_t qr0, qr1, qr2, qr3;
  logic lane_b, lane_t, lane_r, lane_c;
  logic halted, busy;

  uart_rx #(.CLK_HZ(100_000_000), .BAUD(115200)) u_rx (
    .clk(clk), .rst_n(rst_n), .rx_i(uart_rxd_out),
    .valid_o(rx_valid), .data_o(rx_data)
  );

  uart_tx #(.CLK_HZ(100_000_000), .BAUD(115200)) u_tx (
    .clk(clk), .rst_n(rst_n), .wr_i(tx_wr), .data_i(tx_data),
    .busy_o(tx_busy), .tx_o(uart_txd_in)
  );

  q4_host_bridge u_host (
    .clk(clk),
    .rst_n(rst_n),
    .rx_valid_i(rx_valid),
    .rx_data_i(rx_data),
    .tx_wr_o(tx_wr),
    .tx_data_o(tx_data),
    .tx_busy_i(tx_busy),
    .run_o(run),
    .pause_o(pause),
    .step_o(step),
    .soft_reset_o(soft_reset),
    .semantic_mode_o(semantic_mode),
    .imem_addr_o(host_imem_addr),
    .imem_we_o(host_imem_we),
    .imem_wdata_o(host_imem_wdata),
    .stage_i(stage),
    .qir_i(qir),
    .qip_i(qip),
    .qsr_i(qsr),
    .qr0_i(qr0),
    .qr1_i(qr1),
    .qr2_i(qr2),
    .qr3_i(qr3),
    .halted_i(halted),
    .mem_rdata_i(host_mem_rdata),
    .mem_addr_o(host_mem_addr)
  );

  q4_memory u_mem (
    .clk(clk),
    .rst_n(sys_rst_n),
    .cpu_addr_i(cpu_mem_addr),
    .cpu_we_i(cpu_mem_we),
    .cpu_wdata_i(cpu_mem_wdata),
    .cpu_rdata_o(cpu_mem_rdata),
    .imem_addr_i(host_imem_we ? host_imem_addr : cpu_imem_addr),
    .imem_we_i(host_imem_we),
    .imem_wdata_i(host_imem_wdata),
    .imem_rdata_o(imem_rdata),
    .host_addr_i(host_mem_addr),
    .host_we_i(1'b0),
    .host_wdata_i('0),
    .host_rdata_o(host_mem_rdata)
  );

  q4_core u_core (
    .clk(clk),
    .rst_n(sys_rst_n),
    .run_i(run),
    .step_i(step),
    .pause_i(pause),
    .semantic_mode_i(semantic_mode),
    .imem_addr_o(cpu_imem_addr),
    .imem_rdata_i(imem_rdata),
    .mem_addr_o(cpu_mem_addr),
    .mem_we_o(cpu_mem_we),
    .mem_wdata_o(cpu_mem_wdata),
    .mem_rdata_i(cpu_mem_rdata),
    .stage_o(stage),
    .qir_o(qir),
    .qip_o(qip),
    .qsr_o(qsr),
    .qr0_o(qr0),
    .qr1_o(qr1),
    .qr2_o(qr2),
    .qr3_o(qr3),
    .lane_b_o(lane_b),
    .lane_t_o(lane_t),
    .lane_r_o(lane_r),
    .lane_c_o(lane_c),
    .halted_o(halted),
    .busy_o(busy)
  );

  assign led = {halted, busy, lane_t, lane_b};
endmodule
