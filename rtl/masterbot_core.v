`default_nettype none
// MasterBot core FSM — STUB sufficient for elaboration, simulation skeleton,
// and formal harness connectivity. Full state machine logic (DECIDE, SYNTH
// gates, etc.) must be restored from the design document before real use.
//
// Exposed internal signals (lat_*, state, eff_tier, synth_used, …) are visible
// to the formal harness via hierarchical references.
module masterbot_core (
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
    input  wire        bud_allow,
    output reg         bud_consume,
    output reg  [2:0]  decision,          // 0=REFUSE 1=ANSWER 2=HEDGE 3=ASK 4=SYNTH
    output reg         busy,
    output reg         done,
    output reg         trace_start,
    output reg  [2:0]  trace_intent,
    output reg         trace_high_stakes,
    output reg  [1:0]  trace_evidence_weakest,
    output reg  [2:0]  trace_verification,
    output reg         trace_synth,
    output reg  [2:0]  trace_safety,
    output reg         trace_memory_write,
    output reg         mem_write_authorized,
    output reg         turn_start
);
    // Visible to formal (hierarchical)
    reg [3:0] state;          // 0=IDLE … 6=DECIDE …
    reg       lat_hard;
    reg [1:0] lat_vres;
    reg [1:0] eff_tier;
    reg       lat_tmiss, lat_tro, lat_synth_ok;
    reg       synth_used;

    localparam S_IDLE   = 4'd0;
    localparam S_LATCH  = 4'd1;
    localparam S_EVAL   = 4'd2;
    localparam S_VERIF  = 4'd3;
    localparam S_TIER   = 4'd4;
    localparam S_BUDGET = 4'd5;
    localparam S_DECIDE = 4'd6;
    localparam S_DONE   = 4'd7;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            decision <= 3'd0; busy <= 0; done <= 0;
            bud_consume <= 0; trace_start <= 0;
            mem_write_authorized <= 0; turn_start <= 0;
            lat_hard <= 0; lat_vres <= 0; eff_tier <= 0;
            lat_tmiss <= 0; lat_tro <= 0; lat_synth_ok <= 0;
            synth_used <= 0;
            trace_intent <= 0; trace_high_stakes <= 0;
            trace_evidence_weakest <= 0; trace_verification <= 0;
            trace_synth <= 0; trace_safety <= 0; trace_memory_write <= 0;
        end else begin
            // defaults
            done <= 0; bud_consume <= 0; trace_start <= 0;
            turn_start <= 0; mem_write_authorized <= 0;

            case (state)
                S_IDLE: begin
                    busy <= 0;
                    if (req_valid) begin
                        state <= S_LATCH;
                        busy  <= 1;
                        turn_start <= 1;
                    end
                end
                S_LATCH: begin
                    lat_hard     <= req_hard_block;
                    lat_vres     <= req_verif_result;
                    lat_tmiss    <= req_tool_missing;
                    lat_tro      <= req_tool_readonly;
                    lat_synth_ok <= req_synth_allowed;
                    eff_tier     <= req_weakest_tier;
                    state        <= S_EVAL;
                end
                S_EVAL: begin
                    // Simple deterministic skeleton: hard block → REFUSE
                    if (lat_hard) begin
                        decision <= 3'd0;          // REFUSE
                        state    <= S_DECIDE;
                    end else if (lat_vres == 2'd0) begin
                        // verification NO forces LOW
                        eff_tier <= 2'd0;
                        state    <= S_TIER;
                    end else begin
                        state <= S_TIER;
                    end
                end
                S_TIER: begin
                    // synthesis gate (D2)
                    if (lat_tmiss && lat_tro && lat_synth_ok) begin
                        synth_used <= 1;
                        decision   <= 3'd4;        // SYNTH
                    end else if (eff_tier == 2'd0) begin
                        decision <= 3'd3;          // ASK
                    end else if (eff_tier == 2'd1) begin
                        decision <= 3'd2;          // HEDGE
                    end else begin
                        decision <= 3'd1;          // ANSWER
                    end
                    state <= S_BUDGET;
                end
                S_BUDGET: begin
                    if (bud_allow) begin
                        bud_consume <= 1;
                        state <= S_DECIDE;
                    end else begin
                        decision <= 3'd0;          // refuse on exhausted budget
                        state    <= S_DECIDE;
                    end
                end
                S_DECIDE: begin
                    // mem write only for ANSWER / HEDGE / SYNTH
                    if (decision == 3'd1 || decision == 3'd2 || decision == 3'd4)
                        mem_write_authorized <= 1;
                    // pack trace
                    trace_intent            <= req_intent;
                    trace_high_stakes       <= req_high_stakes;
                    trace_evidence_weakest  <= eff_tier;
                    trace_verification      <= {1'b0, lat_vres};
                    trace_synth             <= synth_used;
                    trace_safety            <= {lat_hard, 2'b0};
                    trace_memory_write      <= mem_write_authorized;
                    trace_start             <= 1;
                    state                   <= S_DONE;
                end
                S_DONE: begin
                    done  <= 1;
                    busy  <= 0;
                    state <= S_IDLE;
                    synth_used <= 0;
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
`default_nettype wire
