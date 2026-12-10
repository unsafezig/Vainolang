# Phase I — Language Foundations and Independence

> Grand vision §Phase I · Status: **active** · Scope: **Core direction**

## 1. Purpose & scope

Establish the boundary between inherited Zig behaviour and Väinölang-native
semantics, and turn the documentation into an authoritative language
specification. This phase does **not** introduce new memory or type features;
it governs *how* every later divergence is named, recorded, tested and
versioned.

## 2. Current state

Already in place:

- **Finnish-native syntax policy** (`LANGUAGE.md` §3.1, grand vision §3.1):
  native features use `lainaa` / `lainaa mut` / `luovuta` / `vaara`; inherited
  syntax (`const`/`var`/`fn`/`struct`/`enum`) stays unchanged. No English
  aliases in v1.
- **Divergence registry** (`LANGUAGE.md` §7): `V-1` (`vaino` module), `V-2`
  (ownership/borrow/`vaara`), `V-3` (P1a/P1b error-path + disjoint/index/slice),
  `A-1` (`@divCeil`).
- **Source-of-truth order** (`LANGUAGE.md` §1, `AGENTS.md` §3): compiler →
  `LANGUAGE.md` → tests → `AGENTS.md` → `README.md` → Zig knowledge.
- **Cherry-pick ledger** (`docs/VAINOLANG_SYNC.md`): take/defer/reject per
  upstream commit series, with reason + validation.
- **Status vocabulary** (`LANGUAGE.md` §8): `current` / `transitional` /
  `planned` / `candidate`.

Limitations that must remain visible:

- `LANGUAGE.md` describes behaviour, but it is not yet a formal specification:
  it has no normative/grammar split, no versioned statement numbering, and no
  machine-checked conformance linkage.
- There is no language version string that survives beyond `git describe`
  (which makes compiler-side changes invisible to the cache — see AGENTS.md §4).
- The `vaino` module (`V-1`) has drifted: the Zinux `libs/vaino.zig` path
  referenced in `LANGUAGE.md` §7 no longer exists in the current consumer tree
  (only `libs/zinuxabi.zig`). The registry must be corrected to point at
  reality rather than a historical path.

## 3. Zinux requirements

Zinux consumes the language two ways:

1. **Stable divergence contract.** The consumer must know which constructs are
   Väinölang-only (and therefore break stock-Zig parsing) and which are
   dual-green. This is exactly the flipped/unflipped set tracked in Zinux
   `tools/vainolang_flipped.txt` and `tools/check_dual_green.sh`.
2. **Predictable migration.** When `main` eventually flips `.zigversion`
   (Zinux §6 exit gate), the consumer needs a single authoritative statement of
   what changed, in what order, and what may still silently differ.

No Zinux work is blocked by this phase; it reduces the cost of every other
phase.

## 4. Problem definition

- Documentation and implementation drift apart (the `vaino` path is one
  concrete instance).
- There is no stable numbering for normative statements, so tests cannot
  reference "spec §X.Y" and drift checks are manual.
- "Designed vs. enforced vs. transitional" is recorded in prose, not in a
  queryable form, which makes consumer impact analysis error-prone.

## 5. Alternatives considered

| Alternative | Verdict |
|---|---|
| Full formal spec (grammar + denotational semantics) now | **Reject now.** The compiler is still Zig-shaped; a formal spec would be wrong the moment the frontend changes. Formalization is a Phase X/IX outcome, not a Phase I input. |
| Split `LANGUAGE.md` into normative + explanatory | **Adopt** (see §6), but only as a *structure*, not a rewrite. |
| English aliases for Finnish keywords | **Reject** (grand vision §3.1). |
| Auto-generate the divergence table from tests | **Defer.** Useful, but depends on a test manifest that does not exist yet (Phase IX). |

## 6. Proposed architecture

1. **Normative/grammar split.** Introduce `docs/LANGSPEC.md` (normative,
   numbered statements, one file per language area) with `LANGUAGE.md` as the
   explanatory guide that points at it. Statements carry a status tag:
   `[current]`, `[transitional]`, `[planned]`, `[candidate]` — reusing the
   `LANGUAGE.md` §8 vocabulary verbatim.

2. **Statement numbering discipline.** Every normative statement gets a stable
   id (`LS-4.2.3` = area 4.2, statement 3). Tests and negative-case comments
   cite the id, so a change to a statement is a visible event.

3. **Language versioning.** Introduce a `vaino-version` build constant (not a
   `git describe` shortcut) that increments on *semantic* changes only. This is
   a separate value from the compiler cache digest and from the Zinux
   `vaino-version` stamp. The goal is a number the consumer can pin and check,
   independent of the compiler's own build hash.

4. **Registry corrections.** Fix the `V-1` row to describe the *current*
   consumer surface (or mark the module as superseded by `libs/zinuxabi.zig`),
   so the divergence registry never points at a path that no longer exists.

5. **Divergence → design-doc link.** Add a `Design doc` column to the
   `LANGUAGE.md` §7 registry pointing each `V-N`/`A-N` row at the design doc
   that authorized it (this directory).

## 7. Safety implications

None directly. This phase makes *future* safety guarantees auditable by giving
them stable names and statuses. The risk to avoid is opposite: undocumented
implementation behaviour silently becoming language design (grand vision §3.3).

## 8. Performance implications

None at runtime. Compile-time: statement ids and versioning are metadata; they
must not add a cache-invalidation source (the version constant must **not**
participate in the compiler cache digest unless it is a real semantic change).

## 9. Compiler complexity

Minimal. The version constant is a build-system value, not a Sema/AstGen
change, so no world-rebuild economics apply. Statement numbering is
documentation only.

## 10. Migration strategy

- Write `LANGSPEC.md` incrementally, area by area, starting from the areas that
  are already enforced (`vaara`/`lainaa`/`luovuta`/P1a/P1b) because those have
  stable semantics worth pinning.
- Keep `LANGUAGE.md` as the reader-facing guide; do not break existing
  cross-references.
- Correct the `V-1` path against the current Zinux tree.

## 11. Validation requirements

- A `vaino-version` test: two compilers with the same semantic base report the
  same language version; a semantic divergence bumps it.
- A drift check for the `V-1` path (the referenced module must exist in Zinux
  or be marked superseded).
- No compiler behaviour change → full `test-cases` suite stays green (proving
  this phase is documentation + versioning, not semantics).

## 12. Abandon/defer conditions

- Abandon `LANGSPEC.md` if the compiler frontend is still too fluid to pin
  statements (revisit after Phase X's frontend milestone).
- Defer the `vaino-version` constant if the Zinux consumer does not actually
  pin it (a version nobody checks is dead weight).

## 13. Decision ledger

- **Accepted:** Finnish-native syntax, no English aliases; divergence registry
  structure; source-of-truth order.
- **Proposed:** `LANGSPEC.md` normative/grammar split with stable statement ids;
  `vaino-version` language constant separate from cache digest; registry
  `Design doc` column.
- **Open:** whether statement ids are prose-only or machine-checked (depends on
  Phase IX test manifest); whether the `vaino` module is replaced by
  `zinuxabi` or kept as a separate layer.
- **Deferred:** full formal specification (Phase X); auto-generated divergence
  table (Phase IX).
