# Honest limits of this package

1. No formal proof has been run. `sby` will work on this code if you install it. It has not been run here.
2. No synthesis numbers are measured. All area/fmax are extrapolations from typical 4-LUT structures.
3. `mem_crypto.v` is AES-128-GCM with tag verification, but unhardened: combinational S-box, no masking, no AAD. Its testbench vectors match an independent Python reference; the RTL has not been simulated.
4. The model emitter's `Calibrator.fit()` has never been called. You must fit on a held-out set before shipping. The `_StubCal` in the test is a toy.
5. The `mem_ctrl` FSM handles one command at a time. Production needs a queue + concurrent reads.
6. `/memory list` requires a driver-side scan. `mem_bank` has no internal address iterator; the driver loops through addresses and filters by `rsp_error`.
7. `wipe_tenant` is O(DEPTH) in one cycle — fine for 64 entries, will not time for 64K entries. Real deployment needs an incremental wipe FSM.
8. The `masterbot_soc` integration is structurally correct but not exhaustively verified. Budget is stubbed at `1'b1` in the SoC; the full `masterbot_top` version with budget wired is present.
9. CI is untested against this exact tree. The YAML, Makefile, and sby configs are written for a standard Ubuntu runner.
10. `req_encode.v` and `model_emitter.py` duplicate the tier policy. They will drift if one is edited without the other. Consider generating the RTL from the Python (or vice versa) in a later revision.

## Secrecy / crypto note

Any production hardening of `mem_crypto` must:
- provide authenticated encryption (GCM / Poly1305 or equivalent),
- verify the tag on decrypt before returning plaintext,
- never soft-fail a tag mismatch into a valid data path,
- keep the multi-cycle handshake (`start` → `busy` → `valid`) so the rest of the design stays compatible.

11. `mem_ctrl` WRITE does not check that the slot already belongs to another tenant; a write overwrites it. Add an ownership check before multi-tenant use.
12. Per-slot write counter is 26 bits (DEPTH=64); writes are refused on wrap, so each slot has a finite write budget per DEK.
