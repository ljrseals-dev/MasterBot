`default_nettype none
// Envelope encryption. Placeholder crypto — MUST be replaced before deployment.
// Integration point for AES-128-GCM, ChaCha20-Poly1305, or your FIPS-validated core.
//
// *** SECRECY / CRYPTO CRITICAL ***
// This module is intentionally an insecure stub so the rest of the design
// elaborates and simulates. Real silicon must provide authenticated encryption
// with tag verification on the decrypt path. Do not ship this XOR body.
module mem_crypto #(
    parameter DATA_W = 64,
    parameter ID_W   = 32
)(
    input  wire                clk,
    input  wire                rst_n,
    input  wire [127:0]        key,          // per-tenant DEK (unwrapped by KMS)
    input  wire [ID_W-1:0]     entry_id,     // per-entry nonce seed
    input  wire                mode,         // 0=encrypt 1=decrypt
    input  wire                start,
    input  wire [DATA_W-1:0]   data_in,
    output reg  [DATA_W-1:0]   data_out,
    output reg                 valid,
    output reg                 busy
);
    // *** PLACEHOLDER — INSECURE — REPLACE ***
    // Real core: AES-128-GCM, tag verification required on decrypt.
    // Interface contract:
    //   start↑ → busy=1, valid=0
    //   ~10–30 cycles later → valid=1, data_out = f(data_in, key, entry_id, mode)
    //   busy=0
    reg [3:0] cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt <= 0; valid <= 0; busy <= 0; data_out <= 0;
        end else if (start) begin
            busy <= 1; valid <= 0; cnt <= 0;
        end else if (busy && cnt < 4'd8) begin
            cnt <= cnt + 1;
        end else if (busy) begin
            busy <= 0; valid <= 1;
            // Placeholder: XOR with key slice + entry_id. NOT SECURE.
            // mode is ignored in the stub; real GCM must use it for direction.
            data_out <= data_in ^ key[DATA_W-1:0] ^ {{(DATA_W-ID_W){1'b0}}, entry_id};
        end else begin
            valid <= 0;
        end
    end
endmodule
`default_nettype wire
