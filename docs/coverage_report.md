# Coverage report — masterbot_top

**Measured run:** GitHub Actions run [47698657435](https://github.com/ljrseals-dev/MasterBot/actions/runs/47698095541)  
**Commit:** `8685e157d12f70078e62eb8220989ebdcdcb7aaf`  
**Simulator:** Icarus Verilog 12.0

## Functional coverage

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
| Memory test errors | 0 | 0 | PASS |

## RTL/Python co-simulation

| Check | Result |
|---|---|
| Shared vectors | 111 (11 directed + 100 seeded random) |
| Verilator decision stream vs Python reference | 111/111 match |
| Result | PASS |

## Assertions and formal status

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

The formal harness is present and has been updated, but no SymbiYosys run is claimed. Do not interpret simulation coverage as a proof.
