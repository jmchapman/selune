# Fixed-size secp256k1 field experiment

This isolated branch tests fixed-size field representations for the Lean ECDSA
verifier. It is experimental and is not in PR #17.

The first candidate, `FixedField.lean`, uses sixteen base-2^16 limbs in an
`Array UInt64`. It passed 64 edge-case pairs and 2,000 generated pairs against
`Nat`, but a 100,000-step multiplication/addition chain took 485.7 ms versus
25.5 ms for `Nat` (15 native runs after 3 warmups).

`FixedField9.lean` instead uses nine unrolled `UInt64` fields with eight
29-bit limbs and a 24-bit top limb. It has specialized multiplication,
squaring, and secp256k1 reduction. A 100,000-step chained field benchmark
took 13.7 ms for Fe9 versus 27.2 ms for `Nat`. The experimental native verifier
selects it with `ECDSA_VERIFY_IMPL=fe9`; a 200-digest differential run matched
the existing `Nat` GLV verifier on both affine coordinates and the verdict.

Native process wall time for 1,000 repetitions of one pinned verification on
the local i5-13400T. Lean Fe9, portable MoonBit, and Jasmin were measured
together in a fresh batch of 25 runs after 3 warmups. The `Nat` figure comes
from a separate 15-run batch:

| Path | Mean time |
| --- | ---: |
| Lean verifier, `Nat` GLV | 950.2 ms |
| Lean verifier, Fe9 | 302.3 ms |
| Portable MoonBit Fe9 verifier | 82.5 ms |
| Native Silverfire verifier dispatched to Jasmin | 21.7 ms |

Lean Fe9 was 3.7 times slower than portable MoonBit in the matched batch.
The portable MoonBit comparison uses its GLV/wNAF point loop and an affine
final check. The native Silverfire path uses Jasmin on this x86 host. These
are workload comparisons, not identical algorithm or code-path comparisons.
All times include process startup, which is amortized over the 1,000
repetitions. Raw results: `/tmp/selune-fe9-fresh-matched-1000.json`.

An additional experimental mode, `ECDSA_VERIFY_IMPL=fe9projective`, avoids
the final field inversion by checking whether the Jacobian `X` equals either
`r * Z²` or, when `r + n < p`, `(r + n) * Z²` in the base field. A subsequent
matched 25-run batch measured 306.4 ms for Fe9 with affine conversion and
262.3 ms for Fe9 with the projective check, a 14.4% reduction. Portable
MoonBit measured 82.0 ms and Jasmin 21.7 ms in that batch, making projective
Lean about 3.2 times slower than portable MoonBit. The differential run matched
both affine coordinates and verdicts on 200 varied digests; dedicated checks
exercise both `r` candidates, an incorrect candidate, and infinity. Raw
results: `/tmp/selune-fe9-projective-matched-1000.json`. The measured binary
preceded a small generalization of `checkProjectiveR` to accept `r` as an
argument; the updated binary passed the same differential checks.

`ECDSA_VERIFY_IMPL=fe9projectivedp` builds the 16-entry four-way GLV table
incrementally, adding one point to a previously computed entry for each
nonzero mask. It matched the Nat GLV verifier on both affine coordinates and
verdicts for 200 varied digests. In a fresh matched native batch (25 runs,
3 warmups, 1,000 pinned verifications), it took 224.2 ms; portable MoonBit
took 81.9 ms and Jasmin 21.6 ms. The Lean path is therefore 2.7 times slower
than portable MoonBit in this workload. Against the prior projective table
builder in the same binary, the incremental builder measured 224.1 ms versus
263.9 ms, a 15.1% reduction. Raw results:
`/tmp/selune-fe9-dp-table-1000.json` and
`/tmp/selune-fe9-dp-vs-portable-1000.json`.

Extending the differential check to subtraction and maximal individual limbs
exposed an underflow in the **experimental Lean Fe9 subtraction**: subtracting
`2^29 - 1` from zero failed. Each limb now adds twice its modulus limb before
subtraction, so its intermediate value is nonnegative. The 289 edge pairs and
2,000 generated pairs pass for Fe9 addition, subtraction, multiplication, and
squaring. A post-fix matched batch measured 226.2 ms for Lean Fe9 and 81.6 ms
for portable MoonBit per 1,000 pinned verifications (25 runs, 3 warmups), a
2.8 times gap. Raw results: `/tmp/selune-fe9-dp-subfix-1000.json`. This bug
and fix are confined to the isolated Lean experiment; they do not change
Silverfire's production field code.

An experimental four-way GLV wNAF point loop now uses signed odd digits and
precomputed odd multiples. Width-4 and width-5 modes matched the Nat GLV
point coordinates and verdicts on 200 varied digests; a second check varied
both GLV scalars independently. The pinned valid signature is accepted and a
tampered digest is rejected. In one matched native batch (20 runs, 3 warmups,
1,000 pinned verifications), the existing Fe9 joint loop took 222.9 ms,
wNAF-5 took 186.1 ms, Euclidean scalar inversion with the existing loop took
223.2 ms, and portable MoonBit took 81.7 ms. Thus wNAF-5 improved this Lean
loop by 16.5%; Euclidean inversion made no measurable difference. Raw results:
`/tmp/selune-fe9-wnaf-portable-comparison.json`.

A further experimental mode prepares the fixed generator and endomorphism
tables once outside the repeated verification loop. In a separate matched
batch, ordinary wNAF-5 took 191.9 ms, prepared wNAF-5 took 180.1 ms, and
portable MoonBit took 81.2 ms per 1,000 checks. Preparing the tables saved
6.1% against ordinary wNAF-5 in that batch; prepared Lean remained about
2.2 times slower than portable MoonBit. This mode measures repeated
verification with a reusable fixed-base table. Raw results:
`/tmp/selune-fe9-wnaf-prepared-comparison.json`.
After changing the new table lookup to fail on an invalid digit index, the
final binary passed the same 200-digest differential check and measured
178.8 ms against portable MoonBit's 82.0 ms in a 15-run matched batch.
Raw results: `/tmp/selune-fe9-wnaf-prepared-final.json`.

