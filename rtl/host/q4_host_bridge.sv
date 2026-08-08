`timescale 1ns / 1ps
// Host bridge UART protocol:
//   LOAD:  CMD_LOAD, count N, then N bytes (each byte = {a[1:0],b[1:0],c[1:0],2'b00})
//   RUN/PAUSE/RESET/STEP/REGS/MEM/DIAG/RESULT as in q4_pkg
module q4_host_bridge
  import q4_pkg::*;
(
  input  logic        clk,
  input  logic        rst_n,
  input  logic        rx_valid_i,
  input  logic [7:0]  rx_data_i,
  output logic        tx_wr_o,
  output logic [7:0]  tx_data_o,
  input  logic        tx_busy_i,
  output logic        run_o,
  output logic        pause_o,
  output logic        step_o,
  output logic        soft_reset_o,
  output logic        semantic_mode_o,
  output logic [MEM_ADDR_W-1:0] imem_addr_o,
  output logic                  imem_we_o,
  output triad_t                imem_wdata_o,
  input  stage_t      stage_i,
  input  triad_t      qir_i,
  input  logic [MEM_ADDR_W-1:0] qip_i,
  input  qsr_t        qsr_i,
  input  q4_t         qr0_i,
  input  q4_t         qr1_i,
  input  q4_t         qr2_i,
  input  q4_t         qr3_i,
  input  logic        halted_i,
  input  hmu_t        mem_rdata_i,
  output logic [MEM_ADDR_W-1:0] mem_addr_o
);
  typedef enum logic [2:0] {
    H_IDLE,
    H_LOAD_CNT,
    H_LOAD_DATA,
    H_TX
  } hstate_t;

  hstate_t state_r;
  logic [7:0] load_cnt_r, load_idx_r;
  logic [3:0] tx_idx_r, tx_len_r;
  logic [7:0] tx_buf_r [0:15];
  logic       run_r, pause_r, step_r, soft_reset_r, sem_r;

  assign run_o           = run_r;
  assign pause_o         = pause_r;
  assign step_o          = step_r;
  assign soft_reset_o    = soft_reset_r;
  assign semantic_mode_o = sem_r;

  function automatic logic [7:0] q4_byte(input q4_t s);
    return {4'b0, s};
  endfunction

  function automatic triad_t byte_to_triad(input logic [7:0] b);
    return {digit_to_q4(b[7:6]), digit_to_q4(b[5:4]), digit_to_q4(b[3:2])};
  endfunction

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_r      <= H_IDLE;
      load_cnt_r   <= '0;
      load_idx_r   <= '0;
      tx_idx_r     <= '0;
      tx_len_r     <= '0;
      tx_wr_o      <= 1'b0;
      tx_data_o    <= '0;
      run_r        <= 1'b0;
      pause_r      <= 1'b0;
      step_r       <= 1'b0;
      soft_reset_r <= 1'b0;
      sem_r        <= 1'b0;
      imem_we_o    <= 1'b0;
      imem_addr_o  <= '0;
      imem_wdata_o <= '0;
      mem_addr_o   <= '0;
    end else begin
      tx_wr_o      <= 1'b0;
      imem_we_o    <= 1'b0;
      step_r       <= 1'b0;
      soft_reset_r <= 1'b0;

      if (state_r == H_TX && !tx_busy_i) begin
        if (tx_idx_r < tx_len_r) begin
          tx_data_o <= tx_buf_r[tx_idx_r];
          tx_wr_o   <= 1'b1;
          tx_idx_r  <= tx_idx_r + 4'd1;
        end else begin
          state_r  <= H_IDLE;
          tx_idx_r <= '0;
        end
      end

      if (rx_valid_i) begin
        unique case (state_r)
          H_IDLE: begin
            unique case (rx_data_i)
              CMD_LOAD: state_r <= H_LOAD_CNT;
              CMD_RUN:  begin run_r <= 1'b1; pause_r <= 1'b0; end
              CMD_PAUSE: begin pause_r <= 1'b1; run_r <= 1'b0; end
              CMD_RESET: begin soft_reset_r <= 1'b1; run_r <= 1'b0; pause_r <= 1'b0; end
              CMD_STEP: begin step_r <= 1'b1; run_r <= 1'b0; pause_r <= 1'b0; end
              CMD_REGS: begin
                tx_buf_r[0] <= q4_byte(qr0_i);
                tx_buf_r[1] <= q4_byte(qr1_i);
                tx_buf_r[2] <= q4_byte(qr2_i);
                tx_buf_r[3] <= q4_byte(qr3_i);
                tx_buf_r[4] <= qir_i[11:4];
                tx_buf_r[5] <= {qir_i[3:0], 4'b0};
                tx_buf_r[6] <= qip_i;
                tx_buf_r[7] <= {qsr_i.valid, qsr_i.invalid, qsr_i.bridge_active, qsr_i.time_trace_active,
                                qsr_i.regeneration_active, qsr_i.context_locked, qsr_i.error, qsr_i.halt};
                tx_buf_r[8] <= {4'b0, stage_i};
                tx_len_r    <= 4'd9;
                tx_idx_r    <= '0;
                state_r     <= H_TX;
              end
              CMD_MEM: begin
                mem_addr_o  <= 8'd1;
                tx_buf_r[0] <= q4_byte(mem_rdata_i.b);
                tx_buf_r[1] <= q4_byte(mem_rdata_i.t);
                tx_buf_r[2] <= q4_byte(mem_rdata_i.r);
                tx_buf_r[3] <= q4_byte(mem_rdata_i.c);
                tx_buf_r[4] <= {6'b0, mem_rdata_i.br_bridge, mem_rdata_i.tc_bridge};
                tx_buf_r[5] <= {2'b0, mem_rdata_i.tag};
                tx_len_r    <= 4'd6;
                tx_idx_r    <= '0;
                state_r     <= H_TX;
              end
              CMD_DIAG: begin
                tx_buf_r[0] <= 8'hA5;
                tx_buf_r[1] <= {7'b0, halted_i};
                tx_buf_r[2] <= {4'b0, stage_i};
                tx_buf_r[3] <= qip_i;
                tx_len_r    <= 4'd4;
                tx_idx_r    <= '0;
                state_r     <= H_TX;
              end
              CMD_RESULT: begin
                tx_buf_r[0] <= q4_byte(qr3_i);
                tx_buf_r[1] <= {7'b0, halted_i};
                tx_len_r    <= 4'd2;
                tx_idx_r    <= '0;
                state_r     <= H_TX;
              end
              8'h10: sem_r <= 1'b0;
              8'h11: sem_r <= 1'b1;
              default: ;
            endcase
          end
          H_LOAD_CNT: begin
            load_cnt_r <= rx_data_i;
            load_idx_r <= '0;
            state_r    <= (rx_data_i == 8'd0) ? H_IDLE : H_LOAD_DATA;
          end
          H_LOAD_DATA: begin
            imem_addr_o  <= load_idx_r[MEM_ADDR_W-1:0];
            imem_wdata_o <= byte_to_triad(rx_data_i);
            imem_we_o    <= 1'b1;
            load_idx_r   <= load_idx_r + 8'd1;
            if (load_idx_r + 8'd1 >= load_cnt_r) state_r <= H_IDLE;
          end
          default: ;
        endcase
      end
    end
  end
endmodule
