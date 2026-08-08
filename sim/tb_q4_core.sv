`timescale 1ns / 1ps
// Behavioral sim of Q4 core running the demo triad program (no UART)
module tb_q4_core;
  import q4_pkg::*;

  logic clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  logic run, pause, step, semantic_mode;
  logic [MEM_ADDR_W-1:0] imem_addr;
  triad_t imem_rdata;
  logic [MEM_ADDR_W-1:0] mem_addr;
  logic mem_we;
  hmu_t mem_wdata, mem_rdata;

  stage_t stage;
  triad_t qir;
  logic [MEM_ADDR_W-1:0] qip;
  qsr_t qsr;
  q4_t qr0, qr1, qr2, qr3;
  logic lane_b, lane_t, lane_r, lane_c, halted, busy;

  triad_t rom [0:15];

  function automatic triad_t T(input q4_t a, input q4_t b, input q4_t c);
    return {a, b, c};
  endfunction

  initial begin
    rom[0] = T(Q4_B, Q4_B, Q4_B); // BBB
    rom[1] = T(Q4_B, Q4_B, Q4_C); // BBC
    rom[2] = T(Q4_B, Q4_T, Q4_T); // BTT
    rom[3] = T(Q4_C, Q4_B, Q4_B); // CBB
    rom[4] = T(Q4_C, Q4_B, Q4_C); // CBC
    rom[5] = T(Q4_T, Q4_C, Q4_R); // TCR
    rom[6] = T(Q4_B, Q4_R, Q4_C); // BRC
    rom[7] = T(Q4_T, Q4_B, Q4_B); // TBB
    for (int i = 8; i < 16; i++) rom[i] = '0;
  end

  assign imem_rdata = rom[imem_addr[3:0]];

  q4_memory u_mem (
    .clk(clk), .rst_n(rst_n),
    .cpu_addr_i(mem_addr), .cpu_we_i(mem_we), .cpu_wdata_i(mem_wdata), .cpu_rdata_o(mem_rdata),
    .imem_addr_i('0), .imem_we_i(1'b0), .imem_wdata_i('0), .imem_rdata_o(),
    .host_addr_i('0), .host_we_i(1'b0), .host_wdata_i('0), .host_rdata_o()
  );

  q4_core u_core (
    .clk(clk), .rst_n(rst_n),
    .run_i(run), .step_i(step), .pause_i(pause), .semantic_mode_i(semantic_mode),
    .imem_addr_o(imem_addr), .imem_rdata_i(imem_rdata),
    .mem_addr_o(mem_addr), .mem_we_o(mem_we), .mem_wdata_o(mem_wdata), .mem_rdata_i(mem_rdata),
    .stage_o(stage), .qir_o(qir), .qip_o(qip), .qsr_o(qsr),
    .qr0_o(qr0), .qr1_o(qr1), .qr2_o(qr2), .qr3_o(qr3),
    .lane_b_o(lane_b), .lane_t_o(lane_t), .lane_r_o(lane_r), .lane_c_o(lane_c),
    .halted_o(halted), .busy_o(busy)
  );

  initial begin
    run = 0; pause = 0; step = 0; semantic_mode = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (2) @(posedge clk);
    run = 1;
    wait (halted);
    repeat (5) @(posedge clk);
    $display("HALT at QIP=%0d QIR=%03h QR0=%b QR3=%b", qip, qir, qr0, qr3);
    if (!halted) $fatal(1, "Did not halt");
    $display("PASS: demo program reached HALT");
    $finish;
  end

  initial begin
    #200000;
    $fatal(1, "Timeout");
  end
endmodule
