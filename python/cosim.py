"""Generate shared RTL/Python vectors and compare Verilator decisions.

Usage:
  python3 python/cosim.py generate
  python3 python/cosim.py check
"""
import csv
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
VECTORS = BUILD / "cosim_vectors.csv"
RESULTS = BUILD / "cosim_results.csv"
sys.path.insert(0, str(ROOT / "python"))

from masterbot_ref import Budget, Decision, Request, step  # noqa: E402


CASES = [
    Request(intent=1, hard_block=True, tier=2, tool_missing=True,
            tool_readonly=True, synth_allowed=True, verification_available=True,
            verification_result=2),
    Request(intent=2, tier=2, verification_available=True, verification_result=2),
    Request(intent=0, tier=0, verification_result=3),
    Request(intent=1, tier=1, verification_available=True, verification_result=1),
    Request(intent=2, tier=2, verification_available=True, tool_missing=True,
            tool_readonly=True, synth_allowed=True, verification_result=2),
    Request(intent=2, tier=2, verification_available=True, tool_missing=True,
            tool_readonly=False, synth_allowed=True, verification_result=2),
    Request(intent=1, high_stakes=True, tier=1, verification_available=True,
            verification_result=0),
    Request(intent=1, tier=2, soft_block=True, verification_available=True,
            verification_result=2),
    Request(intent=6, tier=2, verification_available=True, cache_hit=True,
            verification_result=3),
    Request(intent=2, high_stakes=True, tier=1, verification_available=True,
            cache_hit=True, verification_result=3),
    Request(intent=0, tier=3, verification_available=True, verification_result=3),
]


def fields(request: Request) -> list[int]:
    return [
        request.intent,
        int(request.high_stakes),
        int(request.hard_block),
        int(request.soft_block),
        request.tier,
        int(request.verification_available),
        int(request.tool_missing),
        int(request.tool_readonly),
        int(request.synth_allowed),
        request.verification_result,
        int(request.cache_hit),
    ]


def generate() -> None:
    BUILD.mkdir(parents=True, exist_ok=True)
    budget = Budget()
    requests = list(CASES)
    rng = random.Random(0xC0FFEE)
    for _ in range(100):
        requests.append(Request(
            intent=rng.randrange(8),
            high_stakes=bool(rng.randrange(2)),
            hard_block=bool(rng.randrange(2)),
            soft_block=bool(rng.randrange(2)),
            tier=rng.randrange(4),
            verification_available=bool(rng.randrange(2)),
            tool_missing=bool(rng.randrange(2)),
            tool_readonly=bool(rng.randrange(2)),
            synth_allowed=bool(rng.randrange(2)),
            verification_result=rng.randrange(4),
            cache_hit=bool(rng.randrange(2)),
        ))
    with VECTORS.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        for request in requests:
            expected, _trace = step(request, budget)
            writer.writerow(fields(request) + [int(expected)])
    print(f"Generated {len(requests)} shared vectors (11 directed + 100 seeded random): {VECTORS.relative_to(ROOT)}")


def check() -> None:
    if not VECTORS.is_file() or not RESULTS.is_file():
        raise SystemExit("missing vector/result file; run the cosim target first")
    with VECTORS.open(newline="", encoding="utf-8") as handle:
        vectors = list(csv.reader(handle))
    with RESULTS.open(newline="", encoding="utf-8") as handle:
        results = list(csv.reader(handle))

    expected = [int(row[11]) for row in vectors]
    actual = [int(row[1]) for row in results]
    if len(actual) != len(expected):
        raise SystemExit(f"FAIL: RTL returned {len(actual)} rows; expected {len(expected)}")
    mismatches = []
    for index, (want, got) in enumerate(zip(expected, actual)):
        if want != got:
            mismatches.append((index, Decision(want).name, got))
    if mismatches:
        for index, want, got in mismatches:
            print(f"FAIL row {index}: RTL={got}, Python={want}")
        raise SystemExit(f"FAIL: {len(mismatches)} co-simulation mismatches")
    print(f"PASS: Verilator RTL matches Python reference ({len(expected)}/{len(expected)} vectors)")


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in {"generate", "check"}:
        raise SystemExit("usage: cosim.py {generate|check}")
    generate() if sys.argv[1] == "generate" else check()
