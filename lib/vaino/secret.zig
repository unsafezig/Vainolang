//! Väinölang-owned `Secret(T)` / `Public(T)` prototype (Phase VIII S1, library half).
//!
//! DESIGN (see `docs/design/phase-08-secrets-cryptography.md` §14):
//! - `Secret(T)` wraps `T` inline at zero cost. Only Secret-aware functions
//!   accept it, so a value cannot flow to formatting, serialization, or
//!   logging by accident through the type system.
//! - `reveal` provides scoped, callback-bound access. The pointer never
//!   outlives the call.
//! - `copySecret` is the ONLY sanctioned copy path (bitwise, stays
//!   type-`Secret`). `moveSecret` copies and zeroes the source.
//! - `zeroize` wipes with a `doNotOptimizeAway` barrier against
//!   dead-store elimination.
//!
//! HONEST LIMITS (library alone cannot enforce these — S1 markers will):
//! - Nothing stops `const y = x` (bitwise copy of a `Secret`). The copy is
//!   still type-`Secret`, so it cannot leak through typed APIs, but the
//!   duplication itself is invisible. The Sema `no-implicit-copy` gate
//!   (`src/Sema.zig`, detects `__vaino_secret`) will reject this.
//! - Nothing stops `{any}` reflection printing the fields. `Secret` provides
//!   no `format`/`jsonStringify` methods, but `{any}` falls back to field
//!   inspection. The `lib/std` guards (`printValue` + `Stringify`,
//!   detect `__vaino_secret`) will reject this.
//! - Nothing runs `zeroize` on panic/abort. That needs the S2 registered
//!   panic-path hook (compiler change).
//!
//! This file is intentionally plain Zig 0.16 (no `lainaa`/`luovuta`), so the
//! library half validates on ANY toolchain. Enforcement arrives separately.

const std = @import("std");

/// A secret value of type `T`. Inline, zero-cost (`@sizeOf(Secret(T)) ==
/// @sizeOf(T)`). Construct with `init`, consume with `reveal`, copy only
/// with `copySecret`/`moveSecret`, wipe with `zeroize`.
pub fn Secret(comptime T: type) type {
    return struct {
        const Self = @This();

        value: T,

        /// Compiler-recognized marker (Phase VIII S1 markers, B1 2026-12-10).
        /// The `lib/std` format/json guards and the Sema copy gate detect a
        /// `Secret` via `@hasDecl(T, "__vaino_secret")` — no import needed.
        /// Zero-cost: comptime only, `@sizeOf`/`@alignOf` unchanged.
        pub const __vaino_secret = true;

        /// Wrap a value as secret. The caller asserts `value` is key material
        /// (or derived from it) that must not be printed, logged, or serialized.
        pub fn init(value: T) Self {
            return .{ .value = value };
        }

        /// Best-effort wipe. Uses `@memset` plus a `doNotOptimizeAway`
        /// barrier so the store is not eliminated as dead. Does NOT run on
        /// panic/abort (needs the S2 compiler hook).
        pub fn zeroize(self: *Self) void {
            @memset(std.mem.asBytes(&self.value), 0);
            std.mem.doNotOptimizeAway(&self.value);
        }

        /// Scoped access: run `f(ctx, &value)` and return its result. The
        /// pointer is valid only during the call; storing it is a contract
        /// violation (Sema cannot check this yet — see header).
        pub fn reveal(
            self: *const Self,
            ctx: anytype,
            comptime f: fn (@TypeOf(ctx), *const T) void,
        ) void {
            f(ctx, &self.value);
        }

        /// Scoped access with a return value.
        pub fn revealRet(
            self: *const Self,
            ctx: anytype,
            comptime R: type,
            comptime f: fn (@TypeOf(ctx), *const T) R,
        ) R {
            return f(ctx, &self.value);
        }

        /// The ONLY sanctioned copy: bitwise, destination stays `Secret`.
        /// Use when a key must exist in two places (document why).
        pub fn copySecret(dst: *Self, src: *const Self) void {
            dst.value = src.value;
        }

        /// Copy then wipe the source. Use for ownership transfer.
        pub fn moveSecret(dst: *Self, src: *Self) void {
            dst.value = src.value;
            src.zeroize();
        }
    };
}

/// Explicit marker for NON-secret data at API boundaries. Zero-cost,
/// transparent. Exists so function signatures state the secrecy contract:
/// `Secret(Key)` in, `Public(Signature)` out — never the reverse.
pub fn Public(comptime T: type) type {
    return struct {
        const Self = @This();

        value: T,

        pub fn init(value: T) Self {
            return .{ .value = value };
        }

        pub fn unwrap(self: Self) T {
            return self.value;
        }
    };
}

// ---------------------------------------------------------------------------
// Host tests: what the LIBRARY guarantees (not what Sema will enforce).
// ---------------------------------------------------------------------------

test "secret zero-cost layout" {
    try std.testing.expectEqual(@sizeOf(u32), @sizeOf(Secret(u32)));
    try std.testing.expectEqual(@sizeOf([32]u8), @sizeOf(Secret([32]u8)));
    try std.testing.expectEqual(@alignOf(u64), @alignOf(Secret(u64)));
}

test "secret reveal reads value" {
    const S = Secret(u32);
    var s = S.init(0xDEADBEEF);
    defer s.zeroize();
    const Ctx = struct {
        seen: u32 = 0,
    };
    var ctx = Ctx{};
    const read = struct {
        fn f(c: *Ctx, v: *const u32) void {
            c.seen = v.*;
        }
    }.f;
    s.reveal(&ctx, read);
    try std.testing.expectEqual(@as(u32, 0xDEADBEEF), ctx.seen);
}

test "secret zeroize wipes bytes" {
    const S = Secret([4]u8);
    var s = S.init(.{ 1, 2, 3, 4 });
    s.zeroize();
    const Ctx = struct {
        acc: u8 = 0,
    };
    var ctx = Ctx{};
    const sum = struct {
        fn f(c: *Ctx, v: *const [4]u8) void {
            for (v) |b| c.acc |= b;
        }
    }.f;
    s.reveal(&ctx, sum);
    try std.testing.expectEqual(@as(u8, 0), ctx.acc);
}

test "secret copy keeps source, move wipes source" {
    const S = Secret(u64);
    var a = S.init(0x0123456789ABCDEF);
    defer a.zeroize();
    var b = S.init(0);
    defer b.zeroize();
    S.copySecret(&b, &a);
    // Both hold the value after copy.
    try std.testing.expectEqual(
        b.revealRet(@as(u8, 0), u64, struct {
            fn f(_: u8, v: *const u64) u64 {
                return v.*;
            }
        }.f),
        a.revealRet(@as(u8, 0), u64, struct {
            fn f(_: u8, v: *const u64) u64 {
                return v.*;
            }
        }.f),
    );
    var c = S.init(0);
    defer c.zeroize();
    S.moveSecret(&c, &b);
    // Destination has it; source is wiped.
    try std.testing.expectEqual(@as(u64, 0x0123456789ABCDEF), c.revealRet(@as(u8, 0), u64, struct {
        fn f(_: u8, v: *const u64) u64 {
            return v.*;
        }
    }.f));
    try std.testing.expectEqual(@as(u64, 0), b.revealRet(@as(u8, 0), u64, struct {
        fn f(_: u8, v: *const u64) u64 {
            return v.*;
        }
    }.f));
}

test "public unwraps" {
    const P = Public(u32);
    const p = P.init(42);
    try std.testing.expectEqual(@as(u32, 42), p.unwrap());
}
