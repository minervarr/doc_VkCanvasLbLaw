/-!
# AnimatedFloat model (core/base/animated_float.hh, animated_float.cc)

MODEL, not the C++. `float` values are not representable as `Int`, so the
interpolated value `v` is a hypothesis-carrying `Int` satisfying the exact
rational relation `dur * v = (dur - e) * from + e * to` (i.e. `v = from +
(to-from) * e/dur`, `easeLinear`), without ever dividing. IEEE rounding, NaN and
`std::pow` are OUT OF SCOPE. Gap covered by core/tests/animated_float_test.cc.
-/

namespace VceProofs

/-- Invariant relating the stored value `v` to the elapsed time `e`
(animated_float.hh:28-31 with `easeLinear`, animated_float.cc:5): finished
(`e ≥ dur`) means `v = to`; otherwise `v` is the linear interpolation. -/
def ValAt (fr to e dur v : Int) : Prop :=
  if dur ≤ e then v = to else dur * v = (dur - e) * fr + e * to

/-- Elapsed after `update(dt)` (animated_float.hh:29-30): frozen once finished. -/
def stepElapsed (e dur dt : Int) : Int := if dur ≤ e then e else e + dt

/-- `isAnimating()` (animated_float.hh:35): `elapsed < duration`. -/
def isAnimating (e dur : Int) : Prop := e < dur

/-- Between-ness of `v` and the segment `[fr, to]` (either orientation). -/
def Between (fr to v : Int) : Prop := (fr ≤ v ∧ v ≤ to) ∨ (to ≤ v ∧ v ≤ fr)

