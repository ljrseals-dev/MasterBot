`default_nettype none
module req_encode #(
    parameter CONF_HI  = 8'd180,
    parameter ENT_STR  = 8'd200,
    parameter ENT_MED  = 8'd128,
    parameter ENT_WEAK = 8'd64
)(
    // From calibration + NLI classifiers (model-side, Python)
    input  wire [7:0] cal_self_conf,        // calibrated logprob confidence
    input  wire [7:0] entailment_score,     // NLI P(entail)
    input  wire [3:0] evidence_count,       // independent sources
    input  wire       has_primary,          // ≥1 primary/official source
    input  wire       evidence_independent, // sources truly independent

    // To masterbot_core
    output reg  [1:0] tier,                 // 0=LOW 1=MED 2=HIGH
    output reg        verify_hint,          // recommend verification
    output reg        cap_medium            // force-cap due to weak evidence
);

    always @* begin
        // -- Tier assignment policy (deterministic, auditable) --
        if (entailment_score >= ENT_STR &&
            (has_primary || (evidence_count >= 2 && evidence_independent)))
            tier = 2'd2;                                     // HIGH
        else if (entailment_score >= ENT_MED &&
                 (has_primary || evidence_count >= 1))
            tier = 2'd1;                                     // MEDIUM
        else
            tier = 2'd0;                                     // LOW

        // -- Verification hint --
        verify_hint = (tier <= 2'd1) ||
                      (tier == 2'd2 && cal_self_conf < CONF_HI);

        // -- Cap to MEDIUM when nothing is independently verified --
        cap_medium = !(has_primary || (evidence_count >= 2 && evidence_independent))
                     && (tier == 2'd2);
    end
endmodule
`default_nettype wire
