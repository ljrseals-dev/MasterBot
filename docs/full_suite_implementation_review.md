# Full-suite implementation review

**Status:** static source review only. No formal proof, simulation, synthesis, lint, or co-simulation was executed for this review.

This review records why the current tree must not yet be described as a complete, verified, tenant-isolated encrypted SoC. It is an implementation gate, not a replacement for the requested engineering work.

## Baseline

- Reviewed branch: `main`
- Reviewed commit: `ebc5db286ca877caa422b3e7d9ec08737e52c4b6`
- Feature branch created for follow-up: `feature/full-suite-hardening`
- Existing source already contains the formal harness, model emitter, memory CLI, memory RTL, SoC wrapper, directed testbenches, Makefile, and CI workflow.

## P0 — correctness and security blockers

### Core FSM

1. `rtl/masterbot_core.v` labels itself a stub. `req_soft_block`, `req_verif_available`, `req_intent`, `req_high_stakes`, and `req_cache_hit` do not participate in decision logic. The current design therefore does not implement the full policy surface implied by the port list.
2. The hard-block path sets REFUSE before DECIDE, but the trace fields are not latched with the request. Trace metadata reads live request inputs later in the FSM.
3. `trace_memory_write` captures the prior-cycle value of `mem_write_authorized` because both are assigned nonblocking in the same sequential process. The trace can therefore report the wrong write authorization.
4. The budget is consumed for ordinary ANSWER/HEDGE/ASK outcomes, not just a specifically defined escalation operation. This may be intended, but the policy contract and reference model must state it explicitly.
5. `masterbot_ref.py` mirrors the simplified skeleton, not a complete independent policy specification. Parity against the current RTL is not proof that the policy is correct.

### SoC integration

1. `rtl/masterbot_soc.v` ties `bud_allow` to constant 1, bypassing the budget enforcement that exists in `masterbot_top.v`.
2. The SoC drops all core trace signals and ties `trace_start` and trace payload inputs to constants. The exposed trace output is not connected to actual decisions.
3. `mem_write_authorized` is declared but not used to authorize or trigger a memory command. The comment explicitly leaves that connection for production.
4. The request-side `verify_hint` and `cap_medium` outputs from `req_encode` are unused. The encoder's cap output does not affect the tier sent to the core.

### Memory subsystem

1. `rtl/mem_crypto.v` is XOR with key material and an entry identifier. It is not encryption and provides no authentication, integrity, tag verification, nonce management, or replay protection.
2. `rtl/mem_ctrl.v` encrypts the write payload but does not invoke a decrypt operation for reads. A successful read returns the stored bank data directly, so the current write/read path cannot satisfy plaintext round-trip semantics once real encryption is substituted.
3. Memory command fields are read directly from live command inputs throughout the multi-cycle controller operation; the command is not latched on acceptance. Changing inputs while busy can change the in-flight transaction.
4. `mem_bank.v` stores `wr_ttl` as an absolute expiry tick and compares it to `rd_now`; the interface comment calls it a TTL duration. The contract and conversion point are ambiguous. The current test passes an absolute expiry value.
5. The bank's wipe is a single-cycle loop over all entries. It is not a scalable incremental erase engine, and its reset input is unused.
6. Delete and wipe clear the data and valid bit but retain tenant/provenance/confidence/expiry metadata. A later security review must define whether metadata zeroization is required.
7. The controller does not implement a list/scan operation. The Python parser returns a symbolic `list` command that has no matching hardware command encoding.

### Model emitter and command parser

1. `model_emitter.py` duplicates tier thresholds and policy from `req_encode.v`; no generated source or executable parity test prevents drift.
2. The emitter counts all retrieved sources but scores only the first four. The independence helper treats missing domains as the same literal `?`, and does not canonicalize registrable root domains.
3. A source marked primary can promote HIGH even if it is the only source. This is current policy, not an empirically validated confidence guarantee.
4. The emitter's executable example uses a toy calibrator. It must never be confused with a fitted calibration artifact.
5. `memory_cli.py` uses prefix matches for list/wipe and does not fully validate command grammar, address bounds, tenant authorization, or data encoding. It produces symbolic dictionaries, not a complete bus packet or hardware driver.

## P1 — verification quality blockers

1. `formal/cover_props.sv` is a property fragment and is not included by `formal/masterbot.sby` or the harness. The configured cover task therefore does not cover the listed decision/reachability cases.
2. `p_trace` checks `$rose(done) |-> trace_start`, but the core pulses `trace_start` in DECIDE before it raises `done` in DONE. The property is not aligned to the implemented event sequence.
3. `p_mem_gate` samples `mem_write_authorized` in the same cycle that the sequential core schedules its update; this can make the assertion vacuous with respect to the newly authorized write.
4. The SVA hierarchical references and temporal operators need tool-compatibility validation under the exact SymbiYosys/Yosys frontend used in CI.
5. Testbenches print FAIL messages but finish normally. They do not use a nonzero failure exit (for example, `$fatal(1,...)`), so automation can report success despite a failed check.
6. The memory test does not check returned plaintext equality, only selected error flags. It therefore does not detect the missing decrypt path or ciphertext mismatch.
7. The current CI masks lint, simulation, formal, and synthesis failures with `|| true` or fallback echo commands. A green workflow is not evidence those stages passed.

## P2 — measurement and operational gates

- Calibration has not been fitted or evaluated on held-out data. No ECE, reliability diagram, tier precision, or NLI threshold validation exists.
- No measured synthesis area, timing, power, FPGA utilization, or physical implementation result exists.
- No co-simulation result exists.
- No real cryptographic implementation or key-management integration exists.
- No memory queue, backpressure contract, incremental wipe, list iterator, or authenticated persistent storage format exists.

## Required implementation sequence

1. **Policy contract:** define the exact precedence table, which operations consume budget, request acceptance/handshake, and the meanings of all request inputs. Update the Python reference as the independent executable specification.
2. **Core RTL:** implement the full FSM, latch every request field, make hard-block precedence explicit, make authorization and trace fields cycle-correct, and expose a stable request/response contract.
3. **Formal harness:** assert externally observable properties where possible; align temporal assertions with handshakes; integrate all covers; add assumptions only for documented environment contracts.
4. **Memory contract:** latch commands, define absolute-expiry versus duration semantics, enforce tenant ownership on every operation, make erase incremental, and define metadata zeroization.
5. **Crypto boundary:** replace the XOR module with a fail-closed authenticated-encryption accelerator interface carrying nonce, ciphertext, tag, and authentication status. Do not claim cryptographic protection until a reviewed AES-GCM/ChaCha20-Poly1305 implementation is integrated and tested.
6. **SoC wiring:** instantiate the real budget, route core trace payload to the serializer, and make memory writes depend on core authorization plus an explicit tenant-bound command interface.
7. **Python bridge:** validate calibration artifact provenance and input ranges; define canonical source identity; generate or mechanically compare policy constants; make the CLI grammar strict and map symbolic commands to a documented bus protocol.
8. **Verification/CI:** make test failures exit nonzero; remove failure-masking shell constructs; run lint, simulation, Python tests, formal BMC/prove/cover, synthesis, and co-simulation; preserve exact logs and run IDs.
9. **Measurement:** publish only measured calibration, proof, simulation, and synthesis results. Keep all unexecuted rows marked NOT RUN.

## Acceptance rule

This package is not complete until the P0 issues are fixed, the P1 verification checks are executable and non-vacuous, CI fails on failed checks, and each claimed result is backed by an actual run. The crypto implementation remains a deployment blocker until an authenticated-encryption engine is integrated; a documented interface alone is not encryption.
