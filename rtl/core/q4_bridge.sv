`timescale 1ns / 1ps
module q4_bridge
  import q4_pkg::*;
(
  input  opcode_t opcode_i,
  input  q4_t     from_i,
  input  q4_t     to_i,
  input  logic    br_active_i,
  input  logic    tc_active_i,
  output logic    br_active_o,
  output logic    tc_active_o,
  output q4_t     mapped_o,
  output logic    did_bridge_o
);
  always_comb begin
    br_active_o  = br_active_i;
    tc_active_o  = tc_active_i;
    mapped_o     = from_i;
    did_bridge_o = 1'b0;

    unique case (opcode_i)
      OP_BRIDGE_BR, OP_CREATE_MEM, OP_REGENERATE, OP_REPAIR_NODE: begin
        br_active_o  = 1'b1;
        did_bridge_o = 1'b1;
        mapped_o = (from_i == Q4_B) ? Q4_R : ((from_i == Q4_R) ? Q4_B : from_i);
      end
      OP_BRIDGE_TC, OP_ATTACH_TS, OP_TRANS_CTX_REG, OP_COMPARE_TIME: begin
        tc_active_o  = 1'b1;
        did_bridge_o = 1'b1;
        mapped_o = (from_i == Q4_T) ? Q4_C : ((from_i == Q4_C) ? Q4_T : from_i);
      end
      OP_RESOLVE_CONF: begin
        br_active_o  = 1'b1;
        tc_active_o  = 1'b1;
        did_bridge_o = 1'b1;
        mapped_o     = to_i;
      end
      default: begin
        mapped_o = from_i;
      end
    endcase
  end
endmodule
