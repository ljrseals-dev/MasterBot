# Integration guide

## Policy top

Instantiate `masterbot_top` when only the decision core, escalation budget, and trace stream are required. Pulse `req_valid` for one clock while `busy == 0`. The core does not queue requests while busy. Wait for `done` before submitting another request.

The trace outputs are independent of `done`. Consume each byte when `trace_valid` is asserted; there is no ready/backpressure signal. A packet contains three bytes and ends with `trace_last` on the 0x5A marker.

## SoC wrapper

`masterbot_soc` additionally accepts model-side calibration/evidence inputs and memory commands. The encoder's `cap_medium` output is applied to the encoded tier before it reaches the core.

The core's one-cycle ANSWER/HEDGE authorization pulse gates memory mutations. READ commands may reach the controller without this pulse. However, **protected READ and WRITE operations are currently unsupported and return `rsp_error=1` with zeroed data** because there is no authenticated-encryption implementation or tag verification. Do not treat the memory subsystem as protected storage.

The controller captures command, address, and tenant identity on acceptance. DELETE and WIPE use those latched fields for the erasure operation. `mem_ctrl` exposes `cmd_ready`; `masterbot_soc` exposes `mem_cmd_ready`, which also reflects the command's authorization gate. Pulse `cmd_valid` for one cycle only when `mem_cmd_ready` is high. The interface has no queue.

## Reset and clock

- Active-low asynchronous reset: `rst_n`.
- One clock domain is assumed by the current wrappers.
- Assert reset for at least two clock cycles during bring-up.
- The escalation session counter currently resets only with hardware reset; there is no software session-reset port on the top-level wrapper.

## Security boundary

Protected memory is disabled. `mem_crypto.v` is a fail-closed compatibility stub, not encryption. Do not connect this memory path to sensitive or production data. Authenticated encryption, tag verification, nonce management, and key lifecycle must be implemented and independently validated before enabling READ/WRITE.
