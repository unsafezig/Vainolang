# Phase XI — Language Core and Development Ecosystem

> Grand vision §Phase XI · Status: **research** · Scope: **Core direction**

## 1. Purpose & scope

Establish the minimum infrastructure for a mature independent language: a
minimal language core, freestanding support, core memory primitives, atomic
interfaces, compile-time utilities, a native formatter, LSP, diagnostics,
documentation tooling, debug integration, build tooling, and stable versioning.
The language must **not** grow a large traditional standard library.

## 2. Current state

- Everything is inherited Zig: the formatter (`zig fmt`), the build system, the
  compiler diagnostics, and `std` (which Zinux deliberately avoids in the
  kernel via freestanding). `zig fmt` already renders `lainaa`/`luovuta`/
  `vaara` (recorded in `LANGUAGE.md` §7).
- Zinux has its own freestanding discipline (`kernel/` has no `std`), so the
  *consumer* already demonstrates what a minimal freestanding core must
  support.
- No native formatter/LSP/doc tooling exists; ZLS is broken by the 0.17
  build-system split (sync ledger), so editor support stays on 0.16.

Limitations: none of the "native" tools exist; the phase is entirely future
work with no consumer pull today.

## 3. Zinux requirements

None currently — Zinux uses `zig fmt`, `zig build`, and the SDK is consumer-
owned (`userland/sdk/api.zig`). This phase is driven by Väinölang identity
(own the tooling), not by an immediate OS need. It is correctly classed
`research`.

## 4. Problem definition

To become independent, Väinölang eventually needs its own formatter, LSP, and
minimal freestanding core — otherwise "independence" is cosmetic (a renamed
frontend still calling `zig fmt`). The problem is *scope control*: avoid
building a large stdlib that competes with Zinux's own kernel-facing
libraries.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Large standard library (Rust-style std) | **Reject** (grand vision §Phase XI). Kernel-facing interfaces are Zinux components. |
| Fork `zig fmt`/ZLS as-is | **Adopt as the transitional step**, with a native rewrite later. |
| Minimal freestanding core owned by Väinölang | **Adopt** as the eventual deliverable. |

## 6. Proposed architecture

- **Minimal freestanding core.** A small, owned set: allocation hooks, atomic
  interfaces, `@memcpy`-class primitives, panic handling, `vaara`/`lainaa`/
  `luovuta` intrinsic contracts. Sized by what Zinux's kernel already needs
  (the kernel is the specification).
- **Native formatter.** Own the formatting of native syntax; keep Zig-compatible
  formatting for inherited syntax until the frontend is owned (phase-10).
- **LSP + diagnostics.** Native once the frontend is owned; before that,
  keep ZLS on 0.16 (already the policy).
- **Documentation + debug.** Owned doc tooling and debug integration, sized to
  the language, not to Zig's.

All of these are gated on phase-10 T1 (owned frontend); the formatter is the
only piece that could precede it, because it operates on the grammar.

## 7. Safety implications

The freestanding core is where "no hidden runtime" (grand vision §2.5) is made
concrete: any owned primitive that requires hidden initialization or mandatory
heap is a violation and must be rejected.

## 8. Performance implications

Tooling phase; no runtime impact on compiled code. The freestanding core must
compile to the same code as the current hand-rolled kernel primitives (zero
overhead vs. today).

## 9. Compiler complexity

Minimal until phase-10 T1 lands. The formatter is grammar-scoped and could be
done earlier; the rest rides the owned frontend.

## 10. Migration strategy

- Fork `zig fmt`/ZLS as transitional shims now (no semantic change).
- Land the native formatter against the owned frontend (phase-10).
- Define the freestanding core by *extracting* what Zinux already writes
  by hand, one primitive at a time, never ahead of a kernel use.

## 11. Validation requirements

- The freestanding core compiles to identical machine code as the kernel's
  hand-rolled equivalents (zero-cost proof).
- The native formatter reproduces `zig fmt` output on inherited syntax and
  formats native syntax correctly.
- LSP works on the 0.16 base until the native one exists (no regression in
  editor support).

## 12. Abandon/defer conditions

- Abandon any stdlib growth beyond the minimal freestanding core.
- Defer LSP/doc/debug until the owned frontend exists (they are not blockers).

## 13. Decision ledger

- **Accepted:** no large stdlib; freestanding stays fundamental; kernel-facing
  interfaces are Zinux components; ZLS stays on 0.16 until fixed.
- **Proposed:** minimal owned freestanding core; native formatter; native LSP/
  diagnostics/doc/debug (gated on phase-10).
- **Open:** the exact contents of the freestanding core (extract-from-kernel
  vs. design-first).
- **Deferred:** stdlib, package registry, editor integration beyond 0.16.
