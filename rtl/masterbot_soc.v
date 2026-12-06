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
    output wire [7:0]            trace_byte,
    output wire                  mem_write_authorized,
    output wire                  mem_cmd_ready
);
    wire [1:0] req_weakest_tier, encoded_tier;
    wire cap_medium;
    assign req_weakest_tier = (cap_medium && encoded_tier == 2'd2) ? 2'd1 : encoded_tier;

    req_encode u_enc (
        .cal_self_conf(cal_self_conf),
        .entailment_score(entailment_score),
        .evidence_count(evidence_count),
        .has_primary(has_primary),
        .evidence_independent(evidence_independent),
        .tier(encoded_tier),
        .verify_hint(),
        .cap_medium(cap_medium)
    );

    wire bud_allow, bud_consume, turn_start;
    wire core_trace_start, core_trace_hs, core_trace_synth, core_trace_mw;
    wire [2:0] core_trace_intent, core_trace_verification, core_trace_safety;
    wire [1:0] core_trace_tier;
    wire mem_ctrl_ready;
    wire mem_cmd_authorized = cmd_valid && ((cmd == 2'd1) || mem_write_authorized);
    assign mem_cmd_ready = mem_ctrl_ready && ((cmd == 2'd1) || mem_write_authorized);

    escalation_budget #(.TURN_MAX(8'd2), .SESSION_MAX(8'd20)) u_budget (
        .clk(clk), .rst_n(rst_n), .turn_start(turn_start),
        .session_reset(1'b0), .consume(bud_consume), .allow(bud_allow),
        .exhausted(), .used_turn(), .used_session()
    );

    masterbot_core u_core (
        .clk(clk), .rst_n(rst_n),
        .req_valid(req_valid), .req_intent(req_intent),
        .req_high_stakes(req_high_stakes), .req_hard_block(req_hard_block),
        .req_soft_block(req_soft_block), .req_weakest_tier(req_weakest_tier),
        .req_verif_available(req_verif_available),
        .req_tool_missing(req_tool_missing), .req_tool_readonly(req_tool_readonly),
        .req_synth_allowed(req_synth_allowed),
        .req_verif_result(req_verif_result), .req_cache_hit(req_cache_hit),
        .bud_allow(bud_allow), .bud_consume(bud_consume),
        .decision(decision), .busy(busy), .done(done),
        .trace_start(core_trace_start), .trace_intent(core_trace_intent),
        .trace_high_stakes(core_trace_hs), .trace_evidence_weakest(core_trace_tier),
        .trace_verification(core_trace_verification), .trace_synth(core_trace_synth),
        .trace_safety(core_trace_safety), .trace_memory_write(core_trace_mw),
        .mem_write_authorized(mem_write_authorized), .turn_start(turn_start)
    );

    mem_ctrl #(.DATA_W(64), .DEPTH(64), .TENANT_W(8), .TTL_W(16)) u_mem (
        .clk(clk), .rst_n(rst_n), .tenant_dek(tenant_dek),
        .cmd_valid(mem_cmd_authorized), .cmd_ready(mem_ctrl_ready),
        .cmd(cmd), .cmd_addr(cmd_addr), .cmd_data(cmd_data),
        .cmd_prov(cmd_prov), .cmd_conf(cmd_conf), .cmd_ttl(cmd_ttl),
        .cmd_tenant(cmd_tenant), .now_tick(now_tick),
        .rsp_valid(rsp_valid), .rsp_data(rsp_data),
        .rsp_prov(rsp_prov), .rsp_conf(rsp_conf), .rsp_error(rsp_error)
    );

    trace_serializer u_trace (
        .clk(clk), .rst_n(rst_n),
        .trace_start(core_trace_start), .intent(core_trace_intent),
        .high_stakes(core_trace_hs), .evidence_weakest(core_trace_tier),
        .verification(core_trace_verification), .synth(core_trace_synth),
        .safety(core_trace_safety), .memory_write(core_trace_mw),
        .trace_valid(trace_valid), .trace_byte(trace_byte),
        .trace_last(trace_last), .trace_done(trace_done)
    );
endmodule
`default_nettype wire
