# Delphi by example: wrong and right

One wrong and one right Delphi example for each lint rule. Pairs so far: 41. A test lints and compiles the pairs: the wrong version is reported by its rule, the right version is not. The code is ours and MIT-licensed: copy it, teach with it, train on it.

One file per rule; [FORMAT.md](FORMAT.md) says how a file is written. The same data in one file, one JSON object per line: [rule-examples.jsonl](../../../rules/rule-examples.jsonl). On the command line: `drag-lint explain <rule-id>`.

## concurrency

* [`com-in-thread-without-coinitialize`](com-in-thread-without-coinitialize.md) - Code that runs on a worker thread (Execute of a TThread descendant, an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db
* [`object-freed-while-task-runs`](object-freed-while-task-runs.md) - A local object used by the code of a TTask or an anonymous thread is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db
* [`thread-execute-called-directly`](thread-execute-called-directly.md) - Execute of a TThread descendant is called like a plain method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: inherited Execute and a call through Self. Needs --db
* [`waitfor-result-ignored`](waitfor-result-ignored.md) - The TWaitResult of WaitFor(\<timeout>) is discarded: a timeout or an abandoned wait goes unnoticed (CWE-252). Test the result (= wrSignaled).

## data flow

* [`double-free`](double-free.md) - Object freed twice on a path with no reassignment between (double free)
* [`function-result-not-set`](function-result-not-set.md) - Function Result not assigned on every path
* [`loop-var-after-loop`](loop-var-after-loop.md) - Loop variable used after the loop
* [`managed-result-read-first`](managed-result-read-first.md) - Result of a string, dynamic array, interface or Variant function read before it is set
* [`not-assigned-interface`](not-assigned-interface.md) - Interface variable dereferenced before assignment (nil interface call)
* [`object-leak`](object-leak.md) - Created object may leak (not freed on every path)
* [`out-param-not-set`](out-param-not-set.md) - out parameter not assigned on every path
* [`overwrite-before-read`](overwrite-before-read.md) - Value overwritten before it is read
* [`used-before-assignment`](used-before-assignment.md) - Variable used before assignment; with an index (ref\_types) also a local passed by value or const to a method before it is assigned (1.52 EX1: folded in from by-value-arg-before-assignment); param case-else-assumed-exhaustive (1 = a case without else is assumed to match; default 0)
* [`write-only-local`](write-only-local.md) - Local assigned but never read

## modernize

* [`ifthen-to-if-expression`](ifthen-to-if-expression.md) - Both branches assign the same target -- Delphi 13 allows X := if C then A else B in one statement.
* [`index-loop-to-for-in`](index-loop-to-for-in.md) - Index loop only reads Items\[I] -- a for..in loop is shorter and cannot go out of range
* [`is-not-operator`](is-not-operator.md) - not (X is T) can be written X is not T (Delphi 13) -- the negation then reads as part of the type test.
* [`legacy-initialization-section`](legacy-initialization-section.md) - A unit ending in begin .. end. uses the legacy form of the initialization section; write initialization instead (the same code runs).
* [`legacy-tlist`](legacy-tlist.md) - Non-generic list read through a cast
* [`manual-min-max`](manual-min-max.md) - An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange
* [`unreadable-literal`](unreadable-literal.md) - Long numeric literal without digit separators -- write 1\_000\_000 (Delphi 13) so the magnitude reads at a glance.

## resource lifetime

* [`abstract-method-instantiation`](abstract-method-instantiation.md) - TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)
* [`container-items-leak`](container-items-leak.md) - Objects added to a container that does not own them are never freed
* [`create-inside-try`](create-inside-try.md) - Object constructed as the first statement inside its try..finally -- construct before the try
* [`destructor-not-nil-safe`](destructor-not-nil-safe.md) - Destructor dereferences a field that a raising constructor may have left nil
* [`destructor-without-override`](destructor-without-override.md) - Destructor not declared 'override' -- hides the inherited destructor (leak)
* [`field-created-not-freed`](field-created-not-freed.md) - Field created in a constructor is never freed by any method of the class -- the object leaks when the owner is destroyed
* [`field-free-without-nil`](field-free-without-nil.md) - Field freed outside the destructor keeps its dangling reference
* [`field-object-overwritten`](field-object-overwritten.md) - A class field that still holds an object the class made is given a new one, so the old object is never freed: created twice on one path, once per loop pass, or created at construction and replaced by a method (CWE-401). Needs --db. Free it first
* [`free-of-owned-item`](free-of-owned-item.md) - Item freed by hand although its OwnsObjects container frees it too -- double free
* [`free-of-parameter`](free-of-parameter.md) - Free of a by-value or const parameter -- the caller's reference now dangles
* [`freeandnil-on-interface`](freeandnil-on-interface.md) - FreeAndNil on an interface reference
* [`freeonterminate-then-wait`](freeonterminate-then-wait.md) - WaitFor or Free on a thread that has FreeOnTerminate set -- the thread may already be gone
* [`handle-leak`](handle-leak.md) - Windows handle is not closed
* [`mismatched-alloc-free`](mismatched-alloc-free.md) - Memory released by a call from a different family than the one that allocated it (GetMem/Dispose, New/FreeMem, ...) -- heap corruption
* [`new-object-read-and-dropped`](new-object-read-and-dropped.md) - A member of an object that a getter or function has just built for this one expression: Bag.Names.Add(S), where reading Names creates a new list every time. Nobody can free the object (CWE-401) and changes to it are lost. Proven by the ownership facts of the index; needs --db
* [`ota-notifier-not-removed`](ota-notifier-not-removed.md) - IDE notifier / wizard / binding registered through the Open Tools API is never removed -- the IDE calls freed code after unload
* [`raw-memory-leak`](raw-memory-leak.md) - GetMem or New without release
* [`redundant-assigned-free`](redundant-assigned-free.md) - 'if Assigned(X) then X.Free' -- the guard is redundant; Free and FreeAndNil already handle nil.
* [`unprotected-object-free`](unprotected-object-free.md) - Object created + freed without try-finally
* [`use-after-free`](use-after-free.md) - Object used after it was freed (Free, Destroy, DisposeOf, FreeAndNil)

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
