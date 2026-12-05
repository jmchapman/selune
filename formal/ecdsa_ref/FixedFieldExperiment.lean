module

public import FixedField

@[expose] public section

namespace FixedFieldExperiment

def next (x : UInt64) : UInt64 := x * 6364136223846793005 + 1442695040888963407

def nextValue (seed : UInt64) : UInt64 × Nat := Id.run do
  let mut state := seed
  let mut value := 0
  for i in [0:4] do
    state := next state
    value := value + state.toNat * 2 ^ (64 * i)
  return (state, value % FixedField.modulus)

def check : IO Unit := do
  let edge := #[0, 1, 2, 977, FixedField.modulus - 2,
    FixedField.modulus - 1, FixedField.modulus / 2, 2 ^ 255]
  for a in edge do
    for b in edge do
      let fa := FixedField.ofNat a
      let fb := FixedField.ofNat b
      if FixedField.toNat (FixedField.add fa fb) != (a + b) % FixedField.modulus then
        throw <| IO.userError s!"edge addition mismatch: {a}, {b}"
      if FixedField.toNat (FixedField.mul fa fb) != (a * b) % FixedField.modulus then
        throw <| IO.userError s!"edge multiplication mismatch: {a}, {b}"
  let mut seed : UInt64 := 0x9e3779b97f4a7c15
  for _ in [0:2000] do
    let (s1, a) := nextValue seed
    let (s2, b) := nextValue s1
    seed := s2
    let fa := FixedField.ofNat a
    let fb := FixedField.ofNat b
    if FixedField.toNat (FixedField.add fa fb) != (a + b) % FixedField.modulus then
      throw <| IO.userError s!"random addition mismatch: {a}, {b}"
    if FixedField.toNat (FixedField.mul fa fb) != (a * b) % FixedField.modulus then
      throw <| IO.userError s!"random multiplication mismatch: {a}, {b}"
  IO.println "fixed field differential checks passed: 64 edge pairs and 2000 generated pairs"

def benchFixed (count : Nat) : Nat := Id.run do
  let mut x := FixedField.ofNat (FixedField.modulus - 123456789)
  let c := FixedField.ofNat 0x79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798
  for _ in [0:count] do
    x := FixedField.add (FixedField.mul x x) c
  return FixedField.toNat x

def benchNat (count : Nat) : Nat := Id.run do
  let mut x := FixedField.modulus - 123456789
  let c := 0x79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798
  for _ in [0:count] do
    x := (x * x + c) % FixedField.modulus
  return x

end FixedFieldExperiment

def main (args : List String) : IO Unit := do
  match args with
  | ["check"] => FixedFieldExperiment.check
  | ["fixed", count] =>
      IO.println (FixedFieldExperiment.benchFixed (count.toNat!))
  | ["nat", count] =>
      IO.println (FixedFieldExperiment.benchNat (count.toNat!))
  | _ => throw <| IO.userError "usage: fixed-field-experiment check|fixed COUNT|nat COUNT"
