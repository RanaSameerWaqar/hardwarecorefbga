`timescale 1ns / 1ps
module q4_decoder
  import q4_pkg::*;
(
  input  triad_t     triad_i,
  output opcode_t    opcode_o,
  output category_t  category_o,
  output logic       valid_o,
  output logic       lane_b_o,
  output logic       lane_t_o,
  output logic       lane_r_o,
  output logic       lane_c_o
);
  q4_t a, b, c;
  always_comb begin
    unpack_triad(triad_i, a, b, c);
    opcode_o   = OP_INVALID;
    category_o = CAT_UNKNOWN;
    valid_o    = 1'b0;
    lane_b_o   = 1'b0;
    lane_t_o   = 1'b0;
    lane_r_o   = 1'b0;
    lane_c_o   = 1'b0;

    if (q4_is_valid(a) && q4_is_valid(b) && q4_is_valid(c)) begin
      valid_o = 1'b1;
      unique case (triad_i)
        {Q4_B, Q4_B, Q4_B}: begin opcode_o = OP_BEGIN_PROGRAM; category_o = CAT_CONTROL; lane_b_o = 1'b1; end
        {Q4_T, Q4_B, Q4_B}: begin opcode_o = OP_END_RETURN;    category_o = CAT_CONTROL; lane_t_o = 1'b1; lane_b_o = 1'b1; end
        {Q4_B, Q4_B, Q4_C}: begin opcode_o = OP_CREATE_MEM;    category_o = CAT_MEMORY;  lane_b_o = 1'b1; lane_c_o = 1'b1; end
        {Q4_B, Q4_B, Q4_R}: begin opcode_o = OP_CREATE_PROC;   category_o = CAT_CONTROL; lane_b_o = 1'b1; lane_r_o = 1'b1; end
        {Q4_B, Q4_T, Q4_T}: begin opcode_o = OP_START_TRACE;   category_o = CAT_TIME;    lane_t_o = 1'b1; end
        {Q4_B, Q4_T, Q4_C}: begin opcode_o = OP_ATTACH_TS;     category_o = CAT_TIME;    lane_t_o = 1'b1; lane_c_o = 1'b1; end
        {Q4_B, Q4_C, Q4_C}: begin opcode_o = OP_CREATE_CONN;   category_o = CAT_CONTEXT; lane_c_o = 1'b1; end
        {Q4_B, Q4_R, Q4_C}: begin opcode_o = OP_GEN_OUTPUT;    category_o = CAT_CONTROL; lane_b_o = 1'b1; lane_r_o = 1'b1; lane_c_o = 1'b1; end
        {Q4_C, Q4_B, Q4_B}: begin opcode_o = OP_READ_MEM;      category_o = CAT_MEMORY;  lane_c_o = 1'b1; lane_b_o = 1'b1; end
        {Q4_C, Q4_B, Q4_C}: begin opcode_o = OP_COMPARE_CTX;   category_o = CAT_CONTEXT; lane_c_o = 1'b1; end
        {Q4_C, Q4_C, Q4_T}: begin opcode_o = OP_COMPARE_TIME;  category_o = CAT_TIME;    lane_c_o = 1'b1; lane_t_o = 1'b1; end
        {Q4_C, Q4_C, Q4_R}: begin opcode_o = OP_REVISE_CONN;   category_o = CAT_CONTEXT; lane_c_o = 1'b1; lane_r_o = 1'b1; end
        {Q4_C, Q4_C, Q4_C}: begin opcode_o = OP_LOCK_CTX;      category_o = CAT_CONTEXT; lane_c_o = 1'b1; end
        {Q4_T, Q4_T, Q4_C}: begin opcode_o = OP_TRACK_SEQ;     category_o = CAT_TIME;    lane_t_o = 1'b1; lane_c_o = 1'b1; end
        {Q4_T, Q4_C, Q4_R}: begin opcode_o = OP_TRANS_CTX_REG; category_o = CAT_BRIDGE;  lane_t_o = 1'b1; lane_c_o = 1'b1; lane_r_o = 1'b1; end
        {Q4_T, Q4_R, Q4_C}: begin opcode_o = OP_CREATE_BRANCH; category_o = CAT_CONTROL; lane_t_o = 1'b1; lane_r_o = 1'b1; lane_c_o = 1'b1; end
        {Q4_R, Q4_B, Q4_B}: begin opcode_o = OP_REPEAT_BEGIN;  category_o = CAT_REGEN;   lane_r_o = 1'b1; lane_b_o = 1'b1; end
        {Q4_R, Q4_B, Q4_C}: begin opcode_o = OP_REPAIR_NODE;   category_o = CAT_REGEN;   lane_r_o = 1'b1; end
        {Q4_R, Q4_C, Q4_C}: begin opcode_o = OP_REPAIR_CONN;   category_o = CAT_REGEN;   lane_r_o = 1'b1; lane_c_o = 1'b1; end
        {Q4_R, Q4_R, Q4_T}: begin opcode_o = OP_REC_TIME_LOOP; category_o = CAT_TIME;    lane_r_o = 1'b1; lane_t_o = 1'b1; end
        {Q4_R, Q4_R, Q4_R}: begin opcode_o = OP_REGENERATE;    category_o = CAT_REGEN;   lane_r_o = 1'b1; end
        {Q4_R, Q4_T, Q4_C}: begin opcode_o = OP_RESOLVE_CONF;  category_o = CAT_BRIDGE;  lane_r_o = 1'b1; lane_t_o = 1'b1; lane_c_o = 1'b1; end
        {Q4_R, Q4_C, Q4_B}: begin opcode_o = OP_RETURN_RESULT; category_o = CAT_CONTROL; lane_r_o = 1'b1; lane_c_o = 1'b1; lane_b_o = 1'b1; end
        {Q4_B, Q4_T, Q4_R}: begin opcode_o = OP_ADD_Q4;        category_o = CAT_ARITH;   lane_b_o = 1'b1; end
        {Q4_B, Q4_R, Q4_T}: begin opcode_o = OP_SUB_Q4;        category_o = CAT_ARITH;   lane_b_o = 1'b1; end
        {Q4_T, Q4_B, Q4_T}: begin opcode_o = OP_INC_Q4;        category_o = CAT_ARITH;   lane_t_o = 1'b1; end
        {Q4_T, Q4_B, Q4_R}: begin opcode_o = OP_DEC_Q4;        category_o = CAT_ARITH;   lane_t_o = 1'b1; end
        {Q4_C, Q4_T, Q4_C}: begin opcode_o = OP_COMPARE_Q4;    category_o = CAT_ARITH;   lane_c_o = 1'b1; end
        {Q4_B, Q4_R, Q4_B}: begin opcode_o = OP_BRIDGE_BR;     category_o = CAT_BRIDGE;  lane_b_o = 1'b1; lane_r_o = 1'b1; end
        {Q4_T, Q4_C, Q4_T}: begin opcode_o = OP_BRIDGE_TC;     category_o = CAT_BRIDGE;  lane_t_o = 1'b1; lane_c_o = 1'b1; end
        default: begin
          opcode_o   = OP_NOP;
          category_o = CAT_CONTROL;
        end
      endcase
    end
  end
endmodule
