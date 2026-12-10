# Phase II — Ownership and Memory Safety

> Grand vision §Phase II · Status: **active (core implemented)** · Scope: **Core direction**

## 1. Purpose & scope

Make memory ownership and resource lifetimes explicit, predictable and
compiler-enforced wherever practical, without lifetime inference and without a
hidden runtime. This is the phase where the `lainaa` / `luovuta` / `vaara`
foundation becomes a real, path-aware ownership model.

## 2. Current state

Enforced on `main` today (see `LANGUAGE.md` §4.2, §4.3, §7 `V-2`/`V-3`):

- **`vaara "reason" {}`** (M2a): scoped dangerous block; gated by
  `-fvaara-strict` **per module, never inherited** (`std` stays non-strict).
  Outside a block, `@ptrFromInt` / `@ptrCast` (all three Zir forms) /
  function-scope `asm` are compile errors. `vaara_block` AST → ZIR node.
- **`lainaa x` / `lainaa mut x`** (M2b-i): lexical borrow checking in AstGen.
  Lowers exactly like `&x` (no new ZIR tag). Checks: mutual exclusion (`mut`
  vs anything live), no escape via `return`/globals, no reassign-while-borrowed,
  `mut`-of-`const`, non-local operands, `comptime` positions.
- **`luovuta x`** (M2b-ii): explicit move. Marks the binding moved-from; later
  use, double move, and move-while-borrowed are errors; `=` reinitialises;
  `return luovuta x` transfers. Identity lowering.
- **P1a** error-path checks: `try`/`return error` with a live `mut` borrow is
  an error; use-after-move on error/`defer` paths; `luovuta a.x` marks whole
  `a` moved-from.
- **P1b** disjoint/index/slice: `luovuta a.x` chain marking, field-`=` clearing
  one chain vs parent-`=` clearing all, indexed write / field assign under a
  live borrow is a hard error (`vaara` does **not** waive index overlap).

Deliberate, documented limits (these are the open surface, not bugs):

- **Plain identifiers only.** Field chains beyond `luovuta a.x` roots, index
  chains, and transitive handle aliases are unchecked in the *checker* (P1b
  covers some field/disjoint cases, but not index-vs-index disjointness).
- **Lexical, scope-based, path-insensitive M2.** No lifetime inference, no
  region analysis. Borrows that must span functions are rejected in favour of
  explicit transfer.
- **No whole-program or inter-procedural analysis.** Generic bodies checked
  once.
- **No drop semantics.** There is no `drop`/destructor; ownership transfer is
  explicit and non-consuming deallocation is caller discipline.
- **Ring/packet DMA is driver discipline, not checker-covered** (see phase-05).

Consumer adoption so far (Zinux `exp/p1a-consumer` → merged to `main` at
`6f35b4e`/`ce1bcba`): PMM→VMM→driver transfer sites carry `luovuta`; the
flipped set is machine-tracked (`tools/vainolang_flipped.txt`); unflipped
modules stay dual-green with stock Zig 0.16.

## 3. Zinux requirements

Measured demand (consumer survey 2026-10-13): ~115 `@ptrFromInt`, ~75
`@ptrCast`, ~300 unchecked slices/indexings, ~258 `volatile`, ~176 memory-
touching `asm volatile`; ownership by convention only. The kernel's real
ownership chains are:

- **PMM → VMM → driver** (frame transfer; 12 `freeFrame` sites flipped).
- **DMA buffers** (device ownership; phase-05 / M4 registry).
- **Page tables** (supervisor-owned, `physToVirt` HHDM windows).
- **Heap regions / snapshots / ELF loader** (module-at-a-time M3/M4 flip).

The consumer's most pressing *unfinished* ask: make **index/slice disjointness**
and **partial-move reinitialisation** work for real kernel patterns (P1b is
mostly preventive today; the in-tree cases are PMM/DMA whole-value moves).
Second ask: a **no-implicit-drop guarantee** so that a forgotten `freeFrame`
becomes a compile diagnostic rather than a leak.

## 4. Problem definition

The checker is currently *syntactic path-sensitivity on plain identifiers*. The
gaps that cause real kernel friction:

1. **Field-level ownership.** `luovuta a.x` is whole-`a` conservative; P1b
   field-`=` clearing exists but the *disjoint field paths* rule is specified
   (`Vainolang_Language_Vision.md` §9) and not yet implemented on a consumer
   case.
2. **Index paths.** Runtime index paths are assumed overlapping; the compiler
   cannot currently prove `a[i]` and `a[j]` disjoint even when the kernel knows
   they are.
