`default_nettype none
// Thin wrapper that wires budget into the core (full production path).
module masterbot_top (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        req_valid,
    input  wire [2:0]  req_intent,
    input  wire        req_high_stakes,
    input  wire        req_hard_block,
    input  wire        req_soft_block,
    input  wire [1:0]  req_weakest_tier,
    input  wire        req_verif_available,
    input  wire        req_tool_missing,
    input  wire        req_tool_readonly,
    input  wire        req_synth_allowed,
    input  wire [1:0]  req_verif_result,
    input  wire        req_cache_hit,
    output wire [2:0]  decision,
    output wire        busy,
    output wire        done
);
    wire bud_allow, bud_consume, turn_start;

    escalation_budget #(.TURN_MAX(2), .SESSION_MAX(20)) u_budget (
        .clk(clk), .rst_n(rst_n),
        .turn_start(turn_start), .session_reset(1'b0),
        .consume(bud_consume), .allow(bud_allow),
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
        .trace_start(), .trace_intent(), .trace_high_stakes(),
        .trace_evidence_weakest(), .trace_verification(),
        .trace_synth(), .trace_safety(), .trace_memory_write(),
        .mem_write_authorized(), .turn_start(turn_start)
    );
endmodule
`default_nettype wire
