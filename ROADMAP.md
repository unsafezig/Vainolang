# Väinölang Roadmap

> Väinölang is a Zig-compatible language fork for the Väinö project.
> Upstream Zig (`zig-upstream` remote) is the source of truth; Väinölang
> takes the best parts ("rusinat pullasta") via selective cherry-picks
> and adds only small, opt-in Väinö extensions.

**Base:** Zig 0.16 (start from Zig 0.16).

**Strategy (decided):** stay on the 0.16 base, cherry-pick selected 0.17
commits. No full 0.17 rebase until the migration is green in the Zinux
experiment branch. Start work on 0.17.0 immediately; track 0.17.1 fixes.

**Compatibility target:** Väinölang remains source-compatible with the
selected Zig 0.16 baseline. A selected upstream 0.17 change may still
require the same migration as Zig 0.17; every such change must be recorded
in this roadmap and in the sync ledger. Väinö additions are opt-in
(`@import("vaino")` / `-Dvaino`), never implicit language changes.

---

## V0 — Fork hygiene

- [x] Fill in `README.md`: what Väinölang is, upstream policy, versioning.
- [x] Version baseline: `vainolang-0.16.0`; use `vaino-0.17-pickN` naming
  for the first selective 0.17 series.
- [x] `docs/VAINOLANG_SYNC.md`: cherry-pick ledger —
  upstream SHA → decision (take / defer / reject) + reason.
- [x] CI: nightly `git fetch zig-upstream`, list new 0.17 commits, no auto-merge
  (`.github/workflows/upstream-watch.yml` + `ci/upstream-watch.sh`).
- [x] Local compiler-build capacity (2026-10-10): LLVM 21.1.3 + zlib + zstd
  built from source with `zig cc` in `~/deps`; self-built stage3 validated
  green (behavior slice/math + std math). Unblocks compiler-side takes.
  Recipe + pitfalls in `docs/VAINOLANG_SYNC.md`.

---

## V1 — Zig 0.17 triage

