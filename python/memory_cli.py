"""
memory_cli.py — parser for /memory commands. Produces mem_ctrl command packets.
"""
import re

def parse_memory_cmd(text: str, tenant_id: int):
    """Returns dict ready to write into cmd_* signals."""
    text = text.strip()
    if text.startswith("/memory list"):
        return {"cmd": "list", "tenant": tenant_id}
    m = re.match(r"/memory delete (\d+)", text)
    if m:
        return {"cmd": "delete", "addr": int(m.group(1)), "tenant": tenant_id}
    m = re.match(r"/memory wipe", text)
    if m:
        return {"cmd": "wipe", "tenant": tenant_id}
    m = re.match(r"/memory store (.+)", text)
    if m:
        return {"cmd": "store", "text": m.group(1), "tenant": tenant_id}
    return {"cmd": "help"}

# The list command requires a scan; in production this is a driver-side loop
# that issues READ for each valid address and filters by mem_ctrl's rsp_error.

if __name__ == "__main__":
    tests = [
        "/memory list",
        "/memory store remember the blue key",
        "/memory delete 12",
        "/memory wipe",
        "not a command",
    ]
    for t in tests:
        print(t, "→", parse_memory_cmd(t, tenant_id=7))
