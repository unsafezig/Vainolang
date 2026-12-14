# Phase VIII — Security, Secrets and Cryptography

> Grand vision §Phase VIII · Status: **active (consumer pull)** · Scope: **Core direction**

## 1. Purpose & scope

Integrate secret handling into the language: `Secret<T>` / `Public<T>` types,
restricted copying/formatting/serialization of secret material, explicit secret
lifetimes, best-effort zeroization with defined cleanup guarantees, and the
capability principle that *permission to operate* is separate from *permission
to read the key*. Cryptography itself is a Zinux library responsibility; this
phase provides the language *guarantees* around key material.

## 2. Current state

- **S1 library half landed (2026-12-10, `main`).** `lib/vaino/secret.zig`
  provides `Secret(T)`/`Public(T)` (zero-cost, plain Zig 0.16, dual-green).
  Zinux adopted it byte-for-byte (`kernel/crypto/secret.zig`) plus a minimal
  `Grant.psk` adoption, QEMU-verified. The Sema markers + S2 are still open
  (see ledger). Key material outside `Secret` is still plain byte arrays
  (`[32]u8` seeds, AES schedules) with zeroization by convention.
- Zinux `QUANTUM_SECURITY.md` **Step 6** explicitly depends on this phase:
  `Secret<T>`/`Public<T>`, no print/serialize, forced zeroization including
  panic/abort, capability crypto-ops. The whole Phase Q (post-quantum crypto)
  treats Step 6 as the point where "quantum-safety stops being empty if key
  material leaks".
- The other agent is actively landing the crypto primitives that Step 6 will
  protect: `x25519.zig`, `bigint.zig`, `tls13.zig`, `x509_*`, ML-KEM, plus
  `entropy_boot.zig`/`rdrand`/`rtc_cmos` (Step 0 entropy+clock).

## 3. Zinux requirements (the consumer pull)

From `QUANTUM_SECURITY.md` §4 Step 6:

- `Secret<T>`/`Public<T>` on kernel key paths; no print, no serialization.
- Forced zeroization on all paths including panic/abort (distinct from normal
  exit).
- Capability crypto-ops: "sign with this key" granted without the ability to
  read the key's bytes.
- Protection of constant-time implementations from unsafe compiler
  transformations — *without assuming constant-time merely because the code is
  in Väinölang*.

Acceptance (from QUANTUM_SECURITY §4): host test (no copy/print, zeroization
verified); QEMU proof (signer gets a signature but cannot read key bytes);
negative (crash path zeroes the key).

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Language-level `Secret<T>` with taint/flow analysis | **Adopt the type, defer the full taint analysis.** A full secret-taint system is expensive and the kernel needs the *type boundary* first. |
| Library-only `Secret` wrapper | **Adopt as the bootstrap**, but it cannot guarantee zeroization on panic/abort without a language hook. |
| Runtime zeroization on scope exit (drop) | **Partial.** There is no drop semantics (phase-02); zeroization must be *explicit + panic/abort hook*, not implicit destructor. |
| Compiler "constant-time" guarantee via an attribute | **Reject as a guarantee** (grand vision §Phase VIII: never assume constant-time merely from language). Provide a *boundary* attribute at most, documented as best-effort. |

## 6. Proposed architecture

**S1 — `Secret(T)` / `Public(T)` types.** `Secret(T)` wraps a value and:

- forbids `@memcpy`/copy in a way that leaks (copying is restricted to explicit,
  audited `copySecret`/`reveal` calls);
- rejects formatting/`std.fmt`/serialization (a `Secret` value has no
  `format`/`jsonStringify` path);
- carries a `zeroize()` operation and a `reveal()` that returns a
  `Public`/temporary view with an explicit scope.

`Public(T)` is the non-secret counterpart; the boundary between them is the
type boundary. This is a library type first, with a compiler hook for the
parts a library cannot do (see S2).

**S2 — Zeroization-on-panic/abort hook.** The one thing a library cannot do
alone is guarantee zeroization on a panic/abort that unwinds past the `Secret`.
The language provides a *registered-cleanup* mechanism (an explicit
`defer`-like registration the panic path runs) so a `Secret` created with a
registered zeroizer is zeroized even on panic/abort. This is **not** implicit
drop; it is an explicit registration with defined ordering (ties into
`LANGUAGE.md` §4.3 panic/abort rules).

