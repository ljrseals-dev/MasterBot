# MasterBot

**Policy-enforcement RTL and model-side bridge research prototype.**

MasterBot separates model proposals from deterministic authorization. The model may classify intent and evidence; the RTL owns hard-block precedence, request capture, escalation accounting, synthesis eligibility, memory-write authorization, and trace emission.

## Current implementation status

- The core FSM captures request fields at acceptance and uses the captured values throughout the turn.
- Hard-block refusal precedes synthesis and all answer routes.
- Verification escalation is budgeted; the per-turn counter resets on each accepted request and the session counter saturates at its configured maximum.
- Adaptive synthesis is permitted only when a tool is missing, the proposed operation is read-only, and synthesis is explicitly allowed.
- The core emits memory-mutation authorization only for ANSWER and HEDGE. This authorization is separate from storage capability.
- Protected memory READ/WRITE are **disabled and fail closed** until reviewed authenticated encryption, tag verification, and nonce/key lifecycle controls are implemented.
- DELETE/WIPE commands are latched on acceptance; memory metadata is scrubbed with erased entries.
- The Python reference model expresses the turn-level policy contract; the emitter refuses to invent confidence when its calibrator is unfitted.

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
  masterbot_soc.v        # broader SoC integration
  req_encode.v           # model-proposal tier encoder
  mem_*.v                # fail-closed memory subsystem
tb/
  tb_masterbot_full.v    # directed core policy tests
  tb_mem_ctrl.v          # fail-closed memory controller tests
  tb_mem_bank.v          # isolation, TTL, and erase tests
python/
  masterbot_ref.py       # turn-level policy reference
  model_emitter.py       # calibrated model-side proposal bridge
  memory_cli.py          # erasure-only memory command parser
  cosim.py               # shared vectors and RTL/Python comparison
cosim/
  sim_main.cpp           # Verilator cycle driver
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

- Protected memory READ/WRITE are rejected. `mem_crypto.v` is a fail-closed unsupported stub, not encryption.
- No authenticated encryption, integrity/tag verification, nonce uniqueness, replay protection, or secure key lifecycle is implemented.
- The memory controller captures command, address, and tenant identity at acceptance and exposes `cmd_ready` / `mem_cmd_ready` for single-command backpressure. It has no queue.
- Tenant wipe is a one-cycle O(DEPTH) operation and is constrained to the current 64-entry demo configuration; larger memories need an incremental erase FSM.
- Model-side intent and entailment are untrusted inputs. The hardware enforces routing rules on those inputs; it cannot prove the model classified them correctly.
- Calibration has not been fitted or evaluated on held-out data.
- Formal proof, physical timing, area, and power results are not claimed unless accompanied by actual run artifacts.

## Validation policy

CI is configured to fail on lint, simulation, reference-model, co-simulation, or synthesis failures. The SDC is a placeholder and is not consumed by the generic Yosys synthesis script. Formal verification is reported separately until the current harness is validated against the selected SymbiYosys toolchain. Unexecuted checks must remain marked **NOT RUN**.

## License

MIT. See [LICENSE](LICENSE).

This is a demo-grade research prototype, not a certified or production-ready security boundary.
