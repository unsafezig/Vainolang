# `lib/vaino/` — Väinölang-owned library seed

This directory holds Väinölang-native library code: modules owned by the
language (not inherited from Zig's `std`, not Zinux consumer code).

## Status

Experimental. Each module documents its own design status and honest limits.

## Modules

| Module | Phase | Status |
|---|---|---|
| `secret.zig` | VIII (S1 library half) | prototype: `Secret(T)`/`Public(T)` types + discipline + host tests; Sema enforcement (no-copy/no-format) and panic-path zeroization are separate compiler work |

## Rules

- Modules here are plain Zig 0.16 unless a module explicitly requires a
  Väinölang toolchain (then it is marked, and stock-Zig users are told).
- No dependency on Zinux. The consumer imports from here; nothing here
  imports from the consumer.
- Every module needs host tests runnable with `zig test`.
- Promotion to `std/` or to a freestanding core (Phase XI) is a separate,
  explicit decision — nothing graduates by accident.