**S3 — Capability crypto-ops (Zinux side, language-typed).** The capability
principle: a capability grants *perform operation*, not *read key*. The kernel
exposes "sign/decrypt with key K" as a capability whose payload is the key
*behind* a `Secret` the callee cannot reveal. The language contribution is
typing the capability payload as `Secret(K)` so the "cannot read" property is
compile-enforced at the ABI boundary.

**S4 — Constant-time boundary attribute (best-effort).** An explicit marker
(e.g. a contextual annotation) that (a) makes constant-time intent visible and
auditable, and (b) *documents* that it is best-effort — the compiler does not
promise constant-time. This is the honest reading of grand vision §Phase VIII:
"must never be assumed".

S1/S2 are language+library; S3 is Zinux with language typing; S4 is a
documentation-grade marker.

## 7. Safety implications

- Compile-time: `Secret` cannot be formatted/serialized/casually copied.
- Explicit: zeroization is registered and ordered; panic/abort runs registered
  zeroizers (S2).
- Best-effort: constant-time (S4) — the compiler does **not** guarantee it; a
  future transform-protection mechanism is a separate research item.
- Unchecked: hardware faults, cold-boot attacks, DMA reads of key memory (those
  are IOMMU/memory-isolation, phase-04/05).

## 8. Performance implications

`Secret(T)` should be a zero-cost wrapper (the value inlines); zeroization is
an explicit `memset`-class operation. The S2 registration adds a small
panic-path cost only when secrets are live. S3/S4: none beyond the existing
capability indirection.

## 9. Compiler complexity

- S1 is a library type; the *formatting/copy* prohibitions may need a Sema
  marker (reject `format`/`jsonStringify` on `Secret`) — small, on existing
  nodes, no new ZIR tag.
- S2 needs a panic-path cleanup hook — this is the largest compiler piece and
  must be designed against `LANGUAGE.md` §4.3's "panic/abort guarantees
  survive" wording. It is contingent, not pre-authorised.
- S4 is a contextual annotation; collision survey required.

## 10. Migration strategy

1. Land S1 as a consumer library; convert `tls13.zig`/`x25519.zig`/Ed25519 key
   paths to `Secret` one module at a time.
2. Land S2 with negative tests (panic past a registered `Secret` zeroizes it);
   this unlocks the QUANTUM_SECURITY Step 6 "crash path zeroes keys" gate.
3. Land S3 at the capability boundary (signing service grants op, not key).
4. S4 ships as documentation first; any transform-protection is phase-09.

Sequencing note: S1/S2 must land *before* Zinux Phase Q Step 6 can close; S3
closes the "cannot read key bytes" acceptance; S4 is non-blocking.

## 11. Validation requirements

- Host: `Secret` copy/print/serialize rejected (compile or runtime per design);
  zeroization verified (memory overwritten); `Public`↔`Secret` boundary.
- Compiler: negative tests for `Secret` formatting; panic-path zeroization.
- QEMU: signer obtains signature but cannot read key bytes (QUANTUM_SECURITY
  Step 6 acceptance); crash path zeroes key (negative).
- Consumer matrix on `exp/p1a-consumer` (no regression) before publishing.

## 12. Abandon/defer conditions

- Defer full secret-taint/flow analysis indefinitely unless a real leak class
  appears (the type boundary is the 80% win).
- Abandon S2 if the panic-path hook would require drop semantics or a new ZIR
  tag (redesign as an explicit per-scope registration only).
- S4 must never be documented as a guarantee; if it is, remove it.

## 13. Decision ledger

- **Accepted:** crypto primitives live in Zinux libraries, not the language;
  capability principle (operate ≠ read); constant-time is never assumed from
  language choice; S1 library half landed (`lib/vaino/secret.zig`, 2026-12-10,
  adopted by Zinux byte-for-byte + `Grant.psk` minimal adoption, QEMU-verified).
- **Proposed:** capability crypto-op typing (S3); best-effort constant-time
  marker (S4).
- **Open:** by-value call arguments (not covered by the store funnel —
  passing a `Secret` by value is currently silent; Zinux passes by pointer
  everywhere, so no in-tree case); struct-literal field init with a live
  `Secret` value (flagged at materialization, which is correct but the
  message points at the store); `@memcpy` exfiltration (needs taint
  analysis, explicitly deferred); the S4 spelling; exact zeroization
  ordering vs. `defer`/panic rules beyond the LIFO contract.
