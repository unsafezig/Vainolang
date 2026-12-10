# Phase XII — Complete Zinux and Väinö OS Development Support

> Grand vision §Phase XII · Status: **research** · Scope: **Core direction**

## 1. Purpose & scope

Make Väinölang the primary systems language across the whole Zinux/Väinö OS
ecosystem: kernel, memory management, scheduling, processes, capabilities,
hardware abstraction, drivers, storage, networking, filesystems, security,
system services, and userland applications — on multiple processor families,
with assembly only where genuinely necessary.

## 2. Current state

- Zinux already targets x86_64 and aarch64 (both build + verify green), with a
  documented architecture-neutral user ABI (`guest_parity.zig`, VPAR1 record).
- The language supports both targets today via the inherited Zig backend.
- Userland is Väinölang/Zig; the WASM runtime (`userland/wasm/`) is a separate
  in-house subset, not a language feature.
- This phase is the *culmination* — it has no independent work items; it is the
  integration of phases I–XI plus Zinux's own Phases A–H.

## 3. Zinux requirements

Zinux ROADMAP Phases A–H define the actual delivery: persistent computer (A),
virtual hardware (B), applications (C), desktop (D), everyday workflows (E),
Android host (F), native hardware (G), public release (H). The language's job
is to *enable* each without forcing complexity. The consumer's current ask is
narrow: keep the toolchain reproducible and the kernel building on both
targets.

## 4. Problem definition

This phase is not a new problem — it is the *coherence* problem: every phase
I–XI feature must compose into one language that serves both kernel and
userland without two dialects. The risk is that each phase optimises locally
and the result is incoherent.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Separate kernel vs. userland languages | **Reject** (grand vision §1: one coherent language). |
| Assembly for architecture-specific paths | **Adopt where genuinely required** (grand vision §Phase XII). |
| Require a single processor family | **Reject** (x86_64 + aarch64 today, RISC-V later). |

## 6. Proposed architecture

No new language features. This phase is a set of *integration gates*:

- **Portability gate.** Every phase I–XI feature must compile and behave on
  x86_64 **and** aarch64 (and later RISC-V); no feature is x86_64-only unless
  it is an architecture intrinsic.
- **Coherence gate.** A single program exercising ownership + capability +
  DMA + secrets + concurrency features together must compile and run, proving
  the phases compose rather than collide.
- **Assembly budget.** Assembly remains for genuinely required windows (boot
  entry, context switch, `iretq`/`eret`); the budget shrinks as phases III/VI/
  VII replace it with language capabilities (grand vision §Phase XII + `LANGUAGE.md` §5).

## 7. Safety implications

The composition risk: two safety features interacting badly (e.g. `Secret` +
  DMA, or capability handles + IRQ context). The coherence gate exists to catch
  this. Each composed guarantee must still declare its level (phase-09 V1).

## 8. Performance implications

No new overhead; the portability gate enforces that features don't silently
  cost more on one architecture.

## 9. Compiler complexity

Zero new — this phase consumes the other phases. Its cost is *validation*
  breadth, not compiler code.

## 10. Migration strategy

- No independent migration; this phase is the consumer-side rollout of phases
  I–XI through Zinux Phases A–H, one gate at a time, `main` protected by the
  §6 exit-gate pattern.
- Track coverage with a matrix of "language feature × OS area" that shows what
  is in use where.

## 11. Validation requirements

- Multi-target: every feature test runs on both x86_64 and aarch64 (and RISC-V
  when it arrives).
- Coherence: a composed kernel + userland sample builds and boots in QEMU.
- Assembly budget: measured and decreasing; each remaining assembly block has
  a documented "genuinely required" reason (phase-02 `vaara` ledger analogue).

## 12. Abandon/defer conditions

- Defer RISC-V until a consumer target exists (grand vision §6.4: "potentially").
- Abandon any feature that forces a kernel/userland dialect split.

## 13. Decision ledger

- **Accepted:** one coherent language; multi-target portability as a first-class
  requirement; assembly only where genuinely required.
- **Proposed:** portability gate, coherence gate, assembly budget, feature×area
  coverage matrix.
- **Open:** RISC-V timeline; how much assembly is "genuinely required" after
  phases III/VI/VII.
- **Deferred:** RISC-V until justified; any per-family language dialect.
