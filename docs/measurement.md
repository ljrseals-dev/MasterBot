# Measurement dashboard

Everything in the package is code that would run; this table is the accountability structure.

| Layer        | What's measured                          | Method                      | Status in this package      |
|--------------|------------------------------------------|-----------------------------|-----------------------------|
| Prompt       | Feature coverage, clarity                | LLM-as-judge                | Predicted 9.4 / 9.0         |
| FSM          | D2, D4, D5, D7, D11, liveness            | SymbiYosys k-induction      | Harness + props written     |
| FSM          | Reachability of all decisions            | cover properties            | 5 covers written            |
| Memory       | D3 provenance, TTL, tenant               | Directed TB                 | 6 directed cases            |
| Encoder      | Tier policy correctness                  | Python + co-sim             | Policy mirrored             |
| Calibration  | ECE, reliability diagram                 | Isotonic fit + held-out     | NOT DONE — required         |
| Area/fmax    | Synthesis                                | Yosys + PnR                 | Extrapolated only           |

## The 12 defects, mapped to enforcement

| Defect | Prompt-only fix          | RTL enforcement                          | Formal/TB evidence   |
|--------|--------------------------|------------------------------------------|----------------------|
| D1     | Evidence tiers           | No softmax port exists structurally      | Elaboration          |
| D2     | §3.1 gating              | p_synth + synth_used conditions          | Formal               |
| D3     | Provenance               | rd_valid gate in mem_bank                | TB T1–T3             |
| D4     | Entailment-wins          | p_entail + eff_tier logic                | Formal               |
| D5     | Budget                   | escalation_budget counters               | Formal + TB          |
| D6     | Undefined C_p,C_d        | Replaced by req_encode policy            | Structural           |
| D7     | Precedence ladder        | FSM state order                          | Formal + TB          |
| D8     | Secrecy                  | Model-side only                          | —                    |
| D9     | Clarifying policy        | D_ASK path only                          | TB T2/T3             |
| D10    | Answer benign            | D_ANSWER path                            | TB T9                |
| D11    | Trace                    | trace_serializer + p_trace               | Formal               |
| D12    | Versioning               | `define` header / version tags           | Structural           |

11 of 12 defects have an enforcement mechanism. D8 (prompt secrecy) is model-side by nature.
