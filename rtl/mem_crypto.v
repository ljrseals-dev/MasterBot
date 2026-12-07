`default_nettype none
// mem_crypto: AES-128-GCM authenticated encryption for one DATA_W-bit entry.
//
// Nonce  : 96-bit = {(96-ID_W) zeros, entry_id}. A (key, entry_id) pair MUST NOT
//          encrypt two different plaintexts. The caller must rotate the DEK or use a
//          per-write counter folded into entry_id (see NOTE below).
// AAD    : none. Ciphertext length = DATA_W bits (DATA_W <= 128).
// Encrypt: mode=0. data_out = ciphertext, tag_out = 128-bit tag.
// Decrypt: mode=1. tag_in is checked; on mismatch auth_fail=1 and data_out is
//          forced to zero (plaintext is never released unauthenticated).
// Handshake (unchanged): start -> busy=1,valid=0 ... valid=1 (1 cycle), busy=0.
// Latency: about 36 cycles (three 12-cycle AES block operations: H, J0, keystream).
// Tag ports are optional to wire; unconnected tag_in on decrypt will fail auth.
//
// NOTE: not side-channel hardened. The S-box is computed combinationally
// (GF(2^8) inverse + affine), not a lookup table, and nothing is masked. Security review and
// side-channel hardening are required before deployment. The key is not stored
// beyond the operation; internal state is cleared when the operation finishes.
module mem_crypto #(
  parameter DATA_W = 64,
  parameter ID_W   = 32
)(
  input  wire                clk,
  input  wire                rst_n,
  input  wire [127:0]        key,
  input  wire [ID_W-1:0]     entry_id,
  input  wire                mode,        // 0=encrypt 1=decrypt
  input  wire                start,
  input  wire [DATA_W-1:0]   data_in,
  input  wire [127:0]        tag_in,      // expected tag (decrypt)
  output reg  [DATA_W-1:0]   data_out,
  output reg  [127:0]        tag_out,     // computed tag (encrypt)
  output reg                 valid,
  output reg                 busy,
  output reg                 auth_fail    // decrypt: tag mismatch (with valid)
);
  initial if (DATA_W < 1 || DATA_W > 128) begin
    $display("mem_crypto: DATA_W must be 1..128"); $finish;
  end

  // ---------------- AES helpers ----------------
  // S-box computed combinationally: GF(2^8) inverse (x^254) + affine transform.
  function [7:0] sbox(input [7:0] x);
    sbox = affine(pow254(x));   // pow254(0)=0 as required
  endfunction

  function [7:0] xtime(input [7:0] a);
    xtime = {a[6:0],1'b0} ^ (a[7] ? 8'h1b : 8'h00);
  endfunction

  function [7:0] gmul8(input [7:0] a, input [7:0] b);
    integer i; reg [7:0] p, aa;
    begin
      p = 0; aa = a;
      for (i=0;i<8;i=i+1) begin
        if (b[i]) p = p ^ aa;
        aa = xtime(aa);
      end
      gmul8 = p;
    end
  endfunction

  function [7:0] pow254(input [7:0] x);
    reg [7:0] x2,x4,x8,x16,x32,x64,x128,p;
    begin
      x2=gmul8(x,x); x4=gmul8(x2,x2); x8=gmul8(x4,x4); x16=gmul8(x8,x8);
      x32=gmul8(x16,x16); x64=gmul8(x32,x32); x128=gmul8(x64,x64);
      // 254 = 128+64+32+16+8+4+2
      p=gmul8(x128,x64); p=gmul8(p,x32); p=gmul8(p,x16);
      p=gmul8(p,x8); p=gmul8(p,x4); p=gmul8(p,x2);
      pow254 = p;
    end
  endfunction

  function [7:0] affine(input [7:0] b);
    affine = b ^ {b[3:0],b[7:4]} ^ {b[2:0],b[7:3]} ^ {b[1:0],b[7:2]} ^ {b[0],b[7:1]} ^ 8'h63;
  endfunction

  function [127:0] sub_shift(input [127:0] s);
    reg [7:0] b [0:15]; reg [7:0] o [0:15]; integer i;
    begin
      for (i=0;i<16;i=i+1) b[i] = s[127-8*i -: 8];       // b[0] = byte 0 (MSB)
      // state is column-major: byte index = 4*col + row
      for (i=0;i<16;i=i+1) o[i] = sbox(b[ (4*(((i/4)+(i%4))%4)) + (i%4) ]);
      for (i=0;i<16;i=i+1) sub_shift[127-8*i -: 8] = o[i];
    end
  endfunction

  function [31:0] mixcol(input [31:0] c);
    reg [7:0] a0,a1,a2,a3;
    begin
      a0=c[31:24]; a1=c[23:16]; a2=c[15:8]; a3=c[7:0];
      mixcol = { xtime(a0)^(xtime(a1)^a1)^a2^a3,
                 a0^xtime(a1)^(xtime(a2)^a2)^a3,
                 a0^a1^xtime(a2)^(xtime(a3)^a3),
                 (xtime(a0)^a0)^a1^a2^xtime(a3) };
    end
  endfunction

  function [127:0] mix_cols(input [127:0] s);
    mix_cols = {mixcol(s[127:96]),mixcol(s[95:64]),mixcol(s[63:32]),mixcol(s[31:0])};
  endfunction

  function [127:0] next_rk(input [127:0] k, input [7:0] rcon);
    reg [31:0] w0,w1,w2,w3,t;
    begin
      w0=k[127:96]; w1=k[95:64]; w2=k[63:32]; w3=k[31:0];
      t = {sbox(w3[23:16])^rcon, sbox(w3[15:8]), sbox(w3[7:0]), sbox(w3[31:24])};
      w0=w0^t; w1=w1^w0; w2=w2^w1; w3=w3^w2;
      next_rk={w0,w1,w2,w3};
    end
  endfunction

  // GF(2^128) multiply (GCM bit order)
  function [127:0] gf128(input [127:0] x, input [127:0] y);
    integer i; reg [127:0] z, v;
    begin
      z=0; v=y;
      for (i=0;i<128;i=i+1) begin
        if (x[127-i]) z = z ^ v;
        v = v[0] ? ((v>>1) ^ {8'he1,120'b0}) : (v>>1);
      end
      gf128 = z;
    end
  endfunction

  // ---------------- FSM ----------------
  localparam S_IDLE=0, S_H=1, S_J0=2, S_CTR=3, S_FIN=4;
  reg [2:0]   st;
  reg [3:0]   rnd;
  reg [127:0] rk, blk, H, EJ0;
  reg [127:0] key_r;
  reg [95:0]  nonce;
  reg         mode_r;
  reg [DATA_W-1:0] din_r;
  reg [127:0] tag_c;
  reg [DATA_W-1:0] dout_c;
  reg [127:0] lenblk;
  reg [127:0] ksw, ctw, g;
  reg [DATA_W-1:0] res;

  function [7:0] rcon(input [3:0] r);
    case (r) 4'd0:rcon=8'h01; 4'd1:rcon=8'h02; 4'd2:rcon=8'h04; 4'd3:rcon=8'h08;
             4'd4:rcon=8'h10; 4'd5:rcon=8'h20; 4'd6:rcon=8'h40; 4'd7:rcon=8'h80;
             4'd8:rcon=8'h1b; default:rcon=8'h36; endcase
  endfunction
  wire [127:0] rk_next = next_rk(rk, rcon(rnd));

  // One-block AES engine sub-FSM: aes_run
  reg         aes_go, aes_busy, aes_done, aes_scrub;
  reg [127:0] aes_in, aes_out;
  reg [3:0]   ar;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      aes_busy<=0; aes_done<=0; aes_out<=0; ar<=0; rk<=0; blk<=0; rnd<=0;
    end else begin
      aes_done <= 0;
      if (aes_scrub) begin
        aes_out<=0; blk<=0; rk<=0;
      end else if (aes_go && !aes_busy) begin
        aes_busy<=1; ar<=0; rk<=key_r; blk<=aes_in ^ key_r; rnd<=0;
      end else if (aes_busy) begin
        if (ar < 4'd9) begin
          blk <= mix_cols(sub_shift(blk)) ^ rk_next;
          rk  <= rk_next; rnd <= rnd + 1; ar <= ar + 1;
        end else begin
          aes_out  <= sub_shift(blk) ^ rk_next;     // final round, no MixColumns
          aes_busy <= 0; aes_done <= 1; rk <= 0;
        end
      end
    end
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      st<=S_IDLE; valid<=0; busy<=0; auth_fail<=0; data_out<=0; tag_out<=0;
      aes_go<=0; aes_scrub<=0; aes_in<=0; key_r<=0; nonce<=0; mode_r<=0; din_r<=0;
      H<=0; EJ0<=0; tag_c<=0; dout_c<=0; lenblk<=0;
    end else begin
      valid<=0; aes_go<=0; aes_scrub<=0;
      case (st)
        S_IDLE: if (start) begin
          busy<=1; auth_fail<=0; data_out<=0; tag_out<=0;
          key_r<=key; mode_r<=mode; din_r<=data_in;
          nonce <= {{(96-ID_W){1'b0}}, entry_id};
          aes_in<=128'b0; aes_go<=1; st<=S_H;               // H = E_K(0)
        end
        S_H: if (aes_done) begin
          H<=aes_out;
          aes_in<={nonce,32'd1}; aes_go<=1; st<=S_J0;       // E_K(J0)
        end
        S_J0: if (aes_done) begin
          EJ0<=aes_out;
          aes_in<={nonce,32'd2}; aes_go<=1; st<=S_CTR;      // keystream block (ctr=2)
        end
        S_CTR: if (aes_done) begin
          ksw = aes_out;
          res = din_r ^ ksw[127 -: DATA_W];
          // ciphertext used in GHASH: encrypt -> res, decrypt -> din_r
          ctw = 128'b0;
          ctw[127 -: DATA_W] = mode_r ? din_r : res;
          lenblk = {64'd0, 64'd0 + DATA_W};                              // len(C) in bits, len(A)=0
          g = gf128(ctw, H);
          g = gf128(g ^ lenblk, H);
          tag_c <= g ^ EJ0;
          dout_c <= res;
          st <= S_FIN;
        end
        S_FIN: begin
          busy<=0; valid<=1; st<=S_IDLE;
          if (mode_r) begin
            // constant-time style compare, release plaintext only when authentic
            if ((tag_c ^ tag_in) == 128'b0) begin
              data_out<=dout_c; auth_fail<=0;
            end else begin
              data_out<={DATA_W{1'b0}}; auth_fail<=1;
            end
            tag_out<=128'b0;
          end else begin
            data_out<=dout_c; tag_out<=tag_c; auth_fail<=0;
          end
          // scrub secrets
          key_r<=0; H<=0; EJ0<=0; din_r<=0; tag_c<=0; dout_c<=0;
          aes_scrub <= 1;
        end
        default: st<=S_IDLE;
      endcase
    end
  end
endmodule
`default_nettype wire
