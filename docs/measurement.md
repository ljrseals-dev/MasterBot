# Measurement and verification dashboard

## Executed evidence on main

The latest successful main-branch validation before the memory-hardening PR:

- Commit: `08dcdcd2e4fcb930a3087ee308ea0f21eaebce16`
- GitHub Actions run: [47700307887](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700307887)
- Run number: 115
- Result: PASS for all configured steps.

| Stage | Command | Result | Evidence |
|---|---|---|---|
| RTL lint | `make lint` | PASS | Verilator, top `masterbot_top` |
| Core + memory simulation | `make sim` | PASS | Icarus; core and original memory-controller tests |
| Python reference / bridge | `make ref` | PASS | CLI smoke checks and 11 policy vectors |
| RTL/Python co-simulation | `make cosim` | PASS | 111/111 shared vectors (11 directed + 100 seeded random) |
| Generic synthesis | `make synth` | PASS | Yosys generic-cell statistics only |

The earlier measured hierarchy reported 1,088 generic cells. This is not mapped area, FPGA utilization, fmax, power, or physical-design evidence.

## Memory-hardening branch validation

- Branch: `engineering/issue-1-memory-hardening`
- PR: [#5](https://github.com/ljrseals-dev/MasterBot/pull/5)
- Run [47700503362](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700503362): PASS, including direct memory-bank isolation/TTL/erase regression.
- Run [47700738594](https://github.com/ljrseals-dev/MasterBot/actions/runs/47700738594): PASS, including memory CLI and model-emitter reference smoke checks.
- Run [47701089305](https://github.com/ljrseals-dev/MasterBot/actions/runs/47701089305): PASS; 111/111 differential vectors matched decision, memory authorization, all three trace bytes, and turn/session budget counters.
- Run [47701271410](https://github.com/ljrseals-dev/MasterBot/actions/runs/47701271410): PASS; memory controller ready-handshake regression.
- Run [47701860900](https://github.com/ljrseals-dev/MasterBot/actions/runs/47701860900): corrected formal harness rerun in progress at last inspection. 

The passing branch regression reports:
- Core TB: 0 errors; 11 trace packets / 33 bytes; six authorization pulses.
- Memory controller fail-closed test: 0 errors.
- Memory bank tenant-isolation / TTL / erase test: 0 errors.
- Python policy reference: 11/11.
- Memory CLI: 8/8.
- Verilator/Python decision co-simulation: 111/111.

## Pending / not run

| Stage | Status | Notes |
|---|---|---|
| SymbiYosys BMC/prove/cover | IN PROGRESS | The first attempt exposed a harness path/hierarchy defect; the corrected harness is running in CI. No proof result is claimed yet. |
| Calibration | NOT RUN | No fitted calibrator, held-out ECE, reliability diagram, tier precision, or NLI F1 result. |
| Physical implementation | NOT RUN | No P&R, timing closure, power, or silicon measurements. |
| Authenticated memory encryption | NOT IMPLEMENTED | Protected-memory READ/WRITE intentionally fail closed. |
| Independent security review | NOT RUN | No security certification or production approval is claimed. |

## Co-simulation scope limitation

The current co-simulation differentially compares decisions, memory authorization, all three trace bytes, and turn/session budget counters. Memory payload contents and erasure semantics are covered by separate directed memory-bank tests, not randomized memory co-simulation.

## Defect-to-enforcement map

| Defect | Mechanism | Current evidence |
|---|---|---|
| D1 — evidence tiers | Tier input and encoder; no softmax port | Lint/elaboration only |
| D2 — synthesis gate | Missing-tool + read-only + explicitly allowed checks | Directed route test; formal NOT RUN |
| D3 — memory provenance | Read-valid gate in memory bank; protected READ/WRITE disabled in controller | Memory-bank regression PASS |
| D4 — verification result | NO forces LOW; routing to ASK/HEDGE | Directed test; formal NOT RUN |
| D5 — escalation budget | Saturating per-turn/session counters | Lint/simulation; formal NOT RUN |
| D6 — policy constants | Explicit tier encoder and policy contract | Directed vectors; drift prevention remains open |
| D7 — safety precedence | Hard block checked before synthesis/answer routes | Directed test; formal NOT RUN |
| D8 — prompt secrecy | Model-side policy only | No RTL enforcement claim |
| D9 — clarification route | ASK decision encoding | Directed test |
| D10 — answer benign cases | ANSWER route for non-blocked high evidence | Directed test |
| D11 — trace | Three-byte serializer and completion marker | Directed trace test |
| D12 — versioning | Prompt and policy contract versioned as docs | Documentation only |

## Calibration ship gate

Do not treat the confidence tiers as empirically calibrated until a held-out evaluation reports:
- ECE target below 0.05,
- reliability diagrams,
- tier-wise precision,
- NLI threshold performance,
- data provenance and domain coverage.

See [calibration_study.md](calibration_study.md).
