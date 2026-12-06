`default_nettype none
// Protected-memory cryptography is intentionally unsupported.
// This module is a fail-closed compatibility stub, NOT encryption.
// The memory controller does not instantiate it or permit READ/WRITE until a
// reviewed AEAD implementation with nonce management and tag verification is
// integrated and independently validated.
module mem_crypto #(
    parameter DATA_W = 64,
    parameter ID_W   = 32
)(
    input  wire                clk,
    input  wire                rst_n,
    input  wire [127:0]        key,
    input  wire [ID_W-1:0]     entry_id,
    input  wire                mode,
    input  wire                start,
    input  wire [DATA_W-1:0]   data_in,
    output wire [DATA_W-1:0]   data_out,
    output wire                valid,
    output wire                busy
);
    assign data_out = {DATA_W{1'b0}};
    assign valid = 1'b0;
    assign busy = 1'b0;
endmodule
`default_nettype wire
