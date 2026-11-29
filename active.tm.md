# Current Sprint

Open work, in the order it is done, tracked on the orphan `tasks` branch (SPEC-TASKMARK-05). The rules for reading this file, placing a new task and the priority flag are under "Working on tasks" in `AGENTS.md`: this file is one queue, and position is the only statement of order.

**Series rule (2026-11-05, from id:z0071):** a precision fix that removes origins from a set (an exemption, a split, a moved-storage drop) is first measured alone, on top of the task it serves, to show it is needed; and it comes with probes of its sibling routes (the value built inside the callee, returned from a call, packed into a struct beside a view or a raw pointer).

**Header rule (2026-11-17):** the `>` block under a task holds only the fields a tool or the workflow reads: `Created`, `Due`, `Branch`, `Depends`, `Claimed`, `Completed`, `Check-in`, `Context`, first, then a blank line. Every other note (`Found by`, `Placed`, `Routed by`, `Depends note`, `Depends changed (..)`, `Deferred`, `Promoted`, ...) is a bullet below it (`    - **Found by:** ...`). A multi-word `> **Key name:**` line is not a field to `tm`: it continues the field above it, and under `Depends:` every `id:` on it becomes a dependency (SPEC-TASKMARK-06 §4.4.2). `tm validate --strict` checks this.

- [x] +safety +decision +AI-D @provenance Whether a value may own an arena together with views into it id:xtkn1
    > **Created:** 2026-11-28
    > **Branch:** `provenance`
    > **Completed:** 2026-11-28 git:34c7c28

    - **Placed:** in `active.tm.md` at the maintainer's request (2026-11-28) to take up after v0.2.0; first: its answer decides whether P2 is needed by the app.
    - **Found by:** aquaforge-viewer (an SDL sonar player written in Zoril), building its view chooser against `ded90e9` (v0.2.0). It keeps a recording's scan in one arena and the channel being played in another, and replaces each while the program runs. It worked around the refusals with an `unsafe fn` that resets an arena through its header, as `reset_driver_scratch` in `src/driver/module.zrl` does. Since then the app holds the channel data in an owned `Vec<u8>` (safe today); the recording's arena still needs the `unsafe` reset.
    - **Series (2026-11-28):** id:xtkn1 (decision), then P1 id:k8xem, P2 id:w85be, P3 id:yhynn. Any one of id:xtkn1 (if accepted) or P2 lets the app drop its `unsafe`; P3 alone does not (its repro also hits the P2 bound). P3 also lets the driver's `reset_driver_scratch` be checked for removal. Each is a precision change: the series rule above, sibling-route probes and the rejection differential apply.
    - **Build the repros:** `timeout -k 5s 30s ./build/zbuild -I stdlib --hosted -o build/r r.zrl` (with qbe on `PATH` or `--qbe`).
    - **Owner:** the maintainer's decision (a language rule, checked against `doc/vision/why_zoril.md`).

    - **Now:** a struct holding an `Arena` by value together with views into it cannot be built or returned. Repro (refused at `ded90e9` by the return rule, `the returned value holds an address of this frame`, at `load`, and the store rule at `self.cur = load(b)`):

    ```zoril
    // A value that owns an arena together with views into it, replaced as a whole.
    import "mem.zrl";
    import "vec.zrl";
    use mem::Arena;
    use vec::Vec;

    struct Loaded { arena: Arena, data: [u8] }

    #[borrows(a)]
    fn fill(a: &Arena, b: u8) -> [u8] { let mut v: Vec<u8> = Vec.new_in(a); v.push(b); return v.as_slice(); }

    fn load(b: u8) -> Loaded {
        let a = Arena.new(4096).unwrap();
        let d = fill(&a, b);
        return Loaded { arena: a, data: d };   // moving an Arena does not move its memory
    }

    struct Player { cur: Loaded }

    impl Player {
        fn switch(self: &mut Player, b: u8) { self.cur = load(b); }   // the old arena and its views go together
    }

    fn main() -> i32 {
        let mut p = Player { cur: load(1) };
        p.switch(2);
        p.switch(3);
        return p.cur.data[0] as i32 - 3;
    }
    ```
    - **Why it is sound:** an `Arena`'s memory is an mmap behind a header pointer, so moving the `Arena` value does not move what the views address. The views stay valid while the value lives, and replacing the whole value drops the old arena with its views. Related probe named in `doc/design/provenance.md`: `arena_in_struct_by_value_local_refused.zrl`.
    - **Decide:** whether views into an arena held by value in the same struct are allowed (the views' origin is the struct's own arena, not a frame address); what, if anything, marks such fields; and the limits: a view must not be handed out to outlive the struct, a field-by-field move of the arena out of it stays refused, and a field overwrite of the arena alone (`l.arena = Arena.new(..)`) releases the views. If allowed, file the implementation as its own task after this one. If refused, say so in `doc/design/provenance.md` and name P2 as the safe spelling.
    - **Decided (maintainer, 2026-11-28): accepted.** A struct (or tuple) may hold an owner by value together with views into the owner's out-of-line storage (an `Arena`'s mapping, a `Vec`'s buffer), and be built, returned and replaced whole. Limits: a view taken out of the value keeps the value borrowed (moving, dropping or releasing it conflicts); the owner cannot be moved out field by field (already refused: "cannot move a field that needs dropping out of a value"); freeing, resetting or overwriting the owner's field while the value's views are live conflicts; replacing the whole value drops the owner with its views. A view of the owner's slot (`&a`, a `&Arena` handed back by `fn id(a: &Arena) -> &Arena`) never moves with it. The design note goes into `doc/design/provenance.md` with the implementation.
    - **Found while probing the decision (2026-11-28): a hole on `main` (v0.2.0).** Moving an owner into a struct, tuple or array literal beside a view of its own storage is accepted today in one body (`let l = Loaded { arena: a, data: fill(&a, 7) }`), but the view's borrow stays on the moved-from local `a`. So freeing, resetting, overwriting or moving the owner through the aggregate conflicts with nothing, and the view reads freed memory. Recorded as `known_gap` probes `gap_104` to `gap_108` (`bench/safety_matrix/probes/`, branch `gap-owner-in-literal`, commit `34c7c28`): a `Vec` freed through the field reads a reused buffer (exit 77), an arena field overwritten or the aggregate moved into a callee faults, and a rebound aggregate's reset reads poison. Fixed by id:b16hj, which the implementation id:pab50 depends on, since the accepted rule makes this shape first-class.
    - **Completed (2026-11-28):** the decision above (accepted, by the maintainer); `git:34c7c28` is the commit recording the hole the probing found. No code change belongs to this task.