- **Decided (B1, 2026-12-10):** marker = `__vaino_secret` decl, `@hasDecl`
  detection; format guard in `lib/std/Io/Writer.zig::printValue`,
  serialize guard in `lib/std/json/Stringify.zig`, copy gate in
  `src/Sema.zig`.
- **Landed (B2, 2026-12-14, branch `exp/s1-markers`, stage3-s1s2
  `0.16.0-dev.69+3be526b1a`):** all three S1 gates enforced + S2
  `@registerZeroizer` (see S2 verdict above). Validated: 5 new
  compile-error tests green, `lainaa`/`luovuta`/`vaara`/`p1_`/`defer`
  suites green, FULL `test-cases` exit 0 (genuine: 12k+ fresh artifacts;
  wrong-column probe fails), `lib/vaino` 5/5 host tests green, S2 runtime
  proof (`WIPE-PROOF before=2640 after=0`, exit 42). Recorded as `V-4` in
  `LANGUAGE.md` §7. Semantics learned in implementation: (1) the Sema copy
  gate fires before callee-body lib guards for by-value flows, so the
  format/serialize tests assert the copy error (lib guards are
  defense-in-depth); (2) the gate lives in the universal `storePtr2`
  funnel because `const`-inits construct directly into their alloc and never
  emit a store node of their own; (3) `const` bindings materialize lazily —
  a dead `const y = s` trips nothing (correct: no duplication), any
  materializing use trips the gate; (4) S2 needs `lainaa_marker_guard`
  around panic-site lowering so moved-from storage still gets wiped
  (fail-secure); (5) new builtins must be added to the exhaustive
  `AstRlAnnotate` switch (only other exhaustive `BuiltinFn.Tag` switch;
  AstGen/Zcu switches have `else` arms).
- **Deferred:** secret-taint analysis, compiler constant-time guarantee,
  hardware key storage (Zinux responsibility), secure-boot chain (Zinux
  QUANTUM_SECURITY Step 7).

## 14. Concrete implementation plan (S1–S2)

Grounded in the existing compiler machinery (see phase-02 §14; the compiler
source is `lib/std/zig/`).

### S1 — `Secret(T)` / `Public(T)`: library + two Sema markers

**Library half (consumer seam, no compiler change).** `Secret(T)` wraps `T`
inline (zero cost) and exposes only:
- `init`/`deinit` with an explicit zeroize call (not an implicit destructor —
  there is no drop semantics, phase-02 §6);
- `reveal(secret, scope, f)` — runs `f` over a scoped `Public`/pointer view,
  never copies the value out;
- `copySecret(dst, src)` — the *only* copy path, audited and zeroizes `src`
  where the operation is a move.

`Public(T)` is the ordinary counterpart; the boundary is the type name. This
ships today in the seam (`libs/`), dual-green with stock Zig 0.16.

**Compiler half — B1 pin-down (2026-12-10, no rebuild; collision survey clean).**
Correction to the draft above: format dispatch does NOT live in Sema —
`Sema.zig` is `src/` (tree-built) while format dispatch is `lib/std`
(host-prefix-lib-built). The two guards split accordingly, no new ZIR tag:

0. **Marker (decided).** `pub const __vaino_secret = true;` inside the
   `Secret(T)` struct (`lib/vaino/secret.zig`). Collision survey 2026-12-10:
   zero occurrences of `__vaino_secret`/`vaino_secret`/`vainoSecret` in BOTH
   repos; no `Secret` type exists in `lib/std` (only prose comments). Detection
   is comptime `@hasDecl(T, "__vaino_secret")` — no import, no dependency,
   works in std and Sema alike. Zero-cost (comptime decl, layout unchanged).
   Zinux must re-vendor after the marker lands (their copy predates it).
1. **No-format.** Guard at the TOP of `printValue` (`lib/std/Io/Writer.zig:1065`)
   — the single funnel for every format path (`{s}`/`{d}`/`{x}`/`{any}`/`{}`
   /`{f}`/`{?}`/`{!}` plus nested recursion at :1288/:1300/:1315/:1324/:1339
   /:1357/:1364/:1383/:1467). `if (comptime isVainoSecret(T)) @compileError(...)`.
   One comptime branch; non-`Secret` types pay nothing. `{f}` on `Secret` already
   fails (no `format` method) — the guard replaces that with the intended
   diagnostic.
