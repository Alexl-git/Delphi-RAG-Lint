# Rule examples: wrong and right

One wrong and one right Delphi example for each lint rule. Pairs so far: 900. A test lints and compiles the pairs: the wrong version is reported by its rule, the right version is not. The code is ours and MIT-licensed: copy it, teach with it, train on it.

## bug patterns, A-D

* [`abs-of-smallest-integer`](Rule-Examples-bug-patterns-a-d#abs-of-smallest-integer) - Abs or negation of the smallest integer, and Abs of a hash value: the result stays negative
* [`absolute-overlay`](Rule-Examples-bug-patterns-a-d#absolute-overlay) - Variable declared absolute over another variable
* [`abstract-method-not-overridden`](Rule-Examples-bug-patterns-a-d#abstract-method-not-overridden) - Class leaves an inherited abstract method open
* [`address-of-local-returned`](Rule-Examples-bug-patterns-a-d#address-of-local-returned) - Address of a local variable or by-value parameter is returned -- it dangles once the routine exits
* [`address-of-nested-routine`](Rule-Examples-bug-patterns-a-d#address-of-nested-routine) - Address of a nested routine taken
* [`ambiguous-unit-reference`](Rule-Examples-bug-patterns-a-d#ambiguous-unit-reference) - Name declared by two used units: the last one in the uses list wins
* [`anonymous-thread-not-started`](Rule-Examples-bug-patterns-a-d#anonymous-thread-not-started) - Anonymous thread is created but never started
* [`argument-exception-unknown-parameter`](Rule-Examples-bug-patterns-a-d#argument-exception-unknown-parameter) - Argument exception names a parameter the routine does not have
* [`arguments-in-swapped-order`](Rule-Examples-bug-patterns-a-d#arguments-in-swapped-order) - Two arguments of a call carry the names of each other's parameters: they stand in the wrong order; lint-all only
* [`assign-misses-property`](Rule-Examples-bug-patterns-a-d#assign-misses-property) - Assign, AssignTo, CopyFrom or Clone copies most properties of the class and leaves out one; lint-all only
* [`assign-override-unsafe-cast`](Rule-Examples-bug-patterns-a-d#assign-override-unsafe-cast) - Assign(Source: TPersistent) override that hard-casts Source without an is test, or never reaches inherited Assign for a Source of another class. Source as T is a checked cast and is not reported
* [`assignment-narrows`](Rule-Examples-bug-patterns-a-d#assignment-narrows) - Wider integer assigned to a narrower integer variable
* [`bad-bit-mask`](Rule-Examples-bug-patterns-a-d#bad-bit-mask) - Bit-mask test that is always true or always false (e.g. X and 0 or X or -1 compared) -- the mask is wrong
* [`bare-except`](Rule-Examples-bug-patterns-a-d#bare-except) - Bare except (no 'on E: ... do'), or an else behind the handlers, catches every exception, even EOutOfMemory -- catch a specific exception class.
* [`bare-free-in-finally`](Rule-Examples-bug-patterns-a-d#bare-free-in-finally) - Free without a receiver in a finally section frees Self, the local object of the method is left
* [`bare-reraise-outside-handler`](Rule-Examples-bug-patterns-a-d#bare-reraise-outside-handler) - Bare raise outside every except handler: no exception to re-raise, fails at run time
* [`begin-end-pair-not-in-finally`](Rule-Examples-bug-patterns-a-d#begin-end-pair-not-in-finally) - BeginUpdate/EndUpdate style pair whose closing call is missing or not in a finally -- an exception leaves the resource held
* [`blocking-call-in-main-thread`](Rule-Examples-bug-patterns-a-d#blocking-call-in-main-thread) - Form or frame method waits with no time limit (WaitFor, WaitForSingleObject INFINITE, TTask.WaitForAll, TThread.Sleep) -- the UI freezes
* [`boolean-comparison-precedence`](Rule-Examples-bug-patterns-a-d#boolean-comparison-precedence) - Boolean comparison whose and / or binds tighter than the comparison
* [`buffer-length-in-bytes`](Rule-Examples-bug-patterns-a-d#buffer-length-in-bytes) - SizeOf of an array of Char given to a routine that counts characters (GetModuleFileName, StrPLCopy): the buffer is only half as long as the routine believes
* [`case-magic-numbers`](Rule-Examples-bug-patterns-a-d#case-magic-numbers) - Case label is a literal -- consider naming the constant
* [`cast-before-free`](Rule-Examples-bug-patterns-a-d#cast-before-free) - Free is TObject's own method (Destroy is virtual): the cast adds nothing -- a wrong hard cast is not checked, and `as` raises EInvalidCast BEFORE freeing (the object leaks). Write X.Free.
* [`catch-all-not-handled`](Rule-Examples-bug-patterns-a-d#catch-all-not-handled) - `on E: Exception do` whose statement neither raises, logs nor reads the exception. An empty handler is try-except-swallowed's; a specific exception class is not reported
* [`char-count-as-bytes`](Rule-Examples-bug-patterns-a-d#char-count-as-bytes) - Character count used as a byte count
* [`char-range-almost-complete`](Rule-Examples-bug-patterns-a-d#char-range-almost-complete) - Character range misses the last of its class: a..y, A..Y, 0..8
* [`char-to-pchar`](Rule-Examples-bug-patterns-a-d#char-to-pchar) - PChar of a Char variable: the character code becomes the address. Cast a one-character string instead: PChar(string(C)).
* [`character-of-empty-string`](Rule-Examples-bug-patterns-a-d#character-of-empty-string) - S\[1] or S\[Length(S)] of a text that the routine never tested for being empty: an access violation for an empty string
* [`classname-string-compare`](Rule-Examples-bug-patterns-a-d#classname-string-compare) - Comparing ClassName (or ClassNameIs) to a string literal is fragile -- use 'is' or InheritsFrom().
* [`closure-captures-loop-local`](Rule-Examples-bug-patterns-a-d#closure-captures-loop-local) - Anonymous method captures a local assigned inside the loop and runs later -- every closure sees the last value
* [`code-after-exit`](Rule-Examples-bug-patterns-a-d#code-after-exit) - Unreachable code after a statement that always leaves (Exit/raise/Break/Continue/Halt)
* [`collection-modified-in-loop`](Rule-Examples-bug-patterns-a-d#collection-modified-in-loop) - Collection is modified while it is being iterated -- items are skipped or EListError is raised; iterate 'downto 0' or collect first.
* [`comment-in-form-file`](Rule-Examples-bug-patterns-a-d#comment-in-form-file) - A comment in a text form file: the format has none, and the build stops without naming the line
* [`compare-result-equals-literal`](Rule-Examples-bug-patterns-a-d#compare-result-equals-literal) - The CompareStr family returns any positive or negative value, not only 1 and -1: comparing the result with 1 / -1 misses most results. Test the sign (> 0, \< 0) instead.
* [`comparison-same-operands`](Rule-Examples-bug-patterns-a-d#comparison-same-operands) - Both operands are identical -- the result is constant or the operand itself; likely a typo.
* [`component-default-mismatch`](Rule-Examples-bug-patterns-a-d#component-default-mismatch) - Property default value differs from the value the constructor sets -- forms that kept the default load the wrong value
* [`component-missing-free-notification`](Rule-Examples-bug-patterns-a-d#component-missing-free-notification) - Component-typed property stores a linked component without FreeNotification -- the field dangles when that component is freed
* [`component-setter-without-invalidate`](Rule-Examples-bug-patterns-a-d#component-setter-without-invalidate) - Property setter changes a field Paint reads but never calls Invalidate -- the control shows the old value
* [`const-string-param-mutated`](Rule-Examples-bug-patterns-a-d#const-string-param-mutated) - A routine mutates a const string parameter in place: P.Insert(..) (TStringHelper.Insert is System.Insert(Value, Self, ..) and writes through the caller's string, which corrupts the heap), Insert(.., P, ..), Delete(P, ..), SetLength(P, ..), UniqueString(P) or a write through PChar(P)\[I]. A non-const parameter, a local copy, P.Remove and P.Replace are not flagged. Copy first: Result:= P; System.Insert(.., Result, ..)
* [`constant-condition`](Rule-Examples-bug-patterns-a-d#constant-condition) - Condition is always the same constant -- likely dead code or a logic error.
* [`constant-index-out-of-range`](Rule-Examples-bug-patterns-a-d#constant-index-out-of-range) - Index outside the declared array bounds or behind the last element (A\[Length(A)]), or S\[0] on a 1-based string -- range error or memory overrun
* [`constructor-call-on-instance`](Rule-Examples-bug-patterns-a-d#constructor-call-on-instance) - Constructor called on an existing instance -- nothing is allocated; write 'X := TFoo.Create(..)'.
* [`contradictory-condition`](Rule-Examples-bug-patterns-a-d#contradictory-condition) - A condition that is always True or always False: comparisons that exclude each other, or a test decided earlier
* [`control-char`](Rule-Examples-bug-patterns-a-d#control-char) - Control character or invalid UTF-8 byte in the source text
* [`control-flow-in-finally`](Rule-Examples-bug-patterns-a-d#control-flow-in-finally) - Exit/Break/Continue/Halt inside a finally block
* [`copy-paste-assignment`](Rule-Examples-bug-patterns-a-d#copy-paste-assignment) - Run of similar assignments where one right-hand side repeats another -- likely a copy-paste typo; silent when the source's type (a record or class of the unit without ancestor) has no member of the left-hand name
* [`count-never-negative`](Rule-Examples-bug-patterns-a-d#count-never-negative) - Count or Length compared so that the answer is always the same: it is never below 0
* [`createprocess-readonly-commandline`](Rule-Examples-bug-patterns-a-d#createprocess-readonly-commandline) - CreateProcess with a read-only command line
* [`createprocess-unquoted-path`](Rule-Examples-bug-patterns-a-d#createprocess-unquoted-path) - Program path in a CreateProcess / WinExec command line that holds a runtime value or a space and is not wrapped in double quotes (CWE-428)
* [`criticalsection-not-released`](Rule-Examples-bug-patterns-a-d#criticalsection-not-released) - Critical section acquired without a matching Leave/Release/TMonitor.Exit in finally
* [`dangling-else`](Rule-Examples-bug-patterns-a-d#dangling-else) - An else indented like an outer if belongs to the inner one
* [`dataset-active-in-form`](Rule-Examples-bug-patterns-a-d#dataset-active-in-form) - A dataset is saved as open, or a connection as connected, in the form file: creating the form opens the database
* [`dataset-edit-without-post`](Rule-Examples-bug-patterns-a-d#dataset-edit-without-post) - Dataset Edit/Append/Insert whose record is changed but never posted or cancelled
* [`dataset-event-reenters`](Rule-Examples-bug-patterns-a-d#dataset-event-reenters) - An event of a dataset makes the dataset fire the same event again (Post in BeforePost, a move in AfterScroll), or moves or edits it in OnCalcFields; lint-all only
* [`dataset-loop-without-disablecontrols`](Rule-Examples-bug-patterns-a-d#dataset-loop-without-disablecontrols) - A loop walks a dataset that a grid or edit control of the same form shows, without DisableControls: every record is drawn; lint-all only
* [`debug-display-placeholder`](Rule-Examples-bug-patterns-a-d#debug-display-placeholder) - DebuggerDisplay attribute placeholder names no member of the decorated type
* [`delimited-text-without-strict`](Rule-Examples-bug-patterns-a-d#delimited-text-without-strict) - DelimitedText is parsed after Delimiter was set, but StrictDelimiter is never set in this routine: without it the list also splits at every blank and honours the quote character. Set StrictDelimiter := True next to the Delimiter assignment.
* [`destroy-called-directly`](Rule-Examples-bug-patterns-a-d#destroy-called-directly) - Destroy called instead of Free
* [`dfm-action-and-onclick`](Rule-Examples-bug-patterns-a-d#dfm-action-and-onclick) - A control has an Action and its own OnClick -- the OnClick handler runs instead of the action unless it calls the action itself
* [`dfm-circular-datasource`](Rule-Examples-bug-patterns-a-d#dfm-circular-datasource) - Master/detail or data source links in the form file form a cycle
* [`dfm-conflicting-accelerator`](Rule-Examples-bug-patterns-a-d#dfm-conflicting-accelerator) - Two sibling captions (or two items of one menu level) use the same Alt key -- the second one can not be reached by its underlined letter
* [`dfm-conflicting-shortcut`](Rule-Examples-bug-patterns-a-d#dfm-conflicting-shortcut) - Two actions of one action list, or two items of one menu, carry the same shortcut -- only one of them runs
* [`dfm-control-field-type-mismatch`](Rule-Examples-bug-patterns-a-d#dfm-control-field-type-mismatch) - Data-aware control does not suit the type of the persistent field it is bound to
* [`dfm-duplicate-binding`](Rule-Examples-bug-patterns-a-d#dfm-duplicate-binding) - Two input controls in the form file are bound to the same data source and field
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
* [`empty-on-handler`](Rule-Examples-bug-patterns-e-m#empty-on-handler) - Empty exception handler ('on ... do ;') silently swallows the exception -- log it or re-raise; a wanted one takes a dl:ok marker with the reason.
* [`empty-procedure-body`](Rule-Examples-bug-patterns-e-m#empty-procedure-body) - Empty procedure/function body
* [`enum-bare-read-scoped`](Rule-Examples-bug-patterns-e-m#enum-bare-read-scoped) - A bare name spelled like a value of a visible $SCOPEDENUMS ON enum -- warning when it binds to another symbol of that name and the types say the enum may be meant (that symbol, or the site target, is of the enum type), hint when it stays unbound and nothing else carries the name (E2003); write TEnum.Value
* [`enum-explicit-values-no-rtti`](Rule-Examples-bug-patterns-e-m#enum-explicit-values-no-rtti) - An enum declaration whose explicit values are not the natural ordinals 0..n ((Elem1 = -2, Elem2 = 0) or (a = 1, b)): the enum carries no RTTI, so GetEnumName, TValue, published properties and streaming cannot use it. OFF by default
* [`enum-ordinal-cast`](Rule-Examples-bug-patterns-e-m#enum-ordinal-cast) - A hard-coded enum ordinal -- a literal cast to an enum type TEnum(5), an enum's ordinal compared with a literal (Ord(X) = 3), or case Ord(X) of with literal labels; inserting or reordering a value silently changes the meaning. Ord() against Ord(), a negative sentinel TEnum(-1) and an enum whose values are all pinned (= N) are exempt; one dl:ok on the enum TYPE line reviews every cast of it
* [`enum-raw-literal`](Rule-Examples-bug-patterns-e-m#enum-raw-literal) - An enum value read as a character (Char / AnsiChar / Chr, with or without Ord) and compared with, case'd over or assigned a char literal, or an enum cast from the ordinal of a char literal: name the enum member. The integer-literal shapes are enum-ordinal-cast's. OFF by default
* [`enum-read-inside-with`](Rule-Examples-bug-patterns-e-m#enum-read-inside-with) - A bare name inside a with body names an enum value AND a member of the with-target -- the compiler binds the member, the reader takes the enum value
* [`epsilon-compare-without-abs`](Rule-Examples-bug-patterns-e-m#epsilon-compare-without-abs) - A - B \< Eps without Abs is also True when A is far below B
* [`epsilon-too-small`](Rule-Examples-bug-patterns-e-m#epsilon-too-small) - Float comparison Abs(A - B) \< epsilon with an epsilon at or below 1E-300 (MinDouble, 5E-324) -- never true for real values
* [`equals-constant-result`](Rule-Examples-bug-patterns-e-m#equals-constant-result) - Equals override always returns the same answer
* [`equals-overload-not-override`](Rule-Examples-bug-patterns-e-m#equals-overload-not-override) - Equals(T) declared without an override of Equals(TObject): the RTL never calls it
* [`equals-unrelated-types`](Rule-Examples-bug-patterns-e-m#equals-unrelated-types) - Objects of unrelated classes compared (A.Equals(B), A.ClassType = TFoo): never equal
* [`equals-without-gethashcode`](Rule-Examples-bug-patterns-e-m#equals-without-gethashcode) - Equals overridden without GetHashCode (or the reverse)
* [`equals-without-nil-check`](Rule-Examples-bug-patterns-e-m#equals-without-nil-check) - Equals override reads its argument without a nil or class test
* [`evaluation-order-dependence`](Rule-Examples-bug-patterns-e-m#evaluation-order-dependence) - One expression, argument list or array constructor in which a call changes something another part uses: Foo(Bump(I), I), \[Next, Next], S.Pop - S.Pop. Delphi promises no order for operands and arguments, so the value can change with the compiler (CWE-758). Only effects the index proves count; needs --db
* [`event-call-without-assigned`](Rule-Examples-bug-patterns-e-m#event-call-without-assigned) - Event field called without an Assigned check
* [`event-never-fired`](Rule-Examples-bug-patterns-e-m#event-never-fired) - An event of a class that no code calls: a handler can be assigned and never runs; lint-all only
* [`except-handler-order`](Rule-Examples-bug-patterns-e-m#except-handler-order) - A later exception handler is shadowed by an earlier one
* [`except-only-reraises`](Rule-Examples-bug-patterns-e-m#except-only-reraises) - try..except whose handlers only raise the exception again has no effect
* [`exception-as-loop-control`](Rule-Examples-bug-patterns-e-m#exception-as-loop-control) - Inside a loop an exception is raised and caught again only to skip a value
* [`exception-constructed-but-not-raised`](Rule-Examples-bug-patterns-e-m#exception-constructed-but-not-raised) - Exception E...Create(...) constructed as a statement but never raised
* [`exception-empty-message`](Rule-Examples-bug-patterns-e-m#exception-empty-message) - Exception raised with an empty message
* [`exception-escapes-native-callback`](Rule-Examples-bug-patterns-e-m#exception-escapes-native-callback) - An exception leaves a stdcall or cdecl routine that Windows or another library calls; lint-all only
* [`exception-escapes-thread`](Rule-Examples-bug-patterns-e-m#exception-escapes-thread) - Thread body has no top-level try..except -- an unhandled exception silently ends the thread
* [`exception-freed`](Rule-Examples-bug-patterns-e-m#exception-freed) - Exception object freed by hand in its handler
* [`exhaustive-enum-case`](Rule-Examples-bug-patterns-e-m#exhaustive-enum-case) - case on an enum type omits some members and has no else (store-aware; same-file enums covered without a DB)
* [`explicit-bitwise-not`](Rule-Examples-bug-patterns-e-m#explicit-bitwise-not) - not \<literal> is evaluated in the literal's own integer type (Integer / Cardinal / Int64), not in the type of the context -- write the type: not Byte($0F), not Cardinal($0F), or use a typed constant.
* [`field-could-be-local`](Rule-Examples-bug-patterns-e-m#field-could-be-local) - Private field is used in one routine only and written before it is read: it could be a local variable
* [`field-written-under-read-lock`](Rule-Examples-bug-patterns-e-m#field-written-under-read-lock) - A field of the class is written between BeginRead and EndRead of a read-write lock: the readers that share the lock race on it (CWE-362). Needs --db
* [`file-read-locks-others`](Rule-Examples-bug-patterns-e-m#file-read-locks-others) - A file is opened with fmOpenRead and no share mode: no other program can open it meanwhile, and the line fails when another program has it open
* [`filename-compare-case`](Rule-Examples-bug-patterns-e-m#filename-compare-case) - A file or path name is compared with = or \<>, which is case-sensitive although Windows file names are not (and the path form may differ by delimiter or relative parts). Compare with SameText (SameFileName where the unit is available) instead.
* [`fillchar-args-swapped`](Rule-Examples-bug-patterns-e-m#fillchar-args-swapped) - FillChar / FillMemory arguments swapped: the byte count stands in the place of the fill value, so only as many bytes as the value says are filled, none for 0 (CWE-665). Write FillChar(Buf, SizeOf(Buf), 0).
* [`findcomponent-name-not-on-form`](Rule-Examples-bug-patterns-e-m#findcomponent-name-not-on-form) - FindComponent gets the name of a component that is not on the form: it returns nil when the program runs; lint-all only
* [`first-char-address`](Rule-Examples-bug-patterns-e-m#first-char-address) - @S\[1] on a string fails for an empty string (range check error under {$R+}, garbage without). Use PChar(S) or Pointer(S) and guard the empty case.
* [`fixed-array-counter-unchecked`](Rule-Examples-bug-patterns-e-m#fixed-array-counter-unchecked) - Step counter or copy of a count indexes a fixed-size array with no capacity check on any path -- the append overruns once the input outgrows the array
* [`float-equality-comparison`](Rule-Examples-bug-patterns-e-m#float-equality-comparison) - Floating-point value compared with =
* [`float-loop-counter`](Rule-Examples-bug-patterns-e-m#float-loop-counter) - A while / repeat loop that counts with a floating-point variable and a step with no exact binary value (0.1)
* [`for-bound-modified-in-body`](Rule-Examples-bug-patterns-e-m#for-bound-modified-in-body) - For-loop bound or counter variable is modified in the body -- Delphi evaluates the bound once, so the change has no effect
* [`for-reversed-bounds`](Rule-Examples-bug-patterns-e-m#for-reversed-bounds) - Ascending 'to' loop whose start is not below its end (for I := Count - 1 to 0, for I := 10 to 1) -- the body runs zero times or once; 'downto' was meant. OFF by default.
* [`form-access-before-create`](Rule-Examples-bug-patterns-e-m#form-access-before-create) - The creation code of an auto-created form or data module reads the global variable of a module the .dpr creates later -- it is still nil
* [`form-autocreate-and-manual`](Rule-Examples-bug-patterns-e-m#form-autocreate-and-manual) - The .dpr auto-creates a form and the code also assigns a new instance to the same global variable -- the first instance is orphaned
* [`form-field-type-mismatch`](Rule-Examples-bug-patterns-e-m#form-field-type-mismatch) - A published form field is declared with a class the form file's object of that name is not -- the field holds an object of another class
* [`form-field-without-object`](Rule-Examples-bug-patterns-e-m#form-field-without-object) - A published field of the form class has no object of that name in the form file -- it stays nil after the form loads
* [`form-object-without-field`](Rule-Examples-bug-patterns-e-m#form-object-without-field) - An object of the form file has no field in the form class -- code cannot reach it by name and the designer re-adds the field
* [`form-resource-missing`](Rule-Examples-bug-patterns-e-m#form-resource-missing) - The unit declares the class of its form file but includes no form resource ({$R \*.dfm}) -- creating the form raises EResNotFound
* [`format-argument-count`](Rule-Examples-bug-patterns-e-m#format-argument-count) - Format() argument count does not match the specifiers
* [`format-specifier-invalid`](Rule-Examples-bug-patterns-e-m#format-specifier-invalid) - A % in a Format text that begins no conversion: '100% of %s' gives '100' without an error, '%q' raises EConvertError
* [`format-specifier-type-mismatch`](Rule-Examples-bug-patterns-e-m#format-specifier-type-mismatch) - Format() specifier type does not match the literal argument
* [`format-string-not-formatted`](Rule-Examples-bug-patterns-e-m#format-string-not-formatted) - Format string has no '%' specifier -- nothing is formatted; use the string directly or add the missing specifier.
* [`full-evaluation-defeats-guard`](Rule-Examples-bug-patterns-e-m#full-evaluation-defeats-guard) - Under $B+ the right side of and / or runs even when the left side was meant to protect it
* [`function-name-reads-itself`](Rule-Examples-bug-patterns-e-m#function-name-reads-itself) - A function that assigns its own name reads it back: this is a recursive call, not the result
* [`getlasterror-after-other-call`](Rule-Examples-bug-patterns-e-m#getlasterror-after-other-call) - GetLastError or RaiseLastOSError in the failure path of a Win32 call, after another call that may have replaced the code (CloseHandle, ShowMessage, a logging routine): the wrong error is reported. Store GetLastError directly after the call that failed. Needs --db to judge the project's own routines
* [`global-form-variable`](Rule-Examples-bug-patterns-e-m#global-form-variable) - Unit-level global variable of the form class type -- potential leak
* [`global-formatsettings-modified`](Rule-Examples-bug-patterns-e-m#global-formatsettings-modified) - The process-wide FormatSettings (or one of the deprecated global format variables) is assigned: every thread and every later conversion sees the change. Keep a local TFormatSettings (TFormatSettings.Create / TFormatSettings.Invariant) and pass it to the conversion instead.
* [`guid-on-generic-interface`](Rule-Examples-bug-patterns-e-m#guid-on-generic-interface) - Generic interface carries a GUID -- all instantiations share it, so Supports / QueryInterface cannot tell them apart; drop the GUID or put it on a non-generic base interface.
* [`handle-tested-wrongly`](Rule-Examples-bug-patterns-e-m#handle-tested-wrongly) - The result of a handle function is tested against the wrong value: CreateFile fails with INVALID\_HANDLE\_VALUE and not with 0, CreateMutex with 0 and not with INVALID\_HANDLE\_VALUE
* [`handler-type-never-raised`](Rule-Examples-bug-patterns-e-m#handler-type-never-raised) - Exception handler for a project type that nothing raises or builds
* [`hides-ancestor-virtual`](Rule-Examples-bug-patterns-e-m#hides-ancestor-virtual) - Method has the same name as an ancestor virtual method but is neither override nor reintroduce -- the ancestor method is hidden; ancestors outside the project index are read from the platform library (1.68)
* [`hides-rtl-name`](Rule-Examples-bug-patterns-e-m#hides-rtl-name) - Declaration named like a routine, type or constant of the System unit hides it
* [`hresult-tested-wrongly`](Rule-Examples-bug-patterns-e-m#hresult-tested-wrongly) - An HRESULT cast to a Boolean (success reads as False), Failed / Succeeded given GetLastError (a Win32 code is never negative), or CoInitialize / CoInitializeEx / OleInitialize compared with S\_OK (S\_FALSE is a success too). Other comparisons with S\_OK are not reported
* [`ifthen-both-branches`](Rule-Examples-bug-patterns-e-m#ifthen-both-branches) - IfThen() evaluates both branches whatever the condition is: a call in a branch always runs, and an access that the condition should guard runs too. Use if/then/else instead.
* [`ignored-must-use-result`](Rule-Examples-bug-patterns-e-m#ignored-must-use-result) - The result of this call is its error report (False / 0 on failure) and is discarded -- test it, or raise via Win32Check / RaiseLastOSError.
* [`implicit-ansi-string-conversion`](Rule-Examples-bug-patterns-e-m#implicit-ansi-string-conversion) - A variable declared string / UnicodeString assigned to a name declared AnsiString / RawByteString / ShortString, or passed to such a value / const parameter of a routine of the same unit: the compiler converts to the ANSI code page and every character the page lacks becomes '?'. Needs --db; declared types only (bare identifiers, no inference); explicit casts are unicode-to-ansi-cast. Convert explicitly (UTF8Encode, TEncoding) or use one string type
* [`inconsistent-lock-protection`](Rule-Examples-bug-patterns-e-m#inconsistent-lock-protection) - A field written inside a TCriticalSection Enter / Leave (Acquire / Release) or TMonitor.Enter / Exit region in one method and written outside any such region in another method of the same class (per unit; constructors, destructors, AfterConstruction and BeforeDestruction not counted). Needs --db. Take the same lock on every write
* [`index-before-bounds-check`](Rule-Examples-bug-patterns-e-m#index-before-bounds-check) - The element access comes before the test that bounds its index in this and/or chain -- put the bound test first (it short-circuits left to right).
* [`index-check-admits-count`](Rule-Examples-bug-patterns-e-m#index-check-admits-count) - An index check that lets the count itself through (`if I > L.Count then Exit`) before L\[I]: the last index is Count - 1
* [`index-possibly-out-of-range`](Rule-Examples-bug-patterns-e-m#index-possibly-out-of-range) - Array index not proven within the array's range on both sides (proof-failure sweep, OFF from 2.4: enable for an audit) -- ERangeError is only the last resort
* [`indexof-result-unchecked`](Rule-Examples-bug-patterns-e-m#indexof-result-unchecked) - IndexOf/Pos result used directly as an index -- it is -1 (0 for Pos) when the item is absent; store it and test it first.
* [`indexof-skips-first`](Rule-Examples-bug-patterns-e-m#indexof-skips-first) - IndexOf of a list compared with > 0: the first entry has the index 0 and counts as not found
* [`infinite-loop-no-exit`](Rule-Examples-bug-patterns-e-m#infinite-loop-no-exit) - Loop with a constant-true condition has no Exit/Break/raise -- it can never terminate
* [`inherited-called-twice`](Rule-Examples-bug-patterns-e-m#inherited-called-twice) - The same inherited routine is called twice as a statement on one path of a method
* [`inherited-form-handler-without-inherited`](Rule-Examples-bug-patterns-e-m#inherited-form-handler-without-inherited) - An inherited form re-declares an event handler of its ancestor form under the same name without calling inherited -- the ancestor's handler no longer runs
* [`inherited-order`](Rule-Examples-bug-patterns-e-m#inherited-order) - Destructor calls inherited before freeing its members
* [`inherited-without-ancestor`](Rule-Examples-bug-patterns-e-m#inherited-without-ancestor) - inherited in a method no ancestor declares
* [`inherited-wrong-method`](Rule-Examples-bug-patterns-e-m#inherited-wrong-method) - Override calls inherited of a different method
* [`inline-declaration-captured-by-anonymous`](Rule-Examples-bug-patterns-e-m#inline-declaration-captured-by-anonymous) - An inline var declared directly in a loop body and named inside a later anonymous method of that body that outlives the iteration (assigned, added to a collection, passed to a constructor, TThread.Queue / CreateAnonymousThread, TTask.Run or an \*Async routine): all closures share the one variable (verified on Delphi 13). A callback the callee runs at once is not reported
* [`input-text-not-checked`](Rule-Examples-bug-patterns-e-m#input-text-not-checked) - StrToInt, StrToFloat or StrToDate on the text of an input control without a check: a typing mistake raises an exception; lint-all only
* [`integer-division-to-float`](Rule-Examples-bug-patterns-e-m#integer-division-to-float) - Integer `div` assigned to a floating-point variable -- the fraction is lost before the assignment; use `/` if a real quotient was meant.
* [`interface-object-mixing-across-routines`](Rule-Examples-bug-patterns-e-m#interface-object-mixing-across-routines) - An instance of a reference-counted class (descends from TInterfacedObject) freed through an object reference while an interface reference still counts it, with the free or the interface reference in another routine (a callee stores it in an interface field, takes it as an interface parameter, or frees it): the later \_Release touches freed memory (CWE-416). Reads the 1.69 alias facts; needs --db
* [`invalid-regex-literal`](Rule-Examples-bug-patterns-e-m#invalid-regex-literal) - Regular-expression literal does not compile -- the call will raise at run time
* [`io-in-frequent-ui-event`](Rule-Examples-bug-patterns-e-m#io-in-frequent-ui-event) - A paint, typing, timer or row event of a form reaches a file, the database or the network: the window stands still each time; lint-all only
* [`item-index-not-checked`](Rule-Examples-bug-patterns-e-m#item-index-not-checked) - Items\[ItemIndex] in an event without a look at -1: an exception when nothing is selected; lint-all only
* [`key-state-tested-wrongly`](Rule-Examples-bug-patterns-e-m#key-state-tested-wrongly) - GetKeyState or GetAsyncKeyState compared with 0 or 1: only the sign says that the key is down, the lowest bit is something else
* [`large-magic-number`](Rule-Examples-bug-patterns-e-m#large-magic-number) - Integer literal -- consider naming the constant
* [`length-zero-compare`](Rule-Examples-bug-patterns-e-m#length-zero-compare) - Length(s) compared to 0 -- use s = '' / s \<> ''
* [`local-time-as-instant`](Rule-Examples-bug-patterns-e-m#local-time-as-instant) - The local clock (Now) used as a point in time: stored in a dataset, parameter or ini file, sent in JSON, written as UTC by DateToISO8601 / DateTimeToUnix, or used for an elapsed time or a deadline across methods -- one local hour repeats when daylight saving ends. Needs --db. Use a UTC clock, or TStopwatch for a duration; the config key accepted\_time\_source names the time functions the project accepts
* [`lock-empty-region`](Rule-Examples-bug-patterns-e-m#lock-empty-region) - A lock is taken and given back at once, with nothing in between. A destructor and a pair with a comment between the calls are not reported. Needs --db
* [`lock-held-over-io`](Rule-Examples-bug-patterns-e-m#lock-held-over-io) - A file, a database or the network is used while a lock is held that another routine takes for work in memory: that routine waits for it; lint-all only
* [`lock-on-shared-object`](Rule-Examples-bug-patterns-e-m#lock-on-shared-object) - Monitor taken on Self of a class other units can see: any caller holding the instance can take the same lock
* [`lock-on-unsuitable-object`](Rule-Examples-bug-patterns-e-m#lock-on-unsuitable-object) - A lock is taken on a string, a class reference, the global Application or Screen, or on an object that only this call of the routine can see. Needs --db
* [`lock-order-inversion`](Rule-Examples-bug-patterns-e-m#lock-order-inversion) - Two locks are taken in opposite order in two places (directly or through a call) -- two threads can deadlock
* [`lock-record-copied`](Rule-Examples-bug-patterns-e-m#lock-record-copied) - A lock that is a record (TRTLCriticalSection, TSpinLock, TLightweightMREW, Spring Lock / ReadWriteLock) is assigned to another variable or passed by value: the copy protects nothing. Needs --db
* [`lock-release-kind-mismatch`](Rule-Examples-bug-patterns-e-m#lock-release-kind-mismatch) - A read lock is given back with the write release of the same read-write lock, or a write lock with the read release. Needs --db
* [`lock-taken-twice`](Rule-Examples-bug-patterns-e-m#lock-taken-twice) - A TSpinLock or TLightweightMREW is taken again by the routine that holds it, directly or in a method of the same class it calls: the lock is not re-entrant and the thread waits for itself (CWE-764). Needs --db
* [`loop-condition-invariant`](Rule-Examples-bug-patterns-e-m#loop-condition-invariant) - Loop condition never changes inside the body -- the loop cannot end or never runs again
* [`loop-executes-at-most-once`](Rule-Examples-bug-patterns-e-m#loop-executes-at-most-once) - Loop body starts with Exit/Break/raise -- runs at most once
* [`loop-index-exceeds-static-array`](Rule-Examples-bug-patterns-e-m#loop-index-exceeds-static-array) - A for loop whose constant bound runs past the declared bounds of a static array it indexes with the bare counter (X\[I])
* [`loop-off-by-one`](Rule-Examples-bug-patterns-e-m#loop-off-by-one) - For-loop bound runs one past the last valid index (High/Length/Count used as an upper index, or counting down from the count).
* [`loop-var-too-narrow`](Rule-Examples-bug-patterns-e-m#loop-var-too-narrow) - For-loop counter is a small ordinal (Byte / Word / SmallInt ...) but the bound is a runtime count: the counter overflows once the collection is larger than its range (CWE-197). Declare it Integer.
* [`lossy-cast`](Rule-Examples-bug-patterns-e-m#lossy-cast) - Ansi-narrowing cast of a Unicode string -- characters outside the code page are lost (W1057)
* [`main-thread-deadlock`](Rule-Examples-bug-patterns-e-m#main-thread-deadlock) - The main thread waits for a lock or a thread, and the worker that keeps it calls Synchronize or SendMessage first -- both wait for ever
* [`managed-type-raw-memory`](Rule-Examples-bug-patterns-e-m#managed-type-raw-memory) - FillChar, Move or GetMem on a managed type
* [`manual-rounding`](Rule-Examples-bug-patterns-e-m#manual-rounding) - Trunc(X + 0.5) misrounds negative values and is not Round (which rounds half to even): use Round, or SimpleRoundTo / RoundTo when half-up is intended.
* [`math-argument-out-of-domain`](Rule-Examples-bug-patterns-e-m#math-argument-out-of-domain) - Sqrt, Ln, Log10, ArcSin and similar with a constant argument the function is not defined for, also through a local that always holds it
* [`math-single-overload`](Rule-Examples-bug-patterns-e-m#math-single-overload) - Power on all-Single variable arguments binds the Single overload; the result feeds a Double / Extended variable
* [`member-hides-ancestor-member`](Rule-Examples-bug-patterns-e-m#member-hides-ancestor-member) - Field, variable, constant, method or property hides a member of the same name of an ancestor or of the class a helper extends
* [`memory-op-count-exceeds-buffer`](Rule-Examples-bug-patterns-e-m#memory-op-count-exceeds-buffer) - Move / CopyMemory / MoveMemory / FillChar with a byte count (a literal or SizeOf of a larger variable) larger than the destination buffer. Only variables of known size are judged: scalars and arrays with literal bounds
* [`message-handler-without-inherited`](Rule-Examples-bug-patterns-e-m#message-handler-without-inherited) - Message handler without inherited or default handler
* [`min-max-constant-result`](Rule-Examples-bug-patterns-e-m#min-max-constant-result) - Nested Min / Max with swapped bounds: the result is always the outer bound
* [`misleading-indentation`](Rule-Examples-bug-patterns-e-m#misleading-indentation) - Statement is indented as if it were controlled by the preceding if/while/for but is not -- likely a missing begin/end
* [`missing-inherited-call`](Rule-Examples-bug-patterns-e-m#missing-inherited-call) - Component hook override without inherited
* [`missing-inherited-ctor`](Rule-Examples-bug-patterns-e-m#missing-inherited-ctor) - Constructor without an inherited call
* [`missing-inherited-dtor`](Rule-Examples-bug-patterns-e-m#missing-inherited-dtor) - Destructor without an inherited call
* [`mixed-and-or-without-brackets`](Rule-Examples-bug-patterns-e-m#mixed-and-or-without-brackets) - and and or in one condition without brackets around the and: A or B and C means A or (B and C)
* [`modal-form-not-freed`](Rule-Examples-bug-patterns-e-m#modal-form-not-freed) - A dialog is created with an owner, shown and not freed: every call leaves one more in memory; lint-all only
* [`modal-result-ignored`](Rule-Examples-bug-patterns-e-m#modal-result-ignored) - A dialog has OK and Cancel, and no code looks which one was pressed; lint-all only
* [`modal-window-in-synchronize`](Rule-Examples-bug-patterns-e-m#modal-window-in-synchronize) - Code given to TThread.Synchronize or TThread.Queue opens a window that waits for the user, directly or through calls: other waiting calls and their threads stand still; lint-all only
* [`money-as-float`](Rule-Examples-bug-patterns-e-m#money-as-float) - Money amount held as floating point
* [`move-one-element-too-many`](Rule-Examples-bug-patterns-e-m#move-one-element-too-many) - Move closes the gap of a deleted entry with Count - I instead of Count - I - 1 entries: the last one is read from beyond the end
* [`multiple-loop-jumps`](Rule-Examples-bug-patterns-e-m#multiple-loop-jumps) - A loop with more than one Break or Continue (Sonar S135)
* [`mutable-dictionary-key`](Rule-Examples-bug-patterns-e-m#mutable-dictionary-key) - Dictionary key whose GetHashCode reads a field that can change after the key was added

## bug patterns, N-R

* [`nan-comparison`](Rule-Examples-bug-patterns-n-r#nan-comparison) - A comparison with NaN, whose answer is always the same; use IsNan
* [`nested-comment-marker`](Rule-Examples-bug-patterns-n-r#nested-comment-marker) - Block comment was not closed before the next one of its kind: the code between is commented out
* [`nil-check-after-dereference`](Rule-Examples-bug-patterns-n-r#nil-check-after-dereference) - Reference is dereferenced and only afterwards tested against nil -- either the use is too early or the check is redundant
* [`nil-check-wrong-variable`](Rule-Examples-bug-patterns-n-r#nil-check-wrong-variable) - Nil test after a lookup reads another variable than the one that was assigned
* [`nil-comparison`](Rule-Examples-bug-patterns-n-r#nil-comparison) - Prefer Assigned(X) over 'X = nil' / 'X \<> nil' -- clearer, and correct for method-pointer references.
* [`nil-returning-call-dereferenced`](Rule-Examples-bug-patterns-n-r#nil-returning-call-dereferenced) - Member access on the result of a Find\* routine that returns nil when nothing is found -- store the result and test it first.
* [`nil-test-does-not-leave`](Rule-Examples-bug-patterns-n-r#nil-test-does-not-leave) - Reference tested for nil, the branch does not leave, and it is dereferenced after
* [`nil-then-used`](Rule-Examples-bug-patterns-n-r#nil-then-used) - Reference used where it is nil on every path: after X:= nil, in the then branch of X = nil
* [`non-ascii-literal-in-ansi-file`](Rule-Examples-bug-patterns-n-r#non-ascii-literal-in-ansi-file) - A string literal with a character outside ASCII in a file without a byte order mark: its value depends on the code page of the computer that compiles
* [`noreturn-contract`](Rule-Examples-bug-patterns-n-r#noreturn-contract) - Code after a call to a noreturn routine, or a routine that never returns and is not declared noreturn
* [`not-comparison-precedence`](Rule-Examples-bug-patterns-n-r#not-comparison-precedence) - 'not A = B' parses as '(not A) = B' -- likely a bug; write 'not (A = B)'.
* [`not-implemented-stub`](Rule-Examples-bug-patterns-n-r#not-implemented-stub) - A routine whose whole body raises "not implemented" (the message says so, or the class is ENotImplemented): every call fails at run time. Virtual methods, "not supported" messages and a raise in one branch of a longer body are not reported
* [`not-in-precedence`](Rule-Examples-bug-patterns-n-r#not-in-precedence) - 'not X in S' parses as '(not X) in S' -- almost certainly a bug; write 'not (X in S)'.
* [`null-compare`](Rule-Examples-bug-patterns-n-r#null-compare) - Variant compared with Null using = or \<> instead of VarIsNull
* [`off-by-one-count`](Rule-Examples-bug-patterns-n-r#off-by-one-count) - 'for I := 0 to X.Count/Length(X)' runs one past the end -- use 'to X.Count - 1' (or 'to High(X)').
* [`onchange-assigns-own-control`](Rule-Examples-bug-patterns-n-r#onchange-assigns-own-control) - A change handler (OnChange, Properties.OnChange, OnClick of a check box) assigns the control that raised it without a compare-first test or a re-entry guard
* [`operand-applied-twice`](Rule-Examples-bug-patterns-n-r#operand-applied-twice) - The updated variable is added to itself again: Total:= Total + X + Total
* [`overflow-before-widening`](Rule-Examples-bug-patterns-n-r#overflow-before-widening) - Integer product computed in 32 bits and widened afterwards -- it can overflow before the assignment; cast an operand first (Int64(A) \* B) (CWE-190).
* [`overflow-test-after-arithmetic`](Rule-Examples-bug-patterns-n-r#overflow-test-after-arithmetic) - An overflow test on the result of the arithmetic (`A + B \< A`): it never fires when the sum is wider than the operands, and with overflow checks on the sum raises first
* [`override-reads-field-set-later`](Rule-Examples-bug-patterns-n-r#override-reads-field-set-later) - A base constructor calls an override that reads a field its own constructor sets later, behind inherited; lint-all only
* [`owning-record-copied`](Rule-Examples-bug-patterns-n-r#owning-record-copied) - Record that frees a resource is copied with := -- both copies free the same resource
* [`parallel-for-shared-write`](Rule-Examples-bug-patterns-n-r#parallel-for-shared-write) - Parallel loop or task-in-loop body writes a variable declared outside it without a lock -- the iterations race
* [`parser-error`](Rule-Examples-bug-patterns-n-r#parser-error) - Syntax error: parser failed to recognize this construct
* [`path-concat-without-delimiter`](Rule-Examples-bug-patterns-n-r#path-concat-without-delimiter) - A folder name without trailing path delimiter is joined to a file or folder name with +, giving a name with the delimiter missing (Dir + 'file.txt' reads 'Dirfile.txt'). Use TPath.Combine(Dir, Name) or IncludeTrailingPathDelimiter(Dir) + Name.
* [`pchar-address-compare`](Rule-Examples-bug-patterns-n-r#pchar-address-compare) - PChar(A) = PChar(B) compares addresses, not texts
* [`pchar-of-temporary`](Rule-Examples-bug-patterns-n-r#pchar-of-temporary) - PChar of a temporary string is stored or posted
* [`pos-arguments-swapped`](Rule-Examples-bug-patterns-n-r#pos-arguments-swapped) - The searched-for part comes FIRST in Pos/PosEx/StartsStr/EndsStr and relatives; here a string literal is passed as the text to search, so the arguments look swapped (the call is only true when both are equal). Write Pos('literal', Variable).
* [`pp-unresolved-if`](Rule-Examples-bug-patterns-n-r#pp-unresolved-if) - $IF names a constant the index cannot resolve -- the directive was taken as False, so the wrong branch (and include) may be indexed
* [`processmessages-in-handler`](Rule-Examples-bug-patterns-n-r#processmessages-in-handler) - Application.ProcessMessages directly in an event handler
* [`processmessages-in-loop`](Rule-Examples-bug-patterns-n-r#processmessages-in-loop) - Application.ProcessMessages inside a loop lets other handlers (including this one) run mid-loop; move the work to a thread or use a timer, or guard against re-entry.
* [`property-reads-other-field`](Rule-Examples-bug-patterns-n-r#property-reads-other-field) - Property reads one field and writes another one that belongs to a different property
* [`property-references-itself`](Rule-Examples-bug-patterns-n-r#property-references-itself) - A property's read/write accessor is the property itself -- infinite recursion
* [`queue-nil-in-package`](Rule-Examples-bug-patterns-n-r#queue-nil-in-package) - TThread.Queue(nil, ...) in a package unit
* [`raise-bare-exception`](Rule-Examples-bug-patterns-n-r#raise-bare-exception) - Raising the root Exception class -- raise a specific subclass so callers can handle it selectively.
* [`raise-in-destructor`](Rule-Examples-bug-patterns-n-r#raise-in-destructor) - raise inside a destructor -- an exception during cleanup aborts the rest of the teardown and leaks
* [`raise-in-except-without-inner`](Rule-Examples-bug-patterns-n-r#raise-in-except-without-inner) - raise of a new exception built from E.Message / E.ClassName inside an except handler without passing E as the inner exception (use Exception.RaiseOuterException)
* [`raise-in-finally`](Rule-Examples-bug-patterns-n-r#raise-in-finally) - raise inside a finally block masks the in-flight exception
* [`raise-in-hash-or-tostring`](Rule-Examples-bug-patterns-n-r#raise-in-hash-or-tostring) - A raise that can escape an overridden Equals, GetHashCode or ToString (not inside the try part of a try..except, not in a nested routine or anonymous method)
* [`random-constant-range`](Rule-Examples-bug-patterns-n-r#random-constant-range) - Random(0), Random(1) or RandomRange over one value: the result is always the same
* [`randomize-in-loop`](Rule-Examples-bug-patterns-n-r#randomize-in-loop) - Randomize inside a loop
* [`raw-record-write`](Rule-Examples-bug-patterns-n-r#raw-record-write) - Record with alignment holes or pointers written to a file, stream or pipe as raw bytes
* [`record-key-compared-as-bytes`](Rule-Examples-bug-patterns-n-r#record-key-compared-as-bytes) - Dictionary with a record key and no comparer: strings and alignment holes are compared as bytes
* [`recursive-delete-of-root-folder`](Rule-Examples-bug-patterns-n-r#recursive-delete-of-root-folder) - TDirectory.Delete(.., True) or DelTree on a shared root folder itself: the temp, home or documents folder, the current folder, the folder of the program, a drive root or a Windows folder (CWE-73). Reported only when the argument is such a folder, directly or through a local variable assigned once
* [`regex-class-suspicious-range`](Rule-Examples-bug-patterns-n-r#regex-class-suspicious-range) - Regular-expression character-class range spans characters of different kinds (\[A-z], \[a-Z], \[+-.]) -- it silently matches punctuation too
* [`registry-read-needs-admin`](Rule-Examples-bug-patterns-n-r#registry-read-needs-admin) - A key of HKEY\_LOCAL\_MACHINE or HKEY\_CLASSES\_ROOT is opened for writing and only read: without administrator rights OpenKey fails
* [`repeated-else-if-condition`](Rule-Examples-bug-patterns-n-r#repeated-else-if-condition) - The same condition repeats in an if/else-if chain -- the later branch is unreachable
* [`repeated-word`](Rule-Examples-bug-patterns-n-r#repeated-word) - A small word written twice in a row in a comment or a text: the the
* [`replace-without-effect`](Rule-Examples-bug-patterns-n-r#replace-without-effect) - Replacement with an empty pattern, or of a text by itself: the result is the input
* [`reraise-loses-stack`](Rule-Examples-bug-patterns-n-r#reraise-loses-stack) - 'raise E;' resets the stack trace -- use a bare 'raise;' to re-raise and preserve the original origin.
* [`reserved-word-identifier`](Rule-Examples-bug-patterns-n-r#reserved-word-identifier) - Reserved word used as a variable, field, parameter, constant or type name (dcc E2029)
* [`rtl-result-discarded`](Rule-Examples-bug-patterns-n-r#rtl-result-discarded) - Result of an RTL function, or of a library function proven to do nothing else, is dropped: Trim(S); IncDay(D); S.Replace(..);

## bug patterns, S-Z

* [`same-call-twice-in-a-row`](Rule-Examples-bug-patterns-s-z#same-call-twice-in-a-row) - The same call with the same arguments stands twice in a row
* [`same-variable-two-var-params`](Rule-Examples-bug-patterns-s-z#same-variable-two-var-params) - One variable passed to two parameters that can change it
* [`screen-cursor-not-restored`](Rule-Examples-bug-patterns-s-z#screen-cursor-not-restored) - Screen.Cursor set to a busy cursor and not restored in a finally: an exception or Exit leaves the hourglass on
* [`self-as-interface-in-constructor`](Rule-Examples-bug-patterns-s-z#self-as-interface-in-constructor) - Self handed out as an interface while construction can still free the object
* [`self-assignment`](Rule-Examples-bug-patterns-s-z#self-assignment) - 'X := X' is a no-op self-assignment -- likely a copy-paste error.
* [`self-free-in-event-handler`](Rule-Examples-bug-patterns-s-z#self-free-in-event-handler) - A form frees itself in its own event handler -- the VCL still uses the object after the handler returns; use Release
* [`self-nil-test`](Rule-Examples-bug-patterns-s-z#self-nil-test) - Self tested for nil in a virtual method, where it never is nil
* [`setlength-uninitialized-read`](Rule-Examples-bug-patterns-s-z#setlength-uninitialized-read) - A local string (string, AnsiString, RawByteString, UTF8String, WideString) read whole (X := S, Exit(S)) by the statement right after the SetLength(S, N) that first sized it: SetLength does not clear the characters it adds, so the value is heap garbage (CWE-908). Needs --db; declared types only; dynamic arrays are zero-filled by the RTL and not reported. Fill the string first or build it directly
* [`shift-count-out-of-range`](Rule-Examples-bug-patterns-s-z#shift-count-out-of-range) - Shift count is not smaller than the operand width: a 32-bit value shifted by 32 or more (64-bit: 64 or more) does not give 0 -- the CPU masks the count, so the result is wrong (CWE-1335). Cast the operand first: Int64(X) shl N.
* [`sizeof-managed-type`](Rule-Examples-bug-patterns-s-z#sizeof-managed-type) - SizeOf of a string / dynamic array / interface variable is the size of its POINTER (4 or 8), not of the data it refers to: used as a byte count it copies, fills or streams the wrong amount (CWE-467). Use Length(X) \* SizeOf(\<element>).
* [`sleep-in-vcl`](Rule-Examples-bug-patterns-s-z#sleep-in-vcl) - Sleep() on the main thread freezes the VCL UI. Use TTimer for delays or TThread.Sleep in a background thread.
* [`source-utf8-without-bom`](Rule-Examples-bug-patterns-s-z#source-utf8-without-bom) - UTF-8 text in a unit without a byte order mark: dcc reads it in the ANSI code page and string literals compile garbled
* [`sql-add-without-clear`](Rule-Examples-bug-patterns-s-z#sql-add-without-clear) - SQL.Add on a query whose SQL is not cleared before the first Add of the routine, followed by Open / ExecSQL / Execute / Prepare: the text is appended to the previous statement. Not reported for a parameter, a freshly created local or inside a with block
* [`sql-cursor-not-closed`](Rule-Examples-bug-patterns-s-z#sql-cursor-not-closed) - Firebird cursor that is opened and never closed
* [`sql-date-primary-key`](Rule-Examples-bug-patterns-s-z#sql-date-primary-key) - SQL primary key is a date or a time
* [`sql-foreign-key-missing`](Rule-Examples-bug-patterns-s-z#sql-foreign-key-missing) - SQL column is named after the key of another table and has no foreign key
* [`sql-hidden-exception`](Rule-Examples-bug-patterns-s-z#sql-hidden-exception) - Firebird WHEN ANY DO handler that does nothing hides every error
* [`sql-insert-without-columns`](Rule-Examples-bug-patterns-s-z#sql-insert-without-columns) - SQL INSERT without a column list depends on the column order of the table
* [`sql-join-without-condition`](Rule-Examples-bug-patterns-s-z#sql-join-without-condition) - SQL FROM lists two tables and no condition joins them
* [`sql-joined-without-space`](Rule-Examples-bug-patterns-s-z#sql-joined-without-space) - Two joined SQL strings have no blank between the words
* [`sql-like-leading-wildcard`](Rule-Examples-bug-patterns-s-z#sql-like-leading-wildcard) - SQL LIKE pattern that begins with a wildcard cannot use an index
* [`sql-list-in-column`](Rule-Examples-bug-patterns-s-z#sql-list-in-column) - SQL column holds a list of values in one text
* [`sql-null-comparison`](Rule-Examples-bug-patterns-s-z#sql-null-comparison) - SQL text compares with NULL by = or \<>, or has NULL in a NOT IN list: never true
* [`sql-random-order`](Rule-Examples-bug-patterns-s-z#sql-random-order) - SQL ORDER BY of a random value sorts the whole table
* [`sql-table-without-primary-key`](Rule-Examples-bug-patterns-s-z#sql-table-without-primary-key) - SQL table is created without a primary key
* [`sql-unused-variable`](Rule-Examples-bug-patterns-s-z#sql-unused-variable) - Firebird procedure variable that is never used
* [`sql-update-delete-without-where`](Rule-Examples-bug-patterns-s-z#sql-update-delete-without-where) - UPDATE/DELETE literal without a WHERE clause changes every row -- add a WHERE, or mark an intended full-table statement with dl:ok.
* [`start-value-lost-in-trygetvalue`](Rule-Examples-bug-patterns-s-z#start-value-lost-in-trygetvalue) - V:= 1; Map.TryGetValue(Key, V); -- a missing key writes Default(T), the start value is lost
* [`stat-gated-destructive`](Rule-Examples-bug-patterns-s-z#stat-gated-destructive) - Destructive act gated on a file-existence check (a failed stat answers False)
* [`stream-position-not-reset`](Rule-Examples-bug-patterns-s-z#stream-position-not-reset) - A local memory stream is written and then read (LoadFromStream, Read\*, CopyFrom) with no Position := 0, Seek or Clear between: the read starts at the end
* [`stream-read-result-ignored`](Rule-Examples-bug-patterns-s-z#stream-read-result-ignored) - TStream.Read/Write result ignored -- a short transfer goes unnoticed; check the returned count or use ReadBuffer/WriteBuffer.
* [`string-equality-comparison`](Rule-Examples-bug-patterns-s-z#string-equality-comparison) - String compared with = -- consider SameText/SameStr semantics
* [`string-index-base`](Rule-Examples-bug-patterns-s-z#string-index-base) - String positions are 1-based: Delete with index 0 deletes nothing, and Pos never returns -1 (it returns 0 for not found), so a comparison with -1 is always the same answer. Use 1 as the first index and compare Pos with 0.
* [`stringlist-objects-leak`](Rule-Examples-bug-patterns-s-z#stringlist-objects-leak) - Object stored in a string list that does not own its objects
* [`stringlist-unsorted`](Rule-Examples-bug-patterns-s-z#stringlist-unsorted) - Find or Duplicates used on a string list that is never sorted
* [`swap-without-temp`](Rule-Examples-bug-patterns-s-z#swap-without-temp) - A := B; B := A does not swap -- A is already overwritten, so B is assigned to itself. Use a temporary.
* [`synchronize-in-destructor`](Rule-Examples-bug-patterns-s-z#synchronize-in-destructor) - Synchronize called from the destructor of a thread class
* [`syntax-error`](Rule-Examples-bug-patterns-s-z#syntax-error) - Source has a syntax error
* [`task-captures-modified-local`](Rule-Examples-bug-patterns-s-z#task-captures-modified-local) - An anonymous method dispatched to a task or thread captures a local that the routine assigns again after the dispatch (the capture is shared, not copied)
* [`task-exception-unobserved`](Rule-Examples-bug-patterns-s-z#task-exception-unobserved) - TTask started with an unguarded body and never waited or read -- an exception raised in it is lost without a trace
* [`thread-configured-after-start`](Rule-Examples-bug-patterns-s-z#thread-configured-after-start) - A member of a thread created running (Create(False)) is assigned after the Create -- Execute may already read it; create suspended, configure, then Start; needs an index for the TThread ancestry
* [`thread-loop-without-terminated`](Rule-Examples-bug-patterns-s-z#thread-loop-without-terminated) - Loop in a thread's Execute path never tests Terminated
* [`thread-start-in-constructor`](Rule-Examples-bug-patterns-s-z#thread-start-in-constructor) - Start or Resume called inside a constructor of a TThread descendant -- Execute runs before a descendant's constructor finishes; inherited Create(False) alone is safe (AfterConstruction starts it); needs an index
* [`thread-unsafe-increment`](Rule-Examples-bug-patterns-s-z#thread-unsafe-increment) - Thread code increments a global or class var without a lock -- concurrent Inc/Dec lose updates; use TInterlocked
* [`thread-use-after-free-on-terminate`](Rule-Examples-bug-patterns-s-z#thread-use-after-free-on-terminate) - Thread used after Start although it frees itself on termination
* [`thread-writes-global-unlocked`](Rule-Examples-bug-patterns-s-z#thread-writes-global-unlocked) - A unit-level variable written (G := .., SetLength, Include, ..) in Execute of a class the index proves descends from TThread, or in a routine of the same unit Execute reaches (plain, Self and inherited calls, objects of the unit, overrides, nested routines), with no lock on the path: the threads race on it (CWE-362). Inc / Dec / G := G + e are thread-unsafe-increment; anonymous-method (Synchronize / Queue) bodies are not followed. Needs --db
* [`threadvar-managed`](Rule-Examples-bug-patterns-s-z#threadvar-managed) - threadvar of a managed type is never finalized
* [`transaction-without-rollback`](Rule-Examples-bug-patterns-s-z#transaction-without-rollback) - Transaction is started and committed but never rolled back
* [`try-except-swallowed`](Rule-Examples-bug-patterns-s-z#try-except-swallowed) - try..except swallows the exception (no raise/log)
* [`ui-access-in-thread`](Rule-Examples-bug-patterns-s-z#ui-access-in-thread) - UI access (.Caption :=, .SetFocus, Application.ProcessMessages, ...) in thread code named in the same file: Execute of a class whose ancestry in that file reaches a \*thread\* name, or a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future or TParallel.For; never needs an index
* [`ui-call-in-console-or-service`](Rule-Examples-bug-patterns-s-z#ui-call-in-console-or-service) - Dialog call proven reachable from a console program's main block or a Windows service method
* [`ui-call-reachable-in-console-or-service`](Rule-Examples-bug-patterns-s-z#ui-call-reachable-in-console-or-service) - Dialog reachable from a console program or a Windows service through other units (index walk: interface / virtual dispatch, any depth, initialization sections)
* [`ui-handler-reaches-blocking-wait`](Rule-Examples-bug-patterns-s-z#ui-handler-reaches-blocking-wait) - An event of a form reaches Sleep, WaitFor or a similar wait through other routines -- the window stands still
* [`unbalanced-begin-end`](Rule-Examples-bug-patterns-s-z#unbalanced-begin-end) - Unbalanced begin/end
* [`unchecked-conversion`](Rule-Examples-bug-patterns-s-z#unchecked-conversion) - User input (a control's Text, a grid cell, ParamStr) is converted straight away: invalid text raises EConvertError. Use TryStrToInt/StrToIntDef (TryStrToFloat, TryStrToDate ...) or wrap the conversion in a try..except that tells the user what is wrong.
* [`unconditional-recursion`](Rule-Examples-bug-patterns-s-z#unconditional-recursion) - Routine calls itself on every path -- it recurses until the stack overflows
* [`unrelated-class-cast`](Rule-Examples-bug-patterns-s-z#unrelated-class-cast) - Hard cast between two classes neither of which descends from the other
* [`unsafe-typecast-without-is`](Rule-Examples-bug-patterns-s-z#unsafe-typecast-without-is) - Hard cast TFoo(x) of an object reference with no guarding 'x is TFoo'; with a 1.44 index (ref\_types) also T(a.b) and T(F(x)), and only when the index and the library prove both ends are classes and the cast narrows (no record casts, no upcasts)
* [`unsigned-compare-always-true`](Rule-Examples-bug-patterns-s-z#unsigned-compare-always-true) - Unsigned value compared with 0 or with its own type maximum (>= 0 / \<= 255 on a Byte are always true, \< 0 / > 255 always false) -- the test can never decide anything; check for a signed/unsigned mix-up.
* [`unsigned-loop-wraps-at-zero`](Rule-Examples-bug-patterns-s-z#unsigned-loop-wraps-at-zero) - A for loop with an unsigned counter that ends at X - 1: for X = 0 it runs through the whole range of the type
* [`uppercase-compare-always-false`](Rule-Examples-bug-patterns-s-z#uppercase-compare-always-false) - UpperCase/LowerCase(...) compared to a literal in the opposite case -- the two can NEVER be equal, so '=' is always False and '\<>' always True. Correct the literal's case to match the conversion (or use SameText if a case-insensitive match was intended).
* [`uppercase-compare`](Rule-Examples-bug-patterns-s-z#uppercase-compare) - UpperCase/LowerCase(...) compared to a string literal allocates a new string on every evaluation -- SameText compares in place and is clearer. (The literal's case agrees with the conversion here, so the comparison is correct; a literal in the OPPOSITE case is reported separately as uppercase-compare-always-false.)
* [`user-input-inside-transaction`](Rule-Examples-bug-patterns-s-z#user-input-inside-transaction) - Application.ProcessMessages or a dialog lets the user click while a database transaction is open, directly or through calls
* [`variant-record-punning`](Rule-Examples-bug-patterns-s-z#variant-record-punning) - A field of a variant record read through the variable, field or Self that last wrote ANOTHER branch of the same variant part (on some path of the routine): the branches share storage, so the read reinterprets the bytes written -- type punning; needs the index (variant\_path, 1.63)
* [`virtual-method-in-constructor`](Rule-Examples-bug-patterns-s-z#virtual-method-in-constructor) - Virtual/dynamic method called from a constructor
* [`wait-while-holding-lock`](Rule-Examples-bug-patterns-s-z#wait-while-holding-lock) - Blocking call (Synchronize, WaitFor, Sleep, SendMessage, dialog) while a lock is held -- risk of deadlock
* [`waitfor-synchronize-deadlock`](Rule-Examples-bug-patterns-s-z#waitfor-synchronize-deadlock) - A wait for a thread that calls Synchronize where nothing serves it: WaitForSingleObject on the main thread, or WaitFor in a worker that holds a lock the main thread waits for; lint-all only
* [`warnings-off-not-restored`](Rule-Examples-bug-patterns-s-z#warnings-off-not-restored) - Warnings switched off and never switched back on in the file
* [`with-hides-outer-symbol`](Rule-Examples-bug-patterns-s-z#with-hides-outer-symbol) - A bare name inside a with body binds to the with-target while an outer scope declares the same name -- the compiler never warns
* [`with-takes-newer-member`](Rule-Examples-bug-patterns-s-z#with-takes-newer-member) - Inside with a name means a member that TRect, TPoint or TSize has since Delphi XE2 (Width, Height, Size, Location), and an outer scope declares the same name: older code meant that one
* [`write-to-read-only-open`](Rule-Examples-bug-patterns-s-z#write-to-read-only-open) - Write to a file or a registry key that was opened for reading only
* [`wrong-size-memory-op`](Rule-Examples-bug-patterns-s-z#wrong-size-memory-op) - Byte count does not match the buffer: SizeOf of the pointer instead of its pointee, Length of a string without the character size, or FillChar over a managed variable (CWE-805).
* [`xor-used-as-power`](Rule-Examples-bug-patterns-s-z#xor-used-as-power) - `2 xor 8` or `10 xor 3` where a power was meant

## complexity

* [`boolean-expression-complexity`](Rule-Examples-complexity#boolean-expression-complexity) - Boolean expression has more than N and/or/xor operators
* [`case-with-too-few-branches`](Rule-Examples-complexity#case-with-too-few-branches) - case has fewer than N branches -- an if is clearer
* [`class-too-large`](Rule-Examples-complexity#class-too-large) - A class whose method implementations add up to more than 1500 lines (threshold class-too-large): the sum over every Class.Method of the unit, nested classes counted under their own path; short Get\*/Set\* accessors (at most 6 lines) are not counted, and a class whose methods are 90 % or more such accessors (class-too-large.accessor-pct) is a generated data class and is skipped. Records, helpers, interfaces and object types are not classes here. Split the class
* [`cognitive-complexity`](Rule-Examples-complexity#cognitive-complexity) - Cognitive complexity is too high (nesting-weighted)
* [`cyclomatic-complexity`](Rule-Examples-complexity#cyclomatic-complexity) - Cyclomatic complexity is too high
* [`deep-nesting`](Rule-Examples-complexity#deep-nesting) - Nesting is too deep
* [`duplicate-code`](Rule-Examples-complexity#duplicate-code) - Duplicated code block detected (Type-2, renamed-identifier tolerant)
* [`inline-on-large-routine`](Rule-Examples-complexity#inline-on-large-routine) - inline on a long or try-containing routine -- the compiler will not inline it or code bloat outweighs the gain
* [`large-stack-local`](Rule-Examples-complexity#large-stack-local) - Local variable is very large -- it can overflow the thread stack; allocate it on the heap
* [`method-too-long`](Rule-Examples-complexity#method-too-long) - Routine body is too long
* [`missing-begin-update`](Rule-Examples-complexity#missing-begin-update) - Items are added to a visual list in a loop without BeginUpdate; wrap the loop in BeginUpdate / try..finally EndUpdate to avoid a repaint per item.
* [`nested-try-depth`](Rule-Examples-complexity#nested-try-depth) - A try statement nested more than three deep inside other try statements: the 4th level reports (deeper ones do not repeat). Move the inner levels into their own routines
* [`nested-try-except`](Rule-Examples-complexity#nested-try-except) - try..except nested directly in the try body or the except handler of another try..except (Sonar S1141) -- move the inner one into its own routine so each routine handles one failure path. OFF by default: mostly style.
* [`routine-nesting-depth`](Rule-Examples-complexity#routine-nesting-depth) - A routine nested inside more than max\_depth (2) routines, or a routine that directly nests more than max\_nested (6) routines. Anonymous methods and forward declarations are not counted. Move the helpers out
* [`setlength-in-loop`](Rule-Examples-complexity#setlength-in-loop) - SetLength(A, Length(A) + 1) in a loop reallocates and copies the array on every iteration; size it once up front or grow it in larger steps.
* [`too-many-exit-points`](Rule-Examples-complexity#too-many-exit-points) - Routine has too many Exit statements
* [`too-many-locals`](Rule-Examples-complexity#too-many-locals) - Routine has too many local variables
* [`too-many-parameters`](Rule-Examples-complexity#too-many-parameters) - Routine has too many parameters
* [`unit-too-large`](Rule-Examples-complexity#unit-too-large) - Unit exceeds N source lines

## concurrency

* [`com-in-thread-without-coinitialize`](Rule-Examples-concurrency#com-in-thread-without-coinitialize) - Code that runs on a worker thread (Execute of a TThread descendant, an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db
* [`monitor-wait-not-in-loop`](Rule-Examples-concurrency#monitor-wait-not-in-loop) - TMonitor.Wait or a TConditionVariableCS / TConditionVariableMutex WaitFor with no while / repeat around it: a spurious or timed-out wake-up goes on as if the condition held
* [`object-freed-while-task-runs`](Rule-Examples-concurrency#object-freed-while-task-runs) - A local object used by the code of a TTask or an anonymous thread is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db
* [`shared-database-component-in-thread`](Rule-Examples-concurrency#shared-database-component-in-thread) - Code that runs on a worker thread uses a connection or dataset (TCustomConnection, TDataSet descendant) of a data module or form reached through a unit-level variable, with no lock: a connection and its datasets serve one thread at a time (CWE-362). Reading Params or ConnectionDefName to open an own connection is not reported. A thread that is the only user of the module is safe, which the code cannot show. Needs --db
* [`task-synchronize-deadlock`](Rule-Examples-concurrency#task-synchronize-deadlock) - A form or frame method waits (TParallel.For, Wait, Value, TTask.WaitForAll / WaitForAny without a time limit) for a task whose code calls TThread.Synchronize: the main thread cannot run the call it waits for (CWE-833). Silent when the project sets a pool Interactive. Needs --db
* [`thread-execute-called-directly`](Rule-Examples-concurrency#thread-execute-called-directly) - Execute of a TThread descendant is called like a plain method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: inherited Execute and a call through Self. Needs --db
* [`thread-not-waited-for`](Rule-Examples-concurrency#thread-not-waited-for) - A thread is started and nobody waits for it before the program ends: it can use what is freed already, or begin after the memory manager is gone
* [`thread-resume-suspend`](Rule-Examples-concurrency#thread-resume-suspend) - TThread.Resume / Suspend are deprecated since Delphi 2010: a suspended thread keeps its locks. Start the thread with Start and let it wait on a TEvent.
* [`threadvar-set-in-initialization`](Rule-Examples-concurrency#threadvar-set-in-initialization) - A threadvar is assigned only in the initialization section and read by a routine of the unit: initialization runs on the main thread, so every other thread reads the default (CWE-665). Needs --db
* [`waitfor-result-ignored`](Rule-Examples-concurrency#waitfor-result-ignored) - The TWaitResult of WaitFor(\<timeout>) is discarded: a timeout or an abandoned wait goes unnoticed (CWE-252). Test the result (= wrSignaled).

## data flow

* [`constant-return`](Rule-Examples-data-flow#constant-return) - Function whose every assignment to Result is the same literal
* [`dead-store-before-out-arg`](Rule-Examples-data-flow#dead-store-before-out-arg) - Value overwritten by an out argument before it is read; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method
* [`double-free`](Rule-Examples-data-flow#double-free) - Object freed twice on a path with no reassignment between (double free)
* [`function-result-not-set`](Rule-Examples-data-flow#function-result-not-set) - Function Result not assigned on every path
* [`local-only-out-arg`](Rule-Examples-data-flow#local-only-out-arg) - Local that only receives out arguments and is read nowhere; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method
* [`loop-var-after-loop`](Rule-Examples-data-flow#loop-var-after-loop) - Loop variable used after the loop
* [`managed-result-read-first`](Rule-Examples-data-flow#managed-result-read-first) - Result of a string, dynamic array, interface or Variant function read before it is set
* [`maybe-object-leak`](Rule-Examples-data-flow#maybe-object-leak) - Created object may leak: some path does not free it or hand it over
* [`maybe-used-before-assignment`](Rule-Examples-data-flow#maybe-used-before-assignment) - Variable may be used before assignment: some path to the use assigns it and another does not
* [`not-assigned-interface`](Rule-Examples-data-flow#not-assigned-interface) - Interface variable dereferenced before assignment (nil interface call)
* [`object-leak`](Rule-Examples-data-flow#object-leak) - Created object is lost: no path frees it, stores it or hands it over
* [`out-param-not-set`](Rule-Examples-data-flow#out-param-not-set) - out parameter not assigned on every path
* [`overwrite-before-read`](Rule-Examples-data-flow#overwrite-before-read) - Value overwritten before it is read
* [`result-record-field-not-set`](Rule-Examples-data-flow#result-record-field-not-set) - A function returns a record with a number, Boolean, enumeration, pointer or object field it did not set, and code of the project reads that field; lint-all only
* [`used-before-assignment`](Rule-Examples-data-flow#used-before-assignment) - Variable used before assignment: no path to the use assigns it; with an index (ref\_types) also a local passed by value or const to a method before it is assigned (1.52 EX1: folded in from by-value-arg-before-assignment); param case-else-assumed-exhaustive (1 = a case without else is assumed to match; default 0)
* [`write-only-local`](Rule-Examples-data-flow#write-only-local) - Local assigned but never read

## dead code

* [`boolean-comparison-true`](Rule-Examples-dead-code#boolean-comparison-true) - Redundant comparison with boolean literal (use the expression directly)
* [`boolean-result-returned-directly`](Rule-Examples-dead-code#boolean-result-returned-directly) - Redundant if/else assigning True/False to Result. Write 'Result := \<cond>' (or 'Result := not \<cond>') directly.
* [`case-same-branches`](Rule-Examples-dead-code#case-same-branches) - Case branches have identical bodies -- merge the labels or the branches are a copy-paste error
* [`command-does-nothing`](Rule-Examples-dead-code#command-does-nothing) - Button or menu item without a click event, Action, ModalResult or use in code: the user clicks and nothing happens
* [`commented-out-code`](Rule-Examples-dead-code#commented-out-code) - Comment appears to be commented-out code (assignment, call, if or for); an example indented under the prose of its comment block and a comment in a DB-RAD generated routine are not reported
* [`dfm-component-unused`](Rule-Examples-dead-code#dfm-component-unused) - Non-visual form-file component that no form-file property links, that binds no event, that no code names and that no string looks up (FindComponent); lint-all only
* [`function-result-ignored`](Rule-Examples-dead-code#function-result-ignored) - Result of a same-unit function call is discarded
* [`function-result-never-used`](Rule-Examples-dead-code#function-result-never-used) - No call of a function uses its result: a failure goes unseen, or the function is a procedure; lint-all only
* [`hanging-handler`](Rule-Examples-dead-code#hanging-handler) - Event-handler-shaped method bound in no form file and assigned or called nowhere in code
* [`identical-then-else`](Rule-Examples-dead-code#identical-then-else) - then and else branches are identical
* [`identity-op`](Rule-Examples-dead-code#identity-op) - Identity operation (x+0, x-0, x\*1, x div 1, x shl 0 ...) has no effect or is a constant -- drop it or write the intended value.
* [`needless-exit`](Rule-Examples-dead-code#needless-exit) - Exit as the last statement of a routine does nothing -- remove it
* [`nonminimal-bool`](Rule-Examples-dead-code#nonminimal-bool) - Negated comparison can be written without not: use \<> for not (A = B), = for not (A \<> B), A not in S for not (A in S).
* [`override-only-inherited`](Rule-Examples-dead-code#override-only-inherited) - Override that only calls inherited
* [`own-routine-without-caller`](Rule-Examples-dead-code#own-routine-without-caller) - A routine in the interface section has no caller in this project
* [`redundant-as-tobject`](Rule-Examples-dead-code#redundant-as-tobject) - Redundant 'as TObject' cast - every Delphi object is already a TObject
* [`redundant-cast`](Rule-Examples-dead-code#redundant-cast) - Cast of a value to the type it already has (no-op); with a 1.44 index (ref\_types) also T(a.b), T(F(x)) and x as T, and the index overrules the per-file type map
* [`redundant-continue-exit`](Rule-Examples-dead-code#redundant-continue-exit) - Continue or Exit as the last statement of a loop or routine does nothing -- remove it
* [`redundant-not-not`](Rule-Examples-dead-code#redundant-not-not) - Double negation 'not not X' -- simplify to X.
* [`redundant-parentheses`](Rule-Examples-dead-code#redundant-parentheses) - Redundant parentheses around a single term or nested parens
* [`referenced-never-set`](Rule-Examples-dead-code#referenced-never-set) - Private field is read but never assigned
* [`unconnected-control`](Rule-Examples-dead-code#unconnected-control) - Input control that has no event, no Action, no binding and no code reference
* [`unneeded-forward-declaration`](Rule-Examples-dead-code#unneeded-forward-declaration) - Forward declaration that is not needed
* [`unused-label`](Rule-Examples-dead-code#unused-label) - A label declared in a `label` section that no goto of the unit jumps to
* [`unused-local`](Rule-Examples-dead-code#unused-local) - Local variable is never used
* [`unused-loop-variable`](Rule-Examples-dead-code#unused-loop-variable) - for-loop counter is never used in the body -- the loop only repeats; check the intent
* [`unused-parameter`](Rule-Examples-dead-code#unused-parameter) - Parameter is never used
* [`unused-type-parameter`](Rule-Examples-dead-code#unused-type-parameter) - A generic type parameter that nothing uses
* [`useless-format`](Rule-Examples-dead-code#useless-format) - Format('%s', \[X]) just converts X to a string -- use X directly (or a string conversion) instead of formatting.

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

* [`comment-names-missing-member`](Rule-Examples-documentation#comment-names-missing-member) - A comment names Class.Member and the class has no such member (renamed, moved or removed)
* [`doc-cref-unresolved`](Rule-Examples-documentation#doc-cref-unresolved) - A cref in a doc comment names a type or member that is declared nowhere (renamed or removed)
* [`doc-drift`](Rule-Examples-documentation#doc-drift) - DocInsight comment has drifted from the code it documents (--fix repairs the mechanically-safe subset)
* [`doc-engine-refresh`](Rule-Examples-documentation#doc-engine-refresh) - Engine-written doc text (managed facts block or marked \<summary>) is behind the index -- run lint --fix or document --apply to refresh it
* [`doc-example-does-not-compile`](Rule-Examples-documentation#doc-example-does-not-compile) - An example in a doc comment that is marked checked="true" does not compile against the project
* [`doc-malformed-summary`](Rule-Examples-documentation#doc-malformed-summary) - Doc summary opens like a declaration (procedure Foo(...)) instead of a description
* [`doc-orphan-block`](Rule-Examples-documentation#doc-orphan-block) - Managed facts block is attached to no declaration -- a previous --apply stacked it above an existing block
* [`doc-param-no-description`](Rule-Examples-documentation#doc-param-no-description) - A \<param> tag is present but has no description -- the parameter's meaning is still undocumented
* [`doc-param-not-in-signature`](Rule-Examples-documentation#doc-param-not-in-signature) - A \<param> tag names a parameter the routine does not declare
* [`doc-placeholder`](Rule-Examples-documentation#doc-placeholder) - Doc summary is a template placeholder (Summary here ...), not a description
* [`missing-doc`](Rule-Examples-documentation#missing-doc) - Public declaration has no DocInsight doc-comment
* [`param-name-mismatch`](Rule-Examples-documentation#param-name-mismatch) - Implementation parameter named differently from the declaration it implements; Help Insight and \<param> doc comments show the declared name

## field repo

* [`repo-constraint-without-message`](Rule-Examples-field-repo#repo-constraint-without-message) - UNIQUE, CHECK or foreign-key constraint without a DL\_ERROR\_MESSAGES row (the user sees the raw database error)
* [`repo-derived-field-editable`](Rule-Examples-field-repo#repo-derived-field-editable) - Grid column bound to a calculated, lookup or aggregate repository field (FIELD\_KIND 2-5) that the user can edit
* [`repo-displayformat-drift`](Rule-Examples-field-repo#repo-displayformat-drift) - DisplayFormat / EditFormat of a field or grid column differs from the field repository
* [`repo-enum-drift`](Rule-Examples-field-repo#repo-enum-drift) - Delphi enum of an ISENUM repository field has other members than its DL\_ENUMVALUES rows
* [`repo-field-unused`](Rule-Examples-field-repo#repo-field-unused) - Field repository field that no control, grid column, lookup, persistent field or code of the project uses
* [`repo-generator-drift`](Rule-Examples-field-repo#repo-generator-drift) - UpdateOptions.GeneratorName of a dataset differs from the generator the field repository records
* [`repo-handler-drift`](Rule-Examples-field-repo#repo-handler-drift) - The handler of a field event in a form is not the code the field repository stores for it
* [`repo-handler-orphan`](Rule-Examples-field-repo#repo-handler-orphan) - Field repository handler body without its DFM event binding, or a DFM handler on a field whose repository body is empty
* [`repo-key-field-drift`](Rule-Examples-field-repo#repo-key-field-drift) - UpdateOptions.KeyFields of a dataset differs from DL\_DATASETS\_INFO.KEY\_FIELD
* [`repo-lookup-dataset-missing`](Rule-Examples-field-repo#repo-lookup-dataset-missing) - Field repository lookup row whose LOOKUP\_DATASET names a component that no form of the project declares
* [`repo-lookup-keyfields-drift`](Rule-Examples-field-repo#repo-lookup-keyfields-drift) - Lookup field whose KeyFields / LookupKeyFields / LookupResultField differs from the field repository (SOURCEKEY / DESTKEY / DESTVALUE)
* [`repo-orm-unit-drift`](Rule-Examples-field-repo#repo-orm-unit-drift) - A generated ORM unit does not have the properties the field repository generates today
* [`repo-visible-drift`](Rule-Examples-field-repo#repo-visible-drift) - Visible of a field or grid column disagrees with the VISIBLE flag of the field repository
* [`schema-computed-column-written`](Rule-Examples-field-repo#schema-computed-column-written) - An INSERT, an UPDATE or a field assignment that sets a COMPUTED BY column (field repository)
* [`schema-join-not-on-key`](Rule-Examples-field-repo#schema-join-not-on-key) - SQL joins two tables on other columns than their foreign key, or on a part of it (field repository)
* [`schema-required-set-null`](Rule-Examples-field-repo#schema-required-set-null) - Clear, Null or a NULL in SQL that reaches a NOT NULL column which the database does not fill (field repository)
* [`schema-search-without-index`](Rule-Examples-field-repo#schema-search-without-index) - SQL searches a table by a column that no index of it starts with (field repository)
* [`schema-sensitive-field-exposed`](Rule-Examples-field-repo#schema-sensitive-field-exposed) - The value of a field marked as sensitive goes into a log, a text file, a list or JSON (field repository)
* [`schema-value-not-in-check`](Rule-Examples-field-repo#schema-value-not-in-check) - A literal or a combo box item that the CHECK or the value list of its column does not allow (field repository)

## firedac

* [`calc-field-read-before-calculated`](Rule-Examples-firedac#calc-field-read-before-calculated) - The OnCalcFields handler of a dataset reads a calculated field (FieldKind = fkCalculated in the .dfm) before it assigns it: the dataset cleared it, so the read sees Null
* [`dataset-field-unknown`](Rule-Examples-firedac#dataset-field-unknown) - FieldByName asks for a field that is not among the fields the form file gives the dataset; lint-all only
* [`dataset-open-without-close`](Rule-Examples-firedac#dataset-open-without-close) - Dataset opened without a matching Close in finally
* [`field-by-name-in-loop`](Rule-Examples-firedac#field-by-name-in-loop) - FieldByName called inside a loop -- cache the field
* [`firedac-open-execsql-mismatch`](Rule-Examples-firedac#firedac-open-execsql-mismatch) - Open vs ExecSQL does not match the SQL kind
* [`oncalcfields-sets-datafield`](Rule-Examples-firedac#oncalcfields-sets-datafield) - The OnCalcFields handler of a dataset assigns a persistent data field (no FieldKind in the .dfm): only calculated fields may be set there
* [`query-in-loop`](Rule-Examples-firedac#query-in-loop) - Query run once per loop iteration, directly or through a call
* [`sql-param-mismatch`](Rule-Examples-firedac#sql-param-mismatch) - ParamByName of a parameter the SQL does not have, or a SQL parameter that is never set

## metrics

* [`deep-inheritance`](Rule-Examples-metrics#deep-inheritance) - Class inheritance is too deep (DIT)
* [`fan-in`](Rule-Examples-metrics#fan-in) - Class is referenced by too many other classes (afferent coupling Ca)
* [`fan-out`](Rule-Examples-metrics#fan-out) - Class depends on too many other classes (efferent coupling Ce; aliases CBO)
* [`high-coupling`](Rule-Examples-metrics#high-coupling) - Class is coupled to too many other classes (CBO)
* [`high-response`](Rule-Examples-metrics#high-response) - Class response set is too large (RFC)
* [`instability`](Rule-Examples-metrics#instability) - Class instability (I=Ce/(Ca+Ce)) is high -- unstable: depends on many, few depend on it
* [`low-cohesion`](Rule-Examples-metrics#low-cohesion) - Class methods lack cohesion (LCOM4)
* [`too-many-children`](Rule-Examples-metrics#too-many-children) - Class has too many direct subclasses (NOC)

## modernize

* [`argument-equals-default`](Rule-Examples-modernize#argument-equals-default) - The last arguments of a call repeat the default values of their parameters
* [`comparison-plus-one`](Rule-Examples-modernize#comparison-plus-one) - X >= Y + 1 on whole numbers is X > Y
* [`exception-create-format`](Rule-Examples-modernize#exception-create-format) - E.Create(Format(..)) is E.CreateFmt(..)
* [`hand-kept-loop-counter`](Rule-Examples-modernize#hand-kept-loop-counter) - A counter raised by one on every pass of a for loop repeats the loop variable
* [`hand-written-rtl-loop`](Rule-Examples-modernize#hand-written-rtl-loop) - A loop that copies, clears, searches or repeats one element at a time where the RTL has one call
* [`ifthen-to-if-expression`](Rule-Examples-modernize#ifthen-to-if-expression) - Both branches assign the same target -- Delphi 13 allows X := if C then A else B in one statement.
* [`index-loop-to-for-in`](Rule-Examples-modernize#index-loop-to-for-in) - Index loop only reads Items\[I] -- a for..in loop is shorter and cannot go out of range
* [`is-not-operator`](Rule-Examples-modernize#is-not-operator) - not (X is T) can be written X is not T (Delphi 13) -- the negation then reads as part of the type test.
* [`legacy-initialization-section`](Rule-Examples-modernize#legacy-initialization-section) - A unit ending in begin .. end. uses the legacy form of the initialization section; write initialization instead (the same code runs).
* [`legacy-object-type`](Rule-Examples-modernize#legacy-object-type) - object is the legacy Turbo Pascal object type; use a class or a record.
* [`legacy-stack-queue`](Rule-Examples-modernize#legacy-stack-queue) - Non-generic stack or queue read through a cast
* [`legacy-tlist`](Rule-Examples-modernize#legacy-tlist) - Non-generic list read through a cast
* [`manual-min-max`](Rule-Examples-modernize#manual-min-max) - An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange
* [`unreadable-literal`](Rule-Examples-modernize#unreadable-literal) - Long numeric literal without digit separators -- write 1\_000\_000 (Delphi 11 and later) so the magnitude reads at a glance.

## naming

* [`confusable-identifier`](Rule-Examples-naming#confusable-identifier) - Two declarations differ only by underscores
* [`const-casing`](Rule-Examples-naming#const-casing) - Constant name casing
* [`ctor-dtor-name`](Rule-Examples-naming#ctor-dtor-name) - A constructor of a class should be called Create\* and a destructor Destroy; other names break the Delphi convention and hide the ownership contract.
* [`field-name-prefix`](Rule-Examples-naming#field-name-prefix) - Field name must carry the configured prefix
* [`hungarian-or-short-identifier`](Rule-Examples-naming#hungarian-or-short-identifier) - Short or Hungarian-prefixed identifier
* [`identifier-case-mismatch`](Rule-Examples-naming#identifier-case-mismatch) - A name is spelled in a different case from its declaration -- locals and parameters; with an index and the rule named (--rule, --enable) also every other name
* [`is-prefix-not-boolean`](Rule-Examples-naming#is-prefix-not-boolean) - Routine named Is/Has/Can... does not return Boolean -- the name promises a yes/no answer.
* [`local-field-prefix`](Rule-Examples-naming#local-field-prefix) - Local variable wears the field/param prefix
* [`local-var-casing`](Rule-Examples-naming#local-var-casing) - Local variable name casing
* [`method-pascalcase`](Rule-Examples-naming#method-pascalcase) - Method/routine name casing
* [`param-name-prefix`](Rule-Examples-naming#param-name-prefix) - Parameter name must carry one of the accepted prefixes (default p, A); a field-prefixed (F) parameter is always reported; Value, Source and Owner are exempt (param\_exempt)
* [`property-accessor-name`](Rule-Examples-naming#property-accessor-name) - Property accessor is not named F\<Prop> / Get\<Prop> / Set\<Prop> -- the convention makes accessors findable
* [`reserved-word-casing`](Rule-Examples-naming#reserved-word-casing) - Reserved words must be lowercase
* [`type-name-prefix`](Rule-Examples-naming#type-name-prefix) - Type name must carry the configured prefix
* [`type-name-suffix`](Rule-Examples-naming#type-name-suffix) - Naming: an attribute class should end in Attribute (it is then written \[Name] in an attribute list); a class or record helper should end in Helper.
* [`unit-name-matches-file`](Rule-Examples-naming#unit-name-matches-file) - Unit name must equal the file base name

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
* [`halt-in-library`](Rule-Examples-other#halt-in-library) - Halt/ExitProcess in a unit ends the whole process from code no caller can see -- raise an exception or return an error and let the main program decide.
* [`hardcoded-string`](Rule-Examples-other#hardcoded-string) - String literal with text for people in a statement: use a resourcestring
* [`inherited-bare`](Rule-Examples-other#inherited-bare) - Bare 'inherited' call - verify it invokes the intended ancestor method
* [`inline-body-after-call`](Rule-Examples-other#inline-body-after-call) - Body of an inline routine stands below a call of it in the same unit: that call is not expanded, and the compiler does not say so
* [`outputdebugstring`](Rule-Examples-other#outputdebugstring) - OutputDebugString -- debug output left in code; remove it or guard with {$IFDEF DEBUG}.
* [`report-memory-leaks-in-release`](Rule-Examples-other#report-memory-leaks-in-release) - ReportMemoryLeaksOnShutdown := True outside a positive DEBUG conditional ({$IFDEF DEBUG}, {$IFNDEF RELEASE}, {$IF DEFINED(DEBUG)}): the release build then shows the leak report to the customer. Guard it or assign DebugHook \<> 0
* [`shared-marker-legacy-shape`](Rule-Examples-other#shared-marker-legacy-shape) - Legacy two-slash dl:shared marker: the reader only honours the tag as the FIRST token of its own comment, so this unit reads as UNSHARED and adding a project silently drops the listed ones -- move the tag to the front: // dl:shared A, B // note
* [`todo-comment`](Rule-Examples-other#todo-comment) - Comment starts with an open-work marker (TODO, FIXME)
* [`undocumented-check-suppression`](Rule-Examples-other#undocumented-check-suppression) - Range/overflow checking is switched off with no explaining comment just above -- say why it is safe.
* [`warning-message-off-not-restored`](Rule-Examples-other#warning-message-off-not-restored) - One compiler message switched off ({$WARN X OFF}) between two routines or inside one and not switched back on: it stays off for the rest of the unit
* [`writeln-in-source`](Rule-Examples-other#writeln-in-source) - Direct WriteLn call -- consider a logger.

## platform

* [`asm-without-win64-variant`](Rule-Examples-platform#asm-without-win64-variant) - asm block without a 64-bit variant
* [`component-fixed-pixels`](Rule-Examples-platform#component-fixed-pixels) - Drawing call in a paint / resize routine uses a fixed pixel value -- too small above 96 dpi
* [`component-hardcoded-color`](Rule-Examples-platform#component-hardcoded-color) - Paint routine uses a hard-coded colour -- ignores system colours and VCL styles
* [`control-fixed-bounds`](Rule-Examples-platform#control-fixed-bounds) - Control bounds set to a fixed pixel value in code -- does not follow screen scaling
* [`default-encoding-io`](Rule-Examples-platform#default-encoding-io) - TStrings-style LoadFromFile/SaveToFile with no explicit TEncoding -- defaults to the BOM, else ANSI/locale; the TFile text API and TStreamReader/Writer (UTF-8 by default), methods of other classes, a type-name receiver and an encoding passed as a call or variable are exempt
* [`deprecated-rtl-function`](Rule-Examples-platform#deprecated-rtl-function) - Obsolete routine (RTL string helper) -- use TEncoding / a string() cast.
* [`font-is-optional-in-windows`](Rule-Examples-platform#font-is-optional-in-windows) - A form or code names a font of an optional Windows feature (Meiryo, David, Arial Nova): a PC has it only for some languages
* [`font-needs-office`](Rule-Examples-platform#font-needs-office) - A form or code names a font that comes with Office or is one of its cloud fonts (Aptos, Garamond, Century Gothic): on a PC without Office another font is shown
* [`font-needs-windows-11`](Rule-Examples-platform#font-needs-windows-11) - A form or code names a font that is new in Windows 11 (Segoe UI Variable, Segoe Fluent Icons, Cascadia Code): on Windows 10 another font is shown and the layout changes
* [`font-not-from-windows`](Rule-Examples-platform#font-not-from-windows) - A form or code names a font that is in no list of Windows 10, Windows 11 or Office fonts: another maker's font, an own one or a typing error
* [`gettickcount-wraparound`](Rule-Examples-platform#gettickcount-wraparound) - GetTickCount starts again at zero after 49.7 days: two readings compared, a deadline computed by addition, a reading in a 64-bit variable, or a difference where overflow checks are on. Also elapsed time measured with Now
* [`inline-assembly`](Rule-Examples-platform#inline-assembly) - Inline asm block -- not portable across compilers/platforms; prefer Pascal where possible.
* [`locale-sensitive-conversion`](Rule-Examples-platform#locale-sensitive-conversion) - Locale-sensitive conversion without a TFormatSettings -- behaves differently per regional settings; pass an explicit TFormatSettings.
* [`nativeint-truncation`](Rule-Examples-platform#nativeint-truncation) - NativeInt/pointer-sized value cast to a 32-bit integer type -- truncates on Win64
* [`pchar-arithmetic`](Rule-Examples-platform#pchar-arithmetic) - Pointer arithmetic on PChar -- unsafe and platform-specific (pointer size differs Win32/Win64). Use PChar\[N] or string APIs.
* [`registry-hklm-write`](Rule-Examples-platform#registry-hklm-write) - Registry write below HKEY\_LOCAL\_MACHINE
* [`sizeof-pointer-assumption`](Rule-Examples-platform#sizeof-pointer-assumption) - SizeOf(Pointer) compared to a literal -- breaks on Win32 vs Win64. Guard with {$IFDEF WIN64} or compare to SizeOf of a platform-aware type.
* [`unsafe-string-api`](Rule-Examples-platform#unsafe-string-api) - Unsafe PChar string routine -- no length bound. Use System.AnsiStrings or TStringHelper equivalents.
* [`win64-pointer-cast`](Rule-Examples-platform#win64-pointer-cast) - Pointer cast to a 32-bit integer type -- unsafe on Win64
* [`writeln-in-gui-app`](Rule-Examples-platform#writeln-in-gui-app) - Write / WriteLn in a program without a console

## policy

* [`contract-unit-declares-class`](Rule-Examples-policy#contract-unit-declares-class) - Contract unit (Intf / Interfaces / Contracts) declares a class
* [`disallowed-dfm-property`](Rule-Examples-policy#disallowed-dfm-property) - Form-file property forbidden by the project policy table (disallowed.dfm\_properties, or disallowed.names entries starting dfm:)
* [`disallowed-method`](Rule-Examples-policy#disallowed-method) - Call to a method the project configuration disallows -- see the configured reason
* [`disallowed-name`](Rule-Examples-policy#disallowed-name) - Use of an identifier the project configuration disallows -- see the configured reason
* [`disallowed-type`](Rule-Examples-policy#disallowed-type) - Use of a type the project configuration disallows -- see the configured reason
* [`file-header`](Rule-Examples-policy#file-header) - File does not start with the configured header (lint config key header, else drag-lint-header.txt)
* [`font-file-shipped`](Rule-Examples-policy#font-file-shipped) - A font file is linked into the program ($R), loaded by it (AddFontResource) or installed by its setup script: a font that comes with Windows may not be redistributed, any other needs a licence that allows it
* [`source-non-ascii`](Rule-Examples-policy#source-non-ascii) - Source byte that is not 7-bit ASCII (policy for ASCII-only code bases), one finding per line, and a byte order mark

## project wide

* [`ancestor-not-in-project`](Rule-Examples-project-wide#ancestor-not-in-project) - A form / frame / data module inherits from a class declared in no unit of the project and not in the platform library -- the project compiles only where that unit happens to be on the search path; add the unit to the .dproj / .dpr
* [`argument-narrows`](Rule-Examples-project-wide#argument-narrows) - A call passes a variable, field or function result of a wider integer type than the by-value parameter (Int64 to Integer): the compiler truncates silently; needs a 1.44 index (ref\_types)
* [`assert-with-side-effect`](Rule-Examples-project-wide#assert-with-side-effect) - A routine with a PROVEN effect (writes a field, a global, a parameter or frees storage) is called inside Assert -- release builds compile Assert out, so the effect happens in Debug only
* [`circular-uses`](Rule-Examples-project-wide#circular-uses) - Circular unit dependency (a uses-graph cycle among project units)
* [`cycle-edge-in-include`](Rule-Examples-project-wide#cycle-edge-in-include) - A uses entry or a declaration that a uses cycle runs through is written in an include file -- drag-lint never edits an include, so `cycles --fix` cannot untangle it; write it in the .pas
* [`cycle-participant-unit`](Rule-Examples-project-wide#cycle-participant-unit) - This unit is one of the units of a circular unit dependency -- the per-unit view of circular-uses, pointing at `cycles --plan`
* [`data-clump`](Rule-Examples-project-wide#data-clump) - The same group of three or more parameters (name and type) travels together through three or more differently named routines -- the `metrics` repeated-parameter-group section as a rule; one finding per group at its first routine; group them in a record or class. OFF by default since 1.68 (contract-mandated signatures and thin forwarders are not carriers)
* [`datamodule-component-unused`](Rule-Examples-project-wide#datamodule-component-unused) - A data component of a data module that no code reference names, no .dfm binds and no string literal spells
* [`datamodule-form-global`](Rule-Examples-project-wide#datamodule-form-global) - A unit declaring a TDataModule descendant reaches another unit's global form variable -- the data layer now needs that form to exist
* [`datamodule-too-large`](Rule-Examples-project-wide#datamodule-too-large) - A data module above the size limits: more than 25 datasets, more than 300 components or more than 60 units naming it -- one module every screen depends on
* [`datamodule-ui-unit-in-uses`](Rule-Examples-project-wide#datamodule-ui-unit-in-uses) - A data module's unit lists a UI unit (Forms, Dialogs, controls) or a form unit of the project -- the data layer depends on the user interface
* [`dataset-shared-by-unrelated-forms`](Rule-Examples-project-wide#dataset-shared-by-unrelated-forms) - A dataset of a data module used by 3 or more forms that do not open one another -- they share one cursor, filter and state
* [`dependent-project-not-recompiled`](Rule-Examples-project-wide#dependent-project-not-recompiled) - A dl:shared unit was changed after another project that also compiles it last built -- that project still holds object code for the older text
* [`dfm-class-not-component`](Rule-Examples-project-wide#dfm-class-not-component) - A .dfm object names a class that is no component or that does not exist -- the form fails to load
* [`dfm-event-handler-missing`](Rule-Examples-project-wide#dfm-event-handler-missing) - A .dfm names an event handler that the form class and its ancestors do not declare -- the form fails to load
* [`dfm-invalid-property-value`](Rule-Examples-project-wide#dfm-invalid-property-value) - A .dfm gives an enumeration, Boolean or set property a value that the property's type does not have -- the form fails to load
* [`dfm-property-not-declared`](Rule-Examples-project-wide#dfm-property-not-declared) - A .dfm sets a property that the component's class and its ancestors do not declare, or declare without publishing it -- the form fails to load or silently drops the setting
* [`discarded-effect-free-result`](Rule-Examples-project-wide#discarded-effect-free-result) - A proven effect-free value-returning routine is called in statement position and its result discarded -- the call does nothing
* [`duplicate-global-decl`](Rule-Examples-project-wide#duplicate-global-decl) - The same name is declared at interface unit level in two or more units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on uses order; or a project global that ALSO exists in a library unit the declaring file uses (masking an RTL name -- almost always a naming error; no autofix, a refactoring tool knows which one you meant)
* [`effect-free-in-loop-invariant`](Rule-Examples-project-wide#effect-free-in-loop-invariant) - A PROVEN effect-free call inside a loop whose arguments, and the state it reads, cannot change in that loop -- it can move before the loop
* [`enum-helper-separate-units`](Rule-Examples-project-wide#enum-helper-separate-units) - Enum helper (record/class helper) is declared in a different unit than its target enum -- consider co-locating
* [`enum-ord-out-of-domain`](Rule-Examples-project-wide#enum-ord-out-of-domain) - A FieldByName of an enumeration column (field repository ENUMTYPE) assigned a number that is no value of the enumeration, or Ord() of another enumeration
* [`enum-ordinal-persisted`](Rule-Examples-project-wide#enum-ordinal-persisted) - An enum whose ordinal crosses a stream / pipe / dataset / registry boundary (an ordinal cast TEnum(x) or Ord(v) in a routine that also calls a sink from rules\\enum-persist-sinks.txt) has values with implicit ordinals -- inserting or reordering a value silently changes stored data; pin each value (= N)
* [`field-written-never-read`](Rule-Examples-project-wide#field-written-never-read) - A private field (or any field of an implementation-section class) is assigned but nothing reads it -- the value is stored for nobody; equal fields of 5 or more classes are one finding with a count
* [`finalization-after-dependency`](Rule-Examples-project-wide#finalization-after-dependency) - A finalization section reaches a global that a unit finalized earlier in the computed order tears down in its own finalization -- the read sees a freed object
* [`form-mark-without-form-file`](Rule-Examples-project-wide#form-mark-without-form-file) - Program, package or .dproj marks a unit as the unit of a form, but there is no form file beside it
* [`form-no-ui-path`](Rule-Examples-project-wide#form-no-ui-path) - A form of the program that no menu / click path from the main form reaches (forms-csv walker: unresolved). A form named in a class registry, factory or TFormClass array, looked up by name, declared in popupForms or shown from the .dpr is a possible caller and not reported; a form only a timer / action opens is not this rule. lint-all only
* [`form-unit-not-marked`](Rule-Examples-project-wide#form-unit-not-marked) - Program lists the unit of a form, frame or data module without the name of the form ({OrderForm}) or, in the .dproj, without its Form element
* [`global-only-uses-edge`](Rule-Examples-project-wide#global-only-uses-edge) - A global variable is the ONLY link from one unit to another -- relocating it (or injecting it, when it is interface-typed) deletes the uses edge
* [`global-set-in-initialization-never-freed`](Rule-Examples-project-wide#global-set-in-initialization-never-freed) - A unit's initialization sets its own global to a new object and no source that names the variable frees it -- it lives to process exit and shows in every leak report
* [`god-class`](Rule-Examples-project-wide#god-class) - Class has too many members/responsibilities
* [`heavy-initialization`](Rule-Examples-project-wide#heavy-initialization) - An initialization section reaches the file system, the registry, the network, a database or a dialog -- it can fail or block before the application has an exception handler or a window
* [`ifdef-undefined-symbol`](Rule-Examples-project-wide#ifdef-undefined-symbol) - IFDEF/IFNDEF/defined() tests a symbol no build of the project defines -- dead branch, usually a typo
* [`init-order-hazard`](Rule-Examples-project-wide#init-order-hazard) - An initialization section reaches a global that a unit initializing later in the computed order sets in its own initialization -- works by accident in one uses order, reads an unset variable in another
* [`interface-holder-of-non-refcounted`](Rule-Examples-project-wide#interface-holder-of-non-refcounted) - An interface variable is assigned a TComponent-like object: \_AddRef does nothing, so the holder keeps nothing alive and dangles once the owner frees the object; needs a 1.44 index (ref\_types)
* [`interface-name-used-only-here`](Rule-Examples-project-wide#interface-name-used-only-here) - Routine or constant of the interface section that only the implementation of its own unit uses. Needs every program that compiles the unit in the index; silent for packages and libraries
* [`interface-reference-cycle`](Rule-Examples-project-wide#interface-reference-cycle) - Interface reference cycle (ARC leak)
* [`is-always-true`](Rule-Examples-project-wide#is-always-true) - x is T where the static type of x already descends from T: the test only asks whether x is nil; needs a 1.44 index (ref\_types)
* [`is-never-true`](Rule-Examples-project-wide#is-never-true) - x is T that no object can answer yes to: two classes where neither descends from the other, or a sealed class against an interface it does not implement; the branch is dead. Proof only: both ancestries followed to the end; needs a 1.44 index (ref\_types), and a 1.46 parse for sealed
* [`layering-violation`](Rule-Examples-project-wide#layering-violation) - Unit dependency crosses an architectural layer
* [`lookup-source-filtered`](Rule-Examples-project-wide#lookup-source-filtered) - A lookup field (a field-repository row with a DESTTABLE) takes its values from a dataset that may not hold every row of the table -- it has parameters, a master link, Filtered = True, a WHERE or a filter set in code, or the code proof is in doubt. DL never picks such a holder itself; the owner names it (the field's LookupDataSet or LOOKUP\_DATASET) and accepts the warning with a dl:ok lookup-source-filtered review on the field declaration (repo lookup-source prints the marker). OFF by default; needs the project index and a field repository (fieldRepository setting)
* [`member-could-be-private`](Rule-Examples-project-wide#member-could-be-private) - Public member is only referenced inside its own unit; it could be private
* [`nullable-read-as-value`](Rule-Examples-project-wide#nullable-read-as-value) - A nullable column read through AsInteger / AsFloat / AsDateTime / AsBoolean with no IsNull check in the routine: NULL reads as 0, False or 1899-12-30 (field repository)
* [`opaque-to-analysis`](Rule-Examples-project-wide#opaque-to-analysis) - A routine whose calls that do not provably leave the project are predominantly unresolvable -- impact analysis, call trees and dead-code detection are blind inside it. A fact about the limits of the index, not a defect; needs the library index
* [`override-changes-default-param`](Rule-Examples-project-wide#override-changes-default-param) - An override, or the implementation of an interface method, declares another default value for a parameter -- the value a call passes then depends on the type of the variable
* [`param-type-mismatch`](Rule-Examples-project-wide#param-type-mismatch) - A ParamByName accessor of another kind than the column the SQL binds the parameter to, or one that truncates the value it is given
* [`parameter-type-too-wide`](Rule-Examples-project-wide#parameter-type-too-wide) - A class-typed parameter whose routine uses only members an ancestor of the declared type already declares, proved by the narrow-param plan (not virtual, overloaded, published or an interface method; every use is a member read or call or a nil test): it could be declared as that ancestor, so callers are not tied to the wider type. Reports exactly the fixes of narrow-param --all --plan; the refusals are not findings. Skips library code, overrides, interface methods, published / form-bound handlers and routines taken as a method pointer. ON since 1.52, with an autofix through the compile gate; one dl:ok on the routine line reviews it
* [`platform-divergent-define`](Rule-Examples-project-wide#platform-divergent-define) - A conditional symbol tested by IFDEF/IFNDEF/defined() is defined for one platform (Win32/Win64) of a config and not the other -- the two builds compile different code
* [`property-getter-with-effect`](Rule-Examples-project-wide#property-getter-with-effect) - A property's read accessor is a method with a PROVEN self-field or global write (lazy initialisers and memos exempt) -- reading a property should not change state
* [`query-name-with-effect`](Rule-Examples-project-wide#query-name-with-effect) - A Get\*/Is\*/Has\*/Find\*/Can\*/Should\* function has a PROVEN escaping effect (writes a field, global state or frees storage) -- a question that also changes something
* [`quit-from-thread`](Rule-Examples-project-wide#quit-from-thread) - Thread code (Execute of a TThread descendant, a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) calls PostQuitMessage, Application.Terminate, Halt or ExitProcess outside Synchronize/Queue: the call ends the process or posts WM\_QUIT from the wrong thread; a quit reached over a called routine is not followed; a thread class nothing constructs is labelled (class never constructed) and reported as a hint; needs a 1.44 index (ref\_types) and the library index
* [`read-never-assigned`](Rule-Examples-project-wide#read-never-assigned) - A field or global variable is read but nothing in the project assigns or creates it -- every read sees 0 / nil / empty. Writes through a hard cast T(X).F, an out / var argument, SetLength / Inc, a property write accessor, with, @, an initialiser, absolute or an initialization section count; published, default-section (DFM-streamed) and record fields and typed constants are never reported
* [`repeated-string-literal`](Rule-Examples-project-wide#repeated-string-literal) - The same string literal of 9 or more characters is typed at 5 or more sites
* [`repo-caption-drift`](Rule-Examples-project-wide#repo-caption-drift) - A DisplayLabel or grid column Caption that differs from the field repository
* [`repo-grid-column-unknown-field`](Rule-Examples-project-wide#repo-grid-column-unknown-field) - A live grid column bound to a field the field repository does not have for its table
* [`repo-persistent-field-unknown`](Rule-Examples-project-wide#repo-persistent-field-unknown) - A persistent data field the field repository does not have for its table
* [`repo-required-not-honoured`](Rule-Examples-project-wide#repo-required-not-honoured) - A NOT NULL repository column whose persistent field does not say Required = True
* [`repo-size-drift`](Rule-Examples-project-wide#repo-size-drift) - A TStringField.Size or grid column MaxLength that differs from the repository CHAR\_LENGTH
* [`repo-update-table-drift`](Rule-Examples-project-wide#repo-update-table-drift) - An UpdateTableName that differs from the table the field repository recorded for the dataset
* [`reset-misses-field`](Rule-Examples-project-wide#reset-misses-field) - A parameterless Clear / Reset / Initialize sets most fields of its class to fixed values but leaves one out that other code changes -- the old value survives the reset
* [`rtti-unavailable`](Rule-Examples-project-wide#rtti-unavailable) - A declaration loses classic or extended RTTI: an enum whose explicit ordinals are not contiguous from 0 (no type info, E2134) and a published property of such a type; a published property of a record type (TWriter skips it; info when DefineProperties streams it); $RTTI EXPLICIT without vcPublic / vcPublished, $M- / $TYPEINFO OFF over a published class, $WEAKLINKRTTI ON in a unit declaring components; a published section on a class without TPersistent ancestry or $M+. The message starts with the sub-kind
* [`schema-length-bound`](Rule-Examples-project-wide#schema-length-bound) - Copy(x, i, N) assigned to a resolved column target, or .Size / .MaxLength := N on a resolved field, where N exceeds the column's char length in the field repository; or a DFM TStringField / TWideStringField whose Size (default 20) differs from it
* [`schema-maxlen-drift`](Rule-Examples-project-wide#schema-maxlen-drift) - A \<TABLE>\_\<FIELD>\_MAXLEN constant differs from the column's char length in the field repository, or a string literal longer than the char length is assigned to a resolved column target (link-orm field / property, DFM persistent field, FieldByName on a dataset whose table the .dfm names)
* [`schema-precision-loss`](Rule-Examples-project-wide#schema-precision-loss) - A field read that loses digits of the column: AsInteger on BIGINT or NUMERIC, AsFloat on DECFLOAT(34) (field repository)
* [`schema-required-not-set`](Rule-Examples-project-wide#schema-required-not-set) - An INSERT that leaves out a NOT NULL column without default, trigger or sequence (field repository)
* [`schema-type-mismatch`](Rule-Examples-project-wide#schema-type-mismatch) - A field accessor or persistent field class that clashes with the column type in the field repository
* [`schema-unknown-column`](Rule-Examples-project-wide#schema-unknown-column) - A field, select item or INSERT column that the table does not have in the field repository
* [`sent-not-handled`](Rule-Examples-project-wide#sent-not-handled) - A protocol command (enum value) the project sends through a transport unit (Pipes.\* / uPipe\* / uBroadcast\*) that the counterpart index never handles; lint-all with --counterpart-db \<index> only
* [`side-effect-in-short-circuit`](Rule-Examples-project-wide#side-effect-in-short-circuit) - A routine with a PROVEN effect is called in the right operand of a Boolean and/or -- short-circuit evaluation skips it whenever the left operand decides the result
* [`speculative-generality`](Rule-Examples-project-wide#speculative-generality) - An interface with exactly one implementor, or a class with exactly one direct descendant, counted inside this index -- the `metrics` single-heir section as a rule; one finding per base type; a heir outside the index is not seen. OFF by default
* [`ui-access-in-thread-transitive`](Rule-Examples-project-wide#ui-access-in-thread-transitive) - A TThread.Execute reaches, through resolved calls not marshalled by Synchronize/Queue, a routine that touches the UI -- the call path is printed
* [`ui-access-in-thread-typed`](Rule-Examples-project-wide#ui-access-in-thread-typed) - Thread code (Execute of any TThread descendant, a lambda or routine passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) reads, writes or calls a member of a receiver whose static type descends from TControl, TCustomForm, TFmxObject, or is TApplication/TScreen, directly or over resolved calls, outside Synchronize/Queue; needs a 1.44 index (ref\_types) and the library index; a thread class nothing constructs is labelled (class never constructed) and reported as a hint
* [`unit-not-in-dpr`](Rule-Examples-project-wide#unit-not-in-dpr) - Unit in the compile closure (library / third-party roots excluded) but not listed in the .dpr / .dproj
* [`unit-not-in-library`](Rule-Examples-project-wide#unit-not-in-library) - Third-party unit the project compiles via its search path is neither a project member nor in the library
* [`unit-used-by-no-unit`](Rule-Examples-project-wide#unit-used-by-no-unit) - Unit is listed only by the program file and nothing reaches it (no uses, no reference, no self-registration)
* [`unused-enum-value`](Rule-Examples-project-wide#unused-enum-value) - An enum value nothing in the project names, in an enum type with no implicit use (Low/High, Succ/Pred, casts, Ord, RTTI, a streamed property) -- one finding per value, the decision per type. A filler value named for its own ordinal (Dummy0 at 0) is exempt; one dl:ok on the TYPE line reviews every value
* [`unused-global`](Rule-Examples-project-wide#unused-global) - A unit-level const, var or type, or an implementation-only free function / procedure (1.51), that no ref names. By default only the implementation section is judged (2.18): its names are unit-private, so the check is exact; the setting sections = all adds interface-section const/var/type that need no ref in ANY file. Name-keyed and conservative; ON by default; an interface symbol of a unit other projects list (dl:shared header or a manifest project whose index holds the unit) is reported only when none of them names it, and not at all when one of their indexes is missing or stale, or when a project with no index found in the repository lists the unit (1.68 NOISE-2)
* [`unused-private-member`](Rule-Examples-project-wide#unused-private-member) - Private member is never referenced
* [`unused-public-symbol`](Rule-Examples-project-wide#unused-public-symbol) - Public symbol is never referenced
* [`unused-unit-in-uses`](Rule-Examples-project-wide#unused-unit-in-uses) - Unit in uses is never referenced
* [`upcast-then-downcast`](Rule-Examples-project-wide#upcast-then-downcast) - TLeaf(TBase(x)) or (x as TBase) as TLeaf where x already is a TBase: the inner cast adds nothing and the outer one is unchecked narrowing; needs a 1.44 index (ref\_types)
* [`used-unit-not-resolvable`](Rule-Examples-project-wide#used-unit-not-resolvable) - Used unit resolves to no known unit (project/library/alias)
* [`uses-global-census`](Rule-Examples-project-wide#uses-global-census) - How many of a used unit's globals and consts this unit actually draws, against how many that unit declares -- acknowledge a travels-together pair with // dl:unit \<unit> accepted
* [`uses-movable-to-implementation`](Rule-Examples-project-wide#uses-movable-to-implementation) - Interface uses entry is needed only by the implementation section -- move it to cut coupling and compile time
* [`virtual-never-overridden`](Rule-Examples-project-wide#virtual-never-overridden) - Virtual method with no override anywhere in the project -- the virtual dispatch buys nothing
* [`with-on-temporary`](Rule-Examples-project-wide#with-on-temporary) - with TFoo.Create do where the body never frees the object and no owner takes it: the only name it had is gone, so it leaks; needs a 1.44 index (ref\_types)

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
* [`free-then-nil-to-freeandnil`](Rule-Examples-refactoring#free-then-nil-to-freeandnil) - X.Free followed by X := nil is FreeAndNil(X). Note: FreeAndNil sets X to nil BEFORE the destructor runs.
* [`local-string-set-empty-at-start`](Rule-Examples-refactoring#local-string-set-empty-at-start) - A local string gets '' as the first action of its routine: it is empty already
* [`local-used-only-in-nested-routine`](Rule-Examples-refactoring#local-used-only-in-nested-routine) - Local variable of a routine that only one of its nested routines uses: declare it there
* [`loop-control-flag`](Rule-Examples-refactoring#loop-control-flag) - Loop exit driven by a boolean flag -- consider Break (not a fixpoint flag reset in the body, a flag set only in a nested loop, Result, or a flag read after the loop)
* [`magic-literal`](Rule-Examples-refactoring#magic-literal) - Unexplained numeric literal -- extract a named constant
* [`manual-inrange`](Rule-Examples-refactoring#manual-inrange) - Two-sided inclusive bounds check on one value -- System.Math.InRange(X, A, B) states the intent and evaluates X once.
* [`message-chain`](Rule-Examples-refactoring#message-chain) - Message chain too long -- consider Hide Delegate
* [`method-could-be-static`](Rule-Examples-refactoring#method-could-be-static) - Method never uses Self or any instance member (nested routines included) -- make it a class function or a free routine (not on an RTTI-attributed method such as a DUnitX \[Test])
* [`middle-man`](Rule-Examples-refactoring#middle-man) - Class mostly delegates to one field -- Remove Middle Man (inline or expose the delegate)
* [`missing-begin-end`](Rule-Examples-refactoring#missing-begin-end) - The body of this if/else/for/while/with is a single statement without begin..end; bracket it so a later added statement stays inside the branch.
* [`missing-const-param`](Rule-Examples-refactoring#missing-const-param) - Parameter is never modified, assigned or passed as var -- declare it const to avoid a copy or refcount (not on a method that may implement an interface method)
* [`mutable-global-variable`](Rule-Examples-refactoring#mutable-global-variable) - Mutable global variable in a unit interface section, or a public class var -- shared mutable state (Fowler Global Data); implementation-section, program-file, threadvar, class-body var and private class var blocks are not reported; a variable only one routine writes (a lazy singleton) is a hint
* [`negated-condition-with-else`](Rule-Examples-refactoring#negated-condition-with-else) - `if not X then A else B` where the condition is one plain negation (no and / or / xor) and the else branch is not another if: write the positive condition and swap the branches
* [`parameter-always-same-value`](Rule-Examples-refactoring#parameter-always-same-value) - Every call gives a parameter the same literal, or no call gives an optional parameter: the parameter is a choice nobody makes; lint-all only
* [`pascal-style-result`](Rule-Examples-refactoring#pascal-style-result) - A function sets its result by assigning to its own name (F := Expr) instead of Result := Expr. Silent for a recursive read of F on the right-hand side, under the X- switch, inside a nested routine, anonymous method or with body, and when the routine declares a Result of its own
* [`pos-for-contains`](Rule-Examples-refactoring#pos-for-contains) - Comparing Pos(...) with 0 or 1 is a substring test -- use Contains (Pos > 0 / \<> 0 / = 0) or StartsStr/StartsWith (Pos = 1).
* [`prefer-case`](Rule-Examples-refactoring#prefer-case) - An if/else-if chain compares the same name with three or more ordinal constants; a case statement states this directly.
* [`primitive-obsession`](Rule-Examples-refactoring#primitive-obsession) - A routine signature of four or more parameters, every one of a built-in simple type, three or more of the same type: the concept they carry wants its own record or class. Reported where the signature is declared, never on an override. OFF by default
* [`public-writable-field`](Rule-Examples-refactoring#public-writable-field) - SUPERSEDED by public-field -- public class field, expose via a property instead
* [`redundant-begin-end`](Rule-Examples-refactoring#redundant-begin-end) - begin..end around a single statement; the brackets can be removed.
* [`redundant-field-init`](Rule-Examples-refactoring#redundant-field-init) - Constructor sets a field to the value a new object already has
* [`regex-compiled-per-call`](Rule-Examples-refactoring#regex-compiled-per-call) - A routine compiles a constant TRegEx pattern in every call, and a loop calls that routine; lint-all only
* [`regex-created-in-loop`](Rule-Examples-refactoring#regex-created-in-loop) - A TRegEx created inside a loop from a pattern the loop does not change, by TRegEx.Create or by a static TRegEx.IsMatch / Match / Matches / Replace / Split: the pattern is compiled again on every pass. Create it once before the loop
* [`repeated-type-switch`](Rule-Examples-refactoring#repeated-type-switch) - Same case-selector repeated across 3+ methods -- Replace Conditional with Polymorphism (project-wide)
* [`replace-temp-with-query`](Rule-Examples-refactoring#replace-temp-with-query) - A local of a method written once, unconditionally, from a computation over fields / properties / constants only (no local, parameter, Result or call with arguments, nothing in it written in the routine) and then only read: replace the temp with a parameterless query method. OFF by default
* [`separate-query-from-modifier`](Rule-Examples-refactoring#separate-query-from-modifier) - Value-returning function also mutates state -- Command-Query Separation violation; split into a pure query and a command
* [`split-variable`](Rule-Examples-refactoring#split-variable) - Local reused for two unrelated purposes (disjoint lifetimes) -- Split Variable into two locals
* [`string-if-chain`](Rule-Examples-refactoring#string-if-chain) - An if/else-if chain compares the same string against four or more literals; a lookup (TDictionary, IndexText + case) reads and extends better.
* [`suboptimal-math`](Rule-Examples-refactoring#suboptimal-math) - Power(X, 2), Power(X, 0.5) and Sqrt(Sqr(A)+Sqr(B)) have dedicated cheaper and more accurate functions: Sqr, Sqrt, Hypot.
* [`too-many-bool-fields`](Rule-Examples-refactoring#too-many-bool-fields) - Class has many Boolean fields -- they are probably a state machine or a set of flags in disguise
* [`trivial-accessor`](Rule-Examples-refactoring#trivial-accessor) - Accessor method only reads or writes a field
* [`use-last-element`](Rule-Examples-refactoring#use-last-element) - L\[L.Count - 1] reads the last element; write L.Last.
* [`used-as-enum`](Rule-Examples-refactoring#used-as-enum) - A variable, parameter, field, property or dataset field that the unit only compares with, tests with `in`, case's over or assigns a closed set of 2-10 code literals (short strings / characters, or byte-sized integers; an integer needs a case or three values): make it an enum (a column: D\_BYTETAG). Any other compare, an ordering compare or a range taints it. Project view: repo enum-candidates. OFF by default
* [`value-param-assigned`](Rule-Examples-refactoring#value-param-assigned) - By-value parameter used as a local variable
* [`var-param-could-be-out`](Rule-Examples-refactoring#var-param-could-be-out) - var parameter that the routine always writes before it reads it: out says so to the caller
* [`var-param-never-written`](Rule-Examples-refactoring#var-param-never-written) - var parameter that is never written
* [`variant-in-loop`](Rule-Examples-refactoring#variant-in-loop) - Arithmetic on a Variant inside a loop (late-bound calls)

## resource lifetime

* [`abstract-method-instantiation`](Rule-Examples-resource-lifetime#abstract-method-instantiation) - TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)
* [`class-passed-as-interface`](Rule-Examples-resource-lifetime#class-passed-as-interface) - Object of a reference-counted class passed to an interface parameter
* [`com-string-ownership`](Rule-Examples-resource-lifetime#com-string-ownership) - SysFreeString on a Delphi string, or SysAllocString copied into one
* [`container-items-leak`](Rule-Examples-resource-lifetime#container-items-leak) - Objects added to a container that does not own them are never freed
* [`create-inside-try`](Rule-Examples-resource-lifetime#create-inside-try) - Object constructed inside the try..finally that frees it, with no value before -- construct before the try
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
* [`fresh-instance-as-argument`](Rule-Examples-resource-lifetime#fresh-instance-as-argument) - Freshly created object passed to a parameter that the callee only reads (CWE-401)
* [`guarded-variable-reassigned`](Rule-Examples-resource-lifetime#guarded-variable-reassigned) - The local variable a try .. finally frees is given another object inside the block: the first object is never freed, or the finally frees one the block did not create (CWE-401). Needs --db. Use a second variable
* [`handle-leak`](Rule-Examples-resource-lifetime#handle-leak) - Windows handle is not closed
* [`interface-object-mixing`](Rule-Examples-resource-lifetime#interface-object-mixing) - Object aliased into an interface AND manually freed in the same routine -- dual-handle double-free risk
* [`interfaced-object-nil-leak`](Rule-Examples-resource-lifetime#interfaced-object-nil-leak) - Object reference of a TInterfacedObject descendant is set to nil while it holds a fresh instance -- an object reference holds no count, so nil releases nothing and the instance leaks
* [`mismatched-alloc-free`](Rule-Examples-resource-lifetime#mismatched-alloc-free) - Memory released by a call from a different family than the one that allocated it (GetMem/Dispose, New/FreeMem, ...) -- heap corruption
* [`new-object-read-and-dropped`](Rule-Examples-resource-lifetime#new-object-read-and-dropped) - A member of an object that a getter or function has just built for this one expression: Bag.Names.Add(S), where reading Names creates a new list every time. Nobody can free the object (CWE-401) and changes to it are lost. Proven by the ownership facts of the index; needs --db
* [`ota-notifier-not-removed`](Rule-Examples-resource-lifetime#ota-notifier-not-removed) - IDE notifier / wizard / binding registered through the Open Tools API is never removed -- the IDE calls freed code after unload
* [`process-handles-not-closed`](Rule-Examples-resource-lifetime#process-handles-not-closed) - CreateProcess returns a process and a thread handle, and the routine does not close both
* [`property-replaces-owned-object`](Rule-Examples-resource-lifetime#property-replaces-owned-object) - A property stores a foreign object in the field where the class keeps an object it created and frees: the first is lost, the second is freed twice; lint-all only
* [`raw-memory-leak`](Rule-Examples-resource-lifetime#raw-memory-leak) - GetMem or New without release
* [`redundant-assigned-free`](Rule-Examples-resource-lifetime#redundant-assigned-free) - 'if Assigned(X) then X.Free' -- the guard is redundant; Free and FreeAndNil already handle nil.
* [`stream-buffer-after-free`](Rule-Examples-resource-lifetime#stream-buffer-after-free) - Pointer into a memory stream buffer (S.Memory, @S.Bytes\[n], Pointer(S.Bytes)) is used after the stream was freed -- it dangles. A TBytes copy of S.Bytes is reference-counted and stays silent
* [`unprotected-object-free`](Rule-Examples-resource-lifetime#unprotected-object-free) - Object created + freed without try-finally
* [`unused-guard-interface`](Rule-Examples-resource-lifetime#unused-guard-interface) - A routine that returns a lock / guard interface is called as a statement -- the interface is released at once and the guard protects nothing (CWE-667)
* [`use-after-free`](Rule-Examples-resource-lifetime#use-after-free) - Object used after it was freed (Free, Destroy, DisposeOf, FreeAndNil)

## review markers

* [`review-marker-malformed`](Rule-Examples-review-markers#review-marker-malformed) - dl:ok names something that is not a rule id -- the marker suppresses nothing
* [`review-marker-placeholder-hash`](Rule-Examples-review-markers#review-marker-placeholder-hash) - dl:ok carries a placeholder or malformed @hash (e.g. @0000) -- it suppresses nothing; re-record it with `allow`
* [`review-marker-reason-unreviewed`](Rule-Examples-review-markers#review-marker-reason-unreviewed) - dl:ok reason has no REVIEWED \<yyyy-mm-dd> stamp, or it is older than max\_age\_days -- re-read the reason and re-stamp it
* [`review-marker-remeasured`](Rule-Examples-review-markers#review-marker-remeasured) - dl:ok marker still valid but stamped under the 1.51.0 hash or an older measure algorithm -- re-measured under the v2 hash; re-stamp with `allow` (OFF: a default run prints one stderr summary line instead)
* [`review-marker-stale`](Rule-Examples-review-markers#review-marker-stale) - dl:ok marker no longer matches the line it reviews -- the finding is reported again; re-review and re-mark
* [`review-marker-unused`](Rule-Examples-review-markers#review-marker-unused) - dl:ok marker records a finding that no longer occurs -- remove the marker

## security

* [`alloc-size-from-data`](Rule-Examples-security#alloc-size-from-data) - Memory is sized (SetLength, GetMem, AllocMem, ReallocMem, Stream.Size) by a number read from a stream, reader or handle in the same routine, with no comparison with an upper limit in between: damaged or hostile data can ask for gigabytes (CWE-789)
* [`bidi-control`](Rule-Examples-security#bidi-control) - Bidirectional control character in the source: the code can read differently from how it compiles
* [`cleartext-credential-storage`](Rule-Examples-security#cleartext-credential-storage) - Secret stored in clear text (CWE-312, CWE-256) -- WriteString of a password/secret/token key; encrypt it (DPAPI) or keep it in a secret store.
* [`cleartext-protocol`](Rule-Examples-security#cleartext-protocol) - Clear-text protocol (CWE-319) -- FTP and Telnet send credentials and data unencrypted; use SFTP / FTPS (TIdFTP with UseTLS) or SSH.
* [`cleartext-transport`](Rule-Examples-security#cleartext-transport) - Cleartext transport (CWE-319) -- an http:// URL or TLS switched off; use https:// / UseTLS = utUseRequireTLS.
* [`cookie-not-httponly`](Rule-Examples-security#cookie-not-httponly) - Cookie readable from script (CWE-1004) -- HttpOnly := False lets any script on the page, and so any XSS flaw, read the session cookie; set HttpOnly := True.
* [`cookie-not-secure`](Rule-Examples-security#cookie-not-secure) - Cookie sent without the Secure flag (CWE-614) -- it also travels over plain HTTP, where a network observer reads the session id; set Secure := True.
* [`cookie-without-secure`](Rule-Examples-security#cookie-without-secure) - A routine that adds a response cookie (Cookies.Add, TIdCookie.Create) and never mentions Secure or HttpOnly: the missing flag(s) are named (CWE-614 / CWE-1004)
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
* [`file-exists-toctou`](Rule-Examples-security#file-exists-toctou) - FileExists / DirectoryExists followed by opening the same path is a check-then-use race (CWE-367): open it inside try..except and handle EFOpenError instead.
* [`fixed-cipher-iv`](Rule-Examples-security#fixed-cipher-iv) - A constant initialisation vector (string literal, BytesOf of a literal or a name from a const section of the unit) passed to Cipher.Init(Key, Bits, IV), SetIV / InitIV or assigned to .IV, in a unit that mentions a cipher (CWE-329)
* [`fixed-random-seed`](Rule-Examples-security#fixed-random-seed) - RandSeed set to a constant -- Random becomes predictable (CWE-336). Fine for tests/simulations; use Randomize (and a CSPRNG for secrets) otherwise.
* [`hardcoded-absolute-path`](Rule-Examples-security#hardcoded-absolute-path) - A hardcoded ABSOLUTE root -- a drive letter or a UNC lead. A COMPLETE path reaching a file/directory/ini/dataset-location sink reports at warning; a bare root at info; a literal reaching NO modelled sink at info, for review (a relative path and a bare file name + extension are allowed)
* [`hardcoded-connection-string`](Rule-Examples-security#hardcoded-connection-string) - Hardcoded connection string -- embeds credentials / environment coupling (CWE-798); load it from config.
* [`hardcoded-credential`](Rule-Examples-security#hardcoded-credential) - Hardcoded credential -- a secret-like const is set to a string literal (CWE-798); load it from config/secret store.
* [`hardcoded-crypto-key`](Rule-Examples-security#hardcoded-crypto-key) - A literal (or a const bound to one) used as the key of an HMAC or of a DCP / Indy cipher: the key ships in the binary. IVs and keys from parameters, fields or calls are not reported
* [`hardcoded-ip-address`](Rule-Examples-security#hardcoded-ip-address) - Hardcoded IP address -- ties the code to one host/network; read it from config.
* [`homoglyph-identifier`](Rule-Examples-security#homoglyph-identifier) - Identifier that mixes Latin letters with look-alike Cyrillic or Greek letters
* [`insecure-temp-file`](Rule-Examples-security#insecure-temp-file) - File written to a hardcoded temp path (\\Temp\\, C:\\Temp) -- predictable/insecure location
* [`invisible-char`](Rule-Examples-security#invisible-char) - Invisible or zero-width character in the source text
* [`kdf-low-iterations`](Rule-Examples-security#kdf-low-iterations) - PBKDF2 with fewer than 10000 iterations (CWE-916) is cheap to brute-force: use at least 600000 for PBKDF2-HMAC-SHA256, or a memory-hard KDF (bcrypt / scrypt / Argon2).
* [`loadlibrary-relative-name`](Rule-Examples-security#loadlibrary-relative-name) - LoadLibrary with a bare DLL name is searched for in the application/current directory (DLL hijack, CWE-427) -- load by full path (ExtractFilePath(ParamStr(0)) + name) or use a KnownDLL.
* [`named-pipe-default-security`](Rule-Examples-security#named-pipe-default-security) - CreateNamedPipe with no security attributes, or with a nil security descriptor: the default one lets every user read the pipe (CWE-276). A pipe that is only inbound is a hint
* [`network-client-without-timeout`](Rule-Examples-security#network-client-without-timeout) - Network client created without any timeout set -- a stalled peer blocks the caller indefinitely
* [`password-hash-no-salt`](Rule-Examples-security#password-hash-no-salt) - Password hashed without a salt (CWE-759) -- equal passwords give equal hashes and one rainbow table cracks them all; use a password KDF (PBKDF2, bcrypt, scrypt, Argon2) with a random per-user salt.
* [`path-traversal`](Rule-Examples-security#path-traversal) - Concatenated path passed to a file API -- path traversal risk
* [`predictable-cipher-iv`](Rule-Examples-security#predictable-cipher-iv) - Predictable initialisation vector (CWE-329) -- an IV filled from System.Random or reusing the key can be guessed, which breaks CBC / CTR / GCM; fill the IV from a CSPRNG (RAND\_bytes, BCryptGenRandom) per message.
* [`privileged-action-without-check`](Rule-Examples-security#privileged-action-without-check) - A privileged action named in the authorization block of the lint configuration is reached from an entry routine with none of the configured checks on the way (CWE-862). Needs --db and the configuration; reports nothing without them. lint-all only
* [`process-bare-exe-name`](Rule-Examples-security#process-bare-exe-name) - Process started by a bare executable name (CWE-426) -- the PATH and the current directory are searched, so a planted program can run instead; pass a full path.
* [`random-without-randomize`](Rule-Examples-security#random-without-randomize) - Random is used but the project never calls Randomize
* [`regex-redos-literal`](Rule-Examples-security#regex-redos-literal) - A literal regular expression with a repeated group that contains a repetition, or a repeated group with two identical alternatives (catastrophic backtracking, CWE-1333). Atomic groups and possessive quantifiers are exempt
* [`root-certificate-added`](Rule-Examples-security#root-certificate-added) - A certificate is added to the trusted root store
* [`rsa-key-too-short`](Rule-Examples-security#rsa-key-too-short) - An RSA key generated with a literal size below 2048 bits: RSA\_generate\_key / RSA\_generate\_key\_ex, EVP\_PKEY\_CTX\_set\_rsa\_keygen\_bits, Generate\*RSA\*Key\* calls, BCryptGenerateKeyPair in a unit that names BCRYPT\_RSA, or an RSA...Bits / Size / Length assignment (CWE-326)
* [`rsa-weak-padding`](Rule-Examples-security#rsa-weak-padding) - RSA encryption without OAEP (CWE-780) -- PKCS#1 v1.5 encryption padding is open to padding-oracle attacks and no padding is textbook RSA; use RSA\_PKCS1\_OAEP\_PADDING.
* [`secret-in-config-file`](Rule-Examples-security#secret-in-config-file) - A line of a configuration file next to the sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) holds a value with the shape of a known secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header); documentation placeholders are not reported (CWE-798)
* [`secret-literal-value`](Rule-Examples-security#secret-literal-value) - A string literal whose VALUE has the shape of a known secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header), whatever the name it is assigned to. Documentation placeholders (EXAMPLE, a repeated character) are not reported
* [`secret-read-not-decrypted`](Rule-Examples-security#secret-read-not-decrypted) - A secret-named key (Password, Token, ApiKey ...) read from a file (ReadString, GetValue, Values\[..]) in a unit that calls no decryption (decrypt, DPAPI, AES, cipher, base64): the file holds it in plain text (CWE-798)
* [`secret-value-in-config-file`](Rule-Examples-security#secret-value-in-config-file) - A line of a configuration file next to the sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) whose KEY names a secret (Password, Pwd, Secret, Token, ApiKey, PrivateKey ...) and whose value is plain text; a password in a connection string counts. Empty, placeholder, reference (${VAR}), encrypted or hashed values are not reported (CWE-798)
* [`seeded-csprng`](Rule-Examples-security#seeded-csprng) - Random generator seeded with a constant (CWE-336) -- every key, IV, salt or token it produces is reproducible; let the CSPRNG seed itself from the system (RAND\_poll, RandomSeed without arguments, BCryptGenRandom).
* [`server-header-version`](Rule-Examples-security#server-header-version) - Server header discloses the product version (CWE-200) -- a version number tells an attacker which known flaws to try; send the product name only, or no Server header.
* [`sql-injection-concat`](Rule-Examples-security#sql-injection-concat) - SQL string concatenated with a variable -- SQL injection risk (CWE-89); use a parameterized query.
* [`sql-injection-format`](Rule-Examples-security#sql-injection-format) - Format() with a %s value builds an SQL statement handed to SQL.Text / CommandText / SQL.Add / Open / ExecSQL: bind a value as a parameter, take a name from a fixed list or the schema. Not reported for numeric specifiers only, an identifier position ("%s"), or values wrapped in QuotedStr / IntToStr
* [`ssh-host-key-not-checked`](Rule-Examples-security#ssh-host-key-not-checked) - SSH host key accepted without a check (CWE-295) -- any machine that answers is taken for the server; keep StrictHostKeyChecking on with a known\_hosts file, or pass the expected host key.
* [`taint-command-injection`](Rule-Examples-security#taint-command-injection) - Tainted data reaches a process launch sink -- a catalogued source flows across routines into ShellExecute / CreateProcess / WinExec (CWE-78)
* [`taint-deserialization`](Rule-Examples-security#taint-deserialization) - Tainted data reaches a deserializer sink -- a catalogued source (request body) flows across routines into a component / object reader (CWE-502); a value cleaned by a deser sanitizer stops the path
* [`taint-format-string`](Rule-Examples-security#taint-format-string) - Tainted data reaches the FORMAT argument of Format / WideFormat / FmtStr / StrFmt / StrLFmt / FormatBuf / TStringBuilder.AppendFormat / Exception.CreateFmt -- a catalogued source flows across routines into a format slot (CWE-134 uncontrolled format string); tainted ARGUMENTS of a literal format are fine; command-line sources are trusted. OFF by default
* [`taint-html-output`](Rule-Examples-security#taint-html-output) - Tainted data reaches an HTML response write -- a catalogued source (request field) flows across routines into a response content member (CWE-79); an encoded value (html sanitizer) stops the path
* [`taint-log`](Rule-Examples-security#taint-log) - Tainted data reaches a log sink -- a catalogued source flows across routines into a log call (CWE-117 log forging); an encoded value stops the path
* [`taint-mail-header`](Rule-Examples-security#taint-mail-header) - Text from another machine reaches a mail header -- a request field or a response body flows across routines into TIdMessage.Subject / .Organization / .References / .InReplyTo / .MsgId / .ContentType / .ExtraHeaders / .AddHeader, TIdEMailAddressItem.Address or the subject of TIdSMTP.QuickSend (CWE-93); a line break in it adds headers or recipients. A routine that tests for or removes line breaks stops the path. OFF by default
* [`taint-open-redirect`](Rule-Examples-security#taint-open-redirect) - Tainted data reaches a redirect target -- a catalogued source (request field) flows across routines into TWebResponse.SendRedirect / .Location or TIdHTTPResponseInfo.Redirect / .Location (CWE-601 open redirect); every tainted target reports (a relative path cannot be told from an absolute URL). OFF by default
* [`taint-path-traversal`](Rule-Examples-security#taint-path-traversal) - Tainted data reaches a file-system path sink -- a catalogued source flows across routines into a file / directory API (CWE-22)
* [`taint-regex-injection`](Rule-Examples-security#taint-regex-injection) - Tainted data reaches a regular-expression PATTERN -- a catalogued source flows across routines into TRegEx.Create, the static TRegEx.IsMatch / Match / Matches / Replace / Split pattern argument or TPerlRegEx.RegEx (CWE-1333); the input argument is not a sink; TRegEx.Escape / TPerlRegEx.EscapeRegExChars stop the path. OFF by default
* [`taint-resource-injection`](Rule-Examples-security#taint-resource-injection) - Text names the database a program opens -- a catalogued source (request field, edit box, command line, file, database column) flows across routines into ConnectionString of a FireDAC or ADO connection or Params.Database of a FireDAC connection or definition (CWE-99 resource injection); a fixed name never fires. The FireDAC raw macro writes (AsRaw, Value) stay with taint-sql-injection. OFF by default
* [`taint-sql-injection`](Rule-Examples-security#taint-sql-injection) - Tainted data reaches an SQL text sink -- a catalogued source (command line, edit control, request) flows across routines into ExecSQL / SQL.Text (CWE-89)
* [`taint-ssrf`](Rule-Examples-security#taint-ssrf) - Tainted data reaches the URL of an outgoing HTTP request -- a catalogued source (request field, command line, file, database column) flows across routines into the URL argument of TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest or TNetHTTPClient.\* (CWE-918 server-side request forgery); only the URL argument is a sink, a fixed URL never fires, and there is no catalogued sanitizer (an allow-list check needs a dl:ok review); the Delete verbs are not catalogued (they collide with System.Delete). OFF by default
* [`taint-weak-crypto`](Rule-Examples-security#taint-weak-crypto) - Text from another machine picks a cipher or decides a certificate check -- a request field or a response body flows across routines into the Indy SSLOptions.CipherList, OpenSSL EVP\_get\_cipherbyname / EVP\_get\_digestbyname or the CNG BCryptOpenAlgorithmProvider algorithm id (CWE-327), or into Indy SSLOptions.VerifyMode / .VerifyDepth, the Accepted result of a TCertificate validation handler, the Result of a TIdX509 verify handler or the WinHTTP / WinInet SECURITY\_FLAGS option (CWE-295). A fixed name never fires; a conversion such as StrToIntDef or StrToBool does not clean the value. tls-verification-disabled reports the fixed off-switches. OFF by default
* [`tls-verification-disabled`](Rule-Examples-security#tls-verification-disabled) - TLS certificate verification is switched off
* [`typed-text-in-sql-literal`](Rule-Examples-security#typed-text-in-sql-literal) - The text of an edit control stands between quotes of an SQL or filter text: a name with an apostrophe (O'Brien) breaks the statement, and a text made for it changes the statement; use a parameter, in a filter QuotedStr
* [`unsafe-shellexecute`](Rule-Examples-security#unsafe-shellexecute) - A command line built at runtime: WinExec/CreateProcess with a non-literal command, or ShellExecute with runtime parameters, a non-plain verb, or an interpreter as lpFile
* [`weak-cipher`](Rule-Examples-security#weak-cipher) - Broken cipher or mode (DES, 3DES, RC2, RC4, ECB)
* [`weak-hash-for-secret`](Rule-Examples-security#weak-hash-for-secret) - Weak hash/cipher (MD5, SHA-1, DES, RC4, SSLv2/3) in a routine that handles a secret (CWE-328, CWE-327) -- use SHA-256+ with a salted KDF (PBKDF2/bcrypt/Argon2) or TLS 1.2+.
* [`weak-hash`](Rule-Examples-security#weak-hash) - MD4 / MD5 / SHA-1 hash (CWE-328) -- collisions are practical, so a signature, token or integrity check built on it can be forged; use SHA-256 or better (THashSHA2). OFF by default: review it, a plain checksum or cache key is fine.
* [`weak-random-for-security`](Rule-Examples-security#weak-random-for-security) - A security-named variable is generated with System.Random (not a CSPRNG)
* [`weak-tls-version`](Rule-Examples-security#weak-tls-version) - A protocol older than TLS 1.2 (SSLv2, SSLv3, TLS 1.0, TLS 1.1) is enabled on an Indy SSLOptions.Method / SSLVersions or a THTTPClient.SecureProtocols
* [`web-route-any-method`](Rule-Examples-security#web-route-any-method) - Web route accepts every HTTP method (CWE-352) -- a state-changing action reachable by GET can be triggered cross-site; set MethodType to mtGet / mtPost / .. or register THorse.Get / Post instead of All.
* [`world-access-dacl`](Rule-Examples-security#world-access-dacl) - A security descriptor lets every user write to or control a pipe, file or other kernel object: a NULL DACL, an SDDL text that allows Everyone or Anonymous to write, or an access entry for EVERYONE with write rights (CWE-732)
* [`writable-executable-memory`](Rule-Examples-security#writable-executable-memory) - Memory requested writable and executable at the same time
* [`xml-external-entities-enabled`](Rule-Examples-security#xml-external-entities-enabled) - XML external entities / DTD processing enabled (CWE-611, XXE) -- keep resolveExternals False and ProhibitDTD True for untrusted XML.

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
* [`foreign-form-control-access`](Rule-Examples-structure#foreign-form-control-access) - Code reaches a control of another unit's form through its global variable (Form2.Edit1) -- the units are coupled to the form layout
* [`function-body-omits-result-type`](Rule-Examples-structure#function-body-omits-result-type) - The head of a function body leaves the result type out: it stands in the declaration only
* [`goto-statement`](Rule-Examples-structure#goto-statement) - goto statement is generally considered harmful
* [`grouped-declaration`](Rule-Examples-structure#grouped-declaration) - Several names are declared in one declaration (A, B: T); declare each name on its own line.
* [`implicit-package-import`](Rule-Examples-structure#implicit-package-import) - Package unit uses a project unit that is not in contains or a required package (W1033)
* [`inline-declaration-explicit-type`](Rule-Examples-structure#inline-declaration-explicit-type) - Inline declaration without a written type (var X := ..., for var I := ..., for var S in ..., const C = ...): the type is inferred from the initializer -- write it (var X: Integer := 5) where the code style asks for explicit types.
* [`interface-without-guid`](Rule-Examples-structure#interface-without-guid) - Interface declared without a GUID -- Supports / QueryInterface / 'as' cannot ask for it; add \['{...}'] (Ctrl+Shift+G in the IDE).
* [`line-too-long`](Rule-Examples-structure#line-too-long) - Line longer than 1020 characters -- dcc64 compiles it only at some file offsets (F2069)
* [`local-hides-unit-level-name`](Rule-Examples-structure#local-hides-unit-level-name) - Local variable or parameter hides a variable, a constant or a function without parameters of the unit or of a used unit
* [`local-shadows-field`](Rule-Examples-structure#local-shadows-field) - Local variable or parameter has the same name as a field of the class -- it hides the field and invites mistakes
* [`method-order`](Rule-Examples-structure#method-order) - Method bodies are not in the order of the class declaration
* [`mixed-case-hex`](Rule-Examples-structure#mixed-case-hex) - Hex literal mixes upper- and lower-case digits -- pick one case so the value reads consistently.
* [`multiple-statements-per-line`](Rule-Examples-structure#multiple-statements-per-line) - Two or more statements share one source line
* [`nested-with`](Rule-Examples-structure#nested-with) - Nested with statement (scope highly ambiguous)
* [`own-class-member-count`](Rule-Examples-structure#own-class-member-count) - A class has more than 60 members
* [`own-form-uses-data-layer`](Rule-Examples-structure#own-form-uses-data-layer) - A form unit uses a unit of the data layer
* [`own-query-outside-datamodule`](Rule-Examples-structure#own-query-outside-datamodule) - A query component lies on a form, not on a data module
* [`own-sql-names-table`](Rule-Examples-structure#own-sql-names-table) - SQL text in the code names a table of the list
* [`public-field`](Rule-Examples-structure#public-field) - Public field on a class breaks encapsulation -- a read-only property already fronts it; keep the field private behind that property.
* [`sql-select-star`](Rule-Examples-structure#sql-select-star) - SELECT \* returns whatever columns the table has today -- name the columns you need.
* [`superfluous-semicolon`](Rule-Examples-structure#superfluous-semicolon) - A ';' that forms an empty statement: after another ';', after a statement that already ends in ';', or right after begin / try / repeat / except / finally / else / initialization. The empty body of if / for / while / with is left to empty-conditional / empty-loop-body
* [`tab-character`](Rule-Examples-structure#tab-character) - A source line holds a TAB character: one finding per line, at the first TAB. tab\_width (thresholds."tab-character.tab-width", default 8) sets the stops the fix expands to
* [`trailing-whitespace`](Rule-Examples-structure#trailing-whitespace) - A source line ends in a space or a TAB. The content lines of a '''multi-line string are data and are not reported
* [`type-alias-not-distinct`](Rule-Examples-structure#type-alias-not-distinct) - A plain alias of a named integer or string type (TPlanID = TSystID): the two are interchangeable, so ids of two kinds mix. Write = type X for a distinct type
* [`unit-missing-from-uses`](Rule-Examples-structure#unit-missing-from-uses) - An identifier no declaration in scope explains but that a unit the file does not use declares in its interface -- names the unit and the uses clause to add it to (interface when the name is used there, else implementation; cycle-checked)
* [`uses-not-alphabetical`](Rule-Examples-structure#uses-not-alphabetical) - A unit's uses clause not in alphabetical order inside one group (a comment, a directive or a blank line starts a new group, and so does a change of namespace root: Winapi / System / Vcl / own units are never compared; programs, libraries and packages are not checked; silent when the index shows two units it would swap declare one name or a helper for one type). Reported only in a unit whose same-group pairs are already at least threshold % in order (a slip in a sorted unit); threshold 0 reports every unsorted group. Style policy, OFF by default; the fix is risky (the last unit wins a name clash, and the order is the initialization order) and manual-only
* [`with-multiple-items`](Rule-Examples-structure#with-multiple-items) - 'with A, B do' lists multiple objects -- name resolution is highly ambiguous; use explicit qualified access.
* [`with-statement`](Rule-Examples-structure#with-statement) - 'with' statement makes symbol scope ambiguous
* [`write-only-property`](Rule-Examples-structure#write-only-property) - Property has a write accessor but no read accessor

## ui

* [`setfocus-in-formcreate`](Rule-Examples-ui#setfocus-in-formcreate) - SetFocus called from the handler the DFM binds as the form's OnCreate: the form is not visible yet and the call raises EInvalidOperation

## visual

* [`ampersand-in-caption`](Rule-Examples-visual#ampersand-in-caption) - A caption takes a file name or a name from the database and swallows its ampersand: R&D reads RD; lint-all only
* [`colour-fixed-in-code`](Rule-Examples-visual#colour-fixed-in-code) - Code gives a control black, white or grey where a system colour fits, or a real background colour without a text colour: a dark style or a high-contrast theme makes the text unreadable
* [`date-order-fixed-on-screen`](Rule-Examples-visual#date-order-fixed-on-screen) - The screen shows day and month in a fixed order, whatever the country setting says; lint-all only
* [`devexpress-with-vcl-style`](Rule-Examples-visual#devexpress-with-vcl-style) - A program with DevExpress controls sets a VCL style; the vendor calls the two not compatible; lint-all only
* [`dfm-accelerator-twice`](Rule-Examples-visual#dfm-accelerator-twice) - Two controls in different containers of a form, or in a form and its ancestor or frame, answer to the same Alt key; siblings are reported by dfm-conflicting-accelerator; lint-all only
* [`dfm-access-key-missing`](Rule-Examples-visual#dfm-access-key-missing) - Most controls of a form can be reached with Alt and a letter, a few cannot: one finding per form; lint-all only
* [`dfm-button-heights`](Rule-Examples-visual#dfm-button-heights) - Buttons beside each other in the button row of a dialog have different heights; lint-all only
* [`dfm-button-order`](Rule-Examples-visual#dfm-button-order) - The buttons of a dialog are not in the order of Windows: OK, Cancel, Apply, Help; lint-all only
* [`dfm-button-wrong-result`](Rule-Examples-visual#dfm-button-wrong-result) - A button says Cancel and closes the dialog with OK, or the reverse; lint-all only
* [`dfm-caption-cut`](Rule-Examples-visual#dfm-caption-cut) - The caption of a button, check box, radio button or group box is wider than the control allows, or the title of a grid column is wider than the column; lint-all only
* [`dfm-colour-fixed`](Rule-Examples-visual#dfm-colour-fixed) - A form stores black, white or grey where a system colour fits (clWindow, clBtnFace, clWindowText): one finding per form with the first places; lint-all only
* [`dfm-colour-half-pair`](Rule-Examples-visual#dfm-colour-half-pair) - A control has a fixed background and a text colour that follows Windows, the style or the skin, or the reverse: in a dark style the text cannot be read; one finding per form; lint-all only
* [`dfm-colour-ignored-by-style`](Rule-Examples-visual#dfm-colour-ignored-by-style) - The program sets a VCL style and a control has a colour that the style never shows, because StyleElements holds seClient or seFont; one finding per form; lint-all only
* [`dfm-colour-pair-mixed`](Rule-Examples-visual#dfm-colour-pair-mixed) - A control has the background of one pair of system colours and the text colour of another, for example clHighlight without clHighlightText; one finding per form; lint-all only
* [`dfm-command-no-ellipsis`](Rule-Examples-visual#dfm-command-no-ellipsis) - A command starts by asking for a file, colour or printer, and its caption has no ellipsis; lint-all only
* [`dfm-command-text-twice`](Rule-Examples-visual#dfm-command-text-twice) - Two items of one menu, or two buttons beside each other, have the same text and do different things; lint-all only
* [`dfm-control-cut-at-open`](Rule-Examples-visual#dfm-control-cut-at-open) - A control ends outside its parent at the size the window opens with, so the user sees all of it only after making the window larger; lint-all only
* [`dfm-control-never-on`](Rule-Examples-visual#dfm-control-never-on) - A control is disabled or hidden in the form file, and no code names it: nobody can use it; lint-all only
* [`dfm-control-outside-parent`](Rule-Examples-visual#dfm-control-outside-parent) - A control reaches past the edge of its parent, or lies wholly outside it, on a side where the parent does not grow with the window, so the user never sees that part, or a button does since the window frame of Windows 10 takes more room; lint-all only
* [`dfm-control-overlap`](Rule-Examples-visual#dfm-control-overlap) - Two controls of one parent overlap by a narrow strip at their edges; lint-all only
* [`dfm-controls-same-place`](Rule-Examples-visual#dfm-controls-same-place) - Two controls of one parent have the same place, or one lies inside the other, and no code shows or hides one of them; lint-all only
* [`dfm-default-caption`](Rule-Examples-visual#dfm-default-caption) - The user reads a text of the designer: Button1, Label1, Edit1, Form1; lint-all only
* [`dfm-default-twice`](Rule-Examples-visual#dfm-default-twice) - Two buttons of a form have Default = True: Enter presses only one of them; lint-all only
* [`dfm-destructive-default`](Rule-Examples-visual#dfm-destructive-default) - A button that deletes, discards or overwrites has Default = True, so Enter does it; lint-all only
* [`dfm-dialog-no-default`](Rule-Examples-visual#dfm-dialog-no-default) - Enter does nothing in a dialog with an OK button: no button has Default = True; lint-all only
* [`dfm-dialog-no-escape`](Rule-Examples-visual#dfm-dialog-no-escape) - Esc does nothing in a dialog: no button has Cancel = True and no code looks at the key; lint-all only
* [`dfm-dialog-position`](Rule-Examples-visual#dfm-dialog-position) - A dialog opens at a fixed point of the screen instead of over its owner; lint-all only
* [`dfm-duplicate-tab-order`](Rule-Examples-visual#dfm-duplicate-tab-order) - Two sibling controls of a form file store the same TabOrder -- the Tab key visits them in an arbitrary order
* [`dfm-ellipsis-dots`](Rule-Examples-visual#dfm-ellipsis-dots) - A caption ends in two or four dots instead of an ellipsis; lint-all only
* [`dfm-font-too-small`](Rule-Examples-visual#dfm-font-too-small) - The text of a control is smaller than 8 points; lint-all only
* [`dfm-form-not-scaled`](Rule-Examples-visual#dfm-form-not-scaled) - One form has Scaled = False, the others of the program do not: with large fonts it stays small beside them; lint-all only
* [`dfm-form-off-screen`](Rule-Examples-visual#dfm-form-off-screen) - A form with Position = poDesigned was saved at a place outside the screen; lint-all only
* [`dfm-hint-too-long`](Rule-Examples-visual#dfm-hint-too-long) - A hint has more than 25 words; lint-all only
* [`dfm-icon-button-no-hint`](Rule-Examples-visual#dfm-icon-button-no-hint) - A button shows a picture without a caption and has no hint; lint-all only
* [`dfm-input-no-label`](Rule-Examples-visual#dfm-input-no-label) - An edit, combo box or similar input has no label beside or above it and no TextHint; lint-all only
* [`dfm-label-overlap`](Rule-Examples-visual#dfm-label-overlap) - The text of a label lies under another control or on another text, so the user cannot read all of it; lint-all only
* [`dfm-mixed-fonts`](Rule-Examples-visual#dfm-mixed-fonts) - The texts of a form use several font faces, or more than three sizes: one finding per form; lint-all only
* [`dfm-old-bevel`](Rule-Examples-visual#dfm-old-bevel) - A control has the raised or lowered 3D border of old Windows: a bevel, or a panel with BevelOuter, also when the form does not say so because it is the default of the class; lint-all only
* [`dfm-radio-count`](Rule-Examples-visual#dfm-radio-count) - A single radio button, or more than seven in one group; lint-all only
* [`dfm-radio-none-selected`](Rule-Examples-visual#dfm-radio-none-selected) - A radio group opens without a selected option, and no code selects one; lint-all only
* [`dfm-resize-leaves-empty`](Rule-Examples-visual#dfm-resize-leaves-empty) - The window can be made larger, but its grid, list or memo keeps its size; lint-all only
* [`dfm-scaled-at-load`](Rule-Examples-visual#dfm-scaled-at-load) - TextHeight does not fit the font of the form, so the Delphi of the project (Delphi 5 and older) multiplies every control when it loads the form: controls leave the window (error), or stand closer to its edge or get too small for their text (warning); lint-all only
* [`dfm-shortcut-alt-letter`](Rule-Examples-visual#dfm-shortcut-alt-letter) - A shortcut Alt and a letter takes the key away from a menu or control with that underlined letter; lint-all only
* [`dfm-shortcut-ctrl-alt`](Rule-Examples-visual#dfm-shortcut-ctrl-alt) - A shortcut Ctrl+Alt and a letter or digit: on many keyboards that is AltGr and types a character; lint-all only
* [`dfm-shortcut-known-key`](Rule-Examples-visual#dfm-shortcut-known-key) - A shortcut everybody knows, Ctrl+C or Ctrl+S, does something else; lint-all only
* [`dfm-skin-differs`](Rule-Examples-visual#dfm-skin-differs) - A DevExpress control has its own SkinName, NativeStyle or Kind, different from the skin controller of the program; one finding per form; lint-all only
* [`dfm-submenu-ellipsis`](Rule-Examples-visual#dfm-submenu-ellipsis) - A menu item that opens a submenu ends in dots, which promise a dialog; lint-all only
* [`dfm-tab-order-not-visual`](Rule-Examples-visual#dfm-tab-order-not-visual) - The Tab key goes from one control to the control above it in the same column, or to the left of it in the same row
* [`dfm-tabs-single`](Rule-Examples-visual#dfm-tabs-single) - A page control has a single tab, and no code adds another; lint-all only
* [`dfm-tabstop-off`](Rule-Examples-visual#dfm-tabstop-off) - Controls of a form cannot be reached with the keyboard: TabStop = False and no Alt key, one finding per form; lint-all only
* [`dfm-target-too-small`](Rule-Examples-visual#dfm-target-too-small) - A button is smaller than 16 x 16 pixels at 96 dpi and hard to hit; lint-all only
* [`dfm-text-cut`](Rule-Examples-visual#dfm-text-cut) - The text of a label or static text is wider or higher than the control, or an edit or data field is lower than a line of its font, so the user sees a part of it; lint-all only
* [`dfm-text-low-contrast`](Rule-Examples-visual#dfm-text-low-contrast) - The colour of a text is so close to its background that it is hard to read: contrast below 3 : 1, below 4.5 : 1 for text of normal size when the form fixes both colours; lint-all only
* [`dfm-window-too-big`](Rule-Examples-visual#dfm-window-too-big) - A window of fixed size does not fit on a screen of 1366 x 768; lint-all only
* [`font-not-allowed`](Rule-Examples-visual#font-not-allowed) - A form or code sets a font that is not in the list "allowed\_fonts" of drag-lint-lint.json; without this list the rule reports nothing
* [`font-not-made-for-size`](Rule-Examples-visual#font-not-made-for-size) - A font made for headings at the size of a text, one made for small texts in a large size, or a light font so small that its strokes turn grey; lint-all only
* [`font-not-on-this-pc`](Rule-Examples-visual#font-not-on-this-pc) - A form names a font that is not on this PC, so Windows draws another one and the developer does not see the real form: one finding per font; the result depends on the PC, so leave it off on a build server; lint-all only
* [`font-size-not-in-font`](Rule-Examples-visual#font-size-not-in-font) - A form uses a bitmap font (MS Sans Serif, Small Fonts, Courier) in a size the font does not have: Windows takes another size or enlarges the letters; lint-all only
* [`font-too-small-to-read`](Rule-Examples-visual#font-too-small-to-read) - The small letters of a font are lower than those of Tahoma 8 in the size a form or code gives it (Calibri 8, Courier New 8, Tahoma 7): one finding per form, font and size, with the size that reaches them; lint-all only
* [`label-accelerator-without-focuscontrol`](Rule-Examples-visual#label-accelerator-without-focuscontrol) - A label caption has an accelerator (&Name) but no FocusControl -- Alt+letter does nothing
* [`message-box-in-loop`](Rule-Examples-visual#message-box-in-loop) - A message box in a loop: the user has to close one per pass; lint-all only
* [`msg-destructive-default`](Rule-Examples-visual#msg-destructive-default) - A message box asks before something is deleted or overwritten, and Enter answers Yes; lint-all only
* [`msg-icon`](Rule-Examples-visual#msg-icon) - The icon of a message box contradicts its text: a failure with the icon for information, a success as an error; lint-all only
* [`msg-ok-cancel-question`](Rule-Examples-visual#msg-ok-cancel-question) - A message box asks a question and offers OK and Cancel instead of Yes and No; lint-all only
* [`msg-question-buttons`](Rule-Examples-visual#msg-question-buttons) - The buttons of a message box do not fit its text: a statement with Yes and No, or Yes and Cancel without No; lint-all only
* [`msg-wording`](Rule-Examples-visual#msg-wording) - A message shouts (capital letters, several exclamation marks) or frightens (illegal, fatal, abort); lint-all only
* [`paint-colour-half-pair`](Rule-Examples-visual#paint-colour-half-pair) - An owner-draw or custom-draw handler sets a fixed background and leaves the text colour to the control, or the reverse: with a dark style or skin the text cannot be read
* [`paint-colour-not-styled`](Rule-Examples-visual#paint-colour-not-styled) - A program with a VCL style paints with a system colour (clWindow, clBtnFace) without StyleServices.GetSystemColor: Windows gives its own colour, not the one of the style

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
