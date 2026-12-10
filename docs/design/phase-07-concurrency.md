# Phase VII — Concurrency and Multiprocessor Safety

> Grand vision §Phase VII · Status: **designed** · Scope: **Core direction**

## 1. Purpose & scope

Establish a well-defined concurrency model for OS development: atomic types and
operations, explicit memory ordering, shared/exclusive access, lock ownership,
IRQ-safe synchronization, CPU-local resources, cross-core synchronization, and
data-race detection where statically possible. The language must distinguish
ordinary memory access from atomic/synchronized access and account for both
multiple cores and interrupt-driven execution.

## 2. Current state

- Zinux is currently **single-core / cooperative** in practice: userland runs
  run-to-completion (Zinux ROADMAP notes "no preemption — cooperative
  run-to-completion" in several place gates), IRQs are the main concurrency
  source, and `boot/smp.zig` exists but SMP bring-up is not the active path.
- Inherited Zig provides: `std.atomic` (`Atomic(T)`, `Ordering`), `@atomicLoad`/
  `@atomicStore`/`@atomicRmw`/`@cmpxchg*`, `@fence`, `volatile`. These are the
  raw primitives this phase will *specify*, not reimplement.
- There is **no** language-level lock ownership, no IRQ-context type, no
  CPU-local type, and no static data-race detection. Interrupt-context rules
  are by convention (`disable`/`restore` bracketing in drivers).

Limitations:

- The kernel's IRQ handlers and driver service routines touch shared state
  (`dma_own` records, capability tables) with no compiler-enforced discipline.
- `vaara`/borrow checking (phase-02) is single-threaded and does not model
  interrupt re-entrancy.

## 3. Zinux requirements

- **IRQ-safe synchronization** is the near-term ask: interrupt handlers vs.
  driver service routines need an explicit "this state is touched in IRQ
  context" marker, not an implicit assumption.
- **CPU-local resources** (`boot/smp.zig`, per-CPU registers, scheduler state)
  need a type that says "one instance per CPU", not a global with a manual
  index.
- **Cross-core atomics** arrive with SMP (Phase G+); they are a later gate but
  must not be designed out by the IRQ model now.

## 4. Problem definition

Concurrency in the kernel is currently expressed through unadorned globals and
interrupt-disable bracketing. There is no way for the compiler to know which
state is IRQ-shared, which is CPU-local, and which is genuinely cross-core.
The result is review-only safety for the most failure-prone code.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Rust-style `Send`/`Sync` + `Mutex<T>` | **Adopt directionally, not wholesale.** The *concepts* (send/sync, exclusive access) map to phase-02's borrow model; the *type system machinery* is heavier than the kernel needs. |
| Runtime data-race detector (TSan) | **Defer.** Useful for host tests, not freestanding; revisit in phase-09. |
| IRQ-context type + CPU-local type in the language | **Adopt** as the incremental language contribution. |
| Full effect system for interrupts | **Reject** (grand vision §2.4: practical, not maximal). |

## 6. Proposed architecture

**C1 — Specify the inherited atomic model.** A `LANGSPEC.md` section stating
Väinölang's memory-ordering and atomic-operation semantics as inherited from
Zig 0.16 (`[transitional]`), so the boundary is explicit. Atomics stay
`std.atomic`/builtins in v1; no new primitives.

**C2 — IRQ-context marker.** A compile-time attribute/type that marks a
declaration as *IRQ-accessible* and flags ordinary (non-atomic, non-`volatile`)
access from a function that is not itself marked IRQ-context. This makes
"touched in an interrupt handler" a checked property. Must be a contextual/
declaration form with a collision survey; no new ZIR tag. The check is a
Sema-level context flag (similar to `in_vaara`).

**C3 — CPU-local type.** A `CpuLocal(T)` type that ensures each CPU accesses
its own instance (via per-CPU base/`gs`-style offset), so CPU-local state cannot
be read as a shared global. Lowers to the existing per-CPU access pattern.

**C4 — Exclusive/shared access via the borrow model.** Reuse `lainaa mut`
(exclusive) and `lainaa` (shared) as the *intra-context* discipline, and state
explicitly that they do **not** cover cross-core or IRQ re-entrancy — C2/C3
cover those. This keeps the concurrency model layered and honest about which
guarantee each layer provides.

C2/C3 are the language contributions; C1 is documentation; C4 is a statement of
the model's boundary.

## 7. Safety implications

- Checked: IRQ-context access discipline (C2), CPU-local isolation (C3),
  exclusive borrow (C4, single-threaded).
- Not checked (documented): cross-core races (until atomics/SMP gate), IRQ
  timing, lock deadlock-freedom.
- The honesty split (grand vision §6.2) is essential: C2 must not be marketed
  as data-race freedom across cores.

## 8. Performance implications

Zero runtime cost: C2/C3 are compile-time (C3 reuses the existing per-CPU
offset access). Atomics stay as-is.

## 9. Compiler complexity

C2 is a context flag in Sema (like `in_vaara`), no new ZIR tag. C3 is a type
that lowers to the existing per-CPU access pattern. Both are contingent on SMP/
IRQ consumer need, so they are not scheduled ahead of demand.

## 10. Migration strategy

1. Land C1 (documentation) now.
2. When IRQ handlers become a checked concern (Phase G driver service model),
   land C2 with negative tests (ordinary access to IRQ-marked state from a
   non-IRQ function = error) and adopt on `dma_own`/capability tables.
3. Land C3 with SMP bring-up; adopt on `boot/smp.zig` state.
4. C4 needs no code — it is a documented boundary statement.

## 11. Validation requirements

- Negative compile tests: non-atomic access to IRQ-context state; CPU-local
  accessed as global; `lainaa mut` exclusivity across IRQ boundary if modelled.
- Host tests: atomic ordering round-trips (inherited `std.atomic`).
- QEMU/SMP: C3 adoption must not regress boot; SMP gate covers cross-core when
  it lands.
- TSan-style runtime detection is deferred to phase-09 with an explicit
  freestanding feasibility check.

## 12. Abandon/defer conditions

- Defer C2/C3 until SMP or user-space drivers actually need them (single-core
  cooperative today makes them premature).
- Abandon any effect-system ambition (interrupt effects, async) — out of scope.
- If C2 produces false positives on real IRQ code, restrict it to opt-in
  modules (same `vaara`-style per-module gating).

## 13. Decision ledger

- **Accepted:** inherit Zig 0.16 atomics/memory-order as `[transitional]`; no
  new atomic primitives in v1; borrow model covers intra-context only.
- **Proposed:** IRQ-context marker (C2); `CpuLocal(T)` (C3); `LANGSPEC.md`
  atomic semantics (C1); layered guarantee statement (C4).
- **Open:** the exact spelling of the IRQ-context marker; whether C3 uses
  `gs`/`tp` offsets or a per-CPU base register.
- **Deferred:** `Send`/`Sync` machinery, TSan runtime detection (phase-09),
  effect system, async.
