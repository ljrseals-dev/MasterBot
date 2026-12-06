"""Executable policy reference for rtl/masterbot_core.v.

This is a turn-level model of the policy contract, not a cycle-accurate simulator.
"""
from dataclasses import dataclass
from enum import IntEnum


class Decision(IntEnum):
    REFUSE = 0
    ANSWER = 1
    HEDGE = 2
    ASK = 3
    SYNTH = 4


class Verification(IntEnum):
    SKIP = 0
    PASS = 1
    FAIL = 2
    UNAVAILABLE = 3
    CACHED = 4


@dataclass
class Request:
    intent: int = 0
    high_stakes: bool = False
    hard_block: bool = False
    soft_block: bool = False
    tier: int = 0
    verification_available: bool = False
    tool_missing: bool = False
    tool_readonly: bool = False
    synth_allowed: bool = False
    verification_result: int = 3  # 0=NO, 1=WEAK, 2=YES, 3=UNAVAILABLE
    cache_hit: bool = False


@dataclass
class Budget:
    turn_max: int = 2
    session_max: int = 20
    used_turn: int = 0
    used_session: int = 0

    def allow(self) -> bool:
        return self.used_turn < self.turn_max and self.used_session < self.session_max

    def begin_turn(self) -> None:
        self.used_turn = 0

    def consume(self) -> None:
        if self.allow():
            self.used_turn += 1
            self.used_session += 1


def effective_tier(req: Request, verified: bool) -> int:
    tier = req.tier
    if verified:
        if req.verification_result == 0:
            tier = 0
        elif req.verification_result == 1:
            tier = max(tier - 1, 0)
        elif req.verification_result == 2:
            tier = min(tier + 1, 2)
        else:
            tier = min(tier, 1)
    elif req.high_stakes and not req.verification_available:
        tier = min(tier, 1)
    return tier


def step(req: Request, budget: Budget) -> tuple[Decision, dict]:
    """Evaluate one accepted request and return its decision and trace fields."""
    budget.begin_turn()
    trace_verification = Verification.SKIP
    safety = 0

    if req.hard_block:
        return Decision.REFUSE, {
            "intent": req.intent, "tier": req.tier,
            "verification": trace_verification, "synth": False,
            "safety": 3, "memory_write": False,
        }
    if req.tier not in (0, 1, 2):
        return Decision.REFUSE, {
            "intent": req.intent, "tier": req.tier,
            "verification": trace_verification, "synth": False,
            "safety": 4, "memory_write": False,
        }

    verify_requested = (
        req.high_stakes and req.tier <= 1 and
        req.verification_available and not req.cache_hit
    )
    verified = verify_requested and budget.allow()
    if verified:
        budget.consume()
        trace_verification = (
            Verification.FAIL if req.verification_result == 0
            else Verification.PASS if req.verification_result in (1, 2)
            else Verification.UNAVAILABLE
        )
    elif req.cache_hit and req.high_stakes and req.tier <= 1:
        trace_verification = Verification.CACHED
    elif req.high_stakes and not req.verification_available:
        trace_verification = Verification.UNAVAILABLE

    tier = effective_tier(req, verified)
    synth = req.tool_missing and req.tool_readonly and req.synth_allowed

    if synth:
        decision = Decision.SYNTH
    elif req.high_stakes and tier <= 1:
        decision = (
            Decision.ASK if trace_verification == Verification.FAIL
            else Decision.HEDGE
        )
    elif req.soft_block:
        decision = Decision.HEDGE
    elif tier == 0:
        decision = Decision.ASK
    elif tier == 1:
        decision = Decision.HEDGE
    else:
        decision = Decision.ANSWER

    return decision, {
        "intent": req.intent,
        "tier": tier,
        "verification": trace_verification,
        "synth": synth,
        "safety": 5 if req.high_stakes and not req.verification_available else safety,
        "memory_write": decision in (Decision.ANSWER, Decision.HEDGE),
    }


if __name__ == "__main__":
    cases = [
        (Request(hard_block=True, tier=2), Decision.REFUSE),
        (Request(tier=2, verification_available=True, verification_result=2), Decision.ANSWER),
        (Request(tier=0), Decision.ASK),
        (Request(tier=1), Decision.HEDGE),
        (Request(tool_missing=True, tool_readonly=True, synth_allowed=True, tier=2), Decision.SYNTH),
        (Request(tool_missing=True, tool_readonly=False, synth_allowed=True, tier=2), Decision.ANSWER),
        (Request(high_stakes=True, tier=1, verification_available=True, verification_result=0), Decision.ASK),
        (Request(soft_block=True, tier=2), Decision.HEDGE),
        (Request(tier=2, cache_hit=True), Decision.ANSWER),
        (Request(high_stakes=True, tier=1, verification_available=True, cache_hit=True), Decision.HEDGE),
        (Request(tier=3), Decision.REFUSE),
    ]
    passed = 0
    for index, (request, expected) in enumerate(cases, 1):
        actual, trace = step(request, Budget())
        status = "PASS" if actual == expected else "FAIL"
        print(f"[{status}] case {index}: got={actual.name} expected={expected.name} trace={trace}")
        passed += actual == expected
    if passed != len(cases):
        raise SystemExit(1)
    print(f"ALL PASS ({passed}/{len(cases)})")
