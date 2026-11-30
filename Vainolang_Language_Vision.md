# Väinölang --- A Purpose-Built Systems Language for Väinö OS

**Project:** Möykky / Väinö OS\
**Document:** Language vision, design principles and research
foundations\
**Status:** Research and design proposal\
**Baseline:** Zig 0.16.x-derived Väinölang\
**Date:** 26 November 2026

------------------------------------------------------------------------

## 1. Executive Summary

Väinölang should not aim to become a general-purpose language that
happens to be usable for operating systems. It should become a
**purpose-built systems programming language whose primary design
environment is Väinö OS**.

The goal is not to hide the machine. The goal is to expose the machine
through precise, explicit, compiler-understood abstractions.

Väinölang should combine:

-   Zig's explicit resource management, compile-time capabilities and
    freestanding suitability.
-   Rust's ownership, borrowing and address-stability ideas.
-   Linear type systems' treatment of resources as non-duplicable
    values.
-   Ada/SPARK's contracts, effect descriptions and static verification.
-   Capability architectures such as CHERI's model of bounded authority.
-   Operating-system-specific knowledge of physical memory, virtual
    memory, DMA, MMIO, interrupts and execution contexts.

No existing language provides this complete combination as a ready-made
solution. This is a design opportunity, not proof that a new language is
automatically justified. Väinölang must demonstrate measurable
advantages in the OS it is built to serve.

**Strategic constraint:** Väinö OS must continue to advance
independently of Väinölang. The OS is the product; the language is a
parallel long-term investment. New language capabilities should be
introduced when real OS requirements justify them.

## 2. Existing Foundation: What Väinölang Already Has

The current language is derived from Zig 0.16.x. Most language behaviour
remains Zig-shaped, while the project selectively adopts newer Zig
improvements rather than following upstream releases wholesale.

The current `LANGUAGE.md` describes these implemented divergences:

### 2.1 Implemented language work

-   `vaara "reason" { ... }` marks scoped dangerous operations.
-   With the module's `-fvaara-strict` option enabled, selected pointer
    conversions and function-scope assembly are rejected outside `vaara`
    blocks.
-   `lainaa x` expresses a read-only borrow.
-   `lainaa mut x` expresses an exclusive mutable borrow.
-   `luovuta x` explicitly moves ownership and marks the source binding
    as moved-from.
-   The current borrow and move checks are compiler-enforced, not merely
    style rules.
-   The `vaino` support module centralises selected capability-rights
    and MMIO-related helpers.
-   `@divCeil` has been selectively adopted from newer Zig development.

The documented M2 implementation is merged to `main` and was validated
on an LLVM stage3 compiler based on `0.16.0-dev.36`, with the listed
positive and negative tests and the full `test-cases` suite passing
at the time recorded in `LANGUAGE.md` (2026-10-16).

The toolchain ladder re-validated M2 on self-built LLVM stage3
compilers (2026-11-28, `exp/p1a-toolchain`): stage3-A at
`0.16.0-dev.16+3ecb5a87c` (Debug + static LLVM) and a HEAD stage3 at
`0.16.0-dev.48+93fc6d4ea` built with the stage3-A host. All 18 M2
checks (3 positive, 15 negative) were verified by direct compilation
with the exact expected `file:line:col` diagnostics, and the full
`test-cases` suite exits 0. Priority 1 enforcement is locked to five
P1a cases (error-path use-after-move, error-path live borrow, `defer`
ordering, `vaara`-no-escape, partial-move whole use) plus the `defer`
negative side; the P1a readiness gate (Vision §13) passed 2026-11-28
and enforcement is implemented on `exp/p1a-toolchain` (6 test files,
green on validated LLVM stage3-p1 + full `test-cases` with no
regressions + consumer smoke on Zinux `exp/p1a-consumer`, MUO gate
behind us at Kotka). P1b (disjoint fields, index overlap, DMA checker,
cancel integration) remains design. Zinux-side work runs in
`exp/p1a-consumer`, per `ROADMAP.md`.

### 2.2 Current limitations that must remain visible

The current memory model is deliberately a pragmatic subset, not a
complete borrow checker.

Documented limitations include:

-   Borrow and move analysis is primarily based on plain identifiers.
-   Field and index paths are not comprehensively tracked.
-   Transitive handle aliases are not comprehensively tracked.
-   Some block-result and call-result escape paths are unchecked.
-   Borrow checking is lexical and does not perform general lifetime
    inference.
-   `vaara` strict enforcement is currently opt-in per module.
-   Capability lending as a direct extension of ownership and borrowing
    remains a future design direction.
-   A distinct Väinölang error model has not yet been specified.
-   A Väinölang-owned module, compile-time, standard-library and build
    model remains future work.

These limits are not defects to conceal. They define the boundary
between current behaviour and future design.

**Source of truth:** the current compiler implementation and the
project's `LANGUAGE.md` take precedence over this proposal. This
document describes intended research directions; it does not declare
planned features implemented.

## 3. Design Goals

Väinölang should optimise for the following properties, in this order:

1.  **Memory and resource safety without mandatory garbage collection.**
2.  **Explicit authority and capability discipline.**
3.  **Precise hardware control without unnecessary assembly.**
4.  **Predictable execution and resource use in kernel contexts.**
5.  **Safe concurrency, including interrupt and device interaction.**
6.  **Freestanding operation with no unnecessary runtime assumptions.**
7.  **Compile-time validation and generation for system structures.**
8.  **Verifiability and auditable unsafe boundaries.**
9.  **A compiler and toolchain that can be maintained by a small
    project.**
10. **Selective compatibility with useful Zig developments, without
    making upstream compatibility the language's purpose.**

### 3.1 Non-goals

Väinölang should not initially aim to:

-   Replace every use of Zig in the wider ecosystem.
-   Become a general-purpose application language.
-   Require garbage collection.
-   Eliminate all assembly as an ideological objective.
-   Prove every program correct automatically.
-   Reimplement LLVM.
-   Recreate all of Zig's standard library before there is a concrete
    need.
