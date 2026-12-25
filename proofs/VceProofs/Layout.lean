/-!
# Layout model (core/layout/layout.hh, layout.cc)

MODEL, not the C++: values are `Int` (exact arithmetic). IEEE-754 `float`
rounding, NaN/Inf and the float division `actualHeight / referenceHeight` are
OUT OF SCOPE. Gap covered by core/tests/layout_test.cc (concrete float checks).
-/

namespace VceProofs

/-! ## clampScroll -/

/-- Model of `clampScroll` (core/layout/layout.hh:40):
`max 0 (min scroll (max 0 (contentH - viewH)))`. -/
def clampScroll (s c v : Int) : Int := max 0 (min s (max 0 (c - v)))

/-- Models `clampScroll` (layout.hh:40). Result is always in `[0, max 0 (c-v)]`
(no precondition). Test gap: layout_test.cc (clampScroll block). -/
theorem clampScroll_range (s c v : Int) :
    0 ≤ clampScroll s c v ∧ clampScroll s c v ≤ max 0 (c - v) := by
  unfold clampScroll; omega

/-- Models `clampScroll` (layout.hh:40): idempotent. Test: layout_test.cc. -/
theorem clampScroll_idem (s c v : Int) :
    clampScroll (clampScroll s c v) c v = clampScroll s c v := by
  unfold clampScroll; omega

/-- Models `clampScroll` (layout.hh:40): identity when already in range.
Test: layout_test.cc ("in range" case). -/
theorem clampScroll_id (s c v : Int) (h0 : 0 ≤ s) (h1 : s ≤ max 0 (c - v)) :
    clampScroll s c v = s := by
  unfold clampScroll; omega

/-- Models `clampScroll` (layout.hh:40): content that fits (`c ≤ v`) cannot
scroll. Test: layout_test.cc ("fits" case). -/
theorem clampScroll_fits (s c v : Int) (h : c ≤ v) : clampScroll s c v = 0 := by
  unfold clampScroll; omega

/-! ## UiScale -/

/-- Model of `UiScale::factor` (layout.hh:23). `q` stands for the exact
quotient `actualHeight / referenceHeight` (the float division is out of
scope), `fl` for `floorScale`. -/
def factor (q fl : Int) : Int := max q fl

/-- Model of `UiScale::cappedFactor` (layout.hh:30). -/
def cappedFactor (q fl cap : Int) : Int := min (factor q fl) cap

/-- Models `UiScale::factor` (layout.hh:23): never below the floor, hence
strictly positive when `floorScale > 0`. Test: layout_test.cc (UiScale, 200px
case). -/
theorem factor_floor (q fl : Int) : fl ≤ factor q fl := by
  unfold factor; omega

theorem factor_pos (q fl : Int) (h : 0 < fl) : 0 < factor q fl := by
  unfold factor; omega

/-- Models `UiScale::factor` (layout.hh:23): equals the proportional value
above the floor (NOT capped), the floor below it. Test: layout_test.cc. -/
theorem factor_eq (q fl : Int) :
    (fl ≤ q → factor q fl = q) ∧ (q ≤ fl → factor q fl = fl) := by
  unfold factor; omega

/-- Models `UiScale::factor` (layout.hh:23): monotone in the height. -/
theorem factor_mono (q1 q2 fl : Int) (h : q1 ≤ q2) : factor q1 fl ≤ factor q2 fl := by
  unfold factor; omega

/-- Models `UiScale::factor` with an integer division model of
`actualHeight / referenceHeight` (floor rounding differs from float division;
only monotonicity is claimed): for `referenceHeight > 0` bigger windows never
give a smaller factor. -/
theorem factor_mono_height (a1 a2 r fl : Int) (hr : 0 < r) (h : a1 ≤ a2) :
    factor (a1 / r) fl ≤ factor (a2 / r) fl :=
  factor_mono _ _ _ (Int.ediv_le_ediv hr h)

