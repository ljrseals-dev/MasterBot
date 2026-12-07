`default_nettype none
// mem_ctrl: command FSM. WRITE encrypts then stores {ciphertext, tag, counter}.
// READ fetches, then decrypts and verifies the tag; plaintext is only returned
// if authentication passes. Nonce seed = {counter, addr}; the per-slot counter
// increments on every write and the write is refused (rsp_error) if it would wrap.
module mem_ctrl #(
  parameter DATA_W   = 64,
  parameter DEPTH    = 64,
  parameter TENANT_W = 8,
  parameter TTL_W    = 16
)(
  input  wire                  clk, rst_n,
  input  wire [127:0]          tenant_dek,
  input  wire                  cmd_valid,
  input  wire [1:0]            cmd,         // 0=WRITE 1=READ 2=DELETE 3=WIPE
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
  localparam AW    = $clog2(DEPTH);
  localparam CTR_W = 32 - AW;          // counter bits that fit in the 32-bit entry_id

  // ---- crypto ----
  wire                  crypto_valid, crypto_busy, crypto_auth_fail;
  wire [DATA_W-1:0]     crypto_out;
  wire [127:0]          crypto_tag_out;
  reg                   crypto_start, crypto_mode;
  reg  [DATA_W-1:0]     crypto_din;
  reg  [127:0]          crypto_tag_in;
  reg  [31:0]           crypto_id;
  mem_crypto #(.DATA_W(DATA_W), .ID_W(32)) u_crypto (
    .clk(clk), .rst_n(rst_n),
    .key(tenant_dek), .entry_id(crypto_id),
    .mode(crypto_mode), .start(crypto_start),
    .data_in(crypto_din), .tag_in(crypto_tag_in),
    .data_out(crypto_out), .tag_out(crypto_tag_out),
    .valid(crypto_valid), .busy(crypto_busy), .auth_fail(crypto_auth_fail)
  );

  // ---- bank ----
  reg                       bank_wr_en, bank_rd_en, bank_del_en, bank_wipe_en;
  reg  [AW-1:0]             bank_wr_addr;
  reg  [DATA_W-1:0]         bank_wr_data;
  reg  [127:0]              bank_wr_tag;
  reg  [CTR_W-1:0]          bank_wr_ctr;
  wire [CTR_W-1:0]          bank_ctr_cur;
  wire [DATA_W-1:0]         bank_rd_data;
  wire [127:0]              bank_rd_tag;
  wire [CTR_W-1:0]          bank_rd_ctr;
  wire [1:0]                bank_rd_prov, bank_rd_conf;
  wire                      bank_rd_valid;
  mem_bank #(.DATA_W(DATA_W), .DEPTH(DEPTH), .TENANT_W(TENANT_W),
             .TTL_W(TTL_W), .TAG_W(128), .CTR_W(CTR_W)) u_bank (
    .clk(clk), .rst_n(rst_n),
    .wr_en(bank_wr_en), .wr_addr(bank_wr_addr), .wr_data(bank_wr_data),
    .wr_tag(bank_wr_tag), .wr_ctr(bank_wr_ctr),
    .wr_tenant(cmd_tenant), .wr_prov(cmd_prov), .wr_conf(cmd_conf), .wr_ttl(cmd_ttl),
    .ctr_addr(cmd_addr), .ctr_cur(bank_ctr_cur),
    .rd_en(bank_rd_en), .rd_addr(cmd_addr), .rd_tenant(cmd_tenant), .rd_now(now_tick),
    .rd_data(bank_rd_data), .rd_tag(bank_rd_tag), .rd_ctr(bank_rd_ctr),
    .rd_prov(bank_rd_prov), .rd_conf(bank_rd_conf), .rd_valid(bank_rd_valid),
    .del_en(bank_del_en), .del_addr(cmd_addr), .del_tenant(cmd_tenant),
    .wipe_en(bank_wipe_en), .wipe_tenant(cmd_tenant)
  );

  // ---- FSM ----
  localparam S_IDLE=0, S_CRYPT=1, S_COMMIT=2, S_READ0=3, S_READ1=4,
             S_DEC=5, S_RESP=6;
  reg [2:0] state;
  reg [1:0] rd_prov_r, rd_conf_r;
  wire [CTR_W-1:0] ctr_max = {CTR_W{1'b1}};

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= S_IDLE;
      crypto_start <= 0; crypto_mode <= 0; crypto_din <= 0; crypto_tag_in <= 0; crypto_id <= 0;
      bank_wr_en <= 0; bank_rd_en <= 0; bank_del_en <= 0; bank_wipe_en <= 0;
      bank_wr_addr <= 0; bank_wr_data <= 0; bank_wr_tag <= 0; bank_wr_ctr <= 0;
      rsp_valid <= 0; rsp_error <= 0; rsp_data <= 0; rsp_prov <= 0; rsp_conf <= 0;
      rd_prov_r <= 0; rd_conf_r <= 0;
    end else begin
      crypto_start <= 0; bank_wr_en <= 0; bank_rd_en <= 0;
      bank_del_en <= 0; bank_wipe_en <= 0; rsp_valid <= 0;
      case (state)
        S_IDLE: if (cmd_valid) begin
          rsp_error <= 0;
          case (cmd)
            2'd0: begin  // WRITE
              if (bank_ctr_cur == ctr_max) begin
                rsp_error <= 1; state <= S_RESP;      // nonce space exhausted for slot
              end else begin
                bank_wr_ctr <= bank_ctr_cur + 1'b1;
                crypto_id   <= {bank_ctr_cur + 1'b1, cmd_addr};
                crypto_mode <= 0; crypto_din <= cmd_data; crypto_start <= 1;
                state <= S_CRYPT;
              end
            end
            2'd1: begin bank_rd_en <= 1; state <= S_READ0; end
            2'd2: begin bank_del_en <= 1;  state <= S_RESP; end
            2'd3: begin bank_wipe_en <= 1; state <= S_RESP; end
            default: state <= S_RESP;
          endcase
        end
        S_CRYPT: if (crypto_valid) begin
          bank_wr_en <= 1; bank_wr_addr <= cmd_addr;
          bank_wr_data <= crypto_out; bank_wr_tag <= crypto_tag_out;
          state <= S_COMMIT;
        end
        S_COMMIT: state <= S_RESP;
        S_READ0: state <= S_READ1;
        S_READ1: begin
          if (bank_rd_valid) begin
            rd_prov_r <= bank_rd_prov; rd_conf_r <= bank_rd_conf;
            crypto_id <= {bank_rd_ctr, cmd_addr};
            crypto_mode <= 1; crypto_din <= bank_rd_data; crypto_tag_in <= bank_rd_tag;
            crypto_start <= 1;
            state <= S_DEC;
          end else begin
            rsp_data <= {DATA_W{1'b0}}; rsp_error <= 1; state <= S_RESP;
          end
        end
        S_DEC: if (crypto_valid) begin
          if (crypto_auth_fail) begin
            rsp_data <= {DATA_W{1'b0}}; rsp_error <= 1;
          end else begin
            rsp_data <= crypto_out; rsp_prov <= rd_prov_r; rsp_conf <= rd_conf_r;
            rsp_error <= 0;
          end
          state <= S_RESP;
        end
        S_RESP: begin rsp_valid <= 1; state <= S_IDLE; end
        default: state <= S_IDLE;
      endcase
    end
  end
endmodule
`default_nettype wire
