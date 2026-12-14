# LANGUAGE.md

This document describes the Väinölang programming language: its current state, its direction, and the rules that govern divergence from Zig.

**Language source of truth order:**

1. Current Väinölang compiler implementation
2. This file (`LANGUAGE.md`)
3. Tests
4. `AGENTS.md`
5. `README.md`
6. Zig 0.16 documentation / knowledge

If this document and the implementation disagree, the implementation describes the current behavior, but it does not automatically define the intended language semantics.

If the implementation is believed to be wrong, fix the implementation and update this document rather than documenting the bug as language behavior.

---

## 1. What Väinölang Is

Väinölang is primarily a systems programming language, with Zinux and Väinö OS as its primary environments.

It is currently derived from Zig 0.16.x. It is becoming an independent language.

Väinölang is designed around the needs of low-level systems software: capabilities, isolation, precise hardware control, and as little assembly as practical.

> **Zig is the starting point. Väinölang is the destination.**

---

## 2. Current Baseline

The current implementation is based on:

```text
Zig 0.16.x
```

At this stage, most language behavior comes directly from Zig. This is temporary.

- Code written today is largely Zig 0.16-shaped.
- Differences from Zig 0.16 are not automatically bugs.
- Compatibility with Zig is useful during the transition, but it is not the goal.

### Transitional rule

Unless explicitly documented otherwise, existing Zig 0.16 behavior remains the current behavior of Väinölang.

However, new code must not assume that this behavior is permanent.

### Selective Zig 0.17+ incorporation

Newer Zig releases may contain improvements that serve Väinölang's goals. These are incorporated **selectively**, feature by feature — not by following upstream releases wholesale.

A newer Zig feature is a candidate for adoption when it:

- removes low-level ceremony
- strengthens explicitness or safety without hiding the machine
- simplifies compiler or toolchain work that Väinölang would otherwise need to recreate
- provides useful low-level capabilities

A Zig feature is not adopted merely because upstream adopted it.

