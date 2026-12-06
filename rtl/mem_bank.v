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
    input  wire                  wr_en,
    input  wire [ID_W-1:0]       wr_addr,
    input  wire [DATA_W-1:0]     wr_data,
    input  wire [TENANT_W-1:0]   wr_tenant,
    input  wire [1:0]            wr_prov,
    input  wire [1:0]            wr_conf,
    input  wire [TTL_W-1:0]      wr_ttl,
    input  wire                  rd_en,
    input  wire [ID_W-1:0]       rd_addr,
    input  wire [TENANT_W-1:0]   rd_tenant,
    input  wire [TTL_W-1:0]      rd_now,
    output reg  [DATA_W-1:0]     rd_data,
    output reg  [1:0]            rd_prov,
    output reg  [1:0]            rd_conf,
    output reg                   rd_valid,
    input  wire                  del_en,
    input  wire [ID_W-1:0]       del_addr,
    input  wire [TENANT_W-1:0]   del_tenant,
    input  wire                  wipe_en,
    input  wire [TENANT_W-1:0]   wipe_tenant
);
    reg [DATA_W-1:0]   d_mem [0:DEPTH-1];
    reg [TENANT_W-1:0] t_mem [0:DEPTH-1];
    reg [1:0]          p_mem [0:DEPTH-1];
    reg [1:0]          c_mem [0:DEPTH-1];
    reg [TTL_W-1:0]    x_mem [0:DEPTH-1];
    reg                v_mem [0:DEPTH-1];

    wire prov_ok = (p_mem[rd_addr] == 2'b00) || (p_mem[rd_addr] == 2'b01);
    wire tenant_ok = (t_mem[rd_addr] == rd_tenant);
    wire ttl_ok = (x_mem[rd_addr] == 0) || (x_mem[rd_addr] > rd_now);

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_data <= 0;
            rd_prov <= 0;
            rd_conf <= 0;
            rd_valid <= 0;
            for (i = 0; i < DEPTH; i = i + 1) begin
                d_mem[i] <= 0;
                t_mem[i] <= 0;
                p_mem[i] <= 2'b11;
                c_mem[i] <= 0;
                x_mem[i] <= 0;
                v_mem[i] <= 0;
            end
        end else begin
            rd_data <= 0;
            rd_prov <= 0;
            rd_conf <= 0;
            rd_valid <= 0;

            if (wr_en) begin
                d_mem[wr_addr] <= wr_data;
                t_mem[wr_addr] <= wr_tenant;
                p_mem[wr_addr] <= wr_prov;
                c_mem[wr_addr] <= wr_conf;
                x_mem[wr_addr] <= wr_ttl;
                v_mem[wr_addr] <= 1'b1;
            end

            if (del_en && t_mem[del_addr] == del_tenant) begin
                d_mem[del_addr] <= 0;
                t_mem[del_addr] <= 0;
                p_mem[del_addr] <= 2'b11;
                c_mem[del_addr] <= 0;
                x_mem[del_addr] <= 0;
                v_mem[del_addr] <= 0;
            end

            // One-cycle O(DEPTH) wipe is supported only for the demo depth
            // (64 entries). Larger implementations require an incremental FSM.
            if (wipe_en) begin
                for (i = 0; i < DEPTH; i = i + 1) begin
                    if (t_mem[i] == wipe_tenant) begin
                        d_mem[i] <= 0;
                        t_mem[i] <= 0;
                        p_mem[i] <= 2'b11;
                        c_mem[i] <= 0;
                        x_mem[i] <= 0;
                        v_mem[i] <= 0;
                    end
                end
            end

            if (rd_en) begin
                rd_data <= (v_mem[rd_addr] && prov_ok && tenant_ok && ttl_ok)
                           ? d_mem[rd_addr] : {DATA_W{1'b0}};
                rd_prov <= (v_mem[rd_addr] && prov_ok && tenant_ok && ttl_ok)
                           ? p_mem[rd_addr] : 2'b00;
                rd_conf <= (v_mem[rd_addr] && prov_ok && tenant_ok && ttl_ok)
                           ? c_mem[rd_addr] : 2'b00;
                rd_valid <= v_mem[rd_addr] && prov_ok && tenant_ok && ttl_ok;
            end
        end
    end
endmodule
`default_nettype wire
