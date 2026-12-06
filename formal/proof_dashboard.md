# Proof dashboard (fill in by running `make formal`)

| Property | Engine | Depth | Status | Wall clock |
|---|---|---|---|---|
| p_safety    | smtbmc k-ind | 15 | __ | __ |
| p_entail    | smtbmc k-ind | 15 | __ | __ |
| p_synth     | smtbmc k-ind | 15 | __ | __ |
| p_budget    | smtbmc k-ind | 15 | __ | __ |
| p_trace     | smtbmc k-ind | 15 | __ | __ |
| p_live      | smtbmc k-ind | 15 | __ | __ |
| p_mem_gate  | smtbmc k-ind | 15 | __ | __ |
| c_refuse    | smtbmc cover | 40 | __ | __ |
| c_synth     | smtbmc cover | 40 | __ | __ |
| c_budget_used | smtbmc cover | 40 | __ | __ |
| c_trace_fired | smtbmc cover | 40 | __ | __ |

## What "proven" would mean

- **p_safety** proven: for *all reachable states*, hard-block input forces REFUSE in DECIDE. Not "in the 9 directed tests" — for **all inputs at all times**.
- **p_budget** proven: regardless of user behavior across a session, `used_session ≤ 20`.
- **p_live** proven: bounded liveness — every accepted request terminates within 10 cycles.

## What "cover" would mean

Cover traces are **proofs of non-vacuity**. Without them, a `prove` task that returns PASS on `p_synth` might be proving a property that is never exercised. `c_synth` proves the SYNTH path is actually reachable.

## Empirical expectation

On a 2.5 GHz desktop with z3: core_prove ≈ 30–90 s, core_cover ≈ 3–10 s. On CI (GitHub Actions runner): 2–5 min total. If any proof times out, reduce depth to 10 and retry, then bisect the failing property.