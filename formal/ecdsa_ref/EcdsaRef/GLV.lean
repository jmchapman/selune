module

public import EcdsaRef.MathlibBridge
public meta import NativeSecpVerify

@[expose] public section

/-!
# First GLV obligations

The secp256k1 endomorphism scales `x` by a cube root of unity and leaves `y`
unchanged. These lemmas establish that the map preserves the curve equation.
They do not yet establish that it preserves point addition or equals scalar
multiplication by `glvLambda`.
-/

namespace EcdsaRef.GLV

variable {F : Type*} [Field F]

theorem scaleX_onAffineCurve (B beta x y : F) (hbeta : beta ^ 3 = 1)
    (hcurve : EcdsaRef.Jacobian.onAffineCurve B x y) :
    EcdsaRef.Jacobian.onAffineCurve B (beta * x) y := by
  unfold EcdsaRef.Jacobian.onAffineCurve at hcurve ⊢
  rw [hcurve, mul_pow, hbeta, one_mul]

theorem scaleX_onProjectiveCurve (B beta X Y Z : F) (hbeta : beta ^ 3 = 1)
    (hcurve : EcdsaRef.Jacobian.onProjectiveCurve B X Y Z) :
    EcdsaRef.Jacobian.onProjectiveCurve B (beta * X) Y Z := by
  unfold EcdsaRef.Jacobian.onProjectiveCurve at hcurve ⊢
  rw [hcurve, mul_pow, hbeta, one_mul]

theorem scaleX_three (beta x : F) (hbeta : beta ^ 3 = 1) :
    beta * (beta * (beta * x)) = x := by
  calc
    beta * (beta * (beta * x)) = beta ^ 3 * x := by ring
    _ = x := by rw [hbeta, one_mul]

theorem scaleX_doubleX (beta X Y : F) (hbeta : beta ^ 3 = 1) :
    EcdsaRef.Jacobian.doubleX (beta * X) Y =
      beta * EcdsaRef.Jacobian.doubleX X Y := by
  have hbeta4 : beta ^ 4 = beta := by
    calc
      beta ^ 4 = beta ^ 3 * beta := by ring
      _ = beta := by rw [hbeta, one_mul]
  unfold EcdsaRef.Jacobian.doubleX
  dsimp
  calc
    (3 * (beta * X) ^ 2) ^ 2 - 2 * (4 * (beta * X) * Y ^ 2) =
        beta ^ 4 * (3 * X ^ 2) ^ 2 - beta * (2 * (4 * X * Y ^ 2)) := by ring
    _ = beta * ((3 * X ^ 2) ^ 2 - 2 * (4 * X * Y ^ 2)) := by
      rw [hbeta4]
      ring

theorem scaleX_doubleY (beta X Y : F) (hbeta : beta ^ 3 = 1) :
    EcdsaRef.Jacobian.doubleY (beta * X) Y =
      EcdsaRef.Jacobian.doubleY X Y := by
  simp only [EcdsaRef.Jacobian.doubleY]
  rw [scaleX_doubleX beta X Y hbeta]
  calc
    (3 * (beta * X) ^ 2) *
        (4 * (beta * X) * Y ^ 2 - beta * EcdsaRef.Jacobian.doubleX X Y) -
        8 * (Y ^ 2) ^ 2 =
      beta ^ 3 *
        ((3 * X ^ 2) * (4 * X * Y ^ 2 - EcdsaRef.Jacobian.doubleX X Y)) -
        8 * (Y ^ 2) ^ 2 := by ring
    _ = _ := by rw [hbeta, one_mul]

theorem secp256k1_beta_cube :
    (NativeSecpVerify.glvBeta : ZMod NativeSecpVerify.p) ^ 3 = 1 := by
  native_decide

theorem secp256k1_beta_nontrivial :
    (NativeSecpVerify.glvBeta : ZMod NativeSecpVerify.p) ≠ 1 := by
  native_decide

theorem secp256k1_lambda_cube :
    (NativeSecpVerify.glvLambda : ZMod NativeSecpVerify.n) ^ 3 = 1 := by
  native_decide

theorem secp256k1_lambda_nontrivial :
    (NativeSecpVerify.glvLambda : ZMod NativeSecpVerify.n) ≠ 1 := by
  native_decide

local instance : Fact (Nat.Prime NativeSecpVerify.p) :=
  ⟨EcdsaRef.Primality.secp256k1_p_prime⟩

theorem secp256k1_phi_on_curve (x y : ZMod NativeSecpVerify.p)
    (hcurve : EcdsaRef.Jacobian.onAffineCurve 7 x y) :
    EcdsaRef.Jacobian.onAffineCurve 7
      ((NativeSecpVerify.glvBeta : ZMod NativeSecpVerify.p) * x) y :=
  scaleX_onAffineCurve 7 _ x y secp256k1_beta_cube hcurve

theorem secp256k1_phi_mathlib_equation (x y : ZMod NativeSecpVerify.p)
    (hcurve : (EcdsaRef.MathlibBridge.shortCurve (7 : ZMod NativeSecpVerify.p)).Equation x y) :
    (EcdsaRef.MathlibBridge.shortCurve (7 : ZMod NativeSecpVerify.p)).Equation
      ((NativeSecpVerify.glvBeta : ZMod NativeSecpVerify.p) * x) y := by
  rw [EcdsaRef.MathlibBridge.shortCurve_equation_iff] at hcurve ⊢
  exact secp256k1_phi_on_curve x y hcurve

end EcdsaRef.GLV
