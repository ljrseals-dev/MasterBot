# Engineering bring-up plan

**Status:** Planning baseline; implementation and verification are not complete.  
**Base:** `main` at `3573eca5b594a2a15766faab0b07efa743436071`  
**Tracking:** [Issue #1 — Engineering bring-up](https://github.com/ljrseals-dev/MasterBot/issues/1)

## Non-negotiable architecture boundary

The model is an untrusted proposal source. It may provide intent, evidence scores, tool availability, or a candidate route. It cannot grant permission, clear a hard block, increase an escalation budget, authorize memory writes, or bypass tenant boundaries. Deterministic policy logic must independently validate every proposal and fail closed on unknown or malformed values.

## Phase 0 — Freeze the executable contract

Before changing RTL, define:
- stable decision encodings and request field widths;
- priority order for hard block, safety state, verification, tier, synthesis gates, and budget;
- accepted request handshake and behavior for requests while busy;
- reset and invalid/unknown input behavior;
- exact budget consumption points;
- memory-write authorization conditions;
- trace semantics and cycle-level completion bounds.

Represent the contract in a machine-readable format and generate or consume the same vectors from Python and RTL tests. Do not maintain independent handwritten policy tables.

## Phase 1 — Restore RTL policy enforcement

Replace the explicitly stubbed core with a complete FSM. Latch the entire request at acceptance; do not read live request inputs later in the transaction. Ensure hard blocks dominate all later branches. Route the real budget interface through the top and SoC wrappers; remove constant-allow wiring. Gate memory writes from the final registered decision and explicit authorization state. Define behavior for invalid encodings and X/Z simulation values.

## Phase 2 — Memory security boundary

The current XOR module is not encryption. Do not treat it as a temporary security control. First define the memory security interface, nonce uniqueness requirements, authenticated tag path, key ownership/rotation/zeroization, and failure behavior. Integrate a vetted AEAD implementation only after selecting a supported implementation and test strategy. Until then, protected-memory mode must be explicitly disabled or fail closed. Never return plaintext before tag verification.

## Phase 3 — Python/RTL parity

Turn the Python reference into an executable contract implementation. Add shared golden vectors for all policy branches and boundaries, including hard-block dominance, verification NO, budget exhaustion, synthesis gating, denied memory writes, reset, and invalid values. Add randomized differential simulation that compares decisions, counters, authorization, and traces.

## Phase 4 — Verification and reproducibility

- Simulation: Icarus compile and run; testbench must call fatal/nonzero on failure.
- Lint: Verilator on the complete supported RTL set.
- Formal: SymbiYosys safety, budget, bounded liveness, memory authorization, and cover/non-vacuity tasks.
- Synthesis: Yosys statistics from the actual design; no extrapolated values labeled measured.
- CI: clean-checkout execution with tool versions pinned or explicitly reported.
- Preserve logs, commands, versions, base SHA, branch SHA, and run IDs.

All checks not executed are **NOT RUN**. A successful elaboration or smoke test is not a proof of policy correctness.

## Phase 5 — Memory lifecycle and calibration

Implement incremental tenant wipe or document a strictly bounded supported depth. Test tenant isolation, TTL expiry, wipe interruption/reset, and concurrent access semantics. Calibration requires held-out data, provenance, domain coverage, reliability plots, ECE, and tier precision. Do not enable confidence-based escalation until documented ship gates are met.

## Completion gate

MasterBot is not considered complete until:
1. the model cannot override deterministic policy;
2. all unsupported/security-sensitive paths fail closed;
3. shared Python/RTL vectors and randomized parity pass;
4. required simulation, lint, formal, and synthesis runs have recorded evidence;
5. calibration and operational limitations are reported honestly.

No changes to `main`, no force-push, and no merge while required checks are absent or failing.
