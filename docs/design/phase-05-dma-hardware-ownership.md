# Phase V — DMA and Hardware Resource Ownership

> Grand vision §Phase V · Status: **active** · Scope: **Core direction**

## 1. Purpose & scope

Model the relationship between CPU memory and independent hardware access:
DMA ownership transitions, buffer lifecycle, completion/cancellation, device
failure, IOMMU integration. The line between *static* guarantees (compiler) and
*dynamic* guarantees (runtime/hardware) is the core of this phase.

## 2. Current state

- **M4 registry** (`kernel/mm/dma_own.zig`, host-tested): a BSS state machine
  `cpu-owned (implicit) → handoff-pending → device-owned → returned`, with
  `lendDma`/`armDma`/`requestAbort`/`reclaimDma` and reject-without-side-effect
  errors (`BadRange`/`Overlap`/`TableFull`/`Unknown`/`AlreadyReturned`/
  `AlreadyArmed`).
- **4 wired sites** (V6.5): virtio-blk, virtio-net, ac97, audio_service
  `allocDmaPage`/`allocBdl`/`dmaInit` call `lendDma` + `armDma`; error paths
  free without leaking.
- **grant field = 0** (kernel-static) everywhere today; `bindGrant` is a
  documented TODO (phase-04 closes it).
- **No IOMMU fence.** The registry is bookkeeping, not enforcement. The QEMU
  observation (2026-11-28, 2/2 deterministic): an unprogrammed Intel IOMMU
  stalls block-DMA (`Kotka side install failed`); programming it is future work.
- **P1b checker recognition** of `lendDma`/`armDma`/`reclaimDma` paths is
  specified (`LANGUAGE.md` §4.3) but not yet implemented — it waits for a
  single-buffer consumer whose binding can be named at handoff.

## 3. Zinux requirements

From `docs/DMA_OWNERSHIP.md` and Zinux ROADMAP §13 (Phase G):

- Drivers must be granted DMA buffers (capability), not mint arbitrary
  physical ranges.
- A timeout must **never** be treated as proof a device stopped touching memory
  (grand vision §Phase V). `requestAbort` already respects this: it records a
  request, never moves ownership.
- Completion, cancellation, and reset must be distinguishable; a reset must
  fence the device before any reuse.
- IOMMU/DMA-remap programming is required before `device-owned` means anything
  on real hardware.

## 4. Problem definition

The static/dynamic split is the problem: the compiler can check *transitions*
and *synchronization paths* but cannot observe hardware events. The current
registry records ownership but the *compiler* does not yet prevent a CPU touch
of a `device-owned` buffer, and the *hardware* does not yet fence it either.
Both gaps are real; they close in different layers.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Model DMA fully in the type system (linear buffers the compiler fully tracks) | **Partial.** The compiler can track the *binding* and the *transition*; it cannot track device completion. Full linear-DMA is over-claiming (grand vision §2.4). |
| Runtime-only registry (current) | **Keep as the authority**, but it is incomplete without a static "use while device-owned" check. |
| Treat ring/packet drivers like single buffers | **Reject.** Rings are touched by CPU *during* device operation by design; forcing them into the single-buffer checker would produce false positives (see `DMA_OWNERSHIP.md` §6). |
| IOMMU programming now | **Defer.** Requires hardware/DMAR enumeration work; the registry + procedure is the honest interim. |

## 6. Proposed architecture

A three-layer model, each layer explicit about its guarantee:

**Layer 1 — Runtime registry (implemented).** `dma_own.zig` stays the authority
for ownership state. Its state machine is the contract: no overlap, single
reclaim, timeout-as-request-only.

**Layer 2 — Static transition checker (P1b recognition, next).** The checker
recognises the named entry points and tracks the buffer *binding* named at
`lendDma`. Rules to enforce:

- CPU access to a binding between `armDma` and `reclaimDma` is a compile error
  (`p1_dma_use_while_device_owns`), **restricted to single-buffer
  transactions** (not rings — documented in `DMA_OWNERSHIP.md` §6).
- A binding must reach exactly one terminal event (`reclaimDma` / documented
  abort) on every path, including error/`defer`/panic paths (phase-02 L4).
- The checker understands the *name*, not the device; device semantics remain
  the registry's job.

**Layer 3 — Hardware fence (IOMMU).** Programming the DMA-remap so
`device-owned` is an actual bus-level fence, not a convention. This is a Zinux
kernel task (DMAR/IOMMU procedures in `REAL_HARDWARE.md`), but the language
side must define *what a fence is* in the model so drivers can express
"fenced, device stopped" as a distinct state from "timed out".

The language contribution is Layer 2 plus a small vocabulary: the states
`cpu-owned → handoff-pending → device-owned → returned` and the fence concept
become part of the ownership model (this phase names them; phase-02 checks
them).

## 7. Safety implications

- Static (Layer 2): no CPU use of a named single buffer while device-owned; no
  double reclaim; every path reaches a terminal event.
- Dynamic (Layer 1): overlap/double-return rejected at runtime.
- Hardware (Layer 3): actual bus isolation; without it, `device-owned` is
  convention + audit only. This is stated, not hidden.

## 8. Performance implications

