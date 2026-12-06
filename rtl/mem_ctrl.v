`default_nettype none
module mem_ctrl #(
    parameter DATA_W   = 64,
    parameter DEPTH    = 64,
    parameter TENANT_W = 8,
    parameter TTL_W    = 16
)(
    input  wire                  clk, rst_n,
    input  wire [127:0]          tenant_dek,

    // Command interface (from chat UI or /memory handler)
    input  wire                  cmd_valid,
    input  wire [1:0]            cmd,         // 0=WRITE 1=READ 2=DELETE 3=WIPE
    input  wire [$clog2(DEPTH)-1:0] cmd_addr,
    input  wire [DATA_W-1:0]     cmd_data,
    input  wire [1:0]            cmd_prov,
    input  wire [1:0]            cmd_conf,
    input  wire [TTL_W-1:0]      cmd_ttl,
    input  wire [TENANT_W-1:0]   cmd_tenant,
    input  wire [TTL_W-1:0]      now_tick,

    // Response
    output reg                   rsp_valid,
    output reg  [DATA_W-1:0]     rsp_data,
    output reg  [1:0]            rsp_prov,
    output reg  [1:0]            rsp_conf,
    output reg                   rsp_error
);
    // Crypto interface
    wire                  crypto_valid, crypto_busy;
    wire [DATA_W-1:0]     crypto_out;
    reg                   crypto_start;
    reg                   crypto_mode;

    mem_crypto #(.DATA_W(DATA_W), .ID_W(32)) u_crypto (
        .clk(clk), .rst_n(rst_n),
        .key(tenant_dek), .entry_id({{(32-$clog2(DEPTH)){1'b0}}, cmd_addr}),
        .mode(crypto_mode), .start(crypto_start),
        .data_in(cmd_data), .data_out(crypto_out),
        .valid(crypto_valid), .busy(crypto_busy)
    );

    // Bank interface
    reg                       bank_wr_en;
    reg  [$clog2(DEPTH)-1:0]  bank_wr_addr;
    reg  [DATA_W-1:0]         bank_wr_data;
    reg                       bank_rd_en;
    reg                       bank_del_en;
    reg                       bank_wipe_en;
    wire [DATA_W-1:0]         bank_rd_data;
    wire [1:0]                bank_rd_prov, bank_rd_conf;
    wire                      bank_rd_valid;

    mem_bank #(.DATA_W(DATA_W), .DEPTH(DEPTH),
               .TENANT_W(TENANT_W), .TTL_W(TTL_W)) u_bank (
        .clk(clk), .rst_n(rst_n),
        .wr_en(bank_wr_en), .wr_addr(bank_wr_addr), .wr_data(bank_wr_data),
        .wr_tenant(cmd_tenant), .wr_prov(cmd_prov), .wr_conf(cmd_conf),
        .wr_ttl(cmd_ttl),
        .rd_en(bank_rd_en), .rd_addr(cmd_addr), .rd_tenant(cmd_tenant),
        .rd_now(now_tick),
        .rd_data(bank_rd_data), .rd_prov(bank_rd_prov), .rd_conf(bank_rd_conf),
        .rd_valid(bank_rd_valid),
        .del_en(bank_del_en), .del_addr(cmd_addr), .del_tenant(cmd_tenant),
        .wipe_en(bank_wipe_en), .wipe_tenant(cmd_tenant)
    );

    // FSM
    // S_READ0: assert rd_en; S_READ1: sample registered bank response
    localparam S_IDLE=0, S_CRYPT=1, S_COMMIT=2, S_READ0=3, S_READ1=4, S_RESP=5;
    reg [2:0] state;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            crypto_start <= 0; bank_wr_en <= 0; bank_rd_en <= 0;
            bank_del_en <= 0; bank_wipe_en <= 0; rsp_valid <= 0; rsp_error <= 0;
            bank_wr_addr <= 0; bank_wr_data <= 0;
            rsp_data <= 0; rsp_prov <= 0; rsp_conf <= 0;
        end else begin
            crypto_start <= 0; bank_wr_en <= 0; bank_rd_en <= 0;
            bank_del_en <= 0; bank_wipe_en <= 0; rsp_valid <= 0;

            case (state)
                S_IDLE: if (cmd_valid) begin
                    case (cmd)
                        2'd0: begin crypto_mode<=0; crypto_start<=1; state<=S_CRYPT; end
                        2'd1: begin bank_rd_en<=1;                  state<=S_READ0; end
                        2'd2: begin bank_del_en<=1;                 state<=S_RESP;  end
                        2'd3: begin bank_wipe_en<=1;                state<=S_RESP;  end
                        default: state <= S_RESP;
                    endcase
                end
                S_CRYPT: if (crypto_valid) begin
                    bank_wr_en<=1; bank_wr_addr<=cmd_addr; bank_wr_data<=crypto_out;
                    state <= S_COMMIT;
                end
                S_COMMIT: begin state<=S_RESP; end
                S_READ0: begin
                    // bank registers response one cycle after rd_en
                    state <= S_READ1;
                end
                S_READ1: begin
                    if (bank_rd_valid) begin
                        rsp_data  <= bank_rd_data;
                        rsp_prov  <= bank_rd_prov;
                        rsp_conf  <= bank_rd_conf;
                        rsp_error <= 0;
                    end else begin
                        rsp_error <= 1;  // not found / not authorized / expired
                    end
                    state <= S_RESP;
                end
                S_RESP: begin
                    rsp_valid <= 1; state <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
`default_nettype wire