An additional mode converts the two fixed generator tables to affine field
points once per process and uses mixed Jacobian/affine additions for their
wNAF digits. Batch inversion converts each table with one field inversion.
The mode matched the Nat GLV point coordinates and verdicts on 200 varied
digests, including a second check with both GLV scalars varied. In a matched
25-run batch of 1,000 pinned verifications, the prior prepared mode took
179.9 ms, the mixed mode 169.9 ms, and portable MoonBit 82.5 ms. The mixed
mode saved 5.6% versus prepared Lean and remained about 2.1 times slower
than portable MoonBit. Raw results:
`/tmp/selune-fe9-mixed-g-batch-1000.json`. At one verification, process
startup obscured the small difference (5.3 ms versus 5.6 ms, overlapping
run distributions). A 100-verification batch favored mixed addition, but
was noisy. Raw results: `/tmp/selune-fe9-mixed-g-batch-oneshot.json` and
`/tmp/selune-fe9-mixed-g-batch-100.json`.

CompPoly has proved four-`UInt64` Montgomery secp256k1 fields. A separate
native benchmark in `/tmp/selune-four-limb-bench` copied its zero-import
`Native64x4Defs` runtime kernel and this branch's `FixedField9` module into
one Lean 4.36 executable. Both ran the same chained field operation and
returned identical values at lengths through 1,000, 100,000, and one million
steps, including the specialized-squaring comparison.
In a 25-run batch of one million multiplication-and-addition steps, nine
limbs took 37.2 ms and four-limb Montgomery took 70.6 ms. With the nine-limb
specialized square and CompPoly's generic Montgomery square, the times were
36.8 ms and 69.4 ms. The four-limb kernel was about 1.9 times slower in both
million-step tests. These are field-kernel timings, not a whole-verifier
comparison. The raw results are `/tmp/selune-four-vs-nine-field-chain-1m.json`
and `/tmp/selune-four-vs-nine-sqr-chain-1m.json`. This result applies to
CompPoly's Montgomery design; a different four-limb reduction could perform
differently.
With two changing operands, the one-million-step multiplication-and-addition
chain took 61.4 ms for nine limbs and 82.3 ms for four limbs (25 runs); both
returned the same final value. Each step also advances the second operand by
one field addition. The four-limb kernel was 34.2% slower on this chain, a
smaller gap than in the squaring chain. Raw results:
`/tmp/selune-four-vs-nine-general-chain-1m.json`.

To build and check the experimental native Lean executables from this directory:

```sh
nix develop . --command lake build fixed-field-experiment secp256k1-verify-ref
.lake/build/bin/fixed-field-experiment check
ECDSA_VERIFY_DIFFERENTIAL=1 ECDSA_VERIFY_COUNT=200 .lake/build/bin/secp256k1-verify-ref
```

Existing `spec/silverfire_field_bv_proofs.lean` proves the Nat-level Fe9
reduction result and schoolbook overflow bounds. Those theorems do not yet
establish that this `UInt64` implementation refines the Nat model: this code
groups carries differently, and the representation invariant and operation
closure still need proofs. The verifier's full refinement is also open.

The experimental `EcdsaRef.FixedField9Bounds` module now proves, without
`sorry`, that canonical-width limbs represent a value below `2^256`, that
`ofNat` produces those limb widths, and that
`toNat (ofNat x) = x % modulus` for every `Nat` input. It packages the limb
and field-value bounds as `Canonical`, proves both representation round trips,
and proves equality of canonical-width limb values is equivalent to equality
of their represented `Nat` values. It also proves a generic no-wrap lemma for
the new subtraction limb formula. The module imports the existing Silverfire
field proof directly, proves that the primes and limb interpretations agree,
and transfers its Nat-level reduction result to `ofNat` encoding. For
subtraction specifically, it proves the nine raw `UInt64` limbs have exactly
the value `toNat a + 2p - toNat b`, lie within the model's 512-bit input bound,
and yield the expected modular subtraction when passed to the existing Nat
reduction model. The same input-value and model-reduction facts are proved for
addition. For multiplication, it proves that all 17 actual schoolbook columns
have no `UInt64` overflow, their weighted value equals `toNat a * toNat b`,
and the existing Nat reduction model returns the expected product modulo `p`.
The missing step is still a theorem connecting the optimized `UInt64`
reduction routine itself to that Nat-level result, followed by operation
closure and point and verifier refinement.

The reducer bridge now has reusable proved components: the first 17-column
carry stage preserves the weighted input value, including its split low and
high chains; the secp256k1 folds at bits 261 and 256 are valid modulo `p`;
the parallel `UInt64` Solinas fold computes its stated weighted value without
word overflow; and the following parallel carry pass preserves that value.
The high carry formed before the final fold is also proved not to wrap. The
final carry chain is proved congruent to the preceding weighted value modulo
`p`, its output is below `2p`, and its unrolled limbs match the reducer's
last eight carry operations. Named prefix lemmas keep these proofs within
ordinary Lean resource limits.
The actual `UInt64` canonicalizer is now proved to return a canonical value
modulo `p` for a bounded input below `2p`. The first two staged reductions
are also joined modulo `p`, and trace lemmas match each stage to its unrolled
operations. The full `ReduceSound` proposition remains open: the staged
bounds and trace lemmas still need to be assembled for the exact reducer.
Proof work is paused while verifier optimizations are measured.