-   Adopt every Rust feature or reproduce Rust's entire type system.
-   Make every hardware operation safe by pretending that hardware has
    no sharp edges.

The language must preserve an explicit route to low-level operations.
Safety should come from making authority, invariants and dangerous
operations visible and checkable---not from hiding the machine.

## 4. The Core Idea: Memory Is More Than an Address

A general-purpose language often treats a pointer primarily as a typed
address. A systems language must reason about more.

For Väinölang, a memory reference may need to express:

-   **Location:** where the memory is.
-   **Extent:** which bytes may be accessed.
-   **Ownership:** who is responsible for the region.
-   **Permission:** which operations are allowed.
-   **Lifetime:** how long the reference remains valid.
-   **Stability:** whether the object may move.
-   **Execution context:** where and when access is legal.
-   **Device relationship:** whether a CPU, DMA-capable device or
    another processor may access it.
-   **Provenance:** from which existing authority the reference was
    derived.

These properties should not necessarily be bundled into one enormous
pointer type. The language should define a coherent model in which the
compiler can check the properties that are statically knowable, while
runtime and hardware mechanisms enforce the rest.

This is the central proposed identity of Väinölang:

> **A memory reference is not merely an address. It is a typed, bounded
> and time-limited authority to access a resource under defined
> conditions.**

## 5. Proposed Language Model

The following are design targets, not current features.

### 5.1 Ownership, borrowing and lifetimes

Build on the existing `luovuta`, `lainaa` and `lainaa mut` constructs.

Long-term targets:

-   Track ownership through fields, arrays, slices, aggregates and
    nested structures.
-   Track aliases and derived references.
-   Detect use-after-move and double moves across supported control-flow
    paths.
-   Prevent mutable and incompatible shared access to the same region.
-   Prevent references from escaping the owner's valid lifetime.
-   Introduce lifetime or region reasoning where lexical checking is
    insufficient.
-   Support explicit ownership transfer between kernel subsystems.
-   Make partial moves and reinitialisation rules precise.
-   Define sound behaviour for generic functions and compile-time
    evaluation.

The objective is not to copy Rust's syntax or every detail of its borrow
checker. Rust demonstrates the value of static ownership and borrowing;
Väinölang should choose the least complex model that safely expresses
its kernel and driver requirements.

Design principles: **explicit over inferred** (transfers and bounds
are stated, not guessed); **restricted over magical** (if analysis
cannot prove an operation safe, reject it or require an explicit
`vaara` scope); **sound over convenient** (a narrower feature is
preferable to analysis that gives false confidence). The first stage
defines exactly which program shapes are supported and which are not.

### 5.2 Linear resources

Explore linear or affine types for resources whose lifecycle must be
explicit.

Candidate resources include:

-   Physical memory frames.
-   DMA buffers and descriptors.
-   Page-table ownership.
-   Device handles.
-   Interrupt registrations.
-   Locks and guards.
-   I/O queue entries.
-   File and socket handles.
-   Capability tokens.
-   Service and session handles.

A linear resource should not be duplicated freely. Its lifecycle should
make it difficult or impossible to forget release, release twice, or use
it after consumption.

The exact distinction between *linear* (must be consumed exactly once)
and *affine* (may be consumed at most once) needs deliberate design.
Some OS resources need explicit disposal; others may be safely abandoned
or reclaimed by an enclosing owner.

Austral is a useful research reference because it makes linear resources
and capability-style APIs explicit, while also discussing the trade-offs
between simplicity, ergonomics and exception handling.

### 5.3 Pinning and address stability

Some kernel objects must remain at a stable address after they become
visible to other structures or devices.

Potential cases:

-   Intrusive linked-list nodes.
-   Self-referential structures.
-   DMA descriptor rings.
-   Interrupt and completion structures.
-   Objects referenced by hardware or asynchronous operations.

Rust's `Pin` demonstrates a useful abstraction: after a value is pinned,
safe code must not move it in a way that invalidates address-sensitive
invariants.

Väinölang should investigate a native address-stability model. It must
define:

-   When an object becomes pinned.
-   Whether pinning is permanent for the object's lifetime.
-   Which operations are permitted while pinned.
-   How destruction and device completion interact.
-   Whether pinning applies to a value, a memory region or a specific
    allocation.
-   How pinning composes with ownership transfer and DMA.

Pinning is not a replacement for ownership or lifetime checking. It
addresses a different property: stability of location.

### 5.4 Initialization tracking

The compiler should distinguish allocated storage from valid,
initialized values.

Potential guarantees:

-   No read of uninitialized fields.
-   Safe partial initialization of aggregates.
-   Explicit construction of hardware-visible structures.
-   Correct handling of unions and tagged variants.
-   No accidental use of a value before all required invariants hold.
-   Clear rules for zeroed memory versus initialized values.

This is especially important for page tables, descriptors, interrupt
frames and structures shared with devices.

### 5.5 Typed memory domains

Investigate whether memory domains should be represented by distinct
types or compiler-understood abstractions.

Candidate domains:

-   Stack memory.
-   General heap memory.
-   Kernel heap memory.
-   Physical memory frames.
-   Virtual memory mappings.
-   MMIO regions.
-   DMA-coherent memory.
-   DMA streaming-mapped memory.
-   Per-CPU memory.
-   Interrupt-safe or preallocated memory pools.
-   Static and compile-time storage.

The compiler should prevent accidental interchange of physically
distinct concepts---for example, treating a physical address as an
ordinary virtual pointer without an explicit mapping operation.

Do not assume every domain needs a new primitive type. Some may be
library abstractions backed by a smaller set of language rules.

## 6. Hardware as a First-Class Language Domain

Väinölang should expose machine operations directly and precisely.

### 6.1 Address spaces and memory access

Potential language-level facilities:

-   Distinct physical and virtual address types.
-   Explicit address-space conversion.
-   Typed MMIO access.
-   Volatile access semantics.
-   Explicit memory barriers.
-   Atomic operations with defined memory ordering.
-   Architecture-specific intrinsics.
-   CPU feature detection.
-   Control-register and MSR access.
-   Cache maintenance operations where required.
-   Interrupt enable/disable and state save/restore primitives.