3. **No linear/affine resource *system*.** Use-after-consume is checked for
   plain identifiers; the *guarantee* "no silent duplication/leak on any path"
   is design-only.
4. **Drop/cleanup on panic and abort is unspecified** (grand vision §6.3).

The design must close these *incrementally and only where a Zinux case
justifies it* — grand vision §4.4 forbids building analysis nobody uses.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Full Rust-style borrow checker with lifetimes | **Reject.** Region/borrow inference is a compiler rewrite; the kernel wants explicit transfer, not inference. Grand vision §2.4: safety must stay practical. |
| Austral-style linear types | **Adopt directionally, not wholesale** (see phase-09). Linear *resources* (no silent duplication) are the goal; a full linear type system is deferred. |
| Runtime reference counting / GC | **Reject.** Grand vision §2.5: no hidden runtime, no mandatory heap. |
| Keep the current plain-identifier checker and add nothing | **Reject as a *destination*.** It is the correct *first step*, but the consumer survey shows the unchecked surface (slices/indices) is where the real aliasing lives. |
| `vaara` as the universal escape hatch | **Reject as general policy.** `vaara` never weakens ownership/borrow/capability checks (enforced). It is for *machine-visibility* of dangerous access, not for legalising overlap. |

## 6. Proposed architecture

The model is layered by *checker strength*, each layer a separate, opt-in,
validated step — never a big-bang:

**L1 — Enforced today (M2 + P1a + P1b).** Plain-identifier borrow/move,
error-path liveness, whole-value conservative partial moves, field-`=` clearing,
index/slice hard-overlap rejection. This stays the always-on baseline.

**L2 — Disjoint field paths (P1b design, next consumer case).** Implement
per-path marks: `luovuta a.x` marks the `x` chain moved-from, `a.y` stays
usable; parent-`=` clears all chains, field-`=` clears one. Disjointness is
provable *syntactically* for two distinct field names on one aggregate. Gate on
the first real Zinux site that moves one field and then uses a sibling.

**L3 — Bounded index disjointness via split/borrow, not proof.** Do **not** try
to prove `a[i]`/`a[j]` disjoint in the checker. Instead give the language a
*checked split* primitive (a `vaara`-gated or builtin slice-split that asserts
non-overlap at its call site) and let the checker track the two resulting
regions as distinct owners. This converts an unprovable runtime property into a
single audited assertion — consistent with the `vaara` "visibility, not
prohibition" doctrine. Name TBD; must be a contextual spelling with a
collision survey (e.g. `jaa`/`halkaise`), no new ZIR tag.

**L4 — Linear/affine resources as a *library discipline*, then a checker
pattern.** Recognise a small vocabulary of ownership-transfer entry points
(`lendDma`/`armDma`/`reclaimDma`, `freeFrame`, `luovuta`) as *named paths* the
checker tracks (this is the P1b DMA-recognition contract from
`LANGUAGE.md` §4.3). The checker does not understand devices; it understands
the *binding* named at handoff and flags CPU use while the binding is
transferred. Phase-05 owns the device semantics; this phase owns the lexical
"use while transferred" check.

**L5 — No-drop diagnostics.** A conservative "owned value not transferred and
not consumed" warning on error paths, opt-in per module. Not a proof of no
leak; a proof of *noise reduction* — the compiler lists every binding that
entered a transfer-capable state and left the scope unconsumed. Purely
diagnostic; must not reject valid dual-green code.

Layers L3–L5 lower to existing constructs; no new ZIR tags; checking in
AstGen/Sema on existing nodes.

## 7. Safety implications

- **Checked (compile time):** plain-identifier borrow exclusivity, move
  liveness, error/`defer` path liveness, conservative partial moves, index/
  slice overlap rejection, `vaara` non-waiver.
- **Convention + audit:** ring/packet DMA during operation; `vaara`-gated
  HHDM windows; supervisor table cloning.
- **Unchecked (documented):** transitive handle aliases, index-vs-index
  disjointness (until L3), inter-procedural lifetimes, panic/abort drop.

The honesty rule (grand vision §6.2): every guarantee states its scope. L5 is a
diagnostic, not a guarantee — that must be explicit in the message.

## 8. Performance implications

Zero runtime cost: all layers are compile-time. The design explicitly avoids
runtime guards (no per-access ownership tag). L4/L5 add AstGen/Sema work only
where the module opts in, so unflipped modules pay nothing.

## 9. Compiler complexity

This phase is the canonical demonstration of the AGENTS.md §4 economics:

- No new ZIR tags (enum u8 full). L3's split must be a builtin that lowers to
  existing pointer arithmetic, or a contextual statement that reuses the
  `vaara_block`/move infrastructure.
