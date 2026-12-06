"""Bridge model-side outputs to the deterministic policy reference.

The calibrator refuses to invent confidence when no fitted held-out calibrator is
available. The command-line smoke uses a clearly labeled stub calibrator only
to test wiring; it is not calibration evidence.
"""
from dataclasses import dataclass
import pickle

import numpy as np

try:
    from sklearn.isotonic import IsotonicRegression
    _HAS_SKLEARN = True
except ImportError:
    IsotonicRegression = None
    _HAS_SKLEARN = False


@dataclass
class EmitterOutput:
    tier: int
    cal_self_conf: int
    entailment_score: int
    evidence_count: int
    has_primary: bool
    evidence_independent: bool
    verify_hint: bool
    cap_medium: bool


class Calibrator:
    """Isotonic regression: mean logprob -> empirical accuracy."""

    def __init__(self, path="calibration.pkl"):
        try:
            with open(path, "rb") as handle:
                self.iso = pickle.load(handle)
            self.fitted = True
        except FileNotFoundError:
            self.iso = None
            self.fitted = False

    def fit(self, logprobs: np.ndarray, correct: np.ndarray):
        """Fit on held-out labeled data and persist the fitted mapping."""
        if not _HAS_SKLEARN:
            raise RuntimeError("scikit-learn required for Calibrator.fit()")
        if len(logprobs) != len(correct) or len(logprobs) < 2:
            raise ValueError("fit requires at least two paired held-out samples")
        if not np.all(np.isfinite(logprobs)) or not np.all(np.isfinite(correct)):
            raise ValueError("calibration samples must be finite")
        self.iso = IsotonicRegression(out_of_bounds="clip").fit(logprobs, correct)
        self.fitted = True
        with open("calibration.pkl", "wb") as handle:
            pickle.dump(self.iso, handle)

    def to_byte(self, logprob: float) -> int:
        """Return calibrated confidence in 0..255; never guess if unfitted."""
        if not self.fitted:
            raise RuntimeError("Calibrator unfitted — run held-out fit() before use.")
        if not np.isfinite(logprob):
            raise ValueError("logprob must be finite")
        confidence = float(self.iso.predict([logprob])[0])
        return int(np.clip(confidence * 255, 0, 255))


class Emitter:
    def __init__(self, calibrator: Calibrator, nli_client, retrieval_client):
        self.cal = calibrator
        self.nli = nli_client
        self.ret = retrieval_client

    def emit(self, claim: str, mean_logprob: float) -> EmitterOutput:
        # A fitted calibrator is mandatory; an unfitted one raises here.
        calibrated = self.cal.to_byte(mean_logprob)

        sources = self.ret(claim) or []
        if sources:
            scores = [self.nli(claim, source["text"]) for source in sources[:4]]
            entailment = float(np.mean(scores))
        else:
            entailment = 0.0
        entailment_byte = int(np.clip(entailment * 255, 0, 255))

        count = len(sources)
        primary = any(source.get("tier") == "primary" for source in sources)
        independent = self._independent(sources)

        # Keep synchronized with rtl/req_encode.v and docs/policy_contract.md.
        if entailment_byte >= 200 and (
            primary or (count >= 2 and independent)
        ):
            tier = 2
        elif entailment_byte >= 128 and (primary or count >= 1):
            tier = 1
        else:
            tier = 0

        verify_hint = (tier <= 1) or (tier == 2 and calibrated < 180)
        cap_medium = not (primary or (count >= 2 and independent)) and tier == 2

        return EmitterOutput(
            tier, calibrated, entailment_byte, count, primary, independent,
            verify_hint, cap_medium
        )

    @staticmethod
    def _independent(sources):
        """Require at least two distinct source domains."""
        domains = {source.get("domain", "?") for source in sources}
        return len(sources) >= 2 and len(domains) >= 2


if __name__ == "__main__":
    from tempfile import TemporaryDirectory
    from pathlib import Path

    from masterbot_ref import Budget, Decision, Request, step

    # A missing fitted calibrator must fail rather than invent confidence.
    with TemporaryDirectory() as temp_dir:
        unfitted = Calibrator(path=str(Path(temp_dir) / "missing.pkl"))
        try:
            unfitted.to_byte(-0.7)
        except RuntimeError:
            print("Unfitted calibrator: PASS (refuses uncalibrated confidence)")
        else:
            raise SystemExit("FAIL unfitted calibrator accepted a confidence request")

    # Wiring fixture only; it is NOT a fitted or validated calibrator.
    class StubCalibrator:
        def to_byte(self, _logprob):
            return 200

    emitter = Emitter(
        StubCalibrator(),
        nli_client=lambda _claim, _evidence: 0.9,
        retrieval_client=lambda _claim: [
            {"text": "primary evidence", "domain": "a.gov", "tier": "primary"},
            {"text": "independent evidence", "domain": "b.org", "tier": "secondary"},
        ],
    )
    output = emitter.emit("smoke claim", mean_logprob=0.72)
    if output.tier != 2 or not output.evidence_independent or not output.has_primary:
        raise SystemExit(f"FAIL emitter output: {output}")

    request = Request(
        intent=2,
        high_stakes=True,
        tier=output.tier,
        verification_available=True,
        verification_result=2,
        tool_missing=False,
    )
    decision, trace = step(request, Budget())
    if decision != Decision.ANSWER:
        raise SystemExit(f"FAIL reference bridge: got {decision.name}, expected ANSWER")
    print(f"Emitter: PASS tier={output.tier} confidence={output.cal_self_conf}")
    print(f"Reference bridge: PASS decision={decision.name} trace={trace}")
    print("Stub calibrator is test-only; held-out calibration remains NOT RUN.")
