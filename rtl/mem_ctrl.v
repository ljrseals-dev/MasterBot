`default_nettype none
// Fail-closed memory controller.
//
// Protected READ/WRITE are deliberately unsupported until an authenticated
// encryption core, tag verification, nonce lifecycle, and independent review
// exist. DELETE/WIPE remain available for erasure of any legacy entries.
module mem_ctrl #(
    parameter DATA_W   = 64,
    parameter DEPTH    = 64,
    parameter TENANT_W = 8,
    parameter TTL_W    = 16
)(
    input  wire                  clk, rst_n,
    input  wire [127:0]          tenant_dek,
    input  wire                  cmd_valid,
    input  wire [1:0]            cmd,
    input  wire [$clog2(DEPTH)-1:0] cmd_addr,
    input  wire [DATA_W-1:0]     cmd_data,
    input  wire [1:0]            cmd_prov,
    input  wire [1:0]            cmd_conf,
    input  wire [TTL_W-1:0]      cmd_ttl,
    input  wire [TENANT_W-1:0]   cmd_tenant,
    input  wire [TTL_W-1:0]      now_tick,
    output reg                   rsp_valid,
    output reg  [DATA_W-1:0]     rsp_data,
    output reg  [1:0]            rsp_prov,
    output reg  [1:0]            rsp_conf,
    output reg                   rsp_error
);
    // Retained in the interface for integration compatibility. It is never
    // consumed while protected-memory operations are disabled.
    wire unused_inputs = ^{tenant_dek, cmd_data, cmd_prov, cmd_conf, cmd_ttl, now_tick};

    reg [1:0] cmd_latched;
    reg [$clog2(DEPTH)-1:0] addr_latched;
    reg [TENANT_W-1:0] tenant_latched;
    reg bank_del_en, bank_wipe_en;

    wire [DATA_W-1:0] unused_rd_data;
    wire [1:0] unused_rd_prov, unused_rd_conf;
    wire unused_rd_valid;

    mem_bank #(.DATA_W(DATA_W), .DEPTH(DEPTH),
               .TENANT_W(TENANT_W), .TTL_W(TTL_W)) u_bank (
        .clk(clk), .rst_n(rst_n),
        .wr_en(1'b0), .wr_addr({$clog2(DEPTH){1'b0}}),
        .wr_data({DATA_W{1'b0}}), .wr_tenant({TENANT_W{1'b0}}),
        .wr_prov(2'b00), .wr_conf(2'b00), .wr_ttl({TTL_W{1'b0}}),
        .rd_en(1'b0), .rd_addr(addr_latched), .rd_tenant(tenant_latched),
        .rd_now({TTL_W{1'b0}}), .rd_data(unused_rd_data),
        .rd_prov(unused_rd_prov), .rd_conf(unused_rd_conf),
        .rd_valid(unused_rd_valid),
        .del_en(bank_del_en), .del_addr(addr_latched),
        .del_tenant(tenant_latched),
        .wipe_en(bank_wipe_en), .wipe_tenant(tenant_latched)
    );

    localparam S_IDLE=2'd0, S_ERASE=2'd1, S_RESP=2'd2;
    reg [1:0] state;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            cmd_latched <= 2'd0;
            addr_latched <= 0;
            tenant_latched <= 0;
            bank_del_en <= 0;
            bank_wipe_en <= 0;
            rsp_valid <= 0;
            rsp_data <= 0;
            rsp_prov <= 0;
            rsp_conf <= 0;
            rsp_error <= 0;
        end else begin
            bank_del_en <= 0;
            bank_wipe_en <= 0;
            rsp_valid <= 0;

            case (state)
                S_IDLE: if (cmd_valid) begin
                    // Capture every command field before any multi-cycle work.
                    cmd_latched <= cmd;
                    addr_latched <= cmd_addr;
                    tenant_latched <= cmd_tenant;
                    rsp_data <= 0;
                    rsp_prov <= 0;
                    rsp_conf <= 0;
                    case (cmd)
                        2'd0, 2'd1: begin
                            // No plaintext writes or reads without AEAD.
                            rsp_error <= 1;
                            state <= S_RESP;
                        end
                        2'd2: begin
                            rsp_error <= 0;
                            bank_del_en <= 1;
                            state <= S_ERASE;
                        end
                        2'd3: begin
                            rsp_error <= 0;
                            bank_wipe_en <= 1;
                            state <= S_ERASE;
                        end
                        default: begin
                            rsp_error <= 1;
                            state <= S_RESP;
                        end
                    endcase
                end
                S_ERASE: begin
                    // Bank consumes the registered pulse and latched identity.
                    state <= S_RESP;
                end
                S_RESP: begin
                    rsp_valid <= 1;
                    state <= S_IDLE;
                end
                default: begin
                    state <= S_IDLE;
                    rsp_error <= 1;
                    rsp_data <= 0;
                    rsp_prov <= 0;
                    rsp_conf <= 0;
                end
            endcase
        end
    end
endmodule
`default_nettype wire
