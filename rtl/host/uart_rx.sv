`timescale 1ns / 1ps
module uart_rx #(
  parameter int CLK_HZ = 100_000_000,
  parameter int BAUD   = 115200
) (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       rx_i,
  output logic       valid_o,
  output logic [7:0] data_o
);
  localparam int DIV = CLK_HZ / BAUD;
  logic        rx_sync0, rx_sync1, rx_prev;
  logic        busy_r;
  logic [15:0] div_r;
  logic [3:0]  bit_r;
  logic [7:0]  shift_r;
  logic        valid_r;
  logic [7:0]  data_r;

  assign valid_o = valid_r;
  assign data_o  = data_r;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rx_sync0 <= 1'b1;
      rx_sync1 <= 1'b1;
      rx_prev  <= 1'b1;
      busy_r   <= 1'b0;
      div_r    <= '0;
      bit_r    <= '0;
      shift_r  <= '0;
      valid_r  <= 1'b0;
      data_r   <= '0;
    end else begin
      rx_sync0 <= rx_i;
      rx_sync1 <= rx_sync0;
      rx_prev  <= rx_sync1;
      valid_r  <= 1'b0;

      if (!busy_r) begin
        if (rx_prev && !rx_sync1) begin
          busy_r <= 1'b1;
          div_r  <= DIV[15:0] / 16'd2; // wait to mid-start
          bit_r  <= '0;
        end
      end else if (div_r == DIV[15:0] - 16'd1) begin
        div_r <= '0;
        if (bit_r == 4'd0) begin
          // confirm start still low
          if (rx_sync1 != 1'b0) busy_r <= 1'b0;
          else bit_r <= 4'd1;
        end else if (bit_r >= 4'd1 && bit_r <= 4'd8) begin
          shift_r <= {rx_sync1, shift_r[7:1]};
          bit_r   <= bit_r + 4'd1;
        end else begin
          data_r  <= shift_r;
          valid_r <= 1'b1;
          busy_r  <= 1'b0;
          bit_r   <= '0;
        end
      end else begin
        div_r <= div_r + 16'd1;
      end
    end
  end
endmodule
