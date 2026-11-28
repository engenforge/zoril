# Current Sprint

Open work, in the order it is done, tracked on the orphan `tasks` branch (SPEC-TASKMARK-05). The rules for reading this file, placing a new task and the priority flag are under "Working on tasks" in `AGENTS.md`: this file is one queue, and position is the only statement of order.

**Series rule (2026-11-05, from id:z0071):** a precision fix that removes origins from a set (an exemption, a split, a moved-storage drop) is first measured alone, on top of the task it serves, to show it is needed; and it comes with probes of its sibling routes (the value built inside the callee, returned from a call, packed into a struct beside a view or a raw pointer).

**Header rule (2026-11-17):** the `>` block under a task holds only the fields a tool or the workflow reads: `Created`, `Due`, `Branch`, `Depends`, `Claimed`, `Completed`, `Check-in`, `Context`, first, then a blank line. Every other note (`Found by`, `Placed`, `Routed by`, `Depends note`, `Depends changed (..)`, `Deferred`, `Promoted`, ...) is a bullet below it (`    - **Found by:** ...`). A multi-word `> **Key name:**` line is not a field to `tm`: it continues the field above it, and under `Depends:` every `id:` on it becomes a dependency (SPEC-TASKMARK-06 §4.4.2). `tm validate --strict` checks this.

- [ ] +safety +decision +AI-D @provenance Whether a value may own an arena together with views into it id:xtkn1
    > **Created:** 2026-11-28
    > **Branch:** `provenance`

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

- [ ] +safety +AI-D @provenance P1 A whole overwrite of a field ends the borrows that field holds id:k8xem
    > **Created:** 2026-11-28
    > **Branch:** `provenance`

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

- [ ] +safety +AI-D @provenance P2 A call summary says which views a callee overwrites before it releases id:w85be
    > **Created:** 2026-11-28
    > **Branch:** `provenance`
    > **Depends:** id:k8xem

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

- [ ] +safety +AI-D @provenance P3 Release summaries say which field of an argument is released id:yhynn
    > **Created:** 2026-11-28
    > **Branch:** `provenance`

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
