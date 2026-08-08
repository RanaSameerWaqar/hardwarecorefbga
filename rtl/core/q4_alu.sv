`timescale 1ns / 1ps
module q4_alu
  import q4_pkg::*;
(
  input  opcode_t opcode_i,
  input  logic    semantic_mode_i,
  input  q4_t     a_i,
  input  q4_t     b_i,
  output q4_t     result_o,
  output logic    carry_o,
  output logic    cmp_eq_o,
  output logic    cmp_lt_o,
  output logic    valid_o
);
  q4_digit_t da, db, dsum;
  logic [2:0] sum3;

  always_comb begin
    result_o = Q4_INVALID;
    carry_o  = 1'b0;
    cmp_eq_o = 1'b0;
    cmp_lt_o = 1'b0;
    valid_o  = 1'b1;
    da   = q4_to_digit(a_i);
    db   = q4_to_digit(b_i);
    sum3 = {1'b0, da} + {1'b0, db};
    dsum = 2'd0;

    if (semantic_mode_i) begin
      unique case (opcode_i)
        OP_ADD_Q4, OP_TRANS_CTX_REG: begin
          if (a_i == Q4_T && b_i == Q4_R) result_o = Q4_R;
          else if (a_i == Q4_B && b_i == Q4_R) result_o = Q4_R;
          else if (a_i == Q4_T && b_i == Q4_C) result_o = Q4_C;
          else result_o = digit_to_q4(sum3[1:0]);
          carry_o = sum3[2];
        end
        OP_COMPARE_Q4, OP_COMPARE_CTX, OP_COMPARE_TIME: begin
          cmp_eq_o = (a_i == b_i);
          cmp_lt_o = (da < db);
          result_o = cmp_eq_o ? Q4_C : Q4_T;
        end
        OP_INC_Q4: begin
          dsum = da + 2'd1;
          result_o = digit_to_q4(dsum);
          carry_o = (da == 2'd3);
        end
        OP_DEC_Q4: begin
          result_o = digit_to_q4(da - 2'd1);
          carry_o = (da == 2'd0);
        end
        default: begin
          result_o = a_i;
          valid_o  = 1'b0;
        end
      endcase
    end else begin
      unique case (opcode_i)
        OP_ADD_Q4: begin
          result_o = digit_to_q4(sum3[1:0]);
          carry_o  = sum3[2];
        end
        OP_SUB_Q4: begin
          if (da >= db) begin
            result_o = digit_to_q4(da - db);
            carry_o  = 1'b0;
          end else begin
            result_o = digit_to_q4(da + 2'd4 - db);
            carry_o  = 1'b1;
          end
        end
        OP_INC_Q4: begin
          {carry_o, dsum} = {1'b0, da} + 3'd1;
          result_o = digit_to_q4(dsum);
        end
        OP_DEC_Q4: begin
          if (da == 2'd0) begin
            result_o = Q4_C;
            carry_o  = 1'b1;
          end else begin
            result_o = digit_to_q4(da - 2'd1);
            carry_o  = 1'b0;
          end
        end
        OP_COMPARE_Q4: begin
          cmp_eq_o = (da == db);
          cmp_lt_o = (da < db);
          result_o = cmp_eq_o ? Q4_B : (cmp_lt_o ? Q4_T : Q4_R);
        end
        default: begin
          result_o = a_i;
          valid_o  = 1'b0;
        end
      endcase
    end
  end
endmodule
