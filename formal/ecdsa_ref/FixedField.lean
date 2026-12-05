module

@[expose] public section

/-! An experimental secp256k1 field representation using sixteen 16-bit limbs.
    Multiplication and reduction use only UInt64 arithmetic after input conversion.
    This module is intentionally separate from the proved Nat verifier. -/

namespace FixedField

def base : UInt64 := 0x10000
def mask : UInt64 := 0xFFFF
def modulus : Nat := 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F

theorem modulus_eq_pseudoMersenne : modulus = 2 ^ 256 - 2 ^ 32 - 977 := by decide

structure Elem where
  limbs : Array UInt64
deriving Inhabited, BEq

def zero : Elem := ⟨Array.replicate 16 0⟩
def one : Elem := ⟨#[1] ++ Array.replicate 15 0⟩

def ofNat (value : Nat) : Elem := Id.run do
  let mut x := value % modulus
  let mut limbs := Array.replicate 16 (0 : UInt64)
  for i in [0:16] do
    limbs := limbs.set! i (UInt64.ofNat (x % 0x10000))
    x := x / 0x10000
  return ⟨limbs⟩

def toNat (a : Elem) : Nat := Id.run do
  let mut result := 0
  for i in [0:16] do
    result := result + (a.limbs.getD i 0).toNat * 0x10000 ^ i
  return result

def pLimb (i : Nat) : UInt64 :=
  if i == 0 then 0xFC2F else if i == 2 then 0xFFFE else 0xFFFF

def geModulus (a : Array UInt64) : Bool := Id.run do
  for rev in [0:16] do
    let i := 15 - rev
    let x := a.getD i 0
    let y := pLimb i
    if x > y then return true
    if x < y then return false
  return true

def subtractModulus (a : Array UInt64) : Array UInt64 := Id.run do
  let mut result := a
  let mut borrow : UInt64 := 0
  for i in [0:16] do
    let x := a.getD i 0
    let y := pLimb i + borrow
    if x >= y then
      result := result.set! i (x - y)
      borrow := 0
    else
      result := result.set! i (x + base - y)
      borrow := 1
  return result

def normalize (a : Array UInt64) : Array UInt64 := Id.run do
  let mut t := a
  -- Each pass carries low limbs and folds 2^256 = 2^32 + 977.
  for _ in [0:4] do
    for i in [0:16] do
      let value := t.getD i 0
      t := t.set! i (value &&& mask)
      t := t.set! (i + 1) ((t.getD (i + 1) 0) + value / base)
    let high := t.getD 16 0
    t := t.set! 16 0
    t := t.set! 0 ((t.getD 0 0) + 977 * high)
    t := t.set! 2 ((t.getD 2 0) + high)
  let low := t.extract 0 16
  return if geModulus low then subtractModulus low else low

def add (a b : Elem) : Elem := Id.run do
  let mut t := Array.replicate 17 (0 : UInt64)
  for i in [0:16] do
    t := t.set! i ((a.limbs.getD i 0) + (b.limbs.getD i 0))
  return ⟨normalize t⟩

def mul (a b : Elem) : Elem := Id.run do
  let mut t := Array.replicate 32 (0 : UInt64)
  for i in [0:16] do
    for j in [0:16] do
      let index := i + j
      let product := (a.limbs.getD i 0) * (b.limbs.getD j 0)
      t := t.set! index ((t.getD index 0) + product)
  -- Descending fold also handles high coefficients created by earlier folds.
  for rev in [0:16] do
    let i := 31 - rev
    let high := t.getD i 0
    t := t.set! i 0
    t := t.set! (i - 16) ((t.getD (i - 16) 0) + 977 * high)
    t := t.set! (i - 14) ((t.getD (i - 14) 0) + high)
  return ⟨normalize t⟩

end FixedField