/-- Models `UiScale::cappedFactor` (layout.hh:30): never above the cap.
Test: layout_test.cc (cappedFactor block). -/
theorem cappedFactor_le_cap (q fl cap : Int) : cappedFactor q fl cap ≤ cap := by
  unfold cappedFactor factor; omega

/-- Models `cappedFactor` (layout.hh:30): when `floorScale ≤ cap`, the floor
still holds ("floor wins" case of layout_test.cc), and below the cap it equals
`factor`. -/
theorem cappedFactor_floor (q fl cap : Int) (h : fl ≤ cap) :
    fl ≤ cappedFactor q fl cap := by
  unfold cappedFactor factor; omega

theorem cappedFactor_eq (q fl cap : Int) (h : factor q fl ≤ cap) :
    cappedFactor q fl cap = factor q fl := by
  unfold cappedFactor; omega

/-- FINDING (layout.hh:30-32): `cappedFactor` does not guard `cap < floorScale`:
the cap then wins over the floor and the result is below `floorScale` (and can
be zero or negative). The documented "never zero/negative" guarantee holds only
if `cap ≥ floorScale > 0`. -/
theorem cappedFactor_cap_below_floor (q fl cap : Int) (h : cap < fl) :
    cappedFactor q fl cap = cap ∧ cap < fl := by
  unfold cappedFactor factor; omega

/-! ## Rect, docks, centerIn -/

/-- Integer model of `Rect` {x, y, w, h} (types.hh). -/
structure Rect where
  x : Int
  y : Int
  w : Int
  h : Int

/-- Half-open point membership `x ≤ px < x+w ∧ y ≤ py < y+h`. -/
def Rect.contains (r : Rect) (px py : Int) : Prop :=
  r.x ≤ px ∧ px < r.x + r.w ∧ r.y ≤ py ∧ py < r.y + r.h

def Rect.area (r : Rect) : Int := r.w * r.h

/-- Model of `dockTop` (core/layout/layout.cc:3): returns (strip, remainder). -/
def dockTop (c : Rect) (t : Int) : Rect × Rect :=
  (⟨c.x, c.y, c.w, t⟩, ⟨c.x, c.y + t, c.w, c.h - t⟩)

/-- Model of `dockBottom` (layout.cc:10). -/
def dockBottom (c : Rect) (t : Int) : Rect × Rect :=
  (⟨c.x, c.y + c.h - t, c.w, t⟩, ⟨c.x, c.y, c.w, c.h - t⟩)

/-- Model of `dockLeft` (layout.cc:16). -/
def dockLeft (c : Rect) (t : Int) : Rect × Rect :=
  (⟨c.x, c.y, t, c.h⟩, ⟨c.x + t, c.y, c.w - t, c.h⟩)

/-- Model of `dockRight` (layout.cc:23). -/
def dockRight (c : Rect) (t : Int) : Rect × Rect :=
  (⟨c.x + c.w - t, c.y, t, c.h⟩, ⟨c.x, c.y, c.w - t, c.h⟩)

/-- Models `dockTop` (layout.cc:3). Precondition `0 ≤ t ≤ c.h` (the C++ does
NOT clamp `thickness`). Then: remainder size ≥ 0, strip and remainder are
disjoint, and their union is the container (point-wise), plus area
conservation. Test gap: layout_test.cc (dockTop block, concrete floats). -/
theorem dockTop_partition (c : Rect) (t : Int) (h0 : 0 ≤ t) (h1 : t ≤ c.h) :
    0 ≤ (dockTop c t).2.h ∧
    (∀ px py, ¬((dockTop c t).1.contains px py ∧ (dockTop c t).2.contains px py)) ∧
    (∀ px py, c.contains px py ↔
        ((dockTop c t).1.contains px py ∨ (dockTop c t).2.contains px py)) ∧
    (dockTop c t).1.area + (dockTop c t).2.area = c.area := by
  simp only [dockTop, Rect.contains, Rect.area]
  refine ⟨by omega, ?_, ?_, ?_⟩
  · intro px py; omega
  · intro px py; omega
  · rw [Int.mul_sub]; omega