- [x] +safety +AI-D @main Borrows of an owner follow it into the aggregate it is moved into (closes gap_104 to gap_108) id:b16hj
    > **Created:** 2026-11-28
    > **Branch:** `gap-owner-in-literal` (off `main`; merges into `main`, the hole is in v0.2.0)
    > **Completed:** 2026-11-28 git:c60349a

    - **Placed:** directly after id:xtkn1, whose probing found it; before id:pab50, which it blocks.
    - **Found by:** id:xtkn1 (see its "Found while probing" bullet). Probes `gap_104` to `gap_108` (commit `34c7c28`), each `known_gap` with its `// observed:` outcome.
    - **Fix in progress (branch `gap-owner-in-literal`):** `move_owner_borrows` in `src/check_zir.zrl` re-roots every borrow of a moved owner at the field it lands in (`w.v`, `l.arena`, `t.0`), after `check_let`'s inheritance. All five probes are then refused. A whole move of the value must carry its own views with it (`is_borrowed_by_other`: a borrow the moved local holds of itself), or the local `let l = Loaded { arena: a, data: d }` that is accepted today is refused at the temporary-to-local hop. The `derived` flag cannot tell which views may be carried: an arena view made through `#[borrows(a)]` is not derived (the arena's memory is named `Frame(a)`, the same origin as its slot), while a `Vec`'s `as_slice()` is. The carry rule needs a type test instead: the value's owner fields are standard out-of-line owners (`Arena`, the collections, `Box`), and no other field's type can address an owner's slot (no reference, slice or pointer to a type that owns storage, no `fn` value, no type parameter, no raw pointer).
    - **Checks:** C1 `gap_104` to `gap_108` refused (flip each to `compile_reject`, remove the Known gaps entries and the `doc/SAFETY.md` §6 bullet). C2 the local form `let l = Loaded { arena: a, data: fill(&a, 7) }; return l.data[0] as i32 - 7;` still compiles and exits 0 (it does at `ded90e9`), and so does moving `l` whole into another local and reading `m.data`. C3 a view of the owner's slot carried in the value (`(a, id(&a))` with `fn id(a: &Arena) -> &Arena`), then the value moved, stays refused. C4 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, quoting `Total:`, and every program the change newly refuses that the base accepts, with why. C5 with `move_owner_borrows` taken out, C1 fails.
    - **Fix (2026-11-28, `c60349a` on `gap-owner-in-literal`, after the probes `34c7c28`):** `move_owner_borrows` (called from `check_let`) re-roots every borrow of a moved owner (a whole local whose type owns storage) at the field it lands in (`w.v`, `l.arena`, `t.0`; the whole destination for an array element, an enum payload or a box). `is_borrowed_by_other` lets a whole move carry the borrows the moved local holds of itself when they are derived or when `views_stay_valid_moved` clears the value's type: every part is a primitive, a reference or slice to a non-owner it clears, a standard out-of-line owner (`Arena`, `Vec`, `String`, `ByteVec`, `HashMap`, a box) whose type arguments it clears, or a non-`Drop` struct, tuple, array or enum of those. A raw pointer, a `fn` value, a type parameter or a user `Drop` type is not cleared.
    - **Awaiting review:** re-run the five probes, `owner_in_literal_moved_whole_accepted.zrl`, `vec_owner_in_literal_moved_whole_accepted.zrl` and `owner_in_literal_slot_view_moved_refused.zrl`, and probe the sibling routes not yet covered: an owner moved into an enum variant beside its view (`Option.Some((a, d))`), an owner moved by assignment into an existing aggregate's field (`l.arena = a2` with `a2`'s views: `check_assign` does not call `move_owner_borrows`), and a carried view whose type is cleared but which a stdlib method could point into an owner's private slot fields. The merge into `main` is the maintainer's.
    - **Checks (2026-11-28, on `c60349a`):** C1 `gap_104` to `gap_108` flipped to `compile_reject` (each refused at the release, overwrite or move: "cannot mutably borrow 'w.v'", "cannot assign to 'l.arena' because it is borrowed", "cannot move borrowed value 'l'"/'t'), their Known gaps entries and the `doc/SAFETY.md` §6 bullet removed; `sh scripts/run_safety_matrix.sh` within `make test`. C2 `tests/language/memory/provenance/owner_in_literal_moved_whole_accepted.zrl` (the local form, moved whole into `m`, exit 0) and `vec_owner_in_literal_moved_whole_accepted.zrl` pass. C3 `owner_in_literal_slot_view_moved_refused.zrl` (`R { arena: a, r: id(&a) }` moved) refused with "cannot move borrowed value". C4 `make test`: `Total: 4143 run, 4143 passed, 0 failed, 6 skipped (145.0s)`; `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=main` passed: `reject-diff: base verdicts: fresh (no cache)`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 10 newly refused, of 69184 programs against ded90e9ce57c5e5e21390f5df3a572eec388743b` (the ten are the five probes, whole-program and under zbuild), "All mutations caught." (48 targeted; M93's pattern kept matching by keeping `if self.borrow_counts(b, state, locals)` the first condition), self-hosting fixpoint identical, `fuzz-calibrate` 23 in their fixed state. C5 with `move_owner_borrows` disabled (an early return), all five probes compile again (`zoril --emit-zil`). The fuzz record (`bench/fuzz/README.md`) is stale for this change to `src/`; the `fuzz-record` step was skipped (no `rustc` on this host).

- [x] +safety +AI-D @provenance A view copied out of a value that owns its storage keeps the value borrowed (closes gap_109, gap_110) id:15mb7
    > **Created:** 2026-11-29
    > **Branch:** `provenance` (off `gap-owner-in-literal`, which has id:b16hj; the holes are in v0.2.0 too)
    > **Completed:** 2026-11-29 git:674bf5e

    - **Placed:** before id:pab50, which it blocks: once a call can return a value that owns an arena with views into it, every caller holds such a value with no recorded borrow, which is the route these probes take.
    - **Found by:** id:pab50's sibling-route probes (2026-11-29), against `c60349a`. Probes `gap_109` (a view copied out of a by-value parameter `l: Loaded`, then `@drop(l)`: exit 92 where the view held 7) and `gap_110` (`fn view_of(l: Loaded) -> [u8] { return l.data; }`: exit 92), both `known_gap`, both accepted by `c60349a` built in a scratch worktree (`build/basewt`).
    - **Cause:** two halves of one rule. Liveness: a copy of a view field (`let s = l.data`) inherits the borrows `l` holds, and a by-value parameter or a call result holds none, so nothing ties `s` to `l`. Provenance: a read of `l.data` yields `O(l)`, what `l` holds as addresses, never `S(l)`, the storage it owns, so the view of `l`'s own arena carries no `Frame` and passes the return rule.
    - **Do:** (1) liveness: a view copied out of an aggregate that owns storage (a struct, tuple, array or enum, not a standard owner) takes a shared borrow of the outermost such aggregate after the read's last pointer step; behind a pointer only for a type `views_stay_valid_moved` clears; not for a copy within one value (`r.key = r.source_sha`, which `tools/zbuild` does). (2) provenance: a view read out of such an aggregate holds what it owns, `S`, as addresses (`os_read`, `walk_in_owner`).
    - **Fix (2026-11-29, `674bf5e`, after the probes `77a41d4`):** `borrow_view_owner` (called from `check_let` and from `check_assign` into a local or its field) and `os_read`'s `walk_in_owner`, with `os_views_stay_valid_moved` as the origin sets' twin of the type test. A view is a reference or a slice (`type_holds_reference_no_pointer`, not a `fn` value) on both sides: the first cut, which took every type that can carry an address, refused `return w.a` for an `i64` field (`test_drop_glue.zrl` and five more), a raw pointer copied out of a `Drop` owner (`raw_ptr_from_dropped_owner_accepted.zrl`) and a `fn` element called out of an owning tuple (`fn_value_owned_tuple_capture_call_accepted.zrl`).
    - **Checks (2026-11-29, on `674bf5e`):** C1 `gap_109` refused at `@drop(l)` ("cannot drop value 'l' while it is still borrowed"), `gap_110` by the return rule; both flipped to `compile_reject`, their Known gaps entries and the §6 bullet removed. C2 `tests/language/memory/provenance/view_out_of_owner_param_then_moved_refused.zrl` ("cannot move borrowed value 'l'"), `..._then_reset_refused.zrl` ("cannot mutably borrow 'm.arena' while it is already borrowed"), `view_out_of_owner_behind_ref_then_overwritten_refused.zrl` ("cannot assign to 'p.cur' because it is borrowed"), `view_out_of_owner_param_through_ref_returned_refused.zrl` (return rule); `view_out_of_owner_param_used_live_accepted.zrl` exits 0. C3 `make test`: `Total: 4157 run, 4157 passed, 0 failed, 6 skipped (146.7s)`; `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=c60349a` passed: `reject-diff: base verdicts: fresh (no cache); base front end 114 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 4 newly refused, of 69186 programs against c60349af3d1c3fc130f3de5e744c78922162b58c` (the count of the two flipped probes, whole-program and under zbuild; the run's per-program report is deleted with its work directory, so the four were not listed one by one), "All mutations caught.", `fuzz-calibrate: all 23 calibration programs are in their fixed state`. C4 with `borrow_view_owner` returning at once and `owner_view` forced false, both probes compile again (`zoril --emit-zil`). The fuzz record is stale for this change to `src/` (`fuzz-record` skipped: no `rustc`).
    - **Found beside it (not fixed here):** since id:b16hj a local holding views of its own arena (`let mut p = Player { cur: Loaded { arena: a, data: d } }`) cannot be mutably borrowed (`&mut p`: "cannot mutably borrow 'p' while it is already borrowed", the borrow being `p`'s own of `p.cur.arena`); a value received from a call or a parameter can. An over-refusal, not a hole.
    - **Checks:** C1 `gap_109` and `gap_110` refused (flip each to `compile_reject`, remove the Known gaps entries and the `doc/SAFETY.md` §6 bullet). C2 the siblings refused: the view copied out then the value moved into a callee, the owner field reset (`l.arena.reset()`), the value overwritten through a `&mut` (`p.cur = ..` while `p.cur.data` is copied out), the view read through a local reference (`let r = &l; return r.data`). C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, with every newly refused program and why. C4 with each half taken out, its probe compiles again.

- [x] +safety +AI-D @provenance A value that owns an arena with views into it can be returned and stored whole id:pab50
    > **Created:** 2026-11-28
    > **Branch:** `provenance`
    > **Depends:** id:b16hj
    > **Completed:** 2026-11-29 git:1aaccf6

    - **Placed:** after id:b16hj, on which it depends.
    - **Do:** the return and store rules accept a value that owns an arena (or another standard out-of-line owner) together with views into it, under the limits id:xtkn1 records: r3 in id:xtkn1 compiles and exits 0, and `self.cur = load(b)` replaces the old value whole. Write the rule into `doc/design/provenance.md` §3 beside the `S(L)` paragraph, and flip `arena_in_struct_by_value_local_refused.zrl` only if its shape is the accepted one (it stores a view out of a local struct that dies: it must stay refused).
    - **Then:** aquaforge-viewer drops its `unsafe` arena reset (its task id:tq53r).
    - **Checks:** C1 r3 compiles and exits 0. C2 the refused shapes stay refused: a view returned out of a value that is dropped, a view of a different local arena returned beside the owner, `(a, id(&a))` returned. C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, with the differential's accepted list and why each is sound. C4 with the rule taken out, C1 fails.
    - **Fix (2026-11-29, `1aaccf6` on `provenance`, after id:15mb7 `674bf5e`):** `os_drop_owned_frames` in the return rule and in the store rule for a value stored through a pointer, with `os_moved_into` (the locals that moved whole into the value, followed back through lets and literals) and the move type test's twin `os_views_stay_valid_moved`. The rule, and the two cuts the suite refused, are in `doc/design/provenance.md` §3, _A value that owns its views' storage_: taking `S(X) ⊆ S(v)` alone as proof of a move accepted `vec_wrap_slice_returned_refused.zrl` and `vec_arena_element_returned_refused.zrl` (a call's result holds an argument's storage in its `S`), and exempting a collection's whole `S` accepted the new `owner_built_in_param_arena_returned_refused.zrl`, which then faulted (a `Vec` in a by-value arena parameter returned without the arena). `arena_in_struct_by_value_local_refused.zrl` is not the accepted shape (it stores a view out of a local struct that dies) and stays refused, unchanged.
    - **Checks (2026-11-29, on `1aaccf6`):** C1 `tests/language/memory/provenance/owner_with_views_returned_and_replaced_whole_accepted.zrl` (r3: `load` returns `Loaded` whole, `self.cur = load(b)` twice) exits 0; so does `owner_with_views_returned_in_tuple_and_option_accepted.zrl`. C2 refused by the return rule: `owner_with_views_view_out_of_result_returned_refused.zrl` (`let l = load(7); return l.data;`), `owner_with_views_other_arena_returned_refused.zrl`, `owner_with_slot_view_returned_refused.zrl` (`R { arena: a, r: id(&a) }`), `owner_built_in_param_arena_returned_refused.zrl`, `user_owner_slot_ref_returned_refused.zrl`; sibling probes (in `/tmp`, run with `zbuild`) refused too: a by-value parameter's view returned, the view read through `&l` and returned, the value rebound then its view returned, a by-value arena parameter rebound and returned with a view (`let a = p;`), the view copied out then the value moved into a callee, `l.arena.reset()` while the view is live, `p.switch(2)` while `p.cur.data` is copied out; accepted: `f(p: &mut Player) { p.cur = load(3); }`. C3 `make test`: `Total: 4171 run, 4171 passed, 0 failed, 6 skipped (147.5s)`; `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=674bf5e` passed: `reject-diff: base verdicts: fresh (no cache); base front end 113 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 0 newly refused, of 69186 programs against 674bf5e9828446d21b755b9ed7704d867ee640a4` (no program of the corpus changes; the newly accepted shapes are the new tests, not in the base), "All mutations caught.", `fuzz-calibrate: all 23 calibration programs are in their fixed state`. C4 with `os_drop_owned_frames` returning at once, r3 is refused again at the return and the store (`zoril --emit-zil`). The fuzz record is stale for this change to `src/` (`fuzz-record` skipped: no `rustc`).
    - **Fix after completion (2026-11-29, `bcc6521`):** the summary was read from the result's sets as they grew pass by pass, while the return rule checked the settled sets; an arena bound by a `match` arm (not `unwrap()`) settles a pass later, so its `Frame` stayed in the result from an early pass. The return was accepted, but callers storing the value whole were refused ("cannot trace"). Found by aquaforge-viewer (id:tq53r there). The final pass now clears and rebuilds the result's sets. Test `owner_with_views_match_bound_arena_stored_accepted.zrl` (refused without the fix, exits 0 with it). `make test`: `Total: 4173 run, 4173 passed, 0 failed, 6 skipped (148.1s)`; `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=1aaccf6` passed: `reject-diff: base verdicts: fresh (no cache); base front end 114 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 0 newly refused, of 69186 programs against 1aaccf691ea61f5078549f2850f785e1f92d9fda`, "All mutations caught.", `fuzz-calibrate` 23 in their fixed state.
    - **Left refused (over-refusals, id:em1j0):** a heap `Vec` returned beside its own `as_slice()` view; a value built in the body and stored through a pointer whole (`*out = Loaded { arena: a, data: d }`: the literal temporary goes out of scope still borrowed); a by-value `Arena` parameter returned with views into it.

- [x] +safety +AI-D @provenance An integer stored through a declared `#[stores(..)]` edge is not a borrow of where it was read id:g4r8d
    > **Created:** 2026-11-29
    > **Branch:** `provenance`
    > **Completed:** 2026-11-29 git:2b8dcfc

    - **Found by:** aquaforge-viewer (an SDL sonar player written in Zoril), adding seek to its player on `provenance` at `bcc6521` (its `.tasks/zoril_handoff.tm.md`, moved here 2026-11-29). The player keeps `usize` sample offsets read from a channel's pings in a `Vec<Entry>`; any method that pushes one cannot be followed by a call that frees the pings in the same function, so the app does the seek in a later step and keeps `Entry.ref_len` as `u32`. Once this lands both can go back to the plain spelling.
    - **Placed:** at the top of `future.tm.md`'s "Deferred precision rules of the provenance series", which takes up a deferred rule once user code shows its class. It is not in `active.tm.md` because nothing there depends on it and the app has a workaround; promoting it is the maintainer's call.
    - **Promoted (2026-11-29, by the maintainer):** moved to `active.tm.md`, first in the queue (before id:em1j0). Of the open Zoril work, this is the only refusal that bends aquaforge-viewer's code today: a seek asked for in the key handler has to be done later in `step`, and `Entry.ref_len` is held as `u32`. The app's task id:jgkrp undoes both once this lands. id:em1j0 and the P1 to P3 series block nothing in the app now.
    - **Now:** the over-refusal `doc/design/provenance.md` names under Z-0071. An integer stored in the body records no edge, but a declared `#[stores(..)]` edge (here `Vec.push`) is recorded whatever the stored argument's type, "kept until a task prunes integer arguments there with its own differential". The refusal shows up in liveness: the caller is taken to hold a borrow of the receiver at the pushing call. Repro (refused at `bcc6521`: `28:5: error: cannot mutably borrow 'p' while it is already borrowed`, `27:5: note: borrow of 'p' taken here`):

    ```zoril
    // A usize offset copied out of one Vec's element and pushed into another is counted as a
    // borrow of the first, so freeing the first afterwards is refused, though no address is kept.
    import "vec.zrl";
    use vec::Vec;

    struct Ping { t: u32, off: usize }
    struct Entry { off: usize }
    struct Player { pings: Vec<Ping>, entries: Vec<Entry> }

    impl Player {
        fn push_ping(self: &mut Player, i: usize) {
            let p = match self.pings.get(i) { Option.Some(p) => *p, Option.None => { return; } };
            self.entries.push(Entry { off: p.off });
        }
        fn replace(self: &mut Player) {
            self.pings.free();
            self.pings = Vec.new();
        }
    }

    fn main() -> i32 {
        let mut p = Player { pings: Vec.new(), entries: Vec.new() };
        p.pings.push(Ping { t: 0, off: 3 });
        p.push_ping(0);
        p.replace();
        return (p.entries.len() as i32) - 1;
    }
    ```

    - **Checked at `bcc6521` (2026-11-29, `zbuild -I stdlib --hosted`):** the repro is refused as above. Accepted: `u32` for both `off` fields (narrow scalars carry no origins); `(p.off as u32) as usize`; pushing a constant; `replace()` without `self.pings.free()`; the same value stored in the body (`self.last = Entry { off: p.off }` into an `Entry` field, no `Vec.push`), which confirms it is the declared edge. Also refused: a bare `usize` pushed into a `Vec<usize>` (`self.entries.push(p.off)`), the same class without the struct.
    - **Do:** at a call through a declared `#[stores(a -> b)]` edge, drop the edge when the stored argument's type holds only integers at any depth (the test id:z0087 uses for results: `Entry { off: usize }` holds no pointer, slice, box or `fn` value). Decide whether a `ParamAddr` tie (`p as usize` of a frame address) keeps the edge, as it does in the result rule; either way `int_store_through_call_accepted.zrl` and `int_store_in_body_refused.zrl` stay as they are, and the Z-0071 paragraph in `doc/design/provenance.md` is rewritten to say what is still refused. This removes origins, so the series rule applies: measure it alone, and probe the sibling routes (a struct holding an integer beside a slice or a raw pointer must keep the edge; the integer built in the callee; returned from a call).
    - **Check:** the repro and its `Vec<usize>` twin compile and exit 0; `make test`; `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, listing every newly accepted program; `--provenance=warn` over `src/`, `tools/` and `tests/` before and after, listing what flips.
    - **Cause (2026-11-29):** not the liveness pass's own reading of the declared edge at the `push` call, but the provenance call rule (`os_call`): `os_summary_store_effects` at `self.entries.push(..)` recorded `store ParamContents(0) -> Param(0)` with `OS_EDGE_REF` in `push_ping`'s summary, and liveness in `main` reads that `REF` edge as `p` borrowing itself at `p.push_ping(0)`. Ruled out: dropping the integer argument in `check_call_stores_escapes`'s declared branch alone; with only that edit the repro is still refused, and with only the `os_call` edit the repro, its twin and the same shape in one body (`offs.push(p.off); pings.free();`) are all accepted, so the liveness edit was not kept.
    - **Fix:** in `os_call`, a stored argument named only by the declaration (`stores_declared_from` bits the body or old summary does not have) is dropped from the store mask when its type holds no pointer at any depth (`os_holds_pointer`, already used by the unknown-call path and the integer result rule). **ParamAddr decided:** dropped too, whatever the integer's origins (`v.push(&b as *u8 as usize)` into a caller's Vec is accepted), the same boundary as a store in a callee's body (`int_store_through_call_accepted.zrl`): the caller made the integer, and a pointer of it needs `unsafe`. Reproducers are the tests `int_struct_pushed_through_declared_stores_accepted.zrl` (the repro), `int_pushed_through_declared_stores_accepted.zrl` (twin), `int_address_pushed_through_declared_stores_accepted.zrl`; kept refused: `int_beside_slice_pushed_refused.zrl`, `int_beside_raw_pointer_pushed_refused.zrl`. With the base compiler (`bcc6521`) the three accepted tests are refused (the two `push_ping` ones by liveness, the address one by the call store rule), and the two refused ones refused by the call store rule as now.
    - **Siblings probed (2026-11-29, `build/g4r8d/`, `zbuild --hosted`):** accepted: the integer computed by a call (`offs.push(off_of(p))`, `off_of(p: &Ping) -> usize`), the integer built in a callee that pushes it (`rec(&mut offs, p)` pushing `Entry { off: p.off + 1 }`), then `pings.free()`. Refused as before: a slice view of a live `Vec` pushed inside an `E { off, s }` then the source freed ("cannot mutably borrow 'src'").
    - **On `--provenance=warn`:** the flag no longer exists (removed in `a1d539f`); the rules are always errors, so the roots building with both compilers is the before/after of `src/` and `tools/`, and the rejection differential is that of `tests/`.
    - **Completion (2026-11-29, `2b8dcfc` on `provenance`):** checks answered on `2b8dcfc`, both runs made after the last edit to compiled code.
      - _Repro and twin:_ `int_struct_pushed_through_declared_stores_accepted.zrl` (the repro) and `int_pushed_through_declared_stores_accepted.zrl` (the `Vec<usize>` twin) exit 0 in `make test`; `zbuild -I stdlib --hosted` on `build/g4r8d/repro.zrl` and `twin.zrl`: `exit=0`. Taken out (the base compiler `bcc6521`, `build/g4r8d/zoril.base`): both refused, `error: cannot mutably borrow 'p' while it is already borrowed`.
      - _`make test`:_ `Total: 4187 run, 4187 passed, 0 failed, 2 skipped (150.5s)`.
      - _`REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=bcc6521`:_ exit 0; `reject-diff: base verdicts: fresh (no cache); base front end 114 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 0 newly refused, of 69186 programs against bcc6521c98a977ed860130f2e747b78203d95a45` (no program of the base corpus changes; the newly accepted shapes are the three new `_accepted` tests, not in the base), "All mutations caught.", `[PASS] fuzz-calibrate: all 23 calibration programs are in their fixed state (21 refused, 2 accepted with one drop)`, "All performance thresholds within tolerance of baseline." One unrelated line: `[FAIL] zig did not succeed (exit 1)`; this host's `zig` rejects `bench/cross_lang/array_loop/array_loop.zig:2:34` ("binary operator '*' has whitespace on one side, but not the other"), and the gate skipped that comparison row.
      - _`--provenance=warn`:_ not run; the flag is gone, see above. `src/`, `tools/zilc` and `tools/zbuild` build with the changed compiler (the preflight's clean-tree build and fixpoint).
      - _Sibling routes:_ see "Siblings probed" above, and the two `_refused` tests (refused before and after).
      - The fuzz record is stale for this change to `src/` (`bench/fuzz/README.md`).
      - Follow-up for aquaforge-viewer: its id:jgkrp (seek in the key handler, `Entry.ref_len` back to `usize`) can go ahead on `provenance` at `2b8dcfc`.

- [x] +safety +AI-D @provenance Releasing the owner field of a value that holds views into it conflicts with those views (closes gap_111 to gap_113) id:4da3v
    > **Created:** 2026-11-29
    > **Branch:** `provenance`
    > **Completed:** 2026-11-29 git:5e7f8de

    - **Found by:** id:em1j0, probing whether item (3) (a local built from a literal, `&mut p` refused because `p` borrows `p.cur.arena`) is safe to accept. It is not, and the shape it would admit is already reachable another way: a value returned whole by a call (since id:pab50, `1aaccf6`) holds no borrow of its own arena field, so nothing guards the field. Recorded as `known_gap` probes `gap_111` to `gap_113` (`411da01`). The route is on `provenance` only (`1aaccf6` is not on `main`).
    - **Placed:** directly before id:em1j0, which it blocks: em1j0's item (3) would add a second route into this class (a literal-built local passed as `&mut`), and its item (1) a third (a `Vec` beside its own view, where `v.free()` is the release).
    - **The hole (at `2b8dcfc`, `zbuild -I stdlib --hosted`):** with `Loaded { arena: Arena, data: [u8] }` and `load(b)` returning `Loaded { arena: a, data: fill(&a, b) }` whole: `fn f(l: &mut Loaded) -> i32 { l.arena.reset(); let _w = fill(&l.arena, 9); return l.data[0] as i32; }` returns 9 where the view held 7 (`gap_111`); `p.cur.arena = Arena.new(4096).unwrap()` through `&mut Player` then `p.cur.data[0]` faults (`gap_112`); `let mut l = load(7); l.arena.reset(); ..; l.data[0]` in one body returns 9 (`gap_113`). Refused, as it should be: a view copied out first (`let s = l.data; bad(&mut l); s[0]`: "cannot mutably borrow 'l' while it is already borrowed", from id:15mb7).
    - **Route class:** a release (`reset`, `reset_to`, `arena_free`, `free`, an overwrite that drops) of the owner field of an aggregate that also holds views into the owner's storage, with the views read through the aggregate afterwards. The decision (id:xtkn1) requires it to conflict: "freeing, resetting or overwriting the owner's field while the value's views are live conflicts".
    - **Do first (decision):** where the conflict comes from. Two candidates: (a) per value, as a local's own self-borrow (what id:b16hj gives a literal-built local, `p` borrowing `p.cur.arena`), given also to a value bound from a call result or a parameter whose type holds an owner beside a view; but it would refuse `&mut p` for those too (em1j0 item 3) and cannot be seen inside a callee given `&mut Loaded`. (b) A type-based rule: a release of a field whose enclosing aggregate type also holds a view field is refused unless the whole aggregate is replaced (a release followed by overwriting every view field may be accepted later, as a separate precision change); this works through a `&mut` parameter. A callee with `&mut Loaded` needs (b) or a summary; probe both against `p.switch(2)` (`self.cur = load(b)`, the whole replacement, which must stay accepted) and `p.cur = load(2)` on a local.
    - **Decided (maintainer, 2026-11-29): (b).** It matches what Rust developers know from `self_cell`/`ouroboros`: the owner is frozen while its dependents exist, `&mut` to the whole value still works, and the value changes by whole replacement; the error is at the release, not at an unrelated `&mut p`. (a) is out: it cannot see a release inside a callee given `&mut Loaded`, so closing `gap_111`/`gap_112` under it means refusing every `&mut` to such a value, `p.switch(2)` included. Accepted cost: the type cannot tell which arena a view points into, so a release is refused even when the view field points elsewhere; reset-then-overwrite-every-view stays refused for now (a later precision change). With (b) in place, em1j0's item (3) (`&mut p` of a literal-built local) no longer guards anything and can be taken up there.
    - **Implementation, first cut refused (2026-11-29):** the rule at `&mut` creation (`check_borrow_creation`) closed `gap_111` to `gap_113` but refused the compiler's own `src/` (`src/pair_map.zrl:65:9: error: cannot mutably borrow 'self.buckets': 'self' holds views beside it ...`, also `src/ast.zrl`, `src/check_zir.zrl`): every `push` into a `Vec` field beside a slice field. `push` is no release (it bump-allocates and keeps the old buffer, `stdlib/vec.zrl` `push`), so the rule moved to the release checks: `check_arg_release` (a call whose summary releases the argument) and `check_assign`'s overwrite of a type that drops, each also through a local holding `&mut` to the owner. After it, a `Vec` sibling still counted as a view beside every owner (its `anchor: Option<&Arena>`), refusing `self.pings.free()` in `int_pushed_through_declared_stores_accepted.zrl`; the view test now depends on the released owner: beside an arena a collection counts whole, beside a heap owner only its element type. Then `self_method_store_called_twice_accepted.zrl` (frees `p.buf` after the last read of `p.tok`) was refused: the release is now refused only while the holder may be read afterwards (behind a pointer always; a local while `is_live`). The new check runs after the existing borrow conflicts, so `unknown_fn_self_store_then_free_rejected.zrl` keeps its diagnostic.
    - **Found while implementing: the `Vec` route is open at `2b8dcfc` too.** `VL { v: Vec<u8>, s: [u8] }` built in a local from `v` and `v.as_slice()`, moved by value into a callee (`let mut y = x; y.v.free(); y.s[0]`) or passed as `&mut VL` (`x.v.free(); x.s[0]`): both accepted and SIGSEGV (`build/em1j0/vf1.zrl`, `vf2.zrl`). Same route class; closed by the same rule, kept as probes `435_vec_freed_beside_own_view_by_value_param.zrl` and `436_vec_freed_beside_own_view_mut_param.zrl` (accepted by `build/g4r8d/zoril.new`, the `2b8dcfc` compiler; refused now).
    - **C3 sibling routes (2026-11-29, `build/em1j0/r_*.zrl`, `zbuild --hosted`):** refused ("holds views beside it that may point into its storage"): `reset_to` of a mark, a tuple `(Arena, [u8])` returned whole, the value two structs deep (`g.p.cur.arena.reset()`), the value behind a `&mut` field of another struct (`h.r.arena.reset()` through `&mut H`), a reset through `let r = &mut l.arena`, an overwrite through it (`*r = Arena.new(..)`), a generic callee `rr(a: &mut Arena)` given `&mut l.arena`, a by-value parameter rebound then reset, a whole `p.cur = load(2)` through `&mut P2` while a sibling `P2.other: [u8]` is a view; each but the last two is a test `owner_*_refused.zrl` under `tests/language/memory/provenance/`. `@drop(l.arena)` is refused already ("@drop requires an owned local variable, not a projected place"). Accepted: `p.switch(2)` and `p.cur = load(3)`; more allocation in the arena (`fill(&l.arena, 9)` then reading `l.data`). Refused, over-refusals kept (in `doc/design/provenance.md`): a reset after the views' last read when the local's arena drops at scope end (the drop is a use, so the local is live), and `l.arena.reset(); l = load(8);`.
    - **Completion (2026-11-29, `5e7f8de` on `provenance`):** the rule as decided, (b), in `owner_frozen_by`, `holds_view_beside`, `is_view_holder`, `check_release_frozen` and `holder_may_be_read` (`src/check_zir.zrl`), described in `doc/design/provenance.md` §3, _A release of an owner beside its views_. Both runs below were made on `5e7f8de`, after the last edit.
      - _C1:_ `gap_111` to `gap_113` refused (`cannot release 'l.arena': 'l' holds views beside it that may point into its storage; replace 'l' whole instead`; `cannot overwrite 'p.cur.arena': 'p.cur' holds ...`), flipped to `compile_reject`, their Known gaps entries and the `doc/SAFETY.md` §6 bullet removed (both files equal their state before `411da01`); `sh scripts/run_safety_matrix.sh`: `All probes complete: 551/551 passed. Mismatches: 0`.
      - _C2:_ `owner_with_views_*_accepted.zrl` pass in `make test` (below), `p.switch(2)` included.
      - _C3:_ see "C3 sibling routes" above; also the `Vec` route, probes 435 and 436.
      - _C4:_ `make test`: `Total: 4213 run, 4213 passed, 0 failed, 2 skipped (148.8s)`. `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=2b8dcfc`: exit 0; `reject-diff: base verdicts: fresh (no cache); base front end 114 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 10 newly refused, of 69191 programs against 2b8dcfc0c2a2e347df38e182116d296fb209acab`. The 10 are the five unsafe probes (`gap_111`, `gap_112`, `gap_113`, `435`, `436`), each refused whole-program and by `zbuild`; no other program of the corpus changes. "All mutations caught.", `[PASS] fuzz-calibrate: all 23 calibration programs are in their fixed state (21 refused, 2 accepted with one drop)`, `[PASS] checked: the test suite passes with every program built by --checked`, "All performance thresholds within tolerance of baseline."
      - _C5:_ with the rule out (the `2b8dcfc` compiler, the differential's base) the five probes are accepted, as the differential shows; the first cut at `&mut` creation, also taken out, is recorded above.
      - The fuzz record is stale for this change to `src/` (`bench/fuzz/README.md`).
      - Left for later (precision changes, in the design note): a reset after the views' last read when the local's arena drops at scope end; a reset followed by a whole replacement; a release beside a view field that points elsewhere. For id:em1j0: with this rule a `Vec` freed beside its own view is refused by type, so item (1) (returning `VL { v, s }`) adds no route into this class; item (3)'s self-borrow is no longer the only guard on a literal-built local.
    - **Checks:** C1 `gap_111` to `gap_113` refused, flipped to `compile_reject` and removed from Known gaps and `doc/SAFETY.md` §6. C2 still accepted: `owner_with_views_returned_and_replaced_whole_accepted.zrl` and its siblings under `tests/language/memory/provenance/owner_with_views_*_accepted.zrl`. C3 sibling routes probed: `reset_to`, `arena_free`, a tuple in place of the struct, two levels of nesting, the value behind `&mut` in a field of another struct. C4 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, the differential's newly refused list read. C5 with the rule taken out, C1 fails.

- [x] +safety +AI-D @provenance Over-refusals left by the owner-with-views rule (a Vec with its own view, a built value stored through a pointer, a local holding its own views borrowed mutably) id:em1j0
    > **Created:** 2026-11-29
    > **Branch:** `provenance`
    > **Depends:** id:4da3v
    > **Completed:** 2026-11-29 git:45182aa

    - **Placed:** directly after id:pab50, a follow-up to it and to id:b16hj. None blocks aquaforge-viewer, which holds an `Arena` and gets its value from a call.
    - **Refused today (each sound to accept):** (1) `fn mk(b: u8) -> VL { let mut v: Vec<u8> = Vec.new(); v.push(b); let s = v.as_slice(); return VL { v: v, s: s }; }` with `VL { v: Vec<u8>, s: [u8] }`: the return rule, since a collection's `S` cannot tell its own buffer from the arena it lives in (`doc/design/provenance.md` §3, _A value that owns its views' storage_). (2) `fn put(out: &mut Loaded, b: u8) { let a = Arena.new(4096).unwrap(); let d = fill(&a, b); *out = Loaded { arena: a, data: d }; }`: liveness, "cannot let 'the value of the expression ..' go out of scope while it is still borrowed" (the literal temporary keeps `move_owner_borrows`'s borrow at `.arena` after it is stored through the pointer; `check_assign` does not carry it). (3) `let mut p = Player { cur: Loaded { arena: a, data: d } }; f(&mut p);`: "cannot mutably borrow 'p' while it is already borrowed", the borrow being `p`'s own of `p.cur.arena` (since id:b16hj; a value from a call or a parameter holds none and can be borrowed).
    - **Do first:** decide, per item, the mechanism and its probes; each is a precision change under the series rule, with the rejection differential.
    - **Depends on id:4da3v (2026-11-29):** probing item (3) found the hole id:4da3v records (`gap_111` to `gap_113`, `411da01`): a value returned whole by a call holds no borrow of its own arena field, so resetting or overwriting the field, on a local or through `&mut`, is accepted and its views read reused memory. Item (3) would add a second route into that class and item (1) a third (`v.free()` beside its own view), so neither is accepted before id:4da3v settles where the conflict comes from. Item (3)'s refusal is the only guard on the literal-built local today.
    - **Split (2026-11-29):** each item is a precision change with its own differential, more than one session together. This task keeps item (2), a value built in the body and stored through a pointer whole; item (1) is id:s2xj1 and item (3) id:xz6wm, both after it. Item (2) is no longer held: id:4da3v (`5e7f8de`) refuses a release of the stored value's arena through `&mut` by type, the class the hold was for.
    - **Completion (2026-11-29, `45182aa` on `provenance`), item (2):** the patch above, with a comment at the call, applied on `5e7f8de`; the design note's id:pab50 paragraph says what it accepts. Runs on `45182aa`, after the last edit.
      - _Repro:_ `owner_with_views_built_and_stored_through_pointer_accepted.zrl` (`put` with `*out = Loaded { .. }`, `put_field` with `p.cur = Loaded { .. }` through `&mut Player`) exits 0; the `2b8dcfc` compiler (`build/g4r8d/zoril.new`) refuses it: `cannot let 'the value of the expression at 24:12' go out of scope while it is still borrowed`.
      - _Siblings (`build/em1j0/n*.zrl`, `s*.zrl`, `zbuild --hosted`):_ refused: `out.arena.reset()` while `d` is live ("cannot mutably borrow 'out.arena' while it is already borrowed"), `*out` overwritten or moved out while `d` is live, the literal's owner moved while `d` is read later ("cannot move borrowed value 'a'"), a reset of `out.arena` after the store then a read of `out.data` (refused), `p.cur = ..` through `&mut P2` with a sibling view field (id:4da3v's rule), a view of another local arena stored beside the owner (store rule).
      - `make test`: `Total: 4215 run, 4215 passed, 0 failed, 2 skipped (149.8s)`. `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=5e7f8de`: exit 0; `reject-diff: base verdicts: fresh (no cache); base front end 115 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 0 newly refused, of 69191 programs against 5e7f8de00376c59a57f4847f80fcf207bad1dee9` (the accepted shape is the new test, not in the base), "All mutations caught.", `[PASS] fuzz-calibrate: all 23 calibration programs are in their fixed state (21 refused, 2 accepted with one drop)`.
      - The fuzz record is stale for this change to `src/`. Items (1) and (3) are id:s2xj1 and id:xz6wm.
    - **Item (2), mechanism found (2026-11-29, at `2b8dcfc`):** `check_assign` never calls `move_owner_borrows`, which the `let` path does, so in `*out = Loaded { arena: a, data: d }` the literal temporary's borrow at `.arena` stays on the temporary and its scope end is refused. Calling `self.move_owner_borrows(rv, place, state, locals)` in `check_assign`'s write-through-a-pointer branch (patch `build/em1j0/item2.patch`, reproduced below) moves it to `out.*.arena`, held by `d`: `put` (repro (2)) and `p.cur = Loaded { arena: a, data: d }` through `&mut Player` are accepted and exit 0; refused still, as they should be: `out.arena.reset()` while `d` is live ("cannot mutably borrow 'out.arena' while it is already borrowed"), `*out` overwritten while `d` is live ("cannot assign to 'out' because it is borrowed"), `let old = *out` ("cannot move out of borrow"), the literal moved after `d` is read later ("cannot move borrowed value 'a'"). `scripts/test.sh tests/language/memory`: `Total: 418 run, 418 passed, 0 failed, 0 skipped (2.3s)`; safety matrix `546/546 passed`. Not committed: no `make test`, no differential yet, and it is held until id:4da3v (item (2) admits a value whose own arena field a callee given `&mut` can then reset, the class of `gap_111`).

    ```diff
    -        } else if self.place_holds_reference(place, locals) {
    -            self.apply_through_pointer_borrows(place, rv, state, locals, false);
    -        }
    +        } else {
    +            if self.place_holds_reference(place, locals) {
    +                self.apply_through_pointer_borrows(place, rv, state, locals, false);
    +            }
    +            self.move_owner_borrows(rv, place, state, locals);
    +        }
             self.end_rv_temp_borrows(rv, place.base, state, locals);
    ```

- [x] +safety +AI-D @provenance A heap Vec returned beside its own view (the return rule tells a collection's buffer from its arena) id:s2xj1
    > **Created:** 2026-11-29
    > **Branch:** `provenance`
    > **Completed:** 2026-11-29 git:185b98e

    - **Split from:** id:em1j0, its item (1), on 2026-11-29: each item is a precision change with its own differential, more than one session together.
    - **Placed:** directly after id:em1j0, a follow-up to it.
    - **Refused today:** `fn mk(b: u8) -> VL { let mut v: Vec<u8> = Vec.new(); v.push(b); let s = v.as_slice(); return VL { v: v, s: s }; }` with `VL { v: Vec<u8>, s: [u8] }`: `error: provenance: the returned value holds an address of this frame (return rule)` (`build/em1j0/i1.zrl`, at `2b8dcfc`). The return rule leaves out only `Frame(X)` for a collection, since its `S` cannot tell its own buffer from the arena it lives in (`doc/design/provenance.md` §3, _A value that owns its views' storage_).
    - **Since id:4da3v (`5e7f8de`):** a `Vec` freed beside its own view is refused by type (probes 435, 436), so accepting this return adds no route into that class. Moving such a value whole is already possible (it is built in a local and moved by value into a callee).
    - **Do first:** decide how the return rule tells a heap `Vec`'s own buffer (its allocation site in this frame, `Vec.new()` then `push`) from the arena it lives in (`Vec.new_in(&a)`), and probe both against `vec_wrap_slice_returned_refused.zrl` and `vec_arena_element_returned_refused.zrl`, which must stay refused.
    - **Checks:** C1 `mk` compiles and exits 0. C2 the two tests above stay refused. C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, the differential's newly accepted list read and each shown sound. C4 with the change out, C1 fails.
    - **Decided and done (2026-11-29, `185b98e` on `provenance`):** in `os_drop_owned_frames`, for a collection `X` moved whole into the value, an allocation site `Y` in `S(X)` (a local, not a parameter, with `Frame(Y)` in its own `S`) goes too when `Y` is a standard collection, not an `Arena`, and itself moved whole into the value (`OS_T_MOVED`): `Vec.new()`'s result `_2`, moved into `v` and `v` into `VL`. `--emit-origins` of `mk` at `45182aa`: `_2 O={} S={Frame(_2)}`, `s O={Frame(_2)}`, `return O={Frame(_2)} S={Frame(_2)}`, so `Frame(_2)` was the frame the return rule refused. The site must have moved into the value, so a buffer the value does not own keeps its frame.
      - _C1:_ `vec_returned_beside_own_view_accepted.zrl` (the repro, `build/em1j0/i1.zrl`) and `vec_returned_in_tuple_beside_own_view_accepted.zrl` (a tuple, `Vec.with_capacity`) exit 0 in `make test`.
      - _C2:_ `vec_wrap_slice_returned_refused.zrl` and `vec_arena_element_returned_refused.zrl` still refused by the return rule (`make test`). Siblings (`build/em1j0/t_*.zrl`): refused: a view of another local `Vec` (`vec_returned_beside_other_vec_view_refused.zrl`), a `Vec` popped out of another beside a dead view (`vec_popped_returned_beside_dead_view_refused.zrl`), a `Vec.new_in(&a)` of a local arena; `r.v.free()` on the returned value then `r.s[0]` ("cannot release 'r.v'", id:4da3v). Still refused, an over-refusal like the by-value `Arena` parameter's: a by-value `Vec` parameter returned beside its own view (`t_param.zrl`), in the design note.
      - _C3:_ `make test`: `Total: 4223 run, 4223 passed, 0 failed, 2 skipped (149.3s)`; `sh scripts/run_safety_matrix.sh`: `All probes complete: 551/551 passed. Mismatches: 0`. `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=45182aa`: exit 0; `reject-diff: base verdicts: fresh (no cache); base front end 114 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 0 newly refused, of 69191 programs against 45182aaddf0f2df5b4e0169d72c5ebaaeb7646e5` (the accepted shapes are the new tests, not in the base), "All mutations caught.", `[PASS] fuzz-calibrate: all 23 calibration programs are in their fixed state (21 refused, 2 accepted with one drop)`.
      - _C4:_ with the change out (`build/g4r8d/zoril.new`, the `2b8dcfc` compiler, which has the same `os_drop_owned_frames` for collections as `45182aa`): both accepted tests refused, `error: provenance: the returned value holds an address of this frame (return rule)`.
      - The fuzz record is stale for this change to `src/`.

- [x] +safety +AI-D @provenance A local built with views of its own owner can be borrowed mutably id:xz6wm
    > **Created:** 2026-11-29
    > **Branch:** `provenance`
    > **Completed:** 2026-11-29 git:1d0dfe5

    - **Split from:** id:em1j0, its item (3), on 2026-11-29, as id:s2xj1.
    - **Placed:** after id:s2xj1, a follow-up to id:em1j0.
    - **Refused today:** `let a = Arena.new(4096).unwrap(); let d = fill(&a, 5); let mut p = Player { cur: Loaded { arena: a, data: d } }; bump(&mut p);`: `error: cannot mutably borrow 'p' while it is already borrowed`, `note: borrow of 'p.cur.arena' taken here` (`build/em1j0/i3.zrl`, at `2b8dcfc`). The borrow is `p`'s own of `p.cur.arena` (id:b16hj, `move_owner_borrows`); a value from a call or a parameter holds none and can be borrowed. Also refused for a `Vec` beside its own view: `w.v.push(9)` on `VL { v, s: v.as_slice() }` built in a local ("cannot mutably borrow 'w.v' while it is already borrowed", `build/em1j0/a_vecpush.zrl`), though `push` keeps the old buffer.
    - **Since id:4da3v (`5e7f8de`):** a release of the owner field while the value's views may be read is refused by type, in the caller and in a callee given `&mut`, so the self-borrow no longer guards the literal-built local alone. What it still guards must be listed before it is relaxed: a view copied out of the value (`let s = p.cur.data`, id:15mb7, which takes its own borrow of the value), the owner moved out field by field (refused already), and anything else the borrow catches today, found by taking it out and running the safety matrix and `tests/language/memory/`.
    - **Do first:** decide the mechanism (mark the self-borrow `release_only`, so a non-releasing `&mut` passes and a release still conflicts, as the borrow of a heap `Vec`'s own view is today, `self_method_store_called_twice_accepted.zrl`; or drop it where id:4da3v's rule covers it) and probe it against gap_104 to gap_108 (`bench/safety_matrix/probes/`, closed by id:b16hj), which must stay refused.
    - **Checks:** C1 `i3.zrl` and `a_vecpush.zrl` compile and exit 0. C2 gap_104 to gap_108, gap_111 to gap_113 and probes 435, 436 stay refused. C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, the newly accepted list read. C4 with the change out, C1 fails.
    - **Decided and done (2026-11-29, `1d0dfe5` on `provenance`):** the first option. In `move_borrows_of`, a borrow re-rooted at the aggregate whose borrower is the aggregate itself (its own borrow of its owner, `p` of `p.cur.arena`) becomes `release_only`. Before it, the conflicting borrow at `bump(&mut p)` was that self-borrow (the view local `d` was dead). What it still guarded is covered: a release of the owner through `&mut` is refused by type (id:4da3v) in caller and callee; a view copied out keeps its own strict borrow (id:15mb7); the view local the literal was built from keeps its strict borrow; moving the owner out field by field is refused already.
      - _C1:_ `i3.zrl` and `a_vecpush.zrl` exit 0, as tests `owner_in_literal_borrowed_mutably_accepted.zrl` and `vec_in_literal_pushed_beside_own_view_accepted.zrl`.
      - _C2:_ `sh scripts/run_safety_matrix.sh`: `All probes complete: 551/551 passed. Mismatches: 0` (gap_104 to gap_108, gap_111 to gap_113, 435, 436 refused). Siblings (`build/em1j0/u*.zrl`): refused: a callee replacing `p.cur` whole while `d` is read after ("cannot move borrowed value 'a'", test `owner_in_literal_view_kept_then_replaced_refused.zrl`), a view copied out then `&mut p` (test `owner_in_literal_view_copied_then_borrowed_mutably_refused.zrl`), `nop(&mut p)` then `p.cur.arena.reset()` and a read, `let q = &mut p; q.cur = load(9)` with `d` read after. Accepted, sound: `repl(&mut p)` replacing `p.cur` whole with no view read after; a callee overwriting `x.v` with a new `Vec` (an overwrite leaks the old buffer, so `x.s` stays valid). Observed, out of scope, refused at `2b8dcfc` too: `p.cur = load(9)` directly on the literal-built local ("cannot assign to 'p.cur' because it is borrowed", `u5.zrl`), though the same through a callee is accepted.
      - _C3:_ `make test`: `Total: 4231 run, 4231 passed, 0 failed, 2 skipped (149.8s)`. `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=185b98e`: exit 0; `reject-diff: base verdicts: fresh (no cache); base front end 114 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 0 newly refused, of 69191 programs against 185b98e6d2ed2beb89b5c3a0a4cb6be667950380`, "All mutations caught.", `[PASS] fuzz-calibrate: all 23 calibration programs are in their fixed state (21 refused, 2 accepted with one drop)`. A first run was invalidated by building the next task's patch while it ran; it was stopped and this one run clean on `1d0dfe5`.
      - _C4:_ the two accepted tests are refused by the `185b98e` compiler, the differential's base ("cannot mutably borrow 'p' while it is already borrowed", `i3.zrl` at `2b8dcfc` as above).
      - The fuzz record is stale for this change to `src/`.

- [x] +safety +AI-D @provenance P1 A whole overwrite of a field ends the borrows that field holds id:k8xem
    > **Created:** 2026-11-28
    > **Branch:** `provenance`
    > **Completed:** 2026-11-29 git:fac31d1

    - **Placed:** in `active.tm.md` at the maintainer's request (2026-11-28) to take up after v0.2.0; before id:w85be, which builds on it.
    - **Found by:** aquaforge-viewer (an SDL sonar player written in Zoril), building its view chooser against `ded90e9` (v0.2.0). It keeps a recording's scan in one arena and the channel being played in another, and replaces each while the program runs. It worked around the refusals with an `unsafe fn` that resets an arena through its header, as `reset_driver_scratch` in `src/driver/module.zrl` does. Since then the app holds the channel data in an owned `Vec<u8>` (safe today); the recording's arena still needs the `unsafe` reset.
    - **Series (2026-11-28):** id:xtkn1 (decision), then P1 id:k8xem, P2 id:w85be, P3 id:yhynn. Any one of id:xtkn1 (if accepted) or P2 lets the app drop its `unsafe`; P3 alone does not (its repro also hits the P2 bound). P3 also lets the driver's `reset_driver_scratch` be checked for removal. Each is a precision change: the series rule above, sibling-route probes and the rejection differential apply.
    - **Build the repros:** `timeout -k 5s 30s ./build/zbuild -I stdlib --hosted -o build/r r.zrl` (with qbe on `PATH` or `--qbe`).

    - **Now:** borrows are held per local, not per field (the bound recorded in id:z0007's review), so a whole overwrite of `p.data` does not end the borrow `p.data` took, while `p.names` keeps `p` live. Repro, refused at `ded90e9` at both `data.reset()` calls (`cannot mutably borrow 'data' while it is already borrowed`, `note: borrow of 'data' taken here` at the first `fill`):

    ```zoril
    // Overwriting the field that holds a view does not end the borrow, even in one body.
    import "mem.zrl";
    import "vec.zrl";
    use mem::Arena;
    use vec::Vec;

    struct Player { names: [u8], data: [u8] }

    #[borrows(a)]
    fn fill(a: &Arena, b: u8) -> [u8] { let mut v: Vec<u8> = Vec.new_in(a); v.push(b); return v.as_slice(); }

    fn main() -> i32 {
        let rec = Arena.new(4096).unwrap();
        let mut data = Arena.new(4096).unwrap();
        let mut p = Player { names: fill(&rec, 1), data: "" };
        p.data = fill(&data, 2);
        p.data = ""; data.reset(); p.data = fill(&data, 2);
        return (p.names[0] + p.data[0]) as i32 - 3;
    }
    ```
    - **Do:** record the field path a borrow is held through (beside `ActiveBorrow.borrower`, `src/check_zir.zrl`), and end the borrows held through `x.f` (or a path under it) when `x.f` is overwritten whole. A write into part of `x.f`, a write through a pointer, and an overwrite on one branch only end nothing. Find first every site that compares `borrower` (about twenty in `src/check_zir.zrl`) and say which must also compare the path.
    - **Probe the sibling routes:** the view kept in a nested field (`p.c.data`), in a tuple slot, in an enum payload, the overwrite on one branch of an `if` (must stay refused), the overwrite through `&mut p` in a helper (stays refused until P2), and the field held by a `Vec` element.
    - **Checks:** C1 the repro compiles and exits 0. C2 each refused sibling route above is still refused (tests under `tests/language/memory/`). C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, quoting `Total:` and the differential's accepted list. C4 with the kill taken out, the C1 test fails.
    - **Implementation in progress (2026-11-29, on `1d0dfe5`, patch `build/k8xem/p1.patch`, not committed):** `ActiveBorrow.held_via: [Projection]`, the field path of the borrower through which it holds the borrow; empty (the whole local) at all 14 construction sites, which all give the borrow a new holder, except the join's copy of `b2`. `push_borrow` sets it from `ZirVerifier.held_owner`/`held_path`, which `hold_through` sets around `check_assign`'s two inherit calls for a write into a field path of a local (no element or pointer step). Where two equal borrows meet (`push_borrow`'s merge, the join's merge) the path is their common prefix (`common_path`), so a borrow held through the whole local on one side is not killed by a field overwrite; `borrow_fields_equal` compares it for the fixpoint. `end_borrows_held_through`, called from `check_assign` when the place is not the binding itself, ends the borrows the local holds through the overwritten field path, unless the place is reached through a pointer or the rvalue reads the local (`rv_uses`). With it the repro (`build/k8xem/r.zrl`) compiles and exits 0. The `borrower` comparison sites need no path compare: they ask who holds a borrow, which the path does not change; only the kill reads it.
    - **Process note (2026-11-29):** this patch was first built while id:xz6wm's preflight ran, which invalidated that run; it was stopped, `src/` reset to `1d0dfe5`, and the preflight rerun clean before P1 resumed.
    - **Completion (2026-11-29, `fac31d1` on `provenance`):** the patch above, with `doc/design/provenance.md` §3, _A whole overwrite of a field ends the borrows held through it_. Runs on `fac31d1`, after the last edit.
      - _C1:_ `field_overwrite_ends_its_borrows_accepted.zrl` (the repro) exits 0; accepted twins: a nested field (`p.c.data`), the enclosing field overwritten (`p.c = C { .. }`), a tuple slot (`p.1`), an `Option` payload.
      - _C2:_ refused still (tests under `tests/language/memory/`, each "cannot mutably borrow 'data' while it is already borrowed"): the overwrite on one branch of an `if` (`field_overwrite_on_one_branch_refused.zrl`), the overwrite through `&mut p` in a helper (`field_overwrite_through_helper_refused.zrl`, until P2), the field held by a `Vec` element (`field_held_by_vec_element_refused.zrl`), a part of the field overwritten (`field_overwrite_of_sibling_part_refused.zrl`), the view copied into a sibling field first (`field_overwrite_after_copy_to_sibling_refused.zrl`), a field of a copy overwritten while the original is read (`field_overwrite_of_copy_keeps_original_refused.zrl`).
      - _C3:_ `make test`: `Total: 4253 run, 4253 passed, 0 failed, 2 skipped (151.4s)`; safety matrix `All probes complete: 551/551 passed. Mismatches: 0`. `REJECT_DIFF_NO_CACHE=1 make preflight-changed PREFLIGHT_BASE=1d0dfe5`: exit 0; `reject-diff: base verdicts: fresh (no cache); base front end 114 s`, `[PASS] reject-diff: 0 newly accepted (none that must be refused, or all allowed), 0 newly refused, of 69191 programs against 1d0dfe561439f7cd9c5bca99a0f1ba1137521738` (the accepted shapes are the new tests), "All mutations caught.", `[PASS] fuzz-calibrate: all 23 calibration programs are in their fixed state (21 refused, 2 accepted with one drop)`.
      - _C4:_ with `end_borrows_held_through` returning at once (scratch build, reverted), the repro is refused again: `build/k8xem/r.zrl:17:18: error: cannot mutably borrow 'data' while it is already borrowed`.
      - The fuzz record is stale for this change to `src/`.

- [ ] +safety +AI-D @provenance P2a The summary fact "clears j before releasing i": computed, printed and carried in the .zri (no verdict changes) id:5qw3m
    > **Created:** 2026-11-29
    > **Branch:** `provenance`
    > **Depends:** id:k8xem

    - **Split from:** id:w85be (2026-11-29), whose payload has the mechanism (_Mechanism, worked out_): the fact needs a new must-analysis, a summary field and its interface round-trip, more than one session with the caller's use and its differential.
    - **Placed:** directly before id:w85be, which it blocks. Moved there by the session that created it, which first added it after; no existing task moved.
    - **Do:** compute `clears j before releasing i` per function as id:w85be describes, store it beside `os_releases` (`ILFunction`, `src/il_cfg.zrl`), settle it in the recursive-cycle fixpoint (start all-set, shrink), print it with `--emit-origins` (a `clears` line beside `releases`), and carry it in the `.zri` (`src/interface_print.zrl`, the reader in `src/driver/module.zrl`). Nothing reads it at a call yet, so no program changes verdict.
    - **Checks:** C1 `--emit-origins` of id:w85be's repro prints the fact for `switch` (`a` released after `self` cleared), and not for the siblings (the overwrite on one branch, a second view field left, the release before the overwrite). C2 a round-trip test in `tests/modular/iface_attrs/` writes and reads it back. C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed` with `0 newly accepted` and `0 newly refused`. C4 with the `.zri` writer taken out, C2 fails.
    - **Implementation (2026-11-29, `ead0fb1` on `provenance`):** `check_zir::os_clears_facts`, run after the origin fixpoint on the settled sets. Candidates `j`: a `&mut` parameter to a struct with a field that can hold a borrow (`type_holds_reference`), never assigned whole, in a body without `unsafe`. A forward must-analysis over the blocks (per candidate a bit per field cleared; entry 0, others all-set, intersected along each edge), then one evaluation pass at the per-statement release bits (`OriginSets.rel_at`, filled by `os_add_releases` during `os_pass`). A write sets a field's bit only as `(*j).f` (written `{j, [Field]}` with the implicit deref, or `{j, [Deref, Field]}`) with a clean value (a constant, a string, a local read without a pointer step whose O and S hold no parameter, Frame, Unknown or Raw); any other write that crosses a pointer (`os_walk`'s `walk_crossed`), any call argument or `fn` value, a drop or an intrinsic whose base local's reach has `ParamAddr(j)`/`ParamContents(j)`/Unknown/Raw un-clears all of `j`. `store_origin_summary` intersects with the old rows (an `i` the old summary did not release reads as all-set), zeroes `#[releases]`-declared bits, and stores rows `(i, j-mask)` in `ILFunction.os_clears`. `.zri`: `clears = i, clears_of = mask` after the edges; the parsed `summary_os` head is now 9 words (`[8]` = clears rows), edges, then clears rows. `--emit-origins` prints `clears J before releasing I`, and a `callee NAME clears ..` line per directly called function whose summary has rows (the observable for the read-back, since nothing reads the fact at a call yet).
    - **Found while testing:** a bare `zoril -c` of a library without the standard library's interfaces gives `releases = 0` for a body that calls `Arena::reset` (the stdlib body is not lowered and has no summary there); zbuild, which passes `mem.zri` (`releases = 1` on `reset`), gives `releases = 2` and the clears row. So the round-trip test reads zbuild's interface cache. Not a zbuild gap; noted for id:w85be, whose separate-compilation check must use zbuild too.

