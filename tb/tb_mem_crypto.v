`timescale 1ns/1ps
// Self-checking testbench for mem_crypto (AES-128-GCM).
// Vector: NIST GCM Test Case 2 (K=0, IV=0, P=0^128, no AAD), with entry_id = 0
// so nonce = 96'h0. Expected C/T below.
// Vectors: NIST GCM TC2 plus Python reference-model values for the rest.
// Run: iverilog -g2005 -o tb rtl/mem_crypto.v tb_mem_crypto.v && vvp tb
module tb_mem_crypto;
  localparam DW = 128;
  reg clk = 0, rst_n = 0;
  reg [127:0] key = 128'h0;
  reg [31:0]  entry_id = 32'h0;
  reg         mode = 0, start = 0;
  reg [DW-1:0] data_in = 0;
  reg [127:0] tag_in = 0;
  wire [DW-1:0] data_out;
  wire [127:0] tag_out;
  wire valid, busy, auth_fail;
  integer errors = 0;

  localparam [127:0] EXP_C = 128'h0388dace60b6a392f328c2b971b2fe78;
  localparam [127:0] EXP_T = 128'hab6e47d42cec13bdf53a67b21257bddf;

  mem_crypto #(.DATA_W(DW), .ID_W(32)) dut (
    .clk(clk), .rst_n(rst_n), .key(key), .entry_id(entry_id),
    .mode(mode), .start(start), .data_in(data_in), .tag_in(tag_in),
    .data_out(data_out), .tag_out(tag_out),
    .valid(valid), .busy(busy), .auth_fail(auth_fail)
  );

  always #5 clk = ~clk;

  // 64-bit instance: key=0, nonce=0, P=0123456789ABCDEF (expected values from
  // the Python reference model, not a NIST vector)
  reg  [31:0] id64 = 0; reg m64 = 0, s64 = 0; reg [63:0] d64 = 0; reg [127:0] t64 = 0;
  wire [63:0] o64; wire [127:0] to64; wire v64, b64, af64;
  mem_crypto #(.DATA_W(64), .ID_W(32)) dut64 (
    .clk(clk), .rst_n(rst_n), .key(128'h0), .entry_id(id64), .mode(m64),
    .start(s64), .data_in(d64), .tag_in(t64), .data_out(o64), .tag_out(to64),
    .valid(v64), .busy(b64), .auth_fail(af64));
  task run64(input m, input [63:0] din, input [127:0] tin);
    integer k;
    begin
      @(negedge clk); m64 = m; d64 = din; t64 = tin; s64 = 1;
      @(negedge clk); s64 = 0; k = 0;
      while (!v64 && k < 200) begin @(posedge clk); k = k + 1; end
      @(negedge clk);
    end
  endtask

  task run_op(input m, input [DW-1:0] din, input [127:0] tin);
    integer t;
    begin
      @(negedge clk);
      mode = m; data_in = din; tag_in = tin; start = 1;
      @(negedge clk);
      start = 0;
      t = 0;
      while (!valid && t < 200) begin @(posedge clk); t = t + 1; end
      if (!valid) begin errors = errors + 1; $display("FAIL: timeout"); end
      @(negedge clk);
    end
  endtask

  task check(input [255:0] name, input cond);
    begin
      if (cond) $display("PASS: %0s", name);
      else begin errors = errors + 1; $display("FAIL: %0s", name); end
    end
  endtask

  initial begin
    repeat (4) @(negedge clk);
    rst_n = 1;
    repeat (2) @(negedge clk);

    // 1) Encrypt
    run_op(0, 128'h0, 128'h0);
    check("encrypt ciphertext", data_out === EXP_C);
    check("encrypt tag",        tag_out  === EXP_T);
    check("encrypt no auth_fail", auth_fail === 1'b0);

    // 2) Decrypt with correct tag -> plaintext zero, auth ok
    run_op(1, EXP_C, EXP_T);
    check("decrypt plaintext", data_out === 128'h0);
    check("decrypt auth ok",   auth_fail === 1'b0);

    // 3) Tampered tag -> auth_fail, output zeroed
    run_op(1, EXP_C, EXP_T ^ 128'h1);
    check("tampered tag flagged", auth_fail === 1'b1);
    check("tampered output zeroed", data_out === 128'h0);

    // 4) Tampered ciphertext -> auth_fail
    run_op(1, EXP_C ^ 128'h1, EXP_T);
    check("tampered ciphertext flagged", auth_fail === 1'b1);

    // 5) Different entry_id (nonce) changes ciphertext
    entry_id = 32'h1;
    run_op(0, 128'h0, 128'h0);
    check("nonce change alters ciphertext", data_out !== EXP_C);
    entry_id = 32'h0;

    // 6) busy deasserted when idle
    check("idle busy low", busy === 1'b0);

    // 7) Round-trip with non-zero plaintext (vector from the Python reference model)
    run_op(0, 128'h0123456789ABCDEFFEDCBA9876543210, 128'h0);
    check("nonzero P ciphertext", data_out === 128'h02ab9fa9e91d6e7d0df4782107e6cc68);
    check("nonzero P tag",        tag_out  === 128'h79c4071f28ff9f132b2f01ecd8822662);
    run_op(1, 128'h02ab9fa9e91d6e7d0df4782107e6cc68, 128'h79c4071f28ff9f132b2f01ecd8822662);
    check("roundtrip recovers P", data_out === 128'h0123456789ABCDEFFEDCBA9876543210);
    check("roundtrip auth ok",    auth_fail === 1'b0);

    // 8) Reset then immediate op
    rst_n = 0; repeat (2) @(negedge clk); rst_n = 1;
    run_op(0, 128'h0, 128'h0);
    check("post-reset encrypt", data_out === EXP_C && tag_out === EXP_T);

    // 9) valid is a single-cycle pulse, busy falls with it
    check("valid pulse ended", valid === 1'b0);

    // 10) DATA_W=64 encrypt / decrypt / tamper
    run64(0, 64'h0123456789ABCDEF, 128'h0);
    check("64b ciphertext", o64 === 64'h02ab9fa9e91d6e7d);
    check("64b tag", to64 === 128'hdbd990c2c1ac45e54cc059fb4c6e9287);
    run64(1, 64'h02ab9fa9e91d6e7d, 128'hdbd990c2c1ac45e54cc059fb4c6e9287);
    check("64b decrypt", o64 === 64'h0123456789ABCDEF && af64 === 1'b0);
    run64(1, 64'h02ab9fa9e91d6e7d, 128'hdbd990c2c1ac45e54cc059fb4c6e9287 ^ 128'h1);
    check("64b tamper flagged", af64 === 1'b1 && o64 === 64'h0);

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end
endmodule