/-- Models `dockBottom` (layout.cc:10); same statement and precondition. -/
theorem dockBottom_partition (c : Rect) (t : Int) (h0 : 0 ≤ t) (h1 : t ≤ c.h) :
    0 ≤ (dockBottom c t).2.h ∧
    (∀ px py, ¬((dockBottom c t).1.contains px py ∧ (dockBottom c t).2.contains px py)) ∧
    (∀ px py, c.contains px py ↔
        ((dockBottom c t).1.contains px py ∨ (dockBottom c t).2.contains px py)) ∧
    (dockBottom c t).1.area + (dockBottom c t).2.area = c.area := by
  simp only [dockBottom, Rect.contains, Rect.area]
  refine ⟨by omega, ?_, ?_, ?_⟩
  · intro px py; omega
  · intro px py; omega
  · rw [Int.mul_sub]; omega

/-- Models `dockLeft` (layout.cc:16); precondition `0 ≤ t ≤ c.w`. -/
theorem dockLeft_partition (c : Rect) (t : Int) (h0 : 0 ≤ t) (h1 : t ≤ c.w) :
    0 ≤ (dockLeft c t).2.w ∧
    (∀ px py, ¬((dockLeft c t).1.contains px py ∧ (dockLeft c t).2.contains px py)) ∧
    (∀ px py, c.contains px py ↔
        ((dockLeft c t).1.contains px py ∨ (dockLeft c t).2.contains px py)) ∧
    (dockLeft c t).1.area + (dockLeft c t).2.area = c.area := by
  simp only [dockLeft, Rect.contains, Rect.area]
  refine ⟨by omega, ?_, ?_, ?_⟩
  · intro px py; omega
  · intro px py; omega
  · rw [Int.sub_mul]; omega

/-- Models `dockRight` (layout.cc:23); precondition `0 ≤ t ≤ c.w`. -/
theorem dockRight_partition (c : Rect) (t : Int) (h0 : 0 ≤ t) (h1 : t ≤ c.w) :
    0 ≤ (dockRight c t).2.w ∧
    (∀ px py, ¬((dockRight c t).1.contains px py ∧ (dockRight c t).2.contains px py)) ∧
    (∀ px py, c.contains px py ↔
        ((dockRight c t).1.contains px py ∨ (dockRight c t).2.contains px py)) ∧
    (dockRight c t).1.area + (dockRight c t).2.area = c.area := by
  simp only [dockRight, Rect.contains, Rect.area]
  refine ⟨by omega, ?_, ?_, ?_⟩
  · intro px py; omega
  · intro px py; omega
  · rw [Int.sub_mul]; omega

/-- Models all four docks (layout.cc:3-27). Area is conserved algebraically for
ANY `t` (no precondition), so area alone does not detect misuse. -/
theorem dock_area_any (c : Rect) (t : Int) :
    (dockTop c t).1.area + (dockTop c t).2.area = c.area ∧
    (dockBottom c t).1.area + (dockBottom c t).2.area = c.area ∧
    (dockLeft c t).1.area + (dockLeft c t).2.area = c.area ∧
    (dockRight c t).1.area + (dockRight c t).2.area = c.area := by
  simp only [dockTop, dockBottom, dockLeft, dockRight, Rect.area]
  refine ⟨?_, ?_, ?_, ?_⟩ <;> first | (rw [Int.mul_sub]; omega) | (rw [Int.sub_mul]; omega)

/-- FINDING (layout.cc:3-27): the docks do not clamp `thickness`. With
`t > c.h` the remainder of `dockTop` has NEGATIVE height `c.h - t`, and the strip
sticks out of the container (height `t > c.h`). Concrete witness. -/
theorem dockTop_overdock_finding :
    let c : Rect := ⟨0, 0, 10, 5⟩
    0 > (dockTop c 8).2.h ∧ ¬ (∀ px py, (dockTop c 8).1.contains px py → c.contains px py) := by
  refine ⟨by decide, fun h => ?_⟩
  have := h 0 6 (by simp [dockTop, Rect.contains])
  simp [Rect.contains] at this

