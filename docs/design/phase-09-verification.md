# Phase IX — Compiler Verification and Static Guarantees

> Grand vision §Phase IX · Status: **designed** · Scope: **Core direction**

## 1. Purpose & scope

Make the compiler increasingly capable of checking system invariants —
ownership, resource lifecycle, memory boundaries, type invariants, valid state
transitions, capability use, DMA usage, concurrency, secret handling — while
clearly distinguishing *statically checked*, *runtime-verified*, and
*unguaranteeable* properties. This phase also covers compiler *correctness*
(differential testing, fuzzing, property-based testing).

## 2. Current state

- The checking that exists is lexical/structural (phase-02's AstGen map, P1a/
  P1b, `vaara` gates) — it checks *syntax-shaped* patterns, not *dataflow*.
- There is no contract/precondition/postcondition system, no effect system, and
  no static verification beyond what the type system already does.
- Compiler-correctness testing exists in inherited Zig form: the `test/cases`
  suite (behaviour/compile_errors), plus the repo's own discipline
  (genuineness probes, wrong-column probes, cache hygiene). Differential
  testing against Zig is *available* while semantics are shared but not yet
  systematised.

Limitations:

- No way to state "this function requires `p != null`" or "this state machine
  only transitions `A → B → C`" and have it checked.
- Verification levels are not formalised; a guarantee's scope is prose.

## 3. Zinux requirements

- **Valid state transitions.** `dma_own.zig`'s state machine, capability
  lifecycle, and driver init sequences all encode invariants that are today
  only host-tested, not compiler-checked.
- **Resource lifecycle validation** (phase-02 L5) is the first taste: the
  compiler should list unconsumed owned resources.
- **Differential testing while Zig is a reference.** The sync ledger's whole
  premise is that Zig 0.16 is a meaningful oracle *today*; that window closes
  as Väinölang diverges, so differential testing should be built now, not later.

## 4. Problem definition

The compiler cannot express or check the invariants the kernel cares most
about, and the *boundary* between what is checked and what is not is unclear to
consumers. The risk is over-claiming (marketing a lexical check as a dataflow
guarantee) — grand vision §2.4 and §6.2 both warn against this.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Full formal verification (seL4-style) of the kernel | **Reject as a phase goal.** Only selected critical components, only if justified (grand vision §Phase IX "where justified"). |
| Ada/SPARK-style contracts (`pre`/`post`) | **Adopt directionally** as the eventual contract layer (phase-02/`Vainolang_Language_Vision.md` §8). |
| Effect system | **Defer** (overlaps phase-07's rejected effect-system ambition). |
| Verification levels (static / runtime / unguaranteed) | **Adopt** as the defining taxonomy of this phase. |

## 6. Proposed architecture

**V1 — The three-way guarantee taxonomy.** Every language guarantee is tagged
exactly one of: *statically checked* (compiler proves), *runtime-verified*
(kernel/registry/hardware enforces), or *unguaranteeable* (documented
convention). This taxonomy becomes a `LANGSPEC.md` requirement (phase-01) and
the header of every design doc's safety section. This is the cheap, immediate
win.

**V2 — Contract layer (`pre`/`post`/`invariant`).** A compile-time-evaluated
assertion system: `pre`/`post` conditions on functions, `invariant` on state
machines, checked in Debug/ReleaseSafe and *documented* in ReleaseFast. Must be
a contextual/declaration form lowering to existing `@assert`-style comptime
evaluation; no new ZIR tag. Targets: `dma_own` transitions, capability
lifecycle, page-table invariants.

**V3 — Verification-level ladder.** Publish, per guarantee, which of V1's three
levels it occupies, so a consumer can see exactly what is and isn't proven.

**V4 — Compiler-correctness tooling.** Systematise what already exists ad hoc:
differential testing against pinned Zig (while shared), property-based tests
for the borrow/move checker, fuzzing the parser/AstGen, and optimisation-
correctness tests. Add a "wrong-column must fail" harness as a first-class CI
step.

V1/V4 are immediately actionable; V2/V3 are contingent on a consumer invariant
that justifies them.

## 7. Safety implications

The meta-risk is *over-claiming*. A lexical borrow check is not a dataflow
proof; a `pre`/`post` contract that is stripped in ReleaseFast must say so. V1
exists precisely to prevent this category of error.

## 8. Performance implications

V2 contracts cost compile time (Debug) and are stripped in ReleaseFast (the
existing Zig model). No runtime cost when stripped; the taxonomy must document
which build mode carries which guarantee.

## 9. Compiler complexity

V2 is the significant piece (Sema-level pre/post analysis); it is contingent
and batched. V4 tooling is build/CI work, not Sema work. No new ZIR tags in any
of this.

## 10. Migration strategy

1. Adopt V1 now (documentation + doc templates).
2. Build V4 differential/property harnesses now, while Zig is the oracle.
3. Land V2 only against a named kernel invariant (first candidate: `dma_own`
   state machine) with positive + negative tests.
4. V3 is a publication step once V2 exists.

## 11. Validation requirements

- V2: pre/post violations fail in Debug, are documented-stripped in
  ReleaseFast; a wrong contract must fail (genuineness probe).
- V4: differential test suite green against pinned Zig; property tests find
  injected bugs (mutation/negative probes).
- Consumer: a kernel invariant check must not regress QEMU boot.

## 12. Abandon/defer conditions

- Defer V2 until a real invariant appears; do not build contracts for their
  own sake.
- Abandon formal verification of anything but a named critical component.
- If differential testing against Zig stops being meaningful (too much
  divergence), retire it honestly rather than keeping a misleading oracle.

## 13. Decision ledger

- **Accepted:** three-way guarantee taxonomy (V1); differential testing while
  Zig is a reference (V4); "selected components, where justified" for formal
  verification.
- **Proposed:** `pre`/`post`/`invariant` contract layer (V2); verification-level
  ladder (V3).
- **Open:** exact contract syntax and which build modes carry which guarantees;
  whether V2 is per-module opt-in.
- **Deferred:** full formal verification, effect system, TSan-class runtime
  detection (freestanding feasibility pending).
