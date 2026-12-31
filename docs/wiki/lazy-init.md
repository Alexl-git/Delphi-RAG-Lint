# Prepare heavy initialization for lazy loading (first phase)

`lazy-init` shows what an initialization section does and, with `--apply`, moves its body verbatim into a run-once routine that the section calls. Order and effects stay exactly as they were. This phase starts nothing later: it makes that a one-line change, which is yours to make.

```
drag-lint lazy-init --all --plan --db <db>
drag-lint lazy-init --unit <name> --plan --db <db>
drag-lint lazy-init --unit <name> --apply --project <X.dproj> --db <db>
```

Exit: 0 plan (a refusal included, named in it), or applied and built. 1 `--apply` on a refusal, or a gate refused; the project is unchanged. 2 bad flags, no such unit, or a rollback that failed. `--format json` prints `lazy-init/1`: `applied`, `sections[]{unit,file,line,heavy,evidence,routine,text,statements[]{line,text,heavy},globals[]{name,section,readers_in_unit,readers_elsewhere,lazy_candidate},refusal{kind,reason}}`, `gate{refusal,detail,rolled_back,rollback_failed}`.

## The plan

`--all` lists the sections the [heavy-initialization](heavy-initialization) rule reports; `--unit` takes any section: a unit name, or the path of the unit. A path means that file and no other; a name that two indexed files bear is refused with both paths, exit code 2. Each top-level statement is marked heavy or light, from that rule's evidence. Each global the section writes shows where it is declared and who reads it. `lazy_candidate` is true when it is declared in the implementation section and no other unit reads it, so a later rewrite stays in one file. It is a hint about the size of the job, not a proof that lazy creation is safe.

## What --apply writes

```
var
  GEnsureFooInitializedDone: Boolean;

procedure EnsureFooInitialized;
begin
  if GEnsureFooInitializedDone then Exit;
  GEnsureFooInitializedDone:= True;
  <the section's body, verbatim>
end;

initialization
  EnsureFooInitialized;
```

`--name` names the routine. The guard is a plain Boolean: the section, on one thread, is the only caller. Before you add a second caller, decide thread safety.

## In the IDE

`drag-lint > Refactor > Lazy Initialization...` opens the shared refactor dialog for this verb. Fields, top to bottom: **Scope** (`--unit` = the unit named below, `--all` = every unit with an initialization section; it starts at `--unit` with the active editor's unit, or at `--all` when no unit is open), **Unit**, **Routine name** (`--name`, blank = the engine's default) and **Defer** (blank, or `--defer`: move the call to the first use; one unit only, the engine refuses it with `--all` and the dialog shows that).

Preview runs `lazy-init ... --preview-json` and lists the files and hunks that `--apply` would write; Apply runs the preview's own apply command and is enabled only for a non-refused preview of the current field values. Nothing is saved for you: if the unit has unsaved changes, Apply refuses until you save it, and after Apply the editor reloads the changed files.

## Refusals

`include-file`, `stale-file`, `outside-roots`, `no-section` (none, or the `begin ... end.` form), `ifdef-around-section`, `empty-section`, `include-in-section`, `unbalanced-ifdef`, `name-taken` (also the fixed point: the routine exists after a first run).

## The two gates

As in [extract-interface](extract-interface): a build on a scratch mirror, then the ordinary compile gate. A build says the code compiles, not that it behaves the same; the extraction keeps the order by construction, and `tests\dltester\areas\t4e8\DLT.T4e8.RefactLazyInit.pas` compares a program's output before and after.

## --defer: start the work on first use (phase 2)

```
drag-lint lazy-init --unit <name> --plan --defer --db <db>
drag-lint lazy-init --unit <name> --apply --defer --project <X.dproj> --db <db>
```

Opt-in, one `--unit` (with `--all` it exits 2). The section no longer calls the routine. Every routine of the unit that touches a global the section writes (the entry points, listed in the plan as `entry_points[]{name,line}`, JSON `deferred: true`) calls it as its first statement; the routine gets a forward declaration after the implementation uses clause, and finalization runs its body only when the work ran. A program that never touches the unit never runs the work.

More refusals, after `name-taken`: `no-lazy-global` (the section writes no global, so nothing marks a first use), `global-read-elsewhere` (a global it writes is declared in the interface or read by another unit), `effect-elsewhere` (a statement is known to change something the section does not own, such as a list in another unit; the message names the file and the line), `unread-code` (2.16: a global it writes also stands in an include file of the unit or in a branch of a conditional that this build leaves out; the index has not read that text, so a routine there would run without the work), `reader-outside-routine` / `asm-reader` (a use the call cannot be put in front of), `parse-failed`, `no-entry-point`. After a deferred run the section is empty, so a second `--defer` refuses with `empty-section`.

What a call does is not always known: a virtual method, or a routine in no index. Such a call does not stop `--defer`. The plan, the
preview and the result name it with its line (`check line 12  RegisterThing: not known whether other code needs this before the first use`;
`not_known` in JSON, `notes` in `--preview-json`). Read these lines before you apply. With the library index in the run more is known.

Making an object (`Words := TStringList.Create`) is no change of something else: the constructor, the inherited ones and what they call on the
object only fill the new object. `--defer` reads their source, in the project and in the library, and refuses with `effect-elsewhere` when one
of them writes a global or class variable, changes an object the new one does not hold, or gives `Self` (or one of its methods) to other
code, such as a global list. An owner counts only when it is not `nil`. A library class whose source cannot be read stays refused when its
constructor is known to write something.

Not thread-safe: the guard is a plain Boolean set before the work. A unit first used from two threads at once must call the routine from the application's start. Effects other units rely on without touching the globals (a registration, a print) move to the first use too: read the plan before `--apply`.