`timescale 1ns / 1ps
// Minimal UART TX (8N1)
module uart_tx #(
  parameter int CLK_HZ = 100_000_000,
  parameter int BAUD   = 115200
) (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       wr_i,
  input  logic [7:0] data_i,
  output logic       busy_o,
  output logic       tx_o
);
  localparam int DIV = CLK_HZ / BAUD;
  logic [15:0] div_r;
  logic [3:0]  bit_r;
  logic [9:0]  shift_r;
  logic        busy_r;

  assign busy_o = busy_r;
  assign tx_o   = busy_r ? shift_r[0] : 1'b1;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      div_r   <= '0;
      bit_r   <= '0;
      shift_r <= '1;
      busy_r  <= 1'b0;
    end else if (busy_r) begin
      if (div_r == DIV[15:0] - 16'd1) begin
        div_r   <= '0;
        shift_r <= {1'b1, shift_r[9:1]};
        if (bit_r == 4'd9) begin
          busy_r <= 1'b0;
          bit_r  <= '0;
        end else bit_r <= bit_r + 4'd1;
      end else div_r <= div_r + 16'd1;
    end else if (wr_i) begin
      shift_r <= {1'b1, data_i, 1'b0};
      busy_r  <= 1'b1;
      div_r   <= '0;
      bit_r   <= '0;
    end
  end
endmodule