The language must not conflate `volatile`, atomics and memory barriers.
They solve different problems:

-   Volatile concerns observable accesses, especially to memory-mapped
    hardware.
-   Atomics define synchronisation between concurrent execution agents
    under a memory model.
-   Barriers constrain ordering at the compiler, CPU or device interface
    as specified by the target architecture.

Zig 0.16 introduces a redesigned I/O interface through `std.Io`,
where an explicit I/O instance is passed to operations. The release
includes threaded I/O and experimental event-driven implementations.

This should not be confused with the restoration of Zig's
language-level async functions: the 0.16 language reference still
describes those as regressed since 0.11.0, with reintroduction
planned as lower-level primitives supporting I/O implementations.

The 0.16 language reference also retains TODO entries for parts of
its atomic-operation documentation, including atomic RMW and
memory-ordering details.

Väinölang should evaluate these developments separately:
I/O abstraction, task-level concurrency, language-level async
primitives, and the memory model required by an operating system.
A general-purpose I/O interface does not by itself define a complete
kernel concurrency or device-memory model.

The language's memory semantics must be defined independently of
the selected compiler backend. LLVM is a possible implementation
backend, not the authority that defines Väinölang's source-level
guarantees. Backend validation must include IR-level inspection of
volatile and atomic operations, memory-ordering verification,
target-specific machine-code inspection, MMIO ordering/width tests,
and per-architecture regressions. No backend optimization may
silently weaken the defined guarantees.

### 6.2 DMA as an ownership protocol

DMA is not just a pointer passed to a device.

The language and OS APIs should model transitions such as:

1.  CPU owns and prepares a buffer.
2.  The OS validates size, alignment, mapping and device permissions.
3.  Ownership or access authority is transferred to the device.
4.  The CPU does not access the buffer in ways forbidden during device
    ownership.
5.  Completion or cancellation is observed.
6.  Required cache synchronisation occurs.
7.  Ownership returns to the CPU or the buffer is safely retired.

The exact rules depend on hardware coherence, IOMMU support and the DMA
mapping API. The language should make these transitions explicit without
pretending that a type checker alone can verify device behaviour.

### 6.3 Execution contexts

Explore context types or effect constraints for code that runs under
different restrictions.

Examples:

-   Normal kernel context.
-   Interrupt context.
-   Non-blocking context.
-   No-allocation context.
-   Preemption-disabled context.
-   Per-CPU context.
-   Device-completion context.

A function could declare that it is legal only in a particular context,
or that it has restrictions such as *does not block* or *does not
allocate*.

The compiler should reject known-invalid calls---for example, calling a
potentially blocking function from a context where blocking is
forbidden.

This requires a sound effect model and explicit treatment of indirect
calls, function pointers and external code.

## 7. Concurrency and Synchronisation

Memory safety alone does not make concurrent code correct.

Väinölang should investigate:

-   A well-defined atomic memory model.
-   Explicit memory-order semantics.
-   Ownership-aware locks and lock guards.
-   Reader/writer synchronisation.
-   Interrupt-safe locking rules.
-   Per-CPU data access.
-   Safe publication of shared objects.
-   Data-race prevention where statically possible.
-   Deadlock-resistant API patterns.
-   Lock-free primitives where justified.
-   Clear rules for interactions between CPU threads, interrupts and DMA
    devices.

The language should not promise that all deadlocks can be prevented
statically. Instead, it should make lock ordering, blocking behaviour
and context restrictions expressible and checkable.

## 8. Contracts, Effects and Verification

Ada/SPARK provides a valuable model for specifying what a subprogram
requires and guarantees.

Väinölang should consider optional, progressively stronger contracts.

### 8.1 Preconditions and postconditions

A function may state:

-   Preconditions that callers must satisfy.
-   Postconditions that the implementation must establish.
-   Invariants that must remain true.
-   Bounds on values and indices.
-   Relationships between inputs and outputs.

Illustrative pseudocode---not proposed final syntax:

``` text
function allocate_page(...)
    requires free_pages > 0
    ensures result.is_owned
    ensures free_pages == old(free_pages) - 1
```

### 8.2 Effects and global state

Investigate declarations of:

-   Which global state a function reads.
-   Which global state it modifies.
-   Which resources it consumes.
-   Which capabilities it requires.
-   Whether it allocates.
-   Whether it blocks.
-   Whether it may fail or panic.

SPARK's `Global` and `Depends` aspects are useful references for
describing global effects and data dependencies.

A Väinölang effect model should begin small. It should not become a
complex annotation system that programmers cannot keep accurate.

### 8.3 Verification levels

Separate different levels of assurance:

1.  Compiler-enforced type and ownership rules.
2.  Static analysis of bounds, arithmetic and control flow.
3.  Runtime assertions and diagnostic checks.
4.  Formal proof of selected functions or modules.
5.  Integration tests and hardware fault-injection tests.
6.  System-level evidence on documented hardware.

A successful compilation is not a proof of system correctness.

## 9. Error Handling and Failure Semantics

Väinölang's error model remains an open design area, and it is the
highest-priority design gap: ownership without failure semantics
promises more than the analysis can deliver.

The language should preserve explicit, freestanding-friendly error
handling without mandatory hidden allocation. Kernel panic and
ordinary error return must not mean the same thing.

Before expanding ownership analysis, define owned-resource behaviour
on every exit path:

| Exit path | Design question to resolve |
|---|---|
| Normal return | Transfer ownership or release? |
| Recoverable error | How are owned resources propagated, not dropped? |
| `defer` / error paths | Exact cleanup ordering? |
| Cancellation | Can the operation stop safely mid-flight? |
| Timeout | Who owns the in-flight operation? |
| Panic | Which guarantees survive? |
| Abort | What holds without normal cleanup? |
| Recovery | Under what conditions may execution continue? |

Rules for the design:

