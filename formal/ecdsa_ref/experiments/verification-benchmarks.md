# Lean ECDSA verifier performance experiments

These are experimental native Lean paths on `fm/ecdsa-verifier-bench-experiments`.
Only the existing `joint` path has a Mathlib refinement proof. The other
paths are selectable with `ECDSA_VERIFY_IMPL` for measurement and are not
correctness claims or replacements for the reference verifier.

All measurements below used the local Intel i5-13400T, `hyperfine` with three
warmups and 25 timed process runs, and the same pinned secp256k1 verification
vector. Each path accepted the valid vector and rejected a modified digest.
The repeated operation is core verification; parsing and key decompression
occur before the loop. Run-to-run host load affects wall times, so compare
paths only within a matched run.

| Matched 200-verification run | Mean wall time | Change from `joint` |
| --- | ---: | ---: |
| Proved binary `joint` baseline | 309.3 ms | — |
| Two-bit joint window (`radix4`) | 250.3 ms | 19.1% less |
| Four-way GLV prototype (`glv`) | 193.0 ms | 37.6% less |

On a separate matched 200-verification run, mixed-coordinate additions
measured 294.2 ms against 312.5 ms for `joint` (5.8% less). Merely skipping
zero-digit additions measured 311.6 ms (0.3% less), so the mixed formula
accounts for most of that prototype's gain. Another matched run measured
`radix4` at 256.0 ms and a three-bit window (`radix8`) at 268.7 ms against
313.2 ms for `joint`; the larger table did not help.

For the established 20-verification workload, a matched run measured 36.9 ms
for `joint`, 33.4 ms for `radix4`, 27.7 ms for `glv`, and 6.4 ms for the
optimized Silverfire MoonBit core verifier. This shorter batch has more
process-startup noise; it should not be combined with the 200-verification
figures to claim a language-only speed ratio.

The GLV prototype ports the secp256k1 constants and rounded scalar split
from `libs/crypto_curve/fast_secp256k1.mbt`, then combines four signed
128-bit scalar contributions in one binary loop. A native differential smoke
check (`ECDSA_VERIFY_IMPL=glv_check`) matched the proved joint path and
checked the split identity and 128-bit bounds for 15 boundary/pinned scalar
pairs and 100 deterministic varied pairs. This is useful screening, not a
proof for all inputs.

## Varied public keys and digests

`ECDSA_VERIFY_CORPUS=1` cycles through the pinned public key, `G`, `2G`,
`3G`, `7G`, and `13G`, with a deterministic changing digest. Keys are built
outside the timed verification loop. `ECDSA_VERIFY_IMPL=corpus_check`
compared `radix4` and `glv` acceptance against `joint` on 120 cases, and
also compared GLV's resulting point and scalar-split bounds against the
joint path on every case: 120/120 matched. A configurable 1,200-case run
also matched 1,200/1,200. This remains differential
screening, not a general proof.

With one warmup and five timed runs on the same machine, direct checking of
the existing `EcdsaRef/NativeBridge.lean` source via `lake env lean` averaged
2.396 s. The native `corpus_check` executable averaged 0.737 s for 120
cases and 7.293 s for 1,200 cases. This is a measured runtime comparison,
not a comparison of equivalent guarantees: `NativeBridge.lean` checks its
existing Jacobian refinement theorems, while the differential check samples
unproved GLV and windowed paths. The time to *write* a proof is not included.

In a matched 200-verification run with three warmups and 25 process runs:

| Varied-input path | Mean wall time | Change from `joint` |
| --- | ---: | ---: |
| Proved binary `joint` baseline | 314.7 ms | — |
| Two-bit joint window (`radix4`) | 257.8 ms | 18.1% less |
| Four-way GLV prototype (`glv`) | 194.6 ms | 38.2% less |

The experimental `profile_glv` mode timed stages of 1,000 varied
verifications. In two runs, the point multiplication stage accounted for
about 98% of measured stage time (926–944 million nanoseconds), and final
projective-to-affine conversion for about 1.4% (13 million nanoseconds).
The fixed signature makes the scalar inverse loop-invariant, so this stage
timing is a lead for investigating point arithmetic, not a general cost
profile for arbitrary signatures. Clock calls and compiler optimization also
make the stage totals unsuitable for exact comparison with `hyperfine` wall
times.

## Reproduce

Build `secp256k1-verify-ref` with `lake build` in `formal/ecdsa_ref` inside
that directory's flake. Select `joint`, `mixed`, `skip_zero`, `radix4`,
`radix8`, or `glv` with `ECDSA_VERIFY_IMPL`; set `ECDSA_VERIFY_COUNT` to the
batch size. For a tampered-digest control, set `ECDSA_VERIFY_TAMPERED=1`.
Set `ECDSA_VERIFY_CORPUS=1` to use the varied-input corpus. Run
`ECDSA_VERIFY_IMPL=corpus_check` for its 120-case differential check, set
`ECDSA_VERIFY_CHECK_COUNT` to change that count, and use
`ECDSA_VERIFY_IMPL=profile_glv ECDSA_VERIFY_COUNT=1000` for stage timing.
Use the same `hyperfine --warmup 3 --runs 25` invocation for every path in a
comparison.

## Decision before proof work

The strongest measured candidate is the four-way GLV path, followed by the
two-bit joint window. Before either can join the proved reference, establish
the scalar split identity and bound, secp256k1 endomorphism identity, signed
point semantics, table indexing, and four-way loop refinement for arbitrary
scalars and valid public keys. Then prove the complete verifier's acceptance
result against the common mathematical specification. Mixed addition can be
proved independently as a point-operation refinement if later combination
benchmarks justify it.
