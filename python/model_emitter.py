"""
model_emitter.py — bridges model outputs to masterbot_core's req_* inputs.

The core truth this file encodes: logprobs are NOT calibrated confidence.
The pipeline below chains four transformations, each with a stated assumption:

  1. logprob → calibration map → cal_self_conf
     Assumption: you have a held-out labeled set. If not, DO NOT SHIP.
  2. (claim, evidence) → NLI classifier → entailment_score
     Assumption: you use a different model family than the generator.
  3. evidence set → count + independence + primary flag
     Assumption: source classification is done by retrieval layer.
  4. All of the above → req_encode RTL → req_weakest_tier

If any assumption fails, the tier is wrong and hardware faithfully routes a
wrong tier. That is the calibration study's entire purpose.
"""
import numpy as np
from dataclasses import dataclass
import pickle

try:
    from sklearn.isotonic import IsotonicRegression
    _HAS_SKLEARN = True
except ImportError:
    IsotonicRegression = None
    _HAS_SKLEARN = False

@dataclass
class EmitterOutput:
    tier: int                      # 0=LOW 1=MED 2=HIGH
    cal_self_conf: int             # 0-255
    entailment_score: int          # 0-255
    evidence_count: int
    has_primary: bool
    evidence_independent: bool
    verify_hint: bool
    cap_medium: bool

class Calibrator:
    """Isotonic regression: mean logprob -> empirical accuracy."""
    def __init__(self, path="calibration.pkl"):
        try:
            with open(path, "rb") as f:
                self.iso = pickle.load(f)
            self.fitted = True
        except FileNotFoundError:
            self.iso = None
            self.fitted = False

    def fit(self, logprobs: np.ndarray, correct: np.ndarray):
        """Call ONCE on held-out data; ship the pickled result."""
        if not _HAS_SKLEARN:
            raise RuntimeError("scikit-learn required for Calibrator.fit()")
        if not _HAS_SKLEARN:
            raise RuntimeError("scikit-learn required for Calibrator.fit()")
        self.iso = IsotonicRegression(out_of_bounds="clip").fit(logprobs, correct)
        self.fitted = True
        with open("calibration.pkl", "wb") as f:
            pickle.dump(self.iso, f)


    def to_byte(self, logprob: float) -> int:
        """Calibrated confidence -> 0-255. Refuses to guess if unfitted."""
        if not self.fitted:
            raise RuntimeError("Calibrator unfitted — run fit() before shipping.")
        conf = float(self.iso.predict([logprob])[0])   # empirical accuracy
        return int(np.clip(conf * 255, 0, 255))

class Emitter:
    def __init__(self, calibrator: Calibrator, nli_client, retrieval_client):
        self.cal  = calibrator
        self.nli  = nli_client       # callable: (claim, evidence) -> float in [0,1]
        self.ret  = retrieval_client # callable: (claim) -> list[source dict]

    def emit(self, claim: str, mean_logprob: float) -> EmitterOutput:
        # 1. Calibrated self-confidence
        cal = self.cal.to_byte(mean_logprob)

        # 2. Retrieve and score entailment (independent model)
        sources = self.ret(claim) or []
        if sources:
            scores = [self.nli(claim, s["text"]) for s in sources[:4]]
            ent = float(np.mean(scores))
        else:
            ent = 0.0
        ent_byte = int(np.clip(ent * 255, 0, 255))

        # 3. Evidence structure
        count     = len(sources)
        primary   = any(s.get("tier") == "primary" for s in sources)
        indep     = self._independent(sources)

        # 4. Policy (mirrors req_encode.v — keep in sync or generate)
        if ent_byte >= 200 and (primary or (count >= 2 and indep)):
            tier = 2
        elif ent_byte >= 128 and (primary or count >= 1):
            tier = 1
        else:
            tier = 0

        verify_hint = (tier <= 1) or (tier == 2 and cal < 180)
        cap_medium = (not (primary or (count >= 2 and indep))) and tier == 2

        return EmitterOutput(tier, cal, ent_byte, count, primary, indep,
                             verify_hint, cap_medium)

    @staticmethod
    def _independent(sources):
        """Two sources are independent if they have different root domains."""
        domains = {s.get("domain", "?") for s in sources}
        return len(domains) >= min(2, len(sources))

# ---- Integration test against the golden reference ----
if __name__ == "__main__":
    try:
        from masterbot_ref import Req, Budget, step
        has_ref = True
    except ImportError:
        has_ref = False

    # Stand-in calibrator (must be replaced with a fitted model for real use)
    class _StubCal:
        def to_byte(self, lp): return int(np.clip(lp * 300, 0, 255))

    cal = _StubCal()
    em  = Emitter(cal, nli_client=lambda c,e: 0.9,
                  retrieval_client=lambda c: [
                      {"text":"...", "domain":"a.gov", "tier":"primary"},
                      {"text":"...", "domain":"b.org", "tier":"secondary"},
                  ])
    out = em.emit("claim", mean_logprob=0.72)
    print(f"tier={out.tier} cal={out.cal_self_conf} ent={out.entailment_score}")

    if has_ref:
        req = Req(intent=2, hs=True, tier=out.tier, vavail=True,
                  vres=2, tmiss=False)
        bud = Budget()
        dec, tr = step(req, bud)
        print(f"decision={dec.name} trace={tr}")
    else:
        print("(masterbot_ref not imported — emitter-only smoke ok)")
