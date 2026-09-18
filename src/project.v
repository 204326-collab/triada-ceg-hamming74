/*
 * Copyright (c) 2026 esauqch
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_esauqch_hamming74 (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // ui_in[3:0] : 4-bit data word to encode
  // ui_in[6:4] : bit position (1-7) to flip in the transmitted codeword,
  //              simulating a channel error; 0 = no error injected
  // ui_in[7]   : unused
  wire [3:0] data_in = ui_in[3:0];
  wire [2:0] err_pos = ui_in[6:4];

  // --- Encoder: Hamming(7,4) codeword, 1-indexed bit positions ---
  // position: 1=p1 2=p2 3=d1 4=p3 5=d2 6=d3 7=d4
  wire d1 = data_in[0];
  wire d2 = data_in[1];
  wire d3 = data_in[2];
  wire d4 = data_in[3];

  wire p1 = d1 ^ d2 ^ d4;  // covers positions 1,3,5,7
  wire p2 = d1 ^ d3 ^ d4;  // covers positions 2,3,6,7
  wire p3 = d2 ^ d3 ^ d4;  // covers positions 4,5,6,7

  wire [7:1] codeword_clean = {d4, d3, d2, p3, d1, p2, p1};

  // --- Channel: flip one bit of the codeword if err_pos != 0 ---
  wire [7:1] err_mask = (err_pos == 3'd0) ? 7'd0 : (7'd1 << (err_pos - 3'd1));
  wire [7:1] codeword_rx = codeword_clean ^ err_mask;

  // --- Decoder: syndrome + single-bit correction ---
  wire s1 = codeword_rx[1] ^ codeword_rx[3] ^ codeword_rx[5] ^ codeword_rx[7];
  wire s2 = codeword_rx[2] ^ codeword_rx[3] ^ codeword_rx[6] ^ codeword_rx[7];
  wire s3 = codeword_rx[4] ^ codeword_rx[5] ^ codeword_rx[6] ^ codeword_rx[7];
  wire [2:0] syndrome = {s3, s2, s1};

  wire [7:1] correction = (syndrome == 3'd0) ? 7'd0 : (7'd1 << (syndrome - 3'd1));
  wire [7:1] codeword_corrected = codeword_rx ^ correction;

  wire [3:0] data_out = {codeword_corrected[7], codeword_corrected[6],
                          codeword_corrected[5], codeword_corrected[3]};
  wire error_flag = |syndrome;

  // --- Register outputs on clk ---
  reg [3:0] data_out_r;
  reg       error_flag_r;
  reg [7:1] codeword_rx_r;

  always @(posedge clk) begin
    if (!rst_n) begin
      data_out_r    <= 4'd0;
      error_flag_r  <= 1'b0;
      codeword_rx_r <= 7'd0;
    end else begin
      data_out_r    <= data_out;
      error_flag_r  <= error_flag;
      codeword_rx_r <= codeword_rx;
    end
  end

  // uo_out[3:0] : corrected data output
  // uo_out[4]   : error flag (1 = single-bit error detected & corrected)
  // uo_out[7:5] : unused, tied low
  assign uo_out = {3'b000, error_flag_r, data_out_r};

  // uio_out[i] : transmitted/received codeword bit at Hamming position (i+1)
  assign uio_out = {1'b0, codeword_rx_r};
  assign uio_oe  = 8'hFF;

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, uio_in, 1'b0};

endmodule