Layer 2 is compile-time (zero cost). Layer 1 is a bounded linear scan over ≤64
records at handoff/return only (not per access) — negligible. Layer 3 IOMMU has
the usual page-table-walk cost of a remapped device; that is a hardware
isolation cost, not a language cost.

## 9. Compiler complexity

Layer 2 extends the P1b AstGen map (phase-02 L4); no new ZIR tag. The binding
must be a plain identifier at handoff for the lexical rule to apply — this is
why it is restricted to single-buffer transactions and why `lendBuf`-style APIs
are anticipated (no dead code until a consumer exists).

## 10. Migration strategy

1. Land the Layer-2 checker with negative tests (`p1_dma_use_while_device_owns`)
   against a synthetic single-buffer shape; do not wire any driver yet.
2. Introduce the first real single-buffer consumer (a driver that hands off one
   buffer, not a ring); flip it; QEMU green.
3. Wire `bindGrant`/`reclaimDma` to the capability handle (phase-04).
4. IOMMU fence is a separate Zinux track with its own gate (`REAL_HARDWARE.md`);
   do not fold it into the language checker.

## 11. Validation requirements

- Host: registry tests already green (`dma_own_test.zig` 5+ tests incl.
  cancel-flow single-winner). Keep + extend with grant round-trip.
- Compiler: `p1_dma_use_while_device_owns` negative + a positive "arm → reclaim"
  path, empirically verified columns.
- QEMU: drivers init + arm DMA at boot (regression: a rejecting lend/arm would
  fail boot); a P1b-flagged path must compile only after the driver is flipped.
- Hardware: IOMMU procedure evidence when the fence lands (future gate).

## 12. Abandon/defer conditions

- Defer Layer 2 if no single-buffer consumer materialises (the registry alone
  is honest for ring drivers).
- Abandon any attempt to force ring/packet drivers into the static checker.
- The IOMMU fence is deferred until a reference machine with DMAR/IOMMU exists;
  until then, `device-owned` is documented as convention + audit.

## 13. Decision ledger

- **Accepted:** M4 state machine and grant = lend; timeout never moves
  ownership; reject-without-side-effect; registry as runtime authority.
- **Proposed:** Layer-2 static transition checker (single-buffer); typed
  `bindGrant`/`reclaimDma` (phase-04); fence state in the model.
- **Open:** the exact binding-identification rule (lendBuf API shape); how
  panic/abort states a fenced-or-reset device.
- **Deferred:** IOMMU programming; full linear-DMA; ring-driver static
  checking.

## 14. Layer-2 implementation plan (static transition checker)

Grounded in `lib/std/zig/AstGen.zig` (see phase-02 §14 for the machinery).

**Recognition contract.** The checker does not understand devices; it
recognises the *named* entry points and the buffer *binding* they move. The
contract (already recorded in `LANGUAGE.md` §4.3) is:

```text
lendDma(buf, ...)   -> buf enters "handoff-pending" (binding named here)
armDma(buf)         -> handoff-pending -> device-owned
reclaimDma(buf)     -> device-owned -> returned  (single terminal observer)
requestAbort(buf)   -> records a request, NEVER moves ownership
```

**Static map.** Mirror the `lainaa_moved` pattern: a
`dma_transfer: AutoHashMapUnmanaged(TokenIndex /*binding*/, DmaTransferState)`
carrying `{ state: enum{handoff, device_owned}, arm_node, lend_node }`, keyed by
the plain-identifier buffer binding named at `lendDma`. Gated by a
`dma_seen: bool` so plain code pays nothing (the `lainaa_seen` pattern).

**Hook points (additive, all gated):**

1. At a call to `lendDma(buf, …)`: require `buf` to be a plain local identifier
   (else the lexical rule cannot apply — this is why the checker is
   single-buffer); record `handoff`.
2. At a call to `armDma(buf)`: require `handoff` → mark `device_owned`.
3. At **any use** of `buf` while `device_owned` (read, write, borrow, pass):
   `error: use of 'buf' while device owns it` — this is
   `p1_dma_use_while_device_owns`, the token-range analogue of
   `lainaaCheckErrorExit`'s liveness scan.
4. At `reclaimDma(buf)`: require `device_owned` → mark `returned`; a second
   `reclaimDma` errors. Every path reaching function end must have observed the
   terminal event (error/`defer`/panic paths included — reuse the
   `lainaaCheckErrorExit` join logic).

**Rings excluded by design.** Ring/packet drivers (`virtio_*`, `ac97` BDL,
audio streams) touch the ring from the CPU *during* device operation. Forcing
them into this checker produces false positives (`DMA_OWNERSHIP.md` §6); they
stay under the runtime registry + `vaara` discipline. The static checker is
deliberately single-buffer.

**Adoption gate.** Land the checker + `p1_dma_use_while_device_owns` negative
against a synthetic shape first; wire the first real single-buffer driver only
when one exists; QEMU green after the flip. No dead `lendBuf` API is added
before that first consumer (AGENTS.md / `DMA_OWNERSHIP.md`).

**Division of labour with phase-02 L4.** Phase-02 L4 owns the *lexical*
"use while transferred" mechanics; this phase owns the *device-state* naming
(`cpu-owned → handoff-pending → device-owned → returned`) and the registry
runtime authority. The two meet at the `dma_transfer` map.
