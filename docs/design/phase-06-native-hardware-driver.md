# Phase VI — Native Hardware and Driver Architecture

> Grand vision §Phase VI · Status: **designed** · Scope: **Core direction**

## 1. Purpose & scope

Make hardware and driver programming a first-class strength of the language:
typed MMIO regions, typed registers, register access permissions, bit-field
definitions, explicit volatile semantics, IRQ/DMA resource interfaces, and a
driver lifecycle model — while *not* hiding device-specific behaviour.

## 2. Current state

- **`vaino` v1 (V-1)** provided the first MMIO pattern: `packed struct` +
  `volatile` read/write helpers (`mmioRead`/`mmioWrite`) to centralise
  `@bitCast` conversions ahead of the 0.17 `@bitCast` semantic change. The
  Zinux `libs/vaino.zig` path has since drifted (see phase-01 §2).
- Zinux drivers today hand-roll MMIO: `packed struct` register maps
  (`drivers/net/rtl8139_regs.zig`, `drivers/timer/pit.zig`), `volatile`
  pointer access, and manual bitfield shifts. `@bitCast`/`@ptrFromInt` sites
  are the dangerous, `vaara`-gated surface.
- **HW_CAP_PROTOCOL.md** (Zinux Phase 36) is the *runtime* driver-synthesis
  experiment: a declarative `HwDescriptor` + bounded `DriverPlan`, validated by
  the kernel, expanded deterministically to a `BoundDriver` — no codegen/JIT.
  It is deliberately *below* full synthesis and excludes DMA/interrupt state
  machines.
- **AI-driver research** (Zinux ROADMAP §13/§15): fake device → emulator →
  narrowly selected physical device, with stored plans and negative results;
  AI-generated drivers never get unrestricted authority.

Limitations:

- MMIO typing is a library pattern, not a language guarantee. Nothing stops a
  driver from reading a write-only register or writing to a read-only one.
- Volatile semantics are inherited Zig (`@volatileCast` / `volatile` pointer),
  not Väinölang-specified.
- Bit-fields are `packed struct` discipline; there is no checked bit-field
  type that rejects overlapping or out-of-range field definitions.

## 3. Zinux requirements

- **Typed registers with direction.** The consumer wants the *kernel* to be
  able to reject "write to read-only register" as a compile error, not a
  runtime fault. This is the natural extension of the `vaino` MMIO helpers.
- **Explicit volatile semantics.** `ac97`, `virtio_*`, `rtl8139` need reads/
  writes that cannot be reordered or elided; today this is convention +
  `volatile` casts.
- **Driver lifecycle.** Phase G's "recoverable user-space drivers with explicit
  MMIO/IRQ/DMA capabilities" needs a common init/permission/lifecycle interface
  so drivers aren't re-inventing grant handling.
- **AI-driver validation.** `HW_CAP_PROTOCOL` wants the language to make the
  *bounded declarative map* checkable — register direction, window subset,
  no-mint-address-space — statically where possible.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Full device model in the type system | **Reject.** Devices are too varied; a universal model hides the machine (grand vision §2.3). |
| Keep MMIO as pure library | **Adopt as baseline** (it works today), but it under-delivers on direction/volatile checks. |
| Typed MMIO region + register direction in the language | **Adopt** as the incremental language contribution (see §6). |
| Auto-generate drivers with a JIT/compiler in-kernel | **Reject** (HW_CAP_PROTOCOL explicitly refuses to claim this; §4 there). |

## 6. Proposed architecture

**T1 — Typed MMIO region (library, now).** A `Mmio(T)` / `MmioRegion(addr, len)`
type that:
- is constructed only from a `DevAddr`/`MmioAddr` (phase-04), never a raw `u64`;
- carries the access mode (`read`/`write`/`read-write`) per register;
- lowers to `volatile` access so reads/writes are not reordered/elided;
- is the single audited place for `@ptrFromInt`/`@bitCast` (inside `vaara`).

