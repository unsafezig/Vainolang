# Väinölang Design Documents

This directory holds the operational design documents that break the
grand vision ([`vainölang_grand_vision.md`](../vainölang_grand_vision.md))
into implementable pieces. The grand vision states the *destination*; these
documents state the *path* — current state, consumer requirements, proposed
architecture, migration and validation for each major language area.

## Relationship to the rest of the repo

```text
vainölang_grand_vision.md   →  what & why (12 phases, cross-cutting principles)
docs/design/*.md            →  how (this directory, one doc per phase)
LANGUAGE.md                 →  enforced + designed semantics (source of truth #2)
ROADMAP.md (V0–V6)          →  near-term execution pipeline (cherry-picks, M2/M3/M4, P1a/P1b)
docs/VAINOLANG_SYNC.md      →  upstream cherry-pick ledger
Zinux/docs/*                →  consumer requirements (ROADMAP.md, QUANTUM_SECURITY.md, DMA_OWNERSHIP.md, HW_CAP_PROTOCOL.md)
```

A design doc is **not** an implementation contract (grand vision §7). It is
the record of analysis that authorizes — or refuses to authorize — a specific
implementation step. A roadmap entry does not automatically authorize code.

## Documents

| # | Document | Grand vision | Status |
|---|---|---|---|
| I | [phase-01-language-foundations.md](phase-01-language-foundations.md) | §Phase I | active |
| II | [phase-02-ownership-memory-safety.md](phase-02-ownership-memory-safety.md) | §Phase II | active (core implemented) |
| III | [phase-03-numerical-semantics.md](phase-03-numerical-semantics.md) | §Phase III | designed |
| IV | [phase-04-memory-capability.md](phase-04-memory-capability.md) | §Phase IV | designed |
| V | [phase-05-dma-hardware-ownership.md](phase-05-dma-hardware-ownership.md) | §Phase V | active |
| VI | [phase-06-native-hardware-driver.md](phase-06-native-hardware-driver.md) | §Phase VI | designed |
| VII | [phase-07-concurrency.md](phase-07-concurrency.md) | §Phase VII | designed |
| VIII | [phase-08-secrets-cryptography.md](phase-08-secrets-cryptography.md) | §Phase VIII | active (consumer pull) |
| IX | [phase-09-verification.md](phase-09-verification.md) | §Phase IX | designed |
| X | [phase-10-independent-toolchain.md](phase-10-independent-toolchain.md) | §Phase X | research |
| XI | [phase-11-language-core-ecosystem.md](phase-11-language-core-ecosystem.md) | §Phase XI | research |
| XII | [phase-12-complete-os-support.md](phase-12-complete-os-support.md) | §Phase XII | research |

## Status vocabulary

| Status | Meaning |
|---|---|
| `active` | A concrete Zinux requirement or an in-flight compiler phase is pulling on this area right now. |
| `active (core implemented)` | Enforced semantics already exist on `main`; further work is incremental. |
| `active (consumer pull)` | The consumer (Zinux) has published a dependency on this area (e.g. `Secret<T>` in Phase Q Step 6). |
| `designed` | A committed architecture exists, but implementation waits on a consumer requirement. |
| `research` | Investigated without an implementation commitment (grand vision §4.4). |

## Shared decision-framework template

Every design doc answers the same eleven questions mandated by grand vision §7,
and keeps a four-way decision ledger. Sections are:

1. **Purpose & scope** — which phase, which boundary.
2. **Current state** — implementation + honest limitations (source of truth: the compiler).
3. **Zinux requirements** — the consumer pull, with file references.
4. **Problem definition** — what is actually broken or missing.
5. **Alternatives considered** — and why each was rejected or deferred.
6. **Proposed architecture** — the design, tied to existing compiler constructs.
7. **Safety implications** — what is checked, what is convention, what is unchecked.
8. **Performance implications** — compile-time guarantees vs. runtime cost.
9. **Compiler complexity** — Zir/rebuild constraints (see AGENTS.md §4).
10. **Migration strategy** — how the consumer moves without regressions.
11. **Validation requirements** — positive + negative tests, consumer matrix.
12. **Abandon/defer conditions** — when the proposal should be dropped or paused.
13. **Decision ledger** — the four buckets below.

The four decision buckets (grand vision §7):

- **Accepted decisions** — implemented or committed; recorded in `LANGUAGE.md` §7 with a `V-N`/`A-N` row.
- **Proposed designs** — specified, not yet implemented.
- **Open research questions** — no committed design.
- **Deferred functionality** — deliberately out of scope, with the reason.

## Hard constraints that every doc inherits

These come from [`AGENTS.md`](../../AGENTS.md) §4 and are non-negotiable across
every design in this directory:

- **No new ZIR tags, ever (going forward).** `Zir.Inst.Tag`
  (`lib/std/zig/Zir.zig`) is `enum(u8)` and **full (256)**. The single
  Väinölang ZIR tag, `vaara_block`, was added at M2a *before* the space was
  exhausted — it is the last slot, and it lowers "same shape and codegen as
  `block`" (payload `Block`, `pl_node`). Everything after M2a (`lainaa`,
  `luovuta`, P1a, P1b) lowers to **existing** constructs: `lainaa` ≡ address-of
  (`validate_ref_ty` + `.ref` rl, no ZIR marker), `luovuta` ≡ identity. New
  syntax therefore **must** reuse existing tags; checking lives in AstGen/Sema
  on existing nodes. (The constraint disappears only when the frontend is
  owned — phase-10 T1.)
- **Contextual keywords only, Finnish-native, no English aliases in v1.** Any
  new contextual shape requires a collision survey of the exact spelling in
  *both* repos (`mut` is a real variable name in Zinux).
- **`vaara` is per-module (`-fvaara-strict`), never inherited by dependencies.**
  `std` must keep building under a strict root.
- **Rebuild economics.** A `Sema.zig`/`AstGen.zig` edit recompiles the world +
  static-LLVM relink (~15–40 min). Design for batched changes; probe with
  `ast-check`/`build-obj` first.
- **Every divergence = implementation → tests → `LANGUAGE.md` → `AGENTS.md`**
  (if agent assumptions changed), then consumer validation on Zinux
  `exp/p1a-consumer` before the next compiler phase builds on top.

## Reading order

Start with the phase that currently blocks you:

- **Kernel memory work** → phase-02, then phase-04, phase-05.
- **Driver / MMIO / IRQ work** → phase-06, phase-05.
- **Crypto / key work** → phase-08 (reads Zinux `QUANTUM_SECURITY.md`).
- **Compiler independence** → phase-10, phase-01.