- Every new contextual spelling needs a collision survey across both repos
  (precedent: `mut` is a Zinux variable name; `siirrä` does not lex).
- P1a/P1b already live in AstGen; L2/L4 extend that map, so changes batch well.
- Column expectations must be verified empirically, never reasoned (AGENTS.md).

## 10. Migration strategy

1. L2 (disjoint fields): land checker + negative tests first, then find the
   single real Zinux consumer case, flip it, and keep it dual-green until the
   checker is published (same M3 per-module pattern).
2. L3 (split): ship as an opt-in builtin with positive + negative tests; adopt
   in one kernel slice-manipulation path; prove stock-Zig still parses the
   *unflipped* file.
3. L4: already seeded by `dma_own.zig`'s named entry points; the checker
   recognition contract is documented in `LANGUAGE.md` §4.3 and is not code
   until a single-buffer consumer exists.
4. L5: opt-in warning, `-D` flag, never on by default; turn on per module in
   the flipped set only.

## 11. Validation requirements

- Positive + negative tests per layer, in `test/cases/compile_errors` format
  with empirically verified `file:line:col`.
- Genuineness probe (wrong column must fail) after every filtered run.
- Consumer matrix on Zinux `exp/p1a-consumer`: host suite, x86_64 kernel build,
  aarch64 build/verify, QEMU smoke + full boot, zero regressions; unflipped
  modules still parse under stock Zig 0.16.
- L4 needs a QEMU proof that a device-owned buffer is not touched from the CPU
  path (extends the M4 registry tests).

## 12. Abandon/defer conditions

- Defer L3 if no kernel slice path actually needs it (do not build split for
  its own sake).
- Abandon L5 if the false-positive rate on real kernel code makes it net
  negative; a diagnostic that is always ignored is worse than none.
- Any layer that drags in lifetime inference or a new ZIR tag is out of scope
  and must be redesigned (revert to the L1 baseline).

## 13. Decision ledger

- **Accepted:** M2 model (`vaara`/`lainaa`/`luovuta`, lexical, contextual,
  no new tags); P1a/P1b enforcement; `vaara` never waives ownership checks;
  no lifetime inference; no runtime; explicit transfer over implicit drop.
- **Proposed:** L2 disjoint field paths; L3 checked split; L4 named-path
  transfer recognition; L5 no-drop diagnostic.
- **Open:** the exact spelling and lowering of L3's split; whether L4 extends
  to IRQ/ring drivers or stays single-buffer; how panic/abort interacts with
  owned resources (ties into phase-06/§6.3).
- **L2 status (2026-12-10, branch `exp/l2-disjoint`):** evidence first —
  `ast-check` on stage3-p1b proved disjoint siblings (`luovuta a.x; a.y = 5`)
  already compile, but `luovuta a.x; use(a.x)` and `luovuta a.x.p; use(a.x)`
  also compile when they must error. Root cause: `lainaaChainsOverlap`
  compared `Ast.TokenIndex` *positions*, so the same field at two source
  locations never overlapped. Fix (committed WIP): compare
  `tree.tokenSlice` names; all three call sites updated. The positive
  disjoint tests already exist (`p1_partial_move_disjoint_ok`,
  `p1_partial_move_reinit_ok`). The three NEGATIVE locking tests
  (same-chain use, double partial move, parent-after-child) are
  implemented with empirically verified columns.
- **L2 validation (2026-12-10, stage3-l2 `0.16.0` + fix, WSL):** 6/6
  ast-check probes green (disjoint/two-moves/field-clear compile;
  same-chain/double/parent-after-child error with exact columns);
  filtered suites `lainaa`/`luovuta`/`vaara`/`p1_`/`defer` all exit 0;
  wrong-column probe fails as required (genuineness proven); FULL
  `test-cases` exits 0 (1676 test artifacts, 0 failed). No regressions.
- **Deferred:** region inference, full linear type system (phase-09), runtime
  ownership tags, inter-procedural whole-program analysis.

## 14. Implementation anatomy (compiler internals)

The checker lives in `lib/std/zig/AstGen.zig` (the compiler source that ships
in the binary — see AGENTS.md: `lib/` compiles from the host prefix lib). The
following is the *actual* current machinery; the L-layers above extend it.

### 14.1 State carried on the AstGen

