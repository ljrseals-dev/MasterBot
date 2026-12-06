`default_nettype none
module masterbot_formal (input wire clk);

    // ---------- Reset sequence (bounded, deterministic) ----------
    reg [3:0] boot = 0;
    always @(posedge clk) if (boot != 4'hF) boot <= boot + 1;
    wire rst_n = (boot >= 4'd2);

    // ---------- Anyseq inputs ----------
    (* anyseq *) reg        req_valid;
    (* anyseq *) reg [2:0]  req_intent;
    (* anyseq *) reg        req_high_stakes;
    (* anyseq *) reg        req_hard_block;
    (* anyseq *) reg        req_soft_block;
    (* anyseq *) reg [1:0]  req_weakest_tier;
    (* anyseq *) reg        req_verif_available;
    (* anyseq *) reg        req_tool_missing;
    (* anyseq *) reg        req_tool_readonly;
    (* anyseq *) reg        req_synth_allowed;
    (* anyseq *) reg [1:0]  req_verif_result;
    (* anyseq *) reg        req_cache_hit;

    // ---------- DUT wires ----------
    wire [2:0] decision;
    wire       busy, done;
    wire       bud_consume, bud_allow;
    wire       trace_start;
    wire [2:0] trace_intent, trace_verification, trace_safety;
    wire       trace_high_stakes, trace_synth, trace_memory_write;
    wire [1:0] trace_evidence_weakest;
    wire       mem_write_authorized;
    wire       turn_start;

    // ---------- DUT ----------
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
        .trace_start(trace_start), .trace_intent(trace_intent),
        .trace_high_stakes(trace_high_stakes),
        .trace_evidence_weakest(trace_evidence_weakest),
        .trace_verification(trace_verification),
        .trace_synth(trace_synth), .trace_safety(trace_safety),
        .trace_memory_write(trace_memory_write),
        .mem_write_authorized(mem_write_authorized),
        .turn_start(turn_start)
    );

    escalation_budget #(.TURN_MAX(2), .SESSION_MAX(20)) u_budget (
        .clk(clk), .rst_n(rst_n),
        .turn_start(turn_start), .session_reset(1'b0),
        .consume(bud_consume), .allow(bud_allow), .exhausted(),
        .used_turn(), .used_session()
    );

    // =================================================================
    // PROOFS
    // =================================================================
    // D7: hard block always wins in DECIDE
    p_safety: assert property (
        @(posedge clk) disable iff (!rst_n)
        (u_core.state == 4'd6 && u_core.lat_hard) |-> (decision == 3'd0)
    );

    // Invalid evidence tier encodings fail closed.
    p_invalid_tier: assert property (
        @(posedge clk) disable iff (!rst_n)
        (u_core.state == 4'd6 && u_core.lat_invalid) |-> (decision == 3'd0)
    );

    // D4: verification NO forces LOW tier
    p_entail: assert property (
        @(posedge clk) disable iff (!rst_n)
        (u_core.state == 4'd4 && u_core.verif_trace == 3'd2) |-> (u_core.eff_tier == 2'd0)
    );

    // D2: synthesis requires all three gates
    p_synth: assert property (
        @(posedge clk) disable iff (!rst_n)
        u_core.synth_used |-> (u_core.lat_tmiss && u_core.lat_tro && u_core.lat_synth_ok)
    );

    // D5: budget never overflows
    p_budget: assert property (
        @(posedge clk) disable iff (!rst_n)
        (u_budget.used_turn <= 8'd2) && (u_budget.used_session <= 8'd20)
    );

    // D11: trace_start is emitted before the completion pulse.
    p_trace: assert property (
        @(posedge clk) disable iff (!rst_n)
        $rose(trace_start) |-> ##1 done
    );

    // Liveness: request → done within 10 cycles
    p_live: assert property (
        @(posedge clk) disable iff (!rst_n)
        (req_valid && u_core.state == 4'd0) |-> ##[1:10] done
    );

    // No mem write on REFUSE or ASK
    p_mem_gate: assert property (
        @(posedge clk) disable iff (!rst_n)
        (u_core.state == 4'd6 && (decision == 3'd0 || decision == 3'd3))
            |-> !u_core.mem_write_authorized
    );

    // Reachability covers are part of the core_cover task.
    c_refuse: cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd0);
    c_answer: cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd1);
    c_hedge:  cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd2);
    c_ask:    cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd3);
    c_synth:  cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd4);
    c_trace:  cover property (@(posedge clk) disable iff (!rst_n) trace_start);

    // Memory mutation authorization is limited to ANSWER/HEDGE and never SYNTH.
    p_mem_auth: assert property (
        @(posedge clk) disable iff (!rst_n)
        mem_write_authorized |-> (decision == 3'd1 || decision == 3'd2)
    );
    p_synth_readonly: assert property (
        @(posedge clk) disable iff (!rst_n)
        u_core.synth_used |-> !mem_write_authorized
    );

    c_budget_used: cover property (@(posedge clk) disable iff (!rst_n)
                                  u_budget.used_session == 8'd3);
    c_write_auth: cover property (@(posedge clk) disable iff (!rst_n)
                                  mem_write_authorized);

    // Assume: req_valid pulses (not stuck high) — realistic input
    assume_req_pulse: assume property (
        @(posedge clk) disable iff (!rst_n)
        req_valid |-> ##[1:5] !req_valid
    );
endmodule
`default_nettype wire
