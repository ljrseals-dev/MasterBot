# Measurement and verification dashboard

## Executed evidence

The latest completed full CI run before the co-simulation target was added:

- Commit: `91f96003b4c3d275dda3b59b015f3969a2590686`
- GitHub Actions run: [47698095541](https://github.com/ljrseals-dev/MasterBot/actions/runs/47698095541)
- Result: PASS for every configured job step.

| Stage | Command | Result | Evidence |
|---|---|---|---|
| RTL lint | `make lint` | PASS | Verilator 5.020, top `masterbot_top` |
| Core + memory simulation | `make sim` | PASS | Icarus 12.0; core 0 errors, memory 0 errors |
| Decision coverage | Directed testbench | PASS | REFUSE=2, ANSWER=3, HEDGE=3, ASK=2, SYNTH=1 |
| Trace | Directed testbench | PASS | 11 packets, 33 bytes |
| Memory authorization | Directed testbench | PASS | 6 ANSWER/HEDGE pulses; SYNTH/ASK/REFUSE do not authorize |
| Python reference | `make ref` | PASS | 11/11 policy vectors |
| Generic synthesis | `make synth` | PASS | Yosys 0.33; SoC hierarchy 1,088 generic cells |

The 1,088 generic-cell result is a Yosys synthesis statistic only. It is not a mapped area, FPGA utilization, fmax, power, or physical-design result.

## Pending / not run

| Stage | Status | Notes |
|---|---|---|
| Verilator/Python co-simulation | PENDING | Target added after the completed run above; awaiting a CI run on the new commit. |
| SymbiYosys BMC/prove/cover | NOT RUN | Harness updated, but no formal tool execution is claimed. |
| Calibration | NOT RUN | No fitted calibrator, held-out ECE, reliability diagram, tier precision, or NLI F1 result. |
| Physical implementation | NOT RUN | No P&R, timing closure, power, or silicon measurements. |
| Security validation of memory crypto | BLOCKED | Current XOR placeholder is not encryption. |

## Decision coverage contract

The directed RTL testbench requires at least one hit in each decision bucket. Current measured hits are shown above. It also requires 11 completed trace packets, 33 trace bytes, and six memory-write authorization pulses.

## Defect-to-enforcement map

| Defect | Mechanism | Current evidence |
|---|---|---|
| D1 — evidence tiers | Tier input and encoder; no softmax port | Lint/elaboration only |
| D2 — synthesis gate | Missing-tool + read-only + explicitly allowed checks | Directed route test; formal NOT RUN |
| D3 — memory provenance | Read-valid gate in memory bank | Memory directed test |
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
