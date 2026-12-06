`default_nettype none
module mem_bank #(
    parameter DATA_W   = 64,
    parameter DEPTH    = 64,
    parameter TENANT_W = 8,
    parameter TTL_W    = 16,
    parameter ID_W     = $clog2(DEPTH)
)(
    input  wire                  clk,
    input  wire                  rst_n,

    // Write port
    input  wire                  wr_en,
    input  wire [ID_W-1:0]       wr_addr,
    input  wire [DATA_W-1:0]     wr_data,
    input  wire [TENANT_W-1:0]   wr_tenant,
    input  wire [1:0]            wr_prov,      // 00=USER_STATED 01=USER_CONFIRMED
                                               // 10=SYSTEM_DERIVED 11=RESERVED
    input  wire [1:0]            wr_conf,
    input  wire [TTL_W-1:0]      wr_ttl,       // 0 = no expiry

    // Read port
    input  wire                  rd_en,
    input  wire [ID_W-1:0]       rd_addr,
    input  wire [TENANT_W-1:0]   rd_tenant,
    input  wire [TTL_W-1:0]      rd_now,       // current tick for TTL check
    output reg  [DATA_W-1:0]     rd_data,
    output reg  [1:0]            rd_prov,
    output reg  [1:0]            rd_conf,
    output reg                   rd_valid,

    // Delete port
    input  wire                  del_en,
    input  wire [ID_W-1:0]       del_addr,
    input  wire [TENANT_W-1:0]   del_tenant,

    // Erase-all-for-tenant (GDPR right-to-erasure primitive)
    input  wire                  wipe_en,
    input  wire [TENANT_W-1:0]   wipe_tenant
);
    // Storage
    reg [DATA_W-1:0]   d_mem    [0:DEPTH-1];
    reg [TENANT_W-1:0] t_mem    [0:DEPTH-1];
    reg [1:0]          p_mem    [0:DEPTH-1];
    reg [1:0]          c_mem    [0:DEPTH-1];
    reg [TTL_W-1:0]    x_mem    [0:DEPTH-1];
    reg                v_mem    [0:DEPTH-1];

    // Init
    integer i;
    initial for (i = 0; i < DEPTH; i = i + 1) begin
        d_mem[i] = 0; t_mem[i] = 0; p_mem[i] = 2'b11;
        c_mem[i] = 0; x_mem[i] = 0; v_mem[i] = 1'b0;
    end

    // Provenance gate: retrievable only if USER_STATED or USER_CONFIRMED
    wire prov_ok = (p_mem[rd_addr] == 2'b00) || (p_mem[rd_addr] == 2'b01);
    wire tenant_ok = (t_mem[rd_addr] == rd_tenant);
    wire ttl_ok  = (x_mem[rd_addr] == 0) || (x_mem[rd_addr] > rd_now);

    // Write / Delete / Wipe
    always @(posedge clk) begin
        if (wr_en) begin
            d_mem[wr_addr] <= wr_data;
            t_mem[wr_addr] <= wr_tenant;
            p_mem[wr_addr] <= wr_prov;
            c_mem[wr_addr] <= wr_conf;
            x_mem[wr_addr] <= wr_ttl;
            v_mem[wr_addr] <= 1'b1;
        end
        // Delete
        if (del_en && t_mem[del_addr] == del_tenant) begin
            v_mem[del_addr] <= 1'b0;
            d_mem[del_addr] <= {DATA_W{1'b0}};   // zeroize on delete
        end
        // Wipe all entries for a tenant (O(DEPTH) — fine for 64, needs FSM for large)
        if (wipe_en) begin
            for (i = 0; i < DEPTH; i = i + 1)
                if (t_mem[i] == wipe_tenant) begin
                    v_mem[i] <= 1'b0;
                    d_mem[i] <= {DATA_W{1'b0}};
                end
        end
    end

    // Read
    always @(posedge clk) begin
        rd_data  <= d_mem[rd_addr];
        rd_prov  <= p_mem[rd_addr];
        rd_conf  <= c_mem[rd_addr];
        rd_valid <= rd_en && v_mem[rd_addr] && prov_ok && tenant_ok && ttl_ok;
    end
endmodule
`default_nettype wire
