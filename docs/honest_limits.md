# Honest limits of this package

**Status:** demo-grade research prototype. The functional core, directed tests, Python reference, co-simulation, and generic synthesis flow are under active validation. None of this is certification or a production security boundary.

## Verified by current CI

The latest completed full validation run before co-simulation integration is recorded in GitHub Actions run 47698095541 (commit 91f96003b4c3d275dda3b59b015f3969a2590686):

- Verilator lint: PASS.
- Icarus core and memory simulations: PASS.
- Core directed tests: 11 requests; decision buckets REFUSE=2, ANSWER=3, HEDGE=3, ASK=2, SYNTH=1; 11 trace packets / 33 bytes; 6 memory-write authorization pulses; 0 errors.
- Memory controller directed test: 0 errors.
- Python reference: 11/11 vectors PASS.
- Yosys generic synthesis: PASS; SoC hierarchy reports 1,088 generic cells. This is not mapped area, timing, power, or physical implementation data.

Co-simulation was added after that run and remains pending a CI result. Formal proof is not included in the passing CI workflow.

## Remaining limitations

1. **No formal proof has been run.** The SymbiYosys harness and assertions are source artifacts only. Tool compatibility, proof convergence, assumptions, and cover reachability still need an actual SBY run.
2. **No physical implementation results exist.** Yosys generic cell counts are not FPGA LUT/BRAM utilization, standard-cell area, fmax, power, or routed timing.
3. **Memory crypto is insecure.** `mem_crypto.v` is an XOR placeholder. It provides no authenticated encryption, tag verification, nonce uniqueness, replay protection, or secure key lifecycle. Never use it for sensitive or production data.
4. **Memory read path is not a cryptographic round trip.** The controller does not perform authenticated decrypt/tag verification before returning plaintext. This must be fixed before protected storage can be claimed.
5. **Memory commands are not latched.** The controller reads live command fields throughout multi-cycle operations and has no ready/accept handshake. Callers must keep fields stable and must not hold valid across controller re-entry.
6. **Tenant wipe is not scalable.** `mem_bank.v` wipes all matching entries in one cycle (O(DEPTH)); production needs an incremental erase FSM and interruption/recovery semantics.
7. **Delete/wipe metadata zeroization is incomplete.** Data and valid bits are cleared, but provenance, tenant, confidence, and expiry metadata are not fully scrubbed.
8. **The memory controller is single-command.** There is no queue, concurrency/backpressure protocol, or hardware list iterator.
9. **Calibration is not complete.** The calibrator has not been fitted and evaluated on held-out data. ECE, reliability diagrams, tier precision, and NLI threshold validation are NOT RUN.
10. **The model-side classifier remains untrusted.** Hardware applies policy to the supplied intent, tier, and verification result; it cannot prove those classifications are correct or that the verifier is an independent model family.
11. **The prompt and RTL are not generated from one source.** Policy constants and semantics can drift. The policy contract documents the current RTL behavior; a generator or shared machine-readable policy source is future work.
12. **Adaptive-synthesis sandboxing is host-side.** RTL gates eligibility based on missing-tool, read-only, and allowed inputs. It does not implement CPU/memory quotas, egress isolation, ephemeral filesystem, subprocess restrictions, or memory-access isolation.
13. **The SoC memory mutation gate is pulse-scoped.** WRITE/DELETE/WIPE require the one-cycle ANSWER/HEDGE authorization pulse. There is no queue or explicit command handshake; external integration must synchronize carefully.
14. **This is not a compliance artifact.** No NIST AI RMF mapping, EU AI Act technical documentation, independent threat model, security certification, or deployment approval is claimed.

## Secrecy / crypto critical note

Any production replacement for `mem_crypto` must:
- use reviewed authenticated encryption (for example AES-GCM or ChaCha20-Poly1305),
- verify the authentication tag before any plaintext is returned,
- fail closed on authentication failure,
- guarantee nonce uniqueness under the key,
- define key rotation, revocation, zeroization, and tenant binding,
- include known-answer, negative-tag, replay, and fault-injection tests.

Until those requirements are implemented and independently reviewed, the memory subsystem must be treated as non-secure demo scaffolding.
