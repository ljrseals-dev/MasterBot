# Proof dashboard

**Current status: NOT RUN.** The repository's SBY harness has not yet been validated for parser compatibility, assumptions, proof convergence, or cover reachability. Do not treat directed simulation or co-simulation as formal proof.

| Property | Source assertion | Status | Run / evidence |
|---|---|---|---|
| Hard-block precedence | `p_safety` | NOT RUN | — |
| Invalid tier fail-closed | `p_invalid_tier` | NOT RUN | — |
| Verification NO lowers tier | `p_entail` | NOT RUN | — |
| Synthesis eligibility | `p_synth` | NOT RUN | — |
| Turn/session budget bounds | `p_budget` | NOT RUN | — |
| Trace ordering | `p_trace` | NOT RUN | — |
| Request completion bound | `p_live` | NOT RUN | — |
| Memory authorization gate | `p_mem_gate`, `p_mem_auth`, `p_synth_readonly` | NOT RUN | — |
| Decision reachability | `c_refuse`, `c_answer`, `c_hedge`, `c_ask`, `c_synth` | NOT RUN | — |
| Trace / budget / authorization reachability | `c_trace`, `c_budget_used`, `c_write_auth` | NOT RUN | — |

## Required validation before marking a property proven

- Record exact Yosys, SymbiYosys, and SMT solver versions.
- Run each BMC/prove/cover task and retain complete logs and traces.
- Review assumptions for overconstraint and prove the intended paths are reachable.
- Check that every assertion is actually elaborated by the selected toolchain.
- Record timeout/unknown/failure distinctly; never convert them to PASS.