**Triage status 2026-10-11:** `@divCeil` is **taken** — full upstream
series cherry-picked, adapted to the 0.16 base, validated on a self-built
stage3, merged to `main` (PR #1). All other evaluated series are
**deferred with reasons** in `docs/VAINOLANG_SYNC.md` (next candidate:
slice deref/coercion). No breaking (V1.2) change has been taken.

### V1.1 Take as-is (the "rusinat")

| Feature | Why it matters for Väinö/Zinux |
|---------|--------------------------------|
| `@divCeil` | Kernel alignment and size math without hand-rolled helpers; take as a complete upstream dependency series. ✅ TAKEN 2026-10-11 (merged to `main`, PR #1; validated stage3, see sync ledger) |
| `@backingInt` / `@fromBackingInt` | Explicit int↔enum conversion for capability `Rights`/audit codes; take as a complete upstream dependency series |
| Deref/coercion of `comptime`-length slices to array pointers | ELF loader parsing (`kernel/loader`) |
| Formally specified + fuzzed grammar | Helps validate AI-generated driver code syntactically |
| `findProgram` / `findProgramLazy` | Find `xorriso`, `qemu-system-x86_64`, `cc` in ISO/run steps |
| Run-step passthru args | QEMU args without rebuilding the build script |
| Reworked cache (directory tracking, binary format) | Correct invalidation of the ~30 embedded `*.bin` ELFs; requires replacing `cp -f` steps with real copy steps |
| LLVM 22.1.8 + musl/glibc/header updates | Candidate only; take after the required upstream dependency chain builds and the target matrix passes |
| `aarch64` target hardening, ARM/SPARC stack traces | Supports ROADMAP Phase B (ARM64 guest) |
| `zig fmt --complexity`, selective `zig objdump` | Code health + linker/boot-marker test tooling |

### V1.2 Take with migration (breaking changes, work required)

| Change | Migration work |
|--------|----------------|
| `@bitCast` = logical bits, not memory layout; `extern struct/union` casts banned; array/vector casts may change **silently** | Manual audit: `kernel/ipc/capability_core.zig`, `kernel/syscall/dispatch.zig`, `kernel/arch/x86_64/paging.zig`, `kernel/arch/aarch64/semihost_file.zig`, `tools/linux_hello.zig`, all MMIO `packed struct` code |
| `@hasDecl` → `true` only for `public` decls | Audit reflection code taking the private-member branch |
| `void{}` removed; array `*` removed (→ `@splat`); `errdefer \|e\|` capture removed; `i0` removed; `internal`/`link_once` removed | Mechanical `grep` + `zig fmt` pass over Zinux tree |
| `std.builtin` → `std.lang`; `OptimizeMode` → `Optimize`; `fmt.allocPrint` → `mem.Allocator`; `ArrayList` rework (+ pointer-stability rules); `StackFallbackAllocator` rename; `SafeAllocator` (evaluate for host tests); `bit_set` rename; `std.zon.parse` rework (**plugin/package manifests**); `Uri`/`HostName` split (VSL/net code); `@import("builtin")` deprecations | Per-module migration in the `exp/vainolang` branch, host tests first |
| Build system: maker/configurer split (`b.args` → `addPassthruArgs`, `LazyPath` basename only in maker, `b.build_root` → `b.root`, `*2` helpers, no custom build runner, global vs local fetching) | Rewrite of the ~1000-line Zinux `build.zig` (copy steps, `linux_hello_gen` run step, QEMU/ISO steps) |
| C translation → external package; Windows resources → external package | Check `VSL/linux_abi` and any `@cImport` use |

### V1.3 Defer / do not take

- SPIR-V multithreading, task/mesh shaders — no consumer.
- WASM backend — watch only (relevant if Phase C ships a WASM runtime).
- LoongArch/Xtensa experiments, COFF extensions (until a Windows host need exists).
- New linker test framework — adopt ideas, not the framework.
- Fuzzer — unchanged in 0.17, nothing to take.
- PowerPC/glibc target drops — no effect on x86_64-freestanding.

### V1.4 Known 0.17.0 regressions (track, do not ignore)

- soft-float x86 — hits the Zinux freestanding target (soft_float,
  no SSE/MMX/AVX) directly. Own QEMU smoke test is the gate; a confirmed
  upstream fix or a documented, tested workaround is required before the
  toolchain can become Zinux's default.
- `std.debug.simple_panic`, weak libc symbol overrides, response-file run
  steps (watch `linux_hello_gen`), SPIR-V.
- ZLS broken by the maker/configurer split — editor support stays on 0.16
  until fixed upstream.

---

## V2 — Small Väinö extensions (opt-in only)

1. A versioned `vaino` module/package with capability helpers (Rights
   literals, grant/deny constants) to reduce `@bitCast` repetition. Do not
   place project-specific APIs in upstream std until the module boundary
   and compatibility policy are proven.
   ✅ Done 2026-10-09: `libs/vaino.zig` v1 in Zinux (`exp/vainolang`);
   recorded as `V-1` in `LANGUAGE.md`.
2. MMIO packed struct + volatile read/write patterns for kernel code.
   ✅ Done 2026-10-09: `mmioRead`/`mmioWrite` in `vaino` v1.
3. `vaino`-version stamp + build `-Dvaino` flag for experiments.
   ✅ Done 2026-10-09: version stamp + `-Dvaino` + kernel comptime check.
4. Later: TDL / driver-plan schema in the `vaino` module — no syntax
   changes in this phase. *(not started)*
5. Each extension ships with: langref example + host test + freestanding
   QEMU test. *(partial 2026-10-10: host test ✅, freestanding compile ✅,
   QEMU boot test ⏳, langref example ⏳)*

---

## V3 — Low-Level and Assembly Replacement

Väinölang's long-term low-level goal is to replace as much hand-written
assembly as the compiler and target ABI can safely support. This does not
mean removing assembly unconditionally. Boot entries, interrupt return
sequences, context switches, and other architecture-specific instruction
windows may remain assembly when the compiler cannot provide equivalent
guarantees.

### V3.1 Language and compiler foundation

- [ ] Document inline assembly constraints, clobbers, volatile, and
  calling-convention guarantees for supported targets.
- [ ] Add compile-time ABI checks for register arguments, stack alignment,
  preserved registers, naked entry points, and interrupt boundaries.
- [ ] Provide low-level helpers for volatile memory access, memory barriers,
  MMIO registers, bitfields, CPU features, and address spaces.
- [ ] Keep target-specific operations explicit; do not hide privileged
  instructions behind portable APIs that cannot state their assumptions.

### V3.2 Replacement order

1. Register and MMIO helpers.
2. UART and timer paths.
3. Keyboard interrupt paths.
4. Syscall wrappers and entry glue.
5. User-mode entry and return.
6. Context switching.
7. Boot entry and the remaining architecture-specific paths.

Every replacement keeps the original assembly implementation until the new
implementation has equivalent evidence.

### V3.3 Acceptance evidence

- [ ] QEMU boot, interrupt, syscall, and user-mode tests pass.
- [ ] Register preservation, stack layout, and calling convention are checked.
- [ ] Generated disassembly is reviewed against the intended ABI contract.
- [ ] Invalid ABI use has a negative compile-time or runtime test.
- [ ] Performance and code-size differences are measured.
- [ ] A tested assembly fallback remains available for unsupported targets.

### V3.4 Initial Zinux targets

The first candidates are `keyboard_irq.S`, timer and UART paths, and syscall
wrappers. `context_switch.S`, `iretq`/`eret` transitions, and first-stage boot
code are explicitly high-risk and remain assembly until Väinölang can express
their register and stack guarantees precisely.

### V3.5 — Native Väinölang machine model (long-term)

The long-term direction is to give Väinölang its own architecture-independent
low-level operation model, rather than merely translating Finnish spellings
of existing x86 instructions. The compiler defines the semantics; each target
backend lowers those operations to its own machine code.

This is a staged research and implementation track, not a change to the current
Zig 0.16 compatibility baseline. Existing Zig compatibility and the assembly
replacement work in V3 continue until this track has a proven implementation
and an explicit migration decision.

#### V3.5.1 Language-owned semantics

- [ ] Specify a minimal low-level operation set: constants and value movement,
  integer arithmetic, bitwise operations, comparisons, branches, calls,
  returns, memory reads/writes, and unreachable/trap behavior.
- [ ] Specify integer widths, signedness, overflow behavior, shifts, alignment,
  pointer/address representation, and invalid-memory behavior explicitly.
- [ ] Define control-flow and calling semantics independently of any one CPU's
  registers, flags, instruction names, or calling convention.
- [ ] Define how volatile access, MMIO, memory ordering, atomics, CPU features,
  privileged operations, and address spaces are represented. Keep operations
  target-specific when portable semantics cannot express their guarantees.
- [ ] Keep the semantic specification separate from surface syntax and from
  each backend's machine instructions.

#### V3.5.2 Compiler representation and first backend

- [ ] Introduce a versioned, documented Väinölang low-level IR / operation set.
- [ ] Add validation for well-formed control flow, operand types, memory
  operations, and target-specific constraints.
- [ ] Implement an x86-64 backend that lowers the IR to machine code without
  requiring handwritten assembly for ordinary supported operations.
- [ ] Preserve an explicit escape hatch for narrowly scoped target-specific
  instructions and ABI boundaries; do not promise that every CPU operation
  is portable.
- [ ] Add a second-target feasibility spike before claiming that the operation
  model is architecture-independent in practice.

#### V3.5.3 Finnish surface vocabulary and source format

- [ ] Evaluate Finnish command names as the human-facing syntax for the
  low-level operation set (for example: *sano*, *ota*, *pane*, *lisää*,
  *koettele*, *käy*, *palaa*, *seis*). Names are provisional; semantics
  and tests take precedence over metaphor or historical style.
- [ ] Evaluate `.dio` as a Väinölang source-file extension. Treat it as a
  naming proposal until compiler, tooling, formatting, and build integration
  support it.
- [ ] Document the vocabulary and syntax in the language reference. Do not
  make biblical or literary phrasing part of the language's semantics.
- [ ] Keep generated machine code and disassembly available for debugging and
  review, even when source programs no longer contain assembly.

#### V3.5.4 Verification and migration gates

- [ ] Build a conformance suite for every defined operation, including boundary
  values, overflow, alignment, branch behavior, and memory semantics.
- [ ] Compare execution against a reference interpreter or other trusted
  semantic oracle where practical.
- [ ] Test generated code in host tests and QEMU; inspect disassembly and ABI
  behavior for low-level paths.
- [ ] Keep existing assembly implementations as fallbacks until the new path
  passes equivalent tests and review.
- [ ] Only consider using the new operation model for Zinux kernel paths after
  compiler correctness, ABI checks, boot tests, interrupt tests, syscall
  tests, and user-mode transitions have passed.
- [ ] Make any move away from the Zig-compatible language baseline a separate,
  explicit roadmap decision. Do not silently conflate the native operation
  model with the existing Zig fork or its opt-in extensions.

---

## V4 — Maintenance

- Stay on 0.16 base + cherry-pick ledger; full 0.17 rebase only when the
  Zinux `exp/vainolang` branch is green (host tests + smoke + full boot).
- First consumer: Zinux `exp/vainolang` branch; main stays on Zig 0.16
  until the exit gate passes (see Zinux `docs/ROADMAP.md`, Phase 0).
  Status 2026-10-11: branch carries `vaino` v1, copy-fix, `@bitCast`
  audit, dual-config CI and `-Dqemu-args`; QEMU/host exit-gate evidence GREEN
  2026-10-13 (host 321/321 + smoke + full boot on both toolchains x both
  configs, pinned prefix `~/deps/vainolang-pinned/`, see Zinux
  `docs/PHASE0_EVIDENCE.md`); `.zigversion` flip deferred until the prefix
  is CI-published and hardware smoke is re-run.
- Parallel-track decision 2026-11-27 (MUO-first), updated 2026-11-28
  (Kotka-phase, owner): Zinux `main` stays on Zig 0.16
  (`main@0bfea50 Kotka`); the MUO matrix pause is over. Adoption work
  runs in Zinux `exp/p1a-consumer` (dual-toolchain matrix with the
  pinned Väinölang binary, P1a enforcement, per-module M3 flips —
  see V6); the old `exp/vainolang` line is archived (M1/M3a history).
  `main` is untouched (no `.zigversion` change) until the Zinux §6
  exit gate passes. No changes are made to the Zinux repo from this
  repo; Zinux-side steps are recorded in Zinux docs.
- Probe evidence 2026-11-28 (stock zig 0.16.0, no rebuild): 5 P1a
  plain-Zig shapes pass `ast-check` 5/5; `build-obj` green 5/5 on
  `x86_64-freestanding -mcpu x86_64+soft_float -O ReleaseSafe` and
  5/5 on `aarch64-freestanding -O ReleaseSafe` (probes in temp dir,
  not in repo; `export fn` error-union forms lowered to plain `fn`
  for freestanding `start` compatibility). Enforcement errors
  (`moved_from`, borrow-live, escape) still await the stage3 pipe
  in `exp/p1a-toolchain` (branch ready; MUO gate passed at Kotka).
- Toolchain ladder status 2026-11-28 (`exp/p1a-toolchain`, WSL):
  branch created; native clone `~/wbuild/p1a-src` + worktree
  `~/wbuild/p1a-base` at impl-only `3ecb5a87c1` (zero `@divCeil(`
  call sites — verified by script; comments/table-def only).
  Adaptations applied in worktree only (never to be committed):
  `CodeGen.zig` from `34fcf55d43` (graceful wasm, missing
  generated `assembly.zig`), `Legalize.zig` `.int_cast`→`.intcast`,
  `FuncGen.zig` `lowerType(x, .by_value)`→`lowerType(x)` (2 sites
  reverted to `std.math.divCeil` form), `build.zig` max_rss
  8G→10G (scaffolding only). Stage3-A VALIDATED 2026-11-28:
  `~/wbuild/stage3-p1a-base/bin/zig` (3.25 GB Debug+static-LLVM),
  version `0.16.0-dev.16+3ecb5a87c`, `@divCeil`+u128 test green
  (LLVM backend present).   OOM lesson: Debug+static-LLVM stage3
  peaks ~9.5 GB RSS; on the 11 GB box run `-j1`/`-j2` + `nice`
  in a quiet window, never concurrently with Zinux boot-test/QEMU
  work. HEAD build (`exp/p1a-toolchain` @ `93fc6d4`, host=stage3-A)
  running; `build.zig` max_rss bumped to fit the link peak
  (worktree scaffolding only).
- Toolchain validation 2026-11-28 (WSL, `~/wbuild`): stage3-A
  (`0.16.0-dev.16+3ecb5a87c`, 3.25 GB) runs, `zig targets` OK,
  `-fllvm` accepted, `build-obj` green (default + `-fllvm`),
  `@divCeil`+u128 test green. HEAD stage3
  (`~/wbuild/stage3-p1a/bin/zig`, `0.16.0-dev.48+93fc6d4ea`,
  3.19 GB) built with stage3-A host: all 18 M2 checks verified
  by direct compile (3 positives build clean; 15 negatives fail
  with the exact expected `file:line:col` + message), filtered
  `test-cases` suites (`vaara`, `lainaa`, `luovuta`) exit 0, and
  the FULL `test-cases` suite exits 0 (genuineness: empty-output
  runs re-executed with exit-code capture; direct per-file
  compile proves non-vacuous).
- Disk cleanup 2026-11-28 (`~/wbuild` 126 GB → 68 GB, ~58 GB
  reclaimed; Box free 727 GB → 785 GB): removed LLVM build tree
  `llvm-build-zig/` (54 GB; install prefix `llvm21z/` proven by
  two successful stage3 builds), dead prefixes `stage3-a/`,
  `stage3-m2/` (no `bin/zig`), stale caches `cache-a/`,
  `cache-m2/`, stale `vaino*/.zig-cache*` (~4.8 GB).
  Retained: `llvm21z/`, LLVM/zlib/zstd sources, both validated
  compilers, all repos + worktrees incl. uncommitted scaffolding,
  all active per-compiler caches, `apt/` offline payload,
  `llvm21/` sysroot (uncertain purpose), logs/evidence.

---

## V5 — Memory safety: ownership, borrowing, scoped unsafe

> Decided 2026-10-13 (design only — not implemented). Fills `LANGUAGE.md`
> §4.2 (*Memory model*), which now specifies the decided model (M0 spec, 2026-10-13).

### V5.0 Rationale and evidence

Zinux survey 2026-10-13 (consumer tree, `**/*.zig`):

- ~115 `@ptrFromInt`, ~75 `@ptrCast`, ~300 unchecked slices/indexings,
  ~258 `volatile` uses, ~176 memory-touching `asm volatile` sites.
- Ownership is by convention only: PMM owns frames, VMM owns mappings,
  virtio-blk owns DMA rings, snapshot owns copies, heap owns regions —
  but nothing prevents two owners of one frame.
- The only machine-checked boundary is capabilities (`Rights`, grant
  gates). Memory needs the same treatment: the kernel decides, and the
  language makes the decision visible.

Goals (from `LANGUAGE.md` §4.2): explicit allocation and ownership for
kernel memory management, physically contiguous and DMA-safe memory,
page-granular control, no hidden runtime, no implicit allocation.

### V5.1 Decided design

**Keywords are Finnish** (decided 2026-10-13, cf. V3.5.3): the dangerous
block is `vaara`, borrowing is `lainaa` / `lainaa mut`. Finnish first;
no English alias in v1 (aliases multiply the grammar for no safety gain).

**Ownership.** Every memory region (frame, DMA buffer, heap block, page
table) has exactly one owner. Ownership transfers only by an explicit
move (the PMM→VMM→driver chain becomes recorded transfers, not aliases).
Double ownership is a compile error (M2) / lint error (M1).

**Borrowing — pragmatic subset, no lifetime inference in v1** (decided
2026-10-13). `lainaa` borrows read-only (shareable); `lainaa mut`
borrows mutably (exclusive). A borrow must not outlive the owner's
lexical scope; checking is scope-based inside a function, not
Rust-style lifetime inference. Lifetimes spanning functions need an
explicit transfer instead of a borrow.

**Scoped dangerous block.** Raw pointers, direct physical memory,
`volatile`, `asm`, and check bypasses are allowed ONLY inside an
explicit block:

```zig
vaara "syy: HHDM-ikkuna, omistaja: vmm" {
    const tab: [*]PageTableEntry = @ptrFromInt(vmm.physToVirt(pml4));
}
```

Rules:

- Outside a `vaara` block these operations are a compile error (M2) /
  lint error (M1). Greppability is a requirement, not a style wish.
- Every block carries a reason string + owning module.
- All blocks are machine-listed into `VAARA_LEDGER.md` (`BITCAST_AUDIT`
  pattern from the Zinux side).
- The kernel needs ~10 such sites (`physToVirt`, PTE read-modify-write,
  DMA rings, `stac`/`clac` copies, supervisor-table clone). They are not
  banned — they are made visible. Visibility, not prohibition.
- `vaara` never weakens capability checks: a block explains *how* memory
  is touched, capabilities still decide *whether* it may be touched.

**Non-goals for v1:** lifetime inference, banning `unsafe` in the kernel,
per-capability runtime revoke, waiting for std ownership types (the
language carries; libraries follow).

**Capability connection (M4):** a DMA/physical region's owner is its
capability holder; granting a capability is lending (`lainaa`) it.
Revocation ends the loan. This unifies the Zinux capability model with
the language memory model instead of running two authorities.

### V5.2 Implementation phases

- **M0 — Spec.** Write `LANGUAGE.md` §4.2: owner/borrow/`vaara`
  semantics, allowed-operation list, audit rule. Decisions only, no code. DONE 2026-10-13: LANGUAGE.md 4.2 specifies owner/borrow/vaara + capability link + non-goals.
- **M1 — Lint + ledger first** (decided 2026-10-13; 0.16-compatible,
  Zinux side): `vaara` convention on the ~10 current kernel sites,
  `VAARA_LEDGER.md`, lint script listing unmarked dangerous ops → CI gate
  on `exp-vainolang`. Evidence: ledger + host test (block counter) +
  QEMU green on both configs. No compiler change. DONE 2026-10-14 (Zinux
  `faa8166`): V-01..V-10 + `vaara-ok` scopes marked, `tools/vaara_lint.sh`
  green + CI step, `vaara_ledger_test.zig` 2/2 (host 324/324 x2 configs),
  smoke green x2 configs, zero `.bin` drift (comment-only).
- **M2 — Compiler enforcement** (Väinölang repo, V-1 opt-in pattern):
  `vaara {}` syntax, Sema rejects raw ops outside blocks, move +
  lexical borrow checking inside functions. Negative tests: double
  ownership, escaping/mutably-shared borrow, out-of-block raw pointer →
  all compile errors. Record as V-2 in `LANGUAGE.md` + update `AGENTS.md`.
  DONE M2a 2026-10-15 (`exp/vaara`): `vaara "reason" {}` contextual
  syntax (statement + expression positions, no new keyword) + `vaara_block`
  AST/ZIR + `-fvaara-strict` Module flag (per-module, never inherited —
  `std`/deps stay non-strict) + Sema gates (`@ptrFromInt` / `@ptrCast`
  all 3 Zir forms / function `asm`) + `vaara_strict` test-harness key +
  4 test files (1 positive + 3 negative, all green on LLVM stage3
  `0.16.0-dev.30+c9693cbf4`); full `test-cases` suite green, no
  regressions (5 flaky `AccessDenied` cache-lock fails, all green on
  retry). M2a commits: `cb2d2c92` (syntax+gates) + `c9693cbf` (ZonGen /
  print_zir arms) +   `a20dca9f` (all ptrCast forms, no-inherit,
  statement syntax, column fix). Move/borrow checking follows in M2b.
  **Decided 2026-10-15 (plan A):** before M2b, a bounded consumer smoke
  on Zinux `exp/vainolang` with this stage3 (flag off everywhere =
  V4 regression proof, plus one strict-*compile* probe of a single
  kernel module, no boot). Rationale: M2a touched the whole frontend
  pipeline; M2b (Sema dataflow) must build on a consumer-validated
  base so breakage sources stay   isolated. No kernel migration (M3),
  no `.zigversion` flip, no CI changes in this step.
  **DONE 2026-10-15:** green (Zinux `docs/PHASE0_EVIDENCE.md` §2026-10-15:
  host EXIT 0 ×2, kernel builds + aarch64-verify PASS, QEMU 4/4, strict
  probe exact at `libs/vaino.zig:118,124`). M2b cleared to proceed.
  **M2b-i DONE 2026-10-16** (`exp/vaara`): lexical borrow checking —
  `lainaa x` / `lainaa mut x` (contextual, no keyword) lower exactly
  like `&x`; AstGen enforces exclusivity, no-escape (return/global),
  no-reassign-while-borrowed, const/nonlocal/comptime guards. 1 positive
  + 6 negative tests green; vaara tests + full `test-cases` green, no
   regressions. Notable: `Zir.Inst.Tag` (`enum(u8)`) is FULL — no new
   ZIR tags possible; borrow/move lower to existing constructs.
   M2b-ii next: explicit move (`luovuta`) + use-after-move/double-move.
   **M2b-ii DONE 2026-10-16** (`exp/vaara`): `luovuta x` (contextual)
   marks moved-from; later uses, double moves and moves-while-borrowed
   are errors; plain `=` reinitializes; `return luovuta x` transfers.
   Identity lowering, no ZIR tags. 1 positive + 5 negative tests green;
   lainaa + vaara + full `test-cases` green, no regressions.
    M2 COMPLETE: vaara gates (M2a) + borrow checking (M2b-i) + move
    checking (M2b-ii).
    **MERGED to `main` 2026-10-16:** docs-first close-out —
    `LANGUAGE.md` §4.2 + §7 V-2 updated to M2-complete, `AGENTS.md`
    created (V-2 semantics + M2 pitfalls: Zir-tag-full, rebuild
    economics, cache hygiene, vacuous-pass probe), all 18 M2 tests
    re-verified green on LLVM stage3 `0.16.0-dev.36` (`stage3-luovuta/`:
    3 positives compile, 15 negatives error as specified).
    Next: plan-B consumer smoke of the borrow/move toolchain, then
    M3 kernel migration.
    **Plan-B DONE 2026-10-16** (Zinux `exp/vainolang`, stage3-luovuta
    dev.36 = this `main`: host 324/324 ×2, kernel builds + aarch64-verify
    PASS, QEMU 4/4, strict probe = A5's 2 errors, vaara-lint OK;
    one script-caused red (shared test-disk state pollution, green on
    fresh disk — not a toolchain regression). Evidence: Zinux
    `docs/PHASE0_EVIDENCE.md` §2026-10-16. M3 cleared to proceed.
    **M3a DONE 2026-10-16** (consumer `exp/vainolang`): PMM `Frame`
    ownership prep, 0.16-compatible (no new syntax — stock rejects it at
    parse, so the toolchain flip stays explicit). Dual-green preserved:
    stock host 324/324 ×2 + QEMU 4/4, stage3 host 324/324 ×2 + build +
    smoke. Seams typed for mechanical `luovuta` at the flip. Next:
    paging/VMM prep, then flip decision (M3b).
    **M3b-prep DONE 2026-10-16**: paging/VMM transfer roles + `cpu-reg`
    markers as comments (no syntax, no signature changes); stock QEMU 4/4
    + vaara-lint, stage3 host/build/smoke. Flip map (seams + V-blocks)
    recorded. Remaining: the WHEN of the branch toolchain flip (branch CI
    has no M2 binary yet).
- **M3 — Kernel migration**, one module at a time, QEMU green at every
  step: PMM → paging/VMM → heap → virtio-blk → snapshot/ELF loader.
  Assembly fallbacks stay (V3 principle).
- **M4 — DMA/physical ownership** tied to capabilities (grant = lend).

### V5.3 Acceptance evidence

- [x] `LANGUAGE.md` §4.2 specifies the model (M0, 2026-10-13).
- [x] `AGENTS.md` created 2026-10-16 (V-2 enforcement semantics +
  M2 working rules: Zir-tag-full, rebuild economics, cache hygiene,
  vacuous-pass probe; source-of-truth order matches `LANGUAGE.md`).
- [x] `VAARA_LEDGER.md` lists every kernel `vaara` block with reason (M1, 2026-10-13: V-01..V-10 + ok-scopes, Zinux `exp/vainolang`).
- [x] Lint gate green in CI; host tests count blocks (M1, 2026-10-13: `tools/vaara_lint.sh` in `exp-vainolang.yml`, `vaara_ledger_test.zig` 2/2, host 324/324 both configs).
- [x] Negative compile tests for each forbidden pattern (M2a, 2026-10-15:
  `@ptrFromInt` / `@ptrCast` / function `asm` outside `vaara` → compile
  errors; `vaara_block_ok` positive case green).
- [ ] QEMU full boot green (x86_64 + ARM64) after each kernel migration step.
- [ ] No `**`-style silent semantic drift: the model is 0.16-compatible
  until an explicit migration decision (V4 rule).

---

## V6 — Adoption: getting the language into use (Kotka-phase)

> Decided 2026-11-28 (owner): the MUO suspension is lifted for branch
> work. Zinux `main` stays on Zig 0.16. All adoption work runs in
> Zinux `exp/p1a-consumer` (tracking `main@0bfea50 Kotka`, verified:
> committed tree identical to `main`, only test-generated `.bin`
> drift in the worktree). No `.zigversion` flip on `main` until the
> Zinux §6 exit gate passes.

### V6.1 Publish the native toolchain (unblocks everything)

- Publish the HEAD stage3 (`0.16.0-dev.48+93fc6d4ea`, built with the
  stage3-A host, full `test-cases` green): binary + sha256 +
  provenance (recipe, LLVM prefix, evidence pointer). DONE 2026-11-28
  as the P1a-enforcing `stage3-p1` prefix: GitHub release
  `stage3-p1-0.16.0-dev.48-93fc6d4ea` in `unsafezig/Vainolang`
  (prerelease; tarball sha256 recorded in Zinux `docs/VAINOLANG_PIN.md`;
  repo currently private, fetch needs a token).
- P1b follow-up (DONE 2026-12-01): stage3-p1b `0.16.0-dev.56+cf2cbe4ba`
  (Vainolang `main@dd43856`, P1b merged): GitHub release
  `stage3-p1b-0.16.0-dev.56-cf2cbe4ba` in `unsafezig/Vainolang`
  (prerelease; tarball sha256
  `5502fb5e979d7beb779edd8fc16f78864826ffb37bd95f6cf5ea105da316b6`
  recorded in Zinux `docs/VAINOLANG_PIN.md`; fresh-download verified
  2026-12-01: version + `verify_pin.sh` PIN OK).
- Wire it into the branch dual-toolchain matrix (stock 0.16 vs pinned
  Väinölang) for `exp/p1a-consumer` CI.
- Done when: branch CI runs both toolchains reproducibly from the pin.
  (Closes the 2026-10-26 "paused at pin/publish" status: the Windows-exe
  / Wine / WSL-bootstrap failures are history — the native artifact
  exists since 2026-11-28.)

### V6.2 Close the P1a readiness gate (Vision §13)

- Verify: 5 P1a sketches internally consistent, M2 limits restated as
  enforced-vs-designed, no new syntax/tags implied, test names reserved.
- Then open P1a enforcement in `exp/p1a-toolchain`; publishable when
  the 5 cases are green on the validated stage3 + full `test-cases`
  with no regressions.

### V6.3 M3b flip — PMM first (flip map)

- Mechanical `luovuta` transfer at the M3a seams, paging/VMM roles and
  `cpu-reg` markers per the recorded flip map.
- Per-module rule (record before the first flip): a flipped module
  builds with Väinölang only (stock 0.16 rejects the syntax at parse);
  unflipped modules stay dual-green. QEMU green after every step.
- Done when: PMM flipped, host + kernel-build + QEMU green, no regressions.

### V6.4 Module order

PMM → paging/VMM → heap → virtio-blk → snapshot/ELF loader.
One module at a time; red stops the line.

### V6.5 P1a implementation + M4 + P1b

- P1a: implement the 5 locked cases, publish when green.
- P1b: disjoint field chains, field-`=` clearing, index/slice hard
  overlap, field-assign-borrowed/moved (DONE 2026-11-30 on
  `exp/p1b-disjoint`: stage3-p1b `0.16.0-dev.56+cf2cbe4`, 30/30 direct
  checks with empirical columns + full `test-cases` green + consumer
  dual-test and full QEMU gate green on Zinux `exp/p1a-consumer`).
- M4: DMA/physical ownership tied to capabilities (grant = lend);
  needs hardware/IOMMU procedures, not just the checker.
- L2: disjoint field-chain soundness (DONE 2026-12-10 on
  `exp/l2-disjoint`, merged to `main`): `lainaaChainsOverlap`
  compares field NAMES; 3 new locking negatives with empirical
  columns; `LANGUAGE.md` V-3 row corrected to per-chain mechanism;
  full `test-cases` green on stage3-l2; consumer QEMU proof green
  (Zinux report `docs/handovers/to-vainolang-agent-l2-s1-reply.md`,
  inert — 0 partial-move sites in Zinux).
- S1 library: `Secret(T)`/`Public(T)` prototype (DONE 2026-12-10,
  `lib/vaino/secret.zig` + `lib/vaino/README.md`, dual-green stock
  0.16 + stage3-l2; adopted byte-for-byte by Zinux
  `kernel/crypto/secret.zig` + `Grant.psk` minimal adoption,
  QEMU-verified). Sema markers + S2 remain (Phase VIII).
- stage3-l2 published 2026-12-10: GitHub prerelease
  `stage3-l2-0.16.0-dev.62-4d4f21fab` in `unsafezig/Vainolang`
  (tarball + binary SHA256 recorded in Zinux `docs/VAINOLANG_PIN.md`;
  repo now public, fetch needs no token).

### V6.6 Exit gate (unchanged, Zinux §6)

Host + smoke + full boot on **both** toolchains, `REAL_HARDWARE.md`
without unexplained regression → `main` flips `.zigversion` to
Väinölang and Phase A continues on the new toolchain.

### V6.7 Status

- [ ] Suspension lifted in Zinux docs (§6 new status row, branch rename
  `exp/vainolang` → `exp/p1a-consumer`)
- [x] HEAD stage3 published + pinned in branch CI (V6.1)
- [x] P1a readiness gate closed (V6.2)
- [x] PMM flipped, host + build + QEMU green (V6.3)
- [x] paging/VMM, heap, virtio-blk, snapshot/ELF flipped in order (V6.4)
- [x] P1a 5/5 green, published (V6.5)
- [x] P1b 4+2 green, validated on stage3-p1b (V6.5, 2026-11-30)
- [x] P1b published as prerelease (V6.1 follow-up, 2026-12-01)
- [x] M4 specified + tested (V6.5)
- [x] L2 merged; stage3-l2 published + consumer-QEMU green (2026-12-10)
- [x] S1 library landed + adopted by Zinux (2026-12-10; Sema markers next)
- [x] S1 markers + S2 `@registerZeroizer` enforced on `exp/s1-markers`, stage3-s1s2 built + validated (2026-12-14; V-4; main merge + Zinux handover pending owner decision)
- [ ] Exit gate → `.zigversion` flip on `main` (V6.6)

## M2a — complete 2026-10-15 (`exp/vaara`: `cb2d2c92` + `c9693cbf` + `a20dca9f`)

> Validated on LLVM stage3 `0.16.0-dev.30+c9693cbf4`
> (`~/deps/stage3-vaara/`, pinned prefix untouched). Work branch `exp/vaara`
> (committed, not yet merged). Zinux side clean (`exp/vainolang@faa8166`,
> V5 M1 complete).

### Validation evidence

- `stage3-vaara build test-cases -Dtest-filter=vaara`: all 4 vaara tests
  green (1 positive `vaara_block_ok` incl. `@ptrFromInt` in-block on LLVM
  backend; 3 negative `@ptrFromInt`/`@ptrCast`/`asm` outside-block errors).
- Full `build test-cases` (flag off globally; vaara tests opt in per
  case): 3019/3434 steps green, 405 skipped (cross-target/environment),
  5 failed → all 5 are flaky `AccessDenied` local-cache renames on
  `-fno-llvm` cross tests, each green on retry. No M2a regressions.
- Fixes found during validation (all in `a20dca9f`): `@ptrCast` needed
  gates in all 3 Zir forms (`ptr_cast` + `ptr_cast_full` +
  `ptr_cast_no_dest` — `@ptrCast(@alignCast(p))` lowers to an extended
  form); `vaara_strict` must never inherit parent→child (or `std` fails
  under any strict root — gradual M3 migration requires strict roots
  with non-strict deps); `vaara` block accepted as a statement via
  `parseLabeledStatement` (bare blocks take that path, not the
  expression-statement path — the `;` error); predicted `@`-token
  columns corrected against actuals (`:2:22`).

### Corrected stage3 recipe (D: paths; `-Dstatic-llvm=true` REQUIRED)

```text
# Without -Dstatic-llvm the prefix builds WITHOUT LLVM (58 MB, have_llvm=false)
# and everything silently falls back to the x86_64 backend (u128/f128 gaps).
# With the flag the prefix matches pinned's profile (~225 MB, static LLVM).
$p build --zig-lib-dir <repo>/lib -p ~/deps/stage3-vaara \
  -Dstatic-llvm=true \
  --search-prefix ~/deps/llvm21src --search-prefix ~/deps/zlib \
  --search-prefix ~/deps/zstd \
  --global-cache-dir ~/deps/cache-vaara/global --cache-dir .zig-cache-vaara
# Validate: stage3-vaara build test-cases -Dtest-filter=vaara
#    (+ full test-cases with flag OFF as regression proof).
```

### Pitfalls recorded (do not re-learn)

- A no-LLVM stage3 is treacherous, not merely slower: `zig run`/`build`
  silently use the x86_64 backend, whose `u128` high-bit ops (`printInt`
  of values with bit ≥64 set) and `f128` formatting misbehave
  (`integer overflow` panic / garbage). This exactly mimicked a
  compiler miscompile (deterministic, backend-independent-looking) and
  cost a full bisection (build.zig → `b.dependency` → standalone →
  `dependency_options` → `{x}` of `comptime_float`) before the 58 MB
  binary size gave it away. **Always sanity-check prefix size
  (~225 MB) and `-fllvm` after building a stage3.**
- Stale test caches poison across working-tree compiler changes: the
  version string comes from `git describe`, so uncommitted Sema/Parse
  changes do NOT change cache digests. After any compiler-side change,
  nuke `.zig-cache-vaara` + `cache-vaara` before trusting test results
  (a pre-fix parse error survived as a cache hit and masked the fix).
  Bit again in M2b-i: same-version rebuilds need the same nuke.
- Silent `EXIT:0` can be vacuous: a `-Dtest-filter` matching nothing
  also exits 0 silently. Verify genuine execution with a
  broken-expectation probe (temporarily wrong column → must fail).
- `Zir.Inst.Tag` is `enum(u8)` and FULL (256) — no new ZIR tags, ever.
  New syntax must lower to existing constructs (`lainaa` ≡ `&x`,
  `luovuta` ≡ identity). Sema needs nothing; checking lives in AstGen.
- `AutoHashMapUnmanaged.getOrPut` leaves the value UNINITIALIZED on
  first insert: always `if (!gop.found_existing) gop.value_ptr.* = ...`.
  Reading it first segfaults (garbage address like `0xffffffffffffffff`)
  — this crashed the M2b-i compiler itself, with a perfect stack trace
  pointing at the loop.
- `failNode` takes a Node, `failTok` a Token — the compiler rejects
  mixing them; point errors at identifier tokens (not assign nodes)
  for accurate columns. `HashMapUnmanaged` has `remove`, not
  `swapRemove`, in 0.16. `break` / `orelse break` work only in loops —
  restructure switch-case blocks instead.
- Contextual keywords need a collision survey first: check the exact
  spelling AND adjacent-token shapes in both repos. Precedents that
  constrained M2b: `mut` is a real variable name (gringots
  `frame.zig`), so `lainaa mut x` needs 3-token lookahead; parens must
  keep meaning calls (`lainaa(x)`); non-ASCII (`siirrä`) does not lex
  as an identifier at all.
- Test-column predictions: verify empirically, always. (M2a `:2:22`
  lesson; M2b predictions held except error sites pointing at `=`
  instead of the variable — fixed by targeting the identifier token.)
- Rebuild economics: any `Sema.zig`/`AstGen.zig` edit recompiles the
  world plus a static-LLVM relink (~15–40 min per cycle). Batch fixes
  per cycle; use `ast-check`/`build-obj` probes for fast iteration
  before full builds.
- `git` on this repo is slow (worktree scan); prefer
  `git --no-optional-locks <cmd> | Select-Object -First N` over pager
  pipes, and `Select-String` over `grep` in PowerShell 5.1.
- Absolute paths that broke in the C: → D: move: `tools/pinned_qemu_gate.sh`,
  Zinux `docs/PHASE0_EVIDENCE.md`, prefix `PROVENANCE.md` (`/mnt/c/...`,
  `C:/Users/gigli/...` literals); `build-debug/` + `build-divceil/`
  `CMakeCache.txt` (reconfigure or drop); WSL `/mnt/c/` → `/mnt/d/`.

### Disk model going forward

- One active compiler build dir per need (`build-debug` = 0.16 baseline
  fallback; fresh `stage3-*` prefix per take, delete after validation).
- Caches are disposable: per-compiler `--global-cache-dir`/`--cache-dir`
  (never share — ZIR tag poisoning), delete with the prefix.
- Keep: `vainolang-pinned/` + `PROVENANCE.md` (reproducible toolchain),
  `llvm21src`/`zlib`/`zstd` (rebuild takes hours), one `stage3-*` winner
  at a time. Drop: `build-divceil/` ladder intermediates,
  `divceil-impl/build-impl/` once its binary is archived, `*.log` files
  in `~/deps` after their evidence lands in the ledger.

---

## References

- Upstream release notes: <https://ziglang.org/download/0.17.0/release-notes.html>
- Consumer roadmap: `../Zinux/docs/ROADMAP.md` (Phase 0)
- Sync ledger: `docs/VAINOLANG_SYNC.md` (done in V0)