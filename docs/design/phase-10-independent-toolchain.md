# Phase X — Independent Compiler and Toolchain

> Grand vision §Phase X · Status: **research** · Scope: **Core direction**

## 1. Purpose & scope

Gradually replace Zig-specific compiler and development infrastructure with
Väinölang-owned components: a native frontend, language-owned IR where
justified, a deliberately chosen backend strategy, incremental self-hosting,
and a native build/link model. The language must own its semantics and frontend
even if codegen stays delegated.

## 2. Current state

- The compiler is Zig's (0.16 base + selective 0.17 cherry-picks, tracked in
  `docs/VAINOLANG_SYNC.md`). Frontend, Sema, ZIR/AIR, codegen, and the build
  system are all inherited Zig machinery.
- Hard constraint already internalised: `Zir.Inst.Tag` is a full `enum(u8)`;
  all Väinölang syntax lowers to existing constructs. This is a *Zig-arch*
  constraint that will disappear only when the frontend is owned.
- Build-system takes are blocked on the 0.17 maker/configurer split (sync
  ledger); backend is LLVM via `-Dstatic-llvm=true`.
- `Vainolang_Language_Vision.md` §11 (modules/ABI/toolchain independence) and
  §13 Priority 7 already sketch the direction.

## 3. Zinux requirements

Zinux currently *needs* the Zig build system (its ~1000-line `build.zig`) and
LLVM. The consumer does **not** ask for an independent toolchain yet — it asks
that language changes stay source-compatible and that the toolchain remains
reproducible (the `VAINOLANG_PIN.md` pin). Toolchain independence is therefore
a *long-horizon* phase, driven by Väinölang's own identity goals, not consumer
pull.

## 4. Problem definition

As the language diverges, the frontend increasingly fights the inherited Zig
architecture (contextual keywords shoe-horned into Zig's grammar, checks
crammed into AstGen/Sema on Zig nodes, no room in ZIR). At some point the cost
of the inherited frontend exceeds the cost of owning it. This phase defines
*when* and *how* that transition happens — incrementally, without a rewrite.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Full compiler rewrite now | **Reject.** Grand vision §2.2: replace only when a native solution provides a meaningful benefit; a rewrite now would break the reproducible consumer path. |
| Permanent LLVM-only backend | **Adopt** as the default until a concrete requirement says otherwise (grand vision §Phase X backend strategy). |
| Independent machine-code backend | **Defer** — no concrete requirement yet. |
| Väinölang-written frontend emitting Zig's IR | **Adopt** as the key intermediate milestone (grand vision §Phase X). |

## 6. Proposed architecture

**T1 — Own the frontend, keep the backend.** The decisive milestone is a
Väinölang-written frontend (parser + Sema) that emits a compatible intermediate
representation consumed by an existing backend (LLVM). This separates *language
ownership* from *codegen delegation*. It is the point where `Zir.Inst.Tag`'s
full-`enum(u8)` limit ceases to bind.

**T2 — Language-owned IR.** Only where the frontend needs semantics that Zig's
IR cannot express (ownership, capability, hardware types). Reuse, don't
reinvent; introduce owned IR nodes *only* when a phase (02–09) is blocked.

**T3 — Backend strategy.** LLVM remains the codegen component for the
foreseeable future. An independent backend is considered only when a concrete
technical requirement (e.g. a target LLVM serves poorly, or license/build
weight) justifies it.

**T4 — Self-hosting.** Incremental; the transition must preserve reproducible
builds and a bootstrap path. No schedule; a Väinölang-written frontend is a
precondition.

**T5 — Native build/link.** Väinölang-owned build descriptions, cross-
compilation, linker integration, ELF support, kernel-image generation,
reproducible builds, dependency management. This waits on the maker/configurer
split decision (sync ledger) and on T1.

## 7. Safety implications

The transition itself is a safety *risk* if it breaks the reproducible
consumer path. The rule (grand vision §4.2 / §10) is that Zinux `main` must
never depend on an unfinished toolchain — self-hosting work stays isolated
until it can produce a byte-compatible bootstrap.

## 8. Performance implications

No runtime impact (it's the toolchain). Build-time/disk implications are the
real cost (see AGENTS.md §4 rebuild economics); self-hosting changes them
substantially and must be measured.

## 9. Compiler complexity

This is *the* large-effort phase. It is explicitly research-scoped: each T-step
is gated on a concrete need, and none is authorised by this document alone
(grand vision §7). The `Zir.Inst.Tag` constraint is a *current* constraint, not
a permanent design rule — it is lifted only by T1, not before.

## 10. Migration strategy

1. Continue the cherry-pick ledger until the frontend is owned (the ledger
   *is* the migration mechanism during the Zig era).
2. Spike a Väinölang-written frontend on a narrow slice (one language area)
   before committing to T1.
3. Validate byte-compatibility of the bootstrap path before any consumer switch.
4. Each T-step records its own gate; no phase builds on an unfinished one.

## 11. Validation requirements

- Reproducible bootstrap: build the compiler from source twice, byte-identical.
- A self-hosted frontend passes the full `test/cases` suite (the existing
  oracle).
- Consumer smoke: Zinux builds + boots on the new toolchain with zero
  regressions (the §6 exit-gate pattern, re-run).

## 12. Abandon/defer conditions

- Abandon an independent backend unless a concrete requirement appears.
- Defer self-hosting indefinitely if the inherited Zig frontend keeps serving
  (grand vision §2.2: no premature independence).
- Any step that breaks the reproducible consumer path is reverted.

## 13. Decision ledger

- **Accepted:** own semantics and frontend; LLVM as default backend; no full
  rewrite; incremental self-hosting; no premature independence.
- **Proposed:** Väinölang-written frontend → compatible IR (T1); language-owned
  IR only when blocked (T2); native build/link (T5).
- **Open:** the exact IR boundary; whether T1 emits Zig AIR or a fresh owned IR
  from the start.
- **Deferred:** independent machine-code backend; full self-hosting schedule.