- [ ] +safety +AI-D @provenance P2 A call summary says which views a callee overwrites before it releases id:w85be
    > **Created:** 2026-11-28
    > **Branch:** `provenance`
    > **Depends:** id:k8xem id:5qw3m

    - **Placed:** in `active.tm.md` at the maintainer's request (2026-11-28) to take up after v0.2.0; after id:k8xem, on which it depends.
    - **Found by:** aquaforge-viewer (an SDL sonar player written in Zoril), building its view chooser against `ded90e9` (v0.2.0). It keeps a recording's scan in one arena and the channel being played in another, and replaces each while the program runs. It worked around the refusals with an `unsafe fn` that resets an arena through its header, as `reset_driver_scratch` in `src/driver/module.zrl` does. Since then the app holds the channel data in an owned `Vec<u8>` (safe today); the recording's arena still needs the `unsafe` reset.
    - **Series (2026-11-28):** id:xtkn1 (decision), then P1 id:k8xem, P2 id:w85be, P3 id:yhynn. Any one of id:xtkn1 (if accepted) or P2 lets the app drop its `unsafe`; P3 alone does not (its repro also hits the P2 bound). P3 also lets the driver's `reset_driver_scratch` be checked for removal. Each is a precision change: the series rule above, sibling-route probes and the rejection differential apply.
    - **Build the repros:** `timeout -k 5s 30s ./build/zbuild -I stdlib --hosted -o build/r r.zrl` (with qbe on `PATH` or `--qbe`).

    - **Now:** a method that overwrites the views it holds into an argument, releases the argument and refills the views compiles once and is refused when called again (`cannot mutably borrow 'a' while it is already borrowed`, borrow taken at the first call). The summary records that `switch` stores a view of `a` into `self` (`a -> self`) and releases `a`, but not that it overwrites that view before the release. Repro, refused at `ded90e9` at the second call:

    ```zoril
    // A method that overwrites its views before resetting the arena they point into cannot be called twice.
    import "mem.zrl";
    import "vec.zrl";
    use mem::Arena;
    use vec::Vec;

    struct Player { data: [u8] }

    #[borrows(a)]
    fn fill(a: &Arena, b: u8) -> [u8] { let mut v: Vec<u8> = Vec.new_in(a); v.push(b); return v.as_slice(); }

    impl Player {
        fn switch(self: &mut Player, a: &mut Arena, b: u8) {
            self.data = "";             // no view into `a` is left
            a.reset();
            self.data = fill(a, b);
        }
    }

    fn main() -> i32 {
        let mut a = Arena.new(4096).unwrap();
        let mut p = Player { data: "" };
        p.switch(&mut a, 1);
        p.switch(&mut a, 2);
        return p.data[0] as i32 - 2;
    }
    ```
    - **Do:** a summary fact that a callee overwrites whole the place in an argument that holds views into another argument before releasing it, so a held release-tier borrow of that place from an earlier call does not conflict. It uses P1's per-field ending inside the body. It is carried in the `.zri` beside `releases` (round-trip test in `tests/modular/iface_attrs/`) and through the cycle fixpoint.
    - **Probe the sibling routes:** the overwrite on one path only (stays refused), the view copied out of `self` into a local before the call (stays refused), a callee that releases before overwriting (stays refused), a call through a `fn` value.
    - **Checks:** C1 the repro compiles and exits 2. C2 each sibling route above keeps its verdict. C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, quoting `Total:` and the differential's accepted list. C4 with the new fact ignored at the call, the C1 test fails.
    - **Mechanism, worked out (2026-11-29, at `fac31d1`; not yet built):** still refused at `fac31d1` (`build/w85be/r.zrl:24:5: error: cannot mutably borrow 'a' while it is already borrowed`, `note: borrow of 'a' taken here` at 23:14). The conflict is `check_arg_release` at the second call: `p` holds a release-tier borrow of `a` from the first call's store edge (`a -> self`), and `switch`'s summary releases `a`. P1 does not help in the callee: `self.data = ""` is a write through `&mut self`, which ends no borrow of the caller's, and the callee cannot see what the caller's `*self` holds in its other fields. A sound fact is type-based and must hold on every path: **`clears j before releasing i`**, set when, on every path from entry to each release of parameter `i`, every field of `*j` whose type can hold a view (`is_view_holder`, id:4da3v) has been overwritten whole through `j` (a must-analysis over the CFG, a bit per (param `j`, view field) cleared since entry, intersected at joins, reset by any call that may store into `*j` again). At the call, `check_arg_release` then skips release-tier borrows of argument `i`'s storage whose holder is the local passed for `j` (the borrow is dead before the release; the store edge re-adds it after, as now). Sites: the analysis beside `os_releases` in `src/check_zir.zrl` (and the recursive-cycle fixpoint, where the fact starts as all-set and shrinks, like a must-fact), a new `ILFunction` field (`src/il_cfg.zrl`), its `.zri` print and parse (`src/interface_print.zrl`, `src/driver/module.zrl`, round-trip test in `tests/modular/iface_attrs/`), and the caller test. Without the `.zri` part separate compilation would refuse what whole-program accepts (`zbuild-diff`).
    - **Split needed (2026-11-29):** that is a new dataflow, a summary field and its interface round-trip, more than one session with its differential; per the rule on tasks longer than a session, it is to be split (the analysis and summary field with whole-program tests; then the `.zri` round-trip and separate compilation, or both in one session if the analysis is small) by the next session, which re-reads this mechanism first. Sibling probes to write then: `self.data = ""` on one branch only, `self.other` (a second view field) left holding `a`'s view, the release before the overwrite, the view copied out of `p` before the call, a call through a `fn` value, a recursive pair.