**T2 — Register direction as a checked property.** Model a register map as a
`packed struct` whose fields are typed `Reg(u8, .write)` / `Reg(u16, .read)`.
Reading a `.write` register or writing a `.read` register is a compile error.
This requires a small Sema-level property (register access mode), *not* a new
ZIR tag — the field type carries the mode and the accessor checks it at the
field-access node.

**T3 — Checked bit-fields.** A bit-field definition that rejects overlapping or
out-of-range fields at compile time, lowering to the existing `packed struct`
representation. Declarative; the compiler verifies the layout is consistent.

**T4 — Driver lifecycle interface (library, Zinux side).** A common
`init → arm → service → reclaim → release` protocol over the phase-05 registry
and the phase-04 capability handles, so every driver shares grant/deny/revoke
handling. This is a consumer library, not a language feature.

T1 is a pure library; T2/T3 are the language contributions (Sema checks on
existing field-access/struct-decl nodes). T4 is Zinux-owned.

## 7. Safety implications

- T2 makes read-only/write-only register misuse a compile error — the highest
  leverage single check for driver safety.
- T1 removes scattered `@bitCast`/`@ptrFromInt` by centralising them in one
  `vaara` site (the M1 ledger already tracks these).
- Volatile is still the programmer's statement of intent; the language checks
  that access goes through the typed surface, not that the timing is correct.

## 8. Performance implications

T1/T2/T3 lower to plain `volatile` loads/stores — zero overhead. The typed
region must not introduce bounds-checked access by default (that would be a
runtime cost on the hot path); bounds are the kernel's grant check, not a
per-access branch.

## 9. Compiler complexity

- T2/T3 are Sema checks on existing nodes; no new ZIR tag (hard constraint).
- Register-mode typing interacts with the `vaino`/MMIO helpers; any new
  contextual spelling needs a collision survey.
- The 0.17 `@bitCast` semantic change (logical bits, extern-struct ban) is a
  known landmine: T1 centralises the conversions precisely so that change hits
  one place (this was the original `vaino` V-1 motivation).

## 10. Migration strategy

1. Ship T1 as a consumer library; migrate `rtl8139_regs`/`pit`/`ac97`/
   `virtio_*` to it module-at-a-time (M3 pattern), dual-green.
2. Land T2 with negative tests (write to read-only register = compile error);
   adopt on the register maps that already distinguish direction.
3. Land T3 with negative tests (overlapping bit-field = compile error).
4. T4 rides the Zinux driver-service model (Phase G); language stays out of
   lifecycle policy.

## 11. Validation requirements

- Negative compile tests: read of `.write` reg, write of `.read` reg,
  overlapping bit-fields, out-of-range bit-field, raw `u64` used as `MmioAddr`.
- Host tests: `Mmio(T)` round-trip against a mocked device window.
- QEMU: existing drivers boot + operate through the typed surface with zero
  behavioural change (audio/block/net markers stay green).
- AI-driver: `HW_CAP_PROTOCOL` plan validation reuses T2's direction check
  where the descriptor declares read/write per cap.

## 12. Abandon/defer conditions

- Abandon T3 (checked bit-fields) if `packed struct` discipline is already
  sufficient and no driver has a bit-field bug class.
- Defer T2 if the register maps are too irregular to type cheaply; the
  library-only T1 is the fallback.
- Never let the language grow a universal device model.

## 13. Decision ledger

- **Accepted:** `vaino` v1 MMIO pattern (V-1) as the seed; AI-driver principle
  "kernel decides, no unrestricted authority"; no in-kernel JIT/codegen.
- **Proposed:** `Mmio(T)` typed region (T1); register-direction checking (T2);
  checked bit-fields (T3); shared driver lifecycle library (T4).
- **Open:** whether T2's register mode is a field type or a `comptime`
  attribute; how volatile semantics are formally specified (`LANGSPEC.md`).
- **Deferred:** full device modelling, GPU/driver synthesis, per-register
  runtime bounds checks.
