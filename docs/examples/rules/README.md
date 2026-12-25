# Delphi by example: wrong and right

One wrong and one right Delphi example for each lint rule. Pairs so far: 467. A test lints and compiles the pairs: the wrong version is reported by its rule, the right version is not. The code is ours and MIT-licensed: copy it, teach with it, train on it.

One file per rule; [FORMAT.md](FORMAT.md) says how a file is written. The same data in one file, one JSON object per line: [rule-examples.jsonl](../../../rules/rule-examples.jsonl). On the command line: `drag-lint explain <rule-id>`.

## bug patterns, A-D

* [`abs-of-smallest-integer`](abs-of-smallest-integer.md) - Abs or negation of the smallest integer, and Abs of a hash value: the result stays negative
* [`absolute-overlay`](absolute-overlay.md) - Variable declared absolute over another variable
* [`abstract-method-not-overridden`](abstract-method-not-overridden.md) - Class leaves an inherited abstract method open
* [`address-of-local-returned`](address-of-local-returned.md) - Address of a local variable or by-value parameter is returned -- it dangles once the routine exits
* [`address-of-nested-routine`](address-of-nested-routine.md) - Address of a nested routine taken
* [`ambiguous-unit-reference`](ambiguous-unit-reference.md) - Name declared by two used units: the last one in the uses list wins
* [`anonymous-thread-not-started`](anonymous-thread-not-started.md) - Anonymous thread is created but never started
* [`argument-exception-unknown-parameter`](argument-exception-unknown-parameter.md) - Argument exception names a parameter the routine does not have
* [`assign-override-unsafe-cast`](assign-override-unsafe-cast.md) - Assign(Source: TPersistent) override that hard-casts Source without an is test, or never reaches inherited Assign for a Source of another class. Source as T is a checked cast and is not reported
* [`assignment-narrows`](assignment-narrows.md) - Wider integer assigned to a narrower integer variable
* [`bad-bit-mask`](bad-bit-mask.md) - Bit-mask test that is always true or always false (e.g. X and 0 or X or -1 compared) -- the mask is wrong
* [`bare-except`](bare-except.md) - Bare except (no 'on E: ... do') catches every exception, even EOutOfMemory -- catch a specific exception class.
* [`bare-free-in-finally`](bare-free-in-finally.md) - Free without a receiver in a finally section frees Self, the local object of the method is left
* [`bare-reraise-outside-handler`](bare-reraise-outside-handler.md) - Bare raise outside every except handler: no exception to re-raise, fails at run time
* [`begin-end-pair-not-in-finally`](begin-end-pair-not-in-finally.md) - BeginUpdate/EndUpdate style pair whose closing call is missing or not in a finally -- an exception leaves the resource held
* [`blocking-call-in-main-thread`](blocking-call-in-main-thread.md) - Form or frame method waits with no time limit (WaitFor, WaitForSingleObject INFINITE, TTask.WaitForAll, TThread.Sleep) -- the UI freezes
* [`boolean-comparison-precedence`](boolean-comparison-precedence.md) - Boolean comparison whose and / or binds tighter than the comparison
* [`case-magic-numbers`](case-magic-numbers.md) - Case label is a literal -- consider naming the constant
* [`cast-before-free`](cast-before-free.md) - Free is TObject's own method (Destroy is virtual): the cast adds nothing -- a wrong hard cast is not checked, and `as` raises EInvalidCast BEFORE freeing (the object leaks). Write X.Free.
* [`catch-all-not-handled`](catch-all-not-handled.md) - `on E: Exception do` whose statement neither raises, logs nor reads the exception. An empty handler is try-except-swallowed's; a specific exception class is not reported
* [`char-count-as-bytes`](char-count-as-bytes.md) - Character count used as a byte count
* [`char-range-almost-complete`](char-range-almost-complete.md) - Character range misses the last of its class: a..y, A..Y, 0..8
* [`char-to-pchar`](char-to-pchar.md) - PChar of a Char variable: the character code becomes the address. Cast a one-character string instead: PChar(string(C)).
* [`classname-string-compare`](classname-string-compare.md) - Comparing ClassName (or ClassNameIs) to a string literal is fragile -- use 'is' or InheritsFrom().
* [`closure-captures-loop-local`](closure-captures-loop-local.md) - Anonymous method captures a local assigned inside the loop and runs later -- every closure sees the last value
* [`code-after-exit`](code-after-exit.md) - Unreachable code after a statement that always leaves (Exit/raise/Break/Continue/Halt)
* [`collection-modified-in-loop`](collection-modified-in-loop.md) - Collection is modified while it is being iterated -- items are skipped or EListError is raised; iterate 'downto 0' or collect first. (Not a bug when the next statement is Break/Exit.)
* [`compare-result-equals-literal`](compare-result-equals-literal.md) - The CompareStr family returns any positive or negative value, not only 1 and -1: comparing the result with 1 / -1 misses most results. Test the sign (> 0, \< 0) instead.
* [`comparison-same-operands`](comparison-same-operands.md) - Both operands are identical -- the result is constant or the operand itself; likely a typo.
* [`component-default-mismatch`](component-default-mismatch.md) - Property default value differs from the value the constructor sets -- forms that kept the default load the wrong value
* [`component-missing-free-notification`](component-missing-free-notification.md) - Component-typed property stores a linked component without FreeNotification -- the field dangles when that component is freed
* [`component-setter-without-invalidate`](component-setter-without-invalidate.md) - Property setter changes a field Paint reads but never calls Invalidate -- the control shows the old value
* [`const-string-param-mutated`](const-string-param-mutated.md) - A routine mutates a const string parameter in place: P.Insert(..) (TStringHelper.Insert is System.Insert(Value, Self, ..) and writes through the caller's string, which corrupts the heap), Insert(.., P, ..), Delete(P, ..), SetLength(P, ..), UniqueString(P) or a write through PChar(P)\[I]. A non-const parameter, a local copy, P.Remove and P.Replace are not flagged. Copy first: Result:= P; System.Insert(.., Result, ..)
* [`constant-condition`](constant-condition.md) - Condition is always the same constant -- likely dead code or a logic error.
* [`constant-index-out-of-range`](constant-index-out-of-range.md) - Literal index outside the declared array bounds (or S\[0] on a 1-based string) -- range error or memory overrun
* [`constructor-call-on-instance`](constructor-call-on-instance.md) - Constructor called on an existing instance -- nothing is allocated; write 'X := TFoo.Create(..)'.
* [`contradictory-condition`](contradictory-condition.md) - A condition that is always True or always False: comparisons that exclude each other, or a test decided earlier
* [`control-char`](control-char.md) - Control character or invalid UTF-8 byte in the source text
* [`control-flow-in-finally`](control-flow-in-finally.md) - Exit/Break/Continue/Halt inside a finally block
* [`copy-paste-assignment`](copy-paste-assignment.md) - Run of similar assignments where one right-hand side repeats another -- likely a copy-paste typo; silent when the source's type (a record or class of the unit without ancestor) has no member of the left-hand name
* [`createprocess-readonly-commandline`](createprocess-readonly-commandline.md) - CreateProcess with a read-only command line
* [`createprocess-unquoted-path`](createprocess-unquoted-path.md) - Program path in a CreateProcess / WinExec command line that holds a runtime value or a space and is not wrapped in double quotes (CWE-428)
* [`criticalsection-not-released`](criticalsection-not-released.md) - Critical section acquired without a matching Leave/Release/TMonitor.Exit in finally
* [`dangling-else`](dangling-else.md) - An else indented like an outer if belongs to the inner one
* [`dataset-edit-without-post`](dataset-edit-without-post.md) - Dataset Edit/Append/Insert whose record is changed but never posted or cancelled
* [`debug-display-placeholder`](debug-display-placeholder.md) - DebuggerDisplay attribute placeholder names no member of the decorated type
* [`delimited-text-without-strict`](delimited-text-without-strict.md) - DelimitedText is parsed after Delimiter was set, but StrictDelimiter is never set in this routine: without it the list also splits at every blank and honours the quote character. Set StrictDelimiter := True next to the Delimiter assignment.
* [`destroy-called-directly`](destroy-called-directly.md) - Destroy called instead of Free
* [`dfm-action-and-onclick`](dfm-action-and-onclick.md) - A control has an Action and its own OnClick -- the OnClick handler runs instead of the action unless it calls the action itself
* [`dfm-circular-datasource`](dfm-circular-datasource.md) - Master/detail or data source links in the form file form a cycle
* [`dfm-conflicting-accelerator`](dfm-conflicting-accelerator.md) - Two sibling captions (or two items of one menu level) use the same Alt key -- the second one can not be reached by its underlined letter
* [`dfm-conflicting-shortcut`](dfm-conflicting-shortcut.md) - Two actions of one action list, or two items of one menu, carry the same shortcut -- only one of them runs
* [`dfm-control-field-type-mismatch`](dfm-control-field-type-mismatch.md) - Data-aware control does not suit the type of the persistent field it is bound to
* [`dfm-control-overlap`](dfm-control-overlap.md) - A visible control covers a sibling in the same parent -- one of them is partly hidden
* [`dfm-duplicate-binding`](dfm-duplicate-binding.md) - Two input controls in the form file are bound to the same data source and field
* [`dfm-duplicate-tab-order`](dfm-duplicate-tab-order.md) - Two sibling controls of a form file store the same TabOrder -- the Tab key visits them in an arbitrary order
* [`dfm-hint-inactive`](dfm-hint-inactive.md) - A control stores a Hint but ShowHint is False and ParentShowHint is False -- the hint is never shown
* [`dfm-master-without-fields`](dfm-master-without-fields.md) - Dataset has a MasterSource but no MasterFields in the form file
* [`dfm-required-field-without-control`](dfm-required-field-without-control.md) - Required persistent field has no visible data-aware control
* [`dictionary-get-without-check`](dictionary-get-without-check.md) - Dictionary read with no key check -- raises when the key is missing
* [`division-by-zero-flow`](division-by-zero-flow.md) - `X / V`, `X div V` or `X mod V` where a `V := 0` definition of the local reaches the division on at least one path (flow-sensitive, per routine). A divisor tested in an earlier condition or comparison is not reported; a literal 0 or zero constant divisor is division-by-zero-literal's
* [`division-by-zero-literal`](division-by-zero-literal.md) - Float division by a literal zero (X / 0, X / 0.0) -- always raises EZeroDivide at runtime
* [`dll-export-unsafe`](dll-export-unsafe.md) - Exported routine has no calling convention
* [`doc-deprecated-without-directive`](doc-deprecated-without-directive.md) - Comment calls a routine or a type deprecated, the declaration has no deprecated directive
* [`double-checked-locking`](double-checked-locking.md) - Double-checked locking: if F = nil then lock; if F = nil then F := ..Create. A field or unit global F; TInterlocked.CompareExchange and \[volatile] end the case
* [`dunitx-attribute-hygiene`](dunitx-attribute-hygiene.md) - DUnitX fixture without a test, \[Ignore] without a reason, or \[Setup] / \[TearDown] used twice in one fixture
* [`duplicate-dictionary-key`](duplicate-dictionary-key.md) - The same constant key is added to a dictionary twice: Add raises, AddOrSetValue loses a value
* [`duplicate-exception-handler`](duplicate-exception-handler.md) - Two 'on \<Class>' handlers for the same class in one try -- the second is unreachable
* [`duplicate-interface-guid`](duplicate-interface-guid.md) - Two interfaces declare the same GUID
* [`duplicate-logical-operand`](duplicate-logical-operand.md) - The same Boolean operand twice in one and / or chain

## bug patterns, E-M

* [`empty-case-branch`](empty-case-branch.md) - Empty case branch -- the label has no statement (forgotten body, or add a comment if intentional).
* [`empty-conditional`](empty-conditional.md) - Empty then/else branch is a no-op -- a stray ';' after 'then'/'else', a missing statement, or an empty begin..end.
* [`empty-except`](empty-except.md) - Empty except block silently swallows every exception -- log it or re-raise.
* [`empty-finally`](empty-finally.md) - Empty finally block does nothing -- remove it, or release the resource it was meant to free.
* [`empty-loop-body`](empty-loop-body.md) - Empty loop body -- a stray ';' after 'do', or a busy-wait that should sleep/yield.
* [`empty-on-handler`](empty-on-handler.md) - Empty exception handler ('on ... do ;') silently swallows the exception -- log it or re-raise.
* [`empty-procedure-body`](empty-procedure-body.md) - Empty procedure/function body
* [`enum-bare-read-scoped`](enum-bare-read-scoped.md) - A bare name spelled like a value of a visible $SCOPEDENUMS ON enum -- warning when it binds to another symbol of that name and the types say the enum may be meant (that symbol, or the site target, is of the enum type), hint when it stays unbound and nothing else carries the name (E2003); write TEnum.Value
* [`enum-explicit-values-no-rtti`](enum-explicit-values-no-rtti.md) - An enum declaration whose explicit values are not the natural ordinals 0..n ((Elem1 = -2, Elem2 = 0) or (a = 1, b)): the enum carries no RTTI, so GetEnumName, TValue, published properties and streaming cannot use it. OFF by default
* [`enum-ordinal-cast`](enum-ordinal-cast.md) - A hard-coded enum ordinal -- a literal cast to an enum type TEnum(5), an enum's ordinal compared with a literal (Ord(X) = 3), or case Ord(X) of with literal labels; inserting or reordering a value silently changes the meaning. Ord() against Ord(), a negative sentinel TEnum(-1) and an enum whose values are all pinned (= N) are exempt; one dl:ok on the enum TYPE line reviews every cast of it
* [`enum-raw-literal`](enum-raw-literal.md) - An enum value read as a character (Char / AnsiChar / Chr, with or without Ord) and compared with, case'd over or assigned a char literal, or an enum cast from the ordinal of a char literal: name the enum member. The integer-literal shapes are enum-ordinal-cast's. OFF by default
* [`enum-read-inside-with`](enum-read-inside-with.md) - A bare name inside a with body names an enum value AND a member of the with-target -- the compiler binds the member, drag-lint's index records the enum value
* [`epsilon-compare-without-abs`](epsilon-compare-without-abs.md) - A - B \< Eps without Abs is also True when A is far below B
* [`epsilon-too-small`](epsilon-too-small.md) - Float comparison Abs(A - B) \< epsilon with an epsilon at or below 1E-300 (MinDouble, 5E-324) -- never true for real values
* [`equals-constant-result`](equals-constant-result.md) - Equals override always returns the same answer
* [`equals-overload-not-override`](equals-overload-not-override.md) - Equals(T) declared without an override of Equals(TObject): the RTL never calls it
* [`equals-unrelated-types`](equals-unrelated-types.md) - Objects of unrelated classes compared (A.Equals(B), A.ClassType = TFoo): never equal
* [`equals-without-gethashcode`](equals-without-gethashcode.md) - Equals overridden without GetHashCode (or the reverse)
* [`equals-without-nil-check`](equals-without-nil-check.md) - Equals override reads its argument without a nil or class test
* [`evaluation-order-dependence`](evaluation-order-dependence.md) - One expression, argument list or array constructor in which a call changes something another part uses: Foo(Bump(I), I), \[Next, Next], S.Pop - S.Pop. Delphi promises no order for operands and arguments, so the value can change with the compiler (CWE-758). Only effects the index proves count; needs --db
* [`event-call-without-assigned`](event-call-without-assigned.md) - Event field called without an Assigned check
* [`except-handler-order`](except-handler-order.md) - A later exception handler is shadowed by an earlier one
* [`except-only-reraises`](except-only-reraises.md) - try..except whose handlers only raise the exception again has no effect
* [`exception-as-loop-control`](exception-as-loop-control.md) - Inside a loop an exception is raised and caught again only to skip a value
* [`exception-constructed-but-not-raised`](exception-constructed-but-not-raised.md) - Exception E...Create(...) constructed as a statement but never raised
* [`exception-empty-message`](exception-empty-message.md) - Exception raised with an empty message
* [`exception-escapes-thread`](exception-escapes-thread.md) - Thread body has no top-level try..except -- an unhandled exception silently ends the thread
* [`exception-freed`](exception-freed.md) - Exception object freed by hand in its handler
* [`exhaustive-enum-case`](exhaustive-enum-case.md) - case on an enum type omits some members and has no else (store-aware; same-file enums covered without a DB)
* [`explicit-bitwise-not`](explicit-bitwise-not.md) - not \<literal> is evaluated in the literal's own integer type (Integer / Cardinal / Int64), not in the type of the context -- write the type: not Byte($0F), not Cardinal($0F), or use a typed constant.
* [`field-could-be-local`](field-could-be-local.md) - Private field is used in one routine only and written before it is read: it could be a local variable
* [`field-written-under-read-lock`](field-written-under-read-lock.md) - A field of the class is written between BeginRead and EndRead of a read-write lock: the readers that share the lock race on it (CWE-362). Needs --db

## bug patterns, N-R

* [`randomize-in-loop`](randomize-in-loop.md) - Randomize inside a loop
* [`raw-record-write`](raw-record-write.md) - Record with alignment holes or pointers written to a file, stream or pipe as raw bytes
* [`record-key-compared-as-bytes`](record-key-compared-as-bytes.md) - Dictionary with a record key and no comparer: strings and alignment holes are compared as bytes
* [`recursive-delete-of-root-folder`](recursive-delete-of-root-folder.md) - TDirectory.Delete(.., True) or DelTree on a shared root folder itself: the temp, home or documents folder, the current folder, the folder of the program, a drive root or a Windows folder (CWE-73). Reported only when the argument is such a folder, directly or through a local variable assigned once
* [`regex-class-suspicious-range`](regex-class-suspicious-range.md) - Regular-expression character-class range spans characters of different kinds (\[A-z], \[a-Z], \[+-.]) -- it silently matches punctuation too
* [`repeated-else-if-condition`](repeated-else-if-condition.md) - The same condition repeats in an if/else-if chain -- the later branch is unreachable
* [`repeated-word`](repeated-word.md) - A small word written twice in a row in a comment or a text: the the
* [`replace-without-effect`](replace-without-effect.md) - Replacement with an empty pattern, or of a text by itself: the result is the input
* [`reraise-loses-stack`](reraise-loses-stack.md) - 'raise E;' resets the stack trace -- use a bare 'raise;' to re-raise and preserve the original origin.
* [`reserved-word-identifier`](reserved-word-identifier.md) - Reserved word used as a variable, field, parameter, constant or type name (dcc E2029)

## bug patterns, S-Z

* [`same-variable-two-var-params`](same-variable-two-var-params.md) - One variable passed to two parameters that can change it
* [`screen-cursor-not-restored`](screen-cursor-not-restored.md) - Screen.Cursor set to a busy cursor and not restored in a finally: an exception or Exit leaves the hourglass on
* [`self-as-interface-in-constructor`](self-as-interface-in-constructor.md) - Self handed out as an interface while construction can still free the object
* [`self-assignment`](self-assignment.md) - 'X := X' is a no-op self-assignment -- likely a copy-paste error.
* [`self-free-in-event-handler`](self-free-in-event-handler.md) - A form frees itself in its own event handler -- the VCL still uses the object after the handler returns; use Release
* [`self-nil-test`](self-nil-test.md) - Self tested for nil in a virtual method, where it never is nil
* [`setlength-uninitialized-read`](setlength-uninitialized-read.md) - A local string (string, AnsiString, RawByteString, UTF8String, WideString) read whole (X := S, Exit(S)) by the statement right after the SetLength(S, N) that first sized it: SetLength does not clear the characters it adds, so the value is heap garbage (CWE-908). Needs --db; declared types only; dynamic arrays are zero-filled by the RTL and not reported. Fill the string first or build it directly
* [`shift-count-out-of-range`](shift-count-out-of-range.md) - Shift count is not smaller than the operand width: a 32-bit value shifted by 32 or more (64-bit: 64 or more) does not give 0 -- the CPU masks the count, so the result is wrong (CWE-1335). Cast the operand first: Int64(X) shl N.
* [`sizeof-managed-type`](sizeof-managed-type.md) - SizeOf of a string / dynamic array / interface variable is the size of its POINTER (4 or 8), not of the data it refers to: used as a byte count it copies, fills or streams the wrong amount (CWE-467). Use Length(X) \* SizeOf(\<element>).
* [`sleep-in-vcl`](sleep-in-vcl.md) - Sleep() on the main thread freezes the VCL UI. Use TTimer for delays or TThread.Sleep in a background thread.
* [`sql-add-without-clear`](sql-add-without-clear.md) - SQL.Add on a query whose SQL is not cleared before the first Add of the routine, followed by Open / ExecSQL / Execute / Prepare: the text is appended to the previous statement. Not reported for a parameter, a freshly created local or inside a with block
* [`sql-cursor-not-closed`](sql-cursor-not-closed.md) - Firebird cursor that is opened and never closed
* [`sql-date-primary-key`](sql-date-primary-key.md) - SQL primary key is a date or a time
* [`sql-hidden-exception`](sql-hidden-exception.md) - Firebird WHEN ANY DO handler that does nothing hides every error
* [`sql-insert-without-columns`](sql-insert-without-columns.md) - SQL INSERT without a column list depends on the column order of the table
* [`sql-join-without-condition`](sql-join-without-condition.md) - SQL FROM lists two tables and no condition joins them
* [`sql-joined-without-space`](sql-joined-without-space.md) - Two joined SQL strings have no blank between the words
* [`sql-like-leading-wildcard`](sql-like-leading-wildcard.md) - SQL LIKE pattern that begins with a wildcard cannot use an index
* [`sql-list-in-column`](sql-list-in-column.md) - SQL column holds a list of values in one text
* [`sql-null-comparison`](sql-null-comparison.md) - SQL text compares with NULL by = or \<>, or has NULL in a NOT IN list: never true
* [`sql-random-order`](sql-random-order.md) - SQL ORDER BY of a random value sorts the whole table
* [`sql-table-without-primary-key`](sql-table-without-primary-key.md) - SQL table is created without a primary key
* [`sql-unused-variable`](sql-unused-variable.md) - Firebird procedure variable that is never used
* [`sql-update-delete-without-where`](sql-update-delete-without-where.md) - UPDATE/DELETE literal without a WHERE clause changes every row -- add a WHERE, or mark an intended full-table statement with dl:ok.
* [`stat-gated-destructive`](stat-gated-destructive.md) - Destructive act gated on a file-existence check (a failed stat answers False)
* [`stream-position-not-reset`](stream-position-not-reset.md) - A local memory stream is written and then read (LoadFromStream, Read\*, CopyFrom) with no Position := 0, Seek or Clear between: the read starts at the end
* [`stream-read-result-ignored`](stream-read-result-ignored.md) - TStream.Read/Write result ignored -- a short transfer goes unnoticed; check the returned count or use ReadBuffer/WriteBuffer.
* [`string-equality-comparison`](string-equality-comparison.md) - String compared with = -- consider SameText/SameStr semantics
* [`string-index-base`](string-index-base.md) - String positions are 1-based: Copy/Delete/Insert with index 0 starts before the first character, and Pos never returns -1 (it returns 0 for not found), so a comparison with -1 is always the same answer. Use 1 as the first index and compare Pos with 0.
* [`stringlist-objects-leak`](stringlist-objects-leak.md) - Object stored in a string list that does not own its objects
* [`stringlist-unsorted`](stringlist-unsorted.md) - Find or Duplicates used on a string list that is never sorted
* [`swap-without-temp`](swap-without-temp.md) - A := B; B := A does not swap -- A is already overwritten, so B is assigned to itself. Use a temporary.
* [`synchronize-in-destructor`](synchronize-in-destructor.md) - Synchronize called from the destructor of a thread class
* [`syntax-error`](syntax-error.md) - Source has a syntax error
* [`task-captures-modified-local`](task-captures-modified-local.md) - An anonymous method dispatched to a task or thread captures a local that the routine assigns again after the dispatch (the capture is shared, not copied)
* [`task-exception-unobserved`](task-exception-unobserved.md) - TTask started with an unguarded body and never waited or read -- an exception raised in it is lost without a trace
* [`thread-configured-after-start`](thread-configured-after-start.md) - A member of a thread created running (Create(False)) is assigned after the Create -- Execute may already read it; create suspended, configure, then Start; needs an index for the TThread ancestry
* [`thread-loop-without-terminated`](thread-loop-without-terminated.md) - Loop in a thread's Execute path never tests Terminated
* [`thread-start-in-constructor`](thread-start-in-constructor.md) - Start or Resume called inside a constructor of a TThread descendant -- Execute runs before a descendant's constructor finishes; inherited Create(False) alone is safe (AfterConstruction starts it); needs an index
* [`thread-unsafe-increment`](thread-unsafe-increment.md) - Thread code increments a global or class var without a lock -- concurrent Inc/Dec lose updates; use TInterlocked
* [`thread-use-after-free-on-terminate`](thread-use-after-free-on-terminate.md) - Thread used after Start although it frees itself on termination
* [`thread-writes-global-unlocked`](thread-writes-global-unlocked.md) - A unit-level variable written (G := .., SetLength, Include, ..) in Execute of a class the index proves descends from TThread, or in a routine of the same unit Execute reaches over bare-name or Self. calls, with no lock on the path: the threads race on it (CWE-362). Inc / Dec / G := G + e are thread-unsafe-increment; anonymous-method (Synchronize / Queue) bodies are not followed. Needs --db
* [`threadvar-managed`](threadvar-managed.md) - threadvar of a managed type is never finalized
* [`transaction-without-rollback`](transaction-without-rollback.md) - Transaction is started and committed but never rolled back
* [`try-except-swallowed`](try-except-swallowed.md) - try..except swallows the exception (no raise/log)
* [`ui-access-in-thread`](ui-access-in-thread.md) - UI access (.Caption :=, .SetFocus, Application.ProcessMessages, ...) in thread code named in the same file: Execute of a class whose ancestry in that file reaches a \*thread\* name, or a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future or TParallel.For; never needs an index
* [`ui-call-in-console-or-service`](ui-call-in-console-or-service.md) - Dialog call proven reachable from a console program's main block or a Windows service method
* [`unchecked-conversion`](unchecked-conversion.md) - User input (a control's Text, a grid cell, ParamStr) is converted straight away: invalid text raises EConvertError. Use TryStrToInt/StrToIntDef (TryStrToFloat, TryStrToDate ...) or wrap the conversion in a try..except that tells the user what is wrong.
* [`unconditional-recursion`](unconditional-recursion.md) - Routine calls itself on every path -- it recurses until the stack overflows
* [`unrelated-class-cast`](unrelated-class-cast.md) - Hard cast between two classes neither of which descends from the other
* [`unsafe-typecast-without-is`](unsafe-typecast-without-is.md) - Hard cast TFoo(x) of an object reference with no guarding 'x is TFoo'; with a 1.44 index (ref\_types) also T(a.b) and T(F(x)), and only when the index and the library prove both ends are classes and the cast narrows (no record casts, no upcasts)
* [`unsigned-compare-always-true`](unsigned-compare-always-true.md) - Unsigned value compared with 0 or with its own type maximum (>= 0 / \<= 255 on a Byte are always true, \< 0 / > 255 always false) -- the test can never decide anything; check for a signed/unsigned mix-up.
* [`uppercase-compare-always-false`](uppercase-compare-always-false.md) - UpperCase/LowerCase(...) compared to a literal in the opposite case -- the two can NEVER be equal, so '=' is always False and '\<>' always True. Correct the literal's case to match the conversion (or use SameText if a case-insensitive match was intended).
* [`uppercase-compare`](uppercase-compare.md) - UpperCase/LowerCase(...) compared to a string literal allocates a new string on every evaluation -- SameText compares in place and is clearer. (The literal's case agrees with the conversion here, so the comparison is correct; a literal in the OPPOSITE case is reported separately as uppercase-compare-always-false.)
* [`variant-record-punning`](variant-record-punning.md) - A field of a variant record read through the variable, field or Self that last wrote ANOTHER branch of the same variant part (on some path of the routine): the branches share storage, so the read reinterprets the bytes written -- type punning; needs the index (variant\_path, 1.63)
* [`virtual-method-in-constructor`](virtual-method-in-constructor.md) - Virtual/dynamic method called from a constructor
* [`wait-while-holding-lock`](wait-while-holding-lock.md) - Blocking call (Synchronize, WaitFor, Sleep, SendMessage, dialog) while a lock is held -- risk of deadlock
* [`waitfor-synchronize-deadlock`](waitfor-synchronize-deadlock.md) - The main thread (form, frame or data module method, DFM event handler) calls WaitFor / Free / FreeAndNil / Destroy on a thread whose Execute reaches Synchronize over resolved calls -- deadlock; a WaitFor blocking-call-in-main-thread reports is left to it; lint-all only
* [`warnings-off-not-restored`](warnings-off-not-restored.md) - Warnings switched off and never switched back on in the file
* [`with-hides-outer-symbol`](with-hides-outer-symbol.md) - A bare name inside a with body binds to the with-target while an outer scope declares the same name -- the compiler never warns
* [`write-to-read-only-open`](write-to-read-only-open.md) - Write to a file or a registry key that was opened for reading only
* [`wrong-size-memory-op`](wrong-size-memory-op.md) - Byte count does not match the buffer: SizeOf of the pointer instead of its pointee, Length of a string without the character size, or FillChar over a managed variable (CWE-805).
* [`xor-used-as-power`](xor-used-as-power.md) - `2 xor 8` or `10 xor 3` where a power was meant

## complexity

* [`boolean-expression-complexity`](boolean-expression-complexity.md) - Boolean expression has more than N and/or/xor operators
* [`case-with-too-few-branches`](case-with-too-few-branches.md) - case has fewer than N branches -- an if is clearer
* [`class-too-large`](class-too-large.md) - A class whose method implementations add up to more than 1500 lines (threshold class-too-large): the sum over every Class.Method of the unit, nested classes counted under their own path; short Get\*/Set\* accessors (at most 6 lines) are not counted, and a class whose methods are 90 % or more such accessors (class-too-large.accessor-pct) is a generated data class and is skipped. Records, helpers, interfaces and object types are not classes here. Split the class
* [`cognitive-complexity`](cognitive-complexity.md) - Cognitive complexity is too high (nesting-weighted)
* [`cyclomatic-complexity`](cyclomatic-complexity.md) - Cyclomatic complexity is too high
* [`deep-nesting`](deep-nesting.md) - Nesting is too deep
* [`duplicate-code`](duplicate-code.md) - Duplicated code block detected (Type-2, renamed-identifier tolerant)
* [`routine-nesting-depth`](routine-nesting-depth.md) - A routine nested inside more than max\_depth (2) routines, or a routine that directly nests more than max\_nested (6) routines. Anonymous methods and forward declarations are not counted. Move the helpers out
* [`setlength-in-loop`](setlength-in-loop.md) - SetLength(A, Length(A) + 1) in a loop reallocates and copies the array on every iteration; size it once up front or grow it in larger steps.
* [`too-many-exit-points`](too-many-exit-points.md) - Routine has too many Exit statements
* [`too-many-locals`](too-many-locals.md) - Routine has too many local variables
* [`too-many-parameters`](too-many-parameters.md) - Routine has too many parameters

## concurrency

* [`com-in-thread-without-coinitialize`](com-in-thread-without-coinitialize.md) - Code that runs on a worker thread (Execute of a TThread descendant, an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db
* [`object-freed-while-task-runs`](object-freed-while-task-runs.md) - A local object used by the code of a TTask or an anonymous thread is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db
* [`shared-database-component-in-thread`](shared-database-component-in-thread.md) - Code that runs on a worker thread uses a connection or dataset (TCustomConnection, TDataSet descendant) of a data module or form reached through a unit-level variable, with no lock: a connection and its datasets serve one thread at a time (CWE-362). Reading Params or ConnectionDefName to open an own connection is not reported. A thread that is the only user of the module is safe, which the code cannot show. Needs --db
* [`task-synchronize-deadlock`](task-synchronize-deadlock.md) - A form or frame method waits (TParallel.For, Wait, Value, TTask.WaitForAll / WaitForAny without a time limit) for a task whose code calls TThread.Synchronize: the main thread cannot run the call it waits for (CWE-833). Silent when the project sets a pool Interactive. Needs --db
* [`thread-execute-called-directly`](thread-execute-called-directly.md) - Execute of a TThread descendant is called like a plain method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: inherited Execute and a call through Self. Needs --db
* [`threadvar-set-in-initialization`](threadvar-set-in-initialization.md) - A threadvar is assigned only in the initialization section and read by a routine of the unit: initialization runs on the main thread, so every other thread reads the default (CWE-665). Needs --db
* [`waitfor-result-ignored`](waitfor-result-ignored.md) - The TWaitResult of WaitFor(\<timeout>) is discarded: a timeout or an abandoned wait goes unnoticed (CWE-252). Test the result (= wrSignaled).

## data flow

* [`constant-return`](constant-return.md) - Function whose every assignment to Result is the same literal
* [`dead-store-before-out-arg`](dead-store-before-out-arg.md) - Value overwritten by an out argument before it is read; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method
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

## dead code

* [`boolean-comparison-true`](boolean-comparison-true.md) - Redundant comparison with boolean literal (use the expression directly)
* [`boolean-result-returned-directly`](boolean-result-returned-directly.md) - Redundant if/else assigning True/False to Result. Write 'Result := \<cond>' (or 'Result := not \<cond>') directly.
* [`case-same-branches`](case-same-branches.md) - Case branches have identical bodies -- merge the labels or the branches are a copy-paste error
* [`commented-out-code`](commented-out-code.md) - Comment appears to be commented-out code (assignment or call); an example indented under the prose of its comment block and a comment in a DB-RAD generated routine are not reported
* [`dfm-component-unused`](dfm-component-unused.md) - Non-visual form-file component that no form-file property links, that binds no event, that no code names and that no string looks up (FindComponent); lint-all only
* [`redundant-as-tobject`](redundant-as-tobject.md) - Redundant 'as TObject' cast - every Delphi object is already a TObject
* [`redundant-cast`](redundant-cast.md) - Cast of a value to the type it already has (no-op); with a 1.44 index (ref\_types) also T(a.b), T(F(x)) and x as T, and the index overrules the per-file type map
* [`redundant-continue-exit`](redundant-continue-exit.md) - Continue or Exit as the last statement of a loop or routine does nothing -- remove it
* [`redundant-not-not`](redundant-not-not.md) - Double negation 'not not X' -- simplify to X.
* [`redundant-parentheses`](redundant-parentheses.md) - Redundant parentheses around a single term or nested parens
* [`referenced-never-set`](referenced-never-set.md) - Private field is read but never assigned
* [`unconnected-control`](unconnected-control.md) - Control with a default event that has no event, no Action, no binding and no code reference
* [`unneeded-forward-declaration`](unneeded-forward-declaration.md) - Forward declaration that is not needed
* [`unused-label`](unused-label.md) - A label declared in a `label` section that no goto of the unit jumps to
* [`unused-local`](unused-local.md) - Local variable is never used
* [`unused-loop-variable`](unused-loop-variable.md) - for-loop counter is never used in the body -- the loop only repeats; check the intent
* [`unused-parameter`](unused-parameter.md) - Parameter is never used
* [`unused-type-parameter`](unused-type-parameter.md) - A generic type parameter that nothing uses
* [`useless-format`](useless-format.md) - Format('%s', \[X]) just converts X to a string -- use X directly (or a string conversion) instead of formatting.

## dependency injection

* [`di-build-missing`](di-build-missing.md) - The project registers types with a Spring4D container and no call to the container's Build exists anywhere in it (a Build resolved to a class that is no container does not count): the registrations are never completed. One finding, on the first registration. Silent without a program or without a registration in the index; a Build in a package outside the index is not seen. Project-wide
* [`di-captive-dependency`](di-captive-dependency.md) - A Spring4D singleton registration whose implementation is injected (the \[Inject] or else the greediest constructor of the nearest class that declares one, or an \[Inject] field / property) with an interface registered only transient or singleton-per-thread: the dependency is captured for the life of the program and, per-thread, used from every thread. TFunc\<I> / Lazy\<I> parameters, pooled or custom lifetimes and an interface also registered as a singleton are not reported. Project-wide
* [`di-duplicate-registration`](di-duplicate-registration.md) - One interface (and registration name) registered twice by reachable code: one finding per pair of registering routines, at the later registration. A registration marked AsDefault and one in a routine nothing reaches (di-registration-unreachable) do not count. Project-wide
* [`di-impl-not-implementing`](di-impl-not-implementing.md) - RegisterType\<TFoo>.Implements\<IBar> where neither TFoo nor any ancestor implements IBar (interface inheritance counts): Spring4D raises ERegistrationException when the container is built. Silent when IBar or TFoo is not in the index or the heritage passes through a class the index does not hold. Project-wide
* [`di-per-thread-in-task`](di-per-thread-in-task.md) - A Spring4D Resolve\<I> inside the anonymous routine passed to TTask.Run / TTask.Future / TThread.CreateAnonymousThread / TParallel.For / QueueWorkItem, for an interface registered singleton-per-thread: pool threads are reused, so the instance is shared by every task that ran on the thread. A closure handed to TThread.Queue / Synchronize inside it runs on the main thread and is not reported. Project-wide
* [`di-register-after-build`](di-register-after-build.md) - A Register...\<T> call on a container after that container's Build in the same routine (receiver text compared without case, source order; not across routines, not in different branches of one if..else): the container is already built, so the registration is lost or raises
* [`di-registered-never-resolved`](di-registered-never-resolved.md) - An interface registered with the container that nothing resolves, nothing injects (constructor parameter, \[Inject] member) and no RegisterInstance / factory span names. Silent when any Resolve uses a generic type parameter (it can resolve anything), without a program or without a registration in the index. OFF by default: container-wide dead-registration noise. Project-wide
* [`di-registration-error-swallowed`](di-registration-error-swallowed.md) - A container registration inside a try..except that swallows (one finding per registration), or inside a closure given to a routine that swallows (SafeRegister: ONE finding on the helper, not per call site): duplicate or broken registrations are lost silently
* [`di-registration-unreachable`](di-registration-unreachable.md) - A routine holding Spring4D container registrations that nothing reaches: no resolved or by-name caller chain leads to the program body, an initialization section, an event binding or a virtual, published or interface method -- a dead container configuration whose registrations never run. Only the root of a dead chain is reported (the routine nothing calls); routines reached only from it are counted in its finding. Project-wide; silent without a program in the index
* [`di-resolve-in-hot-handler`](di-resolve-in-hot-handler.md) - A Spring4D Resolve\<I> inside a handler that runs for every row or paint: a procedure named like OnCalcFields / OnGetText / OnDrawCell / OnCustomDrawCell / OnTimer / Paint, or bound to one of those events in the form's .dfm. The lookup repeats on every call: resolve once and keep the instance. Project-wide
* [`di-resolve-in-loop`](di-resolve-in-loop.md) - Resolve\<I> of the container runs on every iteration of a for / while / repeat loop: resolve once before the loop and reuse the instance
* [`di-resolve-unregistered`](di-resolve-unregistered.md) - A Spring4D Resolve\<I> reachable from the program, in any expression position (assigned, an if-condition, an argument), for an interface that no registration in the project names (RegisterType..Implements, RegisterInstance, RegisterFactory, or a self-registered class implementing it). Generic parameters of the enclosing routine or class are wildcards; TryResolve and resolves in routines nothing reaches are skipped. Project-wide; silent without a program or without any registration in the index
* [`di-service-locator`](di-service-locator.md) - Resolve\<I> in a unit that holds no registration: the unit is not a composition root, so this is service-locator use; take the dependency by constructor. Not reported: a Resolve on a parameter of the routine (a factory handed the container), one assigned to a unit-level variable (the unit's lazy global accessor), one in ServiceCreate / ServiceStart / ServiceExecute of a class(TService). OFF by default

## documentation

* [`doc-drift`](doc-drift.md) - DocInsight comment has drifted from the code it documents (--fix repairs the mechanically-safe subset)
* [`doc-engine-refresh`](doc-engine-refresh.md) - Engine-written doc text (managed facts block or marked \<summary>) is behind the index -- run lint --fix or document --apply to refresh it
* [`doc-malformed-summary`](doc-malformed-summary.md) - Doc summary opens like a declaration (procedure Foo(...)) instead of a description
* [`doc-orphan-block`](doc-orphan-block.md) - Managed facts block is attached to no declaration -- a previous --apply stacked it above an existing block
* [`doc-param-no-description`](doc-param-no-description.md) - A \<param> tag is present but has no description -- the parameter's meaning is still undocumented
* [`doc-param-not-in-signature`](doc-param-not-in-signature.md) - A \<param> tag names a parameter the routine does not declare
* [`doc-placeholder`](doc-placeholder.md) - Doc summary is a template placeholder (Summary here ...), not a description

## firedac

* [`calc-field-read-before-calculated`](calc-field-read-before-calculated.md) - The OnCalcFields handler of a dataset reads a calculated field (FieldKind = fkCalculated in the .dfm) before it assigns it: the dataset cleared it, so the read sees Null
* [`dataset-open-without-close`](dataset-open-without-close.md) - Dataset opened without a matching Close in finally
* [`field-by-name-in-loop`](field-by-name-in-loop.md) - FieldByName called inside a loop -- cache the field
* [`sql-param-mismatch`](sql-param-mismatch.md) - ParamByName of a parameter the SQL does not have, or a SQL parameter that is never set

## metrics

* [`deep-inheritance`](deep-inheritance.md) - Class inheritance is too deep (DIT)
* [`fan-in`](fan-in.md) - Class is referenced by too many other classes (afferent coupling Ca)
* [`fan-out`](fan-out.md) - Class depends on too many other classes (efferent coupling Ce; aliases CBO)
* [`too-many-children`](too-many-children.md) - Class has too many direct subclasses (NOC)

## modernize

* [`argument-equals-default`](argument-equals-default.md) - The last arguments of a call repeat the default values of their parameters
* [`comparison-plus-one`](comparison-plus-one.md) - X >= Y + 1 on whole numbers is X > Y
* [`exception-create-format`](exception-create-format.md) - E.Create(Format(..)) is E.CreateFmt(..)
* [`ifthen-to-if-expression`](ifthen-to-if-expression.md) - Both branches assign the same target -- Delphi 13 allows X := if C then A else B in one statement.
* [`index-loop-to-for-in`](index-loop-to-for-in.md) - Index loop only reads Items\[I] -- a for..in loop is shorter and cannot go out of range
* [`is-not-operator`](is-not-operator.md) - not (X is T) can be written X is not T (Delphi 13) -- the negation then reads as part of the type test.
* [`legacy-initialization-section`](legacy-initialization-section.md) - A unit ending in begin .. end. uses the legacy form of the initialization section; write initialization instead (the same code runs).
* [`legacy-tlist`](legacy-tlist.md) - Non-generic list read through a cast
* [`manual-min-max`](manual-min-max.md) - An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange
* [`unreadable-literal`](unreadable-literal.md) - Long numeric literal without digit separators -- write 1\_000\_000 (Delphi 13) so the magnitude reads at a glance.

## naming

* [`confusable-identifier`](confusable-identifier.md) - Two declarations differ only by underscores
* [`const-casing`](const-casing.md) - Constant name casing
* [`ctor-dtor-name`](ctor-dtor-name.md) - A constructor of a class should be called Create\* and a destructor Destroy; other names break the Delphi convention and hide the ownership contract.
* [`field-name-prefix`](field-name-prefix.md) - Field name must carry the configured prefix
* [`reserved-word-casing`](reserved-word-casing.md) - Reserved words must be lowercase
* [`type-name-prefix`](type-name-prefix.md) - Type name must carry the configured prefix
* [`type-name-suffix`](type-name-suffix.md) - Naming: an attribute class should end in Attribute (it is then written \[Name] in an attribute list); a class or record helper should end in Helper.

## other

* [`application-terminate-in-library`](application-terminate-in-library.md) - Application.Terminate in a unit may end the application -- callers outside the main form cannot see it.
* [`approx-constant`](approx-constant.md) - Literal approximates a well-known constant (Pi, E, Sqrt(2), Ln(2), golden ratio) -- use the named constant from System.Math/System for full precision.
* [`assert-call`](assert-call.md) - Assert without a message argument -- add a second argument describing the failure.
* [`checks-disabled-directive`](checks-disabled-directive.md) - Compiler safety directive switched off ({$R-} / {$Q-} / {$J+}) -- range/overflow checks stay off for the rest of the unit; scope it with {$R+} afterwards or document why.
* [`compiler-magic-comments`](compiler-magic-comments.md) - TODO/FIXME/HACK comment, or raise ENotImplemented -- unfinished work, track in issue tracker
* [`component-palette-icon`](component-palette-icon.md) - Registered component has no palette bitmap in the .dcr / .res the unit includes
* [`concat-in-loop`](concat-in-loop.md) - S := S + X inside a loop is O(n^2) -- each '+' allocates a new string. Accumulate with TStringList or use string.Join.
* [`directive-not-restored`](directive-not-restored.md) - A compiler switch ({$POINTERMATH ON}, {$B+}, {$H-} ...; 14 switches, long, short and compound forms) set to a non-default value after the first routine of the implementation and never set back later in the file. R / Q / J, WARN / WARNINGS / HINTS and project-dependent switches belong to checks-disabled-directive and warnings-off-not-restored. Restore the default
* [`dunitx-expected-exception-without-fail`](dunitx-expected-exception-without-fail.md) - A \[Test] method that catches a typed exception without an Assert.Fail in the try part, a re-raise, or a flag read afterwards: the test passes when nothing is raised
* [`dunitx-test-without-assert`](dunitx-test-without-assert.md) - DUnitX test method that checks nothing
* [`report-memory-leaks-in-release`](report-memory-leaks-in-release.md) - ReportMemoryLeaksOnShutdown := True outside a positive DEBUG conditional ({$IFDEF DEBUG}, {$IFNDEF RELEASE}, {$IF DEFINED(DEBUG)}): the release build then shows the leak report to the customer. Guard it or assign DebugHook \<> 0
* [`shared-marker-legacy-shape`](shared-marker-legacy-shape.md) - Legacy two-slash dl:shared marker: the reader only honours the tag as the FIRST token of its own comment, so this unit reads as UNSHARED and adding a project silently drops the listed ones -- move the tag to the front: // dl:shared A, B // note
* [`todo-comment`](todo-comment.md) - Comment starts with an open-work marker (TODO, FIXME)
* [`undocumented-check-suppression`](undocumented-check-suppression.md) - Range/overflow checking is switched off with no explaining comment just above -- say why it is safe.
* [`writeln-in-source`](writeln-in-source.md) - Direct WriteLn call -- consider a logger.

## platform

* [`asm-without-win64-variant`](asm-without-win64-variant.md) - asm block without a 64-bit variant
* [`component-fixed-pixels`](component-fixed-pixels.md) - Drawing call in a paint / resize routine uses a fixed pixel value -- too small above 96 dpi
* [`component-hardcoded-color`](component-hardcoded-color.md) - Paint routine uses a hard-coded colour -- ignores system colours and VCL styles
* [`control-fixed-bounds`](control-fixed-bounds.md) - Control bounds set to a fixed pixel value in code -- does not follow screen scaling
* [`default-encoding-io`](default-encoding-io.md) - TStrings-style LoadFromFile/SaveToFile with no explicit TEncoding -- defaults to the BOM, else ANSI/locale; the TFile text API and TStreamReader/Writer (UTF-8 by default), a type-name receiver and an encoding passed as a call or variable are exempt
* [`deprecated-rtl-function`](deprecated-rtl-function.md) - Obsolete routine (RTL string helper, 32-bit-only Get/SetWindowLong or Get/SetClassLong, TThread.Resume/Suspend) -- use TEncoding / the \*Ptr variant / TThread.Start.
* [`registry-hklm-write`](registry-hklm-write.md) - Registry write below HKEY\_LOCAL\_MACHINE
* [`sizeof-pointer-assumption`](sizeof-pointer-assumption.md) - SizeOf(Pointer) compared to a literal -- breaks on Win32 vs Win64. Guard with {$IFDEF WIN64} or compare to SizeOf of a platform-aware type.
* [`unsafe-string-api`](unsafe-string-api.md) - Unsafe PChar string routine -- no length bound. Use System.AnsiStrings or TStringHelper equivalents.
* [`win64-pointer-cast`](win64-pointer-cast.md) - Pointer cast to a 32-bit integer type -- unsafe on Win64

## policy

* [`contract-unit-declares-class`](contract-unit-declares-class.md) - Contract unit (Intf / Interfaces / Contracts) declares a class
* [`disallowed-dfm-property`](disallowed-dfm-property.md) - Form-file property forbidden by the project policy table (disallowed.dfm\_properties, or disallowed.names entries starting dfm:)
* [`disallowed-method`](disallowed-method.md) - Call to a method the project configuration disallows -- see the configured reason
* [`disallowed-name`](disallowed-name.md) - Use of an identifier the project configuration disallows -- see the configured reason
* [`disallowed-type`](disallowed-type.md) - Use of a type the project configuration disallows -- see the configured reason

## project wide

* [`ancestor-not-in-project`](ancestor-not-in-project.md) - A form / frame / data module inherits from a class declared in no unit of the project and not in the platform library -- the project compiles only where that unit happens to be on the search path; add the unit to the .dproj / .dpr
* [`argument-narrows`](argument-narrows.md) - A call passes a variable, field or function result of a wider numeric type than the by-value parameter (Int64 to Integer): the compiler truncates silently; needs a 1.44 index (ref\_types)
* [`assert-with-side-effect`](assert-with-side-effect.md) - A routine with a PROVEN effect (writes a field, a global, a parameter or frees storage) is called inside Assert -- release builds compile Assert out, so the effect happens in Debug only
* [`circular-uses`](circular-uses.md) - Circular unit dependency (a uses-graph cycle among project units)
* [`cycle-edge-in-include`](cycle-edge-in-include.md) - A uses entry or a declaration that a uses cycle runs through is written in an include file -- drag-lint never edits an include, so `cycles --fix` cannot untangle it; write it in the .pas
* [`cycle-participant-unit`](cycle-participant-unit.md) - This unit is one of the units of a circular unit dependency -- the per-unit view of circular-uses, pointing at `cycles --plan`
* [`data-clump`](data-clump.md) - The same group of three or more parameters (name and type) travels together through three or more differently named routines -- the `metrics` repeated-parameter-group section as a rule; one finding per group at its first routine; group them in a record or class. OFF by default since 1.68 (DEFAULTS168; contract-mandated signatures and thin forwarders are not carriers)
* [`datamodule-component-unused`](datamodule-component-unused.md) - A data component of a data module that no code reference names, no .dfm binds and no string literal spells
* [`datamodule-form-global`](datamodule-form-global.md) - A unit declaring a TDataModule descendant reaches another unit's global form variable -- the data layer now needs that form to exist
* [`datamodule-too-large`](datamodule-too-large.md) - A data module above the size limits: more than 25 datasets, more than 300 components or more than 60 units naming it -- one module every screen depends on
* [`datamodule-ui-unit-in-uses`](datamodule-ui-unit-in-uses.md) - A data module's unit lists a UI unit (Forms, Dialogs, controls) or a form unit of the project -- the data layer depends on the user interface
* [`dataset-shared-by-unrelated-forms`](dataset-shared-by-unrelated-forms.md) - A dataset of a data module used by 3 or more forms that do not open one another -- they share one cursor, filter and state
* [`dependent-project-not-recompiled`](dependent-project-not-recompiled.md) - A dl:shared unit was changed after another project that also compiles it last built -- that project still holds object code for the older text
* [`dfm-event-handler-missing`](dfm-event-handler-missing.md) - A .dfm names an event handler that the form class and its ancestors do not declare -- the form fails to load
* [`dfm-property-not-declared`](dfm-property-not-declared.md) - A .dfm sets a property that the component's class and its ancestors do not declare -- the form fails to load or silently drops the setting
* [`discarded-effect-free-result`](discarded-effect-free-result.md) - A proven effect-free value-returning routine is called in statement position and its result discarded -- the call does nothing
* [`duplicate-global-decl`](duplicate-global-decl.md) - The same name is declared at interface unit level in two or more units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on uses order; or a project global that ALSO exists in a library unit the declaring file uses (masking an RTL name -- almost always a naming error; no autofix, a refactoring tool knows which one you meant)
* [`effect-free-in-loop-invariant`](effect-free-in-loop-invariant.md) - A PROVEN effect-free call inside a loop whose arguments, and the state it reads, cannot change in that loop -- it can move before the loop
* [`enum-helper-separate-units`](enum-helper-separate-units.md) - Enum helper (record/class helper) is declared in a different unit than its target enum -- consider co-locating
* [`enum-ord-out-of-domain`](enum-ord-out-of-domain.md) - A FieldByName of an enumeration column (field repository ENUMTYPE) assigned a number that is no value of the enumeration, or Ord() of another enumeration
* [`enum-ordinal-persisted`](enum-ordinal-persisted.md) - An enum whose ordinal crosses a stream / pipe / dataset / registry boundary (an ordinal cast TEnum(x) or Ord(v) in a routine that also calls a sink from rules\\enum-persist-sinks.txt) has values with implicit ordinals -- inserting or reordering a value silently changes stored data; pin each value (= N)
* [`field-written-never-read`](field-written-never-read.md) - A private field (or any field of an implementation-section class) is assigned but nothing reads it -- the value is stored for nobody; equal fields of 5 or more classes are one finding with a count
* [`read-never-assigned`](read-never-assigned.md) - A field or global variable is read but nothing in the project assigns or creates it -- every read sees 0 / nil / empty. Writes through a hard cast T(X).F, an out / var argument, SetLength / Inc, a property write accessor, with, @, an initialiser, absolute or an initialization section count; published, default-section (DFM-streamed) and record fields and typed constants are never reported
* [`repeated-string-literal`](repeated-string-literal.md) - The same string literal of 9 or more characters is typed at 5 or more sites
* [`rtti-unavailable`](rtti-unavailable.md) - A declaration loses classic or extended RTTI: an enum whose explicit ordinals are not contiguous from 0 (no type info, E2134) and a published property of such a type; a published property of a record type (TWriter skips it; info when DefineProperties streams it); $RTTI EXPLICIT without vcPublic / vcPublished, $M- / $TYPEINFO OFF over a published class, $WEAKLINKRTTI ON in a unit declaring components; a published section on a class without TPersistent ancestry or $M+. The message starts with the sub-kind
* [`side-effect-in-short-circuit`](side-effect-in-short-circuit.md) - A routine with a PROVEN effect is called in the right operand of a Boolean and/or -- short-circuit evaluation skips it whenever the left operand decides the result
* [`speculative-generality`](speculative-generality.md) - An interface with exactly one implementor, or a class with exactly one direct descendant, counted inside this index -- the `metrics` single-heir section as a rule; one finding per base type; a heir outside the index is not seen. OFF by default
* [`unused-enum-value`](unused-enum-value.md) - An enum value nothing in the project names, in an enum type with no implicit use (Low/High, Succ/Pred, casts, Ord, RTTI, a streamed property) -- one finding per value, the decision per type. A filler value named for its own ordinal (Dummy0 at 0) is exempt; one dl:ok on the TYPE line reviews every value
* [`unused-global`](unused-global.md) - A unit-level const, var or type (interface or implementation section), or an implementation-only free function / procedure (1.51), that no ref names -- implementation-section ones are unit-private so the check is exact; interface-section const/var/type need no ref in ANY file. Name-keyed and conservative; ON by default; an interface symbol of a unit other projects list (dl:shared header or a manifest project whose index holds the unit) is reported only when none of them names it, and not at all when one of their indexes is missing or stale, or when a project with no index found in the repository lists the unit (1.68 NOISE-2)
* [`unused-private-member`](unused-private-member.md) - Private member is never referenced
* [`upcast-then-downcast`](upcast-then-downcast.md) - TLeaf(TBase(x)) or (x as TBase) as TLeaf where x already is a TBase: the inner cast adds nothing and the outer one is unchecked narrowing; needs a 1.44 index (ref\_types)
* [`virtual-never-overridden`](virtual-never-overridden.md) - Virtual method with no override anywhere in the project -- the virtual dispatch buys nothing
* [`with-on-temporary`](with-on-temporary.md) - with TFoo.Create do where the body never frees the object and no owner takes it: the only name it had is gone, so it leaks; needs a 1.44 index (ref\_types)

## refactoring

* [`boolean-assign-if`](boolean-assign-if.md) - if/else only assigns True and False to the same variable; assign the condition directly (V := Cond, or V := not Cond).
* [`boolean-flag-parameter`](boolean-flag-parameter.md) - Boolean flag parameter selects behavior -- consider splitting the routine
* [`collapsible-if`](collapsible-if.md) - Nested if without else can be collapsed into one condition: if A and B then ...
* [`const-group-enum`](const-group-enum.md) - An integer type alias (TLevel = type SmallInt) with a gapless family of 3 or more integer consts in the same unit (typed X: TLevel = 2, or named TLevel\_X = SmallInt(2)): an enum in disguise. OFF by default
* [`contains-before-remove`](contains-before-remove.md) - if D.ContainsKey(K) then D.Remove(K): TDictionary.Remove is already a no-op for a missing key, so the test only costs a second lookup. Call D.Remove(K) directly.
* [`derived-variable`](derived-variable.md) - A field that the methods of its class assign at two or more places, always with the same expression over other fields of the class (a constructor or destructor zeroing it does not count): replace the derived variable with a query. OFF by default
* [`double-dictionary-lookup`](double-dictionary-lookup.md) - ContainsKey followed by an indexed read looks the key up twice -- use TryGetValue
* [`else-after-exit`](else-after-exit.md) - else after a branch that ends in Exit/raise/Continue/Break -- drop the else to cut nesting (on an else-if chain arm only when every earlier arm leaves too)
* [`extract-constant`](extract-constant.md) - Extract the literal at --fix-line / --col into a named constant (on demand: reports only when its fix is asked for)
* [`feature-envy`](feature-envy.md) - Method accesses another class more than its own -- Move Method closer to the data it uses
* [`redundant-begin-end`](redundant-begin-end.md) - begin..end around a single statement; the brackets can be removed.
* [`redundant-field-init`](redundant-field-init.md) - Constructor sets a field to the value a new object already has
* [`regex-created-in-loop`](regex-created-in-loop.md) - A TRegEx created inside a loop from a pattern the loop does not change, by TRegEx.Create or by a static TRegEx.IsMatch / Match / Matches / Replace / Split: the pattern is compiled again on every pass. Create it once before the loop
* [`repeated-type-switch`](repeated-type-switch.md) - Same case-selector repeated across 3+ methods -- Replace Conditional with Polymorphism (project-wide)
* [`replace-temp-with-query`](replace-temp-with-query.md) - A local of a method written once, unconditionally, from a computation over fields / properties / constants only (no local, parameter, Result or call with arguments, nothing in it written in the routine) and then only read: replace the temp with a parameterless query method. OFF by default
* [`separate-query-from-modifier`](separate-query-from-modifier.md) - Value-returning function also mutates state -- Command-Query Separation violation; split into a pure query and a command
* [`split-variable`](split-variable.md) - Local reused for two unrelated purposes (disjoint lifetimes) -- Split Variable into two locals
* [`string-if-chain`](string-if-chain.md) - An if/else-if chain compares the same string against four or more literals; a lookup (TDictionary, IndexText + case) reads and extends better.
* [`suboptimal-math`](suboptimal-math.md) - Power(X, 2), Power(X, 0.5) and Sqrt(Sqr(A)+Sqr(B)) have dedicated cheaper and more accurate functions: Sqr, Sqrt, Hypot.
* [`too-many-bool-fields`](too-many-bool-fields.md) - Class has many Boolean fields -- they are probably a state machine or a set of flags in disguise
* [`trivial-accessor`](trivial-accessor.md) - Accessor method only reads or writes a field
* [`use-last-element`](use-last-element.md) - L\[L.Count - 1] reads the last element; write L.Last.
* [`used-as-enum`](used-as-enum.md) - A variable, parameter, field, property or dataset field that the unit only compares with, tests with `in`, case's over or assigns a closed set of 2-10 code literals (short strings / characters, or byte-sized integers; an integer needs a case or three values): make it an enum (a column: D\_BYTETAG). Any other compare, an ordering compare or a range taints it. Project view: repo enum-candidates. OFF by default
* [`value-param-assigned`](value-param-assigned.md) - By-value parameter used as a local variable
* [`var-param-never-written`](var-param-never-written.md) - var parameter that is never written
* [`variant-in-loop`](variant-in-loop.md) - Arithmetic on a Variant inside a loop (late-bound calls)

## resource lifetime

* [`abstract-method-instantiation`](abstract-method-instantiation.md) - TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)
* [`class-passed-as-interface`](class-passed-as-interface.md) - Object of a reference-counted class passed to an interface parameter
* [`com-string-ownership`](com-string-ownership.md) - SysFreeString on a Delphi string, or SysAllocString copied into one
* [`container-items-leak`](container-items-leak.md) - Objects added to a container that does not own them are never freed
* [`create-inside-try`](create-inside-try.md) - Object constructed as the first statement inside its try..finally -- construct before the try
* [`destructor-not-nil-safe`](destructor-not-nil-safe.md) - Destructor dereferences a field that a raising constructor may have left nil
* [`destructor-without-override`](destructor-without-override.md) - Destructor not declared 'override' -- hides the inherited destructor (leak)
* [`field-created-not-freed`](field-created-not-freed.md) - Field created in a constructor is never freed by any method of the class -- the object leaks when the owner is destroyed
* [`field-free-without-nil`](field-free-without-nil.md) - Field freed outside the destructor keeps its dangling reference
* [`field-object-overwritten`](field-object-overwritten.md) - A class field that still holds an object the class made is given a new one, so the old object is never freed: created twice on one path, once per loop pass, or created at construction and replaced by a method (CWE-401). Needs --db. Free it first
* [`field-ownership-unclear`](field-ownership-unclear.md) - Field created by the class, never freed by it and handed out -- ownership unclear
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
* [`stream-buffer-after-free`](stream-buffer-after-free.md) - Pointer into a memory stream buffer (S.Memory, @S.Bytes\[n], Pointer(S.Bytes)) is used after the stream was freed -- it dangles. A TBytes copy of S.Bytes is reference-counted and stays silent
* [`unprotected-object-free`](unprotected-object-free.md) - Object created + freed without try-finally
* [`unused-guard-interface`](unused-guard-interface.md) - A routine that returns a lock / guard interface is called as a statement -- the interface is released at once and the guard protects nothing (CWE-667)
* [`use-after-free`](use-after-free.md) - Object used after it was freed (Free, Destroy, DisposeOf, FreeAndNil)

## review markers

* [`review-marker-malformed`](review-marker-malformed.md) - dl:ok names something that is not a rule id -- the marker suppresses nothing
* [`review-marker-placeholder-hash`](review-marker-placeholder-hash.md) - dl:ok carries a placeholder or malformed @hash (e.g. @0000) -- it suppresses nothing; re-record it with `allow`
* [`review-marker-reason-unreviewed`](review-marker-reason-unreviewed.md) - dl:ok reason has no REVIEWED \<yyyy-mm-dd> stamp, or it is older than max\_age\_days -- re-read the reason and re-stamp it
* [`review-marker-stale`](review-marker-stale.md) - dl:ok marker no longer matches the line it reviews -- the finding is reported again; re-review and re-mark
* [`review-marker-unused`](review-marker-unused.md) - dl:ok marker records a finding that no longer occurs -- remove the marker

## security

* [`alloc-size-from-data`](alloc-size-from-data.md) - Memory is sized (SetLength, GetMem, AllocMem, ReallocMem, Stream.Size) by a number read from a stream, reader or handle in the same routine, with no comparison with an upper limit in between: damaged or hostile data can ask for gigabytes (CWE-789)
* [`bidi-control`](bidi-control.md) - Bidirectional control character in the source: the code can read differently from how it compiles
* [`cleartext-credential-storage`](cleartext-credential-storage.md) - Secret stored in clear text (CWE-312, CWE-256) -- WriteString of a password/secret/token key; encrypt it (DPAPI) or keep it in a secret store.
* [`cleartext-protocol`](cleartext-protocol.md) - Clear-text protocol (CWE-319) -- FTP and Telnet send credentials and data unencrypted; use SFTP / FTPS (TIdFTP with UseTLS) or SSH.
* [`cleartext-transport`](cleartext-transport.md) - Cleartext transport (CWE-319) -- an http:// URL or TLS switched off; use https:// / UseTLS = utUseRequireTLS.
* [`cookie-not-httponly`](cookie-not-httponly.md) - Cookie readable from script (CWE-1004) -- HttpOnly := False lets any script on the page, and so any XSS flaw, read the session cookie; set HttpOnly := True.
* [`cookie-not-secure`](cookie-not-secure.md) - Cookie sent without the Secure flag (CWE-614) -- it also travels over plain HTTP, where a network observer reads the session id; set Secure := True.
* [`cookie-without-secure`](cookie-without-secure.md) - A routine that adds a response cookie (Cookies.Add, TIdCookie.Create, AddServerCookie) and never mentions Secure or HttpOnly: the missing flag(s) are named (CWE-614 / CWE-1004)
* [`cors-allow-any-origin`](cors-allow-any-origin.md) - CORS open to every origin (CWE-942) -- Access-Control-Allow-Origin: \* lets any web site read this response through the visitor's browser; name the allowed origins.
* [`credential-compared-to-literal`](credential-compared-to-literal.md) - Hard-coded credential check (CWE-798) -- a password / secret / PIN / token value is compared to a string literal; the secret ships in the binary. Compare a salted hash loaded from configuration or a secret store.
* [`credential-exposure`](credential-exposure.md) - A credential value reaches a log call, the text of an exception or a file -- a text parameter, field, property, local, edit control or stored key named like a password, API key or access token flows there, across routines (CWE-532 log, CWE-209 error message, CWE-312 file). Reported where the credential is passed on; a value that went through a routine named encrypt / hash / mask is not reported
* [`credential-in-url-or-header`](credential-in-url-or-header.md) - Credential written in the source (CWE-798) -- a URL that carries user:password@ or a literal Authorization header value; read it from configuration or a secret store and add it at run time.
* [`crypto-key-too-short`](crypto-key-too-short.md) - Key too short (CWE-326) -- DSA / DH below 2048 bits, an elliptic curve below 224 bits or a symmetric key below 128 bits can be broken; use DSA / DH 2048+, P-256 or better, AES-128+.
* [`db-transport-not-secured`](db-transport-not-secured.md) - Database connection without transport protection (CWE-319, CWE-295) -- encryption is switched off or any server certificate is accepted, so the login and the data can be read or changed on the network; require encryption and validate the server certificate.
* [`decompress-without-limit`](decompress-without-limit.md) - Compressed data is expanded whole (ZDecompress, ZDecompressStream, CopyFrom / LoadFromStream of a decompression stream) with no limit on the output size (CWE-409). Turn it on where compressed data can come from outside
* [`dfm-hardcoded-credential`](dfm-hardcoded-credential.md) - A credential-named DFM property (Password/Secret/ApiKey) holds a literal string
* [`dfm-password-edit-unmasked`](dfm-password-edit-unmasked.md) - Edit control named like a password field has no PasswordChar -- the secret is shown on screen
* [`empty-db-password`](empty-db-password.md) - Empty database password (CWE-258) -- the connection logs in with no secret; read the password from configuration or a secret store.
* [`exception-text-in-response`](exception-text-in-response.md) - Exception text sent in a response (CWE-209) -- log E.Message server-side and return a generic error to the client.
* [`regex-redos-literal`](regex-redos-literal.md) - A literal regular expression with a repeated group that contains a repetition, or a repeated group with two identical alternatives (catastrophic backtracking, CWE-1333). Atomic groups and possessive quantifiers are exempt
* [`root-certificate-added`](root-certificate-added.md) - A certificate is added to the trusted root store
* [`rsa-key-too-short`](rsa-key-too-short.md) - An RSA key generated with a literal size below 2048 bits: RSA\_generate\_key / RSA\_generate\_key\_ex, EVP\_PKEY\_CTX\_set\_rsa\_keygen\_bits, Generate\*RSA\*Key\* calls, BCryptGenerateKeyPair in a unit that names BCRYPT\_RSA, or an RSA...Bits / Size / Length assignment (CWE-326)
* [`rsa-weak-padding`](rsa-weak-padding.md) - RSA encryption without OAEP (CWE-780) -- PKCS#1 v1.5 encryption padding is open to padding-oracle attacks and no padding is textbook RSA; use RSA\_PKCS1\_OAEP\_PADDING.
* [`secret-in-config-file`](secret-in-config-file.md) - A line of a configuration file next to the sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) holds a value with the shape of a known secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header); documentation placeholders are not reported (CWE-798)
* [`secret-literal-value`](secret-literal-value.md) - A string literal whose VALUE has the shape of a known secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header), whatever the name it is assigned to. Documentation placeholders (EXAMPLE, a repeated character) are not reported
* [`secret-read-not-decrypted`](secret-read-not-decrypted.md) - A secret-named key (Password, Token, ApiKey ...) read from a file (ReadString, GetValue, Values\[..]) in a unit that calls no decryption (decrypt, DPAPI, AES, cipher, base64): the file holds it in plain text (CWE-798)
* [`secret-value-in-config-file`](secret-value-in-config-file.md) - A line of a configuration file next to the sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) whose KEY names a secret (Password, Pwd, Secret, Token, ApiKey, PrivateKey ...) and whose value is plain text; a password in a connection string counts. Empty, placeholder, reference (${VAR}), encrypted or hashed values are not reported (CWE-798)
* [`seeded-csprng`](seeded-csprng.md) - Random generator seeded with a constant (CWE-336) -- every key, IV, salt or token it produces is reproducible; let the CSPRNG seed itself from the system (RAND\_poll, RandomSeed without arguments, BCryptGenRandom).
* [`server-header-version`](server-header-version.md) - Server header discloses the product version (CWE-200) -- a version number tells an attacker which known flaws to try; send the product name only, or no Server header.
* [`sql-injection-concat`](sql-injection-concat.md) - SQL string concatenated with a variable -- SQL injection risk (CWE-89); use a parameterized query.
* [`sql-injection-format`](sql-injection-format.md) - Format() with a %s value builds an SQL statement handed to SQL.Text / CommandText / SQL.Add / Open / ExecSQL: bind the value as a parameter. Not reported for numeric specifiers only, an identifier position ("%s"), or values wrapped in QuotedStr / IntToStr
* [`ssh-host-key-not-checked`](ssh-host-key-not-checked.md) - SSH host key accepted without a check (CWE-295) -- any machine that answers is taken for the server; keep StrictHostKeyChecking on with a known\_hosts file, or pass the expected host key.
* [`taint-command-injection`](taint-command-injection.md) - Tainted data reaches a process launch sink -- a catalogued source flows across routines into ShellExecute / CreateProcess / WinExec (CWE-78)
* [`taint-deserialization`](taint-deserialization.md) - Tainted data reaches a deserializer sink -- a catalogued source (request body) flows across routines into a component / object reader (CWE-502); a value cleaned by a deser sanitizer stops the path
* [`taint-format-string`](taint-format-string.md) - Tainted data reaches the FORMAT argument of Format / WideFormat / FmtStr / StrFmt / StrLFmt / FormatBuf / TStringBuilder.AppendFormat / Exception.CreateFmt -- a catalogued source flows across routines into a format slot (CWE-134 uncontrolled format string); tainted ARGUMENTS of a literal format are fine; command-line sources are trusted. OFF by default
* [`taint-html-output`](taint-html-output.md) - Tainted data reaches an HTML response write -- a catalogued source (request field) flows across routines into a response content member (CWE-79); an encoded value (html sanitizer) stops the path
* [`taint-log`](taint-log.md) - Tainted data reaches a log sink -- a catalogued source flows across routines into a log call (CWE-117 log forging); an encoded value stops the path
* [`taint-mail-header`](taint-mail-header.md) - Text from another machine reaches a mail header -- a request field or a response body flows across routines into TIdMessage.Subject / .Organization / .References / .InReplyTo / .MsgId / .ContentType / .ExtraHeaders / .AddHeader, TIdEMailAddressItem.Address or the subject of TIdSMTP.QuickSend (CWE-93); a line break in it adds headers or recipients. A routine that tests for or removes line breaks stops the path. OFF by default
* [`taint-open-redirect`](taint-open-redirect.md) - Tainted data reaches a redirect target -- a catalogued source (request field) flows across routines into TWebResponse.SendRedirect / .Location or TIdHTTPResponseInfo.Redirect / .Location (CWE-601 open redirect); every tainted target reports (a relative path cannot be told from an absolute URL). OFF by default
* [`taint-path-traversal`](taint-path-traversal.md) - Tainted data reaches a file-system path sink -- a catalogued source flows across routines into a file / directory API (CWE-22)
* [`taint-regex-injection`](taint-regex-injection.md) - Tainted data reaches a regular-expression PATTERN -- a catalogued source flows across routines into TRegEx.Create, the static TRegEx.IsMatch / Match / Matches / Replace / Split pattern argument or TPerlRegEx.RegEx (CWE-1333); the input argument is not a sink; TRegEx.Escape / TPerlRegEx.EscapeRegExChars stop the path. OFF by default
* [`taint-sql-injection`](taint-sql-injection.md) - Tainted data reaches an SQL text sink -- a catalogued source (command line, edit control, request) flows across routines into ExecSQL / SQL.Text (CWE-89)
* [`taint-ssrf`](taint-ssrf.md) - Tainted data reaches the URL of an outgoing HTTP request -- a catalogued source (request field, command line, file, database column) flows across routines into the URL argument of TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest or TNetHTTPClient.\* (CWE-918 server-side request forgery); only the URL argument is a sink, a fixed URL never fires, and there is no catalogued sanitizer (an allow-list check needs a dl:ok review); the Delete verbs are not catalogued (they collide with System.Delete). OFF by default
* [`taint-weak-crypto`](taint-weak-crypto.md) - Text from another machine picks a cipher or decides a certificate check -- a request field or a response body flows across routines into the Indy SSLOptions.CipherList, OpenSSL EVP\_get\_cipherbyname / EVP\_get\_digestbyname or the CNG BCryptOpenAlgorithmProvider algorithm id (CWE-327), or into Indy SSLOptions.VerifyMode / .VerifyDepth, the Accepted result of a TCertificate validation handler, the Result of a TIdX509 verify handler or the WinHTTP / WinInet SECURITY\_FLAGS option (CWE-295). A fixed name never fires; a conversion such as StrToIntDef or StrToBool does not clean the value. tls-verification-disabled reports the fixed off-switches. OFF by default
* [`tls-verification-disabled`](tls-verification-disabled.md) - TLS certificate verification is switched off
* [`unsafe-shellexecute`](unsafe-shellexecute.md) - A command line built at runtime: WinExec/CreateProcess with a non-literal command, or ShellExecute with runtime parameters, a non-plain verb, or an interpreter as lpFile
* [`weak-cipher`](weak-cipher.md) - Broken cipher or mode (DES, 3DES, RC2, RC4, ECB)
* [`weak-hash-for-secret`](weak-hash-for-secret.md) - Weak hash/cipher (MD5, SHA-1, DES, RC4, SSLv2/3) in a routine that handles a secret (CWE-328, CWE-327) -- use SHA-256+ with a salted KDF (PBKDF2/bcrypt/Argon2) or TLS 1.2+.
* [`weak-hash`](weak-hash.md) - MD4 / MD5 / SHA-1 hash (CWE-328) -- collisions are practical, so a signature, token or integrity check built on it can be forged; use SHA-256 or better (THashSHA2). OFF by default: review it, a plain checksum or cache key is fine.
* [`weak-random-for-security`](weak-random-for-security.md) - A security-named variable is generated with System.Random (not a CSPRNG)
* [`weak-tls-version`](weak-tls-version.md) - A protocol older than TLS 1.2 (SSLv2, SSLv3, TLS 1.0, TLS 1.1) is enabled on an Indy SSLOptions.Method / SSLVersions or a THTTPClient.SecureProtocols
* [`web-route-any-method`](web-route-any-method.md) - Web route accepts every HTTP method (CWE-352) -- a state-changing action reachable by GET can be triggered cross-site; set MethodType to mtGet / mtPost / .. or register THorse.Get / Post instead of All.
* [`world-access-dacl`](world-access-dacl.md) - A security descriptor lets every user write to or control a pipe, file or other kernel object: a NULL DACL, an SDDL text that allows Everyone or Anonymous to write, or an access entry for EVERYONE with write rights (CWE-732)
* [`writable-executable-memory`](writable-executable-memory.md) - Memory requested writable and executable at the same time
* [`xml-external-entities-enabled`](xml-external-entities-enabled.md) - XML external entities / DTD processing enabled (CWE-611, XXE) -- keep resolveExternals False and ProhibitDTD True for untrusted XML.

