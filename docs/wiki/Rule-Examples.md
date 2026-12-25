# Rule examples: wrong and right

One wrong and one right Delphi example for each lint rule. Pairs so far: 291. A test lints and compiles the pairs: the wrong version is reported by its rule, the right version is not. The code is ours and MIT-licensed: copy it, teach with it, train on it.

## bug patterns, A-D

* [`abs-of-smallest-integer`](Rule-Examples-bug-patterns-a-d#abs-of-smallest-integer) - Abs or negation of the smallest integer, and Abs of a hash value: the result stays negative
* [`absolute-overlay`](Rule-Examples-bug-patterns-a-d#absolute-overlay) - Variable declared absolute over another variable
* [`abstract-method-not-overridden`](Rule-Examples-bug-patterns-a-d#abstract-method-not-overridden) - Class leaves an inherited abstract method open
* [`address-of-local-returned`](Rule-Examples-bug-patterns-a-d#address-of-local-returned) - Address of a local variable or by-value parameter is returned -- it dangles once the routine exits
* [`address-of-nested-routine`](Rule-Examples-bug-patterns-a-d#address-of-nested-routine) - Address of a nested routine taken
* [`ambiguous-unit-reference`](Rule-Examples-bug-patterns-a-d#ambiguous-unit-reference) - Name declared by two used units: the last one in the uses list wins
* [`anonymous-thread-not-started`](Rule-Examples-bug-patterns-a-d#anonymous-thread-not-started) - Anonymous thread is created but never started
* [`argument-exception-unknown-parameter`](Rule-Examples-bug-patterns-a-d#argument-exception-unknown-parameter) - Argument exception names a parameter the routine does not have
* [`assign-override-unsafe-cast`](Rule-Examples-bug-patterns-a-d#assign-override-unsafe-cast) - Assign(Source: TPersistent) override that hard-casts Source without an is test, or never reaches inherited Assign for a Source of another class. Source as T is a checked cast and is not reported
* [`assignment-narrows`](Rule-Examples-bug-patterns-a-d#assignment-narrows) - Wider integer assigned to a narrower integer variable
* [`bad-bit-mask`](Rule-Examples-bug-patterns-a-d#bad-bit-mask) - Bit-mask test that is always true or always false (e.g. X and 0 or X or -1 compared) -- the mask is wrong
* [`bare-except`](Rule-Examples-bug-patterns-a-d#bare-except) - Bare except (no 'on E: ... do') catches every exception, even EOutOfMemory -- catch a specific exception class.
* [`bare-free-in-finally`](Rule-Examples-bug-patterns-a-d#bare-free-in-finally) - Free without a receiver in a finally section frees Self, the local object of the method is left
* [`bare-reraise-outside-handler`](Rule-Examples-bug-patterns-a-d#bare-reraise-outside-handler) - Bare raise outside every except handler: no exception to re-raise, fails at run time
* [`begin-end-pair-not-in-finally`](Rule-Examples-bug-patterns-a-d#begin-end-pair-not-in-finally) - BeginUpdate/EndUpdate style pair whose closing call is missing or not in a finally -- an exception leaves the resource held
* [`blocking-call-in-main-thread`](Rule-Examples-bug-patterns-a-d#blocking-call-in-main-thread) - Form or frame method waits with no time limit (WaitFor, WaitForSingleObject INFINITE, TTask.WaitForAll, TThread.Sleep) -- the UI freezes
* [`boolean-comparison-precedence`](Rule-Examples-bug-patterns-a-d#boolean-comparison-precedence) - Boolean comparison whose and / or binds tighter than the comparison
* [`case-magic-numbers`](Rule-Examples-bug-patterns-a-d#case-magic-numbers) - Case label is a literal -- consider naming the constant
* [`cast-before-free`](Rule-Examples-bug-patterns-a-d#cast-before-free) - Free is TObject's own method (Destroy is virtual): the cast adds nothing -- a wrong hard cast is not checked, and `as` raises EInvalidCast BEFORE freeing (the object leaks). Write X.Free.
* [`catch-all-not-handled`](Rule-Examples-bug-patterns-a-d#catch-all-not-handled) - `on E: Exception do` whose statement neither raises, logs nor reads the exception. An empty handler is try-except-swallowed's; a specific exception class is not reported
* [`char-count-as-bytes`](Rule-Examples-bug-patterns-a-d#char-count-as-bytes) - Character count used as a byte count
* [`char-range-almost-complete`](Rule-Examples-bug-patterns-a-d#char-range-almost-complete) - Character range misses the last of its class: a..y, A..Y, 0..8
* [`char-to-pchar`](Rule-Examples-bug-patterns-a-d#char-to-pchar) - PChar of a Char variable: the character code becomes the address. Cast a one-character string instead: PChar(string(C)).
* [`classname-string-compare`](Rule-Examples-bug-patterns-a-d#classname-string-compare) - Comparing ClassName (or ClassNameIs) to a string literal is fragile -- use 'is' or InheritsFrom().
* [`closure-captures-loop-local`](Rule-Examples-bug-patterns-a-d#closure-captures-loop-local) - Anonymous method captures a local assigned inside the loop and runs later -- every closure sees the last value
* [`code-after-exit`](Rule-Examples-bug-patterns-a-d#code-after-exit) - Unreachable code after a statement that always leaves (Exit/raise/Break/Continue/Halt)
* [`collection-modified-in-loop`](Rule-Examples-bug-patterns-a-d#collection-modified-in-loop) - Collection is modified while it is being iterated -- items are skipped or EListError is raised; iterate 'downto 0' or collect first. (Not a bug when the next statement is Break/Exit.)
* [`compare-result-equals-literal`](Rule-Examples-bug-patterns-a-d#compare-result-equals-literal) - The CompareStr family returns any positive or negative value, not only 1 and -1: comparing the result with 1 / -1 misses most results. Test the sign (> 0, \< 0) instead.
* [`comparison-same-operands`](Rule-Examples-bug-patterns-a-d#comparison-same-operands) - Both operands are identical -- the result is constant or the operand itself; likely a typo.
* [`component-default-mismatch`](Rule-Examples-bug-patterns-a-d#component-default-mismatch) - Property default value differs from the value the constructor sets -- forms that kept the default load the wrong value
* [`component-missing-free-notification`](Rule-Examples-bug-patterns-a-d#component-missing-free-notification) - Component-typed property stores a linked component without FreeNotification -- the field dangles when that component is freed
* [`component-setter-without-invalidate`](Rule-Examples-bug-patterns-a-d#component-setter-without-invalidate) - Property setter changes a field Paint reads but never calls Invalidate -- the control shows the old value
* [`const-string-param-mutated`](Rule-Examples-bug-patterns-a-d#const-string-param-mutated) - A routine mutates a const string parameter in place: P.Insert(..) (TStringHelper.Insert is System.Insert(Value, Self, ..) and writes through the caller's string, which corrupts the heap), Insert(.., P, ..), Delete(P, ..), SetLength(P, ..), UniqueString(P) or a write through PChar(P)\[I]. A non-const parameter, a local copy, P.Remove and P.Replace are not flagged. Copy first: Result:= P; System.Insert(.., Result, ..)
* [`constant-condition`](Rule-Examples-bug-patterns-a-d#constant-condition) - Condition is always the same constant -- likely dead code or a logic error.
* [`constant-index-out-of-range`](Rule-Examples-bug-patterns-a-d#constant-index-out-of-range) - Literal index outside the declared array bounds (or S\[0] on a 1-based string) -- range error or memory overrun
* [`constructor-call-on-instance`](Rule-Examples-bug-patterns-a-d#constructor-call-on-instance) - Constructor called on an existing instance -- nothing is allocated; write 'X := TFoo.Create(..)'.
* [`contradictory-condition`](Rule-Examples-bug-patterns-a-d#contradictory-condition) - A condition that is always True or always False: comparisons that exclude each other, or a test decided earlier
* [`control-char`](Rule-Examples-bug-patterns-a-d#control-char) - Control character or invalid UTF-8 byte in the source text
* [`control-flow-in-finally`](Rule-Examples-bug-patterns-a-d#control-flow-in-finally) - Exit/Break/Continue/Halt inside a finally block
* [`copy-paste-assignment`](Rule-Examples-bug-patterns-a-d#copy-paste-assignment) - Run of similar assignments where one right-hand side repeats another -- likely a copy-paste typo; silent when the source's type (a record or class of the unit without ancestor) has no member of the left-hand name
* [`createprocess-readonly-commandline`](Rule-Examples-bug-patterns-a-d#createprocess-readonly-commandline) - CreateProcess with a read-only command line
* [`createprocess-unquoted-path`](Rule-Examples-bug-patterns-a-d#createprocess-unquoted-path) - Program path in a CreateProcess / WinExec command line that holds a runtime value or a space and is not wrapped in double quotes (CWE-428)
* [`criticalsection-not-released`](Rule-Examples-bug-patterns-a-d#criticalsection-not-released) - Critical section acquired without a matching Leave/Release/TMonitor.Exit in finally
* [`dangling-else`](Rule-Examples-bug-patterns-a-d#dangling-else) - An else indented like an outer if belongs to the inner one
* [`dataset-edit-without-post`](Rule-Examples-bug-patterns-a-d#dataset-edit-without-post) - Dataset Edit/Append/Insert whose record is changed but never posted or cancelled
* [`debug-display-placeholder`](Rule-Examples-bug-patterns-a-d#debug-display-placeholder) - DebuggerDisplay attribute placeholder names no member of the decorated type
* [`delimited-text-without-strict`](Rule-Examples-bug-patterns-a-d#delimited-text-without-strict) - DelimitedText is parsed after Delimiter was set, but StrictDelimiter is never set in this routine: without it the list also splits at every blank and honours the quote character. Set StrictDelimiter := True next to the Delimiter assignment.
* [`destroy-called-directly`](Rule-Examples-bug-patterns-a-d#destroy-called-directly) - Destroy called instead of Free
* [`dfm-action-and-onclick`](Rule-Examples-bug-patterns-a-d#dfm-action-and-onclick) - A control has an Action and its own OnClick -- the OnClick handler runs instead of the action unless it calls the action itself
* [`dfm-circular-datasource`](Rule-Examples-bug-patterns-a-d#dfm-circular-datasource) - Master/detail or data source links in the form file form a cycle
* [`dfm-conflicting-accelerator`](Rule-Examples-bug-patterns-a-d#dfm-conflicting-accelerator) - Two sibling captions (or two items of one menu level) use the same Alt key -- the second one can not be reached by its underlined letter
* [`dfm-conflicting-shortcut`](Rule-Examples-bug-patterns-a-d#dfm-conflicting-shortcut) - Two actions of one action list, or two items of one menu, carry the same shortcut -- only one of them runs
* [`dfm-control-field-type-mismatch`](Rule-Examples-bug-patterns-a-d#dfm-control-field-type-mismatch) - Data-aware control does not suit the type of the persistent field it is bound to
* [`dfm-control-overlap`](Rule-Examples-bug-patterns-a-d#dfm-control-overlap) - A visible control covers a sibling in the same parent -- one of them is partly hidden
* [`dfm-duplicate-binding`](Rule-Examples-bug-patterns-a-d#dfm-duplicate-binding) - Two input controls in the form file are bound to the same data source and field
* [`dfm-duplicate-tab-order`](Rule-Examples-bug-patterns-a-d#dfm-duplicate-tab-order) - Two sibling controls of a form file store the same TabOrder -- the Tab key visits them in an arbitrary order
* [`dfm-hint-inactive`](Rule-Examples-bug-patterns-a-d#dfm-hint-inactive) - A control stores a Hint but ShowHint is False and ParentShowHint is False -- the hint is never shown
* [`dfm-master-without-fields`](Rule-Examples-bug-patterns-a-d#dfm-master-without-fields) - Dataset has a MasterSource but no MasterFields in the form file
* [`dfm-required-field-without-control`](Rule-Examples-bug-patterns-a-d#dfm-required-field-without-control) - Required persistent field has no visible data-aware control
* [`dictionary-get-without-check`](Rule-Examples-bug-patterns-a-d#dictionary-get-without-check) - Dictionary read with no key check -- raises when the key is missing
* [`division-by-zero-flow`](Rule-Examples-bug-patterns-a-d#division-by-zero-flow) - `X / V`, `X div V` or `X mod V` where a `V := 0` definition of the local reaches the division on at least one path (flow-sensitive, per routine). A divisor tested in an earlier condition or comparison is not reported; a literal 0 or zero constant divisor is division-by-zero-literal's
* [`division-by-zero-literal`](Rule-Examples-bug-patterns-a-d#division-by-zero-literal) - Float division by a literal zero (X / 0, X / 0.0) -- always raises EZeroDivide at runtime
* [`dll-export-unsafe`](Rule-Examples-bug-patterns-a-d#dll-export-unsafe) - Exported routine has no calling convention
* [`doc-deprecated-without-directive`](Rule-Examples-bug-patterns-a-d#doc-deprecated-without-directive) - Comment calls a routine or a type deprecated, the declaration has no deprecated directive
* [`double-checked-locking`](Rule-Examples-bug-patterns-a-d#double-checked-locking) - Double-checked locking: if F = nil then lock; if F = nil then F := ..Create. A field or unit global F; TInterlocked.CompareExchange and \[volatile] end the case
* [`dunitx-attribute-hygiene`](Rule-Examples-bug-patterns-a-d#dunitx-attribute-hygiene) - DUnitX fixture without a test, \[Ignore] without a reason, or \[Setup] / \[TearDown] used twice in one fixture
* [`duplicate-dictionary-key`](Rule-Examples-bug-patterns-a-d#duplicate-dictionary-key) - The same constant key is added to a dictionary twice: Add raises, AddOrSetValue loses a value
* [`duplicate-exception-handler`](Rule-Examples-bug-patterns-a-d#duplicate-exception-handler) - Two 'on \<Class>' handlers for the same class in one try -- the second is unreachable
* [`duplicate-interface-guid`](Rule-Examples-bug-patterns-a-d#duplicate-interface-guid) - Two interfaces declare the same GUID
* [`duplicate-logical-operand`](Rule-Examples-bug-patterns-a-d#duplicate-logical-operand) - The same Boolean operand twice in one and / or chain

## bug patterns, E-M

* [`empty-case-branch`](Rule-Examples-bug-patterns-e-m#empty-case-branch) - Empty case branch -- the label has no statement (forgotten body, or add a comment if intentional).
* [`empty-conditional`](Rule-Examples-bug-patterns-e-m#empty-conditional) - Empty then/else branch is a no-op -- a stray ';' after 'then'/'else', a missing statement, or an empty begin..end.
* [`empty-except`](Rule-Examples-bug-patterns-e-m#empty-except) - Empty except block silently swallows every exception -- log it or re-raise.
* [`empty-finally`](Rule-Examples-bug-patterns-e-m#empty-finally) - Empty finally block does nothing -- remove it, or release the resource it was meant to free.
* [`empty-loop-body`](Rule-Examples-bug-patterns-e-m#empty-loop-body) - Empty loop body -- a stray ';' after 'do', or a busy-wait that should sleep/yield.
* [`empty-on-handler`](Rule-Examples-bug-patterns-e-m#empty-on-handler) - Empty exception handler ('on ... do ;') silently swallows the exception -- log it or re-raise.
* [`empty-procedure-body`](Rule-Examples-bug-patterns-e-m#empty-procedure-body) - Empty procedure/function body
* [`enum-bare-read-scoped`](Rule-Examples-bug-patterns-e-m#enum-bare-read-scoped) - A bare name spelled like a value of a visible $SCOPEDENUMS ON enum -- warning when it binds to another symbol of that name and the types say the enum may be meant (that symbol, or the site target, is of the enum type), hint when it stays unbound and nothing else carries the name (E2003); write TEnum.Value
* [`enum-explicit-values-no-rtti`](Rule-Examples-bug-patterns-e-m#enum-explicit-values-no-rtti) - An enum declaration whose explicit values are not the natural ordinals 0..n ((Elem1 = -2, Elem2 = 0) or (a = 1, b)): the enum carries no RTTI, so GetEnumName, TValue, published properties and streaming cannot use it. OFF by default
* [`enum-ordinal-cast`](Rule-Examples-bug-patterns-e-m#enum-ordinal-cast) - A hard-coded enum ordinal -- a literal cast to an enum type TEnum(5), an enum's ordinal compared with a literal (Ord(X) = 3), or case Ord(X) of with literal labels; inserting or reordering a value silently changes the meaning. Ord() against Ord(), a negative sentinel TEnum(-1) and an enum whose values are all pinned (= N) are exempt; one dl:ok on the enum TYPE line reviews every cast of it
* [`enum-raw-literal`](Rule-Examples-bug-patterns-e-m#enum-raw-literal) - An enum value read as a character (Char / AnsiChar / Chr, with or without Ord) and compared with, case'd over or assigned a char literal, or an enum cast from the ordinal of a char literal: name the enum member. The integer-literal shapes are enum-ordinal-cast's. OFF by default
* [`enum-read-inside-with`](Rule-Examples-bug-patterns-e-m#enum-read-inside-with) - A bare name inside a with body names an enum value AND a member of the with-target -- the compiler binds the member, drag-lint's index records the enum value
* [`epsilon-compare-without-abs`](Rule-Examples-bug-patterns-e-m#epsilon-compare-without-abs) - A - B \< Eps without Abs is also True when A is far below B
* [`epsilon-too-small`](Rule-Examples-bug-patterns-e-m#epsilon-too-small) - Float comparison Abs(A - B) \< epsilon with an epsilon at or below 1E-300 (MinDouble, 5E-324) -- never true for real values
* [`equals-constant-result`](Rule-Examples-bug-patterns-e-m#equals-constant-result) - Equals override always returns the same answer
* [`equals-overload-not-override`](Rule-Examples-bug-patterns-e-m#equals-overload-not-override) - Equals(T) declared without an override of Equals(TObject): the RTL never calls it
* [`equals-unrelated-types`](Rule-Examples-bug-patterns-e-m#equals-unrelated-types) - Objects of unrelated classes compared (A.Equals(B), A.ClassType = TFoo): never equal
* [`equals-without-gethashcode`](Rule-Examples-bug-patterns-e-m#equals-without-gethashcode) - Equals overridden without GetHashCode (or the reverse)
* [`equals-without-nil-check`](Rule-Examples-bug-patterns-e-m#equals-without-nil-check) - Equals override reads its argument without a nil or class test
* [`evaluation-order-dependence`](Rule-Examples-bug-patterns-e-m#evaluation-order-dependence) - One expression, argument list or array constructor in which a call changes something another part uses: Foo(Bump(I), I), \[Next, Next], S.Pop - S.Pop. Delphi promises no order for operands and arguments, so the value can change with the compiler (CWE-758). Only effects the index proves count; needs --db
* [`event-call-without-assigned`](Rule-Examples-bug-patterns-e-m#event-call-without-assigned) - Event field called without an Assigned check
* [`except-handler-order`](Rule-Examples-bug-patterns-e-m#except-handler-order) - A later exception handler is shadowed by an earlier one
* [`except-only-reraises`](Rule-Examples-bug-patterns-e-m#except-only-reraises) - try..except whose handlers only raise the exception again has no effect
* [`exception-as-loop-control`](Rule-Examples-bug-patterns-e-m#exception-as-loop-control) - Inside a loop an exception is raised and caught again only to skip a value
* [`exception-constructed-but-not-raised`](Rule-Examples-bug-patterns-e-m#exception-constructed-but-not-raised) - Exception E...Create(...) constructed as a statement but never raised
* [`exception-empty-message`](Rule-Examples-bug-patterns-e-m#exception-empty-message) - Exception raised with an empty message
* [`exception-escapes-thread`](Rule-Examples-bug-patterns-e-m#exception-escapes-thread) - Thread body has no top-level try..except -- an unhandled exception silently ends the thread
* [`exception-freed`](Rule-Examples-bug-patterns-e-m#exception-freed) - Exception object freed by hand in its handler
* [`exhaustive-enum-case`](Rule-Examples-bug-patterns-e-m#exhaustive-enum-case) - case on an enum type omits some members and has no else (store-aware; same-file enums covered without a DB)
* [`explicit-bitwise-not`](Rule-Examples-bug-patterns-e-m#explicit-bitwise-not) - not \<literal> is evaluated in the literal's own integer type (Integer / Cardinal / Int64), not in the type of the context -- write the type: not Byte($0F), not Cardinal($0F), or use a typed constant.
* [`field-could-be-local`](Rule-Examples-bug-patterns-e-m#field-could-be-local) - Private field is used in one routine only and written before it is read: it could be a local variable
* [`field-written-under-read-lock`](Rule-Examples-bug-patterns-e-m#field-written-under-read-lock) - A field of the class is written between BeginRead and EndRead of a read-write lock: the readers that share the lock race on it (CWE-362). Needs --db

## complexity

* [`boolean-expression-complexity`](Rule-Examples-complexity#boolean-expression-complexity) - Boolean expression has more than N and/or/xor operators
* [`case-with-too-few-branches`](Rule-Examples-complexity#case-with-too-few-branches) - case has fewer than N branches -- an if is clearer
* [`class-too-large`](Rule-Examples-complexity#class-too-large) - A class whose method implementations add up to more than 1500 lines (threshold class-too-large): the sum over every Class.Method of the unit, nested classes counted under their own path; short Get\*/Set\* accessors (at most 6 lines) are not counted, and a class whose methods are 90 % or more such accessors (class-too-large.accessor-pct) is a generated data class and is skipped. Records, helpers, interfaces and object types are not classes here. Split the class
* [`cognitive-complexity`](Rule-Examples-complexity#cognitive-complexity) - Cognitive complexity is too high (nesting-weighted)
* [`cyclomatic-complexity`](Rule-Examples-complexity#cyclomatic-complexity) - Cyclomatic complexity is too high
* [`deep-nesting`](Rule-Examples-complexity#deep-nesting) - Nesting is too deep
* [`duplicate-code`](Rule-Examples-complexity#duplicate-code) - Duplicated code block detected (Type-2, renamed-identifier tolerant)

## concurrency

* [`com-in-thread-without-coinitialize`](Rule-Examples-concurrency#com-in-thread-without-coinitialize) - Code that runs on a worker thread (Execute of a TThread descendant, an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db
* [`object-freed-while-task-runs`](Rule-Examples-concurrency#object-freed-while-task-runs) - A local object used by the code of a TTask or an anonymous thread is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db
* [`thread-execute-called-directly`](Rule-Examples-concurrency#thread-execute-called-directly) - Execute of a TThread descendant is called like a plain method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: inherited Execute and a call through Self. Needs --db
* [`waitfor-result-ignored`](Rule-Examples-concurrency#waitfor-result-ignored) - The TWaitResult of WaitFor(\<timeout>) is discarded: a timeout or an abandoned wait goes unnoticed (CWE-252). Test the result (= wrSignaled).

## data flow

* [`constant-return`](Rule-Examples-data-flow#constant-return) - Function whose every assignment to Result is the same literal
* [`dead-store-before-out-arg`](Rule-Examples-data-flow#dead-store-before-out-arg) - Value overwritten by an out argument before it is read; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method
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

## dead code

* [`boolean-comparison-true`](Rule-Examples-dead-code#boolean-comparison-true) - Redundant comparison with boolean literal (use the expression directly)
* [`boolean-result-returned-directly`](Rule-Examples-dead-code#boolean-result-returned-directly) - Redundant if/else assigning True/False to Result. Write 'Result := \<cond>' (or 'Result := not \<cond>') directly.
* [`case-same-branches`](Rule-Examples-dead-code#case-same-branches) - Case branches have identical bodies -- merge the labels or the branches are a copy-paste error
* [`commented-out-code`](Rule-Examples-dead-code#commented-out-code) - Comment appears to be commented-out code (assignment or call); an example indented under the prose of its comment block and a comment in a DB-RAD generated routine are not reported
* [`dfm-component-unused`](Rule-Examples-dead-code#dfm-component-unused) - Non-visual form-file component that no form-file property links, that binds no event, that no code names and that no string looks up (FindComponent); lint-all only

## dependency injection

* [`di-build-missing`](Rule-Examples-dependency-injection#di-build-missing) - The project registers types with a Spring4D container and no call to the container's Build exists anywhere in it (a Build resolved to a class that is no container does not count): the registrations are never completed. One finding, on the first registration. Silent without a program or without a registration in the index; a Build in a package outside the index is not seen. Project-wide
* [`di-captive-dependency`](Rule-Examples-dependency-injection#di-captive-dependency) - A Spring4D singleton registration whose implementation is injected (the \[Inject] or else the greediest constructor of the nearest class that declares one, or an \[Inject] field / property) with an interface registered only transient or singleton-per-thread: the dependency is captured for the life of the program and, per-thread, used from every thread. TFunc\<I> / Lazy\<I> parameters, pooled or custom lifetimes and an interface also registered as a singleton are not reported. Project-wide
* [`di-duplicate-registration`](Rule-Examples-dependency-injection#di-duplicate-registration) - One interface (and registration name) registered twice by reachable code: one finding per pair of registering routines, at the later registration. A registration marked AsDefault and one in a routine nothing reaches (di-registration-unreachable) do not count. Project-wide
* [`di-impl-not-implementing`](Rule-Examples-dependency-injection#di-impl-not-implementing) - RegisterType\<TFoo>.Implements\<IBar> where neither TFoo nor any ancestor implements IBar (interface inheritance counts): Spring4D raises ERegistrationException when the container is built. Silent when IBar or TFoo is not in the index or the heritage passes through a class the index does not hold. Project-wide
* [`di-per-thread-in-task`](Rule-Examples-dependency-injection#di-per-thread-in-task) - A Spring4D Resolve\<I> inside the anonymous routine passed to TTask.Run / TTask.Future / TThread.CreateAnonymousThread / TParallel.For / QueueWorkItem, for an interface registered singleton-per-thread: pool threads are reused, so the instance is shared by every task that ran on the thread. A closure handed to TThread.Queue / Synchronize inside it runs on the main thread and is not reported. Project-wide
* [`di-register-after-build`](Rule-Examples-dependency-injection#di-register-after-build) - A Register...\<T> call on a container after that container's Build in the same routine (receiver text compared without case, source order; not across routines, not in different branches of one if..else): the container is already built, so the registration is lost or raises
* [`di-registered-never-resolved`](Rule-Examples-dependency-injection#di-registered-never-resolved) - An interface registered with the container that nothing resolves, nothing injects (constructor parameter, \[Inject] member) and no RegisterInstance / factory span names. Silent when any Resolve uses a generic type parameter (it can resolve anything), without a program or without a registration in the index. OFF by default: container-wide dead-registration noise. Project-wide
* [`di-registration-error-swallowed`](Rule-Examples-dependency-injection#di-registration-error-swallowed) - A container registration inside a try..except that swallows (one finding per registration), or inside a closure given to a routine that swallows (SafeRegister: ONE finding on the helper, not per call site): duplicate or broken registrations are lost silently
* [`di-registration-unreachable`](Rule-Examples-dependency-injection#di-registration-unreachable) - A routine holding Spring4D container registrations that nothing reaches: no resolved or by-name caller chain leads to the program body, an initialization section, an event binding or a virtual, published or interface method -- a dead container configuration whose registrations never run. Only the root of a dead chain is reported (the routine nothing calls); routines reached only from it are counted in its finding. Project-wide; silent without a program in the index
* [`di-resolve-in-hot-handler`](Rule-Examples-dependency-injection#di-resolve-in-hot-handler) - A Spring4D Resolve\<I> inside a handler that runs for every row or paint: a procedure named like OnCalcFields / OnGetText / OnDrawCell / OnCustomDrawCell / OnTimer / Paint, or bound to one of those events in the form's .dfm. The lookup repeats on every call: resolve once and keep the instance. Project-wide
* [`di-resolve-in-loop`](Rule-Examples-dependency-injection#di-resolve-in-loop) - Resolve\<I> of the container runs on every iteration of a for / while / repeat loop: resolve once before the loop and reuse the instance
* [`di-resolve-unregistered`](Rule-Examples-dependency-injection#di-resolve-unregistered) - A Spring4D Resolve\<I> reachable from the program, in any expression position (assigned, an if-condition, an argument), for an interface that no registration in the project names (RegisterType..Implements, RegisterInstance, RegisterFactory, or a self-registered class implementing it). Generic parameters of the enclosing routine or class are wildcards; TryResolve and resolves in routines nothing reaches are skipped. Project-wide; silent without a program or without any registration in the index
* [`di-service-locator`](Rule-Examples-dependency-injection#di-service-locator) - Resolve\<I> in a unit that holds no registration: the unit is not a composition root, so this is service-locator use; take the dependency by constructor. Not reported: a Resolve on a parameter of the routine (a factory handed the container), one assigned to a unit-level variable (the unit's lazy global accessor), one in ServiceCreate / ServiceStart / ServiceExecute of a class(TService). OFF by default

## documentation

* [`doc-drift`](Rule-Examples-documentation#doc-drift) - DocInsight comment has drifted from the code it documents (--fix repairs the mechanically-safe subset)
* [`doc-engine-refresh`](Rule-Examples-documentation#doc-engine-refresh) - Engine-written doc text (managed facts block or marked \<summary>) is behind the index -- run lint --fix or document --apply to refresh it
* [`doc-malformed-summary`](Rule-Examples-documentation#doc-malformed-summary) - Doc summary opens like a declaration (procedure Foo(...)) instead of a description
* [`doc-orphan-block`](Rule-Examples-documentation#doc-orphan-block) - Managed facts block is attached to no declaration -- a previous --apply stacked it above an existing block
* [`doc-param-no-description`](Rule-Examples-documentation#doc-param-no-description) - A \<param> tag is present but has no description -- the parameter's meaning is still undocumented
* [`doc-param-not-in-signature`](Rule-Examples-documentation#doc-param-not-in-signature) - A \<param> tag names a parameter the routine does not declare
* [`doc-placeholder`](Rule-Examples-documentation#doc-placeholder) - Doc summary is a template placeholder (Summary here ...), not a description

## firedac

* [`calc-field-read-before-calculated`](Rule-Examples-firedac#calc-field-read-before-calculated) - The OnCalcFields handler of a dataset reads a calculated field (FieldKind = fkCalculated in the .dfm) before it assigns it: the dataset cleared it, so the read sees Null
* [`dataset-open-without-close`](Rule-Examples-firedac#dataset-open-without-close) - Dataset opened without a matching Close in finally
* [`field-by-name-in-loop`](Rule-Examples-firedac#field-by-name-in-loop) - FieldByName called inside a loop -- cache the field

## metrics

* [`deep-inheritance`](Rule-Examples-metrics#deep-inheritance) - Class inheritance is too deep (DIT)
* [`fan-in`](Rule-Examples-metrics#fan-in) - Class is referenced by too many other classes (afferent coupling Ca)
* [`fan-out`](Rule-Examples-metrics#fan-out) - Class depends on too many other classes (efferent coupling Ce; aliases CBO)

## modernize

* [`argument-equals-default`](Rule-Examples-modernize#argument-equals-default) - The last arguments of a call repeat the default values of their parameters
* [`comparison-plus-one`](Rule-Examples-modernize#comparison-plus-one) - X >= Y + 1 on whole numbers is X > Y
* [`exception-create-format`](Rule-Examples-modernize#exception-create-format) - E.Create(Format(..)) is E.CreateFmt(..)
* [`ifthen-to-if-expression`](Rule-Examples-modernize#ifthen-to-if-expression) - Both branches assign the same target -- Delphi 13 allows X := if C then A else B in one statement.
* [`index-loop-to-for-in`](Rule-Examples-modernize#index-loop-to-for-in) - Index loop only reads Items\[I] -- a for..in loop is shorter and cannot go out of range
* [`is-not-operator`](Rule-Examples-modernize#is-not-operator) - not (X is T) can be written X is not T (Delphi 13) -- the negation then reads as part of the type test.
* [`legacy-initialization-section`](Rule-Examples-modernize#legacy-initialization-section) - A unit ending in begin .. end. uses the legacy form of the initialization section; write initialization instead (the same code runs).
* [`legacy-tlist`](Rule-Examples-modernize#legacy-tlist) - Non-generic list read through a cast
* [`manual-min-max`](Rule-Examples-modernize#manual-min-max) - An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange
* [`unreadable-literal`](Rule-Examples-modernize#unreadable-literal) - Long numeric literal without digit separators -- write 1\_000\_000 (Delphi 13) so the magnitude reads at a glance.

## naming

* [`confusable-identifier`](Rule-Examples-naming#confusable-identifier) - Two declarations differ only by underscores
* [`const-casing`](Rule-Examples-naming#const-casing) - Constant name casing
* [`ctor-dtor-name`](Rule-Examples-naming#ctor-dtor-name) - A constructor of a class should be called Create\* and a destructor Destroy; other names break the Delphi convention and hide the ownership contract.
* [`field-name-prefix`](Rule-Examples-naming#field-name-prefix) - Field name must carry the configured prefix

## other

* [`application-terminate-in-library`](Rule-Examples-other#application-terminate-in-library) - Application.Terminate in a unit may end the application -- callers outside the main form cannot see it.
* [`approx-constant`](Rule-Examples-other#approx-constant) - Literal approximates a well-known constant (Pi, E, Sqrt(2), Ln(2), golden ratio) -- use the named constant from System.Math/System for full precision.
* [`assert-call`](Rule-Examples-other#assert-call) - Assert without a message argument -- add a second argument describing the failure.
* [`checks-disabled-directive`](Rule-Examples-other#checks-disabled-directive) - Compiler safety directive switched off ({$R-} / {$Q-} / {$J+}) -- range/overflow checks stay off for the rest of the unit; scope it with {$R+} afterwards or document why.
* [`compiler-magic-comments`](Rule-Examples-other#compiler-magic-comments) - TODO/FIXME/HACK comment, or raise ENotImplemented -- unfinished work, track in issue tracker
* [`component-palette-icon`](Rule-Examples-other#component-palette-icon) - Registered component has no palette bitmap in the .dcr / .res the unit includes
* [`concat-in-loop`](Rule-Examples-other#concat-in-loop) - S := S + X inside a loop is O(n^2) -- each '+' allocates a new string. Accumulate with TStringList or use string.Join.
* [`directive-not-restored`](Rule-Examples-other#directive-not-restored) - A compiler switch ({$POINTERMATH ON}, {$B+}, {$H-} ...; 14 switches, long, short and compound forms) set to a non-default value after the first routine of the implementation and never set back later in the file. R / Q / J, WARN / WARNINGS / HINTS and project-dependent switches belong to checks-disabled-directive and warnings-off-not-restored. Restore the default
* [`dunitx-expected-exception-without-fail`](Rule-Examples-other#dunitx-expected-exception-without-fail) - A \[Test] method that catches a typed exception without an Assert.Fail in the try part, a re-raise, or a flag read afterwards: the test passes when nothing is raised
* [`dunitx-test-without-assert`](Rule-Examples-other#dunitx-test-without-assert) - DUnitX test method that checks nothing

## platform

* [`asm-without-win64-variant`](Rule-Examples-platform#asm-without-win64-variant) - asm block without a 64-bit variant
* [`component-fixed-pixels`](Rule-Examples-platform#component-fixed-pixels) - Drawing call in a paint / resize routine uses a fixed pixel value -- too small above 96 dpi
* [`component-hardcoded-color`](Rule-Examples-platform#component-hardcoded-color) - Paint routine uses a hard-coded colour -- ignores system colours and VCL styles
* [`control-fixed-bounds`](Rule-Examples-platform#control-fixed-bounds) - Control bounds set to a fixed pixel value in code -- does not follow screen scaling
* [`default-encoding-io`](Rule-Examples-platform#default-encoding-io) - TStrings-style LoadFromFile/SaveToFile with no explicit TEncoding -- defaults to the BOM, else ANSI/locale; the TFile text API and TStreamReader/Writer (UTF-8 by default), a type-name receiver and an encoding passed as a call or variable are exempt
* [`deprecated-rtl-function`](Rule-Examples-platform#deprecated-rtl-function) - Obsolete routine (RTL string helper, 32-bit-only Get/SetWindowLong or Get/SetClassLong, TThread.Resume/Suspend) -- use TEncoding / the \*Ptr variant / TThread.Start.

## policy

* [`contract-unit-declares-class`](Rule-Examples-policy#contract-unit-declares-class) - Contract unit (Intf / Interfaces / Contracts) declares a class
* [`disallowed-dfm-property`](Rule-Examples-policy#disallowed-dfm-property) - Form-file property forbidden by the project policy table (disallowed.dfm\_properties, or disallowed.names entries starting dfm:)
* [`disallowed-method`](Rule-Examples-policy#disallowed-method) - Call to a method the project configuration disallows -- see the configured reason
* [`disallowed-name`](Rule-Examples-policy#disallowed-name) - Use of an identifier the project configuration disallows -- see the configured reason
* [`disallowed-type`](Rule-Examples-policy#disallowed-type) - Use of a type the project configuration disallows -- see the configured reason

## project wide

* [`ancestor-not-in-project`](Rule-Examples-project-wide#ancestor-not-in-project) - A form / frame / data module inherits from a class declared in no unit of the project and not in the platform library -- the project compiles only where that unit happens to be on the search path; add the unit to the .dproj / .dpr
* [`argument-narrows`](Rule-Examples-project-wide#argument-narrows) - A call passes a variable, field or function result of a wider numeric type than the by-value parameter (Int64 to Integer): the compiler truncates silently; needs a 1.44 index (ref\_types)
* [`assert-with-side-effect`](Rule-Examples-project-wide#assert-with-side-effect) - A routine with a PROVEN effect (writes a field, a global, a parameter or frees storage) is called inside Assert -- release builds compile Assert out, so the effect happens in Debug only
* [`circular-uses`](Rule-Examples-project-wide#circular-uses) - Circular unit dependency (a uses-graph cycle among project units)
* [`cycle-edge-in-include`](Rule-Examples-project-wide#cycle-edge-in-include) - A uses entry or a declaration that a uses cycle runs through is written in an include file -- drag-lint never edits an include, so `cycles --fix` cannot untangle it; write it in the .pas
* [`cycle-participant-unit`](Rule-Examples-project-wide#cycle-participant-unit) - This unit is one of the units of a circular unit dependency -- the per-unit view of circular-uses, pointing at `cycles --plan`
* [`data-clump`](Rule-Examples-project-wide#data-clump) - The same group of three or more parameters (name and type) travels together through three or more differently named routines -- the `metrics` repeated-parameter-group section as a rule; one finding per group at its first routine; group them in a record or class. OFF by default since 1.68 (DEFAULTS168; contract-mandated signatures and thin forwarders are not carriers)
* [`datamodule-component-unused`](Rule-Examples-project-wide#datamodule-component-unused) - A data component of a data module that no code reference names, no .dfm binds and no string literal spells
* [`datamodule-form-global`](Rule-Examples-project-wide#datamodule-form-global) - A unit declaring a TDataModule descendant reaches another unit's global form variable -- the data layer now needs that form to exist
* [`datamodule-too-large`](Rule-Examples-project-wide#datamodule-too-large) - A data module above the size limits: more than 25 datasets, more than 300 components or more than 60 units naming it -- one module every screen depends on
* [`datamodule-ui-unit-in-uses`](Rule-Examples-project-wide#datamodule-ui-unit-in-uses) - A data module's unit lists a UI unit (Forms, Dialogs, controls) or a form unit of the project -- the data layer depends on the user interface
* [`dataset-shared-by-unrelated-forms`](Rule-Examples-project-wide#dataset-shared-by-unrelated-forms) - A dataset of a data module used by 3 or more forms that do not open one another -- they share one cursor, filter and state
* [`dependent-project-not-recompiled`](Rule-Examples-project-wide#dependent-project-not-recompiled) - A dl:shared unit was changed after another project that also compiles it last built -- that project still holds object code for the older text
* [`dfm-event-handler-missing`](Rule-Examples-project-wide#dfm-event-handler-missing) - A .dfm names an event handler that the form class and its ancestors do not declare -- the form fails to load
* [`dfm-property-not-declared`](Rule-Examples-project-wide#dfm-property-not-declared) - A .dfm sets a property that the component's class and its ancestors do not declare -- the form fails to load or silently drops the setting
* [`discarded-effect-free-result`](Rule-Examples-project-wide#discarded-effect-free-result) - A proven effect-free value-returning routine is called in statement position and its result discarded -- the call does nothing
* [`duplicate-global-decl`](Rule-Examples-project-wide#duplicate-global-decl) - The same name is declared at interface unit level in two or more units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on uses order; or a project global that ALSO exists in a library unit the declaring file uses (masking an RTL name -- almost always a naming error; no autofix, a refactoring tool knows which one you meant)
* [`effect-free-in-loop-invariant`](Rule-Examples-project-wide#effect-free-in-loop-invariant) - A PROVEN effect-free call inside a loop whose arguments, and the state it reads, cannot change in that loop -- it can move before the loop
* [`enum-helper-separate-units`](Rule-Examples-project-wide#enum-helper-separate-units) - Enum helper (record/class helper) is declared in a different unit than its target enum -- consider co-locating
* [`enum-ord-out-of-domain`](Rule-Examples-project-wide#enum-ord-out-of-domain) - A FieldByName of an enumeration column (field repository ENUMTYPE) assigned a number that is no value of the enumeration, or Ord() of another enumeration
* [`enum-ordinal-persisted`](Rule-Examples-project-wide#enum-ordinal-persisted) - An enum whose ordinal crosses a stream / pipe / dataset / registry boundary (an ordinal cast TEnum(x) or Ord(v) in a routine that also calls a sink from rules\\enum-persist-sinks.txt) has values with implicit ordinals -- inserting or reordering a value silently changes stored data; pin each value (= N)
* [`field-written-never-read`](Rule-Examples-project-wide#field-written-never-read) - A private field (or any field of an implementation-section class) is assigned but nothing reads it -- the value is stored for nobody; equal fields of 5 or more classes are one finding with a count

## refactoring

* [`boolean-assign-if`](Rule-Examples-refactoring#boolean-assign-if) - if/else only assigns True and False to the same variable; assign the condition directly (V := Cond, or V := not Cond).
* [`boolean-flag-parameter`](Rule-Examples-refactoring#boolean-flag-parameter) - Boolean flag parameter selects behavior -- consider splitting the routine
* [`collapsible-if`](Rule-Examples-refactoring#collapsible-if) - Nested if without else can be collapsed into one condition: if A and B then ...
* [`const-group-enum`](Rule-Examples-refactoring#const-group-enum) - An integer type alias (TLevel = type SmallInt) with a gapless family of 3 or more integer consts in the same unit (typed X: TLevel = 2, or named TLevel\_X = SmallInt(2)): an enum in disguise. OFF by default
* [`contains-before-remove`](Rule-Examples-refactoring#contains-before-remove) - if D.ContainsKey(K) then D.Remove(K): TDictionary.Remove is already a no-op for a missing key, so the test only costs a second lookup. Call D.Remove(K) directly.
* [`derived-variable`](Rule-Examples-refactoring#derived-variable) - A field that the methods of its class assign at two or more places, always with the same expression over other fields of the class (a constructor or destructor zeroing it does not count): replace the derived variable with a query. OFF by default
* [`double-dictionary-lookup`](Rule-Examples-refactoring#double-dictionary-lookup) - ContainsKey followed by an indexed read looks the key up twice -- use TryGetValue
* [`else-after-exit`](Rule-Examples-refactoring#else-after-exit) - else after a branch that ends in Exit/raise/Continue/Break -- drop the else to cut nesting (on an else-if chain arm only when every earlier arm leaves too)
* [`extract-constant`](Rule-Examples-refactoring#extract-constant) - Extract the literal at --fix-line / --col into a named constant (on demand: reports only when its fix is asked for)
* [`feature-envy`](Rule-Examples-refactoring#feature-envy) - Method accesses another class more than its own -- Move Method closer to the data it uses

## resource lifetime

* [`abstract-method-instantiation`](Rule-Examples-resource-lifetime#abstract-method-instantiation) - TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)
* [`class-passed-as-interface`](Rule-Examples-resource-lifetime#class-passed-as-interface) - Object of a reference-counted class passed to an interface parameter
* [`com-string-ownership`](Rule-Examples-resource-lifetime#com-string-ownership) - SysFreeString on a Delphi string, or SysAllocString copied into one
* [`container-items-leak`](Rule-Examples-resource-lifetime#container-items-leak) - Objects added to a container that does not own them are never freed
* [`create-inside-try`](Rule-Examples-resource-lifetime#create-inside-try) - Object constructed as the first statement inside its try..finally -- construct before the try
* [`destructor-not-nil-safe`](Rule-Examples-resource-lifetime#destructor-not-nil-safe) - Destructor dereferences a field that a raising constructor may have left nil
* [`destructor-without-override`](Rule-Examples-resource-lifetime#destructor-without-override) - Destructor not declared 'override' -- hides the inherited destructor (leak)
* [`field-created-not-freed`](Rule-Examples-resource-lifetime#field-created-not-freed) - Field created in a constructor is never freed by any method of the class -- the object leaks when the owner is destroyed
* [`field-free-without-nil`](Rule-Examples-resource-lifetime#field-free-without-nil) - Field freed outside the destructor keeps its dangling reference
* [`field-object-overwritten`](Rule-Examples-resource-lifetime#field-object-overwritten) - A class field that still holds an object the class made is given a new one, so the old object is never freed: created twice on one path, once per loop pass, or created at construction and replaced by a method (CWE-401). Needs --db. Free it first
* [`field-ownership-unclear`](Rule-Examples-resource-lifetime#field-ownership-unclear) - Field created by the class, never freed by it and handed out -- ownership unclear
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

## security

* [`alloc-size-from-data`](Rule-Examples-security#alloc-size-from-data) - Memory is sized (SetLength, GetMem, AllocMem, ReallocMem, Stream.Size) by a number read from a stream, reader or handle in the same routine, with no comparison with an upper limit in between: damaged or hostile data can ask for gigabytes (CWE-789)
* [`bidi-control`](Rule-Examples-security#bidi-control) - Bidirectional control character in the source: the code can read differently from how it compiles
* [`cleartext-credential-storage`](Rule-Examples-security#cleartext-credential-storage) - Secret stored in clear text (CWE-312, CWE-256) -- WriteString of a password/secret/token key; encrypt it (DPAPI) or keep it in a secret store.
* [`cleartext-protocol`](Rule-Examples-security#cleartext-protocol) - Clear-text protocol (CWE-319) -- FTP and Telnet send credentials and data unencrypted; use SFTP / FTPS (TIdFTP with UseTLS) or SSH.
* [`cleartext-transport`](Rule-Examples-security#cleartext-transport) - Cleartext transport (CWE-319) -- an http:// URL or TLS switched off; use https:// / UseTLS = utUseRequireTLS.
* [`cookie-not-httponly`](Rule-Examples-security#cookie-not-httponly) - Cookie readable from script (CWE-1004) -- HttpOnly := False lets any script on the page, and so any XSS flaw, read the session cookie; set HttpOnly := True.
* [`cookie-not-secure`](Rule-Examples-security#cookie-not-secure) - Cookie sent without the Secure flag (CWE-614) -- it also travels over plain HTTP, where a network observer reads the session id; set Secure := True.
* [`cookie-without-secure`](Rule-Examples-security#cookie-without-secure) - A routine that adds a response cookie (Cookies.Add, TIdCookie.Create, AddServerCookie) and never mentions Secure or HttpOnly: the missing flag(s) are named (CWE-614 / CWE-1004)
* [`cors-allow-any-origin`](Rule-Examples-security#cors-allow-any-origin) - CORS open to every origin (CWE-942) -- Access-Control-Allow-Origin: \* lets any web site read this response through the visitor's browser; name the allowed origins.
* [`credential-compared-to-literal`](Rule-Examples-security#credential-compared-to-literal) - Hard-coded credential check (CWE-798) -- a password / secret / PIN / token value is compared to a string literal; the secret ships in the binary. Compare a salted hash loaded from configuration or a secret store.
* [`credential-exposure`](Rule-Examples-security#credential-exposure) - A credential value reaches a log call, the text of an exception or a file -- a text parameter, field, property, local, edit control or stored key named like a password, API key or access token flows there, across routines (CWE-532 log, CWE-209 error message, CWE-312 file). Reported where the credential is passed on; a value that went through a routine named encrypt / hash / mask is not reported
* [`credential-in-url-or-header`](Rule-Examples-security#credential-in-url-or-header) - Credential written in the source (CWE-798) -- a URL that carries user:password@ or a literal Authorization header value; read it from configuration or a secret store and add it at run time.
* [`crypto-key-too-short`](Rule-Examples-security#crypto-key-too-short) - Key too short (CWE-326) -- DSA / DH below 2048 bits, an elliptic curve below 224 bits or a symmetric key below 128 bits can be broken; use DSA / DH 2048+, P-256 or better, AES-128+.
* [`db-transport-not-secured`](Rule-Examples-security#db-transport-not-secured) - Database connection without transport protection (CWE-319, CWE-295) -- encryption is switched off or any server certificate is accepted, so the login and the data can be read or changed on the network; require encryption and validate the server certificate.
* [`decompress-without-limit`](Rule-Examples-security#decompress-without-limit) - Compressed data is expanded whole (ZDecompress, ZDecompressStream, CopyFrom / LoadFromStream of a decompression stream) with no limit on the output size (CWE-409). Turn it on where compressed data can come from outside
* [`dfm-hardcoded-credential`](Rule-Examples-security#dfm-hardcoded-credential) - A credential-named DFM property (Password/Secret/ApiKey) holds a literal string
* [`dfm-password-edit-unmasked`](Rule-Examples-security#dfm-password-edit-unmasked) - Edit control named like a password field has no PasswordChar -- the secret is shown on screen
* [`empty-db-password`](Rule-Examples-security#empty-db-password) - Empty database password (CWE-258) -- the connection logs in with no secret; read the password from configuration or a secret store.
* [`exception-text-in-response`](Rule-Examples-security#exception-text-in-response) - Exception text sent in a response (CWE-209) -- log E.Message server-side and return a generic error to the client.
* [`taint-command-injection`](Rule-Examples-security#taint-command-injection) - Tainted data reaches a process launch sink -- a catalogued source flows across routines into ShellExecute / CreateProcess / WinExec (CWE-78)
* [`taint-deserialization`](Rule-Examples-security#taint-deserialization) - Tainted data reaches a deserializer sink -- a catalogued source (request body) flows across routines into a component / object reader (CWE-502); a value cleaned by a deser sanitizer stops the path
* [`taint-format-string`](Rule-Examples-security#taint-format-string) - Tainted data reaches the FORMAT argument of Format / WideFormat / FmtStr / StrFmt / StrLFmt / FormatBuf / TStringBuilder.AppendFormat / Exception.CreateFmt -- a catalogued source flows across routines into a format slot (CWE-134 uncontrolled format string); tainted ARGUMENTS of a literal format are fine; command-line sources are trusted. OFF by default
* [`taint-html-output`](Rule-Examples-security#taint-html-output) - Tainted data reaches an HTML response write -- a catalogued source (request field) flows across routines into a response content member (CWE-79); an encoded value (html sanitizer) stops the path
* [`taint-log`](Rule-Examples-security#taint-log) - Tainted data reaches a log sink -- a catalogued source flows across routines into a log call (CWE-117 log forging); an encoded value stops the path
* [`taint-mail-header`](Rule-Examples-security#taint-mail-header) - Text from another machine reaches a mail header -- a request field or a response body flows across routines into TIdMessage.Subject / .Organization / .References / .InReplyTo / .MsgId / .ContentType / .ExtraHeaders / .AddHeader, TIdEMailAddressItem.Address or the subject of TIdSMTP.QuickSend (CWE-93); a line break in it adds headers or recipients. A routine that tests for or removes line breaks stops the path. OFF by default
* [`taint-open-redirect`](Rule-Examples-security#taint-open-redirect) - Tainted data reaches a redirect target -- a catalogued source (request field) flows across routines into TWebResponse.SendRedirect / .Location or TIdHTTPResponseInfo.Redirect / .Location (CWE-601 open redirect); every tainted target reports (a relative path cannot be told from an absolute URL). OFF by default
* [`taint-path-traversal`](Rule-Examples-security#taint-path-traversal) - Tainted data reaches a file-system path sink -- a catalogued source flows across routines into a file / directory API (CWE-22)
* [`taint-regex-injection`](Rule-Examples-security#taint-regex-injection) - Tainted data reaches a regular-expression PATTERN -- a catalogued source flows across routines into TRegEx.Create, the static TRegEx.IsMatch / Match / Matches / Replace / Split pattern argument or TPerlRegEx.RegEx (CWE-1333); the input argument is not a sink; TRegEx.Escape / TPerlRegEx.EscapeRegExChars stop the path. OFF by default
* [`taint-sql-injection`](Rule-Examples-security#taint-sql-injection) - Tainted data reaches an SQL text sink -- a catalogued source (command line, edit control, request) flows across routines into ExecSQL / SQL.Text (CWE-89)
* [`taint-ssrf`](Rule-Examples-security#taint-ssrf) - Tainted data reaches the URL of an outgoing HTTP request -- a catalogued source (request field, command line, file, database column) flows across routines into the URL argument of TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest or TNetHTTPClient.\* (CWE-918 server-side request forgery); only the URL argument is a sink, a fixed URL never fires, and there is no catalogued sanitizer (an allow-list check needs a dl:ok review); the Delete verbs are not catalogued (they collide with System.Delete). OFF by default
* [`taint-weak-crypto`](Rule-Examples-security#taint-weak-crypto) - Text from another machine picks a cipher or decides a certificate check -- a request field or a response body flows across routines into the Indy SSLOptions.CipherList, OpenSSL EVP\_get\_cipherbyname / EVP\_get\_digestbyname or the CNG BCryptOpenAlgorithmProvider algorithm id (CWE-327), or into Indy SSLOptions.VerifyMode / .VerifyDepth, the Accepted result of a TCertificate validation handler, the Result of a TIdX509 verify handler or the WinHTTP / WinInet SECURITY\_FLAGS option (CWE-295). A fixed name never fires; a conversion such as StrToIntDef or StrToBool does not clean the value. tls-verification-disabled reports the fixed off-switches. OFF by default

## structure

* [`case-without-else`](Rule-Examples-structure#case-without-else) - A case statement over literal labels (numbers, strings, chars, ranges) with no else branch: an unexpected value is silently ignored. Case statements over enum identifiers are exhaustive-enum-case's domain. Policy rule, expect false positives
* [`consecutive-declaration-section`](Rule-Examples-structure#consecutive-declaration-section) - A var / const / type section, or a visibility section of a class, directly after one of the same kind and keyword (var vs threadvar, const vs resourcestring and private vs strict private never pair; a comment or a directive between keeps them apart). Merge them
* [`db-component-on-form`](Rule-Examples-structure#db-component-on-form) - A database access component (connection, query, table, stored procedure) sits on a form instead of a data module
* [`default-parameter`](Rule-Examples-structure#default-parameter) - Parameter with a default value
* [`dfm-default-component-name`](Rule-Examples-structure#dfm-default-component-name) - A component that code refers to still has the name the designer gave it (Button1, Label7) -- the code does not say what it is
* [`dfm-god-handler`](Rule-Examples-structure#dfm-god-handler) - One event handler is wired to many events of a form (a hidden dispatcher) -- split it per event or per control
* [`dfm-input-control-on-form-root`](Rule-Examples-structure#dfm-input-control-on-form-root) - An input control (edit, memo, combo box, list box, check box, radio button, date picker, DevExpress editor) sits directly on a form instead of a panel or group box
* [`dpr-declares-routine`](Rule-Examples-structure#dpr-declares-routine) - A routine is declared in the program file; move it to a unit.
* [`duplicate-unit-on-search-path`](Rule-Examples-structure#duplicate-unit-on-search-path) - Two files with the same unit name are on the search path -- the compiler may pick the wrong one
* [`empty-argument-list`](Rule-Examples-structure#empty-argument-list) - Empty argument list (): Pascal style calls a routine without arguments without parentheses. The fix drops them only for inherited calls and constructor calls; elsewhere a function returning a procedural value can change meaning without them.
* [`empty-block-comment`](Rule-Examples-structure#empty-block-comment) - Empty block comment ({ } or (\* \*)) -- delete it or write the comment (Sonar S4663).
* [`empty-declaration-section`](Rule-Examples-structure#empty-declaration-section) - An empty visibility section (no comment after it), an empty class-level var / class var section, or a unit that declares nothing and has no initialization. Delete it
* [`explicit-default-property-reference`](Rule-Examples-structure#explicit-default-property-reference) - X.Items\[I] names a default array property explicitly -- X\[I] is the same access
* [`explicit-tobject-inheritance`](Rule-Examples-structure#explicit-tobject-inheritance) - class(TObject): every class already descends from TObject; write class.

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
