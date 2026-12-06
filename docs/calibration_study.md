# Calibration study — required before shipping

## The empirical claim to establish
"For claims tiered HIGH by req_encode, the answer is correct ≥95% of the time;
 for MEDIUM, ≥80%; for LOW, no claim is made."

## Procedure
1. **Held-out set**: 2,000 claims across 10 intent classes, with ground-truth
   correctness labels. NOT the training set. NOT from the same distribution
   as any model's pretraining.
2. **Logprob collection**: for each claim, record the generator's mean logprob.
3. **Isotonic fit**: `Calibrator.fit(logprobs, correct)`.
4. **Post-fit validation**: on a fresh 500-claim set, measure:
   - Reliability diagram (predicted accuracy vs. observed)
   - ECE (Expected Calibration Error) — target < 0.05
   - Tier-wise precision @ 95% / 80% thresholds
5. **NLI validation**: separate 1,000-claim set with human-labeled entailment;
   report F1 for the NLI model at the 200 and 128 thresholds used in req_encode.
6. **Threshold tuning**: if tier precision is below target, raise the thresholds
   in `req_encode.v` parameters (`ENT_STR`, `ENT_MED`) and repeat.

## What this study does NOT establish
- Cross-domain calibration. Logprobs on medical text may calibrate differently
  from legal text. Fit domain-conditioned maps if deploying in regulated fields.
- Adversarial calibration. A prompt-injected claim may have high logprob and
  high NLI score (if the attacker also poisoned the evidence). Injection
  defenses are the only mitigation for that threat; calibration cannot help.

## Ship-gate
Do not enable escalation on MED-tier until ECE < 0.05. If you can't hit it,
lower `ENT_MED` to 160 and re-measure. The FSM will work either way; what
changes is how often it wastes a verification call.