Every incorporated feature is recorded in [Divergences and Adoptions](#7-divergences-and-adoptions).

---

## 3. Direction of the Language

Väinölang evolves along two axes simultaneously.

### Axis A — Independence from Zig

Gradually replace dependence on:

- Zig syntax
- Zig semantics
- Zig compiler architecture
- Zig build system
- Zig linker model
- Zig runtime
- Zig standard library
- Zig-specific terminology

When a Väinölang-native design is practical, prefer it over inherited Zig behavior.

### Axis B — Toward the machine

Väinölang aims to make low-level hardware operations **first-class language capabilities** instead of escapes into assembly.

The intended direction:

```text
Less assembly
    ↓
More low-level operations expressed in Väinölang
    ↓
Better compiler and hardware abstractions
    ↓
More of the operating system written in one language
```

The aim is not to hide the machine.

The aim is to expose the machine directly through the language.

---

## 4. Planned Language Areas

The following areas are **design targets, not current language features**.

A feature must not be treated as implemented merely because it is listed here.

Each divergence must be implemented explicitly, tested, and documented in this file.

### 4.1 Low-level hardware capabilities

First-class language and compiler support for:

- CPU intrinsics — explicit and architecture-aware
- Atomic operations — language primitives with explicit memory-order semantics
- Memory barriers — expressible directly in Väinölang
- Control registers and MSRs — exposed as language operations where appropriate
- Interrupt primitives — enabling/disabling and state save/restore
- Architecture-specific instructions — exposed through the toolchain when required
- CPU feature detection — compile-time and runtime
- ABI operations — calling conventions, frame layout, and link-time behavior
- Linker and ELF support — Väinölang-owned abstractions where practical
- Freestanding execution without unnecessary runtime assumptions

Rule of thumb:

> **If the compiler can provide a safe, explicit and efficient abstraction, the operating system should not implement it in assembly.**

### 4.2 Memory model

> **Status: decided (M0 spec, ROADMAP V5); M1 complete on the consumer
> side (2026-10-13); M2 complete in the compiler (2026-10-16, V-2).**
> M1 brought lint + ledger on the consumer side
> (0.16-compatible, no compiler change — Zinux `exp/vainolang`:
> `docs/VAARA_LEDGER.md` valid with V-01..V-10 + justified `vaara-ok`
> scopes, `tools/vaara_lint.sh` CI gate, `tests/host/vaara_ledger_test.zig`
> block counter, smoke green on both configs with zero `.bin` drift);
> M2a brings compiler errors for the `vaara`-block subset below:
> contextual `vaara "reason" {}` syntax (no new keyword), Sema rejection
> of `@ptrFromInt` / `@ptrCast` (all three Zir forms) / function-scope
> `asm` outside a block when the module opts in (`-fvaara-strict`,
> per-module, never inherited by dependencies — `std` stays non-strict);
> M2b-i brings borrow checking (`lainaa` / `lainaa mut`), M2b-ii the
> explicit move (`luovuta`). This section is now enforced language, not
> just design: M2 is merged to `main` and validated on the LLVM stage3
> (`0.16.0-dev.36`, all M2 tests + full `test-cases` green).
> Toolchain-ladder re-validation (2026-11-28, `exp/p1a-toolchain`):
> all 18 M2 checks re-verified by direct compile on self-built LLVM
> stage3-A (`0.16.0-dev.16+3ecb5a87c`) and HEAD stage3
> (`0.16.0-dev.48+93fc6d4ea`), full `test-cases` suite exits 0.

Zig's memory model is superseded by the following rules.

#### Ownership

Every memory region (frame, DMA buffer, heap block, page table) has
exactly one owner at any time. Ownership transfers only by an explicit
move: the PMM-to-VMM-to-driver chain is a sequence of recorded transfers,
not aliases. Two owners of one region is a compile error (M2) / lint
error (M1).

M2b-ii implements the explicit move (2026-10-16): `luovuta x`
(contextual, no keyword) marks the local binding moved-from; any later
use (call argument, return, operator, borrow) is a compile error, as are
a second `luovuta` and moving while borrowed. A plain `=` gives the
binding a fresh value and clears the mark; `return luovuta x` transfers
out. Like borrows, moves lower to existing constructs (identity — no
ZIR tag) and need no flag. Deliberate limits: plain-identifier operands
and uses only; transitive aliases, field/index moves and block-result
escapes are unchecked.

#### Borrowing

A pragmatic subset, with no lifetime inference in v1
(implemented M2b-i, 2026-10-16 — checking is lexical, in AstGen):

- `lainaa` borrows read-only (shareable).
- `lainaa mut` borrows mutably (exclusive: no other borrow, read or
  mutable, of the same region is live at the same time).
- A borrow must not outlive the owner's lexical scope. Checking is
  scope-based inside a function, not Rust-style lifetime inference.
- A borrow that must span functions is not a borrow: use an explicit
  ownership transfer instead.

Keywords are Finnish, with no English alias in v1: aliases multiply the
grammar for no safety gain.

M2b-i enforcement (always on — triggered by the syntax itself, no flag):
`lainaa x` lowers exactly like `&x` (no new ZIR tag; `Zir.Inst.Tag` is a
full `enum(u8)`). Checked: mutual exclusion (`mut` vs anything live),
no escape via `return` or into globals, no reassignment of a borrowed
owner, `mut`-borrow of `const` rejected, non-local operands rejected,
`comptime` positions rejected. Deliberate limits: plain-identifier
operands/uses only (fields, index chains and transitive handle aliases
are unchecked), block-result and call-result escapes unchecked, generic
bodies checked once. Move (`luovuta`) and use-after-move follow in
M2b-ii.

#### Scoped dangerous blocks

Raw pointers, direct physical memory access, `volatile`, `asm`, and
explicit check bypasses are allowed ONLY inside a `vaara` block:

```zig
vaara "syy: HHDM-ikkuna, omistaja: vmm" {
    const tab: [*]PageTableEntry = @ptrFromInt(vmm.physToVirt(pml4));
}
```

Rules:

- Outside a `vaara` block, these operations are a compile error (M2) /
  lint error (M1). Greppability is a requirement, not a style wish.
- Every block carries a reason string and names the owning module.
- All blocks are machine-listed into `VAARA_LEDGER.md` (one row per block:
  location, reason, owner, review date).
- The kernel needs on the order of ten such sites (`physToVirt`, PTE
  read-modify-write, DMA rings, copy with privilege bracketing,
  supervisor-table clone). They are not banned; they are made visible.
  Visibility, not prohibition.
- `vaara` never weakens capability checks: a block explains *how* memory
  is touched, capabilities still decide *whether* it may be touched.

#### Capability connection (M4 direction)

A DMA/physical region's owner is its capability holder; granting a
capability lends (`lainaa`) the region, and revocation ends the loan.
This unifies the Zinux capability model with the language memory model
instead of running two authorities. The exact grant-as-lend mechanics
are specified at M4; M0-M3 must not contradict them.

#### Non-goals for v1

Lifetime inference, banning `unsafe` in the kernel, per-capability
runtime revoke, and waiting for standard-library ownership types (the
language carries the model; libraries follow).

#### Rationale

Consumer survey 2026-10-13 (Zinux tree): ~115 `@ptrFromInt`, ~75
`@ptrCast`, ~300 unchecked slices/indexings, ~258 `volatile` uses, ~176
memory-touching `asm volatile` sites, with ownership by convention only
(PMM owns frames, VMM owns mappings, virtio-blk owns DMA rings, snapshot
owns copies, heap owns regions). The only machine-checked boundary is
capabilities; memory needs the same treatment: the kernel decides, and
the language makes the decision visible.

### 4.3 Error handling

> **Status: P1a + P1b enforced on `main` (P1b green 2026-11-30 on
> validated stage3-p1b + full `test-cases` green, consumer gate on Zinux
> `exp/p1a-consumer` with no regressions); error-model
> divergence still open (DMA checker + cancel integration stay P1b-design
> for the checker, host-tested on the M4 registry).**
> P1a implements owned-resource checking on error/`defer` paths for plain
> identifiers (5 locked cases + defer negative side, green on validated
> stage3-p1 + full `test-cases` green, consumer smoke on Zinux
> `exp/p1a-consumer` with no regressions). P1b adds disjoint field
> chains, field-`=` clearing, index/slice hard overlap errors and
> field-assign-borrowed/moved errors (6 files, green on validated
> stage3-p1b). No divergence from Zig's error
> model itself is defined here yet — P1a/P1b check paths, they do not change
> error semantics.

Error handling must remain explicit and suitable for freestanding systems software.

Changes are allowed when they:

- reduce silent failure modes
- make kernel error paths clearer
- remain usable without a hidden runtime
- avoid unnecessary allocation

Design must define owned-resource behaviour on every exit path
before any syntax decision. Kernel panic and ordinary error return
must not mean the same thing. See `Vainolang_Language_Vision.md` §9
and §13.

Planned rules (each marked P1a-enforced or design-only):

- Normal return: ownership transfers explicitly or the resource is
  released; no implicit drop of owned resources. (P1a-partial: borrowed
  values cannot be returned; `luovuta` transfer is explicit. No-drop as
  a system is design.)
- Recoverable error: propagation without silent drop; error paths
  preserve or dispose of resources per explicit rules. (P1a-partial:
  use of moved-from bindings and live `mut` borrows on error paths are
  errors. Preservation rules beyond that are design.)
- `defer` / error-path cleanup: exact ordering specified. (P1a-partial:
  LIFO `defer` on normal + error paths compiles; a `defer` body reading
  moved-from bindings errors; `try` under a live `mut` borrow errors.
  Full ordering spec is design.)
- Cancellation / timeout: the owner of the in-flight operation is
  defined; no access after ownership leaves the CPU. (P1b: host model
  specified + tested, QEMU deferred — see below.)
- Panic / abort: which guarantees survive is specified; recovery, if
  any, has explicit preconditions. (Design only.)
- Linear / affine resources: no silent duplication, leak, or
  use-after-consume on any path. (Design only as a system; P1a checks
  use-after-move/double-move for plain identifiers.)
- Path granularity (P1a enforced conservative, per-path P1b enforced):
  whole moves/borrows conflict with any sub-path use. `luovuta a` marks
  the whole binding moved-from (`lainaa_moved`); `luovuta a.x` records a
  per-field chain (`lainaa_moved_chains`), so disjoint siblings stay
  usable (`a.y` after `luovuta a.x` compiles) while whole-`a` use,
  same-chain use, overlapping moves, and parent use after child move are
  errors. Chain overlap is compared by field NAME, not token position
  (L2: same field at two source locations must still overlap). Field-`=`
  clears chains at/under the assigned path; plain `=` clears everything.
  Disjointness is provable from syntax alone for distinct field names.
  Runtime index paths are assumed
  overlapping unless proven otherwise (P1b design: indexed write under
  a live `mut` borrow is a hard error, `vaara` does not waive it —
  restructure instead; preventive rule, no in-tree borrow+index case yet).
  Partial moves leave the parent partially moved-from until the whole
  value is reinitialized (P1b design). Unprovable cases are rejected or
  require an explicit `vaara` scope (see override doctrine below).
- `vaara` interaction (enforced core + P1b override doctrine): `vaara`
  never weakens ownership, borrow, or capability checks, extends
  lifetimes, permits escapes, or waives P1a/M2 errors (enforced).
  Device-state rules (P1b) have exactly one exception: an audited
  override — `vaara` reason starting with the `dma-` marker + owner +
  ledger row and a stated rights basis; the checker enforces the marker
  format, a human audits the claim. It adds auditability, not new
  cleanup semantics. `vaara` sites on error/panic paths must still be
  listed.
- Partial moves (P1b enforced per-chain; PMM/DMA move whole values,
  no in-tree partial case yet): `luovuta a` marks the whole binding
  moved-from; `luovuta a.x` records the `x` chain moved-from, leaving
  disjoint siblings (`a.y`) usable. Whole-value use of a binding with any
  live chain is an error; same-chain use, overlapping second moves, and
  parent use after child move are errors; field-`=` clears the chains it
  covers and plain `=` clears all. Second moves and uses of moved-from
  paths are errors on all paths including error returns (enforced for
  plain identifiers; per-chain for field paths).
- DMA per exit path (registry + handoff implemented consumer-side;
  checker is P1b design with locked recognition contract): handoff is
  CPU prepare → validate → `armDma` (device owns; ring/packet drivers are
  out of lexical scope by evidence and stay under registry + `vaara`
  discipline, see Vision §9) → completion/cancel/timeout observed →
  sync → return or retire; in-flight panic/abort states what is fenced
  or left to reset. The checker will recognize
  `dma_own.lendDma`/`armDma`/`reclaimDma` paths and track the buffer
  binding named at handoff (future `lendBuf`-style API — no dead code
  added until the first single-buffer consumer). Hardware procedures
  enforce the rest. Zinux `kernel/mm/dma_own.zig` records device-owned
  ranges + grants + abort requests (host-tested, incl. cancel
  single-winner protocol); CPU-access-while-device-owned checking is
  P1b (`p1_dma_use_while_device_owns`). QEMU fence + kernel abort path
  pending (poll deadlines don't abort ownership).
- Cancellation/timeout (P1b): host model specified + tested on the M4
  registry (`dma_own_test.zig` cancel flow: abort request moves nothing,
  terminal observer syncs + reclaims, late observer sees
  already-returned); QEMU half deferred (fence + abort path pending).

Planned exit-path test matrix (P1a implemented 2026-11-28 on
`exp/p1a-toolchain`, 6 files green; P1b design):
LOCKED 2026-11-28: P1a = 5 cases, published (green 2026-11-28):
P1a `p1_error_path_use_after_move`, `p1_error_path_borrow_live`,
`p1_defer_ordering_ok` (+ `p1_defer_use_after_move`: its negative side,
`defer` body reading moved-from errors), `p1_vaara_no_escape`,
`p1_partial_move_whole_use` (conservative whole-moved-from);
P1b `p1_partial_move_disjoint_ok`, `p1_partial_move_reinit_ok`,
`p1_index_overlap_reject`, `p1_dma_use_while_device_owns`
(all `test/cases/compile_errors` format with empirically verified
`file:line:col`), plus `p1_cancel_owner_defined` as host/QEMU
integration with states `CPU-owned` → `handoff-pending` →
`device-owned` → `returned/retired` (single terminal observer does
sync; timeout only requests abort, never moves ownership).
Panic/abort and IOMMU-fence are integration-only. Freestanding
`build-obj` probes (x86_64 soft-float + aarch64, no QEMU boot)
are allowed as supporting evidence. See Vision §9 for the full table.

P1a lexical rule (implemented in AstGen on `exp/p1a-toolchain`,
still no syntax change): track `moved_from` and
live borrows for plain identifiers; `luovuta`/`lainaa` on a
moved-from binding is an error; plain `=` clears the mark only when
no borrow is live; every use of a moved-from binding is an error;
join normal + error/`defer` paths (moved-from after join iff
moved-from on all inputs without reinit; borrows must be empty on
every exit); `defer` runs LIFO per path. P1a treats `luovuta a.x`
as whole-`a` moved-from. See Vision §9 pseudocode.

No new keywords or ZIR tags are implied by this section
(`Zir.Inst.Tag` is full). Any future checking must lower to existing
constructs and keep `lainaa` / `luovuta` / `vaara` contextual.

### 4.4 Modules and compile-time execution

Potential directions include:

- a module system designed around kernel, driver, and userland layering
- compile-time execution retained as a core strength
- compile-time semantics eventually owned by Väinölang rather than inherited accidentally from Zig

No final module or compile-time model is defined here yet.

### 4.5 Standard library

No traditional standard library is assumed.

OS-facing libraries such as:

- HAL
- capability interfaces
- driver runtime
- kernel services

are Zinux / Väinö OS components rather than automatically language components.

A minimal freestanding core may eventually be defined and owned by Väinölang.

### 4.6 Build system

The current build system is transitional Zig infrastructure.

The long-term goal is a Väinölang-owned build and link model.

This may eventually include:

- Väinölang-native build descriptions
- Väinölang-native linking
- Väinölang-owned linker abstractions
- reduced dependence on Zig's build system

---

## 5. Assembly Policy

Assembly is an implementation detail, not the desired programming model.

For every piece of assembly:

```text
Assembly
   │
   ├── genuinely required?  →  keep
   │
   └── compiler limitation?  →  improve Väinölang
```

Rules:

- Do not add assembly merely because Zig currently uses it.
- Prefer a Väinölang abstraction when it provides the required control.
- Keep assembly when the hardware or target architecture genuinely requires it.
- Do not pursue zero assembly as an ideological goal.

The project aims to discover how little assembly an operating system actually needs when the language and compiler are designed for the machine.

---

## 6. Documentation Rule for Language Changes

A language change normally requires:

```text
implementation
      ↓
tests
      ↓
LANGUAGE.md
      ↓
AGENTS.md
(if agent assumptions changed)
```

Never silently introduce new language semantics.

When a language behavior intentionally diverges from Zig:

1. implement it explicitly
2. add or update tests
3. document the behavior here
4. explain why the divergence exists
5. update `AGENTS.md` if it changes how agents should work
6. validate on the Zinux consumer matrix (`exp/p1a-consumer`: host suite,
   x86_64 kernel steps + aarch64 build/verify, QEMU boot/smoke with
   zero regressions vs. baseline) before the next compiler phase
   builds on top. Zinux is at Kotka (`main@0bfea50`); the MUO matrix
   pause is over.    Zinux-side Väinölang work stays in its own branch
   (`exp/p1a-consumer`, tracking `main@Kotka`) and never lands on
   Zinux `main`; P1a enforcement opened once the P1a readiness gate
   in Vision §13 passed (2026-11-28, 6 test files green on validated
   stage3-p1 + consumer smoke with no regressions).

---

## 7. Divergences and Adoptions

This section is the registry of intentional differences from Zig 0.16 and selectively adopted features from newer Zig releases.

Every entry should explain:

- what changed
- Väinölang's behavior
- why the change exists
- which tests cover it

### Divergences from Zig 0.16

| # | Area | Status | Väinölang behavior | Reason | Tests |
|---|------|--------|--------------------|--------|-------|
| V-1 | Opt-in `vaino` module | **current** (v1) | Versioned `vaino` module (`libs/vaino.zig` in Zinux): capability `Rights` mask constants + `toMask`/`fromMask`/`narrow` helpers, MMIO `packed struct` + `volatile` read/write patterns, `vaino-version` stamp + `build -Dvaino` flag. Only active via explicit `@import("vaino")`; default build has no language change. | Centralize `@bitCast` conversions in one audited place ahead of the 0.17 `@bitCast` semantic change; reduce repetition without implicit semantics. | Zinux `tests/host/vaino_test.zig` (host) + kernel freestanding compile via `@import("vaino")` in `kernel/main.zig`; QEMU boot unchanged (default `-Dvaino=false`). |
| V-2 | Ownership / borrow / `vaara` (M2: M2a + M2b-i + M2b-ii) | **current** (main) | Contextual `vaara "reason" {}` (M2a; identifier + string + block, no new reserved keyword): `vaara_block` AST node → ZIR `vaara_block` → Sema `in_vaara` scope. With `-fvaara-strict` (per-module opt-in, never inherited by dependencies), `@ptrFromInt`, `@ptrCast` (all forms incl. extended), and function-scope `asm` outside a block are compile errors. Contextual `lainaa x` / `lainaa mut x` (M2b-i, always on — triggered by the syntax itself, no flag): lexical borrow checking in AstGen (exclusivity, no escape via `return`/globals, no reassign-while-borrowed, `mut`-of-`const` / non-local / `comptime` guards); lowers exactly like `&x`. Contextual `luovuta x` (M2b-ii, always on): explicit move marking the binding moved-from; later uses, double moves, and moves-while-borrowed are errors; plain `=` reinitializes; `return luovuta x` transfers; identity lowering. No new ZIR tags anywhere (`Zir.Inst.Tag` is a full `enum(u8)`). All three constructs are valid as statements; ZON rejects all three; `zig fmt` renders all three. | Make the ~10 kernel dangerous sites visible and machine-checked (M1 lint becomes M2 errors); ownership transfers (PMM→VMM→driver) become recorded moves and borrows become lexically checked; `std`/deps stay non-strict under `vaara` so gradual module-at-a-time migration (M3) is possible. Finnish keywords, no English aliases in v1. | `vaara_block_ok` + 3 vaara negatives; `lainaa_ok` + 8 lainaa negatives; `luovuta_ok` + 4 luovuta negatives (all green on LLVM stage3 `0.16.0-dev.36`); full `test-cases` suite green (no regressions). Re-validated 2026-11-28 on self-built stage3-A (`0.16.0-dev.16+3ecb5a87c`) + HEAD (`0.16.0-dev.48+93fc6d4ea`): 18/18 M2 checks by direct compile, full `test-cases` green. |
| V-3 | P1a error-path + P1b disjoint/index/slice enforcement | **current** (`main`: P1a merged earlier, P1b merged with stage3-p1b validation) | `try` and `return error` are error exits: a live `mut` borrow across either is an error (`note: borrow is live here`); dead/shared borrows pass. `luovuta` accepts field-access chains rooted at a local: `luovuta a` marks the whole binding moved-from, `luovuta a.x` records the `x` chain (disjoint siblings stay usable; whole-`a`, same-chain, overlapping and parent-after-child uses are errors; field-`=` clears covered chains). Chain overlap compares field names, not token positions (L2). Other non-identifier operands still rejected. No new syntax/tags/keywords; checking lives in AstGen on existing nodes (same constraints as M2). | Error/defer paths are where owned resources leak or dangle; P1a closes the M2 gap (M2 is path-insensitive) for the 5 locked cases without flow analysis. | `p1_error_path_use_after_move`, `p1_error_path_borrow_live`, `p1_defer_ordering_ok` (+ `p1_defer_use_after_move` negative side), `p1_vaara_no_escape`, `p1_partial_move_whole_use` (6 files, all green on LLVM stage3-p1 `0.16.0-dev.48+93fc6d4ea` + full `test-cases` 3319/3474, 0 failed) + consumer smoke on Zinux `exp/p1a-consumer` (host 634/634, kernel build, QEMU smoke/boot, no regressions). |
| V-4 | `Secret` markers + `@registerZeroizer` (S1 compiler half + S2) | **current** (`exp/s1-markers`, stage3-s1s2 validated; main merge pending) | `Secret(T)` carries a `__vaino_secret` marker decl (detected via `@hasDecl`, zero-cost, collision-free in both repos). Formatting (`Writer.printValue`) and JSON serialization (`Stringify.write`) reject `Secret` at compile time. A by-value store of a `Secret` is a compile error, enforced in Sema's universal store funnel `storePtr2` (decl init incl. lazily-materialized `const`, assignment, inferred-alloc replay, field stores); call results (construction/transfer) and `return` stores (`.ret_ptr`) are exempt. New builtin `@registerZeroizer(ptr, cleanup)` (2 params, function-scope only): plain-identifier local operand, cleanup eagerly lowered (validates the name at the call); `cleanup(&ptr)` calls are emitted LIFO before same-function `.panic` (token-exact live-scope re-resolution; cross-function/dead/shadowed entries never match; `lainaa_marker_guard` keeps the drain fail-secure for moved-from storage). Normal/error exits stay the user's own `defer`. No new ZIR tags (`BuiltinFn.Tag` is an unconstrained enum; the exhaustive `AstRlAnnotate` switch needed the new case). | Secrets must not print/serialize/copy silently (QUANTUM_SECURITY Step 6 language half, consumer-requested). The copy gate fires first in practice (Sema analyzes stores before callee bodies are reached); the lib guards are defense-in-depth. S2 covers direct same-function panic (defer covers the rest); cross-frame unwinding needs a runtime and stays out of scope; zeroizers must be idempotent. | `secret_format_reject`, `secret_serialize_reject`, `secret_implicit_copy_reject` (var-shape, `:18:5`; `const` materializes lazily), `secret_register_zeroizer_ok` (positive incl. panic drain), `secret_register_zeroizer_operand_reject` (all green on LLVM stage3-s1s2 `0.16.0-dev.69+3be526b1a`); `lib/vaino` host tests 5/5 green on stock 0.16 + stage3-s1s2; S2 runtime proof (`WIPE-PROOF before=2640 after=0`, exit 42); full `test-cases` suite green, no regressions; genuineness proven (wrong column `:18:6` fails). |

### Adopted from Zig 0.17+

| # | Feature | Source | Status | Reason | Tests |
|---|---------|--------|--------|--------|-------|
| A-1 | `@divCeil` builtin | Zig 0.17 (`f810faa828` + 3 follow-ups, adapted) | **current** (main, PR #1) | Kernel alignment/size math without hand-rolled helpers; purely additive, no migration | New stage3 on self-built LLVM 21: behavior slice/math + std math 5124/5142 pass, div compile-error cases 25/25 (native, Debug+ReleaseSafe); `@divCeil` end-to-end demo |

This registry is part of the language history.

Do not silently change a language feature without recording the intentional divergence.

---

## 8. Status

Väinölang is experimental.

The compiler and language are expected to change substantially as Zinux and Väinö OS develop.

This document describes both current behavior and future design intent.

Where this document says:

- **current** — the behavior is intended to describe the language as it exists now
- **transitional** — the behavior exists primarily because of the Zig 0.16 foundation
- **planned** — the feature is a design target, not an implemented language feature
- **candidate** — the feature is being considered but has no committed design

The current implementation remains authoritative for what the compiler actually does.

The purpose of this document is to ensure that current behavior, intended semantics, and future direction do not become confused.

---

## 9. Core Principles

Keep these principles in mind when evolving Väinölang:

> **Zig is the starting point.**
>
> **Väinölang is the destination.**
>
> Compatibility is transitional; independence is the goal.
>
> Do not hide the machine. Expose it through the language.
>
> Prefer language capabilities over unnecessary assembly.
>
> Do not introduce differences merely for the sake of being different.
>
> Every intentional divergence must be explicit, tested, and documented.
