module

public import FixedField
public import FixedField9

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
  let edge := #[0, 1, 2, 977, 2 ^ 29 - 1,
    (2 ^ 29 - 1) * 2 ^ 29,
    (2 ^ 29 - 1) * 2 ^ 58,
    (2 ^ 29 - 1) * 2 ^ 87,
    (2 ^ 29 - 1) * 2 ^ 116,
    (2 ^ 29 - 1) * 2 ^ 145,
    (2 ^ 29 - 1) * 2 ^ 174,
    (2 ^ 29 - 1) * 2 ^ 203,
    (2 ^ 24 - 1) * 2 ^ 232,
    FixedField.modulus - 2, FixedField.modulus - 1,
    FixedField.modulus / 2, 2 ^ 255]
  for a in edge do
    for b in edge do
      let fa := FixedField.ofNat a
      let fb := FixedField.ofNat b
      if FixedField.toNat (FixedField.add fa fb) != (a + b) % FixedField.modulus then
        throw <| IO.userError s!"edge addition mismatch: {a}, {b}"
      if FixedField.toNat (FixedField.mul fa fb) != (a * b) % FixedField.modulus then
        throw <| IO.userError s!"edge multiplication mismatch: {a}, {b}"
      let f9a := FixedField9.ofNat a
      let f9b := FixedField9.ofNat b
      if FixedField9.toNat (FixedField9.add f9a f9b) != (a + b) % FixedField.modulus then
        throw <| IO.userError s!"edge Fe9 addition mismatch: {a}, {b}"
      if FixedField9.toNat (FixedField9.sub f9a f9b) !=
          (a + FixedField.modulus - b) % FixedField.modulus then
        throw <| IO.userError s!"edge Fe9 subtraction mismatch: {a}, {b}"
      if FixedField9.toNat (FixedField9.mul f9a f9b) != (a * b) % FixedField.modulus then
        throw <| IO.userError s!"edge Fe9 multiplication mismatch: {a}, {b}"
      if FixedField9.toNat (FixedField9.sqr f9a) != (a * a) % FixedField.modulus then
        throw <| IO.userError s!"edge Fe9 squaring mismatch: {a}"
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
    let f9a := FixedField9.ofNat a
    let f9b := FixedField9.ofNat b
    if FixedField9.toNat (FixedField9.add f9a f9b) != (a + b) % FixedField.modulus then
      throw <| IO.userError s!"random Fe9 addition mismatch: {a}, {b}"
    if FixedField9.toNat (FixedField9.sub f9a f9b) !=
        (a + FixedField.modulus - b) % FixedField.modulus then
      throw <| IO.userError s!"random Fe9 subtraction mismatch: {a}, {b}"
    if FixedField9.toNat (FixedField9.mul f9a f9b) != (a * b) % FixedField.modulus then
      throw <| IO.userError s!"random Fe9 multiplication mismatch: {a}, {b}"
    if FixedField9.toNat (FixedField9.sqr f9a) != (a * a) % FixedField.modulus then
      throw <| IO.userError s!"random Fe9 squaring mismatch: {a}"
  IO.println s!"both fixed field variants passed: {edge.size * edge.size} edge pairs and 2000 generated pairs"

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

def benchFe9 (count : Nat) : Nat := Id.run do
  let mut x := FixedField9.ofNat (FixedField.modulus - 123456789)
  let c := FixedField9.ofNat 0x79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798
  for _ in [0:count] do
    x := FixedField9.add (FixedField9.mul x x) c
  return FixedField9.toNat x

def benchFe9Sqr (count : Nat) : Nat := Id.run do
  let mut x := FixedField9.ofNat (FixedField.modulus - 123456789)
  let c := FixedField9.ofNat 0x79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798
  for _ in [0:count] do
    x := FixedField9.add (FixedField9.sqr x) c
  return FixedField9.toNat x

end FixedFieldExperiment

def main (args : List String) : IO Unit := do
  match args with
  | ["check"] => FixedFieldExperiment.check
  | ["fixed", count] =>
      IO.println (FixedFieldExperiment.benchFixed (count.toNat!))
  | ["nat", count] =>
      IO.println (FixedFieldExperiment.benchNat (count.toNat!))
  | ["fe9", count] =>
      IO.println (FixedFieldExperiment.benchFe9 (count.toNat!))
  | ["fe9-sqr", count] =>
      IO.println (FixedFieldExperiment.benchFe9Sqr (count.toNat!))
  | _ => throw <| IO.userError "usage: fixed-field-experiment check|fixed COUNT|fe9 COUNT|fe9-sqr COUNT|nat COUNT"