- [ ] +safety +AI-D @provenance P3a The released field path of a release summary: computed, printed and carried in the .zri (no verdict changes) id:bve6n
    > **Created:** 2026-11-29
    > **Branch:** `provenance`
    > **Depends:** id:w85be

    - **Split from:** id:yhynn (2026-11-29), whose payload has the mechanism: a released field path per parameter, more than one session with the caller's use and its differential.
    - **Placed:** directly before id:yhynn, which it blocks. Moved there by the session that created it; no existing task moved. It depends on id:w85be since id:yhynn's repro needs P2.
    - **Do:** compute the released field path under each released parameter as id:yhynn describes (widened to the whole parameter where sites disagree, through another pointer, or in a cycle until it settles), store it beside `os_releases`, print it with `--emit-origins` (`releases 1 .data`), and carry it in the `.zri`. Nothing reads it at a call yet.
    - **Checks:** C1 `--emit-origins` of id:yhynn's repro prints `releases 1 .data` for `reload`, and the whole parameter for a callee releasing `ar.data` on one path and `ar.rec` on another. C2 a round-trip test in `tests/modular/iface_attrs/`. C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed` with `0 newly accepted` and `0 newly refused`. C4 with the `.zri` writer taken out, C2 fails.

- [ ] +safety +AI-D @provenance P3 Release summaries say which field of an argument is released id:yhynn
    > **Created:** 2026-11-28
    > **Branch:** `provenance`
    > **Depends:** id:bve6n

    - **Placed:** in `active.tm.md` at the maintainer's request (2026-11-28) to take up after v0.2.0; last: it does not help the app on its own.
    - **Found by:** aquaforge-viewer (an SDL sonar player written in Zoril), building its view chooser against `ded90e9` (v0.2.0). It keeps a recording's scan in one arena and the channel being played in another, and replaces each while the program runs. It worked around the refusals with an `unsafe fn` that resets an arena through its header, as `reset_driver_scratch` in `src/driver/module.zrl` does. Since then the app holds the channel data in an owned `Vec<u8>` (safe today); the recording's arena still needs the `unsafe` reset.
    - **Series (2026-11-28):** id:xtkn1 (decision), then P1 id:k8xem, P2 id:w85be, P3 id:yhynn. Any one of id:xtkn1 (if accepted) or P2 lets the app drop its `unsafe`; P3 alone does not (its repro also hits the P2 bound). P3 also lets the driver's `reset_driver_scratch` be checked for removal. Each is a precision change: the series rule above, sibling-route probes and the rejection differential apply.
    - **Build the repros:** `timeout -k 5s 30s ./build/zbuild -I stdlib --hosted -o build/r r.zrl` (with qbe on `PATH` or `--qbe`).

    - **Now:** `releases i` is per parameter, not per field (`doc/design/provenance.md` §3, the `releases i` paragraph), so a call that releases `ar.data` conflicts with a held view of `ar.rec`. Repro, refused at `ded90e9` (`cannot mutably borrow 'ar' while it is already borrowed`, `note: borrow of 'ar.rec' taken here`, at both calls):

    ```zoril
    // Releasing one arena of a struct conflicts with a live view into another arena of the same struct.
    import "mem.zrl";
    import "vec.zrl";
    use mem::Arena;
    use vec::Vec;

    struct Arenas { rec: Arena, data: Arena }
    struct Player { names: [u8], data: [u8] }

    #[borrows(a)]
    fn fill(a: &Arena, b: u8) -> [u8] { let mut v: Vec<u8> = Vec.new_in(a); v.push(b); return v.as_slice(); }

    impl Player {
        // Drops its view into ar.data, empties ar.data and refills it; self.names (in ar.rec) is untouched.
        fn reload(self: &mut Player, ar: &mut Arenas) {
            self.data = "";
            ar.data.reset();
            self.data = fill(&ar.data, 2);
        }
    }

    fn main() -> i32 {
        let mut ar = Arenas { rec: Arena.new(4096).unwrap(), data: Arena.new(4096).unwrap() };
        let mut p = Player { names: fill(&ar.rec, 1), data: "" };
        p.reload(&mut ar);
        p.reload(&mut ar);
        return (p.names[0] + p.data[0]) as i32 - 3;
    }
    ```
    - Fixing this alone leaves the second `p.reload` refused by the P2 bound (it also stores a view of `ar.data` into `p`), so the repro passes only with P2 in place; a P3-only test calls a releasing method that stores nothing.
    - **Do:** a release summary names the field path of the argument it releases (a whole argument where it cannot tell), carried in the `.zri` and through the cycle fixpoint. `check_arg_release` then conflicts only with held borrows whose place overlaps the released path. Then check whether the three `reset_driver_scratch` sites in `src/driver/module.zrl` can call `arena_reset` through a `&mut Arena` (stage1 constraint: the driver must still build under the pinned stage1).
    - **Probe the sibling routes:** a release reached through a nested field, through a `Vec` element, through `*self` of a method on the field's type, and through a `fn` value (stays whole-argument).
    - **Checks:** C1 the P3-only test compiles and runs, and the repro compiles once P2 is in. C2 each sibling route keeps its verdict. C3 `make test` and `REJECT_DIFF_NO_CACHE=1 make preflight-changed`, quoting `Total:` and the differential's accepted list. C4 with the path ignored at the call, the C1 test fails.
    - **Mechanism, worked out (2026-11-29, at `fac31d1`; not yet built):** still refused at `fac31d1` (`build/yhynn/r.zrl:25:14: error: cannot mutably borrow 'ar' while it is already borrowed`, `note: borrow of 'ar.rec' taken here`, and at the second call). `releases i` is a bit per parameter (`os_releases`, `os_decl_releases`), so `check_arg_release` meets `p`'s view of `ar.rec` when `reload` releases only `ar.data`. The fact needs the released field path under parameter `i` (`ar.data`), set from the place each release in the body reaches through `i` (a call's own path summary composed with the argument's projections), widened to the whole parameter when two release sites disagree, when the place is reached through another pointer, or in a recursive cycle until its fixpoint settles; at the call, a held borrow conflicts only if its base overlaps the argument place joined with that path (`places_overlap`). The same sites as P2's fact (an `ILFunction` field, the `.zri` print and parse with a round-trip test, the cycle fixpoint). Per the task text its repro also hits the P2 bound (the second `reload` call), so its C1 needs P2 first, or a repro without the second call.
    - **Split needed (2026-11-29):** as for id:w85be, more than one session with its differential; the next session splits it after id:w85be.
