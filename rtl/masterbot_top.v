`default_nettype none
// Policy core plus escalation budget and serialized decision trace.
module masterbot_top (
    input wire clk, rst_n,
    input wire req_valid,
    input wire [2:0] req_intent,
    input wire req_high_stakes, req_hard_block, req_soft_block,
    input wire [1:0] req_weakest_tier,
    input wire req_verif_available,
    input wire req_tool_missing, req_tool_readonly, req_synth_allowed,
    input wire [1:0] req_verif_result,
    input wire req_cache_hit,
    output wire [2:0] decision,
    output wire busy, done,
    output wire trace_valid,
    output wire [7:0] trace_byte,
    output wire trace_last, trace_done,
    output wire mem_write_authorized,
    output wire [7:0] budget_used_turn,
    output wire [7:0] budget_used_session
);
    wire bud_allow, bud_consume, turn_start;
    wire trace_start, trace_high_stakes, trace_synth, trace_memory_write;
    wire [2:0] trace_intent, trace_verification, trace_safety;
    wire [1:0] trace_evidence_weakest;

    escalation_budget #(.TURN_MAX(8'd2), .SESSION_MAX(8'd20)) u_budget (
        .clk(clk), .rst_n(rst_n),
        .turn_start(turn_start), .session_reset(1'b0),
        .consume(bud_consume), .allow(bud_allow),
        .exhausted(), .used_turn(budget_used_turn),
        .used_session(budget_used_session)
    );

    masterbot_core u_core (
        .clk(clk), .rst_n(rst_n),
        .req_valid(req_valid), .req_intent(req_intent),
        .req_high_stakes(req_high_stakes), .req_hard_block(req_hard_block),
        .req_soft_block(req_soft_block), .req_weakest_tier(req_weakest_tier),
        .req_verif_available(req_verif_available),
        .req_tool_missing(req_tool_missing), .req_tool_readonly(req_tool_readonly),
        .req_synth_allowed(req_synth_allowed), .req_verif_result(req_verif_result),
        .req_cache_hit(req_cache_hit), .bud_allow(bud_allow),
        .bud_consume(bud_consume), .decision(decision), .busy(busy), .done(done),
        .trace_start(trace_start), .trace_intent(trace_intent),
        .trace_high_stakes(trace_high_stakes),
        .trace_evidence_weakest(trace_evidence_weakest),
        .trace_verification(trace_verification), .trace_synth(trace_synth),
        .trace_safety(trace_safety), .trace_memory_write(trace_memory_write),
        .mem_write_authorized(mem_write_authorized), .turn_start(turn_start)
    );

    trace_serializer u_trace (
        .clk(clk), .rst_n(rst_n), .trace_start(trace_start),
        .intent(trace_intent), .high_stakes(trace_high_stakes),
        .evidence_weakest(trace_evidence_weakest),
        .verification(trace_verification), .synth(trace_synth),
        .safety(trace_safety), .memory_write(trace_memory_write),
        .trace_valid(trace_valid), .trace_byte(trace_byte),
        .trace_last(trace_last), .trace_done(trace_done)
    );
endmodule
`default_nettype wire