-   Linear/affine resources: no silent duplication, leak, or use-after-consume.
-   Kernel panic and ordinary error return are distinct: different guarantees, different tests.
-   DMA/device ownership transitions must be defined per exit path, not only the happy path.
-   Do not copy `errdefer` syntax or ban exceptions before this semantics is specified. Syntax follows semantics, with compiler tests for every supported exit path.

### Path granularity (fields, indices, aggregates)

Current M2 covers plain identifiers only. The Priority 1 design
must define the next step without promising full inference:

-   Whole vs. partial: moving or mutably borrowing `buf` conflicts with any live use of `buf`, `buf[i]` or `buf.field`; disjoint field paths (`a.x` vs. `a.y`) may coexist only when the compiler can prove disjointness from the path syntax alone.
-   Index paths with runtime values (`buf[i]`, slices) are assumed to potentially overlap unless proven otherwise; unprovable overlap is rejected or requires explicit `vaara`.
-   Partial moves leave the parent in a partially moved-from state: only disjoint, still-owned paths remain usable; reinitialisation must restore the whole value before whole-value use.
-   Transitive aliases and call/block-result escapes stay unchecked in v1 and must be listed as such; they do not silently become safe.

### Interaction with `vaara`

-   `vaara` explains *how* memory is touched, never *whether* it may be: ownership, borrow and capability checks stay active inside the block.
-   `vaara` does not extend lifetimes, permit escapes, or suspend `lainaa`/`luovuta` checking; a borrow that would otherwise escape still errors inside `vaara`.
-   Cleanup ordering (`defer`/error paths) inside `vaara` follows the same rules as outside; the block adds auditability (reason + owner + ledger row), not new cleanup semantics.
-   Every `vaara` site on an error/panic path must still be ledger-listed; danger hidden in rarely taken paths is the primary audit target.

### Partial moves and reinitialisation

-   Moving `a.x` marks only `a.x` moved-from; `a.y` stays usable when disjointness is provable from syntax alone, otherwise the whole `a` is treated as moved-from.
-   Whole-value use of `a` after a partial move is an error until every moved-from path is reinitialised with a fresh whole value (plain `=` on the parent clears all marks; `=` on one field clears only that field).
-   A second move of the same path, or any use (read, borrow, return, call argument) of a moved-from path, is an error on every control-flow path, including error returns.
-   These are semantic rules for a future checker; M2 still enforces plain identifiers only and leaves field/index moves unchecked by design.

P1b disjoint rule (pseudocode, no syntax change):

```text
// P1a (conservative): `luovuta a.x` marks whole `a` moved-from.
// P1b (disjoint): path marks are per field-chain; `a.y` stays usable.
path_marks: set of field-chains (starts empty)
on `luovuta a.x`: if `a` or `a.x` in path_marks -> error; path_marks += `a.x`
on whole use of `a`: error iff any chain `a.*` in path_marks
on `a = ...`: clear all `a.*` marks; on `a.y = ...`: clear only `a.y` (+ its subpaths)
index/slice `buf[i]`: never disjoint in P1b; whole `buf` marked (same as P1a)
```

Illustrative `vaara`-escape sketch — IMPLEMENTED 2026-11-28 as
`test/cases/compile_errors/p1_vaara_no_escape.zig` (still errors inside
`vaara`):

```text
// p1_vaara_no_escape (negative): still errors inside vaara
fn f() !*u8 {
    var buf: [8]u8 = .{...};
    vaara "esc-proof" {
        const r = lainaa buf;
        return r; // error: borrow escapes owner's scope, vaara does not waive it
    }
}
```

Illustrative index-overlap sketch (P1b spec 2026-11-28: hard error, no `vaara` waiver — restructure instead; not a test file until a consumer case appears):

```text
// p1_index_overlap_reject (planned negative, P1b): runtime index never disjoint
fn g(i: usize) void {
    var buf: [8]u8 = .{...};
    const m = lainaa mut buf; // mut borrow of whole buffer live
    buf[i] = 1;               // error: may overlap live mut borrow; end the borrow, copy, or use a disjoint field path
    _ = m;
}
// p1_partial_move_disjoint_ok (planned positive, P1b): field chains may be disjoint
// luovuta pkt.hdr + use of pkt.payload compiles iff chains provably disjoint.
```

### DMA and device ownership per exit path

Ownership transfer to a device must be explicit and reversible:

-   Happy path: CPU prepares → OS validates (size, alignment, mapping, rights) → authority moves to device → CPU access forbidden in the denied manner → completion observed → required cache synchronisation → ownership returns to CPU or buffer retired.
-   Error return before handoff: CPU keeps ownership and releases or retries per explicit rules; no half-transferred state.
-   Cancellation/timeout after handoff: ownership stays with the device until completion, abort-acknowledged, or IOMMU-revoked; CPU must not touch the buffer meanwhile; whoever observes completion performs the sync + return.
-   Panic/abort with in-flight DMA: no normal cleanup is promised; the design must state which regions are fenced, quiesced, or left to reset, and what the next boot may assume.
-   The type checker alone cannot verify device behaviour; the language makes the transfer points explicit and testable, hardware/IOMMU procedures enforce the rest.

Illustrative DMA sketch (P1b spec 2026-11-28; checker waits for a
single-buffer consumer — ring/packet drivers stay registry-only, see
P1b spec status below; not a test file):

```text
// p1_dma_use_while_device_owns (planned negative, P1b)
fn submit(buf: []u8) void {
    handoff(buf);          // authority moves to device (design-level transfer)
    buf[0] = 1;            // error: CPU access while device-owned
    _ = buf;
}
// Only exception: audited vaara override (dma-reason + owner + ledger row,
// rights basis stated; checker enforces the marker, human audits the claim):
// vaara "dma-reg, owner: drv" { volatile_write(dev.reg, 1); }
// Capability/rights check stays active inside vaara; vaara never grants authority,
// and never waives core (P1a/M2) checks.
```

### Planned exit-path test matrix (P1a implemented 2026-11-28 on
`exp/p1a-toolchain`, 6 files green; P1b design)

