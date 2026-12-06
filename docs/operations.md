# Operations runbook

This runbook describes demo-prototype signals and triage. It is not a production SRE specification.

## Events and response

| Event | Likely cause | Response |
|---|---|---|
| No `done` after an accepted request | FSM/reset/clock integration fault | Check reset release, clock, and that `req_valid` was accepted while idle. |
| No `trace_done` after a decision | Trace serializer not clocked or trace-start wiring broken | Check the three-byte serializer path and trace-valid stream. |
| `REFUSE` on malformed tier | Fail-closed invalid encoding | Correct the model-side tier mapping; do not weaken the hardware guard. |
| Verification not performed | Cache hit, unavailable verifier, or exhausted budget | Inspect verification trace code and budget counters. |
| Mutation command not accepted | No ANSWER/HEDGE authorization pulse or command not aligned | Synchronize the command with the one-cycle authorization pulse and submit only when `mem_cmd_ready` is asserted. |
| Protected memory READ/WRITE rejected | Protected storage is intentionally disabled pending authenticated encryption | Do not bypass `rsp_error`; do not store sensitive data in this prototype. |
| DELETE/WIPE response | Erasure operation completed for the latched tenant/address scope | Verify the request identity and retain the response/trace evidence. |
| SYNTH route selected | Missing tool + read-only + synthesis explicitly allowed | Confirm the sandbox is separately enforced by the host; RTL only gates route eligibility. |

## Suggested counters

- `masterbot_turns_total{decision}`
- `masterbot_verification_total{result}`
- `masterbot_budget_used_turn`
- `masterbot_budget_used_session`
- `masterbot_trace_packets_total`
- `masterbot_memory_mutations_authorized_total`
- `masterbot_memory_responses_total{error}`

These are suggested export names; no metrics exporter is implemented.

## Escalation

Treat any discrepancy between RTL decision, memory authorization, and trace packet as a correctness defect. Preserve the exact branch SHA, CI run ID, simulator/tool versions, and failing vector. Do not describe the prototype as production-ready while formal proof and calibration gates remain open.
