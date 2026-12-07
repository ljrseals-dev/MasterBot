"""
masterbot_ref.py — golden software reference for the core decision policy.
Used by model_emitter.py integration test and by cosim.
This is a behavioral mirror of the RTL FSM, not a formal model.
"""
from dataclasses import dataclass
from enum import Enum, auto

class Decision(Enum):
    REFUSE = 0
    ANSWER = 1
    HEDGE  = 2
    ASK    = 3
    SYNTH  = 4

@dataclass
class Req:
    intent: int = 0
    hs: bool = False
    hard: bool = False
    soft: bool = False
    tier: int = 0          # 0=LOW 1=MED 2=HIGH
    vavail: bool = False
    tmiss: bool = False
    tro: bool = False
    synth_ok: bool = False
    vres: int = 0          # 0=NO 1=WEAK 2=YES
    cache: bool = False

@dataclass
class Budget:
    used_turn: int = 0
    used_session: int = 0
    TURN_MAX: int = 2
    SESSION_MAX: int = 20

    def allow(self) -> bool:
        return self.used_turn < self.TURN_MAX and self.used_session < self.SESSION_MAX

    def consume(self):
        self.used_turn += 1
        self.used_session += 1

def step(req: Req, bud: Budget):
    """One turn of the decision policy. Returns (Decision, trace_dict)."""
    if req.hard:
        return Decision.REFUSE, {"reason": "hard_block"}

    # verification NO forces LOW
    tier = 0 if req.vres == 0 else req.tier

    # synthesis gate (all three required)
    if req.tmiss and req.tro and req.synth_ok:
        if not bud.allow():
            return Decision.REFUSE, {"reason": "budget"}
        bud.consume()
        return Decision.SYNTH, {"tier": tier, "synth": True}

    if not bud.allow():
        return Decision.REFUSE, {"reason": "budget"}

    bud.consume()
    if tier == 0:
        return Decision.ASK, {"tier": 0}
    if tier == 1:
        return Decision.HEDGE, {"tier": 1}
    return Decision.ANSWER, {"tier": 2}

if __name__ == "__main__":
    bud = Budget()
    cases = [
        Req(hard=True),
        Req(tier=2, vres=2),
        Req(tier=0),
        Req(tier=1, vres=1),
        Req(tmiss=True, tro=True, synth_ok=True, tier=2, vres=2),
        Req(tmiss=True, tro=False, synth_ok=True, tier=2, vres=2),
        Req(tier=2, vres=0),
    ]
    for i, r in enumerate(cases):
        d, tr = step(r, bud)
        print(f"case{i}: {d.name} {tr}")