Same file/error-comment format as M2 (`test/cases/compile_errors/`,
`// :line:col: error:` + `note:` where relevant; columns verified
empirically at implementation time per `AGENTS.md`, never predicted).
No test files are added until a checker exists; this list defines
what "Priority 1 done" must cover:

| Planned case | Phase | Kind | Expected result |
|---|---|---|---|
| `p1_error_path_use_after_move` | P1a | negative | use of moved-from binding on `err` return path errors; `note: moved here` |
| `p1_error_path_borrow_live` | P1a | negative | `mut` borrow live across error return errors |
| `p1_defer_ordering_ok` | P1a | positive | `defer` cleanup order with owned resource compiles |
| `p1_defer_use_after_move` | P1a | negative | negative side of `p1_defer_ordering_ok`: `defer` body reading moved-from binding errors, normal and error paths alike |
| `p1_vaara_no_escape` | P1a | negative | borrow escaping via `return` inside `vaara` still errors |
| `p1_partial_move_whole_use` | P1a | negative | whole use of `a` after `luovuta a.x` errors until reinit (conservative: whole treated moved-from) |
| `p1_partial_move_disjoint_ok` | P1b | positive | `luovuta a.x` + use of `a.y` compiles (disjoint provable) |
| `p1_partial_move_reinit_ok` | P1b | positive | whole `=` on parent clears marks; whole use compiles |
| `p1_index_overlap_reject` | P1b | negative | `buf[i]` vs. live `mut` borrow of `buf` errors; hard error, `vaara` does not waive it (restructure: end borrow, copy, or disjoint field path) |
| `p1_dma_use_while_device_owns` | P1b | negative | CPU access during device ownership errors; only exception is an audited `vaara` override (dma-reason + owner + ledger row, rights proof) — checker enforces the marker, human audits the claim |
| `p1_cancel_owner_defined` | P1b | integration | cancellation test proves single owner after timeout (host + QEMU, not just compile) |

P1a is the minimal enforceable core: plain-identifier lexical
checking extended to error/`defer` paths, no path-disjointness
reasoning, no hardware. P1b adds disjoint fields, index overlap,
DMA and cancellation. Panic/abort and IOMMU-fence behaviour are
integration tests, not `compile_errors` cases: they need host/QEMU
evidence, never a bare `// error` expectation.

P1a done summary — LOCKED 2026-11-28 to these 5 cases (each closable without new syntax/tags) + `defer` negative side; IMPLEMENTED 2026-11-28 (green on validated stage3-p1 + full `test-cases`, no regressions):

| P1a case | Done when |
|---|---|
| `error_path_use_after_move` | moved-from on err path errors with `note: moved here`; reinit clears |
| `error_path_borrow_live` | live `mut`/conflicting borrow on err path errors; dead borrow passes |
| `defer_ordering_ok` | LIFO `defer` on normal + err paths compiles iff no live borrow/moved use |
| `vaara_no_escape` | `return` of borrow inside `vaara` errors; ledger row still required |
| `partial_move_whole_use` | `luovuta a.x` treats whole `a` moved-from; whole use errors until whole `=` |

Locked scope: no P1b rows in this phase (P1a enforcement keeps the
conservative whole-use rule); freestanding `build-obj` probes (x86_64
soft-float + aarch64, no QEMU boot required) were used as supporting
evidence. P1a published as stage3-p1 (`Vainolang` pin doc in Zinux
`exp/p1a-consumer`).

P1b done summary (starts only after P1a gate passes — gate passed 2026-11-28, spec below is the P1b work product; implementation waits for consumer cases):

| P1b case | Done when |
|---|---|
| `partial_move_disjoint_ok` | `a.x`/`a.y` disjoint iff provable from syntax; otherwise whole-`a` rule stays |
| `partial_move_reinit_ok` | field-`=` clears only that chain; parent-`=` clears all; whole use then compiles |
| `index_overlap_reject` | runtime index/slice never disjoint; overlap is a hard error (`vaara` does not waive — restructure) |
| `dma_use_while_device_owns` | CPU access in `device-owned` errors; only exception is the audited `vaara` override (dma-reason + owner + ledger row) |
| `cancel_owner_defined` | single winner + sync by winner proven on host model and QEMU; no double return |

### P1b spec status (2026-11-28, design — implementation deferred)

Specified now, from consumer evidence (Zinux `exp/p1a-consumer`):

- **Recognition contract.** The P1b checker will recognize transfer calls
  by path — `dma_own.lendDma` / `armDma` / `reclaimDma` (all 4 in-tree DMA
  sites use exactly this path; import must keep the name). It tracks the
  *buffer binding* named at the handoff call. Current `lendDma(phys, ...)`
  names only the address, so in-tree lends are registry-only (no checkable
  binding). The checkable shape is a future handoff API that names the
  buffer (`lendBuf`-style; specified when the first single-buffer consumer
  appears — no dead API added now).
- **Override doctrine.** Core checks (P1a/M2: no use-after-move, no escape,
  no exclusivity violation) have NO override, ever. P1b device-state rules
  have exactly one: an audited `vaara` override — reason starting with the
  `dma-` marker + owner + ledger row, plus a stated rights basis; the
  checker enforces the marker format, a human audits the claim. `vaara`
  never waives core checks.
- **Ring/packet drivers are out of P1b lexical scope, by evidence, not by
  oversight.** virtio-blk/net write descriptor rings and TX/RX buffers per
  packet *during* device ownership by design (`avail.ring[0]`, `tx_virt[i]`,
  `rx_virt[id][...]`). A lexical rule would fire on every operation with no
  precision (rings need runtime-index reasoning = P2). Those paths stay
  under registry bookkeeping + `vaara` discipline + IOMMU procedures.
  The P1b DMA rule covers single-buffer transactions (lend → bounded use
  → reclaim), for which no in-tree consumer exists yet.
- **Index overlap is a hard error (no `vaara` waiver).** Indexing is
  pervasive in-tree with zero borrow interaction today, so the rule is
  preventive: any indexed write under a live `mut` borrow of the same
  buffer errors; the way out is restructuring (end the borrow, copy, or
  use a disjoint field path) — never a waiver, since there is no external
  fact to attest. Implement when a borrow+index case appears.
