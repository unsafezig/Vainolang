# Phase IV — Unified Memory and Capability Architecture

> Grand vision §Phase IV · Status: **designed** · Scope: **Core direction**

## 1. Purpose & scope

Unify the language memory model (phase-02) with the Zinux capability model, so
that *access* is governed by explicit ownership, permissions and authority —
and so physical/virtual/kernel/user/MMIO/DMA address spaces stop being
interchangeable `u64`s.

## 2. Current state

- Zinux capabilities are a *runtime* authority: `CapType.memory` etc. in
  `kernel/ipc/capability*.zig`, grant/revoke via syscalls
  (`cap_create_userland.zig`, `cap_revoke_userland.zig`), with `Rights` masks
  (the historical `vaino` `V-1` helpers).
- The language memory model (`lainaa`/`luovuta`/`vaara`) is a *compile-time*
  authority over identifiers, not over runtime capability objects.
- The two do not yet talk. The documented bridge (M4 direction, `LANGUAGE.md`
  §4.2) is: *a DMA/physical region's owner is its capability holder; granting a
  capability lends (`lainaa`) the region; revocation ends the loan.*
- Address-space separation is by naming convention (`phys`/`virt` prefixes),
  not type. `paging.zig` does `physToVirt`/`virtToPhys` by hand with HHDM
  offsets.

## 3. Zinux requirements

- **Capability-granted drivers.** Phase G's "recoverable user-space drivers
  with explicit MMIO/IRQ/DMA capabilities" (Zinux ROADMAP §13) needs a *type*
  for "address I was granted by a capability" vs. "address I minted myself".
- **DMA registry grant field.** `dma_own.zig` already stores `grant: u32` per
  loan (0 = kernel-static). The language model should make the non-zero case
  first-class instead of a documented TODO (`bindGrant` pending).
- **Isolation.** A compromised app must not turn a virtual address into a
  physical one, or a device address into a CPU pointer, by ordinary coercion.

## 4. Problem definition

Capabilities are the runtime authority; the language has no notion of them, so
grant/revoke correctness is enforced only by kernel code review. Conversely,
the language's ownership is lexical and cannot express "this region is owned by
a capability that can be revoked at runtime". The gap is the *intersection*:
ownership-aware capability interfaces.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Runtime capability tags on every pointer | **Reject.** Per-access cost, violates §2.6. |
| CHERI-style hardware capabilities | **Research only.** Correct long-term direction, but not a software design that can ship now (grand vision §12.5). |
| Distinct address-space types (phase-03 vocabulary) | **Adopt** as the type half. |
| Capability = opaque handle with capability-guarded accessors | **Adopt** as the runtime half (see §6). |

## 6. Proposed architecture

Two halves that meet at a typed seam:

**Half A — distinct address-space types (compile-time, phase-03 output).**
`VirtAddr`, `PhysAddr`, `DevAddr`, `KernelVirt`, `UserVirt`, `MmioAddr`. No
implicit conversion between any pair; explicit, audited conversion functions
only (`physToVirt`, `virtToPhys` live *inside* the address-space module, in a
`vaara` block where they touch the HHDM window). This makes "physical used as
virtual" a compile error.

**Half B — capability-guarded access (runtime, Zinux side).** A *capability
handle type* `Cap(mem)` that wraps a `CapType` object id and is the **only**
way to obtain a `DevAddr`/`MmioAddr`/`PhysAddr` view into a granted region.
The handle is linear-ish: granted once, lent (`lainaa`) to a driver, revoked by
the grantor; access goes through the handle, never through a raw address the
driver remembered.

**The seam (M4 completion).** The bridge rule becomes concrete:

- `grant` a capability ≈ `luovuta` a region from the capability holder to the
  driver (ownership transfer recorded).
- `lend`/`lainaa` ≈ a bounded borrow that revocation ends.
- `revoke` ≈ ending the borrow; any further access through the handle is a
  runtime deny (the compiler cannot know when revoke happens, so the runtime
  handle enforces it).
- `dma_own.bindGrant` moves the DMA registry's `grant: 0` TODO into the typed
  model: every loan row carries a real capability handle, and `reclaimDma`
  returns it to the grantor.

**Where the compiler does and does not check.** The compiler enforces the
*type* separation and the *lexical* transfer. It cannot enforce revocation
timing; that stays a runtime capability check. This split is stated explicitly
(grand vision §6.2: compile-time vs. runtime vs. unguaranteed).

## 7. Safety implications

- Compile-time: no accidental address-space mixing; no raw-address bypass of a
  granted region (the handle is the only view).
- Runtime: grant/revoke still enforced by the kernel capability table; the
  language makes the *surface* correct but does not replace the runtime check.
- The `vaara` block around `physToVirt` remains the audited machine-visible
  site; capabilities still decide *whether*, `vaara` explains *how*.

## 8. Performance implications

Zero runtime cost for the type half (distinct types elide). The handle half
adds one capability-table indirection per access, which is *already* the cost
of the current capability syscall path — no regression, and it is the price of
isolation.

## 9. Compiler complexity

This phase reuses phase-03's distinct types and phase-02's move/borrow; it
introduces **no new ZIR tag**. If a capability-handle type would require
auto-drop on scope exit, that is rejected (no drop semantics, phase-02 §6);
revocation is explicit.

## 10. Migration strategy

1. Land distinct address-space types (phase-03) in `pmm`/`vmm`/`paging` first;
   keep conversions explicit and dual-green.
2. Introduce the `Cap(mem)` handle type in `capability_core.zig` as a pure
   library type; wire `dma_own.bindGrant` and `reclaimDma` to return it.
3. Flip driver MMIO/DMA sites to obtain addresses *through* the handle,
   module-at-a-time, QEMU green after each.
4. CHERI is a separate research track (phase-09/§12.5), never conflated.

## 11. Validation requirements

- Negative compile tests: `PhysAddr`→`VirtAddr` implicit use rejected;
  `DevAddr`→`VirtAddr` rejected; raw-address access to a granted region without
  the handle rejected.
- Host tests: capability-handle grant→lend→revoke→deny round-trip (extends
  existing `capability_core`/`dma_own` tests).
- QEMU proof: a user-space driver receives a granted MMIO region, accesses it
  through the handle, and is denied after revoke; unrelated regions stay
  untouched.

## 12. Abandon/defer conditions

- Defer the handle type if the capability syscall path is not actually hot
  enough to justify the indirection (it currently is, for DMA).
- Abandon CHERI as anything but research unless a hardware target with
  capability instructions appears on the roadmap (native reference profile).

## 13. Decision ledger

- **Accepted:** M4 bridge rule (grant = lend, revoke ends loan); distinct
  address-space types as the type half.
- **Proposed:** `Cap(mem)` capability-handle type; `bindGrant`/`reclaimDma`
  typed to it; address-space types `KernelVirt`/`UserVirt`/`MmioAddr`.
- **Open:** the exact conversion-function ownership (inside the module vs.
  `vaara`-gated free functions); whether `Cap` is linear or affine.
- **Deferred:** CHERI hardware capabilities; runtime per-pointer tags; automatic
  drop on revoke.
