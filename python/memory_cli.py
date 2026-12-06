"""Parser for /memory commands.

Protected READ/WRITE are disabled until an authenticated-encryption path is
implemented and independently validated. Only erasure commands are exposed.
"""
import re

DEPTH = 64
TENANT_MAX = 255
UNSUPPORTED_REASON = "protected memory READ/WRITE are disabled pending validated AEAD"


def parse_memory_cmd(text: str, tenant_id: int) -> dict:
    """Return a validated command packet or an explicit unsupported/error result."""
    if not isinstance(tenant_id, int) or not 0 <= tenant_id <= TENANT_MAX:
        return {"cmd": "error", "reason": "tenant id must be in range 0..255"}

    command = text.strip()
    if command == "/memory list":
        return {"cmd": "unsupported", "reason": UNSUPPORTED_REASON}
    if re.fullmatch(r"/memory wipe", command):
        return {"cmd": "wipe", "tenant": tenant_id}

    match = re.fullmatch(r"/memory delete\s+(\d+)", command)
    if match:
        address = int(match.group(1))
        if address >= DEPTH:
            return {"cmd": "error", "reason": f"address must be in range 0..{DEPTH - 1}"}
        return {"cmd": "delete", "addr": address, "tenant": tenant_id}

    match = re.fullmatch(r"/memory store\s+(.+)", command)
    if match:
        return {"cmd": "unsupported", "reason": UNSUPPORTED_REASON}

    return {"cmd": "help"}


if __name__ == "__main__":
    cases = [
        ("/memory list", 7, "unsupported"),
        ("/memory store remember the blue key", 7, "unsupported"),
        ("/memory delete 12", 7, "delete"),
        ("/memory delete 64", 7, "error"),
        ("/memory delete 12 trailing", 7, "help"),
        ("/memory wipe", 7, "wipe"),
        ("not a command", 7, "help"),
        ("/memory wipe", 256, "error"),
    ]
    for command, tenant, expected in cases:
        result = parse_memory_cmd(command, tenant)
        if result["cmd"] != expected:
            raise SystemExit(
                f"FAIL {command!r}: got {result['cmd']!r}, expected {expected!r}"
            )
        print(f"[PASS] {command!r} -> {result}")
    print(f"ALL PASS ({len(cases)}/{len(cases)})")
