# Rule examples: wrong and right

One wrong and one right Delphi example for each lint rule. Pairs so far: 41. A test lints and compiles the pairs: the wrong version is reported by its rule, the right version is not. The code is ours and MIT-licensed: copy it, teach with it, train on it.

## concurrency

* [`com-in-thread-without-coinitialize`](Rule-Examples-concurrency#com-in-thread-without-coinitialize) - Code that runs on a worker thread (Execute of a TThread descendant, an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db
* [`object-freed-while-task-runs`](Rule-Examples-concurrency#object-freed-while-task-runs) - A local object used by the code of a TTask or an anonymous thread is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db
* [`thread-execute-called-directly`](Rule-Examples-concurrency#thread-execute-called-directly) - Execute of a TThread descendant is called like a plain method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: inherited Execute and a call through Self. Needs --db
* [`waitfor-result-ignored`](Rule-Examples-concurrency#waitfor-result-ignored) - The TWaitResult of WaitFor(\<timeout>) is discarded: a timeout or an abandoned wait goes unnoticed (CWE-252). Test the result (= wrSignaled).

## data flow

* [`double-free`](Rule-Examples-data-flow#double-free) - Object freed twice on a path with no reassignment between (double free)
* [`function-result-not-set`](Rule-Examples-data-flow#function-result-not-set) - Function Result not assigned on every path
* [`loop-var-after-loop`](Rule-Examples-data-flow#loop-var-after-loop) - Loop variable used after the loop
* [`managed-result-read-first`](Rule-Examples-data-flow#managed-result-read-first) - Result of a string, dynamic array, interface or Variant function read before it is set
* [`not-assigned-interface`](Rule-Examples-data-flow#not-assigned-interface) - Interface variable dereferenced before assignment (nil interface call)
* [`object-leak`](Rule-Examples-data-flow#object-leak) - Created object may leak (not freed on every path)
* [`out-param-not-set`](Rule-Examples-data-flow#out-param-not-set) - out parameter not assigned on every path
* [`overwrite-before-read`](Rule-Examples-data-flow#overwrite-before-read) - Value overwritten before it is read
* [`used-before-assignment`](Rule-Examples-data-flow#used-before-assignment) - Variable used before assignment; with an index (ref\_types) also a local passed by value or const to a method before it is assigned (1.52 EX1: folded in from by-value-arg-before-assignment); param case-else-assumed-exhaustive (1 = a case without else is assumed to match; default 0)
* [`write-only-local`](Rule-Examples-data-flow#write-only-local) - Local assigned but never read

## modernize

* [`ifthen-to-if-expression`](Rule-Examples-modernize#ifthen-to-if-expression) - Both branches assign the same target -- Delphi 13 allows X := if C then A else B in one statement.
* [`index-loop-to-for-in`](Rule-Examples-modernize#index-loop-to-for-in) - Index loop only reads Items\[I] -- a for..in loop is shorter and cannot go out of range
* [`is-not-operator`](Rule-Examples-modernize#is-not-operator) - not (X is T) can be written X is not T (Delphi 13) -- the negation then reads as part of the type test.
* [`legacy-initialization-section`](Rule-Examples-modernize#legacy-initialization-section) - A unit ending in begin .. end. uses the legacy form of the initialization section; write initialization instead (the same code runs).
* [`legacy-tlist`](Rule-Examples-modernize#legacy-tlist) - Non-generic list read through a cast
* [`manual-min-max`](Rule-Examples-modernize#manual-min-max) - An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange
* [`unreadable-literal`](Rule-Examples-modernize#unreadable-literal) - Long numeric literal without digit separators -- write 1\_000\_000 (Delphi 13) so the magnitude reads at a glance.

## resource lifetime

* [`abstract-method-instantiation`](Rule-Examples-resource-lifetime#abstract-method-instantiation) - TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)
* [`container-items-leak`](Rule-Examples-resource-lifetime#container-items-leak) - Objects added to a container that does not own them are never freed
* [`create-inside-try`](Rule-Examples-resource-lifetime#create-inside-try) - Object constructed as the first statement inside its try..finally -- construct before the try
* [`destructor-not-nil-safe`](Rule-Examples-resource-lifetime#destructor-not-nil-safe) - Destructor dereferences a field that a raising constructor may have left nil
* [`destructor-without-override`](Rule-Examples-resource-lifetime#destructor-without-override) - Destructor not declared 'override' -- hides the inherited destructor (leak)
* [`field-created-not-freed`](Rule-Examples-resource-lifetime#field-created-not-freed) - Field created in a constructor is never freed by any method of the class -- the object leaks when the owner is destroyed
* [`field-free-without-nil`](Rule-Examples-resource-lifetime#field-free-without-nil) - Field freed outside the destructor keeps its dangling reference
* [`field-object-overwritten`](Rule-Examples-resource-lifetime#field-object-overwritten) - A class field that still holds an object the class made is given a new one, so the old object is never freed: created twice on one path, once per loop pass, or created at construction and replaced by a method (CWE-401). Needs --db. Free it first
* [`free-of-owned-item`](Rule-Examples-resource-lifetime#free-of-owned-item) - Item freed by hand although its OwnsObjects container frees it too -- double free
* [`free-of-parameter`](Rule-Examples-resource-lifetime#free-of-parameter) - Free of a by-value or const parameter -- the caller's reference now dangles
* [`freeandnil-on-interface`](Rule-Examples-resource-lifetime#freeandnil-on-interface) - FreeAndNil on an interface reference
* [`freeonterminate-then-wait`](Rule-Examples-resource-lifetime#freeonterminate-then-wait) - WaitFor or Free on a thread that has FreeOnTerminate set -- the thread may already be gone
* [`handle-leak`](Rule-Examples-resource-lifetime#handle-leak) - Windows handle is not closed
* [`mismatched-alloc-free`](Rule-Examples-resource-lifetime#mismatched-alloc-free) - Memory released by a call from a different family than the one that allocated it (GetMem/Dispose, New/FreeMem, ...) -- heap corruption
* [`new-object-read-and-dropped`](Rule-Examples-resource-lifetime#new-object-read-and-dropped) - A member of an object that a getter or function has just built for this one expression: Bag.Names.Add(S), where reading Names creates a new list every time. Nobody can free the object (CWE-401) and changes to it are lost. Proven by the ownership facts of the index; needs --db
* [`ota-notifier-not-removed`](Rule-Examples-resource-lifetime#ota-notifier-not-removed) - IDE notifier / wizard / binding registered through the Open Tools API is never removed -- the IDE calls freed code after unload
* [`raw-memory-leak`](Rule-Examples-resource-lifetime#raw-memory-leak) - GetMem or New without release
* [`redundant-assigned-free`](Rule-Examples-resource-lifetime#redundant-assigned-free) - 'if Assigned(X) then X.Free' -- the guard is redundant; Free and FreeAndNil already handle nil.
* [`unprotected-object-free`](Rule-Examples-resource-lifetime#unprotected-object-free) - Object created + freed without try-finally
* [`use-after-free`](Rule-Examples-resource-lifetime#use-after-free) - Object used after it was freed (Free, Destroy, DisposeOf, FreeAndNil)

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
