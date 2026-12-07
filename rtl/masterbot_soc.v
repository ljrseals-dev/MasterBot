`default_nettype none
module masterbot_soc (
    input  wire        clk, rst_n,

    // ---- Model-side inputs (from prompt→req encoder) ----
    input  wire [7:0]  cal_self_conf,
    input  wire [7:0]  entailment_score,
    input  wire [3:0]  evidence_count,
    input  wire        has_primary,
    input  wire        evidence_independent,
    input  wire        req_valid,
    input  wire [2:0]  req_intent,
    input  wire        req_high_stakes,
    input  wire        req_hard_block,
    input  wire        req_soft_block,
    input  wire        req_verif_available,
    input  wire        req_tool_missing,
    input  wire        req_tool_readonly,
    input  wire        req_synth_allowed,
    input  wire [1:0]  req_verif_result,
    input  wire        req_cache_hit,

    // ---- Memory command (from /memory parser) ----
    input  wire [127:0]          tenant_dek,
    input  wire                  cmd_valid,
    input  wire [1:0]            cmd,
    input  wire [5:0]            cmd_addr,
    input  wire [63:0]           cmd_data,
    input  wire [1:0]            cmd_prov,
    input  wire [1:0]            cmd_conf,
    input  wire [15:0]           cmd_ttl,
    input  wire [7:0]            cmd_tenant,
    input  wire [15:0]           now_tick,

    // ---- Outputs ----
    output wire [2:0]            decision,
    output wire                  busy, done,
    output wire                  rsp_valid, rsp_error,
    output wire [63:0]           rsp_data,
    output wire [1:0]            rsp_prov, rsp_conf,
    output wire                  trace_valid, trace_last, trace_done,
    output wire [7:0]            trace_byte
);
    // Tier from encoder
    wire [1:0] req_weakest_tier;
    wire       verify_hint, cap_medium;

    req_encode u_enc (
        .cal_self_conf(cal_self_conf),
        .entailment_score(entailment_score),
        .evidence_count(evidence_count),
        .has_primary(has_primary),
        .evidence_independent(evidence_independent),
        .tier(req_weakest_tier),
        .verify_hint(verify_hint),
        .cap_medium(cap_medium)
    );

    wire        mem_write_authorized;
    // (in production, wire core's mem_write_authorized into mem_ctrl's cmd_valid)

    masterbot_core u_core (
        .clk(clk), .rst_n(rst_n),
        .req_valid(req_valid), .req_intent(req_intent),
        .req_high_stakes(req_high_stakes), .req_hard_block(req_hard_block),
        .req_soft_block(req_soft_block), .req_weakest_tier(req_weakest_tier),
        .req_verif_available(req_verif_available),
        .req_tool_missing(req_tool_missing), .req_tool_readonly(req_tool_readonly),
        .req_synth_allowed(req_synth_allowed),
        .req_verif_result(req_verif_result), .req_cache_hit(req_cache_hit),
        .bud_allow(1'b1), .bud_consume(),   // budget wired via masterbot_top
        .decision(decision), .busy(busy), .done(done),
        .trace_start(), .trace_intent(), .trace_high_stakes(),
        .trace_evidence_weakest(), .trace_verification(), .trace_synth(),
        .trace_safety(), .trace_memory_write(),
        .mem_write_authorized(mem_write_authorized),
        .turn_start()
    );

    mem_ctrl #(.DATA_W(64), .DEPTH(64), .TENANT_W(8), .TTL_W(16)) u_mem (
        .clk(clk), .rst_n(rst_n), .tenant_dek(tenant_dek),
        .cmd_valid(cmd_valid), .cmd(cmd), .cmd_addr(cmd_addr),
        .cmd_data(cmd_data), .cmd_prov(cmd_prov), .cmd_conf(cmd_conf),
        .cmd_ttl(cmd_ttl), .cmd_tenant(cmd_tenant), .now_tick(now_tick),
        .rsp_valid(rsp_valid), .rsp_data(rsp_data),
        .rsp_prov(rsp_prov), .rsp_conf(rsp_conf), .rsp_error(rsp_error)
    );

    trace_serializer u_trace (
        .clk(clk), .rst_n(rst_n),
        .trace_start(1'b0), .intent(3'd0), .high_stakes(1'b0),
        .evidence_weakest(2'd0), .verification(3'd0), .synth(1'b0),
        .safety(3'd0), .memory_write(1'b0),
        .trace_valid(trace_valid), .trace_byte(trace_byte),
        .trace_last(trace_last), .trace_done(trace_done)
    );
endmodule
`default_nettype wire
