# MasterBot

**Policy-enforcement RTL and model-side bridge research prototype.**

MasterBot separates model proposals from deterministic authorization. The model may classify intent and evidence; the RTL owns hard-block precedence, request capture, escalation accounting, synthesis eligibility, memory-write authorization, and trace emission.

## Current implementation status

- The core FSM captures request fields at acceptance and uses the captured values throughout the turn.
- Hard-block refusal precedes synthesis and all answer routes.
- Verification escalation is budgeted; the per-turn counter resets on each accepted request and the session counter saturates at its configured maximum.
- Adaptive synthesis is permitted only when a tool is missing, the proposed operation is read-only, and synthesis is explicitly allowed.
- Memory-write authorization is asserted only for ANSWER and HEDGE decisions. SYNTH is read-only.
- The top-level wrapper connects the decision trace serializer.
- The SoC wrapper now connects the real escalation budget and decision trace; WRITE, DELETE, and WIPE commands are gated by the core's one-cycle ANSWER/HEDGE authorization pulse.
- The Python reference model expresses the same turn-level policy contract.

These statements describe the intended RTL behavior. They are not a claim of formal proof, security certification, or deployment readiness.

## Quick start

Install Icarus Verilog, Verilator, Yosys, and Python 3.10+.

```sh
make lint
make sim
make ref
make cosim
make synth
```

`make formal` is a separate target. Its harness and properties still require tool-compatibility and non-vacuity review; do not treat a successful simulation as a formal proof.

## Repository layout

```
rtl/
  masterbot_core.v       # policy FSM
  masterbot_top.v        # FSM + budget + trace integration
  escalation_budget.v   # turn/session escalation counters
  trace_serializer.v    # fixed three-byte trace packet
  masterbot_soc.v        # broader SoC integration (under hardening)
  req_encode.v           # model-proposal tier encoder
  mem_*.v                # memory subsystem (security limitations below)
tb/
  tb_masterbot_full.v    # directed core policy tests
  tb_mem_ctrl.v          # memory controller tests
python/
  masterbot_ref.py       # turn-level policy reference
  cosim.py               # shared vectors and RTL/Python comparison
cosim/
  sim_main.cpp           # Verilator cycle driver
  model_emitter.py       # model-side request proposal
  memory_cli.py          # memory command parser
formal/                  # SymbiYosys harness and property files
constraints/timing.sdc    # unvalidated demo clock/IO constraints
docs/                    # prompt, policy contract, bring-up plan, review, calibration
```

## Documentation

- [MasterBot system prompt v1.2](docs/masterbot_system_prompt_v1.2.md)
- [Executable policy contract v1](docs/policy_contract.md)
- [Architecture](docs/architecture.md)
- [Integration guide](docs/integration.md)
- [Operations runbook](docs/operations.md)
- [Measured coverage report](docs/coverage_report.md)
- [Measurement dashboard](docs/measurement.md)
- [Honest limitations](docs/honest_limits.md)

The prompt is the model-side behavior contract. The policy contract is authoritative for deterministic RTL behavior; known gaps between the prompt and hardware remain explicit limitations.

## Trace packet

The serializer emits one byte per cycle after a trace start:

| Byte | Encoding |
|---|---|
| 0 | `{1'b1, intent[2:0], high_stakes, evidence_tier[1:0], memory_write}` |
| 1 | `{verification[2:0], synth, safety[2:0], 1'b0}` |
| 2 | `8'h5A` end marker |

The packet has no ready/backpressure input. The consumer must accept one byte per asserted `trace_valid` cycle.

## Security and engineering limitations

- `rtl/mem_crypto.v` is an XOR placeholder, **not encryption**. It provides no authenticated encryption, integrity, nonce management, or replay protection.
- The memory command interface has no ready/accept handshake and uses live command fields during multi-cycle operations; mutating commands must be synchronized to the authorization pulse and must not be held across controller re-entry.
- The memory controller, tenant isolation, wipe behavior, TTL semantics, and Python command parser remain under hardening.
- Model-side intent and entailment are untrusted inputs. The hardware enforces routing rules on those inputs; it cannot prove the model classified them correctly.
- Calibration has not been fitted or evaluated on held-out data.
- Formal proof, co-simulation, physical timing, area, and power results are not claimed unless accompanied by actual run artifacts.

## Validation policy

CI is configured to fail on lint, simulation, reference-model, or synthesis failures. The SDC is a placeholder and is not consumed by the generic Yosys synthesis script. Formal verification is reported separately until the current harness is validated against the selected SymbiYosys toolchain. The co-simulation target compares the Verilator decision stream against shared vectors generated by the Python reference. Unexecuted checks must remain marked **NOT RUN**.

This is a demo-grade research prototype, not a certified or production-ready security boundary.
