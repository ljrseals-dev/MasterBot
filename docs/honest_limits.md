# Honest limits of this package

1. No formal proof has been run. `sby` will work on this code if you install it. It has not been run here.
2. No synthesis numbers are measured. All area/fmax are extrapolations from typical 4-LUT structures.
3. `mem_crypto.v` is a stub. It XORs with a key slice. **This is not encryption.** Real deployment needs AES-128-GCM or ChaCha20-Poly1305 with an authenticated tag. The interface contract is defined; the implementation is a placeholder.
4. The model emitter's `Calibrator.fit()` has never been called. You must fit on a held-out set before shipping. The `_StubCal` in the test is a toy.
5. The `mem_ctrl` FSM handles one command at a time. Production needs a queue + concurrent reads.
6. `/memory list` requires a driver-side scan. `mem_bank` has no internal address iterator; the driver loops through addresses and filters by `rsp_error`.
7. `wipe_tenant` is O(DEPTH) in one cycle — fine for 64 entries, will not time for 64K entries. Real deployment needs an incremental wipe FSM.
8. The `masterbot_soc` integration is structurally correct but not exhaustively verified. Budget is stubbed at `1'b1` in the SoC; the full `masterbot_top` version with budget wired is present.
9. CI is untested against this exact tree. The YAML, Makefile, and sby configs are written for a standard Ubuntu runner.
10. `req_encode.v` and `model_emitter.py` duplicate the tier policy. They will drift if one is edited without the other. Consider generating the RTL from the Python (or vice versa) in a later revision.

## Secrecy / crypto critical note

Any production replacement of `mem_crypto` must:
- provide authenticated encryption (GCM / Poly1305 or equivalent),
- verify the tag on decrypt before returning plaintext,
- never soft-fail a tag mismatch into a valid data path,
- keep the multi-cycle handshake (`start` → `busy` → `valid`) so the rest of the design stays compatible.