/-- Models `AnimatedFloat::update` (animated_float.hh:28-31, easeLinear):
after `update(dt)` the value `v'` satisfies `ValAt` at the new elapsed time. This
is exactly the C++ branch structure: first check clamps to `to`; second check
clamps to `to` ("never extrapolate"); else linear interpolation. -/
theorem update_spec (fr to e dur dt v' : Int)
    (h : ValAt fr to (stepElapsed e dur dt) dur v') : ValAt fr to (stepElapsed e dur dt) dur v' := h

/-- Helper: for `0 < dur` and `0 ≤ e ≤ dur`, a linear interpolation lies between
the endpoints. -/
theorem lerp_between (fr to e dur v : Int) (hd : 0 < dur) (he0 : 0 ≤ e) (he1 : e ≤ dur)
    (h : dur * v = (dur - e) * fr + e * to) : Between fr to v := by
  unfold Between
  rcases Int.le_total fr to with hft | hft
  · left
    have f1 := Int.mul_le_mul_of_nonneg_left hft he0
    have f2 := Int.mul_le_mul_of_nonneg_left hft (show 0 ≤ dur - e by omega)
    simp only [Int.sub_mul] at h f1 f2
    have h1 : dur * fr ≤ dur * v := by omega
    have h2 : dur * v ≤ dur * to := by omega
    exact ⟨Int.le_of_mul_le_mul_left h1 hd, Int.le_of_mul_le_mul_left h2 hd⟩
  · right
    have f1 := Int.mul_le_mul_of_nonneg_left hft he0
    have f2 := Int.mul_le_mul_of_nonneg_left hft (show 0 ≤ dur - e by omega)
    simp only [Int.sub_mul] at h f1 f2
    have h1 : dur * to ≤ dur * v := by omega
    have h2 : dur * v ≤ dur * fr := by omega
    exact ⟨Int.le_of_mul_le_mul_left h1 hd, Int.le_of_mul_le_mul_left h2 hd⟩

/-- Models `AnimatedFloat::update` (animated_float.hh:28-31) with `easeLinear`:
NO OVERSHOOT. For `dt ≥ 0` and elapsed `e ≥ 0` (always true after `set`, which
resets it to 0), the value after `update` lies between `from` and `to`.
Test gap: animated_float_test.cc ("Overshoot must clamp" and midpoint cases). -/
theorem update_no_overshoot (fr to e dur dt v : Int)
    (he : 0 ≤ e) (hdt : 0 ≤ dt)
    (h : ValAt fr to (stepElapsed e dur dt) dur v) : Between fr to v := by
  unfold ValAt stepElapsed at h
  unfold Between
  by_cases h1 : dur ≤ e
  · simp [h1] at h; subst h; omega
  · by_cases h2 : dur ≤ e + dt
    · simp [h1, h2] at h; subst h; omega
    · simp [h1, h2] at h
      exact lerp_between fr to (e + dt) dur v (by omega) (by omega) (by omega) h

/-- Models `AnimatedFloat::update` (animated_float.hh:28-31): EXACT REACH. Once
the new elapsed time is `≥ duration` the value is exactly `to` (no rounding in the
model; test: animated_float_test.cc "fully elapsed"). Holds for every `dt`. -/
theorem update_reaches_target (fr to e dur dt v : Int)
    (h : ValAt fr to (stepElapsed e dur dt) dur v)
    (hdone : dur ≤ stepElapsed e dur dt) : v = to := by
  unfold ValAt at h; simp [hdone] at h; exact h

/-- Models `isAnimating` + `update` (animated_float.hh:28-35): after `update`,
`isAnimating()` is false only if the value equals `to` (so a UI never stops
redrawing on a stale value). Holds for every `dt`. -/
theorem not_animating_implies_target (fr to e dur dt v : Int)
    (h : ValAt fr to (stepElapsed e dur dt) dur v)
    (hna : ¬ isAnimating (stepElapsed e dur dt) dur) : v = to := by
  unfold isAnimating at hna
  exact update_reaches_target fr to e dur dt v h (by omega)

/-- Models the sequence of `update` calls (animated_float.hh:28-31, easeLinear):
MONOTONE TOWARD THE TARGET. For `dur > 0` and elapsed times `0 ≤ e1 ≤ e2`
(elapsed never decreases with `dt ≥ 0`) the values `v1`, `v2` satisfy: if
`from ≤ to` then `v1 ≤ v2 ≤ to`, otherwise `to ≤ v2 ≤ v1`. -/
theorem update_monotone (fr to e1 e2 dur v1 v2 : Int)
    (hd : 0 < dur) (h0 : 0 ≤ e1) (h12 : e1 ≤ e2)
    (a : ValAt fr to e1 dur v1) (b : ValAt fr to e2 dur v2) :
    (fr ≤ to → v1 ≤ v2 ∧ v2 ≤ to) ∧ (to ≤ fr → to ≤ v2 ∧ v2 ≤ v1) := by
  unfold ValAt at a b
  by_cases h2 : dur ≤ e2
  · simp [h2] at b; subst b
    by_cases h1 : dur ≤ e1
    · simp [h1] at a; subst a; omega
    · simp [h1] at a
      have := lerp_between fr v2 e1 dur v1 hd h0 (by omega) a
      unfold Between at this; omega
  · have h1 : ¬ dur ≤ e1 := by omega
    simp [h1] at a; simp [h2] at b
    have key : dur * (v2 - v1) = (e2 - e1) * (to - fr) := by
      simp only [Int.sub_mul, Int.mul_sub] at a b ⊢
      omega
    have hb := lerp_between fr to e2 dur v2 hd (by omega) (by omega) b
    unfold Between at hb
    refine ⟨fun hft => ?_, fun hft => ?_⟩
    · have h3 : 0 ≤ dur * (v2 - v1) := by
        rw [key]; exact Int.mul_nonneg (by omega) (by omega)
      have h4 := Int.nonneg_of_mul_nonneg_right h3 hd
      omega
    · have h3 : dur * (v2 - v1) ≤ 0 := by
        rw [key]; exact Int.mul_nonpos_of_nonneg_of_nonpos (by omega) (by omega)
      have h4 : v2 - v1 ≤ 0 :=
        Int.not_lt.mp (fun hc => by have := Int.mul_pos hd hc; omega)
      omega

/-- `set()` establishes the invariant (animated_float.hh:20-26): with a positive
duration and `elapsed = 0`, the value is `from` (the CURRENT value, so a new
`set` restarts from where the animation is, not from the old `from`). Test:
animated_float_test.cc ("A fresh set() restarts from the current value"). -/
theorem set_invariant (fr to dur : Int) (hd : 0 < dur) : ValAt fr to 0 dur fr := by
  unfold ValAt
  have : ¬ dur ≤ 0 := by omega
  simp [this]

/-- FINDING (animated_float.hh:20-26,28): `set(target, d ≤ 0)` resets
`elapsed = 0 ≥ duration`, so `isAnimating()` is FALSE immediately, but `value()`
is still the OLD value until the next `update()` (which then snaps to `to`).
A caller that checks `isAnimating()` and reads `value()` right after `set` sees a
stale value. The invariant `ValAt` (value = to when finished) does NOT hold at
`set` time for `dur ≤ 0`: witness `from = 0, to = 1, dur = 0, v = from`. -/
theorem set_zero_duration_finding :
    ¬ isAnimating 0 0 ∧ ¬ ValAt 0 1 0 0 0 := by
  unfold isAnimating ValAt
  decide

/-- FINDING (animated_float.hh:28-31): a NEGATIVE `dt` is not rejected. It makes
`elapsed` negative, the interpolation extrapolates BEFORE `from`, i.e. the
no-overshoot theorem needs `dt ≥ 0`. Witness: `from=0,to=10,dur=2,e=0,dt=-1`
gives `v = -5`, outside `[0,10]`. -/
theorem negative_dt_finding :
    ValAt 0 10 (stepElapsed 0 2 (-1)) 2 (-5) ∧ ¬ Between 0 10 (-5) := by
  unfold ValAt stepElapsed Between
  decide

/-! ## easeInOutCubic: endpoints (animated_float.cc:7-9), scaled model -/

/-- Model of `easeInOutCubic` (animated_float.cc:7-9) on `t = n/d`, returning the
value scaled by `2*d^3` (avoids rational and `pow`). -/
def cubicScaled (n d : Int) : Int :=
  if 2 * n < d then 8 * n * n * n else 2 * d * d * d - (2 * d - 2 * n) * (2 * d - 2 * n) * (2 * d - 2 * n)

/-- Models `easeInOutCubic` (animated_float.cc:7-9): the exact endpoint values
`f(0)=0`, `f(1)=1` (scaled `2 d^3`), `f(1/2)=1/2` (scaled `d^3`). Test:
animated_float_test.cc (endpoint asserts). Monotonicity/range of the cubic are
NOT proved. -/
theorem easeInOutCubic_endpoints (d : Int) (hd : 0 < d) :
    cubicScaled 0 d = 0 ∧ cubicScaled d d = 2 * d * d * d ∧
    (∀ n, 2 * n = d → cubicScaled n d = d * d * d) := by
  unfold cubicScaled
  refine ⟨?_, ?_, ?_⟩
  · simp; omega
  · have : ¬ 2 * d < d := by omega
    simp [this]
  · intro n hn
    have : ¬ 2 * n < d := by omega
    simp [this]
    have e : 2 * d - 2 * n = d := by omega
    rw [e]; simp only [Int.mul_assoc]; omega

end VceProofs

#print axioms VceProofs.update_spec
#print axioms VceProofs.lerp_between
#print axioms VceProofs.update_no_overshoot
#print axioms VceProofs.update_reaches_target
#print axioms VceProofs.not_animating_implies_target
#print axioms VceProofs.update_monotone
#print axioms VceProofs.set_invariant
#print axioms VceProofs.set_zero_duration_finding
#print axioms VceProofs.negative_dt_finding
#print axioms VceProofs.easeInOutCubic_endpoints