2. **No-serialize.** Same pattern at the top of `stringify` dispatch
   (`lib/std/json/Stringify.zig`, beside the `hasFn(T, "jsonStringify")`
   checks at :400/:420/:449).
3. **No-implicit-copy.** A copy of a `Secret` through a non-`copySecret` path
   (e.g. `const y = x;` where `x: Secret(...)`) is a compile error unless the
   copy is annotated. Conservative v1: flag *any* by-value assignment of a
   `Secret`; refine later to `reveal`-scoped copies only. std CANNOT intercept
   this — it needs `src/Sema.zig` (exact copy/store hook TBD in B2).

### S2 — Registered panic-path zeroization

**Spike verdict (2026-12-11, branch `exp/s1-markers`): FITS — proceed.**
Contingency checks all pass: no new ZIR tag (`@registerZeroizer` arrives as
generic `.builtin_call*`; panic-site emission uses existing call nodes;
`.panic`/`.@"defer"` tags already exist); no drop semantics (explicit
registration drained at explicit points; cross-frame unwinding out of scope);
`BuiltinFn.Tag` is an unconstrained enum (unlike `Zir.Inst.Tag`); spelling
`@registerZeroizer` zero hits in both repos; function-scope hook = AstGen
`fnDeclInner` (lainaa-maps precedent). Honest v1 scope: user `defer` covers
normal/error exits; `@registerZeroizer` covers DIRECT same-function panic;
fail-secure default (ALL registered zeroizers run on panic, no path
filtering); zeroizer contract `fn (*T) void`, no error union, no alloc,
no panic; callee-frame unwinding NOT covered (needs runtime = out of scope).
Operand discipline v1 mirrors lainaa (plain identifier).

The one thing a library cannot do alone is guarantee zeroization when a
panic/abort unwinds past the `Secret`. The design:

1. **Registration, not drop.** A builtin `@registerZeroizer(ptr, comptime fn)`
   (or a contextual form — collision survey first) that appends to a
   function-scope zeroizer list, ordered with `defer`. Lowering is a normal
   `defer`-like emission (no ZIR tag): the zeroizer list is emptied in LIFO
   order on *both* normal return and panic/abort.
2. **Panic-path integration.** The panic/abort lowering (`lib/std/zig/` panic
   path, and the freestanding `panic` handler) runs the zeroizer list before
   unwinding. This is the concrete hook that makes "crash path zeroes keys"
   (QUANTUM_SECURITY Step 6 negative) true.
3. **Ordering contract.** Zeroizers run LIFO; a zeroizer may not allocate or
   panic. This must be pinned in `LANGSPEC.md` (phase-01) against
   `LANGUAGE.md` §4.3's panic/abort wording.

### S3 — Capability crypto-ops (typing only)

No new language feature: the kernel capability payload for "sign with key K" is
typed `Secret(K)`, so the *callee* sees a `Secret` it cannot `reveal`/copy.
The `reveal` capability is held by the *signing service*, not the requester.
This composes S1's type boundary with the existing `CapType` grant model
(phase-04).

### S4 — Constant-time boundary (documentation-grade)

A contextual annotation (spelling TBD, collision survey required) that marks a
function as constant-time *intent*. It is rendered by `zig fmt`, listed by a
lint, and documented as **best-effort only** — the compiler does not promise
constant-time. Any future transform-protection (phase-09) is separate.

### Test/validation deltas vs. phase-02 §14

- Compiler negatives (empirical columns): `secret_format_reject`,
  `secret_serialize_reject`, `secret_implicit_copy_reject`, `secret_zeroize_on_panic`.
- Host positives: `Secret` round-trip via `reveal`; `copySecret` zeroizes source
  on move; zeroizer LIFO order.
- QEMU (QUANTUM_SECURITY Step 6): signer gets signature, cannot read key bytes;
  crash path zeroes the key.

### Sequencing note

S1 library half is unblocked now. The S1 compiler markers and S2 are the
Väinölang-side precondition for Zinux Phase Q Step 6 to close — coordinate the
branch order with the Zinux agent so the compiler lands (or is at least
pinned) before Step 6's QEMU gate runs.
