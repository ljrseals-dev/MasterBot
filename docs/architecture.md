# Architecture

## Trust boundary

The model-side emitter is an untrusted proposal source. It supplies intent, evidence tier, verification availability/result, tool availability, and synthesis eligibility. It cannot directly authorize a memory mutation or override a hard block.

The RTL owns deterministic routing and authorization. Hardware does not establish that the model's intent or entailment classification is factually correct; that remains a model/calibration responsibility.

## Request-to-decision flow

1. The caller pulses `req_valid` while the core is idle.
2. The core captures every request field in the acceptance cycle.
3. Hard block and malformed evidence-tier encodings are checked first.
4. Eligible high-stakes LOW/MEDIUM requests consume an escalation-budget unit and enter verification handling.
5. The FSM applies the synthesis gate and evidence/soft-block routing.
6. DECIDE emits a one-cycle memory-mutation authorization pulse for ANSWER/HEDGE only and starts the trace.
7. DONE pulses after the decision; the trace serializer finishes its three-byte packet independently.

## Modules

- `masterbot_core.v`: request-latched policy FSM.
- `escalation_budget.v`: per-turn and per-session verification counters.
- `masterbot_top.v`: policy core, budget, and trace integration.
- `masterbot_soc.v`: request encoder, policy core, budget, memory command gate, and trace serializer.
- `trace_serializer.v`: atomic payload capture and three-byte packet emission.
- `req_encode.v`: deterministic model-proposal tier encoder.
- `mem_ctrl.v`: latches command/address/tenant; exposes a ready handshake; rejects protected READ/WRITE; retains DELETE/WIPE.
- `mem_bank.v`: tenant/provenance/TTL gates and data/metadata scrubbing.
- `mem_crypto.v`: fail-closed unsupported compatibility stub; not connected as an encryption path.

## Memory safety posture

Protected storage is disabled. The memory controller cannot accept plaintext writes or return stored plaintext until an authenticated-encryption implementation, tag verification, nonce uniqueness, key lifecycle, and negative authentication tests have been integrated and independently validated. DELETE/WIPE remain available for erasure, using command identity captured at acceptance. The current one-cycle wipe is limited to the 64-entry demo configuration.

## Trace protocol

See [policy_contract.md](policy_contract.md) for byte encodings and cycle semantics.
