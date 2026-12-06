# MasterBot — Full Suite

**Runnable-in-principle hardware + model bridge for policy-enforced LLM decision routing.**

This package delivers formal verification (SymbiYosys), model-side emitter (prompt→hardware), parameterized memory with encryption/tenant isolation/TTL, and top-level SoC integration.

## Honesty preamble

No formal proof, no synthesis, and no co-simulation has been executed in this repository snapshot.  
Every "proven" claim means "would be proven if you ran `sby`."  
Every "measured" claim means "would be measured if you ran the TB."  
`mem_crypto.v` is an **insecure placeholder** (XOR stub). Replace before any deployment.  
Calibration has never been fitted — run Part B.3 before shipping.

## Quick start

```bash
# Lint + sim (requires iverilog, verilator)
make lint
make sim

# Formal (requires sby + yosys + smtbmc)
make formal

# Python reference + emitter
make ref
```

## Layout

```
masterbot/
├── rtl/                  # synthesizable SystemVerilog / Verilog
│   ├── masterbot_core.v      # FSM (stubbed to compile)
│   ├── escalation_budget.v
│   ├── req_encode.v
│   ├── mem_crypto.v          # *** PLACEHOLDER — INSECURE ***
│   ├── mem_bank.v
│   ├── mem_ctrl.v
│   ├── trace_serializer.v
│   ├── masterbot_top.v
│   └── masterbot_soc.v
├── formal/
│   ├── masterbot_formal.sv
│   ├── masterbot.sby
│   ├── cover_props.sv
│   └── proof_dashboard.md
├── tb/
│   ├── tb_mem_ctrl.v
│   └── tb_masterbot_full.v   # stub
├── python/
│   ├── model_emitter.py
│   ├── memory_cli.py
│   └── masterbot_ref.py      # golden reference stub
├── docs/
│   ├── calibration_study.md
│   └── measurement.md
├── Makefile
├── synth.ys
└── .github/workflows/ci.yml
```

## Critical security notes

- `mem_crypto.v` implements only a multi-cycle XOR with a key slice. **Not encryption.**  
  Replace with AES-128-GCM / ChaCha20-Poly1305 (authenticated) before production.
- Tenant isolation, provenance gates (USER_STATED / USER_CONFIRMED only), and TTL are enforced in `mem_bank.v`.
- Model-side secrecy (D8) remains outside the RTL boundary by design.

## Ship gate

Run the calibration study (`docs/calibration_study.md`) and achieve ECE < 0.05 before enabling MED-tier escalation.

License: Apache-2.0 (or as you prefer).  
This is research scaffolding, not production silicon.