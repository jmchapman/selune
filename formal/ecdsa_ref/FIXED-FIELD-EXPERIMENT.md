# Fixed-size secp256k1 field experiment

This isolated branch tests a sixteen-limb, base-2^16 `UInt64` representation.
`FixedField.lean` implements addition, multiplication, and reduction using the
secp256k1 relation `2^256 = 2^32 + 977 (mod p)`. The reduction and carry bounds
are **not proved**. The module is not used by the verifier or PR #17.

Build and run the native differential executable from this directory:

```sh
nix develop . --command lake build fixed-field-experiment
.lake/build/bin/fixed-field-experiment check
```

The check compared 64 edge-case input pairs and 2,000 deterministically
generated pairs against the existing `Nat` arithmetic. Both modes of the
100,000-step multiplication/addition chain returned the same value.

On the local i5-13400T, 15 native process runs after 3 warmups measured
485.7 ms for fixed limbs and 25.5 ms for `Nat`, so this candidate is about
19 times slower in this microbenchmark. Reproduce with:

```sh
nix develop . --command hyperfine --warmup 3 --runs 15 \
  './.lake/build/bin/fixed-field-experiment fixed 100000' \
  './.lake/build/bin/fixed-field-experiment nat 100000'
```

The current implementation uses boxed arrays and 256 schoolbook limb products
per multiplication. This measurement does not rule out a more compact
representation, unrolled operations, or a different native backend. It does
not justify replacing the proved `Nat` verifier yet.
