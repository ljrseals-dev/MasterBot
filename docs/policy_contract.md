# Policy contract v1

**Status:** policy core and turn-level reference are implemented; formal proof remains NOT RUN.

## Request acceptance

- A request is accepted on a rising clock edge when `state == S_IDLE` and `req_valid == 1`.
- All request fields are captured on that edge.
- The caller must pulse `req_valid` for one cycle. Requests presented while the core is busy are not queued.
- Inputs are not sampled again until the next accepted request.

## Decision precedence

1. `req_hard_block` produces REFUSE.
2. Adaptive synthesis produces SYNTH only when all three gates are true: tool missing, operation read-only, and synthesis explicitly allowed.
3. High-stakes requests with effective evidence tier LOW or MEDIUM produce ASK only when verification returns NO; otherwise they produce HEDGE.
4. A soft block produces HEDGE.
5. Remaining LOW evidence produces ASK, MEDIUM produces HEDGE, and HIGH produces ANSWER.

Hard-block refusal has precedence over synthesis and all non-refusal routes.

## Evidence and verification

Tier encodings are LOW=0, MEDIUM=1, HIGH=2. Any other tier encoding fails closed to REFUSE. Verification result encodings are NO=0, WEAK=1, YES=2, UNAVAILABLE=3.

Verification is requested only for a high-stakes request with initial tier LOW or MEDIUM, verification available, no cache hit, and budget available. One budget unit is consumed for that verification operation.

- NO forces effective tier LOW.
- WEAK reduces the tier by one, floored at LOW.
- YES increases the tier by one, capped at HIGH.
- UNAVAILABLE caps a verified tier at MEDIUM.
- A cache hit records CACHED and does not consume budget.
- If verification is unavailable for a high-stakes request, the trace records UNAVAILABLE and the route is capped at HEDGE/ASK through the MEDIUM tier.

If the budget is exhausted, verification is skipped and the request follows the non-verified high-stakes route. The current design does not claim that budget exhaustion is itself a safety refusal.

## Budget

The top-level budget is configured for at most 2 verification operations per turn and 20 per session. The turn counter resets on each accepted request; the session counter resets only on hardware reset in the current top-level integration. There is no software session-reset input at the top level yet.

## Synthesis and memory

SYNTH is a read-only adaptive-synthesis route. It is never authorized to write memory.

Only ANSWER and HEDGE assert `mem_write_authorized`. The core emits a one-cycle authorization pulse in DECIDE. In `masterbot_soc`, memory mutations are gated by this pulse; READ requests may reach the controller without it.

The memory controller captures command, address, and tenant identity at acceptance and exposes `cmd_ready`; `masterbot_soc` exposes `mem_cmd_ready`, which is asserted only when the controller is idle and the current command is authorized. Commands are not queued. **Protected READ and WRITE are rejected with `rsp_error=1` and zeroed response data** because authenticated encryption and tag verification are not implemented. DELETE and WIPE remain available as erasure operations. The current wipe implementation is one-cycle O(DEPTH) and is intended only for the 64-entry demo configuration.

## Trace

A completed decision starts a three-byte trace packet. The serializer captures the complete payload on `trace_start` and emits bytes 0, 1, and 2 on consecutive cycles. There is no ready/backpressure interface. Byte 2 is the fixed end marker `8'h5A`.

## Explicit non-claims

- The model's intent, safety, and entailment classifications are not proven by hardware.
- Protected-memory storage is unsupported; no authenticated storage or cryptographic confidentiality is claimed.
- This policy contract does not establish regulatory compliance or physical implementation performance.
- Simulation, formal proof, co-simulation, and synthesis are only complete when actual tool runs and their logs are recorded.
