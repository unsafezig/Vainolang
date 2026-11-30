# AGENTS.md

> **READ THIS FILE BEFORE MODIFYING THE COMPILER OR LANGUAGE.**

This repo is Väinölang itself (the language + compiler fork). The consumer
(Zinux kernel) lives in the sibling repo and validates our changes.

## 1. Project identity

Väinölang is a Zig-compatible language fork becoming an independent
systems language. Base: Zig 0.16 + selective 0.17 cherry-picks (ledger in
`docs/VAINOLANG_SYNC.md`) + small opt-in Väinö extensions.

> Zig is the starting point. Väinölang is the destination.

A difference from Zig is not automatically a bug. Check `LANGUAGE.md` §7
before "fixing" one.

## 2. Source of truth order

1. Current compiler implementation
2. `LANGUAGE.md`
3. Tests (`test/cases/`)
4. This file (`AGENTS.md`)
5. `README.md`
6. Zig 0.16 documentation / knowledge

## 3. Current divergences (agent-visible behavior)

- **V-1** (`vaino` module): consumer-side only (`libs/vaino.zig` in Zinux).
  Nothing to do in this repo.
- **A-1** (`@divCeil` from 0.17): merged to `main`. Purely additive.
- **V-2** (memory model, M2 — ENFORCED, always consider it):
  - `vaara "reason" {}` — scoped dangerous block. Gated by
    `-fvaara-strict`, **per-module, never inherited by dependencies**
    (`std` must keep building under a strict root).
  - `lainaa x` / `lainaa mut x` — borrow. **Always on**, triggered by the
    syntax itself, no flag. Lowers exactly like `&x`.
  - `luovuta x` — explicit move. **Always on**, identity lowering.
  - **V-3** (P1a error paths + P1b disjoint/index/slice — ENFORCED on `main`):
    `try` / `return error` with a live `mut` borrow is an error;
    `luovuta a.x` marks chain `a.x` (P1b disjoint: `a.y` stays usable,
    field-`=` clears one chain, parent-`=` clears all); indexed write or
    field assign under a live borrow is an error (no `vaara` waiver for
    index overlap). Same constraints as M2
    (existing nodes, contextual spellings, empirical columns).
  - All three are **contextual, not keywords**: `lainaa(x)` is still a
    call, `lainaa;` still a variable. Any new contextual shape needs a
    collision survey of the exact spelling in BOTH repos first
    (`mut` is a real variable name in the consumer).
  - All three are rejected in ZON and rendered by `zig fmt`.
  - Negative tests live in `test/cases/compile_errors/` with exact
    `file:line:col` expectations.

## 4. Hard constraints (learned the expensive way — do not re-learn)

- **`Zir.Inst.Tag` (`enum(u8)`) is FULL (256). No new ZIR tags, ever.**
  New syntax must lower to existing constructs. Checking lives in
  AstGen/Sema on existing nodes.
- **Rebuild economics:** any `Sema.zig`/`AstGen.zig` edit recompiles the
  world + static-LLVM relink (~15–40 min). Batch fixes per cycle; use
  `ast-check` / `build-obj` probes for fast iteration first.
- **Stage3 recipe:** `-Dstatic-llvm=true` is REQUIRED. Without it the
  prefix builds without LLVM (~58 MB vs ~225 MB) and everything silently
  falls back to the x86_64 backend (`u128`/`f128` misbehave exactly like
  a miscompile). Always sanity-check prefix size and `-fllvm`.
  `lib/` changes compile into the new binary from the HOST prefix lib,
  not the tree — pass `--zig-lib-dir <repo>/lib` AND use a host whose
  prefix lib already carries the change (see `stage3-p1a-dev`, never the
  pinned prefix); `src/` changes always come from the tree.
- **Cache hygiene:** the version string comes from `git describe`, so
  uncommitted compiler changes do NOT change cache digests. After any
  compiler-side change, nuke the test caches before trusting results.
  Never share `--global-cache-dir`/`--cache-dir` between compilers.
- **Vacuous-pass probe:** `-Dtest-filter` matching nothing exits 0
  silently. After a green filtered run, prove genuineness (wrong-column
  probe must fail, or compile each test file directly: positives must
  build, negatives must error with the expected message).
- **Test columns:** never predict error columns by reasoning — verify
  empirically. Point errors at identifier tokens for stable columns.
- **PowerShell 5.1 here:** no `&&`; use `; if ($?) { }`. No
  `Select-Object -First` on build output for verification (full output
  is captured to file). `git` is slow on this repo — prefer
  `git --no-optional-locks` and narrow queries.

## 5. Workflow rules

- Cherry-picks: every upstream 0.17 series gets a ledger row in
  `docs/VAINOLANG_SYNC.md` (take / defer / reject + reason + validation)
  BEFORE merge. Taken only after tests pass and consumer impact is
  recorded — never because it "applies cleanly".
- Language changes follow: implementation → tests → `LANGUAGE.md` →
  this file (if agent assumptions changed). Never silently introduce
  new semantics. Every intentional divergence gets a `V-N` row in
  `LANGUAGE.md` §7.
- Consumer validation: compiler takes that touch the frontend pipeline
  get a consumer smoke on Zinux `exp/p1a-consumer` (flag off = regression
  proof) before the next compiler phase builds on top.
- Disk: one active build dir per need, disposable per-compiler caches,
  keep `vainolang-pinned/` + LLVM/zlib/zstd sources, drop ladder
  intermediates after evidence lands in the ledger.

- Before large LLVM or compiler builds, check available disk space.
- If available space is insufficient or uncertain, stop and report
  the situation before starting the build.

### Build Artifact and Disk Hygiene

- Preserve the existing build pipeline, build commands, directory
  structure, and toolchain configuration. Do not restructure or
  reconfigure builds solely for disk-space optimization.
- Before starting a new build cycle, inspect existing build
  directories, caches, and intermediate artifacts.
- Keep only one active build directory per build configuration
  unless parallel builds are explicitly required.
- After a build and its required validation have completed:
  - Preserve the final compiler prefix and required installed tools.
  - Preserve source repositories and pinned dependencies.
  - Preserve logs, test results, and evidence required for debugging,
    regression analysis, or the sync ledger.
  - Remove obsolete build outputs, temporary files, and superseded
    intermediate artifacts.
- Never delete an active build directory or artifacts needed by a
  running build, test, or validation process.
- Never delete source repositories, pinned toolchains, dependency
  sources, uncommitted user work, or untracked files whose purpose
  is uncertain.
- Compiler caches must remain isolated per compiler version/build.
  Never share cache directories between different compilers.
- When compiler-side changes invalidate test caches, remove the
  relevant caches only after the required validation evidence has
  been captured.
- Before deleting artifacts, identify the exact paths and verify
  that they are disposable. If ownership or purpose is uncertain,
  preserve them and ask before deletion.
- Do not use broad or unrestricted recursive deletion commands.
  Cleanup must target known build and cache directories only.
- At the end of each build cycle, report:
  - What was built and validated.
  - What was cleaned up.
  - Approximate disk space reclaimed, when measurable.
  - Remaining significant build directories and caches.


## 6. Core principle

Compatibility is transitional; independence is the goal. Do not hide the
machine. Every divergence must be explicit, tested, and documented.
