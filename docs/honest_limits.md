# Honest limits of this package

**Status:** demo-grade research prototype. The policy core, directed tests, Python reference, co-simulation, and generic synthesis flow have CI evidence. None of this is certification or a production security boundary.

## Verified by current CI

The latest successful run on the current main merge is GitHub Actions run 47699762342 (run number 115, commit 08dcdcd2e4fcb930a3087ee308ea0f21eaebce16):

- Verilator lint: PASS.
- Icarus core and memory simulations: PASS.
- Python reference and bridge smoke checks: PASS.
- RTL/Python co-simulation: PASS, 111/111 shared vectors across decision, memory authorization, three trace bytes, and turn/session budget counters (branch CI).
- Yosys generic synthesis: PASS. The earlier measured hierarchy reported 1,088 generic cells; this is not mapped area, timing, power, or physical implementation data.

The run did not execute formal verification or calibration.

## Remaining limitations

1. **No formal proof has been run.** The SymbiYosys harness and assertions are source artifacts only. Tool compatibility, proof convergence, assumptions, and cover reachability still need an actual SBY run.
2. **No physical implementation results exist.** Yosys generic cell counts are not FPGA LUT/BRAM utilization, standard-cell area, fmax, power, or routed timing.
3. **Protected memory is disabled.** READ and WRITE commands fail closed. `mem_crypto.v` is a compatibility stub that returns no data and never asserts valid; it is not encryption.
4. **No authenticated encryption exists.** There is no tag verification, nonce uniqueness, replay protection, or secure key lifecycle. Do not enable protected-memory operations until a reviewed AEAD core and negative-tag/nonce tests exist.
5. **Memory commands are latched, not queued.** Command, address, and tenant identity are captured on acceptance. `cmd_ready` / `mem_cmd_ready` provides single-command backpressure; there is no command queue.
6. **Tenant wipe is bounded only by the demo configuration.** `mem_bank.v` performs one-cycle O(DEPTH) erase and is intended for 64 entries. Larger memories need an incremental erase FSM and interruption/recovery semantics.
7. **Erase metadata is scrubbed.** Delete and wipe clear data, tenant, provenance, confidence, expiry, and valid metadata. This is RTL behavior, not a claim about physical remanence in a fabricated memory macro.
8. **The memory controller is single-command.** `cmd_ready` exposes availability, but there is no queue, concurrency protocol, or hardware list iterator.
9. **Calibration is not complete.** The calibrator has not been fitted and evaluated on held-out data. ECE, reliability diagrams, tier precision, and NLI threshold validation are NOT RUN. Keep escalation ship-gated until ECE < 0.05 is measured on the specified held-out data.
10. **The model-side classifier remains untrusted.** Hardware applies policy to the supplied intent, tier, and verification result; it cannot prove those classifications are correct or that the verifier is an independent model family.
11. **The prompt and RTL are not generated from one source.** Policy constants and semantics can drift. The policy contract documents the current RTL behavior; a generator or shared machine-readable policy source is future work.
12. **Adaptive-synthesis sandboxing is host-side.** RTL gates eligibility based on missing-tool, read-only, and allowed inputs. It does not implement CPU/memory quotas, egress isolation, ephemeral filesystem, subprocess restrictions, or memory-access isolation.
13. **The SoC memory mutation gate is pulse-scoped.** WRITE/DELETE/WIPE require the one-cycle ANSWER/HEDGE authorization pulse. The memory controller latches identity fields but does not queue commands.
14. **This is not a compliance artifact.** No NIST AI RMF mapping, EU AI Act technical documentation, independent threat model, security certification, or deployment approval is claimed.

## Requirements before protected storage

Any future replacement for `mem_crypto` must:
- use independently reviewed authenticated encryption (for example AES-GCM or ChaCha20-Poly1305),
- verify the authentication tag before any plaintext is returned,
- fail closed on authentication failure,
- guarantee nonce uniqueness under the key,
- define key rotation, revocation, zeroization, and tenant binding,
- include known-answer, negative-tag, replay, and fault-injection tests.

Until those requirements are implemented and independently reviewed, protected-memory operation must remain disabled.