```zig
lainaa_seen: bool = false,                        // gate: plain code pays nothing
lainaa_borrows:  AutoHashMapUnmanaged(TokenIndex, ArrayListUnmanaged(LainaaBorrow)),  // owner -> borrows
lainaa_handles:  AutoHashMapUnmanaged(TokenIndex, TokenIndex),                          // handle decl -> owner decl
lainaa_moved:    AutoHashMapUnmanaged(TokenIndex, Ast.Node.Index),                      // owner -> luovuta site
lainaa_moved_chains: AutoHashMapUnmanaged(TokenIndex, ArrayListUnmanaged(LainaaChain)), // P1b field chains
lainaa_marker_guard: u32 = 0,                    // reentrancy while lowering the operand
lainaa_path_guard:    u32 = 0,                   // reentrancy while walking field paths
```

`LainaaBorrow` is `{ node, boundary, is_mut }`; `LainaaChain` is `{ node,
fields: []TokenIndex }`. Liveness is **token-range containment**
(`lainaaIsLiveAt`: a borrow is live at a use iff its `boundary` node contains
the use) — no flow analysis.

### 14.2 AST vs ZIR

- `Ast.Node.Tag` gained three nodes: `.vaara_block`, `.lainaa`, `.luovuta`
  (`lib/std/zig/Ast.zig`). Ast.Node.Tag is a large enum; **adding AST nodes is
  allowed**.
- ZIR gained exactly **one** tag ever: `vaara_block` (`lib/std/zig/Zir.zig`,
  enum(u8), added at M2a; the space is now full). `lainaa` and `luovuta` emit
  **no** ZIR marker — `genLainaaUnchecked` lowers `lainaa x` identically to
  address-of (`validate_ref_ty` + `.ref` result loc), and `luovuta x` is
  identity. All checking happens *before* lowering, in AstGen, on existing
  nodes.

### 14.3 The hook points (all guarded by `lainaa_seen`)

| Hook | When it runs | What it enforces |
|---|---|---|
| `genLainaa` | lowering `lainaa x` / `lainaa mut x` | comptime rejection; operand must be a plain identifier; `mut`-of-`const`; moved-from; then `lainaaNoteBorrow` + address-of lowering |
| `lainaaNoteDeclInit` | `const r = lainaa x` | records `r` → owner in `lainaa_handles` |
| `lainaaCheckAssign` | assignment lowering | assign-to-borrowed error; plain `=` clears moved state (P1b: whole-`=` clears chains, field-`=` clears one); index/slice/field LHS borrow rule; moved-chain drop; borrow-escape-to-nonlocal |
| `lainaaCheckEscape` | `return` operand | borrow handle / direct `lainaa` must not leave the function |
| `lainaaCheckErrorExit` | `try` / `return error` (P1a) | `mut` borrow live across the error exit → error |

### 14.4 Mapping the proposed layers to the existing machinery

- **L2 (disjoint field paths)** extends `lainaa_moved_chains` and the
  `lainaaCheckAssign` field-clear block. `luovuta a.x` already lowers to a
  whole-`a` moved-from entry; L2 changes that to a `LainaaChain{fields:[x]}` and
  widens `lainaaChainsOverlap` to the field-disjointness rule in
  `Vainolang_Language_Vision.md` §9. New tests:
  `p1_partial_move_disjoint_ok` (positive), `p1_partial_move_disjoint_overlap`
  (negative). Empirically verify columns (AGENTS.md).
- **L3 (checked split)** is *not* a checker extension on the borrow maps — it
  is a builtin/builtin-like contextual form that lowers to existing pointer
  arithmetic (no ZIR tag), plus a `lainaa_seen`-style gate so plain code is
  unaffected. It records two fresh owners in `lainaa_handles`/`lainaa_moved`
  as if they were two decls, so the existing maps track them without new
  machinery.
- **L4 (named-path transfer recognition)** extends `lainaaCheckErrorExit` and
  adds a `dma-` transfer map: when a call target is one of the recognised
  names (`lendDma`/`armDma`/`reclaimDma`), the checker names the buffer binding
  at handoff and flags CPU use while `device_owned` — a lexical analogue of
  `lainaaCheckErrorExit`'s "live across" scan, restricted to single-buffer
  transactions (rings excluded, `DMA_OWNERSHIP.md` §6).
- **L5 (no-drop diagnostic)** is a *post-pass* over `lainaa_moved` +
  `lainaa_moved_chains`: at function end, list bindings that are neither
  transferred nor reinitialised. Purely diagnostic, opt-in (`-D`), never a
  hard error.

### 14.5 Why this shape, and its cost

Everything is an additive map + a hook guarded by `lainaa_seen`, so unflipped
modules (all of `std`, the Zinux unflipped set) pay nothing. The price is the
AGENTS.md rebuild economics: each `AstGen.zig` edit recompiles the world +
static-LLVM relink (~15–40 min), so L-layers must be landed **batched per
cycle** and probed with `ast-check`/`build-obj` before a full build. Column
expectations are always empirical, never reasoned.
