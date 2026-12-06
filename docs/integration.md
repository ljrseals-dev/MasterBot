# Integration guide

## Policy top

Instantiate `masterbot_top` when only the decision core, escalation budget, and trace stream are required. Pulse `req_valid` for one clock while `busy == 0`. The core does not queue requests while busy. Wait for `done` before submitting another request.

The trace outputs are independent of `done`. Consume each byte when `trace_valid` is asserted; there is no ready/backpressure signal. A packet contains three bytes and ends with `trace_last` on the 0x5A marker.

## SoC wrapper

`masterbot_soc` additionally accepts model-side calibration/evidence inputs and memory commands. The encoder's `cap_medium` output is applied to the encoded tier before it reaches the core.

READ commands pass through the memory command gate. WRITE, DELETE, and WIPE require the core's one-cycle ANSWER/HEDGE authorization pulse, exposed as `mem_write_authorized`. Present a mutating command for that authorization cycle only. Because the memory controller has no ready signal, the host must also know the controller is idle; a command presented while it is busy may be dropped. The memory controller has no ready/accept handshake; do not hold command-valid across controller re-entry.

All command fields must remain stable for the full multi-cycle memory transaction because the current controller does not latch the command packet on acceptance. This is a known integration limitation.

## Reset and clock

- Active-low asynchronous reset: `rst_n`.
- One clock domain is assumed by the current wrappers.
- Assert reset for at least two clock cycles during bring-up.
- The escalation session counter currently resets only with hardware reset; there is no software session-reset port on the top-level wrapper.

## Security boundary

`mem_crypto.v` is an XOR placeholder, not encryption. Do not connect this memory path to sensitive or production data. Authenticated encryption, tag verification, nonce management, key lifecycle, and incremental tenant wipe remain separate engineering work.
