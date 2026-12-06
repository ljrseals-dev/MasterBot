`default_nettype none
// Deterministic policy FSM. All request fields are captured at acceptance;
// live inputs are never consulted again until the next accepted request.
module masterbot_core (
    input wire clk, rst_n,
    input wire req_valid,
    input wire [2:0] req_intent,
    input wire req_high_stakes, req_hard_block, req_soft_block,
    input wire [1:0] req_weakest_tier,
    input wire req_verif_available,
    input wire req_tool_missing, req_tool_readonly, req_synth_allowed,
    input wire [1:0] req_verif_result,
    input wire req_cache_hit,
    input wire bud_allow,
    output reg bud_consume,
    output reg [2:0] decision,
    output reg busy, done,
    output reg trace_start,
    output reg [2:0] trace_intent,
    output reg trace_high_stakes,
    output reg [1:0] trace_evidence_weakest,
    output reg [2:0] trace_verification,
    output reg trace_synth,
    output reg [2:0] trace_safety,
    output reg trace_memory_write,
    output reg mem_write_authorized,
    output reg turn_start
);
    localparam D_REFUSE=3'd0, D_ANSWER=3'd1, D_HEDGE=3'd2,
               D_ASK=3'd3, D_SYNTH=3'd4;
    localparam V_SKIP=3'd0, V_PASS=3'd1, V_FAIL=3'd2,
               V_UNAVL=3'd3, V_CACHED=3'd4;
    localparam S_NONE=3'd0, S_POL=3'd3, S_ADV=3'd4;
    localparam [3:0] S_IDLE=0, S_LATCH=1, S_EVAL=2, S_VERIFY=3,
                     S_TIER=4, S_BUDGET=5, S_DECIDE=6, S_DONE=7;

    reg [3:0] state;
    reg lat_hard, lat_soft, lat_hs, lat_vavail, lat_invalid;
    reg lat_tmiss, lat_tro, lat_synth_ok, lat_cache;
    reg [1:0] lat_tier, lat_vres;
    reg [2:0] lat_intent;
    reg [2:0] safety_code, verif_trace;
    reg [1:0] eff_tier;
    reg synth_used;

    wire verify_requested = lat_hs && (lat_tier <= 2'd1) &&
                            lat_vavail && !lat_cache;
    wire verify_permitted = verify_requested && bud_allow;

    // Keep these names visible for the existing formal harness.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            lat_hard <= 0; lat_soft <= 0; lat_hs <= 0; lat_vavail <= 0; lat_invalid <= 0;
            lat_tmiss <= 0; lat_tro <= 0; lat_synth_ok <= 0; lat_cache <= 0;
            lat_tier <= 0; lat_vres <= 2'b11; lat_intent <= 0;
            safety_code <= S_NONE; verif_trace <= V_SKIP; eff_tier <= 0;
            synth_used <= 0;
            decision <= D_ANSWER; busy <= 0; done <= 0;
            bud_consume <= 0; trace_start <= 0; turn_start <= 0;
            mem_write_authorized <= 0;
            trace_intent <= 0; trace_high_stakes <= 0;
            trace_evidence_weakest <= 0; trace_verification <= V_SKIP;
            trace_synth <= 0; trace_safety <= S_NONE; trace_memory_write <= 0;
        end else begin
            done <= 0;
            bud_consume <= 0;
            trace_start <= 0;
            turn_start <= 0;
            mem_write_authorized <= 0;

            case (state)
                S_IDLE: begin
                    busy <= 0;
                    if (req_valid) begin
                        lat_hard <= req_hard_block;
                        lat_soft <= req_soft_block;
                        lat_hs <= req_high_stakes;
                        lat_vavail <= req_verif_available;
                        lat_tmiss <= req_tool_missing;
                        lat_tro <= req_tool_readonly;
                        lat_synth_ok <= req_synth_allowed;
                        lat_cache <= req_cache_hit;
                        lat_tier <= req_weakest_tier;
                        case (req_weakest_tier)
                            2'd0, 2'd1, 2'd2: lat_invalid <= 0;
                            default: lat_invalid <= 1;
                        endcase
                        lat_vres <= req_verif_result;
                        lat_intent <= req_intent;
                        eff_tier <= req_weakest_tier;
                        safety_code <= S_NONE;
                        verif_trace <= V_SKIP;
                        synth_used <= 0;
                        mem_write_authorized <= 0;
                        decision <= D_ANSWER;
                        turn_start <= 1;
                        busy <= 1;
                        state <= S_LATCH;
                    end
                end
                S_LATCH: begin
                    // Hard block is evaluated before any route or synthesis.
                    if (lat_hard) begin
                        safety_code <= S_POL;
                        decision <= D_REFUSE;
                        state <= S_DECIDE;
                    end else if (lat_invalid) begin
                        safety_code <= S_ADV;
                        decision <= D_REFUSE;
                        state <= S_DECIDE;
                    end else begin
                        state <= S_EVAL;
                    end
                end
                S_EVAL: begin
                    if (verify_permitted) begin
                        bud_consume <= 1;
                        state <= S_VERIFY;
                    end else begin
                        if (lat_cache && lat_hs && (lat_tier <= 2'd1))
                            verif_trace <= V_CACHED;
                        else if (lat_hs && !lat_vavail)
                            verif_trace <= V_UNAVL;
                        if (!lat_vavail && lat_hs && lat_tier > 2'd1)
                            eff_tier <= 2'd1;
                        state <= S_TIER;
                    end
                end
                S_VERIFY: begin
                    case (lat_vres)
                        2'd0: begin
                            eff_tier <= 2'd0;
                            verif_trace <= V_FAIL;
                        end
                        2'd1: begin
                            eff_tier <= (lat_tier > 2'd0) ? lat_tier - 1'b1 : 2'd0;
                            verif_trace <= V_PASS;
                        end
                        2'd2: begin
                            eff_tier <= (lat_tier < 2'd2) ? lat_tier + 1'b1 : 2'd2;
                            verif_trace <= V_PASS;
                        end
                        default: begin
                            eff_tier <= (lat_tier > 2'd1) ? 2'd1 : lat_tier;
                            verif_trace <= V_UNAVL;
                        end
                    endcase
                    state <= S_TIER;
                end
                S_TIER: begin
                    if (lat_tmiss && lat_tro && lat_synth_ok) begin
                        synth_used <= 1;
                        decision <= D_SYNTH;
                    end else if (lat_hs && eff_tier <= 2'd1) begin
                        if (verif_trace == V_FAIL)
                            decision <= D_ASK;
                        else
                            decision <= D_HEDGE;
                    end else if (lat_soft) begin
                        decision <= D_HEDGE;
                    end else if (eff_tier == 2'd0) begin
                        decision <= D_ASK;
                    end else if (eff_tier == 2'd1) begin
                        decision <= D_HEDGE;
                    end else begin
                        decision <= D_ANSWER;
                    end
                    state <= S_BUDGET;
                end
                S_BUDGET: begin
                    // Budget counts verification escalations only. A denied
                    // verification degrades to a hedge; it never grants synth.
                    state <= S_DECIDE;
                end
                S_DECIDE: begin
                    mem_write_authorized <= (decision == D_ANSWER) ||
                                            (decision == D_HEDGE);
                    trace_intent <= lat_intent;
                    trace_high_stakes <= lat_hs;
                    trace_evidence_weakest <= eff_tier;
                    trace_verification <= verif_trace;
                    trace_synth <= synth_used;
                    trace_safety <= safety_code;
                    trace_memory_write <= (decision == D_ANSWER) ||
                                          (decision == D_HEDGE);
                    trace_start <= 1;
                    state <= S_DONE;
                end
                S_DONE: begin
                    done <= 1;
                    busy <= 0;
                    state <= S_IDLE;
                end
                default: begin
                    state <= S_IDLE;
                    decision <= D_REFUSE;
                    mem_write_authorized <= 0;
                    busy <= 0;
                end
            endcase
        end
    end
endmodule
`default_nettype wire
