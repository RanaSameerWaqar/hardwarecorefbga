`timescale 1ns / 1ps
// Q4 CPU core: 9-stage execution loop + register file + state lanes
module q4_core
  import q4_pkg::*;
(
  input  logic        clk,
  input  logic        rst_n,
  input  logic        run_i,       // continuous run
  input  logic        step_i,      // single instruction pulse
  input  logic        pause_i,
  input  logic        semantic_mode_i,
  // Instruction memory
  output logic [MEM_ADDR_W-1:0] imem_addr_o,
  input  triad_t                imem_rdata_i,
  // HMU memory
  output logic [MEM_ADDR_W-1:0] mem_addr_o,
  output logic                  mem_we_o,
  output hmu_t                  mem_wdata_o,
  input  hmu_t                  mem_rdata_i,
  // Debug / host snapshot
  output stage_t      stage_o,
  output triad_t      qir_o,
  output logic [MEM_ADDR_W-1:0] qip_o,
  output qsr_t        qsr_o,
  output q4_t         qr0_o,
  output q4_t         qr1_o,
  output q4_t         qr2_o,
  output q4_t         qr3_o,
  output logic        lane_b_o,
  output logic        lane_t_o,
  output logic        lane_r_o,
  output logic        lane_c_o,
  output logic        halted_o,
  output logic        busy_o
);
  stage_t stage_r, stage_n;
  triad_t qir_r;
  logic [MEM_ADDR_W-1:0] qip_r;
  qsr_t   qsr_r;
  q4_t    qr0_r, qr1_r, qr2_r, qr3_r;
  q4_t    qbr_r, qmr_r, qar_cell_r;
  logic   br_active_r, tc_active_r;
  logic   lane_b_r, lane_t_r, lane_r_r, lane_c_r;
  logic   step_pend_r, step_seen;
  logic   hmu_alloc_r;
  logic [MEM_ADDR_W-1:0] hmu_next_r;

  opcode_t   opcode_w;
  category_t category_w;
  logic      dec_valid;
  logic      lb, lt, lr, lc;

  q4_t alu_res;
  logic alu_carry, alu_eq, alu_lt, alu_valid;
  logic br_a, tc_a, did_br;
  q4_t  br_mapped;

  logic [MEM_ADDR_W-1:0] sag_addr;
  logic [7:0] sag_x, sag_y, sag_z;

  q4_decoder u_dec (
    .triad_i(qir_r),
    .opcode_o(opcode_w),
    .category_o(category_w),
    .valid_o(dec_valid),
    .lane_b_o(lb),
    .lane_t_o(lt),
    .lane_r_o(lr),
    .lane_c_o(lc)
  );

  q4_alu u_alu (
    .opcode_i(opcode_w),
    .semantic_mode_i(semantic_mode_i),
    .a_i(qr0_r),
    .b_i(qr1_r),
    .result_o(alu_res),
    .carry_o(alu_carry),
    .cmp_eq_o(alu_eq),
    .cmp_lt_o(alu_lt),
    .valid_o(alu_valid)
  );

  q4_bridge u_bridge (
    .opcode_i(opcode_w),
    .from_i(qr0_r),
    .to_i(qr1_r),
    .br_active_i(br_active_r),
    .tc_active_i(tc_active_r),
    .br_active_o(br_a),
    .tc_active_o(tc_a),
    .mapped_o(br_mapped),
    .did_bridge_o(did_br)
  );

  q4_spatial_addr u_sag (
    .seq_i(hmu_next_r),
    .strand_i(2'(q4_to_digit(qar_cell_r))),
    .layer_i(2'b00),
    .addr_o(sag_addr),
    .x_o(sag_x),
    .y_o(sag_y),
    .z_o(sag_z)
  );

  assign imem_addr_o = qip_r;
  assign stage_o  = stage_r;
  assign qir_o    = qir_r;
  assign qip_o    = qip_r;
  assign qsr_o    = qsr_r;
  assign qr0_o    = qr0_r;
  assign qr1_o    = qr1_r;
  assign qr2_o    = qr2_r;
  assign qr3_o    = qr3_r;
  assign lane_b_o = lane_b_r;
  assign lane_t_o = lane_t_r;
  assign lane_r_o = lane_r_r;
  assign lane_c_o = lane_c_r;
  assign halted_o = qsr_r.halt;
  assign busy_o   = (stage_r != ST_IDLE) && (stage_r != ST_HALT);

  // Edge detect step
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      step_pend_r <= 1'b0;
      step_seen   <= 1'b0;
    end else begin
      step_seen <= step_i;
      if (step_i && !step_seen) step_pend_r <= 1'b1;
      else if (stage_r == ST_FETCH && stage_n != ST_FETCH) step_pend_r <= 1'b0;
    end
  end

  // Stage register + datapath
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      stage_r      <= ST_IDLE;
      qir_r        <= '0;
      qip_r        <= '0;
      qsr_r        <= '0;
      qr0_r        <= Q4_B;
      qr1_r        <= Q4_B;
      qr2_r        <= Q4_B;
      qr3_r        <= Q4_B;
      qbr_r        <= Q4_B;
      qmr_r        <= Q4_B;
      qar_cell_r   <= Q4_B;
      br_active_r  <= 1'b0;
      tc_active_r  <= 1'b0;
      lane_b_r     <= 1'b0;
      lane_t_r     <= 1'b0;
      lane_r_r     <= 1'b0;
      lane_c_r     <= 1'b0;
      hmu_alloc_r  <= 1'b0;
      hmu_next_r   <= 8'd1;
      mem_we_o     <= 1'b0;
      mem_addr_o   <= '0;
      mem_wdata_o  <= '0;
    end else begin
      mem_we_o <= 1'b0;
      stage_r  <= stage_n;

      unique case (stage_r)
        ST_IDLE: begin
          if (!pause_i && (run_i || step_pend_r)) begin
            // stay; transition handled in stage_n
          end
        end
        ST_FETCH: begin
          qir_r <= imem_rdata_i;
          qsr_r.valid <= 1'b0;
          qsr_r.invalid <= 1'b0;
        end
        ST_VALIDATE: begin
          if (!(q4_is_valid(imem_rdata_i[11:8]) &&
                q4_is_valid(imem_rdata_i[7:4]) &&
                q4_is_valid(imem_rdata_i[3:0]))) begin
            // re-check from latched qir
          end
          if (!(q4_is_valid(qir_r[11:8]) && q4_is_valid(qir_r[7:4]) && q4_is_valid(qir_r[3:0]))) begin
            qsr_r.invalid <= 1'b1;
            qsr_r.error   <= 1'b1;
          end else begin
            qsr_r.valid <= 1'b1;
          end
        end
        ST_DECODE: begin
          // decoder is combinational on qir_r
        end
        ST_CLASSIFY: begin
          lane_b_r <= lb;
          lane_t_r <= lt;
          lane_r_r <= lr;
          lane_c_r <= lc;
          if (category_w == CAT_TIME) qsr_r.time_trace_active <= 1'b1;
          if (category_w == CAT_REGEN) qsr_r.regeneration_active <= 1'b1;
        end
        ST_EXECUTE: begin
          unique case (opcode_w)
            OP_BEGIN_PROGRAM: begin
              qr0_r <= Q4_B;
              qsr_r.halt <= 1'b0;
            end
            OP_END_RETURN: begin
              qsr_r.halt <= 1'b1;
            end
            OP_CREATE_MEM: begin
              hmu_alloc_r <= 1'b1;
              qar_cell_r  <= Q4_B;
            end
            OP_START_TRACE: begin
              qr2_r <= Q4_T;
              qsr_r.time_trace_active <= 1'b1;
            end
            OP_READ_MEM: begin
              qmr_r <= mem_rdata_i.b;
              qr3_r <= mem_rdata_i.c;
            end
            OP_COMPARE_CTX: begin
              qr1_r <= (qr0_r == qr3_r) ? Q4_C : Q4_T;
            end
            OP_GEN_OUTPUT: begin
              qr3_r <= qr0_r;
            end
            OP_LOCK_CTX: begin
              qsr_r.context_locked <= 1'b1;
            end
            OP_ADD_Q4, OP_SUB_Q4, OP_INC_Q4, OP_DEC_Q4, OP_COMPARE_Q4: begin
              qr0_r <= alu_res;
            end
            OP_TRANS_CTX_REG: begin
              qr0_r <= alu_res;
            end
            OP_REGENERATE, OP_REPAIR_NODE: begin
              qr0_r <= Q4_R;
              qsr_r.regeneration_active <= 1'b1;
            end
            OP_RETURN_RESULT: begin
              qr3_r <= qr0_r;
            end
            OP_REPEAT_BEGIN: begin
              qip_r <= '0; // will still advance later — override in ADVANCE
            end
            default: ;
          endcase
        end
        ST_BRIDGE: begin
          br_active_r <= br_a;
          tc_active_r <= tc_a;
          if (did_br) begin
            qbr_r <= br_mapped;
            qsr_r.bridge_active <= 1'b1;
          end
        end
        ST_REGENERATE: begin
          if (qsr_r.regeneration_active || opcode_w == OP_REGENERATE) begin
            // voltage-state restoration analogue: snap cell to nearest valid one-hot
            if (!q4_is_valid(qr0_r)) qr0_r <= Q4_B;
            if (!q4_is_valid(qr1_r)) qr1_r <= Q4_B;
          end
        end
        ST_COMMIT: begin
          if (opcode_w == OP_CREATE_MEM || hmu_alloc_r) begin
            mem_addr_o  <= sag_addr;
            mem_we_o    <= 1'b1;
            mem_wdata_o.b <= Q4_B;
            mem_wdata_o.t <= Q4_T;
            mem_wdata_o.r <= Q4_R;
            mem_wdata_o.c <= Q4_C;
            mem_wdata_o.br_bridge <= br_active_r;
            mem_wdata_o.tc_bridge <= tc_active_r;
            mem_wdata_o.tag <= 6'(hmu_next_r[5:0]);
            hmu_next_r  <= hmu_next_r + 8'd1;
            hmu_alloc_r <= 1'b0;
          end
        end
        ST_ADVANCE: begin
          if (opcode_w == OP_REPEAT_BEGIN) begin
            qip_r <= '0;
          end else if (!qsr_r.halt) begin
            qip_r <= qip_r + 1'b1;
          end
        end
        ST_HALT: begin
          qsr_r.halt <= 1'b1;
        end
        default: ;
      endcase
    end
  end

  // Next-stage combinational
  always_comb begin
    stage_n = stage_r;
    unique case (stage_r)
      ST_IDLE: begin
        if (!pause_i && (run_i || step_pend_r) && !qsr_r.halt)
          stage_n = ST_FETCH;
        else if (qsr_r.halt)
          stage_n = ST_HALT;
      end
      ST_FETCH:      stage_n = ST_VALIDATE;
      ST_VALIDATE: begin
        if (qsr_r.error || !(q4_is_valid(qir_r[11:8]) && q4_is_valid(qir_r[7:4]) && q4_is_valid(qir_r[3:0])))
          stage_n = ST_HALT;
        else
          stage_n = ST_DECODE;
      end
      ST_DECODE:     stage_n = ST_CLASSIFY;
      ST_CLASSIFY:   stage_n = ST_EXECUTE;
      ST_EXECUTE:    stage_n = ST_BRIDGE;
      ST_BRIDGE:     stage_n = ST_REGENERATE;
      ST_REGENERATE: stage_n = ST_COMMIT;
      ST_COMMIT:     stage_n = ST_ADVANCE;
      ST_ADVANCE: begin
        if (opcode_w == OP_END_RETURN || qsr_r.halt)
          stage_n = ST_HALT;
        else if (run_i && !pause_i)
          stage_n = ST_FETCH;
        else
          stage_n = ST_IDLE; // stepped one instruction
      end
      ST_HALT: stage_n = ST_HALT;
      default: stage_n = ST_IDLE;
    endcase
  end

endmodule