/-- FINDING (layout.cc:3-27): negative `thickness` (e.g. `-3`) gives a strip of
negative height and a remainder LARGER than the container (height `c.h+3`). -/
theorem dockTop_negative_finding :
    let c : Rect := ⟨0, 0, 10, 5⟩
    (dockTop c (-3)).1.h < 0 ∧ c.h < (dockTop c (-3)).2.h := by
  decide

/-- Model of `centerIn` (layout.cc:29) in DOUBLED coordinates (the C++ multiplies
by `0.5f`, which is not an integer): returns `(2*x, 2*y)` of the child. -/
def centerIn2 (c : Rect) (w h : Int) : Int × Int :=
  (2 * c.x + (c.w - w), 2 * c.y + (c.h - h))

/-- Models `centerIn` (layout.cc:29): equal margins on both axes (the doubled
left margin equals the doubled right margin, both equal `c.w - w`), the child
keeps its size, and when the child fits (`w ≤ c.w`, `h ≤ c.h`) the margins are
non-negative, i.e. the child lies inside the container. When it does not fit the
margins are equal but negative (symmetric overflow); the C++ does not clamp.
Test gap: layout_test.cc (centerIn block). -/
theorem centerIn_centered (c : Rect) (w h : Int) :
    let p := centerIn2 c w h
    -- doubled left margin = doubled right margin
    (p.1 - 2 * c.x = 2 * (c.x + c.w) - (p.1 + 2 * w)) ∧
    (p.2 - 2 * c.y = 2 * (c.y + c.h) - (p.2 + 2 * h)) ∧
    (w ≤ c.w → h ≤ c.h →
      2 * c.x ≤ p.1 ∧ p.1 + 2 * w ≤ 2 * (c.x + c.w) ∧
      2 * c.y ≤ p.2 ∧ p.2 + 2 * h ≤ 2 * (c.y + c.h)) := by
  simp only [centerIn2]
  refine ⟨by omega, by omega, fun a b => by omega⟩

/-! ## RowCursor / ColumnCursor -/

/-- Model of `RowCursor::next` (layout.hh:58): returns (rect x, new cursor x). -/
def rowNext (x gap w : Int) : Int × Int := (x, x + w + gap)

/-- Models `RowCursor::next` (layout.hh:58): consecutive rects advance by
`w + gap`; with `w ≥ 0`, `gap ≥ 0` the second starts at or after the end of the
first (no overlap). `ColumnCursor::next` (layout.hh:70) is the same on `y`/`h`.
Test: layout_test.cc (RowCursor/ColumnCursor). -/
theorem rowNext_chain (x gap w1 : Int) (_hw : 0 ≤ w1) (hg : 0 ≤ gap) :
    (rowNext x gap w1).2 = x + w1 + gap ∧ x + w1 ≤ (rowNext x gap w1).2 := by
  refine ⟨rfl, ?_⟩
  show x + w1 ≤ x + w1 + gap
  omega

end VceProofs

#print axioms VceProofs.clampScroll_range
#print axioms VceProofs.clampScroll_idem
#print axioms VceProofs.clampScroll_id
#print axioms VceProofs.clampScroll_fits
#print axioms VceProofs.factor_floor
#print axioms VceProofs.factor_pos
#print axioms VceProofs.factor_eq
#print axioms VceProofs.factor_mono
#print axioms VceProofs.factor_mono_height
#print axioms VceProofs.cappedFactor_le_cap
#print axioms VceProofs.cappedFactor_floor
#print axioms VceProofs.cappedFactor_eq
#print axioms VceProofs.cappedFactor_cap_below_floor
#print axioms VceProofs.dockTop_partition
#print axioms VceProofs.dockBottom_partition
#print axioms VceProofs.dockLeft_partition
#print axioms VceProofs.dockRight_partition
#print axioms VceProofs.dock_area_any
#print axioms VceProofs.dockTop_overdock_finding
#print axioms VceProofs.dockTop_negative_finding
#print axioms VceProofs.centerIn_centered
#print axioms VceProofs.rowNext_chain
