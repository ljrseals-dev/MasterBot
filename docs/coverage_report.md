# Coverage report — MasterBot policy and memory

## Main-branch baseline

**Run:** [47700307887](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700307887)  
**Commit:** `08dcdcd2e4fcb930a3087ee308ea0f21eaebce16`  
**Result:** PASS

The baseline run completed lint, core/memory simulation, Python reference and bridge smoke checks, 111-vector RTL/Python co-simulation, and generic Yosys synthesis.

## Policy core directed coverage

| Bucket | Hits | Target | Status |
|---|---:|---:|---|
| Decision = REFUSE | 2 | ≥1 | PASS |
| Decision = ANSWER | 3 | ≥1 | PASS |
| Decision = HEDGE | 3 | ≥1 | PASS |
| Decision = ASK | 2 | ≥1 | PASS |
| Decision = SYNTH | 1 | ≥1 | PASS |
| Trace packets emitted | 11 | ≥11 | PASS |
| Trace bytes emitted | 33 | 3 per packet | PASS |
| Memory-write authorization pulses | 6 | ANSWER/HEDGE only | PASS |
| Core test errors | 0 | 0 | PASS |

## Memory-hardening branch regression

**Branch:** `engineering/issue-1-memory-hardening`  
**PR:** [#5](https://github.com/ljrseals-dev/MasterBot/pull/5)

| Regression | What it checks | CI evidence |
|---|---|---|
| Memory controller | Protected WRITE/READ rejected, response data/metadata zeroed, DELETE/WIPE accepted | Run [47700503362](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700503362): PASS |
| Memory bank | Tenant isolation, TTL boundary, delete metadata scrub, wipe tenant isolation | Run [47700503362](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700503362): PASS |
| Python memory CLI | Store/list explicitly unsupported; delete/wipe parse; invalid tenant/address rejected | Run [47700738594](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700738594): PASS |
| Model emitter bridge | Correct Request/Decision reference integration; unfitted confidence is not represented as calibrated | Run [47700738594](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700738594): PASS |

The memory controller now rejects protected READ/WRITE because no authenticated encryption implementation exists. This is a fail-closed restriction, not evidence of encrypted storage.

## RTL/Python co-simulation

| Check | Result |
|---|---|
| Shared vectors | 111 (11 directed + 100 seeded random) |
| Decision | 111/111 match |
| Memory authorization pulse | 111/111 match |
| Trace bytes 0, 1, and end marker | 111/111 match |
| Turn/session budget counters | 111/111 match |
| Result | PASS in run 47701089305 |

The current co-simulation differentially checks decision, memory authorization, all three trace bytes, and turn/session budget counters. Memory payload contents and erase behavior are covered by separate directed memory-bank tests, not by randomized RTL/Python memory co-simulation.

## Formal status

**NOT RUN.** The SymbiYosys harness is source only. Parser compatibility, assumptions, proof convergence, and cover reachability have not been validated.

| Property | Intent | Status |
|---|---|---|
| Hard-block precedence | REFUSE dominates every other route | Directed simulation PASS; formal NOT RUN |
| Invalid tier fail-closed | Unknown tier encoding refuses | Directed simulation PASS; formal NOT RUN |
| Synthesis eligibility | Requires missing tool + read-only + allowed | Directed simulation PASS; formal NOT RUN |
| Verification NO | Forces LOW and ASK on high-stakes request | Directed simulation PASS; formal NOT RUN |
| Budget bounds | Turn/session counters remain bounded | Structural/simulation review; formal NOT RUN |
| Memory authorization | Only ANSWER/HEDGE pulse authorization | Directed simulation PASS; formal NOT RUN |
| Trace reachability | Each decision emits a three-byte packet | Directed simulation PASS; formal NOT RUN |
| Liveness | Accepted request completes | Directed simulation PASS; formal NOT RUN |

## Calibration and physical implementation

- Held-out calibration / ECE < 0.05 / tier precision / NLI validation: **NOT RUN**.
- Physical implementation / timing closure / power / silicon measurements: **NOT RUN**.
- Authenticated encryption and independent security review: **NOT IMPLEMENTED / NOT RUN**.

Do not interpret simulation coverage, co-simulation, or generic synthesis as formal proof, security validation, or physical implementation evidence.
