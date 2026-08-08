`timescale 1ns / 1ps
// Flatten 3D Spatial Weave (x,y,z) into linear BRAM via bit-interleave (Hilbert-like)
module q4_spatial_addr
  import q4_pkg::*;
(
  input  logic [7:0] seq_i,       // instruction / HMU sequence index
  input  logic [1:0] strand_i,    // 0=B 1=T 2=R 3=C
  input  logic [1:0] layer_i,
  output logic [MEM_ADDR_W-1:0] addr_o,
  output logic [7:0] x_o,
  output logic [7:0] y_o,
  output logic [7:0] z_o
);
  // Simple coordinate map suitable for FPGA BRAM (full Hilbert curve can replace later)
  always_comb begin
    x_o = {6'b0, strand_i};
    y_o = {6'b0, layer_i};
    z_o = seq_i;
    // Interleave low bits of x,y,z into address
    addr_o = {
      z_o[4], y_o[1], x_o[1],
      z_o[3], y_o[0], x_o[0],
      z_o[2:0], strand_i[0]
    };
  end
endmodule