- **Disjoint fields + reinit: specified, implement on consumer case.**
  Rule and pseudocode (chain marks, parent/field clear) are locked above;
  no in-tree case needs them (PMM/DMA move whole values), so no checker
  code until one appears.
- **Cancel: host model specified + tested; QEMU deferred.** The
  single-winner + already-returned protocol is implemented as a host test
  on the M4 registry (`dma_own_test.zig` cancel flow). The QEMU half waits
  for an IOMMU fence and a kernel abort path (neither exists; poll
  deadlines don't abort ownership).

### P1a lexical rule (implemented in AstGen, still no syntax change)

Existing `lainaa`/`luovuta`/`vaara` spellings unchanged (P1a added no
new syntax, tags, or keywords):

```text
moved_from: set of plain identifiers (starts empty)
borrow_live: map identifier -> {shared n | mut}
on `luovuta x`: if x in moved_from -> error; if borrow_live[x] -> error; else moved_from += x
on `lainaa x` / `lainaa mut x`: if x in moved_from -> error; check mut-exclusivity as in M2b-i
on plain `x = ...`: moved_from -= x; borrow_live[x] must be empty else error
on any use of x (read, borrow, call arg, return): if x in moved_from -> error
at function end: join normal + every error/`defer` path; x is moved-from after join iff moved-from on all incoming paths without reinit; borrow_live must be empty on every exit path
`defer` runs in LIFO order on each path; a `defer` that uses x while borrow_live[x] or x in moved_from -> error
conservative P1a: `luovuta a.x` marks whole `a` moved-from (no disjointness yet)
```

No lifetime inference, no new ZIR tags, no keyword changes:
the checker runs on existing AST/ZIR nodes exactly as M2 does
(implemented 2026-11-28: `lainaaCheckErrorExit` hooked into `try` +
`return error`; `luovuta` accepts field-access chains rooted at a local).

Illustrative `defer` sketch — IMPLEMENTED 2026-11-28 as
`test/cases/p1_defer_ordering_ok.zig` (compiles under P1a):

```text
// p1_defer_ordering_ok (planned positive): compiles under P1a
fn f() !void {
    var buf = acquire();
    defer release(buf);        // LIFO slot 1: runs on every path, borrow must be dead here
    const r = lainaa buf;      // shared borrow starts
    try use(r);                // borrow ends before return; defer sees no live borrow
}                              // normal + err paths both run release exactly once
```

Counter-case — IMPLEMENTED 2026-11-28 as
`test/cases/compile_errors/p1_defer_use_after_move.zig`:
a `defer` body that reads a binding already in `moved_from`
on that path is an error, on normal and error paths alike.

### Cancel/timeout ownership states

-   `CPU-owned`: CPU may access; device must not. Timeout here cancels locally, no handoff to undo.
-   `handoff-pending`: validation passed, device not yet acknowledged. Only the handoff initiator may cancel; cancellation returns to `CPU-owned`, never half-transferred.
-   `device-owned`: completion, abort-ack, or IOMMU-revoke awaited. CPU access forbidden; timeout does not move ownership — it only requests abort. Ownership leaves this state via exactly one of: completion-observed, abort-acknowledged, or revoke-fenced, each naming who performs cache sync + return.
-   `returned/retired`: single CPU owner again or buffer retired; the observer of the terminal event performs sync before any reuse.
-   Double-completion and late-abort are errors in the test model: the second observer must see `already-returned`, never reclaim twice.

Illustrative cancel integration (not a test file; host/QEMU evidence required):

```text
// p1_cancel_owner_defined (planned integration, P1b):
// 1. CPU prepares buf, hands off -> state device-owned.
// 2. Timeout fires -> only abort requested; CPU still must not touch buf.
// 3. Exactly one terminal event wins: completion | abort-ack | revoke-fence.
// 4. Winner performs cache sync + return to CPU-owned/retired; loser sees already-returned.
// Acceptance: single owner after timeout on host model + QEMU run; no double sync/return.
```

Host model draft (design; OS-side M4 registry `dma_own.zig` in Zinux
records device-owned ranges + grants since 2026-11-28 — checker hook
is P1b):

```text
state: CPU-owned | handoff-pending | device-owned | returned/retired
request_abort(): allowed in handoff-pending (initiator only) and device-owned (any owner);
  never moves state directly, only records abort-requested
observe_terminal(ev): first caller wins; winner runs sync + return, state -> returned/retired;
  late callers get already-returned and must not sync/return again
forbidden: CPU access in device-owned; device access in CPU-owned/returned;
  two winners; sync by non-winner; reuse before sync
```

## 10. Compile-Time Programming and System Description

Zig's compile-time programming is a major strength worth preserving.

Väinölang should explore compiler-checked generation and validation of:

-   Register maps.
-   Interrupt tables.
-   ABI structures.
-   Page-table formats.
-   Capability tables.
-   Device descriptions.
-   CPU feature configurations.
-   System-call tables.
-   Static resource budgets.
-   Hardware-specific code paths.
-   Kernel configuration and feature selection.

Compile-time code should eventually have language-defined semantics
rather than being an accidental dependency on Zig implementation
details.

The goal is not to move arbitrary runtime complexity into compile time.
It is to validate static system structure before the OS boots.

## 11. Modules, ABI and Toolchain Independence

Long-term language independence may require Väinölang-owned designs for:

-   Module boundaries and visibility.
-   Kernel, driver and userland layering.
-   Stable and versioned ABI definitions.
-   Calling conventions and data layout.
-   ELF and linker integration.
-   Freestanding targets.
-   Build descriptions.
-   Reproducible builds.
-   Debug information and source-level debugging.
-   Compiler diagnostics and static analysis integration.

This work should be delayed until the language semantics require it.

LLVM should remain a candidate backend rather than an ideological
dependency to either preserve forever or replace immediately. The
project should minimise the amount of compiler infrastructure it must
own and maintain.

## 12. What Existing Languages and Projects Teach

No single reference should be copied wholesale. Each demonstrates a
particular design technique.

### 12.1 Zig --- explicit low-level programming

Useful ideas:

-   No mandatory garbage collector.
-   No default allocator hidden in ordinary code.
-   Explicit allocator passing.
-   Compile-time programming.
-   Direct control over data layout and low-level operations.
-   Freestanding and kernel suitability.

Lesson for Väinölang: retain explicit control and avoid hidden runtime
obligations.

### 12.2 Rust --- ownership, borrowing and pinning

Useful ideas:

-   Ownership and borrowing as language-enforced rules.
-   Prevention of many use-after-free and aliasing errors.
-   Pinning for address-sensitive data.
-   Safe abstractions around unsafe operations.

Lesson for Väinölang: static memory safety can be practical, but address
stability and device interaction require additional concepts beyond
ordinary borrowing.

### 12.3 Austral --- linear resources and capabilities

Useful ideas:

-   Linear types for resources that must not be duplicated.
-   Explicit resource lifecycle.
-   Capability-style APIs.
-   A deliberate preference for a smaller, understandable type system.

Lesson for Väinölang: resource safety can extend beyond memory to
handles, locks, services and authority tokens. Also study the trade-offs
between linearity, borrowing and error handling.

### 12.4 Ada and SPARK --- contracts and static proof

Useful ideas:

-   Preconditions and postconditions.
-   Invariants.
-   Global-state and data-dependency descriptions.
-   Static analysis and proof of selected properties.

Lesson for Väinölang: a language can describe not only what types a
function accepts, but what it promises and what state it may affect.

### 12.5 CHERI --- hardware-enforced authority

Useful ideas:

-   Capabilities combine an address with bounds and permissions.
-   Capability validity is protected by hardware metadata.
-   Authority can be narrowed but not arbitrarily increased.
-   Capabilities can represent access to services as well as memory.

Lesson for Väinölang: capability security and memory safety are related
but distinct. A software language can model authority, while hardware
such as CHERI can enforce some properties below the language level.

CHERI is an architectural research direction, not an assumption that
Möykky hardware will support CHERI.

### 12.6 seL4 --- formal verification of an operating-system kernel

Useful ideas:

-   A formal specification can be connected to implementation
    correctness.
-   Selected configurations have machine-checked proofs.
-   Binary correctness has been established for specific supported
    configurations.
-   Proof assumptions and excluded components are explicitly documented.

Lesson for Väinölang: the language should make verification easier, but
a safe language does not itself prove an OS correct. Specifications,
trusted boundaries, hardware assumptions and proof evidence still
matter.

seL4's published assumptions are especially instructive: assembly, boot
code, hardware behaviour, cache/TLB management and DMA assumptions
remain important parts of the assurance story.

## 13. Proposed Development Priorities

These are research priorities, not a committed implementation schedule.

### Priority 1 --- Define failure and resource lifecycle semantics

-   Specify normal returns, recoverable errors, `defer`/error paths.
-   Define cancellation, timeout, panic, abort, and recovery rules.
-   Guarantee linear/affine resources survive every exit path.
-   Add compiler tests for all supported exit paths.
-   No syntax decisions before semantics.

P1a → P1b gate (design, not a schedule): disjoint field
reasoning starts only after the P1a core (plain-identifier
error/`defer` paths, `vaara`-no-escape, conservative whole-use)
is specified with passing sketches (done 2026-11-28); index/slice
paths are never disjoint; any unprovable overlap is a hard error
(`vaara` does not waive it — P1b spec 2026-11-28).

P1a readiness gate (passed 2026-11-28 — enforcement open and
implemented): P1a sketches complete and internally consistent; M2 limits
restated as enforced vs. designed; no new syntax/tags implied;
`test/cases/compile_errors` names reserved and files added (6 P1a files
green on validated stage3-p1 + full `test-cases`, no regressions);
consumer matrix resumed Kotka-phase as the Zinux V6.1 dual-toolchain
matrix (`exp/p1a-consumer`; MUO pause over) and gated the first
enforcement phase (done).

P1a done means each sketch answers: which paths are checked,
what clears the mark, what errors on which path, and how
`vaara` interacts — with no open "to be decided" on the P1a
rows (`error_path_use_after_move`, `error_path_borrow_live`,
`defer_ordering_ok`, `vaara_no_escape`, `partial_move_whole_use`).

### Priority 2 --- Complete the memory model

-   Expand ownership beyond plain identifiers; track field/index paths.
-   Improve alias and escape analysis.
-   Define lifetime/region semantics; specify partial moves.
-   Add soundness-focused positive and negative tests.

### Priority 3 --- Connect capabilities to ownership

-   Define transfer as authority-limited borrow/move; specify revocation.
-   Prevent authority amplification; clarify compile/runtime/hardware split.

### Priority 4 --- Model address stability and device memory

-   Design pinning; define physical/virtual types, MMIO, DMA transitions.
-   Test device lifecycle and cancellation cases.

### Priority 5 --- Define execution contexts and concurrency

-   Specify atomics, memory ordering, interrupt/non-blocking contexts.
-   Model lock ownership; test concurrent scenarios.

### Priority 6 --- Add contracts and effects

-   Start with pre/postconditions and global-state effects.
-   Select few kernel components for stronger verification.

### Priority 7 --- Gradually own the toolchain

-   Keep reviewed upstream adoption; version divergences.
-   Develop native module/build concepts only when justified.
-   Preserve reproducible compiler and OS builds.

## 14. How to Decide Whether a Feature Belongs in Väinölang

Every proposed language feature should answer these questions:

1.  Which real Väinö OS problem does it solve?
2.  Can the problem be solved adequately by a library or coding
    convention?
3.  What new guarantees does the compiler provide?
4.  What is the runtime and code-size cost?
5.  Does it preserve direct hardware control?
6.  Does it complicate the compiler disproportionately?
7.  Can its semantics be explained precisely?
8.  Can it be tested with positive and negative compiler tests?
9.  Does it interact soundly with ownership, capabilities and error
    handling?
10. Does it make OS code easier to review and maintain?

A feature should not be added merely because another language has it.

## 15. The Definition of Success

Väinölang succeeds when it makes Väinö OS measurably safer, more
predictable and easier to maintain than the same system using the
unmodified Zig baseline — measured on the same OS code and tests,
not cherry-picked examples. Raw-pointer counts alone are not success:
low-level pointers remain necessary in an OS.

| Goal | Evidence |
|---|---|
| Memory/resource misuse caught | Predefined negative test suite |
| Ownership correct | Move/borrow test matrix |
| DMA safe | Ownership-transition tests |
| Dangerous code managed | `vaara` audit ledger, shrinking where possible |
| Backend correct | IR + machine-code tests, MMIO width/ordering |
| No hidden cost | Same-kernel baseline vs. Väinölang performance |
| Maintainable | Change cost, defect and analysis effort vs. baseline |
| Reliable | Fault-injection and hardware tests |

Consumer gate (required going forward): Zinux `exp/p1a-consumer`
host suite, x86_64 kernel steps + aarch64 build/verify, and QEMU
boot/smoke with zero regressions versus baseline. Flag-off must
prove no regression before the next compiler phase builds on top.

## 16. Relationship to Möykky and Väinö OS

The project has three distinct responsibilities:

-   **Möykky defines the product promises.**
-   **Väinö OS implements the product and its system architecture.**
-   **Väinölang evolves to express and enforce the requirements
    discovered while building the OS.**

The language must not block OS progress.

Väinö OS continues on its current Zig 0.16-derived foundation while
Väinölang develops in parallel. New language features should enter
production only after they have a precise specification, compiler tests,
documented limitations and a real OS use case.

This keeps the language grounded in engineering reality rather than
speculative completeness.

## 17. Guiding Principle

> **Do not hide the machine. Make the machine, memory, authority and
> resource lifecycle understandable to the compiler.**

Väinölang does not need to be the best language for every kind of
software.

It should become an exceptionally good language for building and
maintaining Väinö OS.

The long-term ambition is a language in which the most dangerous parts
of operating-system development---memory ownership, device access, DMA,
concurrency, interrupts and authority transfer---are explicit and
increasingly checkable.

**Zig is the starting point. Väinölang is the destination.**

------------------------------------------------------------------------

## References

The references below support the research comparisons and design
inspirations. They do not imply that Väinölang has implemented the cited
features.

### Project source

**\[P1\] Väinölang --- `LANGUAGE.md`.** Current project description,
implementation status, memory model, divergence registry and design
principles. User-provided project document, 26 November 2026.

### Zig

**\[1\] Zig 0.16.0 Documentation.** Official language documentation.\
https://ziglang.org/documentation/0.16.0/

Relevant topics include memory management, allocators, compile-time
parameters, atomics, async status and address-space casts.

### Rust

**\[2\] The Rust Programming Language --- Understanding Ownership.**\
https://doc.rust-lang.org/book/ch04-00-understanding-ownership.html

**\[3\] Rust Standard Library --- `std::pin`.**\
https://doc.rust-lang.org/std/pin/

Explains address stability, self-referential structures and the role of
pinning.

**\[4\] Linux Kernel Documentation --- Rust.**\
https://docs.kernel.org/rust/

Describes the separation between generated bindings and reviewed
abstractions that encapsulate unsafe kernel interfaces.

### Linear types and capabilities

**\[5\] The Austral Language Specification.**\
https://austral-lang.org/spec/spec.html

Discusses linear types, resource lifecycle, borrowing, capabilities, and
the trade-offs involved in linearity and exceptions.

### Ada and SPARK

**\[6\] SPARK Reference Manual --- Subprograms.**\
https://docs.adacore.com/spark2014-docs/html/lrm/subprograms.html

Documents contracts and the `Global` and `Depends` aspects.

**\[7\] SPARK Reference Manual --- Language-Defined Aspects and
Attributes.**\
https://docs.adacore.com/spark2014-docs/html/lrm/language-defined-aspects-and-attributes.html

Lists SPARK-specific aspects including `Pre`, `Post`, `Global`,
`Depends`, `Contract_Cases` and state-related aspects.

### CHERI

**\[8\] CHERI Alliance --- Capabilities.**\
https://cheri-alliance.github.io/build/technology/cheri-capabilities/capabilities/

Explains capability references, bounds, permissions, tags, authority
derivation and compartmentalisation.

**\[9\] CHERI Alliance --- Bounds.**\
https://cheri-alliance.github.io/build/technology/cheri-capabilities/bounds/

Explains spatial bounds, subobject bounds and limitations such as
temporal safety.

**\[10\] CHERI Alliance --- Permissions.**\
https://cheri-alliance.github.io/build/technology/cheri-capabilities/permissions/

Explains least-privilege permissions and the distinction between data
access and capability authority.

### Formal verification and seL4

**\[11\] seL4 --- Proofs.**\
https://sel4.net/Verification/proofs.html

Summarises functional correctness, binary correctness and security proof
claims for verified configurations.

**\[12\] seL4 --- What the Proofs Assume.**\
https://www.sel4.systems/Verification/assumptions.html

Documents assumptions concerning assembly, hardware, boot code, virtual
memory, DMA and information-flow channels.

**\[13\] seL4 --- Frequently Asked Questions.**\
https://sel4.net/About/FAQ.html

Clarifies the meaning and limits of the verification claims.

------------------------------------------------------------------------

## Research and interpretation notes

-   The description of current Väinölang behaviour is derived from
    project source \[P1\].
-   Zig, Rust, Austral, SPARK, CHERI and seL4 are used as comparative
    references, not as claims that their designs can be combined without
    trade-offs.
-   The proposed Väinölang features are design recommendations and
    research questions, not implemented functionality.
-   The claim that no existing language provides the complete proposed
    combination is a scoped assessment of the references reviewed here,
    not a mathematically provable claim that no such language exists.
-   Formal verification proves stated properties under stated
    assumptions. It does not establish that a system satisfies every
    user expectation or is immune to every hardware, operational or
    security failure.