## structure

* [`case-without-else`](case-without-else.md) - A case statement over literal labels (numbers, strings, chars, ranges) with no else branch: an unexpected value is silently ignored. Case statements over enum identifiers are exhaustive-enum-case's domain. Policy rule, expect false positives
* [`consecutive-declaration-section`](consecutive-declaration-section.md) - A var / const / type section, or a visibility section of a class, directly after one of the same kind and keyword (var vs threadvar, const vs resourcestring and private vs strict private never pair; a comment or a directive between keeps them apart). Merge them
* [`db-component-on-form`](db-component-on-form.md) - A database access component (connection, query, table, stored procedure) sits on a form instead of a data module
* [`default-parameter`](default-parameter.md) - Parameter with a default value
* [`dfm-default-component-name`](dfm-default-component-name.md) - A component that code refers to still has the name the designer gave it (Button1, Label7) -- the code does not say what it is
* [`dfm-god-handler`](dfm-god-handler.md) - One event handler is wired to many events of a form (a hidden dispatcher) -- split it per event or per control
* [`dfm-input-control-on-form-root`](dfm-input-control-on-form-root.md) - An input control (edit, memo, combo box, list box, check box, radio button, date picker, DevExpress editor) sits directly on a form instead of a panel or group box
* [`dpr-declares-routine`](dpr-declares-routine.md) - A routine is declared in the program file; move it to a unit.
* [`duplicate-unit-on-search-path`](duplicate-unit-on-search-path.md) - Two files with the same unit name are on the search path -- the compiler may pick the wrong one
* [`empty-argument-list`](empty-argument-list.md) - Empty argument list (): Pascal style calls a routine without arguments without parentheses. The fix drops them only for inherited calls and constructor calls; elsewhere a function returning a procedural value can change meaning without them.
* [`empty-block-comment`](empty-block-comment.md) - Empty block comment ({ } or (\* \*)) -- delete it or write the comment (Sonar S4663).
* [`empty-declaration-section`](empty-declaration-section.md) - An empty visibility section (no comment after it), an empty class-level var / class var section, or a unit that declares nothing and has no initialization. Delete it
* [`explicit-default-property-reference`](explicit-default-property-reference.md) - X.Items\[I] names a default array property explicitly -- X\[I] is the same access
* [`explicit-tobject-inheritance`](explicit-tobject-inheritance.md) - class(TObject): every class already descends from TObject; write class.
* [`sql-select-star`](sql-select-star.md) - SELECT \* returns whatever columns the table has today -- name the columns you need.
* [`superfluous-semicolon`](superfluous-semicolon.md) - A ';' that forms an empty statement: after another ';', after a statement that already ends in ';', or right after begin / try / repeat / except / finally / else / initialization. The empty body of if / for / while / with is left to empty-conditional / empty-loop-body
* [`tab-character`](tab-character.md) - A source line holds a TAB character: one finding per line, at the first TAB. tab\_width (thresholds."tab-character.tab-width", default 8) sets the stops the fix expands to
* [`trailing-whitespace`](trailing-whitespace.md) - A source line ends in a space or a TAB. The content lines of a '''multi-line string are data and are not reported
* [`type-alias-not-distinct`](type-alias-not-distinct.md) - A plain alias of a named integer or string type (TPlanID = TSystID): the two are interchangeable, so ids of two kinds mix. Write = type X for a distinct type
* [`with-multiple-items`](with-multiple-items.md) - 'with A, B do' lists multiple objects -- name resolution is highly ambiguous; use explicit qualified access.
* [`with-statement`](with-statement.md) - 'with' statement makes symbol scope ambiguous
* [`write-only-property`](write-only-property.md) - Property has a write accessor but no read accessor

## ui

* [`setfocus-in-formcreate`](setfocus-in-formcreate.md) - SetFocus called from the handler the DFM binds as the form's OnCreate: the form is not visible yet and the call raises EInvalidOperation

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
