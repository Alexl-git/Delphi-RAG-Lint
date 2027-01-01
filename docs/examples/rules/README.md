# Delphi by example: wrong and right

One wrong and one right Delphi example for each lint rule. Pairs so far: 900. A test lints and compiles the pairs: the wrong version is reported by its rule, the right version is not. The code is ours and MIT-licensed: copy it, teach with it, train on it.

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
* [`arguments-in-swapped-order`](arguments-in-swapped-order.md) - Two arguments of a call carry the names of each other's parameters: they stand in the wrong order; lint-all only
* [`assign-misses-property`](assign-misses-property.md) - Assign, AssignTo, CopyFrom or Clone copies most properties of the class and leaves out one; lint-all only
* [`assign-override-unsafe-cast`](assign-override-unsafe-cast.md) - Assign(Source: TPersistent) override that hard-casts Source without an is test, or never reaches inherited Assign for a Source of another class. Source as T is a checked cast and is not reported
* [`assignment-narrows`](assignment-narrows.md) - Wider integer assigned to a narrower integer variable
* [`bad-bit-mask`](bad-bit-mask.md) - Bit-mask test that is always true or always false (e.g. X and 0 or X or -1 compared) -- the mask is wrong
* [`bare-except`](bare-except.md) - Bare except (no 'on E: ... do'), or an else behind the handlers, catches every exception, even EOutOfMemory -- catch a specific exception class.
* [`bare-free-in-finally`](bare-free-in-finally.md) - Free without a receiver in a finally section frees Self, the local object of the method is left
* [`bare-reraise-outside-handler`](bare-reraise-outside-handler.md) - Bare raise outside every except handler: no exception to re-raise, fails at run time
* [`begin-end-pair-not-in-finally`](begin-end-pair-not-in-finally.md) - BeginUpdate/EndUpdate style pair whose closing call is missing or not in a finally -- an exception leaves the resource held
* [`blocking-call-in-main-thread`](blocking-call-in-main-thread.md) - Form or frame method waits with no time limit (WaitFor, WaitForSingleObject INFINITE, TTask.WaitForAll, TThread.Sleep) -- the UI freezes
* [`boolean-comparison-precedence`](boolean-comparison-precedence.md) - Boolean comparison whose and / or binds tighter than the comparison
* [`buffer-length-in-bytes`](buffer-length-in-bytes.md) - SizeOf of an array of Char given to a routine that counts characters (GetModuleFileName, StrPLCopy): the buffer is only half as long as the routine believes
* [`case-magic-numbers`](case-magic-numbers.md) - Case label is a literal -- consider naming the constant
* [`cast-before-free`](cast-before-free.md) - Free is TObject's own method (Destroy is virtual): the cast adds nothing -- a wrong hard cast is not checked, and `as` raises EInvalidCast BEFORE freeing (the object leaks). Write X.Free.
* [`catch-all-not-handled`](catch-all-not-handled.md) - `on E: Exception do` whose statement neither raises, logs nor reads the exception. An empty handler is try-except-swallowed's; a specific exception class is not reported
* [`char-count-as-bytes`](char-count-as-bytes.md) - Character count used as a byte count
* [`char-range-almost-complete`](char-range-almost-complete.md) - Character range misses the last of its class: a..y, A..Y, 0..8
* [`char-to-pchar`](char-to-pchar.md) - PChar of a Char variable: the character code becomes the address. Cast a one-character string instead: PChar(string(C)).
* [`character-of-empty-string`](character-of-empty-string.md) - S\[1] or S\[Length(S)] of a text that the routine never tested for being empty: an access violation for an empty string
* [`classname-string-compare`](classname-string-compare.md) - Comparing ClassName (or ClassNameIs) to a string literal is fragile -- use 'is' or InheritsFrom().
* [`closure-captures-loop-local`](closure-captures-loop-local.md) - Anonymous method captures a local assigned inside the loop and runs later -- every closure sees the last value
* [`code-after-exit`](code-after-exit.md) - Unreachable code after a statement that always leaves (Exit/raise/Break/Continue/Halt)
* [`collection-modified-in-loop`](collection-modified-in-loop.md) - Collection is modified while it is being iterated -- items are skipped or EListError is raised; iterate 'downto 0' or collect first.
* [`comment-in-form-file`](comment-in-form-file.md) - A comment in a text form file: the format has none, and the build stops without naming the line
* [`compare-result-equals-literal`](compare-result-equals-literal.md) - The CompareStr family returns any positive or negative value, not only 1 and -1: comparing the result with 1 / -1 misses most results. Test the sign (> 0, \< 0) instead.
* [`comparison-same-operands`](comparison-same-operands.md) - Both operands are identical -- the result is constant or the operand itself; likely a typo.
* [`component-default-mismatch`](component-default-mismatch.md) - Property default value differs from the value the constructor sets -- forms that kept the default load the wrong value
* [`component-missing-free-notification`](component-missing-free-notification.md) - Component-typed property stores a linked component without FreeNotification -- the field dangles when that component is freed
* [`component-setter-without-invalidate`](component-setter-without-invalidate.md) - Property setter changes a field Paint reads but never calls Invalidate -- the control shows the old value
* [`const-string-param-mutated`](const-string-param-mutated.md) - A routine mutates a const string parameter in place: P.Insert(..) (TStringHelper.Insert is System.Insert(Value, Self, ..) and writes through the caller's string, which corrupts the heap), Insert(.., P, ..), Delete(P, ..), SetLength(P, ..), UniqueString(P) or a write through PChar(P)\[I]. A non-const parameter, a local copy, P.Remove and P.Replace are not flagged. Copy first: Result:= P; System.Insert(.., Result, ..)
* [`constant-condition`](constant-condition.md) - Condition is always the same constant -- likely dead code or a logic error.
* [`constant-index-out-of-range`](constant-index-out-of-range.md) - Index outside the declared array bounds or behind the last element (A\[Length(A)]), or S\[0] on a 1-based string -- range error or memory overrun
* [`constructor-call-on-instance`](constructor-call-on-instance.md) - Constructor called on an existing instance -- nothing is allocated; write 'X := TFoo.Create(..)'.
* [`contradictory-condition`](contradictory-condition.md) - A condition that is always True or always False: comparisons that exclude each other, or a test decided earlier
* [`control-char`](control-char.md) - Control character or invalid UTF-8 byte in the source text
* [`control-flow-in-finally`](control-flow-in-finally.md) - Exit/Break/Continue/Halt inside a finally block
* [`copy-paste-assignment`](copy-paste-assignment.md) - Run of similar assignments where one right-hand side repeats another -- likely a copy-paste typo; silent when the source's type (a record or class of the unit without ancestor) has no member of the left-hand name
* [`count-never-negative`](count-never-negative.md) - Count or Length compared so that the answer is always the same: it is never below 0
* [`createprocess-readonly-commandline`](createprocess-readonly-commandline.md) - CreateProcess with a read-only command line
* [`createprocess-unquoted-path`](createprocess-unquoted-path.md) - Program path in a CreateProcess / WinExec command line that holds a runtime value or a space and is not wrapped in double quotes (CWE-428)
* [`criticalsection-not-released`](criticalsection-not-released.md) - Critical section acquired without a matching Leave/Release/TMonitor.Exit in finally
* [`dangling-else`](dangling-else.md) - An else indented like an outer if belongs to the inner one
* [`dataset-active-in-form`](dataset-active-in-form.md) - A dataset is saved as open, or a connection as connected, in the form file: creating the form opens the database
* [`dataset-edit-without-post`](dataset-edit-without-post.md) - Dataset Edit/Append/Insert whose record is changed but never posted or cancelled
* [`dataset-event-reenters`](dataset-event-reenters.md) - An event of a dataset makes the dataset fire the same event again (Post in BeforePost, a move in AfterScroll), or moves or edits it in OnCalcFields; lint-all only
* [`dataset-loop-without-disablecontrols`](dataset-loop-without-disablecontrols.md) - A loop walks a dataset that a grid or edit control of the same form shows, without DisableControls: every record is drawn; lint-all only
* [`debug-display-placeholder`](debug-display-placeholder.md) - DebuggerDisplay attribute placeholder names no member of the decorated type
* [`delimited-text-without-strict`](delimited-text-without-strict.md) - DelimitedText is parsed after Delimiter was set, but StrictDelimiter is never set in this routine: without it the list also splits at every blank and honours the quote character. Set StrictDelimiter := True next to the Delimiter assignment.
* [`destroy-called-directly`](destroy-called-directly.md) - Destroy called instead of Free
* [`dfm-action-and-onclick`](dfm-action-and-onclick.md) - A control has an Action and its own OnClick -- the OnClick handler runs instead of the action unless it calls the action itself
* [`dfm-circular-datasource`](dfm-circular-datasource.md) - Master/detail or data source links in the form file form a cycle
* [`dfm-conflicting-accelerator`](dfm-conflicting-accelerator.md) - Two sibling captions (or two items of one menu level) use the same Alt key -- the second one can not be reached by its underlined letter
* [`dfm-conflicting-shortcut`](dfm-conflicting-shortcut.md) - Two actions of one action list, or two items of one menu, carry the same shortcut -- only one of them runs
* [`dfm-control-field-type-mismatch`](dfm-control-field-type-mismatch.md) - Data-aware control does not suit the type of the persistent field it is bound to
* [`dfm-duplicate-binding`](dfm-duplicate-binding.md) - Two input controls in the form file are bound to the same data source and field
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
* [`empty-on-handler`](empty-on-handler.md) - Empty exception handler ('on ... do ;') silently swallows the exception -- log it or re-raise; a wanted one takes a dl:ok marker with the reason.
* [`empty-procedure-body`](empty-procedure-body.md) - Empty procedure/function body
* [`enum-bare-read-scoped`](enum-bare-read-scoped.md) - A bare name spelled like a value of a visible $SCOPEDENUMS ON enum -- warning when it binds to another symbol of that name and the types say the enum may be meant (that symbol, or the site target, is of the enum type), hint when it stays unbound and nothing else carries the name (E2003); write TEnum.Value
* [`enum-explicit-values-no-rtti`](enum-explicit-values-no-rtti.md) - An enum declaration whose explicit values are not the natural ordinals 0..n ((Elem1 = -2, Elem2 = 0) or (a = 1, b)): the enum carries no RTTI, so GetEnumName, TValue, published properties and streaming cannot use it. OFF by default
* [`enum-ordinal-cast`](enum-ordinal-cast.md) - A hard-coded enum ordinal -- a literal cast to an enum type TEnum(5), an enum's ordinal compared with a literal (Ord(X) = 3), or case Ord(X) of with literal labels; inserting or reordering a value silently changes the meaning. Ord() against Ord(), a negative sentinel TEnum(-1) and an enum whose values are all pinned (= N) are exempt; one dl:ok on the enum TYPE line reviews every cast of it
* [`enum-raw-literal`](enum-raw-literal.md) - An enum value read as a character (Char / AnsiChar / Chr, with or without Ord) and compared with, case'd over or assigned a char literal, or an enum cast from the ordinal of a char literal: name the enum member. The integer-literal shapes are enum-ordinal-cast's. OFF by default
* [`enum-read-inside-with`](enum-read-inside-with.md) - A bare name inside a with body names an enum value AND a member of the with-target -- the compiler binds the member, the reader takes the enum value
* [`epsilon-compare-without-abs`](epsilon-compare-without-abs.md) - A - B \< Eps without Abs is also True when A is far below B
* [`epsilon-too-small`](epsilon-too-small.md) - Float comparison Abs(A - B) \< epsilon with an epsilon at or below 1E-300 (MinDouble, 5E-324) -- never true for real values
* [`equals-constant-result`](equals-constant-result.md) - Equals override always returns the same answer
* [`equals-overload-not-override`](equals-overload-not-override.md) - Equals(T) declared without an override of Equals(TObject): the RTL never calls it
* [`equals-unrelated-types`](equals-unrelated-types.md) - Objects of unrelated classes compared (A.Equals(B), A.ClassType = TFoo): never equal
* [`equals-without-gethashcode`](equals-without-gethashcode.md) - Equals overridden without GetHashCode (or the reverse)
* [`equals-without-nil-check`](equals-without-nil-check.md) - Equals override reads its argument without a nil or class test
* [`evaluation-order-dependence`](evaluation-order-dependence.md) - One expression, argument list or array constructor in which a call changes something another part uses: Foo(Bump(I), I), \[Next, Next], S.Pop - S.Pop. Delphi promises no order for operands and arguments, so the value can change with the compiler (CWE-758). Only effects the index proves count; needs --db
* [`event-call-without-assigned`](event-call-without-assigned.md) - Event field called without an Assigned check
* [`event-never-fired`](event-never-fired.md) - An event of a class that no code calls: a handler can be assigned and never runs; lint-all only
* [`except-handler-order`](except-handler-order.md) - A later exception handler is shadowed by an earlier one
* [`except-only-reraises`](except-only-reraises.md) - try..except whose handlers only raise the exception again has no effect
* [`exception-as-loop-control`](exception-as-loop-control.md) - Inside a loop an exception is raised and caught again only to skip a value
* [`exception-constructed-but-not-raised`](exception-constructed-but-not-raised.md) - Exception E...Create(...) constructed as a statement but never raised
* [`exception-empty-message`](exception-empty-message.md) - Exception raised with an empty message
* [`exception-escapes-native-callback`](exception-escapes-native-callback.md) - An exception leaves a stdcall or cdecl routine that Windows or another library calls; lint-all only
* [`exception-escapes-thread`](exception-escapes-thread.md) - Thread body has no top-level try..except -- an unhandled exception silently ends the thread
* [`exception-freed`](exception-freed.md) - Exception object freed by hand in its handler
* [`exhaustive-enum-case`](exhaustive-enum-case.md) - case on an enum type omits some members and has no else (store-aware; same-file enums covered without a DB)
* [`explicit-bitwise-not`](explicit-bitwise-not.md) - not \<literal> is evaluated in the literal's own integer type (Integer / Cardinal / Int64), not in the type of the context -- write the type: not Byte($0F), not Cardinal($0F), or use a typed constant.
* [`field-could-be-local`](field-could-be-local.md) - Private field is used in one routine only and written before it is read: it could be a local variable
* [`field-written-under-read-lock`](field-written-under-read-lock.md) - A field of the class is written between BeginRead and EndRead of a read-write lock: the readers that share the lock race on it (CWE-362). Needs --db
* [`file-read-locks-others`](file-read-locks-others.md) - A file is opened with fmOpenRead and no share mode: no other program can open it meanwhile, and the line fails when another program has it open
* [`filename-compare-case`](filename-compare-case.md) - A file or path name is compared with = or \<>, which is case-sensitive although Windows file names are not (and the path form may differ by delimiter or relative parts). Compare with SameText (SameFileName where the unit is available) instead.
* [`fillchar-args-swapped`](fillchar-args-swapped.md) - FillChar / FillMemory arguments swapped: the byte count stands in the place of the fill value, so only as many bytes as the value says are filled, none for 0 (CWE-665). Write FillChar(Buf, SizeOf(Buf), 0).
* [`findcomponent-name-not-on-form`](findcomponent-name-not-on-form.md) - FindComponent gets the name of a component that is not on the form: it returns nil when the program runs; lint-all only
* [`first-char-address`](first-char-address.md) - @S\[1] on a string fails for an empty string (range check error under {$R+}, garbage without). Use PChar(S) or Pointer(S) and guard the empty case.
* [`fixed-array-counter-unchecked`](fixed-array-counter-unchecked.md) - Step counter or copy of a count indexes a fixed-size array with no capacity check on any path -- the append overruns once the input outgrows the array
* [`float-equality-comparison`](float-equality-comparison.md) - Floating-point value compared with =
* [`float-loop-counter`](float-loop-counter.md) - A while / repeat loop that counts with a floating-point variable and a step with no exact binary value (0.1)
* [`for-bound-modified-in-body`](for-bound-modified-in-body.md) - For-loop bound or counter variable is modified in the body -- Delphi evaluates the bound once, so the change has no effect
* [`for-reversed-bounds`](for-reversed-bounds.md) - Ascending 'to' loop whose start is not below its end (for I := Count - 1 to 0, for I := 10 to 1) -- the body runs zero times or once; 'downto' was meant. OFF by default.
* [`form-access-before-create`](form-access-before-create.md) - The creation code of an auto-created form or data module reads the global variable of a module the .dpr creates later -- it is still nil
* [`form-autocreate-and-manual`](form-autocreate-and-manual.md) - The .dpr auto-creates a form and the code also assigns a new instance to the same global variable -- the first instance is orphaned
* [`form-field-type-mismatch`](form-field-type-mismatch.md) - A published form field is declared with a class the form file's object of that name is not -- the field holds an object of another class
* [`form-field-without-object`](form-field-without-object.md) - A published field of the form class has no object of that name in the form file -- it stays nil after the form loads
* [`form-object-without-field`](form-object-without-field.md) - An object of the form file has no field in the form class -- code cannot reach it by name and the designer re-adds the field
* [`form-resource-missing`](form-resource-missing.md) - The unit declares the class of its form file but includes no form resource ({$R \*.dfm}) -- creating the form raises EResNotFound
* [`format-argument-count`](format-argument-count.md) - Format() argument count does not match the specifiers
* [`format-specifier-invalid`](format-specifier-invalid.md) - A % in a Format text that begins no conversion: '100% of %s' gives '100' without an error, '%q' raises EConvertError
* [`format-specifier-type-mismatch`](format-specifier-type-mismatch.md) - Format() specifier type does not match the literal argument
* [`format-string-not-formatted`](format-string-not-formatted.md) - Format string has no '%' specifier -- nothing is formatted; use the string directly or add the missing specifier.
* [`full-evaluation-defeats-guard`](full-evaluation-defeats-guard.md) - Under $B+ the right side of and / or runs even when the left side was meant to protect it
* [`function-name-reads-itself`](function-name-reads-itself.md) - A function that assigns its own name reads it back: this is a recursive call, not the result
* [`getlasterror-after-other-call`](getlasterror-after-other-call.md) - GetLastError or RaiseLastOSError in the failure path of a Win32 call, after another call that may have replaced the code (CloseHandle, ShowMessage, a logging routine): the wrong error is reported. Store GetLastError directly after the call that failed. Needs --db to judge the project's own routines
* [`global-form-variable`](global-form-variable.md) - Unit-level global variable of the form class type -- potential leak
* [`global-formatsettings-modified`](global-formatsettings-modified.md) - The process-wide FormatSettings (or one of the deprecated global format variables) is assigned: every thread and every later conversion sees the change. Keep a local TFormatSettings (TFormatSettings.Create / TFormatSettings.Invariant) and pass it to the conversion instead.
* [`guid-on-generic-interface`](guid-on-generic-interface.md) - Generic interface carries a GUID -- all instantiations share it, so Supports / QueryInterface cannot tell them apart; drop the GUID or put it on a non-generic base interface.
* [`handle-tested-wrongly`](handle-tested-wrongly.md) - The result of a handle function is tested against the wrong value: CreateFile fails with INVALID\_HANDLE\_VALUE and not with 0, CreateMutex with 0 and not with INVALID\_HANDLE\_VALUE
* [`handler-type-never-raised`](handler-type-never-raised.md) - Exception handler for a project type that nothing raises or builds
* [`hides-ancestor-virtual`](hides-ancestor-virtual.md) - Method has the same name as an ancestor virtual method but is neither override nor reintroduce -- the ancestor method is hidden; ancestors outside the project index are read from the platform library (1.68)
* [`hides-rtl-name`](hides-rtl-name.md) - Declaration named like a routine, type or constant of the System unit hides it
* [`hresult-tested-wrongly`](hresult-tested-wrongly.md) - An HRESULT cast to a Boolean (success reads as False), Failed / Succeeded given GetLastError (a Win32 code is never negative), or CoInitialize / CoInitializeEx / OleInitialize compared with S\_OK (S\_FALSE is a success too). Other comparisons with S\_OK are not reported
* [`ifthen-both-branches`](ifthen-both-branches.md) - IfThen() evaluates both branches whatever the condition is: a call in a branch always runs, and an access that the condition should guard runs too. Use if/then/else instead.
* [`ignored-must-use-result`](ignored-must-use-result.md) - The result of this call is its error report (False / 0 on failure) and is discarded -- test it, or raise via Win32Check / RaiseLastOSError.
* [`implicit-ansi-string-conversion`](implicit-ansi-string-conversion.md) - A variable declared string / UnicodeString assigned to a name declared AnsiString / RawByteString / ShortString, or passed to such a value / const parameter of a routine of the same unit: the compiler converts to the ANSI code page and every character the page lacks becomes '?'. Needs --db; declared types only (bare identifiers, no inference); explicit casts are unicode-to-ansi-cast. Convert explicitly (UTF8Encode, TEncoding) or use one string type
* [`inconsistent-lock-protection`](inconsistent-lock-protection.md) - A field written inside a TCriticalSection Enter / Leave (Acquire / Release) or TMonitor.Enter / Exit region in one method and written outside any such region in another method of the same class (per unit; constructors, destructors, AfterConstruction and BeforeDestruction not counted). Needs --db. Take the same lock on every write
* [`index-before-bounds-check`](index-before-bounds-check.md) - The element access comes before the test that bounds its index in this and/or chain -- put the bound test first (it short-circuits left to right).
* [`index-check-admits-count`](index-check-admits-count.md) - An index check that lets the count itself through (`if I > L.Count then Exit`) before L\[I]: the last index is Count - 1
* [`index-possibly-out-of-range`](index-possibly-out-of-range.md) - Array index not proven within the array's range on both sides (proof-failure sweep, OFF from 2.4: enable for an audit) -- ERangeError is only the last resort
* [`indexof-result-unchecked`](indexof-result-unchecked.md) - IndexOf/Pos result used directly as an index -- it is -1 (0 for Pos) when the item is absent; store it and test it first.
* [`indexof-skips-first`](indexof-skips-first.md) - IndexOf of a list compared with > 0: the first entry has the index 0 and counts as not found
* [`infinite-loop-no-exit`](infinite-loop-no-exit.md) - Loop with a constant-true condition has no Exit/Break/raise -- it can never terminate
* [`inherited-called-twice`](inherited-called-twice.md) - The same inherited routine is called twice as a statement on one path of a method
* [`inherited-form-handler-without-inherited`](inherited-form-handler-without-inherited.md) - An inherited form re-declares an event handler of its ancestor form under the same name without calling inherited -- the ancestor's handler no longer runs
* [`inherited-order`](inherited-order.md) - Destructor calls inherited before freeing its members
* [`inherited-without-ancestor`](inherited-without-ancestor.md) - inherited in a method no ancestor declares
* [`inherited-wrong-method`](inherited-wrong-method.md) - Override calls inherited of a different method
* [`inline-declaration-captured-by-anonymous`](inline-declaration-captured-by-anonymous.md) - An inline var declared directly in a loop body and named inside a later anonymous method of that body that outlives the iteration (assigned, added to a collection, passed to a constructor, TThread.Queue / CreateAnonymousThread, TTask.Run or an \*Async routine): all closures share the one variable (verified on Delphi 13). A callback the callee runs at once is not reported
* [`input-text-not-checked`](input-text-not-checked.md) - StrToInt, StrToFloat or StrToDate on the text of an input control without a check: a typing mistake raises an exception; lint-all only
* [`integer-division-to-float`](integer-division-to-float.md) - Integer `div` assigned to a floating-point variable -- the fraction is lost before the assignment; use `/` if a real quotient was meant.
* [`interface-object-mixing-across-routines`](interface-object-mixing-across-routines.md) - An instance of a reference-counted class (descends from TInterfacedObject) freed through an object reference while an interface reference still counts it, with the free or the interface reference in another routine (a callee stores it in an interface field, takes it as an interface parameter, or frees it): the later \_Release touches freed memory (CWE-416). Reads the 1.69 alias facts; needs --db
* [`invalid-regex-literal`](invalid-regex-literal.md) - Regular-expression literal does not compile -- the call will raise at run time
* [`io-in-frequent-ui-event`](io-in-frequent-ui-event.md) - A paint, typing, timer or row event of a form reaches a file, the database or the network: the window stands still each time; lint-all only
* [`item-index-not-checked`](item-index-not-checked.md) - Items\[ItemIndex] in an event without a look at -1: an exception when nothing is selected; lint-all only
* [`key-state-tested-wrongly`](key-state-tested-wrongly.md) - GetKeyState or GetAsyncKeyState compared with 0 or 1: only the sign says that the key is down, the lowest bit is something else
* [`large-magic-number`](large-magic-number.md) - Integer literal -- consider naming the constant
* [`length-zero-compare`](length-zero-compare.md) - Length(s) compared to 0 -- use s = '' / s \<> ''
* [`local-time-as-instant`](local-time-as-instant.md) - The local clock (Now) used as a point in time: stored in a dataset, parameter or ini file, sent in JSON, written as UTC by DateToISO8601 / DateTimeToUnix, or used for an elapsed time or a deadline across methods -- one local hour repeats when daylight saving ends. Needs --db. Use a UTC clock, or TStopwatch for a duration; the config key accepted\_time\_source names the time functions the project accepts
* [`lock-empty-region`](lock-empty-region.md) - A lock is taken and given back at once, with nothing in between. A destructor and a pair with a comment between the calls are not reported. Needs --db
* [`lock-held-over-io`](lock-held-over-io.md) - A file, a database or the network is used while a lock is held that another routine takes for work in memory: that routine waits for it; lint-all only
* [`lock-on-shared-object`](lock-on-shared-object.md) - Monitor taken on Self of a class other units can see: any caller holding the instance can take the same lock
* [`lock-on-unsuitable-object`](lock-on-unsuitable-object.md) - A lock is taken on a string, a class reference, the global Application or Screen, or on an object that only this call of the routine can see. Needs --db
* [`lock-order-inversion`](lock-order-inversion.md) - Two locks are taken in opposite order in two places (directly or through a call) -- two threads can deadlock
* [`lock-record-copied`](lock-record-copied.md) - A lock that is a record (TRTLCriticalSection, TSpinLock, TLightweightMREW, Spring Lock / ReadWriteLock) is assigned to another variable or passed by value: the copy protects nothing. Needs --db
* [`lock-release-kind-mismatch`](lock-release-kind-mismatch.md) - A read lock is given back with the write release of the same read-write lock, or a write lock with the read release. Needs --db
* [`lock-taken-twice`](lock-taken-twice.md) - A TSpinLock or TLightweightMREW is taken again by the routine that holds it, directly or in a method of the same class it calls: the lock is not re-entrant and the thread waits for itself (CWE-764). Needs --db
* [`loop-condition-invariant`](loop-condition-invariant.md) - Loop condition never changes inside the body -- the loop cannot end or never runs again
* [`loop-executes-at-most-once`](loop-executes-at-most-once.md) - Loop body starts with Exit/Break/raise -- runs at most once
* [`loop-index-exceeds-static-array`](loop-index-exceeds-static-array.md) - A for loop whose constant bound runs past the declared bounds of a static array it indexes with the bare counter (X\[I])
* [`loop-off-by-one`](loop-off-by-one.md) - For-loop bound runs one past the last valid index (High/Length/Count used as an upper index, or counting down from the count).
* [`loop-var-too-narrow`](loop-var-too-narrow.md) - For-loop counter is a small ordinal (Byte / Word / SmallInt ...) but the bound is a runtime count: the counter overflows once the collection is larger than its range (CWE-197). Declare it Integer.
* [`lossy-cast`](lossy-cast.md) - Ansi-narrowing cast of a Unicode string -- characters outside the code page are lost (W1057)
* [`main-thread-deadlock`](main-thread-deadlock.md) - The main thread waits for a lock or a thread, and the worker that keeps it calls Synchronize or SendMessage first -- both wait for ever
* [`managed-type-raw-memory`](managed-type-raw-memory.md) - FillChar, Move or GetMem on a managed type
* [`manual-rounding`](manual-rounding.md) - Trunc(X + 0.5) misrounds negative values and is not Round (which rounds half to even): use Round, or SimpleRoundTo / RoundTo when half-up is intended.
* [`math-argument-out-of-domain`](math-argument-out-of-domain.md) - Sqrt, Ln, Log10, ArcSin and similar with a constant argument the function is not defined for, also through a local that always holds it
* [`math-single-overload`](math-single-overload.md) - Power on all-Single variable arguments binds the Single overload; the result feeds a Double / Extended variable
* [`member-hides-ancestor-member`](member-hides-ancestor-member.md) - Field, variable, constant, method or property hides a member of the same name of an ancestor or of the class a helper extends
* [`memory-op-count-exceeds-buffer`](memory-op-count-exceeds-buffer.md) - Move / CopyMemory / MoveMemory / FillChar with a byte count (a literal or SizeOf of a larger variable) larger than the destination buffer. Only variables of known size are judged: scalars and arrays with literal bounds
* [`message-handler-without-inherited`](message-handler-without-inherited.md) - Message handler without inherited or default handler
* [`min-max-constant-result`](min-max-constant-result.md) - Nested Min / Max with swapped bounds: the result is always the outer bound
* [`misleading-indentation`](misleading-indentation.md) - Statement is indented as if it were controlled by the preceding if/while/for but is not -- likely a missing begin/end
* [`missing-inherited-call`](missing-inherited-call.md) - Component hook override without inherited
* [`missing-inherited-ctor`](missing-inherited-ctor.md) - Constructor without an inherited call
* [`missing-inherited-dtor`](missing-inherited-dtor.md) - Destructor without an inherited call
* [`mixed-and-or-without-brackets`](mixed-and-or-without-brackets.md) - and and or in one condition without brackets around the and: A or B and C means A or (B and C)
* [`modal-form-not-freed`](modal-form-not-freed.md) - A dialog is created with an owner, shown and not freed: every call leaves one more in memory; lint-all only
* [`modal-result-ignored`](modal-result-ignored.md) - A dialog has OK and Cancel, and no code looks which one was pressed; lint-all only
* [`modal-window-in-synchronize`](modal-window-in-synchronize.md) - Code given to TThread.Synchronize or TThread.Queue opens a window that waits for the user, directly or through calls: other waiting calls and their threads stand still; lint-all only
* [`money-as-float`](money-as-float.md) - Money amount held as floating point
* [`move-one-element-too-many`](move-one-element-too-many.md) - Move closes the gap of a deleted entry with Count - I instead of Count - I - 1 entries: the last one is read from beyond the end
* [`multiple-loop-jumps`](multiple-loop-jumps.md) - A loop with more than one Break or Continue (Sonar S135)
* [`mutable-dictionary-key`](mutable-dictionary-key.md) - Dictionary key whose GetHashCode reads a field that can change after the key was added

## bug patterns, N-R

* [`nan-comparison`](nan-comparison.md) - A comparison with NaN, whose answer is always the same; use IsNan
* [`nested-comment-marker`](nested-comment-marker.md) - Block comment was not closed before the next one of its kind: the code between is commented out
* [`nil-check-after-dereference`](nil-check-after-dereference.md) - Reference is dereferenced and only afterwards tested against nil -- either the use is too early or the check is redundant
* [`nil-check-wrong-variable`](nil-check-wrong-variable.md) - Nil test after a lookup reads another variable than the one that was assigned
* [`nil-comparison`](nil-comparison.md) - Prefer Assigned(X) over 'X = nil' / 'X \<> nil' -- clearer, and correct for method-pointer references.
* [`nil-returning-call-dereferenced`](nil-returning-call-dereferenced.md) - Member access on the result of a Find\* routine that returns nil when nothing is found -- store the result and test it first.
* [`nil-test-does-not-leave`](nil-test-does-not-leave.md) - Reference tested for nil, the branch does not leave, and it is dereferenced after
* [`nil-then-used`](nil-then-used.md) - Reference used where it is nil on every path: after X:= nil, in the then branch of X = nil
* [`non-ascii-literal-in-ansi-file`](non-ascii-literal-in-ansi-file.md) - A string literal with a character outside ASCII in a file without a byte order mark: its value depends on the code page of the computer that compiles
* [`noreturn-contract`](noreturn-contract.md) - Code after a call to a noreturn routine, or a routine that never returns and is not declared noreturn
* [`not-comparison-precedence`](not-comparison-precedence.md) - 'not A = B' parses as '(not A) = B' -- likely a bug; write 'not (A = B)'.
* [`not-implemented-stub`](not-implemented-stub.md) - A routine whose whole body raises "not implemented" (the message says so, or the class is ENotImplemented): every call fails at run time. Virtual methods, "not supported" messages and a raise in one branch of a longer body are not reported
* [`not-in-precedence`](not-in-precedence.md) - 'not X in S' parses as '(not X) in S' -- almost certainly a bug; write 'not (X in S)'.
* [`null-compare`](null-compare.md) - Variant compared with Null using = or \<> instead of VarIsNull
* [`off-by-one-count`](off-by-one-count.md) - 'for I := 0 to X.Count/Length(X)' runs one past the end -- use 'to X.Count - 1' (or 'to High(X)').
* [`onchange-assigns-own-control`](onchange-assigns-own-control.md) - A change handler (OnChange, Properties.OnChange, OnClick of a check box) assigns the control that raised it without a compare-first test or a re-entry guard
* [`operand-applied-twice`](operand-applied-twice.md) - The updated variable is added to itself again: Total:= Total + X + Total
* [`overflow-before-widening`](overflow-before-widening.md) - Integer product computed in 32 bits and widened afterwards -- it can overflow before the assignment; cast an operand first (Int64(A) \* B) (CWE-190).
* [`overflow-test-after-arithmetic`](overflow-test-after-arithmetic.md) - An overflow test on the result of the arithmetic (`A + B \< A`): it never fires when the sum is wider than the operands, and with overflow checks on the sum raises first
* [`override-reads-field-set-later`](override-reads-field-set-later.md) - A base constructor calls an override that reads a field its own constructor sets later, behind inherited; lint-all only
* [`owning-record-copied`](owning-record-copied.md) - Record that frees a resource is copied with := -- both copies free the same resource
* [`parallel-for-shared-write`](parallel-for-shared-write.md) - Parallel loop or task-in-loop body writes a variable declared outside it without a lock -- the iterations race
* [`parser-error`](parser-error.md) - Syntax error: parser failed to recognize this construct
* [`path-concat-without-delimiter`](path-concat-without-delimiter.md) - A folder name without trailing path delimiter is joined to a file or folder name with +, giving a name with the delimiter missing (Dir + 'file.txt' reads 'Dirfile.txt'). Use TPath.Combine(Dir, Name) or IncludeTrailingPathDelimiter(Dir) + Name.
* [`pchar-address-compare`](pchar-address-compare.md) - PChar(A) = PChar(B) compares addresses, not texts
* [`pchar-of-temporary`](pchar-of-temporary.md) - PChar of a temporary string is stored or posted
* [`pos-arguments-swapped`](pos-arguments-swapped.md) - The searched-for part comes FIRST in Pos/PosEx/StartsStr/EndsStr and relatives; here a string literal is passed as the text to search, so the arguments look swapped (the call is only true when both are equal). Write Pos('literal', Variable).
* [`pp-unresolved-if`](pp-unresolved-if.md) - $IF names a constant the index cannot resolve -- the directive was taken as False, so the wrong branch (and include) may be indexed
* [`processmessages-in-handler`](processmessages-in-handler.md) - Application.ProcessMessages directly in an event handler
* [`processmessages-in-loop`](processmessages-in-loop.md) - Application.ProcessMessages inside a loop lets other handlers (including this one) run mid-loop; move the work to a thread or use a timer, or guard against re-entry.
* [`property-reads-other-field`](property-reads-other-field.md) - Property reads one field and writes another one that belongs to a different property
* [`property-references-itself`](property-references-itself.md) - A property's read/write accessor is the property itself -- infinite recursion
* [`queue-nil-in-package`](queue-nil-in-package.md) - TThread.Queue(nil, ...) in a package unit
* [`raise-bare-exception`](raise-bare-exception.md) - Raising the root Exception class -- raise a specific subclass so callers can handle it selectively.
* [`raise-in-destructor`](raise-in-destructor.md) - raise inside a destructor -- an exception during cleanup aborts the rest of the teardown and leaks
* [`raise-in-except-without-inner`](raise-in-except-without-inner.md) - raise of a new exception built from E.Message / E.ClassName inside an except handler without passing E as the inner exception (use Exception.RaiseOuterException)
* [`raise-in-finally`](raise-in-finally.md) - raise inside a finally block masks the in-flight exception
* [`raise-in-hash-or-tostring`](raise-in-hash-or-tostring.md) - A raise that can escape an overridden Equals, GetHashCode or ToString (not inside the try part of a try..except, not in a nested routine or anonymous method)
* [`random-constant-range`](random-constant-range.md) - Random(0), Random(1) or RandomRange over one value: the result is always the same
* [`randomize-in-loop`](randomize-in-loop.md) - Randomize inside a loop
* [`raw-record-write`](raw-record-write.md) - Record with alignment holes or pointers written to a file, stream or pipe as raw bytes
* [`record-key-compared-as-bytes`](record-key-compared-as-bytes.md) - Dictionary with a record key and no comparer: strings and alignment holes are compared as bytes
* [`recursive-delete-of-root-folder`](recursive-delete-of-root-folder.md) - TDirectory.Delete(.., True) or DelTree on a shared root folder itself: the temp, home or documents folder, the current folder, the folder of the program, a drive root or a Windows folder (CWE-73). Reported only when the argument is such a folder, directly or through a local variable assigned once
* [`regex-class-suspicious-range`](regex-class-suspicious-range.md) - Regular-expression character-class range spans characters of different kinds (\[A-z], \[a-Z], \[+-.]) -- it silently matches punctuation too
* [`registry-read-needs-admin`](registry-read-needs-admin.md) - A key of HKEY\_LOCAL\_MACHINE or HKEY\_CLASSES\_ROOT is opened for writing and only read: without administrator rights OpenKey fails
* [`repeated-else-if-condition`](repeated-else-if-condition.md) - The same condition repeats in an if/else-if chain -- the later branch is unreachable
* [`repeated-word`](repeated-word.md) - A small word written twice in a row in a comment or a text: the the
* [`replace-without-effect`](replace-without-effect.md) - Replacement with an empty pattern, or of a text by itself: the result is the input
* [`reraise-loses-stack`](reraise-loses-stack.md) - 'raise E;' resets the stack trace -- use a bare 'raise;' to re-raise and preserve the original origin.
* [`reserved-word-identifier`](reserved-word-identifier.md) - Reserved word used as a variable, field, parameter, constant or type name (dcc E2029)
* [`rtl-result-discarded`](rtl-result-discarded.md) - Result of an RTL function, or of a library function proven to do nothing else, is dropped: Trim(S); IncDay(D); S.Replace(..);

## bug patterns, S-Z

* [`same-call-twice-in-a-row`](same-call-twice-in-a-row.md) - The same call with the same arguments stands twice in a row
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
* [`source-utf8-without-bom`](source-utf8-without-bom.md) - UTF-8 text in a unit without a byte order mark: dcc reads it in the ANSI code page and string literals compile garbled
* [`sql-add-without-clear`](sql-add-without-clear.md) - SQL.Add on a query whose SQL is not cleared before the first Add of the routine, followed by Open / ExecSQL / Execute / Prepare: the text is appended to the previous statement. Not reported for a parameter, a freshly created local or inside a with block
* [`sql-cursor-not-closed`](sql-cursor-not-closed.md) - Firebird cursor that is opened and never closed
* [`sql-date-primary-key`](sql-date-primary-key.md) - SQL primary key is a date or a time
* [`sql-foreign-key-missing`](sql-foreign-key-missing.md) - SQL column is named after the key of another table and has no foreign key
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
* [`start-value-lost-in-trygetvalue`](start-value-lost-in-trygetvalue.md) - V:= 1; Map.TryGetValue(Key, V); -- a missing key writes Default(T), the start value is lost
* [`stat-gated-destructive`](stat-gated-destructive.md) - Destructive act gated on a file-existence check (a failed stat answers False)
* [`stream-position-not-reset`](stream-position-not-reset.md) - A local memory stream is written and then read (LoadFromStream, Read\*, CopyFrom) with no Position := 0, Seek or Clear between: the read starts at the end
* [`stream-read-result-ignored`](stream-read-result-ignored.md) - TStream.Read/Write result ignored -- a short transfer goes unnoticed; check the returned count or use ReadBuffer/WriteBuffer.
* [`string-equality-comparison`](string-equality-comparison.md) - String compared with = -- consider SameText/SameStr semantics
* [`string-index-base`](string-index-base.md) - String positions are 1-based: Delete with index 0 deletes nothing, and Pos never returns -1 (it returns 0 for not found), so a comparison with -1 is always the same answer. Use 1 as the first index and compare Pos with 0.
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
* [`thread-writes-global-unlocked`](thread-writes-global-unlocked.md) - A unit-level variable written (G := .., SetLength, Include, ..) in Execute of a class the index proves descends from TThread, or in a routine of the same unit Execute reaches (plain, Self and inherited calls, objects of the unit, overrides, nested routines), with no lock on the path: the threads race on it (CWE-362). Inc / Dec / G := G + e are thread-unsafe-increment; anonymous-method (Synchronize / Queue) bodies are not followed. Needs --db
* [`threadvar-managed`](threadvar-managed.md) - threadvar of a managed type is never finalized
* [`transaction-without-rollback`](transaction-without-rollback.md) - Transaction is started and committed but never rolled back
* [`try-except-swallowed`](try-except-swallowed.md) - try..except swallows the exception (no raise/log)
* [`ui-access-in-thread`](ui-access-in-thread.md) - UI access (.Caption :=, .SetFocus, Application.ProcessMessages, ...) in thread code named in the same file: Execute of a class whose ancestry in that file reaches a \*thread\* name, or a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future or TParallel.For; never needs an index
* [`ui-call-in-console-or-service`](ui-call-in-console-or-service.md) - Dialog call proven reachable from a console program's main block or a Windows service method
* [`ui-call-reachable-in-console-or-service`](ui-call-reachable-in-console-or-service.md) - Dialog reachable from a console program or a Windows service through other units (index walk: interface / virtual dispatch, any depth, initialization sections)
* [`ui-handler-reaches-blocking-wait`](ui-handler-reaches-blocking-wait.md) - An event of a form reaches Sleep, WaitFor or a similar wait through other routines -- the window stands still
* [`unbalanced-begin-end`](unbalanced-begin-end.md) - Unbalanced begin/end
* [`unchecked-conversion`](unchecked-conversion.md) - User input (a control's Text, a grid cell, ParamStr) is converted straight away: invalid text raises EConvertError. Use TryStrToInt/StrToIntDef (TryStrToFloat, TryStrToDate ...) or wrap the conversion in a try..except that tells the user what is wrong.
* [`unconditional-recursion`](unconditional-recursion.md) - Routine calls itself on every path -- it recurses until the stack overflows
* [`unrelated-class-cast`](unrelated-class-cast.md) - Hard cast between two classes neither of which descends from the other
* [`unsafe-typecast-without-is`](unsafe-typecast-without-is.md) - Hard cast TFoo(x) of an object reference with no guarding 'x is TFoo'; with a 1.44 index (ref\_types) also T(a.b) and T(F(x)), and only when the index and the library prove both ends are classes and the cast narrows (no record casts, no upcasts)
* [`unsigned-compare-always-true`](unsigned-compare-always-true.md) - Unsigned value compared with 0 or with its own type maximum (>= 0 / \<= 255 on a Byte are always true, \< 0 / > 255 always false) -- the test can never decide anything; check for a signed/unsigned mix-up.
* [`unsigned-loop-wraps-at-zero`](unsigned-loop-wraps-at-zero.md) - A for loop with an unsigned counter that ends at X - 1: for X = 0 it runs through the whole range of the type
* [`uppercase-compare-always-false`](uppercase-compare-always-false.md) - UpperCase/LowerCase(...) compared to a literal in the opposite case -- the two can NEVER be equal, so '=' is always False and '\<>' always True. Correct the literal's case to match the conversion (or use SameText if a case-insensitive match was intended).
* [`uppercase-compare`](uppercase-compare.md) - UpperCase/LowerCase(...) compared to a string literal allocates a new string on every evaluation -- SameText compares in place and is clearer. (The literal's case agrees with the conversion here, so the comparison is correct; a literal in the OPPOSITE case is reported separately as uppercase-compare-always-false.)
* [`user-input-inside-transaction`](user-input-inside-transaction.md) - Application.ProcessMessages or a dialog lets the user click while a database transaction is open, directly or through calls
* [`variant-record-punning`](variant-record-punning.md) - A field of a variant record read through the variable, field or Self that last wrote ANOTHER branch of the same variant part (on some path of the routine): the branches share storage, so the read reinterprets the bytes written -- type punning; needs the index (variant\_path, 1.63)
* [`virtual-method-in-constructor`](virtual-method-in-constructor.md) - Virtual/dynamic method called from a constructor
* [`wait-while-holding-lock`](wait-while-holding-lock.md) - Blocking call (Synchronize, WaitFor, Sleep, SendMessage, dialog) while a lock is held -- risk of deadlock
* [`waitfor-synchronize-deadlock`](waitfor-synchronize-deadlock.md) - A wait for a thread that calls Synchronize where nothing serves it: WaitForSingleObject on the main thread, or WaitFor in a worker that holds a lock the main thread waits for; lint-all only
* [`warnings-off-not-restored`](warnings-off-not-restored.md) - Warnings switched off and never switched back on in the file
* [`with-hides-outer-symbol`](with-hides-outer-symbol.md) - A bare name inside a with body binds to the with-target while an outer scope declares the same name -- the compiler never warns
* [`with-takes-newer-member`](with-takes-newer-member.md) - Inside with a name means a member that TRect, TPoint or TSize has since Delphi XE2 (Width, Height, Size, Location), and an outer scope declares the same name: older code meant that one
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
* [`inline-on-large-routine`](inline-on-large-routine.md) - inline on a long or try-containing routine -- the compiler will not inline it or code bloat outweighs the gain
* [`large-stack-local`](large-stack-local.md) - Local variable is very large -- it can overflow the thread stack; allocate it on the heap
* [`method-too-long`](method-too-long.md) - Routine body is too long
* [`missing-begin-update`](missing-begin-update.md) - Items are added to a visual list in a loop without BeginUpdate; wrap the loop in BeginUpdate / try..finally EndUpdate to avoid a repaint per item.
* [`nested-try-depth`](nested-try-depth.md) - A try statement nested more than three deep inside other try statements: the 4th level reports (deeper ones do not repeat). Move the inner levels into their own routines
* [`nested-try-except`](nested-try-except.md) - try..except nested directly in the try body or the except handler of another try..except (Sonar S1141) -- move the inner one into its own routine so each routine handles one failure path. OFF by default: mostly style.
* [`routine-nesting-depth`](routine-nesting-depth.md) - A routine nested inside more than max\_depth (2) routines, or a routine that directly nests more than max\_nested (6) routines. Anonymous methods and forward declarations are not counted. Move the helpers out
* [`setlength-in-loop`](setlength-in-loop.md) - SetLength(A, Length(A) + 1) in a loop reallocates and copies the array on every iteration; size it once up front or grow it in larger steps.
* [`too-many-exit-points`](too-many-exit-points.md) - Routine has too many Exit statements
* [`too-many-locals`](too-many-locals.md) - Routine has too many local variables
* [`too-many-parameters`](too-many-parameters.md) - Routine has too many parameters
* [`unit-too-large`](unit-too-large.md) - Unit exceeds N source lines

## concurrency

* [`com-in-thread-without-coinitialize`](com-in-thread-without-coinitialize.md) - Code that runs on a worker thread (Execute of a TThread descendant, an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db
* [`monitor-wait-not-in-loop`](monitor-wait-not-in-loop.md) - TMonitor.Wait or a TConditionVariableCS / TConditionVariableMutex WaitFor with no while / repeat around it: a spurious or timed-out wake-up goes on as if the condition held
* [`object-freed-while-task-runs`](object-freed-while-task-runs.md) - A local object used by the code of a TTask or an anonymous thread is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db
* [`shared-database-component-in-thread`](shared-database-component-in-thread.md) - Code that runs on a worker thread uses a connection or dataset (TCustomConnection, TDataSet descendant) of a data module or form reached through a unit-level variable, with no lock: a connection and its datasets serve one thread at a time (CWE-362). Reading Params or ConnectionDefName to open an own connection is not reported. A thread that is the only user of the module is safe, which the code cannot show. Needs --db
* [`task-synchronize-deadlock`](task-synchronize-deadlock.md) - A form or frame method waits (TParallel.For, Wait, Value, TTask.WaitForAll / WaitForAny without a time limit) for a task whose code calls TThread.Synchronize: the main thread cannot run the call it waits for (CWE-833). Silent when the project sets a pool Interactive. Needs --db
* [`thread-execute-called-directly`](thread-execute-called-directly.md) - Execute of a TThread descendant is called like a plain method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: inherited Execute and a call through Self. Needs --db
* [`thread-not-waited-for`](thread-not-waited-for.md) - A thread is started and nobody waits for it before the program ends: it can use what is freed already, or begin after the memory manager is gone
* [`thread-resume-suspend`](thread-resume-suspend.md) - TThread.Resume / Suspend are deprecated since Delphi 2010: a suspended thread keeps its locks. Start the thread with Start and let it wait on a TEvent.
* [`threadvar-set-in-initialization`](threadvar-set-in-initialization.md) - A threadvar is assigned only in the initialization section and read by a routine of the unit: initialization runs on the main thread, so every other thread reads the default (CWE-665). Needs --db
* [`waitfor-result-ignored`](waitfor-result-ignored.md) - The TWaitResult of WaitFor(\<timeout>) is discarded: a timeout or an abandoned wait goes unnoticed (CWE-252). Test the result (= wrSignaled).

## data flow

* [`constant-return`](constant-return.md) - Function whose every assignment to Result is the same literal
* [`dead-store-before-out-arg`](dead-store-before-out-arg.md) - Value overwritten by an out argument before it is read; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method
* [`double-free`](double-free.md) - Object freed twice on a path with no reassignment between (double free)
* [`function-result-not-set`](function-result-not-set.md) - Function Result not assigned on every path
* [`local-only-out-arg`](local-only-out-arg.md) - Local that only receives out arguments and is read nowhere; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method
* [`loop-var-after-loop`](loop-var-after-loop.md) - Loop variable used after the loop
* [`managed-result-read-first`](managed-result-read-first.md) - Result of a string, dynamic array, interface or Variant function read before it is set
* [`maybe-object-leak`](maybe-object-leak.md) - Created object may leak: some path does not free it or hand it over
* [`maybe-used-before-assignment`](maybe-used-before-assignment.md) - Variable may be used before assignment: some path to the use assigns it and another does not
* [`not-assigned-interface`](not-assigned-interface.md) - Interface variable dereferenced before assignment (nil interface call)
* [`object-leak`](object-leak.md) - Created object is lost: no path frees it, stores it or hands it over
* [`out-param-not-set`](out-param-not-set.md) - out parameter not assigned on every path
* [`overwrite-before-read`](overwrite-before-read.md) - Value overwritten before it is read
* [`result-record-field-not-set`](result-record-field-not-set.md) - A function returns a record with a number, Boolean, enumeration, pointer or object field it did not set, and code of the project reads that field; lint-all only
* [`used-before-assignment`](used-before-assignment.md) - Variable used before assignment: no path to the use assigns it; with an index (ref\_types) also a local passed by value or const to a method before it is assigned (1.52 EX1: folded in from by-value-arg-before-assignment); param case-else-assumed-exhaustive (1 = a case without else is assumed to match; default 0)
* [`write-only-local`](write-only-local.md) - Local assigned but never read

## dead code

* [`boolean-comparison-true`](boolean-comparison-true.md) - Redundant comparison with boolean literal (use the expression directly)
* [`boolean-result-returned-directly`](boolean-result-returned-directly.md) - Redundant if/else assigning True/False to Result. Write 'Result := \<cond>' (or 'Result := not \<cond>') directly.
* [`case-same-branches`](case-same-branches.md) - Case branches have identical bodies -- merge the labels or the branches are a copy-paste error
* [`command-does-nothing`](command-does-nothing.md) - Button or menu item without a click event, Action, ModalResult or use in code: the user clicks and nothing happens
* [`commented-out-code`](commented-out-code.md) - Comment appears to be commented-out code (assignment, call, if or for); an example indented under the prose of its comment block and a comment in a DB-RAD generated routine are not reported
* [`dfm-component-unused`](dfm-component-unused.md) - Non-visual form-file component that no form-file property links, that binds no event, that no code names and that no string looks up (FindComponent); lint-all only
* [`function-result-ignored`](function-result-ignored.md) - Result of a same-unit function call is discarded
* [`function-result-never-used`](function-result-never-used.md) - No call of a function uses its result: a failure goes unseen, or the function is a procedure; lint-all only
* [`hanging-handler`](hanging-handler.md) - Event-handler-shaped method bound in no form file and assigned or called nowhere in code
* [`identical-then-else`](identical-then-else.md) - then and else branches are identical
* [`identity-op`](identity-op.md) - Identity operation (x+0, x-0, x\*1, x div 1, x shl 0 ...) has no effect or is a constant -- drop it or write the intended value.
* [`needless-exit`](needless-exit.md) - Exit as the last statement of a routine does nothing -- remove it
* [`nonminimal-bool`](nonminimal-bool.md) - Negated comparison can be written without not: use \<> for not (A = B), = for not (A \<> B), A not in S for not (A in S).
* [`override-only-inherited`](override-only-inherited.md) - Override that only calls inherited
* [`own-routine-without-caller`](own-routine-without-caller.md) - A routine in the interface section has no caller in this project
* [`redundant-as-tobject`](redundant-as-tobject.md) - Redundant 'as TObject' cast - every Delphi object is already a TObject
* [`redundant-cast`](redundant-cast.md) - Cast of a value to the type it already has (no-op); with a 1.44 index (ref\_types) also T(a.b), T(F(x)) and x as T, and the index overrules the per-file type map
* [`redundant-continue-exit`](redundant-continue-exit.md) - Continue or Exit as the last statement of a loop or routine does nothing -- remove it
* [`redundant-not-not`](redundant-not-not.md) - Double negation 'not not X' -- simplify to X.
* [`redundant-parentheses`](redundant-parentheses.md) - Redundant parentheses around a single term or nested parens
* [`referenced-never-set`](referenced-never-set.md) - Private field is read but never assigned
* [`unconnected-control`](unconnected-control.md) - Input control that has no event, no Action, no binding and no code reference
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

* [`comment-names-missing-member`](comment-names-missing-member.md) - A comment names Class.Member and the class has no such member (renamed, moved or removed)
* [`doc-cref-unresolved`](doc-cref-unresolved.md) - A cref in a doc comment names a type or member that is declared nowhere (renamed or removed)
* [`doc-drift`](doc-drift.md) - DocInsight comment has drifted from the code it documents (--fix repairs the mechanically-safe subset)
* [`doc-engine-refresh`](doc-engine-refresh.md) - Engine-written doc text (managed facts block or marked \<summary>) is behind the index -- run lint --fix or document --apply to refresh it
* [`doc-example-does-not-compile`](doc-example-does-not-compile.md) - An example in a doc comment that is marked checked="true" does not compile against the project
* [`doc-malformed-summary`](doc-malformed-summary.md) - Doc summary opens like a declaration (procedure Foo(...)) instead of a description
* [`doc-orphan-block`](doc-orphan-block.md) - Managed facts block is attached to no declaration -- a previous --apply stacked it above an existing block
* [`doc-param-no-description`](doc-param-no-description.md) - A \<param> tag is present but has no description -- the parameter's meaning is still undocumented
* [`doc-param-not-in-signature`](doc-param-not-in-signature.md) - A \<param> tag names a parameter the routine does not declare
* [`doc-placeholder`](doc-placeholder.md) - Doc summary is a template placeholder (Summary here ...), not a description
* [`missing-doc`](missing-doc.md) - Public declaration has no DocInsight doc-comment
* [`param-name-mismatch`](param-name-mismatch.md) - Implementation parameter named differently from the declaration it implements; Help Insight and \<param> doc comments show the declared name

## field repo

* [`repo-constraint-without-message`](repo-constraint-without-message.md) - UNIQUE, CHECK or foreign-key constraint without a DL\_ERROR\_MESSAGES row (the user sees the raw database error)
* [`repo-derived-field-editable`](repo-derived-field-editable.md) - Grid column bound to a calculated, lookup or aggregate repository field (FIELD\_KIND 2-5) that the user can edit
* [`repo-displayformat-drift`](repo-displayformat-drift.md) - DisplayFormat / EditFormat of a field or grid column differs from the field repository
* [`repo-enum-drift`](repo-enum-drift.md) - Delphi enum of an ISENUM repository field has other members than its DL\_ENUMVALUES rows
* [`repo-field-unused`](repo-field-unused.md) - Field repository field that no control, grid column, lookup, persistent field or code of the project uses
* [`repo-generator-drift`](repo-generator-drift.md) - UpdateOptions.GeneratorName of a dataset differs from the generator the field repository records
* [`repo-handler-drift`](repo-handler-drift.md) - The handler of a field event in a form is not the code the field repository stores for it
* [`repo-handler-orphan`](repo-handler-orphan.md) - Field repository handler body without its DFM event binding, or a DFM handler on a field whose repository body is empty
* [`repo-key-field-drift`](repo-key-field-drift.md) - UpdateOptions.KeyFields of a dataset differs from DL\_DATASETS\_INFO.KEY\_FIELD
* [`repo-lookup-dataset-missing`](repo-lookup-dataset-missing.md) - Field repository lookup row whose LOOKUP\_DATASET names a component that no form of the project declares
* [`repo-lookup-keyfields-drift`](repo-lookup-keyfields-drift.md) - Lookup field whose KeyFields / LookupKeyFields / LookupResultField differs from the field repository (SOURCEKEY / DESTKEY / DESTVALUE)
* [`repo-orm-unit-drift`](repo-orm-unit-drift.md) - A generated ORM unit does not have the properties the field repository generates today
* [`repo-visible-drift`](repo-visible-drift.md) - Visible of a field or grid column disagrees with the VISIBLE flag of the field repository
* [`schema-computed-column-written`](schema-computed-column-written.md) - An INSERT, an UPDATE or a field assignment that sets a COMPUTED BY column (field repository)
* [`schema-join-not-on-key`](schema-join-not-on-key.md) - SQL joins two tables on other columns than their foreign key, or on a part of it (field repository)
* [`schema-required-set-null`](schema-required-set-null.md) - Clear, Null or a NULL in SQL that reaches a NOT NULL column which the database does not fill (field repository)
* [`schema-search-without-index`](schema-search-without-index.md) - SQL searches a table by a column that no index of it starts with (field repository)
* [`schema-sensitive-field-exposed`](schema-sensitive-field-exposed.md) - The value of a field marked as sensitive goes into a log, a text file, a list or JSON (field repository)
* [`schema-value-not-in-check`](schema-value-not-in-check.md) - A literal or a combo box item that the CHECK or the value list of its column does not allow (field repository)

## firedac

* [`calc-field-read-before-calculated`](calc-field-read-before-calculated.md) - The OnCalcFields handler of a dataset reads a calculated field (FieldKind = fkCalculated in the .dfm) before it assigns it: the dataset cleared it, so the read sees Null
* [`dataset-field-unknown`](dataset-field-unknown.md) - FieldByName asks for a field that is not among the fields the form file gives the dataset; lint-all only
* [`dataset-open-without-close`](dataset-open-without-close.md) - Dataset opened without a matching Close in finally
* [`field-by-name-in-loop`](field-by-name-in-loop.md) - FieldByName called inside a loop -- cache the field
* [`firedac-open-execsql-mismatch`](firedac-open-execsql-mismatch.md) - Open vs ExecSQL does not match the SQL kind
* [`oncalcfields-sets-datafield`](oncalcfields-sets-datafield.md) - The OnCalcFields handler of a dataset assigns a persistent data field (no FieldKind in the .dfm): only calculated fields may be set there
* [`query-in-loop`](query-in-loop.md) - Query run once per loop iteration, directly or through a call
* [`sql-param-mismatch`](sql-param-mismatch.md) - ParamByName of a parameter the SQL does not have, or a SQL parameter that is never set

## metrics

* [`deep-inheritance`](deep-inheritance.md) - Class inheritance is too deep (DIT)
* [`fan-in`](fan-in.md) - Class is referenced by too many other classes (afferent coupling Ca)
* [`fan-out`](fan-out.md) - Class depends on too many other classes (efferent coupling Ce; aliases CBO)
* [`high-coupling`](high-coupling.md) - Class is coupled to too many other classes (CBO)
* [`high-response`](high-response.md) - Class response set is too large (RFC)
* [`instability`](instability.md) - Class instability (I=Ce/(Ca+Ce)) is high -- unstable: depends on many, few depend on it
* [`low-cohesion`](low-cohesion.md) - Class methods lack cohesion (LCOM4)
* [`too-many-children`](too-many-children.md) - Class has too many direct subclasses (NOC)

## modernize

* [`argument-equals-default`](argument-equals-default.md) - The last arguments of a call repeat the default values of their parameters
* [`comparison-plus-one`](comparison-plus-one.md) - X >= Y + 1 on whole numbers is X > Y
* [`exception-create-format`](exception-create-format.md) - E.Create(Format(..)) is E.CreateFmt(..)
* [`hand-kept-loop-counter`](hand-kept-loop-counter.md) - A counter raised by one on every pass of a for loop repeats the loop variable
* [`hand-written-rtl-loop`](hand-written-rtl-loop.md) - A loop that copies, clears, searches or repeats one element at a time where the RTL has one call
* [`ifthen-to-if-expression`](ifthen-to-if-expression.md) - Both branches assign the same target -- Delphi 13 allows X := if C then A else B in one statement.
* [`index-loop-to-for-in`](index-loop-to-for-in.md) - Index loop only reads Items\[I] -- a for..in loop is shorter and cannot go out of range
* [`is-not-operator`](is-not-operator.md) - not (X is T) can be written X is not T (Delphi 13) -- the negation then reads as part of the type test.
* [`legacy-initialization-section`](legacy-initialization-section.md) - A unit ending in begin .. end. uses the legacy form of the initialization section; write initialization instead (the same code runs).
* [`legacy-object-type`](legacy-object-type.md) - object is the legacy Turbo Pascal object type; use a class or a record.
* [`legacy-stack-queue`](legacy-stack-queue.md) - Non-generic stack or queue read through a cast
* [`legacy-tlist`](legacy-tlist.md) - Non-generic list read through a cast
* [`manual-min-max`](manual-min-max.md) - An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange
* [`unreadable-literal`](unreadable-literal.md) - Long numeric literal without digit separators -- write 1\_000\_000 (Delphi 11 and later) so the magnitude reads at a glance.

## naming

* [`confusable-identifier`](confusable-identifier.md) - Two declarations differ only by underscores
* [`const-casing`](const-casing.md) - Constant name casing
* [`ctor-dtor-name`](ctor-dtor-name.md) - A constructor of a class should be called Create\* and a destructor Destroy; other names break the Delphi convention and hide the ownership contract.
* [`field-name-prefix`](field-name-prefix.md) - Field name must carry the configured prefix
* [`hungarian-or-short-identifier`](hungarian-or-short-identifier.md) - Short or Hungarian-prefixed identifier
* [`identifier-case-mismatch`](identifier-case-mismatch.md) - A name is spelled in a different case from its declaration -- locals and parameters; with an index and the rule named (--rule, --enable) also every other name
* [`is-prefix-not-boolean`](is-prefix-not-boolean.md) - Routine named Is/Has/Can... does not return Boolean -- the name promises a yes/no answer.
* [`local-field-prefix`](local-field-prefix.md) - Local variable wears the field/param prefix
* [`local-var-casing`](local-var-casing.md) - Local variable name casing
* [`method-pascalcase`](method-pascalcase.md) - Method/routine name casing
* [`param-name-prefix`](param-name-prefix.md) - Parameter name must carry one of the accepted prefixes (default p, A); a field-prefixed (F) parameter is always reported; Value, Source and Owner are exempt (param\_exempt)
* [`property-accessor-name`](property-accessor-name.md) - Property accessor is not named F\<Prop> / Get\<Prop> / Set\<Prop> -- the convention makes accessors findable
* [`reserved-word-casing`](reserved-word-casing.md) - Reserved words must be lowercase
* [`type-name-prefix`](type-name-prefix.md) - Type name must carry the configured prefix
* [`type-name-suffix`](type-name-suffix.md) - Naming: an attribute class should end in Attribute (it is then written \[Name] in an attribute list); a class or record helper should end in Helper.
* [`unit-name-matches-file`](unit-name-matches-file.md) - Unit name must equal the file base name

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
* [`halt-in-library`](halt-in-library.md) - Halt/ExitProcess in a unit ends the whole process from code no caller can see -- raise an exception or return an error and let the main program decide.
* [`hardcoded-string`](hardcoded-string.md) - String literal with text for people in a statement: use a resourcestring
* [`inherited-bare`](inherited-bare.md) - Bare 'inherited' call - verify it invokes the intended ancestor method
* [`inline-body-after-call`](inline-body-after-call.md) - Body of an inline routine stands below a call of it in the same unit: that call is not expanded, and the compiler does not say so
* [`outputdebugstring`](outputdebugstring.md) - OutputDebugString -- debug output left in code; remove it or guard with {$IFDEF DEBUG}.
* [`report-memory-leaks-in-release`](report-memory-leaks-in-release.md) - ReportMemoryLeaksOnShutdown := True outside a positive DEBUG conditional ({$IFDEF DEBUG}, {$IFNDEF RELEASE}, {$IF DEFINED(DEBUG)}): the release build then shows the leak report to the customer. Guard it or assign DebugHook \<> 0
* [`shared-marker-legacy-shape`](shared-marker-legacy-shape.md) - Legacy two-slash dl:shared marker: the reader only honours the tag as the FIRST token of its own comment, so this unit reads as UNSHARED and adding a project silently drops the listed ones -- move the tag to the front: // dl:shared A, B // note
* [`todo-comment`](todo-comment.md) - Comment starts with an open-work marker (TODO, FIXME)
* [`undocumented-check-suppression`](undocumented-check-suppression.md) - Range/overflow checking is switched off with no explaining comment just above -- say why it is safe.
* [`warning-message-off-not-restored`](warning-message-off-not-restored.md) - One compiler message switched off ({$WARN X OFF}) between two routines or inside one and not switched back on: it stays off for the rest of the unit
* [`writeln-in-source`](writeln-in-source.md) - Direct WriteLn call -- consider a logger.

## platform

* [`asm-without-win64-variant`](asm-without-win64-variant.md) - asm block without a 64-bit variant
* [`component-fixed-pixels`](component-fixed-pixels.md) - Drawing call in a paint / resize routine uses a fixed pixel value -- too small above 96 dpi
* [`component-hardcoded-color`](component-hardcoded-color.md) - Paint routine uses a hard-coded colour -- ignores system colours and VCL styles
* [`control-fixed-bounds`](control-fixed-bounds.md) - Control bounds set to a fixed pixel value in code -- does not follow screen scaling
* [`default-encoding-io`](default-encoding-io.md) - TStrings-style LoadFromFile/SaveToFile with no explicit TEncoding -- defaults to the BOM, else ANSI/locale; the TFile text API and TStreamReader/Writer (UTF-8 by default), methods of other classes, a type-name receiver and an encoding passed as a call or variable are exempt
* [`deprecated-rtl-function`](deprecated-rtl-function.md) - Obsolete routine (RTL string helper) -- use TEncoding / a string() cast.
* [`font-is-optional-in-windows`](font-is-optional-in-windows.md) - A form or code names a font of an optional Windows feature (Meiryo, David, Arial Nova): a PC has it only for some languages
* [`font-needs-office`](font-needs-office.md) - A form or code names a font that comes with Office or is one of its cloud fonts (Aptos, Garamond, Century Gothic): on a PC without Office another font is shown
* [`font-needs-windows-11`](font-needs-windows-11.md) - A form or code names a font that is new in Windows 11 (Segoe UI Variable, Segoe Fluent Icons, Cascadia Code): on Windows 10 another font is shown and the layout changes
* [`font-not-from-windows`](font-not-from-windows.md) - A form or code names a font that is in no list of Windows 10, Windows 11 or Office fonts: another maker's font, an own one or a typing error
* [`gettickcount-wraparound`](gettickcount-wraparound.md) - GetTickCount starts again at zero after 49.7 days: two readings compared, a deadline computed by addition, a reading in a 64-bit variable, or a difference where overflow checks are on. Also elapsed time measured with Now
* [`inline-assembly`](inline-assembly.md) - Inline asm block -- not portable across compilers/platforms; prefer Pascal where possible.
* [`locale-sensitive-conversion`](locale-sensitive-conversion.md) - Locale-sensitive conversion without a TFormatSettings -- behaves differently per regional settings; pass an explicit TFormatSettings.
* [`nativeint-truncation`](nativeint-truncation.md) - NativeInt/pointer-sized value cast to a 32-bit integer type -- truncates on Win64
* [`pchar-arithmetic`](pchar-arithmetic.md) - Pointer arithmetic on PChar -- unsafe and platform-specific (pointer size differs Win32/Win64). Use PChar\[N] or string APIs.
* [`registry-hklm-write`](registry-hklm-write.md) - Registry write below HKEY\_LOCAL\_MACHINE
* [`sizeof-pointer-assumption`](sizeof-pointer-assumption.md) - SizeOf(Pointer) compared to a literal -- breaks on Win32 vs Win64. Guard with {$IFDEF WIN64} or compare to SizeOf of a platform-aware type.
* [`unsafe-string-api`](unsafe-string-api.md) - Unsafe PChar string routine -- no length bound. Use System.AnsiStrings or TStringHelper equivalents.
* [`win64-pointer-cast`](win64-pointer-cast.md) - Pointer cast to a 32-bit integer type -- unsafe on Win64
* [`writeln-in-gui-app`](writeln-in-gui-app.md) - Write / WriteLn in a program without a console

## policy

* [`contract-unit-declares-class`](contract-unit-declares-class.md) - Contract unit (Intf / Interfaces / Contracts) declares a class
* [`disallowed-dfm-property`](disallowed-dfm-property.md) - Form-file property forbidden by the project policy table (disallowed.dfm\_properties, or disallowed.names entries starting dfm:)
* [`disallowed-method`](disallowed-method.md) - Call to a method the project configuration disallows -- see the configured reason
* [`disallowed-name`](disallowed-name.md) - Use of an identifier the project configuration disallows -- see the configured reason
* [`disallowed-type`](disallowed-type.md) - Use of a type the project configuration disallows -- see the configured reason
* [`file-header`](file-header.md) - File does not start with the configured header (lint config key header, else drag-lint-header.txt)
* [`font-file-shipped`](font-file-shipped.md) - A font file is linked into the program ($R), loaded by it (AddFontResource) or installed by its setup script: a font that comes with Windows may not be redistributed, any other needs a licence that allows it
* [`source-non-ascii`](source-non-ascii.md) - Source byte that is not 7-bit ASCII (policy for ASCII-only code bases), one finding per line, and a byte order mark

## project wide

* [`ancestor-not-in-project`](ancestor-not-in-project.md) - A form / frame / data module inherits from a class declared in no unit of the project and not in the platform library -- the project compiles only where that unit happens to be on the search path; add the unit to the .dproj / .dpr
* [`argument-narrows`](argument-narrows.md) - A call passes a variable, field or function result of a wider integer type than the by-value parameter (Int64 to Integer): the compiler truncates silently; needs a 1.44 index (ref\_types)
* [`assert-with-side-effect`](assert-with-side-effect.md) - A routine with a PROVEN effect (writes a field, a global, a parameter or frees storage) is called inside Assert -- release builds compile Assert out, so the effect happens in Debug only
* [`circular-uses`](circular-uses.md) - Circular unit dependency (a uses-graph cycle among project units)
* [`cycle-edge-in-include`](cycle-edge-in-include.md) - A uses entry or a declaration that a uses cycle runs through is written in an include file -- drag-lint never edits an include, so `cycles --fix` cannot untangle it; write it in the .pas
* [`cycle-participant-unit`](cycle-participant-unit.md) - This unit is one of the units of a circular unit dependency -- the per-unit view of circular-uses, pointing at `cycles --plan`
* [`data-clump`](data-clump.md) - The same group of three or more parameters (name and type) travels together through three or more differently named routines -- the `metrics` repeated-parameter-group section as a rule; one finding per group at its first routine; group them in a record or class. OFF by default since 1.68 (contract-mandated signatures and thin forwarders are not carriers)
* [`datamodule-component-unused`](datamodule-component-unused.md) - A data component of a data module that no code reference names, no .dfm binds and no string literal spells
* [`datamodule-form-global`](datamodule-form-global.md) - A unit declaring a TDataModule descendant reaches another unit's global form variable -- the data layer now needs that form to exist
* [`datamodule-too-large`](datamodule-too-large.md) - A data module above the size limits: more than 25 datasets, more than 300 components or more than 60 units naming it -- one module every screen depends on
* [`datamodule-ui-unit-in-uses`](datamodule-ui-unit-in-uses.md) - A data module's unit lists a UI unit (Forms, Dialogs, controls) or a form unit of the project -- the data layer depends on the user interface
* [`dataset-shared-by-unrelated-forms`](dataset-shared-by-unrelated-forms.md) - A dataset of a data module used by 3 or more forms that do not open one another -- they share one cursor, filter and state
* [`dependent-project-not-recompiled`](dependent-project-not-recompiled.md) - A dl:shared unit was changed after another project that also compiles it last built -- that project still holds object code for the older text
* [`dfm-class-not-component`](dfm-class-not-component.md) - A .dfm object names a class that is no component or that does not exist -- the form fails to load
* [`dfm-event-handler-missing`](dfm-event-handler-missing.md) - A .dfm names an event handler that the form class and its ancestors do not declare -- the form fails to load
* [`dfm-invalid-property-value`](dfm-invalid-property-value.md) - A .dfm gives an enumeration, Boolean or set property a value that the property's type does not have -- the form fails to load
* [`dfm-property-not-declared`](dfm-property-not-declared.md) - A .dfm sets a property that the component's class and its ancestors do not declare, or declare without publishing it -- the form fails to load or silently drops the setting
* [`discarded-effect-free-result`](discarded-effect-free-result.md) - A proven effect-free value-returning routine is called in statement position and its result discarded -- the call does nothing
* [`duplicate-global-decl`](duplicate-global-decl.md) - The same name is declared at interface unit level in two or more units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on uses order; or a project global that ALSO exists in a library unit the declaring file uses (masking an RTL name -- almost always a naming error; no autofix, a refactoring tool knows which one you meant)
* [`effect-free-in-loop-invariant`](effect-free-in-loop-invariant.md) - A PROVEN effect-free call inside a loop whose arguments, and the state it reads, cannot change in that loop -- it can move before the loop
* [`enum-helper-separate-units`](enum-helper-separate-units.md) - Enum helper (record/class helper) is declared in a different unit than its target enum -- consider co-locating
* [`enum-ord-out-of-domain`](enum-ord-out-of-domain.md) - A FieldByName of an enumeration column (field repository ENUMTYPE) assigned a number that is no value of the enumeration, or Ord() of another enumeration
* [`enum-ordinal-persisted`](enum-ordinal-persisted.md) - An enum whose ordinal crosses a stream / pipe / dataset / registry boundary (an ordinal cast TEnum(x) or Ord(v) in a routine that also calls a sink from rules\\enum-persist-sinks.txt) has values with implicit ordinals -- inserting or reordering a value silently changes stored data; pin each value (= N)
* [`field-written-never-read`](field-written-never-read.md) - A private field (or any field of an implementation-section class) is assigned but nothing reads it -- the value is stored for nobody; equal fields of 5 or more classes are one finding with a count
* [`finalization-after-dependency`](finalization-after-dependency.md) - A finalization section reaches a global that a unit finalized earlier in the computed order tears down in its own finalization -- the read sees a freed object
* [`form-mark-without-form-file`](form-mark-without-form-file.md) - Program, package or .dproj marks a unit as the unit of a form, but there is no form file beside it
* [`form-no-ui-path`](form-no-ui-path.md) - A form of the program that no menu / click path from the main form reaches (forms-csv walker: unresolved). A form named in a class registry, factory or TFormClass array, looked up by name, declared in popupForms or shown from the .dpr is a possible caller and not reported; a form only a timer / action opens is not this rule. lint-all only
* [`form-unit-not-marked`](form-unit-not-marked.md) - Program lists the unit of a form, frame or data module without the name of the form ({OrderForm}) or, in the .dproj, without its Form element
* [`global-only-uses-edge`](global-only-uses-edge.md) - A global variable is the ONLY link from one unit to another -- relocating it (or injecting it, when it is interface-typed) deletes the uses edge
* [`global-set-in-initialization-never-freed`](global-set-in-initialization-never-freed.md) - A unit's initialization sets its own global to a new object and no source that names the variable frees it -- it lives to process exit and shows in every leak report
* [`god-class`](god-class.md) - Class has too many members/responsibilities
* [`heavy-initialization`](heavy-initialization.md) - An initialization section reaches the file system, the registry, the network, a database or a dialog -- it can fail or block before the application has an exception handler or a window
* [`ifdef-undefined-symbol`](ifdef-undefined-symbol.md) - IFDEF/IFNDEF/defined() tests a symbol no build of the project defines -- dead branch, usually a typo
* [`init-order-hazard`](init-order-hazard.md) - An initialization section reaches a global that a unit initializing later in the computed order sets in its own initialization -- works by accident in one uses order, reads an unset variable in another
* [`interface-holder-of-non-refcounted`](interface-holder-of-non-refcounted.md) - An interface variable is assigned a TComponent-like object: \_AddRef does nothing, so the holder keeps nothing alive and dangles once the owner frees the object; needs a 1.44 index (ref\_types)
* [`interface-name-used-only-here`](interface-name-used-only-here.md) - Routine or constant of the interface section that only the implementation of its own unit uses. Needs every program that compiles the unit in the index; silent for packages and libraries
* [`interface-reference-cycle`](interface-reference-cycle.md) - Interface reference cycle (ARC leak)
* [`is-always-true`](is-always-true.md) - x is T where the static type of x already descends from T: the test only asks whether x is nil; needs a 1.44 index (ref\_types)
* [`is-never-true`](is-never-true.md) - x is T that no object can answer yes to: two classes where neither descends from the other, or a sealed class against an interface it does not implement; the branch is dead. Proof only: both ancestries followed to the end; needs a 1.44 index (ref\_types), and a 1.46 parse for sealed
* [`layering-violation`](layering-violation.md) - Unit dependency crosses an architectural layer
* [`lookup-source-filtered`](lookup-source-filtered.md) - A lookup field (a field-repository row with a DESTTABLE) takes its values from a dataset that may not hold every row of the table -- it has parameters, a master link, Filtered = True, a WHERE or a filter set in code, or the code proof is in doubt. DL never picks such a holder itself; the owner names it (the field's LookupDataSet or LOOKUP\_DATASET) and accepts the warning with a dl:ok lookup-source-filtered review on the field declaration (repo lookup-source prints the marker). OFF by default; needs the project index and a field repository (fieldRepository setting)
* [`member-could-be-private`](member-could-be-private.md) - Public member is only referenced inside its own unit; it could be private
* [`nullable-read-as-value`](nullable-read-as-value.md) - A nullable column read through AsInteger / AsFloat / AsDateTime / AsBoolean with no IsNull check in the routine: NULL reads as 0, False or 1899-12-30 (field repository)
* [`opaque-to-analysis`](opaque-to-analysis.md) - A routine whose calls that do not provably leave the project are predominantly unresolvable -- impact analysis, call trees and dead-code detection are blind inside it. A fact about the limits of the index, not a defect; needs the library index
* [`override-changes-default-param`](override-changes-default-param.md) - An override, or the implementation of an interface method, declares another default value for a parameter -- the value a call passes then depends on the type of the variable
* [`param-type-mismatch`](param-type-mismatch.md) - A ParamByName accessor of another kind than the column the SQL binds the parameter to, or one that truncates the value it is given
* [`parameter-type-too-wide`](parameter-type-too-wide.md) - A class-typed parameter whose routine uses only members an ancestor of the declared type already declares, proved by the narrow-param plan (not virtual, overloaded, published or an interface method; every use is a member read or call or a nil test): it could be declared as that ancestor, so callers are not tied to the wider type. Reports exactly the fixes of narrow-param --all --plan; the refusals are not findings. Skips library code, overrides, interface methods, published / form-bound handlers and routines taken as a method pointer. ON since 1.52, with an autofix through the compile gate; one dl:ok on the routine line reviews it
* [`platform-divergent-define`](platform-divergent-define.md) - A conditional symbol tested by IFDEF/IFNDEF/defined() is defined for one platform (Win32/Win64) of a config and not the other -- the two builds compile different code
* [`property-getter-with-effect`](property-getter-with-effect.md) - A property's read accessor is a method with a PROVEN self-field or global write (lazy initialisers and memos exempt) -- reading a property should not change state
* [`query-name-with-effect`](query-name-with-effect.md) - A Get\*/Is\*/Has\*/Find\*/Can\*/Should\* function has a PROVEN escaping effect (writes a field, global state or frees storage) -- a question that also changes something
* [`quit-from-thread`](quit-from-thread.md) - Thread code (Execute of a TThread descendant, a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) calls PostQuitMessage, Application.Terminate, Halt or ExitProcess outside Synchronize/Queue: the call ends the process or posts WM\_QUIT from the wrong thread; a quit reached over a called routine is not followed; a thread class nothing constructs is labelled (class never constructed) and reported as a hint; needs a 1.44 index (ref\_types) and the library index
* [`read-never-assigned`](read-never-assigned.md) - A field or global variable is read but nothing in the project assigns or creates it -- every read sees 0 / nil / empty. Writes through a hard cast T(X).F, an out / var argument, SetLength / Inc, a property write accessor, with, @, an initialiser, absolute or an initialization section count; published, default-section (DFM-streamed) and record fields and typed constants are never reported
* [`repeated-string-literal`](repeated-string-literal.md) - The same string literal of 9 or more characters is typed at 5 or more sites
* [`repo-caption-drift`](repo-caption-drift.md) - A DisplayLabel or grid column Caption that differs from the field repository
* [`repo-grid-column-unknown-field`](repo-grid-column-unknown-field.md) - A live grid column bound to a field the field repository does not have for its table
* [`repo-persistent-field-unknown`](repo-persistent-field-unknown.md) - A persistent data field the field repository does not have for its table
* [`repo-required-not-honoured`](repo-required-not-honoured.md) - A NOT NULL repository column whose persistent field does not say Required = True
* [`repo-size-drift`](repo-size-drift.md) - A TStringField.Size or grid column MaxLength that differs from the repository CHAR\_LENGTH
* [`repo-update-table-drift`](repo-update-table-drift.md) - An UpdateTableName that differs from the table the field repository recorded for the dataset
* [`reset-misses-field`](reset-misses-field.md) - A parameterless Clear / Reset / Initialize sets most fields of its class to fixed values but leaves one out that other code changes -- the old value survives the reset
* [`rtti-unavailable`](rtti-unavailable.md) - A declaration loses classic or extended RTTI: an enum whose explicit ordinals are not contiguous from 0 (no type info, E2134) and a published property of such a type; a published property of a record type (TWriter skips it; info when DefineProperties streams it); $RTTI EXPLICIT without vcPublic / vcPublished, $M- / $TYPEINFO OFF over a published class, $WEAKLINKRTTI ON in a unit declaring components; a published section on a class without TPersistent ancestry or $M+. The message starts with the sub-kind
* [`schema-length-bound`](schema-length-bound.md) - Copy(x, i, N) assigned to a resolved column target, or .Size / .MaxLength := N on a resolved field, where N exceeds the column's char length in the field repository; or a DFM TStringField / TWideStringField whose Size (default 20) differs from it
* [`schema-maxlen-drift`](schema-maxlen-drift.md) - A \<TABLE>\_\<FIELD>\_MAXLEN constant differs from the column's char length in the field repository, or a string literal longer than the char length is assigned to a resolved column target (link-orm field / property, DFM persistent field, FieldByName on a dataset whose table the .dfm names)
* [`schema-precision-loss`](schema-precision-loss.md) - A field read that loses digits of the column: AsInteger on BIGINT or NUMERIC, AsFloat on DECFLOAT(34) (field repository)
* [`schema-required-not-set`](schema-required-not-set.md) - An INSERT that leaves out a NOT NULL column without default, trigger or sequence (field repository)
* [`schema-type-mismatch`](schema-type-mismatch.md) - A field accessor or persistent field class that clashes with the column type in the field repository
* [`schema-unknown-column`](schema-unknown-column.md) - A field, select item or INSERT column that the table does not have in the field repository
* [`sent-not-handled`](sent-not-handled.md) - A protocol command (enum value) the project sends through a transport unit (Pipes.\* / uPipe\* / uBroadcast\*) that the counterpart index never handles; lint-all with --counterpart-db \<index> only
* [`side-effect-in-short-circuit`](side-effect-in-short-circuit.md) - A routine with a PROVEN effect is called in the right operand of a Boolean and/or -- short-circuit evaluation skips it whenever the left operand decides the result
* [`speculative-generality`](speculative-generality.md) - An interface with exactly one implementor, or a class with exactly one direct descendant, counted inside this index -- the `metrics` single-heir section as a rule; one finding per base type; a heir outside the index is not seen. OFF by default
* [`ui-access-in-thread-transitive`](ui-access-in-thread-transitive.md) - A TThread.Execute reaches, through resolved calls not marshalled by Synchronize/Queue, a routine that touches the UI -- the call path is printed
* [`ui-access-in-thread-typed`](ui-access-in-thread-typed.md) - Thread code (Execute of any TThread descendant, a lambda or routine passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) reads, writes or calls a member of a receiver whose static type descends from TControl, TCustomForm, TFmxObject, or is TApplication/TScreen, directly or over resolved calls, outside Synchronize/Queue; needs a 1.44 index (ref\_types) and the library index; a thread class nothing constructs is labelled (class never constructed) and reported as a hint
* [`unit-not-in-dpr`](unit-not-in-dpr.md) - Unit in the compile closure (library / third-party roots excluded) but not listed in the .dpr / .dproj
* [`unit-not-in-library`](unit-not-in-library.md) - Third-party unit the project compiles via its search path is neither a project member nor in the library
* [`unit-used-by-no-unit`](unit-used-by-no-unit.md) - Unit is listed only by the program file and nothing reaches it (no uses, no reference, no self-registration)
* [`unused-enum-value`](unused-enum-value.md) - An enum value nothing in the project names, in an enum type with no implicit use (Low/High, Succ/Pred, casts, Ord, RTTI, a streamed property) -- one finding per value, the decision per type. A filler value named for its own ordinal (Dummy0 at 0) is exempt; one dl:ok on the TYPE line reviews every value
* [`unused-global`](unused-global.md) - A unit-level const, var or type, or an implementation-only free function / procedure (1.51), that no ref names. By default only the implementation section is judged (2.18): its names are unit-private, so the check is exact; the setting sections = all adds interface-section const/var/type that need no ref in ANY file. Name-keyed and conservative; ON by default; an interface symbol of a unit other projects list (dl:shared header or a manifest project whose index holds the unit) is reported only when none of them names it, and not at all when one of their indexes is missing or stale, or when a project with no index found in the repository lists the unit (1.68 NOISE-2)
* [`unused-private-member`](unused-private-member.md) - Private member is never referenced
* [`unused-public-symbol`](unused-public-symbol.md) - Public symbol is never referenced
* [`unused-unit-in-uses`](unused-unit-in-uses.md) - Unit in uses is never referenced
* [`upcast-then-downcast`](upcast-then-downcast.md) - TLeaf(TBase(x)) or (x as TBase) as TLeaf where x already is a TBase: the inner cast adds nothing and the outer one is unchecked narrowing; needs a 1.44 index (ref\_types)
* [`used-unit-not-resolvable`](used-unit-not-resolvable.md) - Used unit resolves to no known unit (project/library/alias)
* [`uses-global-census`](uses-global-census.md) - How many of a used unit's globals and consts this unit actually draws, against how many that unit declares -- acknowledge a travels-together pair with // dl:unit \<unit> accepted
* [`uses-movable-to-implementation`](uses-movable-to-implementation.md) - Interface uses entry is needed only by the implementation section -- move it to cut coupling and compile time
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
* [`free-then-nil-to-freeandnil`](free-then-nil-to-freeandnil.md) - X.Free followed by X := nil is FreeAndNil(X). Note: FreeAndNil sets X to nil BEFORE the destructor runs.
* [`local-string-set-empty-at-start`](local-string-set-empty-at-start.md) - A local string gets '' as the first action of its routine: it is empty already
* [`local-used-only-in-nested-routine`](local-used-only-in-nested-routine.md) - Local variable of a routine that only one of its nested routines uses: declare it there
* [`loop-control-flag`](loop-control-flag.md) - Loop exit driven by a boolean flag -- consider Break (not a fixpoint flag reset in the body, a flag set only in a nested loop, Result, or a flag read after the loop)
* [`magic-literal`](magic-literal.md) - Unexplained numeric literal -- extract a named constant
* [`manual-inrange`](manual-inrange.md) - Two-sided inclusive bounds check on one value -- System.Math.InRange(X, A, B) states the intent and evaluates X once.
* [`message-chain`](message-chain.md) - Message chain too long -- consider Hide Delegate
* [`method-could-be-static`](method-could-be-static.md) - Method never uses Self or any instance member (nested routines included) -- make it a class function or a free routine (not on an RTTI-attributed method such as a DUnitX \[Test])
* [`middle-man`](middle-man.md) - Class mostly delegates to one field -- Remove Middle Man (inline or expose the delegate)
* [`missing-begin-end`](missing-begin-end.md) - The body of this if/else/for/while/with is a single statement without begin..end; bracket it so a later added statement stays inside the branch.
* [`missing-const-param`](missing-const-param.md) - Parameter is never modified, assigned or passed as var -- declare it const to avoid a copy or refcount (not on a method that may implement an interface method)
* [`mutable-global-variable`](mutable-global-variable.md) - Mutable global variable in a unit interface section, or a public class var -- shared mutable state (Fowler Global Data); implementation-section, program-file, threadvar, class-body var and private class var blocks are not reported; a variable only one routine writes (a lazy singleton) is a hint
* [`negated-condition-with-else`](negated-condition-with-else.md) - `if not X then A else B` where the condition is one plain negation (no and / or / xor) and the else branch is not another if: write the positive condition and swap the branches
* [`parameter-always-same-value`](parameter-always-same-value.md) - Every call gives a parameter the same literal, or no call gives an optional parameter: the parameter is a choice nobody makes; lint-all only
* [`pascal-style-result`](pascal-style-result.md) - A function sets its result by assigning to its own name (F := Expr) instead of Result := Expr. Silent for a recursive read of F on the right-hand side, under the X- switch, inside a nested routine, anonymous method or with body, and when the routine declares a Result of its own
* [`pos-for-contains`](pos-for-contains.md) - Comparing Pos(...) with 0 or 1 is a substring test -- use Contains (Pos > 0 / \<> 0 / = 0) or StartsStr/StartsWith (Pos = 1).
* [`prefer-case`](prefer-case.md) - An if/else-if chain compares the same name with three or more ordinal constants; a case statement states this directly.
* [`primitive-obsession`](primitive-obsession.md) - A routine signature of four or more parameters, every one of a built-in simple type, three or more of the same type: the concept they carry wants its own record or class. Reported where the signature is declared, never on an override. OFF by default
* [`public-writable-field`](public-writable-field.md) - SUPERSEDED by public-field -- public class field, expose via a property instead
* [`redundant-begin-end`](redundant-begin-end.md) - begin..end around a single statement; the brackets can be removed.
* [`redundant-field-init`](redundant-field-init.md) - Constructor sets a field to the value a new object already has
* [`regex-compiled-per-call`](regex-compiled-per-call.md) - A routine compiles a constant TRegEx pattern in every call, and a loop calls that routine; lint-all only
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
* [`var-param-could-be-out`](var-param-could-be-out.md) - var parameter that the routine always writes before it reads it: out says so to the caller
* [`var-param-never-written`](var-param-never-written.md) - var parameter that is never written
* [`variant-in-loop`](variant-in-loop.md) - Arithmetic on a Variant inside a loop (late-bound calls)

## resource lifetime

* [`abstract-method-instantiation`](abstract-method-instantiation.md) - TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)
* [`class-passed-as-interface`](class-passed-as-interface.md) - Object of a reference-counted class passed to an interface parameter
* [`com-string-ownership`](com-string-ownership.md) - SysFreeString on a Delphi string, or SysAllocString copied into one
* [`container-items-leak`](container-items-leak.md) - Objects added to a container that does not own them are never freed
* [`create-inside-try`](create-inside-try.md) - Object constructed inside the try..finally that frees it, with no value before -- construct before the try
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
* [`fresh-instance-as-argument`](fresh-instance-as-argument.md) - Freshly created object passed to a parameter that the callee only reads (CWE-401)
* [`guarded-variable-reassigned`](guarded-variable-reassigned.md) - The local variable a try .. finally frees is given another object inside the block: the first object is never freed, or the finally frees one the block did not create (CWE-401). Needs --db. Use a second variable
* [`handle-leak`](handle-leak.md) - Windows handle is not closed
* [`interface-object-mixing`](interface-object-mixing.md) - Object aliased into an interface AND manually freed in the same routine -- dual-handle double-free risk
* [`interfaced-object-nil-leak`](interfaced-object-nil-leak.md) - Object reference of a TInterfacedObject descendant is set to nil while it holds a fresh instance -- an object reference holds no count, so nil releases nothing and the instance leaks
* [`mismatched-alloc-free`](mismatched-alloc-free.md) - Memory released by a call from a different family than the one that allocated it (GetMem/Dispose, New/FreeMem, ...) -- heap corruption
* [`new-object-read-and-dropped`](new-object-read-and-dropped.md) - A member of an object that a getter or function has just built for this one expression: Bag.Names.Add(S), where reading Names creates a new list every time. Nobody can free the object (CWE-401) and changes to it are lost. Proven by the ownership facts of the index; needs --db
* [`ota-notifier-not-removed`](ota-notifier-not-removed.md) - IDE notifier / wizard / binding registered through the Open Tools API is never removed -- the IDE calls freed code after unload
* [`process-handles-not-closed`](process-handles-not-closed.md) - CreateProcess returns a process and a thread handle, and the routine does not close both
* [`property-replaces-owned-object`](property-replaces-owned-object.md) - A property stores a foreign object in the field where the class keeps an object it created and frees: the first is lost, the second is freed twice; lint-all only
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
* [`review-marker-remeasured`](review-marker-remeasured.md) - dl:ok marker still valid but stamped under the 1.51.0 hash or an older measure algorithm -- re-measured under the v2 hash; re-stamp with `allow` (OFF: a default run prints one stderr summary line instead)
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
* [`cookie-without-secure`](cookie-without-secure.md) - A routine that adds a response cookie (Cookies.Add, TIdCookie.Create) and never mentions Secure or HttpOnly: the missing flag(s) are named (CWE-614 / CWE-1004)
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
* [`file-exists-toctou`](file-exists-toctou.md) - FileExists / DirectoryExists followed by opening the same path is a check-then-use race (CWE-367): open it inside try..except and handle EFOpenError instead.
* [`fixed-cipher-iv`](fixed-cipher-iv.md) - A constant initialisation vector (string literal, BytesOf of a literal or a name from a const section of the unit) passed to Cipher.Init(Key, Bits, IV), SetIV / InitIV or assigned to .IV, in a unit that mentions a cipher (CWE-329)
* [`fixed-random-seed`](fixed-random-seed.md) - RandSeed set to a constant -- Random becomes predictable (CWE-336). Fine for tests/simulations; use Randomize (and a CSPRNG for secrets) otherwise.
* [`hardcoded-absolute-path`](hardcoded-absolute-path.md) - A hardcoded ABSOLUTE root -- a drive letter or a UNC lead. A COMPLETE path reaching a file/directory/ini/dataset-location sink reports at warning; a bare root at info; a literal reaching NO modelled sink at info, for review (a relative path and a bare file name + extension are allowed)
* [`hardcoded-connection-string`](hardcoded-connection-string.md) - Hardcoded connection string -- embeds credentials / environment coupling (CWE-798); load it from config.
* [`hardcoded-credential`](hardcoded-credential.md) - Hardcoded credential -- a secret-like const is set to a string literal (CWE-798); load it from config/secret store.
* [`hardcoded-crypto-key`](hardcoded-crypto-key.md) - A literal (or a const bound to one) used as the key of an HMAC or of a DCP / Indy cipher: the key ships in the binary. IVs and keys from parameters, fields or calls are not reported
* [`hardcoded-ip-address`](hardcoded-ip-address.md) - Hardcoded IP address -- ties the code to one host/network; read it from config.
* [`homoglyph-identifier`](homoglyph-identifier.md) - Identifier that mixes Latin letters with look-alike Cyrillic or Greek letters
* [`insecure-temp-file`](insecure-temp-file.md) - File written to a hardcoded temp path (\\Temp\\, C:\\Temp) -- predictable/insecure location
* [`invisible-char`](invisible-char.md) - Invisible or zero-width character in the source text
* [`kdf-low-iterations`](kdf-low-iterations.md) - PBKDF2 with fewer than 10000 iterations (CWE-916) is cheap to brute-force: use at least 600000 for PBKDF2-HMAC-SHA256, or a memory-hard KDF (bcrypt / scrypt / Argon2).
* [`loadlibrary-relative-name`](loadlibrary-relative-name.md) - LoadLibrary with a bare DLL name is searched for in the application/current directory (DLL hijack, CWE-427) -- load by full path (ExtractFilePath(ParamStr(0)) + name) or use a KnownDLL.
* [`named-pipe-default-security`](named-pipe-default-security.md) - CreateNamedPipe with no security attributes, or with a nil security descriptor: the default one lets every user read the pipe (CWE-276). A pipe that is only inbound is a hint
* [`network-client-without-timeout`](network-client-without-timeout.md) - Network client created without any timeout set -- a stalled peer blocks the caller indefinitely
* [`password-hash-no-salt`](password-hash-no-salt.md) - Password hashed without a salt (CWE-759) -- equal passwords give equal hashes and one rainbow table cracks them all; use a password KDF (PBKDF2, bcrypt, scrypt, Argon2) with a random per-user salt.
* [`path-traversal`](path-traversal.md) - Concatenated path passed to a file API -- path traversal risk
* [`predictable-cipher-iv`](predictable-cipher-iv.md) - Predictable initialisation vector (CWE-329) -- an IV filled from System.Random or reusing the key can be guessed, which breaks CBC / CTR / GCM; fill the IV from a CSPRNG (RAND\_bytes, BCryptGenRandom) per message.
* [`privileged-action-without-check`](privileged-action-without-check.md) - A privileged action named in the authorization block of the lint configuration is reached from an entry routine with none of the configured checks on the way (CWE-862). Needs --db and the configuration; reports nothing without them. lint-all only
* [`process-bare-exe-name`](process-bare-exe-name.md) - Process started by a bare executable name (CWE-426) -- the PATH and the current directory are searched, so a planted program can run instead; pass a full path.
* [`random-without-randomize`](random-without-randomize.md) - Random is used but the project never calls Randomize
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
* [`sql-injection-format`](sql-injection-format.md) - Format() with a %s value builds an SQL statement handed to SQL.Text / CommandText / SQL.Add / Open / ExecSQL: bind a value as a parameter, take a name from a fixed list or the schema. Not reported for numeric specifiers only, an identifier position ("%s"), or values wrapped in QuotedStr / IntToStr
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
* [`taint-resource-injection`](taint-resource-injection.md) - Text names the database a program opens -- a catalogued source (request field, edit box, command line, file, database column) flows across routines into ConnectionString of a FireDAC or ADO connection or Params.Database of a FireDAC connection or definition (CWE-99 resource injection); a fixed name never fires. The FireDAC raw macro writes (AsRaw, Value) stay with taint-sql-injection. OFF by default
* [`taint-sql-injection`](taint-sql-injection.md) - Tainted data reaches an SQL text sink -- a catalogued source (command line, edit control, request) flows across routines into ExecSQL / SQL.Text (CWE-89)
* [`taint-ssrf`](taint-ssrf.md) - Tainted data reaches the URL of an outgoing HTTP request -- a catalogued source (request field, command line, file, database column) flows across routines into the URL argument of TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest or TNetHTTPClient.\* (CWE-918 server-side request forgery); only the URL argument is a sink, a fixed URL never fires, and there is no catalogued sanitizer (an allow-list check needs a dl:ok review); the Delete verbs are not catalogued (they collide with System.Delete). OFF by default
* [`taint-weak-crypto`](taint-weak-crypto.md) - Text from another machine picks a cipher or decides a certificate check -- a request field or a response body flows across routines into the Indy SSLOptions.CipherList, OpenSSL EVP\_get\_cipherbyname / EVP\_get\_digestbyname or the CNG BCryptOpenAlgorithmProvider algorithm id (CWE-327), or into Indy SSLOptions.VerifyMode / .VerifyDepth, the Accepted result of a TCertificate validation handler, the Result of a TIdX509 verify handler or the WinHTTP / WinInet SECURITY\_FLAGS option (CWE-295). A fixed name never fires; a conversion such as StrToIntDef or StrToBool does not clean the value. tls-verification-disabled reports the fixed off-switches. OFF by default
* [`tls-verification-disabled`](tls-verification-disabled.md) - TLS certificate verification is switched off
* [`typed-text-in-sql-literal`](typed-text-in-sql-literal.md) - The text of an edit control stands between quotes of an SQL or filter text: a name with an apostrophe (O'Brien) breaks the statement, and a text made for it changes the statement; use a parameter, in a filter QuotedStr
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
* [`foreign-form-control-access`](foreign-form-control-access.md) - Code reaches a control of another unit's form through its global variable (Form2.Edit1) -- the units are coupled to the form layout
* [`function-body-omits-result-type`](function-body-omits-result-type.md) - The head of a function body leaves the result type out: it stands in the declaration only
* [`goto-statement`](goto-statement.md) - goto statement is generally considered harmful
* [`grouped-declaration`](grouped-declaration.md) - Several names are declared in one declaration (A, B: T); declare each name on its own line.
* [`implicit-package-import`](implicit-package-import.md) - Package unit uses a project unit that is not in contains or a required package (W1033)
* [`inline-declaration-explicit-type`](inline-declaration-explicit-type.md) - Inline declaration without a written type (var X := ..., for var I := ..., for var S in ..., const C = ...): the type is inferred from the initializer -- write it (var X: Integer := 5) where the code style asks for explicit types.
* [`interface-without-guid`](interface-without-guid.md) - Interface declared without a GUID -- Supports / QueryInterface / 'as' cannot ask for it; add \['{...}'] (Ctrl+Shift+G in the IDE).
* [`line-too-long`](line-too-long.md) - Line longer than 1020 characters -- dcc64 compiles it only at some file offsets (F2069)
* [`local-hides-unit-level-name`](local-hides-unit-level-name.md) - Local variable or parameter hides a variable, a constant or a function without parameters of the unit or of a used unit
* [`local-shadows-field`](local-shadows-field.md) - Local variable or parameter has the same name as a field of the class -- it hides the field and invites mistakes
* [`method-order`](method-order.md) - Method bodies are not in the order of the class declaration
* [`mixed-case-hex`](mixed-case-hex.md) - Hex literal mixes upper- and lower-case digits -- pick one case so the value reads consistently.
* [`multiple-statements-per-line`](multiple-statements-per-line.md) - Two or more statements share one source line
* [`nested-with`](nested-with.md) - Nested with statement (scope highly ambiguous)
* [`own-class-member-count`](own-class-member-count.md) - A class has more than 60 members
* [`own-form-uses-data-layer`](own-form-uses-data-layer.md) - A form unit uses a unit of the data layer
* [`own-query-outside-datamodule`](own-query-outside-datamodule.md) - A query component lies on a form, not on a data module
* [`own-sql-names-table`](own-sql-names-table.md) - SQL text in the code names a table of the list
* [`public-field`](public-field.md) - Public field on a class breaks encapsulation -- a read-only property already fronts it; keep the field private behind that property.
* [`sql-select-star`](sql-select-star.md) - SELECT \* returns whatever columns the table has today -- name the columns you need.
* [`superfluous-semicolon`](superfluous-semicolon.md) - A ';' that forms an empty statement: after another ';', after a statement that already ends in ';', or right after begin / try / repeat / except / finally / else / initialization. The empty body of if / for / while / with is left to empty-conditional / empty-loop-body
* [`tab-character`](tab-character.md) - A source line holds a TAB character: one finding per line, at the first TAB. tab\_width (thresholds."tab-character.tab-width", default 8) sets the stops the fix expands to
* [`trailing-whitespace`](trailing-whitespace.md) - A source line ends in a space or a TAB. The content lines of a '''multi-line string are data and are not reported
* [`type-alias-not-distinct`](type-alias-not-distinct.md) - A plain alias of a named integer or string type (TPlanID = TSystID): the two are interchangeable, so ids of two kinds mix. Write = type X for a distinct type
* [`unit-missing-from-uses`](unit-missing-from-uses.md) - An identifier no declaration in scope explains but that a unit the file does not use declares in its interface -- names the unit and the uses clause to add it to (interface when the name is used there, else implementation; cycle-checked)
* [`uses-not-alphabetical`](uses-not-alphabetical.md) - A unit's uses clause not in alphabetical order inside one group (a comment, a directive or a blank line starts a new group, and so does a change of namespace root: Winapi / System / Vcl / own units are never compared; programs, libraries and packages are not checked; silent when the index shows two units it would swap declare one name or a helper for one type). Reported only in a unit whose same-group pairs are already at least threshold % in order (a slip in a sorted unit); threshold 0 reports every unsorted group. Style policy, OFF by default; the fix is risky (the last unit wins a name clash, and the order is the initialization order) and manual-only
* [`with-multiple-items`](with-multiple-items.md) - 'with A, B do' lists multiple objects -- name resolution is highly ambiguous; use explicit qualified access.
* [`with-statement`](with-statement.md) - 'with' statement makes symbol scope ambiguous
* [`write-only-property`](write-only-property.md) - Property has a write accessor but no read accessor

## ui

* [`setfocus-in-formcreate`](setfocus-in-formcreate.md) - SetFocus called from the handler the DFM binds as the form's OnCreate: the form is not visible yet and the call raises EInvalidOperation

## visual

* [`ampersand-in-caption`](ampersand-in-caption.md) - A caption takes a file name or a name from the database and swallows its ampersand: R&D reads RD; lint-all only
* [`colour-fixed-in-code`](colour-fixed-in-code.md) - Code gives a control black, white or grey where a system colour fits, or a real background colour without a text colour: a dark style or a high-contrast theme makes the text unreadable
* [`date-order-fixed-on-screen`](date-order-fixed-on-screen.md) - The screen shows day and month in a fixed order, whatever the country setting says; lint-all only
* [`devexpress-with-vcl-style`](devexpress-with-vcl-style.md) - A program with DevExpress controls sets a VCL style; the vendor calls the two not compatible; lint-all only
* [`dfm-accelerator-twice`](dfm-accelerator-twice.md) - Two controls in different containers of a form, or in a form and its ancestor or frame, answer to the same Alt key; siblings are reported by dfm-conflicting-accelerator; lint-all only
* [`dfm-access-key-missing`](dfm-access-key-missing.md) - Most controls of a form can be reached with Alt and a letter, a few cannot: one finding per form; lint-all only
* [`dfm-button-heights`](dfm-button-heights.md) - Buttons beside each other in the button row of a dialog have different heights; lint-all only
* [`dfm-button-order`](dfm-button-order.md) - The buttons of a dialog are not in the order of Windows: OK, Cancel, Apply, Help; lint-all only
* [`dfm-button-wrong-result`](dfm-button-wrong-result.md) - A button says Cancel and closes the dialog with OK, or the reverse; lint-all only
* [`dfm-caption-cut`](dfm-caption-cut.md) - The caption of a button, check box, radio button or group box is wider than the control allows, or the title of a grid column is wider than the column; lint-all only
* [`dfm-colour-fixed`](dfm-colour-fixed.md) - A form stores black, white or grey where a system colour fits (clWindow, clBtnFace, clWindowText): one finding per form with the first places; lint-all only
* [`dfm-colour-half-pair`](dfm-colour-half-pair.md) - A control has a fixed background and a text colour that follows Windows, the style or the skin, or the reverse: in a dark style the text cannot be read; one finding per form; lint-all only
* [`dfm-colour-ignored-by-style`](dfm-colour-ignored-by-style.md) - The program sets a VCL style and a control has a colour that the style never shows, because StyleElements holds seClient or seFont; one finding per form; lint-all only
* [`dfm-colour-pair-mixed`](dfm-colour-pair-mixed.md) - A control has the background of one pair of system colours and the text colour of another, for example clHighlight without clHighlightText; one finding per form; lint-all only
* [`dfm-command-no-ellipsis`](dfm-command-no-ellipsis.md) - A command starts by asking for a file, colour or printer, and its caption has no ellipsis; lint-all only
* [`dfm-command-text-twice`](dfm-command-text-twice.md) - Two items of one menu, or two buttons beside each other, have the same text and do different things; lint-all only
* [`dfm-control-cut-at-open`](dfm-control-cut-at-open.md) - A control ends outside its parent at the size the window opens with, so the user sees all of it only after making the window larger; lint-all only
* [`dfm-control-never-on`](dfm-control-never-on.md) - A control is disabled or hidden in the form file, and no code names it: nobody can use it; lint-all only
* [`dfm-control-outside-parent`](dfm-control-outside-parent.md) - A control reaches past the edge of its parent, or lies wholly outside it, on a side where the parent does not grow with the window, so the user never sees that part, or a button does since the window frame of Windows 10 takes more room; lint-all only
* [`dfm-control-overlap`](dfm-control-overlap.md) - Two controls of one parent overlap by a narrow strip at their edges; lint-all only
* [`dfm-controls-same-place`](dfm-controls-same-place.md) - Two controls of one parent have the same place, or one lies inside the other, and no code shows or hides one of them; lint-all only
* [`dfm-default-caption`](dfm-default-caption.md) - The user reads a text of the designer: Button1, Label1, Edit1, Form1; lint-all only
* [`dfm-default-twice`](dfm-default-twice.md) - Two buttons of a form have Default = True: Enter presses only one of them; lint-all only
* [`dfm-destructive-default`](dfm-destructive-default.md) - A button that deletes, discards or overwrites has Default = True, so Enter does it; lint-all only
* [`dfm-dialog-no-default`](dfm-dialog-no-default.md) - Enter does nothing in a dialog with an OK button: no button has Default = True; lint-all only
* [`dfm-dialog-no-escape`](dfm-dialog-no-escape.md) - Esc does nothing in a dialog: no button has Cancel = True and no code looks at the key; lint-all only
* [`dfm-dialog-position`](dfm-dialog-position.md) - A dialog opens at a fixed point of the screen instead of over its owner; lint-all only
* [`dfm-duplicate-tab-order`](dfm-duplicate-tab-order.md) - Two sibling controls of a form file store the same TabOrder -- the Tab key visits them in an arbitrary order
* [`dfm-ellipsis-dots`](dfm-ellipsis-dots.md) - A caption ends in two or four dots instead of an ellipsis; lint-all only
* [`dfm-font-too-small`](dfm-font-too-small.md) - The text of a control is smaller than 8 points; lint-all only
* [`dfm-form-not-scaled`](dfm-form-not-scaled.md) - One form has Scaled = False, the others of the program do not: with large fonts it stays small beside them; lint-all only
* [`dfm-form-off-screen`](dfm-form-off-screen.md) - A form with Position = poDesigned was saved at a place outside the screen; lint-all only
* [`dfm-hint-too-long`](dfm-hint-too-long.md) - A hint has more than 25 words; lint-all only
* [`dfm-icon-button-no-hint`](dfm-icon-button-no-hint.md) - A button shows a picture without a caption and has no hint; lint-all only
* [`dfm-input-no-label`](dfm-input-no-label.md) - An edit, combo box or similar input has no label beside or above it and no TextHint; lint-all only
* [`dfm-label-overlap`](dfm-label-overlap.md) - The text of a label lies under another control or on another text, so the user cannot read all of it; lint-all only
* [`dfm-mixed-fonts`](dfm-mixed-fonts.md) - The texts of a form use several font faces, or more than three sizes: one finding per form; lint-all only
* [`dfm-old-bevel`](dfm-old-bevel.md) - A control has the raised or lowered 3D border of old Windows: a bevel, or a panel with BevelOuter, also when the form does not say so because it is the default of the class; lint-all only
* [`dfm-radio-count`](dfm-radio-count.md) - A single radio button, or more than seven in one group; lint-all only
* [`dfm-radio-none-selected`](dfm-radio-none-selected.md) - A radio group opens without a selected option, and no code selects one; lint-all only
* [`dfm-resize-leaves-empty`](dfm-resize-leaves-empty.md) - The window can be made larger, but its grid, list or memo keeps its size; lint-all only
* [`dfm-scaled-at-load`](dfm-scaled-at-load.md) - TextHeight does not fit the font of the form, so the Delphi of the project (Delphi 5 and older) multiplies every control when it loads the form: controls leave the window (error), or stand closer to its edge or get too small for their text (warning); lint-all only
* [`dfm-shortcut-alt-letter`](dfm-shortcut-alt-letter.md) - A shortcut Alt and a letter takes the key away from a menu or control with that underlined letter; lint-all only
* [`dfm-shortcut-ctrl-alt`](dfm-shortcut-ctrl-alt.md) - A shortcut Ctrl+Alt and a letter or digit: on many keyboards that is AltGr and types a character; lint-all only
* [`dfm-shortcut-known-key`](dfm-shortcut-known-key.md) - A shortcut everybody knows, Ctrl+C or Ctrl+S, does something else; lint-all only
* [`dfm-skin-differs`](dfm-skin-differs.md) - A DevExpress control has its own SkinName, NativeStyle or Kind, different from the skin controller of the program; one finding per form; lint-all only
* [`dfm-submenu-ellipsis`](dfm-submenu-ellipsis.md) - A menu item that opens a submenu ends in dots, which promise a dialog; lint-all only
* [`dfm-tab-order-not-visual`](dfm-tab-order-not-visual.md) - The Tab key goes from one control to the control above it in the same column, or to the left of it in the same row
* [`dfm-tabs-single`](dfm-tabs-single.md) - A page control has a single tab, and no code adds another; lint-all only
* [`dfm-tabstop-off`](dfm-tabstop-off.md) - Controls of a form cannot be reached with the keyboard: TabStop = False and no Alt key, one finding per form; lint-all only
* [`dfm-target-too-small`](dfm-target-too-small.md) - A button is smaller than 16 x 16 pixels at 96 dpi and hard to hit; lint-all only
* [`dfm-text-cut`](dfm-text-cut.md) - The text of a label or static text is wider or higher than the control, or an edit or data field is lower than a line of its font, so the user sees a part of it; lint-all only
* [`dfm-text-low-contrast`](dfm-text-low-contrast.md) - The colour of a text is so close to its background that it is hard to read: contrast below 3 : 1, below 4.5 : 1 for text of normal size when the form fixes both colours; lint-all only
* [`dfm-window-too-big`](dfm-window-too-big.md) - A window of fixed size does not fit on a screen of 1366 x 768; lint-all only
* [`font-not-allowed`](font-not-allowed.md) - A form or code sets a font that is not in the list "allowed\_fonts" of drag-lint-lint.json; without this list the rule reports nothing
* [`font-not-made-for-size`](font-not-made-for-size.md) - A font made for headings at the size of a text, one made for small texts in a large size, or a light font so small that its strokes turn grey; lint-all only
* [`font-not-on-this-pc`](font-not-on-this-pc.md) - A form names a font that is not on this PC, so Windows draws another one and the developer does not see the real form: one finding per font; the result depends on the PC, so leave it off on a build server; lint-all only
* [`font-size-not-in-font`](font-size-not-in-font.md) - A form uses a bitmap font (MS Sans Serif, Small Fonts, Courier) in a size the font does not have: Windows takes another size or enlarges the letters; lint-all only
* [`font-too-small-to-read`](font-too-small-to-read.md) - The small letters of a font are lower than those of Tahoma 8 in the size a form or code gives it (Calibri 8, Courier New 8, Tahoma 7): one finding per form, font and size, with the size that reaches them; lint-all only
* [`label-accelerator-without-focuscontrol`](label-accelerator-without-focuscontrol.md) - A label caption has an accelerator (&Name) but no FocusControl -- Alt+letter does nothing
* [`message-box-in-loop`](message-box-in-loop.md) - A message box in a loop: the user has to close one per pass; lint-all only
* [`msg-destructive-default`](msg-destructive-default.md) - A message box asks before something is deleted or overwritten, and Enter answers Yes; lint-all only
* [`msg-icon`](msg-icon.md) - The icon of a message box contradicts its text: a failure with the icon for information, a success as an error; lint-all only
* [`msg-ok-cancel-question`](msg-ok-cancel-question.md) - A message box asks a question and offers OK and Cancel instead of Yes and No; lint-all only
* [`msg-question-buttons`](msg-question-buttons.md) - The buttons of a message box do not fit its text: a statement with Yes and No, or Yes and Cancel without No; lint-all only
* [`msg-wording`](msg-wording.md) - A message shouts (capital letters, several exclamation marks) or frightens (illegal, fatal, abort); lint-all only
* [`paint-colour-half-pair`](paint-colour-half-pair.md) - An owner-draw or custom-draw handler sets a fixed background and leaves the text colour to the control, or the reverse: with a dark style or skin the text cannot be read
* [`paint-colour-not-styled`](paint-colour-not-styled.md) - A program with a VCL style paints with a system colour (clWindow, clBtnFace) without StyleServices.GetSystemColor: Windows gives its own colour, not the one of the style

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
