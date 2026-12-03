# Changelog

Each release lists the changes that can break a program written for the release before it: language rules, standard library names and signatures, and tool options. A changed API gets one line here in the change that makes it.

## v0.3.0 (2026-12-03)

- **Provenance and safety enforcement:** Required `unsafe` to call raw `*fn(...)` and `*mut fn(...)` function pointers, preserved read-only status across nested `Box` and `&mut` derefs behind `&`, added the DN1 lowered-ZIR drop/move/destroy invariant verifier, and closed field-release, aggregate-move, and view-copy provenance gaps (leaving 0 open `known_gap` probes).
- **Compiler, parser, and IR fixes:** Narrowed and sign/zero-extended sub-word integer casts in the `zilc` QBE emitter, added line-numbered declaration errors in `zilc`, handled single-block self-loops in `Verifier.loop_blocks`, auto-dereferenced `Box` through references in `lower_zir`, and reset `SAW_FIRST_DECL` per file with source-byte validation in `fmt`.
- **Verification and fuzzing:** Widened `gen.lua` to 119 core safe-language features and stdlib collections and renewed the release-bar differential fuzzer record against `rustc` (`2,618,597` programs compiled and ran across whole-program and `zbuild` modes with 0 faults or mode-diffs).
- **Breaking changes / migration:** Calls through raw `*fn(...)` and `*mut fn(...)` function pointers now require an `unsafe` block.

## v0.2.0 (2026-11-23)

- **Unified provenance and borrow analysis:** Replaced legacy escape classifiers with origin-set provenance tracking and two-tier liveness, closing all 17 `known_gap` safety-matrix probes from `v0.1.0-alpha` (and 103 `gap_*` probes tracked since `v0.1.0-alpha`, leaving 0 open) and adding `#[unsafe(borrows(*p))]` for held-tie contracts.
- **ZIL verification and IR hardening:** Added `zilc` IR type-checking and CFG drop/stack-escape verification, replaced `bitcast` with `cast`, added `slice_ptr` and `Slice<u8, 'local>` `string_const`, and enabled direct `.zil` root builds in `zbuild`.
- **Language, stdlib, and diagnostics:** Added `--error-limit` and UTF-8/NUL input validation, by-value struct/tuple destructuring, or-pattern binding consistency checks, turbofish arity checks, and `Vec.clear`/`Vec.resize` element dropping.
- **Verification and fuzzing:** Renewed the release-bar differential fuzzer record against `rustc` (2,528,508 programs compiled and run across whole-program and `zbuild` modes with 0 faults or mode-diffs) and expanded the safety matrix to 539 probes across 79 rows.
- **Breaking changes / migration:** In hand-written ZIL, replace `bitcast` with `cast` (`doc/spec/intermediate_language.md`). Functions whose `#[borrows(..)]` omits an inferred borrow must widen the attribute or use `#[unsafe(borrows(..))]` with a `// SAFETY:` comment.

## v0.1.0-alpha

The first release.
