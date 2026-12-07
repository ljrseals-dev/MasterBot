# MasterBot — Full Suite

**Runnable-in-principle hardware + model bridge for policy-enforced LLM decision routing.**

This package delivers formal verification (SymbiYosys), model-side emitter (prompt→hardware), parameterized memory with encryption/tenant isolation/TTL, and top-level SoC integration.

## Honesty preamble

No formal proof, no synthesis, and no co-simulation has been executed in this repository snapshot.  
Every "proven" claim means "would be proven if you ran `sby`."  
Every "measured" claim means "would be measured if you ran the TB."  
`mem_crypto.v` is now AES-128-GCM (multi-cycle, tag-checked) but **not side-channel hardened** and not security-reviewed.  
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

`python/gcm_vectors_check.py` confirms the crypto testbench's expected values against an independent AES-GCM implementation (this passed). The RTL itself still has not been simulated.

## Layout

```
masterbot/
├── rtl/                  # synthesizable SystemVerilog / Verilog
│   ├── masterbot_core.v      # FSM (stubbed to compile)
│   ├── escalation_budget.v
│   ├── req_encode.v
│   ├── mem_crypto.v          # AES-128-GCM, authenticated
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
│   ├── tb_mem_crypto.v       # NIST GCM TC2 + 64-bit vectors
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

- `mem_crypto.v` implements AES-128-GCM (no AAD, nonce = {counter, addr}). The S-box is computed combinationally and nothing is masked: get a security and side-channel review before deployment.
- Tenant isolation, provenance gates (USER_STATED / USER_CONFIRMED only), and TTL are enforced in `mem_bank.v`.
- Model-side secrecy (D8) remains outside the RTL boundary by design.

## Ship gate

Run the calibration study (`docs/calibration_study.md`) and achieve ECE < 0.05 before enabling MED-tier escalation.

License: Apache-2.0 (or as you prefer).  
This is research scaffolding, not production silicon.