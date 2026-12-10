# Phase III — Mathematical and Numerical Semantics

> Grand vision §Phase III · Status: **designed** · Scope: **Core direction**

## 1. Purpose & scope

Make numerical and address operations precise and predictable across
optimization and build modes, and introduce *semantic types* so unrelated
quantities (bytes, pages, virtual vs. physical addresses) cannot be mixed
accidentally — without full dependent types.

## 2. Current state

- `@divCeil` is the only adopted numeric change (`A-1`, Zig 0.17 cherry-pick,
  adapted to the 0.16 base). Everything else is inherited Zig 0.16 arithmetic.
- Zig 0.16 already provides the raw building blocks this phase needs: wrapping
  operators (`+%`, `-%`, `*%`), checked arithmetic via `std.math` / builtin
  overflow helpers, saturating helpers, explicit integer widths, and `comptime`
  bounds. Väinölang inherits all of these as-is.
- **No** semantic unit types exist; the kernel distinguishes bytes/pages/
  addresses by variable naming and comments only (e.g. `pmm`, `vmm`, `phys`,
  `virt` prefixes in Zinux).

Limitations:

- Address-space separation is by convention, not type (a `u64` physical address
  and a `u64` virtual address are the same type). This is the root gap for
  phase-04.
- Overflow behaviour across build modes is inherited Zig behaviour; it is not
  *Väinölang-specified* — the roadmap requires "explicit semantics across
  optimization and build modes", which today means "document the inherited
  semantics" rather than inventing new ones.

## 3. Zinux requirements

Concrete consumer sites where mixed quantities bite:

- **Alignment/page math**: `@divCeil` was adopted exactly for this (kernel
  alignment and size math). More of the same class exists in `pmm.zig` /
  `vmm.zig` (`page = frame * PAGE_SIZE`, `frame = phys / PAGE_SIZE`).
- **Address arithmetic**: `physToVirt`/`virtToPhys` HHDM offsets in
  `arch/x86_64/paging.zig`; `Frame` handles vs. raw `u64` in `mm/pmm.zig`.
- **MMIO register offsets**: byte offsets vs. register indices (see phase-06).
- **Sizes vs. counts vs. capacities** in IPC buffers, package manifests, and
  DMA records (`len` in bytes vs. pages in `dma_own.zig`).

The consumer does **not** currently ask for arbitrary-precision or
checked-by-default arithmetic; the ask is *type separation* so the existing
`@divCeil`/page-math is not repeated ad hoc.

## 4. Problem definition

Accidental mixing of `u64` quantities that measure different things. The
compiler cannot today reject `phys + page_count` where `page_count` should have
been multiplied by `PAGE_SIZE`, or `virtual_addr` used where a `physical_addr`
was required. Dependent types are not needed to fix this; *newtype-style*
distinct integer types are sufficient for the first pass.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Full dependent types (length-indexed vectors, refinement types) | **Reject as a prerequisite** (grand vision §Phase III). |
| Runtime-checked unit wrappers | **Reject.** Runtime cost for a compile-time property; violates §2.6. |
| Distinct types via wrapper structs in the `vaino`/consumer library | **Adopt as the bootstrap** — works today in Zig 0.16 with zero compiler change. |
| Compiler-level distinct-integer primitive (true newtype with no wrapper cost) | **Proposed** as the eventual native form (see §6), gated on consumer evidence. |
| Make overflow checking default | **Reject.** The kernel needs predictable wrapping in hot paths; changing the default is a breaking semantic change with no current consumer pull. Document instead. |

## 6. Proposed architecture

**Step 1 — library-level distinct types (no compiler change).** Define a
small, consumer-owned vocabulary of wrapper types in the Väinölang/Zinux seam
(the successor to `vaino` v1, or `libs/zinuxabi.zig`): `Frame`, `Page`, `Bytes`,
`VirtAddr`, `PhysAddr`, `DevAddr`, `CpuId`, `IrqId`, each a thin struct over a
fixed-width integer with explicit, audited conversion operators and no implicit
coercion. This is exactly the `Frame` handle already introduced in `mm/pmm.zig`
(M3a) — generalise it.

**Step 2 — document inherited arithmetic semantics.** Add a normative section
(`LANGSPEC.md`, phase-01) stating Väinölang's overflow/wrapping/saturating/
shift/div-rem rules *as inherited from Zig 0.16*, marked `[transitional]`, so
the boundary is explicit and any future divergence is a visible event.

**Step 3 — native distinct-integer type (compiler), only when justified.**
If (and only if) the wrapper structs show a real cost or ergonomic gap in the
kernel, propose a zero-cost distinct integer type. Constraints: must lower to a
plain integer (no new ZIR tag), must be a new contextual/declaration form with
a collision survey, and must carry the `V-N` divergence process. This step is
**not authorised** yet — it is a contingent proposal.

**Step 4 — bounded integer types and compile-time constraints (research).**
Strong ranges (`Int(0, 4095)` etc.) are listed in the grand vision but are
explicitly not a prerequisite; investigate only if a kernel invariant
(register widths, queue depths) would benefit. Full dependent types: no.

## 7. Safety implications

- Step 1 prevents whole classes of unit-mixing at zero runtime cost.
- The distinct types are *safety theatre* if conversions are too easy; the
  design must require explicit `@intFromEnum`-style casts at each seam (audited,
  not implicit).
- Documentation (Step 2) prevents "transitional becomes permanent by accident".

## 8. Performance implications

Step 1: zero cost (compiler elides single-field structs). Step 3 (native
distinct int): must compile to identical machine code as the base integer —
this is the acceptance bar for adopting it at all.

## 9. Compiler complexity

Steps 1–2: none. Step 3 is a real frontend/Sema change and is contingent on
consumer evidence, so it is intentionally not scheduled. Any distinct-type
primitive that would need a new ZIR tag is automatically rejected (AGENTS.md).

## 10. Migration strategy

- Ship the wrapper vocabulary in the consumer seam first; migrate `pmm`/
  `vmm`/`dma_own` to it module-at-a-time (M3 pattern), keeping unflipped
  modules dual-green.
- Document inherited semantics in `LANGSPEC.md` with no code change.
- Only after the vocabulary is proven in-tree, evaluate Step 3.

## 11. Validation requirements

- Host tests: unit-conversion round-trips, overflow at the type seam, and
  *negative* tests proving cross-type assignment is rejected (compile errors).
- `@divCeil` alignment-math test already green (A-1); keep it as a regression.
- Kernel build + QEMU smoke proving the wrappers optimise away (no size/
  behaviour change vs. raw integers).

## 12. Abandon/defer conditions

- Abandon Step 3 if the wrapper structs are good enough in practice.
- Defer bounded/refinement types indefinitely unless a concrete register-width
  or queue-depth invariant appears.
- If distinct types cause more ceremony than they prevent (grand vision §4.3),
  reconsider the vocabulary's size.

## 13. Decision ledger

- **Accepted:** `@divCeil` (A-1); library-level distinct types as the first
  step; document (not invent) inherited arithmetic as `[transitional]`.
- **Proposed:** native distinct-integer type (contingent); `Frame`-style
  vocabulary generalised to `Bytes`/`Page`/`VirtAddr`/`PhysAddr`/`DevAddr`/
  `CpuId`/`IrqId`.
- **Open:** whether `DevAddr` needs `volatile`-typed access baked in (overlaps
  phase-06); the exact coercion syntax at each seam.
- **Deferred:** dependent types, refinement types, default-checked arithmetic,
  arbitrary-precision integers.
