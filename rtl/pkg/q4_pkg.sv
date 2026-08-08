`timescale 1ns / 1ps
// Q4 Quad-Logic package: one-hot BTRC encoding for Artix-7 FPGA prototype.
package q4_pkg;
  // One-hot Q4 cell (SOW): B=1000, T=0100, R=0010, C=0001
  typedef logic [3:0] q4_t;

  localparam q4_t Q4_B       = 4'b1000;
  localparam q4_t Q4_T       = 4'b0100;
  localparam q4_t Q4_R       = 4'b0010;
  localparam q4_t Q4_C       = 4'b0001;
  localparam q4_t Q4_INVALID = 4'b0000;

  // Packed triad instruction [MSB..LSB] = cell2, cell1, cell0
  typedef logic [11:0] triad_t;

  // Numeric Base4 digit 0..3
  typedef logic [1:0] q4_digit_t;

  // Nine-stage execution loop
  typedef enum logic [3:0] {
    ST_FETCH      = 4'd0,
    ST_VALIDATE   = 4'd1,
    ST_DECODE     = 4'd2,
    ST_CLASSIFY   = 4'd3,
    ST_EXECUTE    = 4'd4,
    ST_BRIDGE     = 4'd5,
    ST_REGENERATE = 4'd6,
    ST_COMMIT     = 4'd7,
    ST_ADVANCE    = 4'd8,
    ST_HALT       = 4'd9,
    ST_IDLE       = 4'd10
  } stage_t;

  typedef enum logic [2:0] {
    CAT_CONTROL   = 3'd0,
    CAT_MEMORY    = 3'd1,
    CAT_TIME      = 3'd2,
    CAT_ARITH     = 3'd3,
    CAT_BRIDGE    = 3'd4,
    CAT_CONTEXT   = 3'd5,
    CAT_REGEN     = 3'd6,
    CAT_UNKNOWN   = 3'd7
  } category_t;

  typedef enum logic [5:0] {
    OP_NOP            = 6'd0,
    OP_BEGIN_PROGRAM  = 6'd1,
    OP_END_RETURN     = 6'd2,
    OP_CREATE_MEM     = 6'd3,
    OP_CREATE_PROC    = 6'd4,
    OP_START_TRACE    = 6'd5,
    OP_ATTACH_TS      = 6'd6,
    OP_CREATE_CONN    = 6'd7,
    OP_GEN_OUTPUT     = 6'd8,
    OP_READ_MEM       = 6'd9,
    OP_COMPARE_CTX    = 6'd10,
    OP_COMPARE_TIME   = 6'd11,
    OP_REVISE_CONN    = 6'd12,
    OP_LOCK_CTX       = 6'd13,
    OP_TRACK_SEQ      = 6'd14,
    OP_TRANS_CTX_REG  = 6'd15,
    OP_CREATE_BRANCH  = 6'd16,
    OP_REPEAT_BEGIN   = 6'd17,
    OP_REPAIR_NODE    = 6'd18,
    OP_REPAIR_CONN    = 6'd19,
    OP_REC_TIME_LOOP  = 6'd20,
    OP_REGENERATE     = 6'd21,
    OP_RESOLVE_CONF   = 6'd22,
    OP_RETURN_RESULT  = 6'd23,
    OP_ADD_Q4         = 6'd24,
    OP_SUB_Q4         = 6'd25,
    OP_INC_Q4         = 6'd26,
    OP_DEC_Q4         = 6'd27,
    OP_COMPARE_Q4     = 6'd28,
    OP_BRIDGE_BR      = 6'd29,
    OP_BRIDGE_TC      = 6'd30,
    OP_HALT           = 6'd31,
    OP_INVALID        = 6'd63
  } opcode_t;

  // QSR status bits
  typedef struct packed {
    logic valid;
    logic invalid;
    logic bridge_active;
    logic time_trace_active;
    logic regeneration_active;
    logic context_locked;
    logic error;
    logic halt;
  } qsr_t;

  // Helical Memory Unit word in BRAM
  typedef struct packed {
    q4_t  b;
    q4_t  t;
    q4_t  r;
    q4_t  c;
    logic br_bridge;
    logic tc_bridge;
    logic [5:0] tag;
  } hmu_t;

  localparam int MEM_DEPTH  = 256;
  localparam int MEM_ADDR_W = 8;

  // Host command opcodes (UART byte protocol)
  localparam logic [7:0] CMD_NOP    = 8'h00;
  localparam logic [7:0] CMD_LOAD   = 8'h01;
  localparam logic [7:0] CMD_RUN    = 8'h02;
  localparam logic [7:0] CMD_PAUSE  = 8'h03;
  localparam logic [7:0] CMD_RESET  = 8'h04;
  localparam logic [7:0] CMD_STEP   = 8'h05;
  localparam logic [7:0] CMD_REGS   = 8'h06;
  localparam logic [7:0] CMD_MEM    = 8'h07;
  localparam logic [7:0] CMD_DIAG   = 8'h08;
  localparam logic [7:0] CMD_RESULT = 8'h09;

  // SOW voltage map (Phase-2 DAC targets), nominal mV
  localparam int VOLT_B_MV = 300;
  localparam int VOLT_T_MV = 1000;
  localparam int VOLT_R_MV = 1700;
  localparam int VOLT_C_MV = 2400;

  function automatic logic q4_is_valid(input q4_t s);
    return (s == Q4_B) || (s == Q4_T) || (s == Q4_R) || (s == Q4_C);
  endfunction

  function automatic q4_digit_t q4_to_digit(input q4_t s);
    unique case (s)
      Q4_B: return 2'd0;
      Q4_T: return 2'd1;
      Q4_R: return 2'd2;
      Q4_C: return 2'd3;
      default: return 2'd0;
    endcase
  endfunction

  function automatic q4_t digit_to_q4(input q4_digit_t d);
    unique case (d)
      2'd0: return Q4_B;
      2'd1: return Q4_T;
      2'd2: return Q4_R;
      2'd3: return Q4_C;
      default: return Q4_INVALID;
    endcase
  endfunction

  function automatic triad_t pack_triad(input q4_t a, input q4_t b, input q4_t c);
    return {a, b, c};
  endfunction

  function automatic void unpack_triad(input triad_t t, output q4_t a, output q4_t b, output q4_t c);
    a = t[11:8];
    b = t[7:4];
    c = t[3:0];
  endfunction

  function automatic logic [5:0] triad_index(input triad_t t);
    q4_t a, b, c;
    logic [5:0] ia, ib, ic;
    unpack_triad(t, a, b, c);
    ia = {4'b0, q4_to_digit(a)};
    ib = {4'b0, q4_to_digit(b)};
    ic = {4'b0, q4_to_digit(c)};
    return ic + (ib << 2) + (ia << 4);
  endfunction

endpackage
