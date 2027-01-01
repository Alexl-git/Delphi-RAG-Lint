unit DRagLint.Diagnostics.DeadCodeChecks;  // dl:ok unit-too-large@6d72 -- REVIEWED 2026-11-21 SLZ-S04: 3391 lines; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

{ v0.68 -- dead-code / redundant-code rules (pure AST, no DB required).
  Rules implemented here:
    unused-parameter     : a routine parameter never referenced in the body.
    identical-then-else  : an if-else whose then and else branches are textually
                           identical (copy-paste bug).
    referenced-never-set : a private/strict-private class field that is read in
                           at least one method body but never written anywhere in
                           the class -- always holds its zero value (latent bug).
    redundant-parentheses: (v0.70) an exprParens wrapping either another
                           exprParens ('((X))') or a lone atomic term ('(X)',
                           '(1)'); severity 'hint'. Composite inner expressions
                           are not flagged, and initializer/constructor contexts
                           (const/var defaultValue, arr/rec initializers) are
                           skipped -- there '(x)' is a required constructor
                           (conservative, near-zero FP).
    commented-out-code   : (v0.70) a comment whose ENTIRE stripped text is a
                           single statement -- an anchored 'lhs := rhs;' with a
                           bare lvalue path, or 'idpath(...);'. Prose that merely
                           quotes ':=' or a call inside a sentence is NOT flagged
                           (that was the dominant false positive). Severity
                           'hint'; directives and doc comments are skipped.
    function-result-ignored: (v0.71) a bare-statement call (exprCall whose parent
                           is a 'statement' node) to an UNqualified identifier
                           naming a SAME-UNIT function (a declProc carrying a
                           return-type 'type' field) -- the return value is
                           discarded. Same-unit + pure AST (no symbol store);
                           cross-unit callees are not resolved. Severity 'hint'.
    magic-literal        : (v0.79, #14, Fowler "Replace Magic Literal") a
                           numeric literal not in the set 0, 1, -1, 2 and not
                           the direct value of a const/resourcestring/enum-
                           value/default-param, a case label, a range bound,
                           or a typed-const-array initializer element. Numbers
                           only. Severity 'hint'; OFF by default (medium-FP,
                           opt-in).
    boolean-flag-parameter: (v0.79, #14, Fowler "Remove Flag Argument") a
                           routine parameter typed exactly Boolean whose
                           identifier is referenced inside an if/ifElse/while/
                           repeat CONDITION, or is the case selector, inside
                           the routine body -- it selects behavior rather than
                           carrying data. Skips override methods (contract-
                           bound signature), event-handler-shaped routines
                           (any parameter named Sender) and 'out' parameters
                           (a result, not a flag), 'var' parameters the body
                           assigns or hands on (a result carried on; one that
                           is only read still flags) and write accessors of a
                           property of this file (2.18). A comparison with
                           another value (AValue <> FValue) and an argument or
                           index inside the condition do not select (2.18).
                           Severity 'hint'.
    message-chain         : (v0.79, #14, Fowler "Hide Delegate") a member-access
                           chain 'a.b.c.d...' in VALUE-expression context deeper
                           than a configurable threshold (default 4 dotted
                           hops -- fires at 5+). Only 'exprDot' nodes count (a
                           left-nested lhs/rhs chain); the walk drills through an
                           intermediate 'exprCall' via its 'entity' field so
                           'a.b().c().d' also counts as a chain. Qualified type/
                           unit names use distinct node types in this grammar
                           ('typerefDot' for ancestor/typeref position,
                           'moduleName' for the uses clause) so they never match
                           'exprDot' and need no separate exemption. Flagged once
                           at the outermost 'exprDot' of the chain (a node whose
                           parent is not itself a link in the same chain).
                           Severity 'hint', configurable threshold.
    public-writable-field : (v0.79, #14, Fowler "Encapsulate Variable") a
                           'declField' under an EXPLICIT 'public' visibility
                           section ('declSection' carrying a 'kPublic' token
                           child) of a class ('declClass' without a 'kRecord'
                           token). Excludes: records (legitimately expose
                           fields), 'published' sections (auto-generated DFM
                           components -- huge noise if flagged), and the
                           implicit/default section (members listed before any
                           visibility keyword -- also the published-DFM-dump
                           shape). Severity 'info'; OFF by default -- FP-sanity
                           over src/ found 44 findings concentrated in 6/103
                           files, almost all intentional public field-bag
                           "record-like classes" (e.g. TCfgBlock/TCfg internal
                           data carriers, plugin form-helper classes) rather
                           than scattered accidental encapsulation breaks.
    loop-control-flag      : (v0.79, #14, Fowler "Replace Control Flag with
                           Break") a while/repeat loop whose CONDITION
                           references an identifier that is also assigned a
                           BARE True/False literal ('kTrue'/'kFalse' token,
                           never a computed boolean) somewhere inside the loop
                           BODY -- the "flag variable drives the exit" pattern
                           a 'Break' would express more directly. Severity
                           'hint'; OFF by default -- heuristic and the
                           riskiest rule of the v0.79 batch (a benign var that
                           happens to be both referenced in the condition and
                           reset to True/False inside the loop for unrelated
                           reasons would also trip it), gated on src/ FP-sanity. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Diagnostics.ParseCache  // dl:ok uses-movable-to-implementation@c2c5 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  ;

type
  /// <summary>Dead-code checks that operate on a single .pas file using the
  /// tree-sitter AST only; no symbol-store or DB is required.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDeadCodeChecker = class
  public
    /// <summary>Runs the dead-code rules against a single .pas file and
    /// returns one TLintFinding per violation.</summary>
    /// <param name="AFile">Absolute path to the .pas source file.</param>
    /// <param name="AMinCaseBranches"><!-- drag-lint:auto type -->Integer = 2</param>
    /// <param name="AMaxBoolOps"><!-- drag-lint:auto type -->Integer = 4</param>
    /// <param name="AMaxUnitLines"><!-- drag-lint:auto type -->Integer = 2000</param>
    /// <param name="AMaxChainHops"><!-- drag-lint:auto type -->Integer = 4</param>
    /// <param name="AStore">The project index, or nil. With a 1.44+ index (ref_types, type_ancestors) three rules use static types: message-chain does not count a hop that returns the type of its receiver (a fluent call, a string helper), default-encoding-io decides text versus binary by TStrings ancestry, exception-constructed-but-not-raised decides by Exception ancestry. Nil, an index older than 1.44, or a type the index does not know: exactly today's name heuristics.</param>
    /// <param name="AFileId">The file's id in AStore; 0 means no facts.</param>
    /// <param name="ALibStore">The platform library index, or nil; without it an ancestry that leaves the project answers unknown.</param>
    /// <param name="ASkipEmptyBodyParams">True: unused-parameter skips a routine whose body is empty.</param>
    /// <param name="AKeep">2.5 PROFILECERT26: the run's keep predicate (rule id -> its findings survive the report
    /// filter), or nil for every rule. A rule it drops is not computed at all -- its sub-walk, its pass-1 collection
    /// and the type reader only it needs are skipped -- so a kept rule's findings are the same as with nil.</param>
    /// <returns>Array of findings (severity 'warning'); empty when the file is
    /// clean or could not be parsed.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Rules implemented: unused-parameter, identical-then-else,
    /// referenced-never-set, redundant-parentheses, commented-out-code, and
    /// function-result-ignored.
    /// unused-parameter guards (parameters NOT flagged even if unreferenced):
    /// - var/out parameters (caller-visible side effects).
    /// - Self (implicit class parameter).
    /// - Methods whose INTERFACE-SECTION declaration (declProc) carries virtual,
    /// dynamic, override, message, or abstract directives (contract-bound
    /// signatures; the parameter cannot be freely removed). Detection uses a
    /// two-pass approach: pass 1 collects the bare method names of all
    /// contract-bound declProc nodes (via procAttribute children), and pass 2
    /// skips any defProc whose unqualified name matches the collected set.
    /// NOTE: in Delphi implementation bodies (defProc), the override/virtual
    /// directives are NOT repeated -- they exist only on the interface-section
    /// declProc. This two-pass design correctly handles that grammar structure.
    /// - Routines with an 'asm' body (assembler block).
    /// - VCL/FMX event handlers: a routine whose FIRST parameter is named
    /// 'Sender' (case-insensitive) is treated as an event handler -- all of
    /// its parameters are fixed by the event-type signature and cannot be
    /// freely removed. The entire method is skipped. Additionally, any
    /// individual parameter named 'Sender' (any position) is also skipped
    /// as a defensive secondary guard (some handlers list Sender later).
    /// - external routines: these never reach the body pass at all. An
    /// 'external' declaration (both interface-section and implementation-
    /// section forms, e.g. `procedure Foo(A: Integer); external 'x.dll';`)
    /// is parsed by tree-sitter as a body-less declProc, NOT a defProc, so
    /// CheckUnusedParams (which only visits defProc nodes) is never invoked
    /// for it. Verified empirically: an external routine with an obviously-
    /// unused parameter produces zero unused-parameter findings. This is
    /// deliberate -- the external body is in a foreign module and the
    /// parameter cannot be removed.
    /// A routine that is HANDED SOMEWHERE as a value rather than called -- a bare
    /// identifier argument, an `@X` address-of, or the rhs of an assignment --
    /// is also skipped: its parameter list belongs to the procedural type it is
    /// being assigned to, so a parameter cannot be removed. Detected
    /// syntactically and same-file only (see CollectAddrTaken); matching is by
    /// BARE NAME, so a method sharing a name with an addr-taken free routine is
    /// skipped too, the same trade-off ContractMethods makes.
    /// Interface implementations: a class whose heritage lists an interface
    /// (a second heritage entry, `class(TInterfacedObject, IFoo)`) has every
    /// method declared outside a private / strict-private section skipped --
    /// the interface fixes those signatures, and which methods belong to a
    /// foreign interface is not visible to a same-file rule (YADF FP 2026-11-03,
    /// fixture tests\lint\unused-parameter-intf.pas). Known limitation: an
    /// interface method implemented by a PRIVATE method is still reported, and
    /// a non-interface public helper of such a class is not. Likewise a routine passed as a callback from a
    /// DIFFERENT unit is not seen -- that needs the store (refs.kind='read' rows
    /// already carry it) and is a documented follow-up, not a regression.
    /// identical-then-else emits one finding at the 'if' node when the then and
    /// else branches normalise to the same text. Plain 'if' nodes (no else) are
    /// not visited.
    /// referenced-never-set fires on a private or strict-private class field that
    /// is read in at least one method body of the same class but never assigned
    /// anywhere in the class. Guards (fields NOT flagged):
    /// - Fields outside private/strict-private sections (protected/public/
    /// published may be written from descendant units).
    /// - Fields on classes whose direct ancestor name ends with 'Form', 'Frame',
    /// or equals 'TComponent'/'TDataModule'/'TCustomForm' (case-insensitive) --
    /// DFM/RTTI streaming writes these fields invisibly.
    /// - Fields in the implicit-first section (published DFM component dump):
    /// a declField that is a direct child of declClass with no enclosing
    /// declSection is skipped.
    /// - Fields with 0 reads AND 0 writes (scope of unused-private-member,
    /// Task 6).
    /// - Fields the class calls a MEMBER on ('FRec.Reset;', 'FRec.Do(x)',
    /// 'Self.FRec.Reset'). A record-typed field mutated only through its own
    /// methods is never the lhs of an assignment, so counting assignments alone
    /// reported it as never written when the opposite was true. This is
    /// deliberately TYPE-AGNOSTIC -- the pass is single-file with no store and
    /// the record type is routinely declared in another unit -- so a class-typed
    /// 'FList.Add(x)' whose FList is never assigned also stops being reported.
    /// A member READ in value position ('X := FRec.Count') stays a read.
    /// Thread-safe if the parse cache is thread-safe for the caller's pattern;
    /// the checker itself has no shared mutable state.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: AfterDot, AKeep, AnsiChar, ArgsHaveNoEncoding, Asks, AtomicIncrement, BareInReach, BranchText, CallOnlyReads, CallReceiverField (+195 more)</para>
    /// <para>Returns: False; StartsText(KW_ELSE, Tail) and ((Length(Tail) = Length(KW_ELSE)) or not IsIdentContCh(Tail[Length(KW_ELSE) + 1])); (AClass = '') or Walk(PF.Tree.RootNode); (OpKind &lt;&gt; 'kXor') and Flat(N); ((Reader.Descends(Cls, 'TStrings') = tdYes) or (Reader.Descends(Cls, 'TStringList') = tdYes)); Cur.IsNull and (not Routine.IsNull) and UsesIn(Routine, False)</para>
    /// <para>Complexity: 45 (cyclomatic, outer body), 4540 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.TextBlocks.HideTextBlocks"/>
    /// <seealso cref="DRagLint.Diagnostics.DeadCodeChecks.AddLongLineFindings"/>
    /// <seealso cref="DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.CheckPublicWritableFields"/>
    /// <seealso cref="DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.CheckReferencedNeverSet"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; AMinCaseBranches: Integer = 2;
      AMaxBoolOps: Integer = 4; AMaxUnitLines: Integer = 2000;  // dl:ok large-magic-number@0555 -- REVIEWED 2026-11-21 SLZ-S04: literal 4,2000; threshold or capacity used once at its site; named constant would only rename the number
      AMaxChainHops: Integer = 4; const AStore: ISymbolStore = nil; AFileId: Int64 = 0;
      const ALibStore: ISymbolStore = nil; ASkipEmptyBodyParams: Boolean = True; // dl:ok default-parameter@a2f5 -- REVIEWED 2026-12-23 PROFILECERT26: the LSP / check-ast callers rely on these defaults; an overload would duplicate the whole signature
      const AKeep: TFunc<string, Boolean> = nil): TArray<TLintFinding>; // dl:ok default-parameter@df67 -- REVIEWED 2026-12-23 PROFILECERT26: the LSP / check-ast callers rely on these defaults; an overload would duplicate the whole signature
    /// <summary>2.5 PROFILECERT26: the number of Check calls (files) that entered the work of rule ARuleId since the
    /// last ResetRuleCounters; 0 for an id this checker does not emit.</summary>
    /// <param name="ARuleId">A dead-code rule id, e.g. 'unused-parameter'.</param>
    /// <returns>Files on which the rule's work ran.</returns>
    /// <remarks>Counted with an interlocked increment; safe across the lint-all file workers.</remarks>
    class function RuleEnteredFiles(const ARuleId: string): Integer; static;
    /// <summary>2.5 PROFILECERT26: zeroes every RuleEnteredFiles counter (once per lint-all run).</summary>
    class procedure ResetRuleCounters; static;
  end;

implementation

uses
  System.StrUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.TextBlocks
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.PascalText { SamePascalText -- identical-then-else }
  , DRagLint.Hover.Renderer { ParseSignatureParams }
  , DRagLint.Analysis.StructWalk
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Lint.RefTypeRules
  , TreeSitter
  , DRagLint.Lint.InReach;

const
  SEVERAL_TYPES = '?'; { in DeclTypes: a name with two or more types, none of them a string list }
  { a routine body of one statement that raises, or calls a routine named Raise.. }
  REFUSING_BODY_RX = '^begin\s*(raise\b[^;]*|((\w+\.)?Raise\w*|Raise\w*\.\w+)\s*(\([^;]*\))?)\s*;?\s*end\s*;?\s*$';
  { commented-out-code (1.67 FP-F1): the start of a DB-RAD generator region, blanks removed (same reading as
    DRagLint.Lint.GeneratedCode). A routine holding one was written by the generator's template. }
  DB_RAD_REGION_MARK = '{$REGION''DB-RAD';
  { commented-out-code: a doc example is indented at least this many columns deeper than the prose of its block }
  DOC_EXAMPLE_EXTRA_INDENT = 2;
  { commented-out-code: a prose comment line has at least this many blank-separated words }
  PROSE_MIN_WORDS = 4;

type
  { 2.5 PROFILECERT26: the rules Check emits, one gate each (DC_RULE_IDS spells them). }
  TDcRule = (dcUnusedParameter, dcIdenticalThenElse, dcReferencedNeverSet, dcRedundantParentheses,
    dcCommentedOutCode, dcFunctionResultIgnored, dcDestructorWithoutOverride, dcCaseWithTooFewBranches,
    dcBooleanExpressionComplexity, dcExceptionConstructedButNotRaised, dcDuplicateExceptionHandler,
    dcRepeatedElseIfCondition, dcPropertyReferencesItself, dcUnitTooLarge, dcWeakRandomForSecurity,
    dcCreateInsideTry, dcInsecureTempFile, dcMultipleStatementsPerLine, dcMagicLiteral, dcBooleanFlagParameter,
    dcMessageChain, dcPublicWritableField, dcLoopControlFlag, dcDefaultEncodingIo, dcDocOrphanBlock,
    dcLineTooLong, dcDivisionByZeroLiteral);

const
  DC_RULE_IDS: array[TDcRule] of string = (
    'unused-parameter', 'identical-then-else', 'referenced-never-set', 'redundant-parentheses',
    'commented-out-code', 'function-result-ignored', 'destructor-without-override',
    'case-with-too-few-branches', 'boolean-expression-complexity', 'exception-constructed-but-not-raised',
    'duplicate-exception-handler', 'repeated-else-if-condition', 'property-references-itself',
    'unit-too-large', 'weak-random-for-security', 'create-inside-try', 'insecure-temp-file',
    'multiple-statements-per-line', 'magic-literal', 'boolean-flag-parameter', 'message-chain',
    'public-writable-field', 'loop-control-flag', 'default-encoding-io', 'doc-orphan-block',
    'line-too-long', 'division-by-zero-literal');

var
  { 2.5 PROFILECERT26: Check calls that entered each rule's work (RuleEnteredFiles); interlocked. }
  GDcEntered: array[TDcRule] of Integer;

class function TDeadCodeChecker.RuleEnteredFiles(const ARuleId: string): Integer;
begin
  Result:= 0;
  for var R: TDcRule:= Low(TDcRule) to High(TDcRule) do
    if SameText(DC_RULE_IDS[R], ARuleId) then Exit(GDcEntered[R]);
end;

class procedure TDeadCodeChecker.ResetRuleCounters;
begin
  FillChar(GDcEntered, SizeOf(GDcEntered), 0);
end;

{ N45/Q10: True when ABody (a routine body as written, `begin ... end;` possibly after declarations) holds
  no statement: only comments (brace, paren-star or double-slash) and white space between begin and end. A compiler
  directive (brace-dollar) is NOT a comment here -- a body holding one is not empty (it may switch code in).
  Examples: IsEmptyRoutineBody('begin end;')=True; IsEmptyRoutineBody('begin // TODO' + CRLF + 'end')=True;
  IsEmptyRoutineBody('begin Exit; end')=False; IsEmptyRoutineBody('var X: Integer; begin end')=False. }
function IsEmptyRoutineBody(const ABody: string): Boolean;
var
  I, N: Integer;
  Rest: TStringBuilder;
begin
  N:= Length(ABody);
  I:= 1;
  Rest:= TStringBuilder.Create;
  try
    while I <= N do
    begin
      var Ch: Char:= ABody[I];
      if (Ch = '{') and ((I = N) or (ABody[I + 1] <> '$')) then
      begin
        while (I <= N) and (ABody[I] <> '}') do Inc(I);
        Inc(I);
      end
      else if (Ch = '(') and (I < N) and (ABody[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I < N) and not ((ABody[I] = '*') and (ABody[I + 1] = ')')) do Inc(I);
        Inc(I, 2);
      end
      else if (Ch = '/') and (I < N) and (ABody[I + 1] = '/') then
      begin
        while (I <= N) and (ABody[I] <> #10) and (ABody[I] <> #13) do Inc(I);
      end
      else
      begin
        if Ch > ' ' then Rest.Append(LowerCase(Ch));
        Inc(I);
      end;
    end;
    Result:= (Rest.ToString = 'beginend') or (Rest.ToString = 'beginend;');
  finally
    Rest.Free;
  end;
end;
{ v161 FP-SCOPE (FP-NOISE request 7): True when ALit spells the value 0 or 1 in a form the
  integer rule does not already exempt -- a hex literal ($0, $00, $01), a zero-padded
  integer (00, 01) or a float (0.0, 1.0, 0.00, 1e0). The plain spellings 0 and 1 are
  handled before this is asked. Hex / float / padded spellings of every OTHER value are
  not exempt; neither is -1.0 (the integer rule's -1 / 2 stay integer-only).
  Examples: IsZeroOrOneForm('$01')=True; IsZeroOrOneForm('0.0')=True;
  IsZeroOrOneForm('1.5')=False; IsZeroOrOneForm('$FF')=False. }
function IsZeroOrOneForm(const ALit: string): Boolean;
const
  CNearZero = 1E-12;
var
  Int: Int64;
  Dbl: Double;
begin
  Result:= False;
  if ALit = '' then Exit;
  if ALit[1] = '$' then
  begin
    Result:= TryStrToInt64(ALit, Int) and ((Int = 0) or (Int = 1));
    Exit;
  end;
  if TryStrToFloat(ALit, Dbl, TFormatSettings.Invariant) then
    Result:= (Abs(Dbl) < CNearZero) or (Abs(Dbl - 1) < CNearZero);
end;

{ v170 ORM3FP (INBOX-orm3-fp-hunt-151, RESULT-C "halving literal in a formula"): True when ALit is a
  FLOAT spelling of 2 (2.0, 2.00, 2e0). The plain integer 2 is exempt already; its float spelling is
  exempt only as an operand of * or / (halving / doubling, `IncompleteGamma(v / 2.0, x / 2.0)`), which
  the caller decides. Examples: IsFloatTwoForm('2.0')=True; IsFloatTwoForm('2')=False;
  IsFloatTwoForm('2.5')=False. }
function IsFloatTwoForm(const ALit: string): Boolean;
const
  CNearZero = 1E-12;
  CTwo = 2;
var
  Dbl: Double;
begin
  Result:= False;
  if (ALit = '') or (ALit[1] = '$') then Exit;
  var IsFloatSpelling: Boolean:= ALit.Contains('.') or LowerCase(ALit).Contains('e');
  Result:= IsFloatSpelling and TryStrToFloat(ALit, Dbl, TFormatSettings.Invariant) and (Abs(Dbl - CTwo) < CNearZero);
end;
{ v162 FP-WITH2.2 (noise audit, magic-literal): True when ALit is a hex literal of six or more digits
  ($00FFFF80, $00D0D0C0) -- a colour or bit mask whose spelling is its meaning. Measured on the
  Micronite2027 25-site sample: 2 of 25. A short hex ($FF, $41) is NOT exempt (v161 FP-SCOPE keeps it).
  Examples: IsColourOrMaskHex('$00FFFF80')=True; IsColourOrMaskHex('$FF')=False. }
function IsColourOrMaskHex(const ALit: string): Boolean;
const
  CWideHexLen = 7;  { '$' + six digits }
begin
  Result:= (Length(ALit) >= CWideHexLen) and (ALit[1] = '$');
end;

{ FPFIX24-3 P1 (magic-literal): True when ALit is a time-unit constant (24, 60, 1000, 3600, 86400 -- hours,
  minutes, milliseconds, seconds per hour and per day: the unit table IS the meaning) or a byte-order-mark /
  0xFF byte test ($EF $BB $BF $FE $FF). Any other number, e.g. 37, stays reported.
  Examples: IsKnownConstantLiteral('86400')=True; IsKnownConstantLiteral('$EF')=True; IsKnownConstantLiteral('37')=False. }
function IsKnownConstantLiteral(const ALit: string): Boolean;
var
  Dbl: Double;
begin
  Result:= MatchText(ALit, ['24', '60', '1000', '3600', '86400', '$EF', '$BB', '$BF', '$FE', '$FF']);
  { a float spelling of the same unit (60.00, 24.0) names it just as well }
  if (not Result) and (ALit <> '') and (ALit[1] <> '$') and ALit.Contains('.')
     and TryStrToFloat(ALit, Dbl, TFormatSettings.Invariant) then
    Result:= (Frac(Dbl) = 0) and MatchText(IntToStr(Trunc(Dbl)), ['24', '60', '1000', '3600', '86400']);
end;

{ v162 FP-WITH2.2 (noise audit, magic-literal): True when ALit is a float spelled with ten or more
  significant digits (15.9056225126211695515) -- an approximation coefficient copied from a
  numerical reference, which a named constant would only rename. Measured on the Micronite2027
  25-site sample: 4 of 25 findings. A hex literal is not asked here (it is exempt like the
  integer rule's own $-hex exemption).
  Examples: IsLongPrecisionFloat('15.9056225126211695515')=True; IsLongPrecisionFloat('0.375')=False;
  IsLongPrecisionFloat('1234567890')=False (no fractional part). }
function IsLongPrecisionFloat(const ALit: string): Boolean;
const
  CCoefficientDigits = 10;
var
  I, Digits: Integer;
begin
  Result:= False;
  if (ALit = '') or (ALit[1] = '$') or (not ALit.Contains('.')) then Exit;
  Digits:= 0;
  for I:= 1 to Length(ALit) do
  begin
    if CharInSet(ALit[I], ['e', 'E']) then Break;
    if CharInSet(ALit[I], ['1'..'9']) or ((ALit[I] = '0') and (Digits > 0)) then Inc(Digits);
  end;
  Result:= Digits >= CCoefficientDigits;
end;

{ v162 FP-WITH2.2 (noise audit, magic-literal): True when ATarget (the left-hand side text of an
  assignment) names a layout property -- Left, Top, Width, Height, Client* / Min* / Max* sizes --
  bare or dotted (`Lbl.Top`). A pixel offset assigned to a layout property is positioned by the
  property's own name; measured on YADF.OptionsFrame (the only unit with findings): 9 of 24. }
function IsLayoutTarget(const ATarget: string): Boolean;
const
  CLayout: array[0..9] of string = ('Left', 'Top', 'Width', 'Height', 'ClientWidth', 'ClientHeight',
    'MinWidth', 'MinHeight', 'MaxWidth', 'MaxHeight');
var
  Last: string;
  I: Integer;
begin
  Result:= False;
  Last:= ATarget;
  I:= LastDelimiter('.', Last);
  if I > 0 then Last:= Copy(Last, I + 1, MaxInt);
  Last:= Trim(Last);
  for I:= Low(CLayout) to High(CLayout) do
    if SameText(Last, CLayout[I]) then Exit(True);
end;

{ True when ABareName (already lower-cased, unqualified) is the name of a
  published TForm/TFrame event handler.

  The list is the VCL's own set, written out rather than pattern-matched. Its
  purpose is narrow: unused-parameter must not report parameters on a method
  whose signature is fixed by the DFM wiring, and the general Sender guard misses
  the few TForm events that take no Sender (FormHelp, FormShortCut). Kept as an
  exact list because the obvious shortcut -- "starts with Form" -- would also
  exempt Format, FormatValue, FormatCaption and anything else a form happens to
  name that way, turning a precision fix into a coverage hole.

  The better long-term answer is the index: SymbolFacts already carries a
  DfmEvent flag, which states the fact instead of inferring it from a name. This
  check runs with no symbol store, so that is a plumbing change, not a rewrite of
  this list. }
function IsVclFormEventName(const ABareName: string): Boolean;
const
  FORM_EVENTS: array[0..35] of string = (
    'formactivate', 'formaftermonitordpichanged', 'formbeforemonitordpichanged',
    'formcanresize', 'formclose', 'formclosequery', 'formconstrainedresize',
    'formcontextpopup', 'formcreate', 'formdblclick', 'formdeactivate',
    'formdestroy', 'formdockdrop', 'formdockover', 'formdragdrop',
    'formdragover', 'formenddock', 'formgesture', 'formhelp', 'formhide',
    'formkeydown', 'formkeypress', 'formkeyup', 'formmouseactivate',
    'formmousedown', 'formmousemove', 'formmouseup', 'formmousewheel',
    'formmousewheeldown', 'formmousewheelup', 'formpaint', 'formresize',
    'formshortcut', 'formshow', 'formstartdock', 'formundock');
var
  E: string;
begin
  Result:= False;
  for E in FORM_EVENTS do
    if ABareName = E then Exit(True);
end;

const
  { line-too-long: the longest line dcc64 37.0 compiles at EVERY file offset.
    Measured 2026-09-30 (docs\INBOX-2026-09-30-line-too-long-rule-and-lint-note.md):
    1021-4095 compile or fail with F2069 depending on where the line lands, so
    an edit ABOVE a long line can break the build without touching it. A
    compiler limit, not a style preference -- hence a constant, not a param. }
  MAX_SAFE_LINE_LEN = 1020;
  BYTE_LF = 10;
  BYTE_CR = 13;

{ line-too-long (owner ruling D3, 2026-10-25): one finding per line of pSrc (the
  file's raw bytes) longer than MAX_SAFE_LINE_LEN -- ANY line, code or comment. The
  terminator (CRLF, LF or a lone CR) is not counted. Anchored on the long line
  itself, columns MAX_SAFE_LINE_LEN+1 .. end, so the squiggle starts where the
  line stops being safe. dcc reports the F2069 on the line BEFORE; the rule
  names the line to shorten. Guard: tests\autotest\run_lint_line_too_long.ps1. }
procedure AddLongLineFindings(const pSrc: TArray<Byte>; const pFile: string; pFindings: TList<TLintFinding>);
var
  LineNo, LineStart, I, Len: Integer;
  F: TLintFinding;
begin
  LineNo:= 1;
  LineStart:= 0;
  I:= 0;
  while I <= Length(pSrc) do
  begin
    if (I = Length(pSrc)) or (pSrc[I] in [BYTE_LF, BYTE_CR]) then
    begin
      Len:= I - LineStart;
      if Len > MAX_SAFE_LINE_LEN then
      begin
        F:= Default(TLintFinding);
        F.RuleId  := 'line-too-long';
        F.Severity:= 'warning';
        F.Message := Format('Line is %d characters (limit %d) -- dcc64 compiles a longer line only at '
          + 'some file offsets, so an edit above it can break the build (F2069)', [Len, MAX_SAFE_LINE_LEN]);
        F.FilePath := pFile;
        F.StartLine:= LineNo;
        F.StartCol := MAX_SAFE_LINE_LEN + 1;
        F.EndLine  := LineNo;
        F.EndCol   := Len + 1;
        pFindings.Add(F);
      end;
      if (I + 1 < Length(pSrc)) and (pSrc[I] = BYTE_CR) and (pSrc[I + 1] = BYTE_LF) then
        Inc(I);
      Inc(LineNo);
      LineStart:= I + 1;
    end;
    Inc(I);
  end;
end;

class function TDeadCodeChecker.Check(const AFile: string; AMinCaseBranches: Integer;  // dl:ok too-many-parameters@886a, routine-nesting-depth@94e4, cyclomatic-complexity@f964 -- REVIEWED 2026-12-25 INT27: one more rule gate; REVIEWED 2026-11-21 SLZ-S04: 8 parameters; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); REVIEWED 2026-12-21 v210 INTLINT: the nested routines are one-purpose checks sharing the enclosing routine state by closure; hoisting them would need that state passed around; REVIEWED 2026-12-21 v210 INTLINT: 9 parameters (grew by one); design-level, restructuring deferred; REVIEWED 2026-12-23 SELFLZ25: one gate per rule of the profile, then one pass each; every branch is a rule being on or off
  AMaxBoolOps: Integer; AMaxUnitLines: Integer; AMaxChainHops: Integer; const AStore: ISymbolStore; AFileId: Int64;
  const ALibStore: ISymbolStore; ASkipEmptyBodyParams: Boolean; const AKeep: TFunc<string, Boolean>): TArray<TLintFinding>;
var
  { 2.5 PROFILECERT26: W[R] = rule R survives the run's filter (AKeep), so its work runs; read once per file }
  W              : array[TDcRule] of Boolean;
  { index fact F1/type_ancestors reader for this unit; nil = no facts, today's logic }
  Reader         : TExprTypeReader             ;
  Src            : TBytes                      ;
  CodeOnly       : string                      ;  { the source without comments and texts, filled on first use }
  PF             : TParsedFile                 ;
  Findings       : TList<TLintFinding>         ;
  { Pass-1 result: bare lower-cased method names that carry a contract-binding
    directive (virtual/dynamic/override/message/abstract) in their declProc.
    A defProc whose unqualified name matches an entry here is skipped. }
  ContractMethods: TDictionary<string, Boolean>;
  { Bare lower-cased names of routines declared in THIS unit that are FUNCTIONS
    (declProc header carries a return-type 'type' field). Used by
    function-result-ignored -- a bare-statement call to one of these discards a
    return value. Same-unit only (pure AST, no symbol store). }
  LocalFunctions : TDictionary<string, Boolean>;
  { Pass-1c result: bare lower-cased names that appear anywhere in this file in a
    position that HANDS THE ROUTINE ITSELF to somebody -- a bare identifier
    argument, an `@X` address-of, or the rhs of an assignment. A defProc whose
    unqualified name matches an entry here has a signature it does not control,
    so its unused parameters are not removable and are not reported. }
  AddrTaken      : TDictionary<string, Boolean>;
  { 2.5 FPFIX26-A, referenced-never-set: bare lower-cased names that appear as the operand of an `@X`
    address-of anywhere in this file. A field whose address is taken can be written through the pointer
    (ORM3 DrawingView `Img.Converter.Params := @FDraw`), so it is never reported as never-set. }
  AtTaken        : TDictionary<string, Boolean>;
  { Pass-1d result: lower-cased name -> lower-cased declared type text, for every
    field, var and parameter declared in THIS file. A name declared twice with
    DIFFERENT types maps to '' (unknown) or SEVERAL_TYPES. Pure AST, no symbol store; used only by
    default-encoding-io to tell a string-list receiver from a binary one. }
  DeclTypes      : TDictionary<string, string >;
  { referenced-never-set only: lower-cased names of the parameters and locals of
    the method being classified whose declared type IS that method's own class,
    or nil outside ProcessDefProcs. Set and freed there, read by ClassifyRefs. }
  SameClassVars  : TDictionary<string, Boolean>;
  { Pass-1e result (v151): lower-cased name -> True while every declaration of
    that name in THIS file is a constant whose value is a literal zero; False
    once the name is also declared with another value, or as a var, field,
    parameter or inline var. Read by division-by-zero-literal (named constant). }
  ZeroConsts     : TDictionary<string, Boolean>;
  { CallOnlyReads: lower-cased name + argument index -> answer; the calls of a file repeat a few names }
  OnlyReads      : TDictionary<string, Boolean>;
  { commented-out-code (1.67 FP-F1): the source split into rows (tree-sitter row = index), and whether the
    unit carries a DB-RAD generator region at all (the per-routine test runs only then). }
  SrcRows        : TArray<string>;
  DbRadFile      : Boolean;
  { magic-literal (FPFIX24-3 P1): the unit is a test unit (DUnit / DUnitX); a test pins expected numbers. }
  IsTestUnit     : Boolean;
  { unused-parameter (2.5 FPFIX25-3): lower-cased handler names the unit's own .dfm binds to an event property,
    read once from the index (dfm-prop literals of the sibling .dfm); DfmHandlersRead says the read happened. }
  DfmHandlers    : TArray<string>;
  DfmHandlersRead: Boolean;

  function NodeStr(const N: TTSNode): string;
  var
    S, E, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  { v161 FP-SCOPE (FP-NOISE request 7, magic-literal): True when AAssign is a schema default
    assigned to a field inside a method named Initialize -- `fDATASOURCE := 200;` in
    TmcX.Initialize. A generated Initialize is a table of per-field defaults: the field name
    states the meaning a named constant would, as the dotted-field exemption already assumes
    for `Result.MaxLen := 180`. The target must be a bare field-styled identifier (f / F
    followed by an uppercase letter or digit); a local (Tmp) or anything else stays reported.
    Assumption (no generator marker exists in the source): ANY method named Initialize. }
  function IsInitializeFieldDefault(const AAssign: TTSNode): Boolean;
  begin
    Result:= False;
    var Lhs: TTSNode:= AAssign.ChildByField('lhs');
    if Lhs.IsNull or (Lhs.NodeType <> 'identifier') then Exit;
    var Target: string:= Trim(NodeStr(Lhs));
    if (Length(Target) < 2) or not CharInSet(Target[1], ['f', 'F'])
       or not CharInSet(Target[2], ['A'..'Z', '0'..'9']) then Exit;
    var Proc: TTSNode:= AAssign.Parent;
    while (not Proc.IsNull) and (Proc.NodeType <> 'defProc') do Proc:= Proc.Parent;
    if Proc.IsNull then Exit;
    var Hdr: TTSNode:= Proc.ChildByField('header');
    if Hdr.IsNull then Exit;
    var NameN: TTSNode:= Hdr.ChildByField('name');
    if NameN.IsNull then Exit;
    var Full: string:= Trim(NodeStr(NameN));
    Result:= SameText(Full, 'Initialize') or Full.EndsWith('.Initialize', True);
  end;
  { FPFIX26-6 (magic-literal): True when AAt stands in the arguments of an assertion: Assert(..), the Assert.* methods of
    DUnitX, the Check* methods of DUnit (CheckEquals, CheckTrue ..), or Check(..) with a text that names the check. }
  function IsInsideAssertion(const AAt: TTSNode): Boolean;
  begin
    Result:= False;
    var AssertCall: TRegEx:= TRegEx.Create('^(Assert(\.\w+(<.+>)?)?|Check(Equals|NotEquals|True|False|Same|Is|Null|NotNull)\w*)$', [roIgnoreCase]);
    var Labelled: TRegEx:= TRegEx.Create('^\(?\s*''');
    var Up: TTSNode:= AAt.Parent;
    while (not Up.IsNull) and not MatchStr(Up.NodeType, ['defProc', 'block', 'statement', 'assignment']) do
    begin
      if Up.NodeType = 'exprCall' then
      begin
        var Callee: string:= Trim(NodeStr(Up.ChildByField('entity')));
        if AssertCall.IsMatch(Callee) then Exit(True);
        if SameText(Callee, 'Check') and Labelled.IsMatch(NodeStr(Up.ChildByField('args'))) then Exit(True);
      end;
      Up:= Up.Parent;
    end;
  end;

  { True when a directive ends right before ANode: with IFNDEF UNICODE, WideString, ENDIF in front of (X) the brackets
    belong to a cast of another build. }
  function FollowsDirective(const ANode: TTSNode): Boolean;
  begin
    var P: Integer:= Integer(ANode.StartByte) - 1;
    if (P <= 0) or (P >= Length(PF.RawSrc)) or (PF.RawSrc[P] <> Ord('}')) then Exit(False);
    while (P > 0) and (PF.RawSrc[P] <> Ord('{')) do Dec(P);
    Result:= PF.RawSrc[P + 1] = Ord('$');
  end;

  { True when the source right before ANode is a generic argument list
    `Ident<T, ...>` (nesting allowed), i.e. ANode is the argument list of a
    generic call such as `GetValue<string>('x')`. Inside a larger expression the
    parser reads that as `GetValue < string > ('x')`, so redundant-parentheses
    must not take the argument list for parentheses around a term (N-16). }
  function FollowsGenericArgs(const ANode: TTSNode): Boolean;
  const
    BLANKS = [Ord(#9), Ord(#10), Ord(#13), Ord(' ')];
  var
    P, Depth: Integer;
    C       : Byte;
    HasArg  : Boolean;
  begin
    Result:= False;
    P:= Integer(ANode.StartByte) - 1;
    while (P >= 0) and (Src[P] in BLANKS) do Dec(P);
    if (P < 0) or (Src[P] <> Ord('>')) then Exit;
    Depth:= 0;
    HasArg:= False;
    while P >= 0 do
    begin
      C:= Src[P];
      if C = Ord('>') then Inc(Depth)
      else if C = Ord('<') then
      begin
        Dec(Depth);
        if Depth = 0 then Break;
      end
      else if IsNameByte(C) then HasArg:= True
      else if not (C in BLANKS + [Ord('.'), Ord(',')]) then Exit;  // dl:ok nonminimal-bool@9e3e -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
      Dec(P);
    end;
    if (P <= 0) or (Depth <> 0) or (not HasArg) then Exit;
    Dec(P);
    while (P >= 0) and (Src[P] in BLANKS) do Dec(P);
    Result:= (P >= 0) and IsNameByte(Src[P]);
  end;

  { Emit one finding pointing at ANode. Severity defaults to 'warning'; pass
    ASeverity to override (e.g. 'hint' for cosmetic rules). }
  procedure EmitAt(const ANode: TTSNode; const ARuleId, AMessage: string;
    const ASeverity: string = 'warning');
  var
    P: TTSPoint    ;
    F: TLintFinding;
  begin
    P:= ANode.StartPoint;
    F:= Default(TLintFinding);
    F.RuleId   := ARuleId;
    F.Severity := ASeverity;
    F.Message  := AMessage;
    F.FilePath := AFile;
    F.StartLine:= Integer(P.Row   ) + 1;
    F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
    F.EndLine  := F.StartLine;
    F.EndCol   := F.StartCol + Length(Trim(NodeStr(ANode)));
    Findings.Add(F);
  end;

  { Collapse internal whitespace to single spaces and trim edges.
    Used to normalise branch text for identical-then-else comparison. }
  function NormaliseText(const S: string): string;
  var
    I      : Integer;
    InSpace: Boolean;
    Buf    : TStringBuilder;
  begin
    Buf:= TStringBuilder.Create;
    try
      InSpace:= True;
      for I:= 1 to Length(S) do
      begin
        if CharInSet(S[I], [' ', #9, #10, #13]) then
        begin
          if not InSpace then
          begin
            Buf.Append(' ');
            InSpace:= True;
          end;
        end
        else
        begin
          Buf.Append(S[I]);
          InSpace:= False;
        end;
      end;
      Result:= Trim(Buf.ToString);
    finally
      Buf.Free;
    end;
  end;

  { FPFIX24-3 D3 (repeated-else-if-condition): the comparison key of a normalised condition.
    Pascal identifiers are case-insensitive but a quoted char / string literal is not, so the
    text outside quotes is lower-cased and the text inside keeps its case (`C in ['A'..'Z']`
    and `C in ['a'..'z']` differ; `Ch = 'x'` and `CH = 'x'` do not). }
  function CondKey(const S: string): string;
  var
    I      : Integer;
    InQuote: Boolean;
  begin
    Result:= S;
    InQuote:= False;
    for I:= 1 to Length(Result) do
      if Result[I] = '''' then InQuote:= not InQuote
      else if not InQuote then Result[I]:= LowerCase(Result[I])[1];
  end;

  { Strip the leading/trailing comment delimiters from a raw comment token
    (line-slashes, brace pair, or paren-star pair), returning the trimmed inner
    text. Assumes ARaw is already trimmed. }
  function StripComment(const ARaw: string): string;
  var
    S: string;
  begin
    S:= ARaw;
    if S.StartsWith('//') then
      S:= Copy(S, 3, MaxInt)
    else if S.StartsWith('(*') then
    begin
      S:= Copy(S, 3, MaxInt);
      if S.EndsWith('*)') then S:= Copy(S, 1, Length(S) - 2);
    end
    else if S.StartsWith('{') then
    begin
      S:= Copy(S, 2, MaxInt);
      if S.EndsWith('}') then S:= Copy(S, 1, Length(S) - 1);
    end;
    Result:= Trim(S);
  end;

  { True if C can start a Delphi identifier (A..Z, a..z, _). Uses ordinal
    comparisons (not a set-range literal) so the tree-sitter self-parser is happy. }
  function IsIdentStartCh(const C: Char): Boolean;
  begin
    Result:= IsNameStart(C);
  end;

  { True if C can continue an idpath (ident chars plus digits and '.'). }
  function IsIdentContCh(const C: Char): Boolean;
  begin
    Result:= IsIdentStartCh(C) or ((C >= '0') and (C <= '9')) or (C = '.');
  end;

  { True if the whole S is a bare lvalue path: ident chars, dots and brackets,
    NO spaces or other prose punctuation -- e.g. 'X', 'a[i]', 'Obj.Field'. Used
    to reject prose that merely quotes an assignment inside a sentence. }
  function IsLValuePath(const S: string): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    if S = '' then Exit;
    if not IsIdentStartCh(S[1]) then Exit;
    for I:= 1 to Length(S) do
      if not (IsIdentContCh(S[I]) or (S[I] = '[') or (S[I] = ']')) then Exit;
    Result:= True;
  end;

  { Conservative: is the WHOLE stripped comment a single assignment statement,
    'lhs := rhs;', whose lhs is a bare lvalue path (no prose)? This rejects the
    common false positive of a doc/explanatory comment that quotes ':=' inside a
    sentence (there the text before ':=' contains spaces / punctuation). }
  function LooksLikeAssignment(const S: string): Boolean;
  var
    P  : Integer;
    Lhs: string ;
    Rhs: string ;
  begin
    Result:= False;
    if (Length(S) < 4) or (S[Length(S)] <> ';') then Exit;   { must end with ';' }
    P:= Pos(':=', S);
    if P <= 1 then Exit;
    Lhs:= Trim(Copy(S, 1, P - 1));
    Rhs:= Trim(Copy(S, P + 2, MaxInt));                       { includes trailing ';' }
    Result:= IsLValuePath(Lhs) and (Length(Rhs) > 1);         { non-empty rhs before ';' }
  end;

  { Conservative test: is the WHOLE stripped comment a single Delphi call
    statement '<idpath>( ... );' -- an identifier/dotted path with the '('
    IMMEDIATELY after it (no space), then a trailing ');'. Anchoring + the
    no-space rule reject prose like 'see Foo (1);' and 'v11 (M1): ... (x);'. }
  function LooksLikeCallStatement(const S: string): Boolean;
  var
    I, N, J: Integer;
  begin
    Result:= False;
    N:= Length(S);
    if N < 4 then Exit;                 { need at least 'a();' }
    if S[N] <> ';' then Exit;           { must end with ';' }
    I:= 1;
    if not IsIdentStartCh(S[I]) then Exit;
    while (I <= N) and IsIdentContCh(S[I]) do Inc(I);
    if (I > N) or (S[I] <> '(') then Exit;   { '(' must IMMEDIATELY follow the idpath }
    { last non-space char before the ';' must be ')' }
    J:= N - 1;
    while (J >= 1) and (S[J] = ' ') do Dec(J);
    Result:= (J >= 1) and (S[J] = ')');
  end;

  { commented-out-code (2.9): the text starts as an if or a for statement. An if needs a condition that reads as code (no
    two plain words side by side, so not "if the list is empty then") and an end that does: `;`, begin, or no more text
    behind a condition with an operator or a member. }
  function LooksLikeIfOrFor(const S: string): Boolean;
  const
    OPERATORS = '(?:not|and|or|xor|in|is|as|div|mod|shl|shr)\b';
    FOR_HEAD  = '^for\s+(?:var\s+)?\w+(?:\s*:\s*[\w.]+)?\s*(?::=.+\b(?:to|downto)\b.+|\s+in\s+\S+\s+)\bdo\b';
  var
    Code, Cond, Tail: string;
    M               : TMatch;
  begin
    if not (StartsText('if ', S) or StartsText('if(', S) or StartsText('for ', S)) then Exit(False);
    Code:= TRegEx.Replace(S, '''' + '[^'''']*' + '''', '""');  { a text may hold any words }
    if StartsText('for ', Code) then Exit(TRegEx.IsMatch(Code, FOR_HEAD, [roIgnoreCase, roSingleLine]));
    M:= TRegEx.Match(Code, '^if\b\s*(.+?)\s*\bthen\b(.*)$', [roIgnoreCase, roSingleLine]);
    if not M.Success then Exit(False);
    Cond:= M.Groups[1].Value;
    Tail:= Trim(M.Groups[2].Value);
    if TRegEx.IsMatch(Cond, '\b(?!' + OPERATORS + ')[a-z_]\w*\s+(?!' + OPERATORS + ')[a-z_]', [roIgnoreCase]) then Exit(False);
    Result:= if Tail = '' then TRegEx.IsMatch(Cond, '[(=<>\[.]') else EndsStr(';', Tail) or StartsText('begin', Tail) or EndsText(' begin', Tail);
  end;

  { commented-out-code (2.9): True when code stands in front of the comment on its row. `end; // for I:= 0 to N do` and
    `Next(E) // if X = 1 then Work;` name or explain that code. }
  function IsBehindCode(const AComment: TTSNode): Boolean;
  var
    Row: Integer;
  begin
    Row:= Integer(AComment.StartPoint.Row);
    Result:= (Row <= High(SrcRows)) and (Trim(Copy(SrcRows[Row], 1, Integer(AComment.StartPoint.Column))) <> '');
  end;

  { commented-out-code (1.67 FP-F1): True when source row ARow holds nothing but a `//` comment (not `///`);
    AInner is the text after the slashes and AIndent the number of blanks it starts with. }
  function RowIsSlashComment(ARow: Integer; out AIndent: Integer; out AInner: string): Boolean;
  var
    T: string;
  begin
    AIndent:= 0;
    AInner := '';
    Result:= False;
    if (ARow < 0) or (ARow > High(SrcRows)) then Exit;
    T:= TrimLeft(SrcRows[ARow]);
    if (not T.StartsWith('//')) or T.StartsWith('///') then Exit;
    AInner:= Copy(T, Length('//') + 1, MaxInt);
    while (AIndent < Length(AInner)) and (AInner[AIndent + 1] = ' ') do Inc(AIndent);
    Result:= True;
  end;

  { commented-out-code (1.67 FP-F1): True when AInner reads as prose -- at least PROSE_MIN_WORDS words, no
    statement terminator at the end, and neither an assignment nor a call statement. }
  function CommentIsProse(const AInner: string): Boolean;
  var
    T: string;
  begin
    T:= Trim(AInner);
    Result:= (T <> '') and (not T.EndsWith(';')) and (not LooksLikeAssignment(T)) and (not LooksLikeCallStatement(T))
      and (Length(T.Split([' '], TStringSplitOptions.ExcludeEmpty)) >= PROSE_MIN_WORDS);
  end;

  { commented-out-code, 1.67 FP-F1 (MEASURE-ON doc-comment-code-example): True when the `//` comment on ARow is
    an EXAMPLE inside the prose of its comment block -- the run of adjacent comment-only rows around it holds a
    prose row, and this row is indented DOC_EXAMPLE_EXTRA_INDENT or more columns deeper than the shallowest prose
    row. Commented-out code keeps the indentation of its block (`// TODO ..` then `// X := 1;`) and is still
    reported. }
  function IsIndentedDocExample(ARow: Integer): Boolean;
  var
    R, Lo, Hi, MyInd, Ind, ProseInd: Integer;
    Inner                          : string;
  begin
    Result:= False;
    if not RowIsSlashComment(ARow, MyInd, Inner) then Exit;
    Lo:= ARow;
    while RowIsSlashComment(Lo - 1, Ind, Inner) do Dec(Lo);
    Hi:= ARow;
    while RowIsSlashComment(Hi + 1, Ind, Inner) do Inc(Hi);
    ProseInd:= MaxInt;
    for R:= Lo to Hi do
      if RowIsSlashComment(R, Ind, Inner) and (Ind < ProseInd) and CommentIsProse(Inner) then ProseInd:= Ind;
    Result:= (ProseInd < MaxInt) and (MyInd >= ProseInd + DOC_EXAMPLE_EXTRA_INDENT);
  end;

  { commented-out-code, 1.67 FP-F1 (MEASURE-ON generated-template-comment): True when comment N sits in a routine
    that holds a DB-RAD generator region -- the generator's template wrote the routine and its comments. }
  function InGeneratorRoutine(const N: TTSNode): Boolean;
  var
    Up: TTSNode;
  begin
    Result:= False;
    if not DbRadFile then Exit;
    Up:= N.Parent;
    while (not Up.IsNull) and (Up.NodeType <> 'defProc') do Up:= Up.Parent;
    Result:= (not Up.IsNull) and ContainsText(NodeStr(Up).Replace(' ', ''), DB_RAD_REGION_MARK);
  end;

  { Count every identifier occurrence (lowercased) anywhere in subtree N.
    Uses NamedChildCount (not ChildCount) so keyword tokens are excluded,
    preventing false positives from keyword text that matches an identifier. }
  procedure CountIdents(const N: TTSNode; AMap: TDictionary<string, Integer>);
  var
    I: Integer;
    C: Integer;
    T: string ;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'identifier' then
    begin
      T:= LowerCase(NodeStr(N));
      if T <> '' then
      begin
        if AMap.TryGetValue(T, C) then AMap[T]:= C + 1
        else AMap.Add(T, 1);
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CountIdents(N.NamedChild(I), AMap);
  end;

  { True when AClassNode (a declClass) lists an interface in its heritage. In
    Delphi a class heritage list is `(Ancestor, IIntf1, IIntf2, ...)`: the first
    entry is the ancestor class and EVERY later entry is an interface, so a
    second typeref is the syntactic proof -- no name heuristic (I-prefix) needed. }
  function ClassImplementsInterface(const AClassNode: TTSNode): Boolean;
  var
    I    : Integer;
    Count: Integer;
  begin
    Count:= 0;
    for I:= 0 to AClassNode.NamedChildCount - 1 do
      if AClassNode.NamedChild(I).NodeType = 'typeref' then
      begin
        Inc(Count);
        if Count >= 2 then Exit(True);
      end;
    Result:= False;
  end;

  { 2.8 PREC28-B: True when an interface of the project or of the library declares a method of this name. By name only: which of
    the interfaces the class lists (or their ancestors) it is does not matter to a rule that would rather stay silent.
    2.9: an interface of the project counts when this file sees it, or a class of this file inherits it. }
  function IsInterfaceMethodName(const AName: string): Boolean;

    function DeclaredIn(const AIndex: ISymbolStore): Boolean;
    begin
      Result:= False;
      if not Assigned(AIndex) then Exit;
      var Named: TArray<TSymbol>:= AIndex.FindSymbolsByNameOfKinds(AName, [skMethod, skFunction, skProcedure]);
      if AIndex = AStore then Named:= BareInReach(AStore, AFileId, Named);
      for var Sym: TSymbol in Named do
        if (Sym.ParentId > 0) and (AIndex.GetSymbolById(Sym.ParentId).Kind = skInterface) then Exit(True);
    end;

  begin
    Result:= DeclaredIn(AStore) or DeclaredIn(ALibStore);
  end;

  { A class implementing an interface (ClassImplementsInterface) gets every
    method declared OUTSIDE a private / strict-private section added to
    ContractMethods: its parameter list is fixed by the interface. Which methods
    those are needs the interface's declaration, which for a foreign interface
    (ToolsAPI IOTACodeFormatter -- the YADF FP filed 2026-11-03) is not in this
    file, so the rule takes the conservative over-approximation: public,
    protected, published and default-section methods. A private method counts
    only when an indexed interface declares its name; any other private helper is
    still checked. }
  procedure CollectInterfaceImplNames(const AClassNode: TTSNode);

    { 2.9 W52: a method AMethod of the class can stand for one of an interface it lists: one of these, or an interface they
      extend, declares the name. A listed name that no index knows may declare anything. }
    function ListedInterfaceAsks(const AMethod: string): Boolean;

      function Asks(const AIndex: ISymbolStore; const AIntf: TSymbol): Boolean;  // dl:ok routine-nesting-depth@9567 -- one question asked of two indexes, used in this routine only
      begin
        for var Sym: TSymbol in AIndex.FindAllChildSymbols(AIntf.Id) do
          if SameText(Sym.Name, AMethod) then Exit(True);
        Result:= False;
        for var Up: TTypeAncestor in AIndex.GetTransitiveAncestors(AIntf.Id) do
          if Up.Resolved then
          begin
            for var Sym: TSymbol in AIndex.FindAllChildSymbols(Up.SymbolId) do
              if SameText(Sym.Name, AMethod) then Exit(True);
          end
          else if not MatchText(Up.Name, ['IInterface', 'IUnknown', 'IInvokable', 'IDispatch']) then Exit(True);
      end;

    begin
      for var K: Integer:= 0 to AClassNode.NamedChildCount - 1 do
      begin
        if AClassNode.NamedChild(K).NodeType <> 'typeref' then Continue;
        var Listed: string:= Trim(NodeStr(AClassNode.NamedChild(K)));
        Listed:= Copy(Listed, LastDelimiter('.', Listed) + 1, MaxInt);
        if Listed.Contains('<') then Exit(True);
        var Known: Boolean:= False;
        for var Index: ISymbolStore in [AStore, ALibStore] do
          if Assigned(Index) then
            for var Sym: TSymbol in InReach(Index, if Index = AStore then AFileId else 0, Index.FindSymbolsByNameAnyCase(Listed)) do
            begin
              if Sym.Kind = skClass then Known:= True;
              if Sym.Kind <> skInterface then Continue;
              Known:= True;
              if Asks(Index, Sym) then Exit(True);
            end;
        if not Known and not MatchText(Listed, ['TObject', 'TInterfacedObject', 'IInterface', 'IUnknown']) then Exit(True);
      end;
      Result:= False;
    end;

  var
    I, J  : Integer;
    SecN  : TTSNode;
    Member: TTSNode;
    IsPriv: Boolean;
    MName : string ;
  begin
    for I:= 0 to AClassNode.NamedChildCount - 1 do
    begin
      SecN:= AClassNode.NamedChild(I);
      if SecN.NodeType = 'declProc' then
        Member:= SecN
      else if SecN.NodeType = 'declSection' then
        Member:= Default(TTSNode)
      else
        Continue;
      if not Member.IsNull then
      begin
        MName:= LowerCase(Trim(NodeStr(Member.ChildByField('name'))));
        if MName <> '' then ContractMethods.AddOrSetValue(MName, True);
        Continue;
      end;
      IsPriv:= False;
      for J:= 0 to SecN.NamedChildCount - 1 do
        if SecN.NamedChild(J).NodeType = 'kPrivate' then
        begin
          IsPriv:= True;
          Break;
        end;
      for J:= 0 to SecN.NamedChildCount - 1 do
      begin
        Member:= SecN.NamedChild(J);
        if Member.NodeType <> 'declProc' then Continue;
        MName:= LowerCase(Trim(NodeStr(Member.ChildByField('name'))));
        if (MName <> '') and (not IsPriv or (IsInterfaceMethodName(MName) and ListedInterfaceAsks(MName))) then ContractMethods.AddOrSetValue(MName, True);
      end;
    end;
  end;

  { v166 FP166 B. True when AClassNode (a declClass) directly descends from a
    form, frame or data module -- a class the IDE streams from a .dfm. The test
    is on the direct ancestor's leaf name: ending in `form` or `frame`
    (TForm, TdxRibbonForm, TFrame) or equal to `tdatamodule`. }
  function ClassIsDfmStreamed(const AClassNode: TTSNode): Boolean;
  var
    I, P : Integer;
    Anc  : string ;
  begin
    Result:= False;
    for I:= 0 to AClassNode.NamedChildCount - 1 do
      if AClassNode.NamedChild(I).NodeType = 'typeref' then
      begin
        Anc:= LowerCase(Trim(NodeStr(AClassNode.NamedChild(I))));
        P:= LastDelimiter('.', Anc);
        if P > 0 then Anc:= Copy(Anc, P + 1, MaxInt);
        Exit(Anc.EndsWith('form') or Anc.EndsWith('frame') or (Anc = 'tdatamodule'));
      end;
  end;

  { v166 FP166 B. Adds every method declared in the DEFAULT (unlabelled,
    published) section of a .dfm-streamed class to ContractMethods. That is
    where the IDE puts the event handlers it wires from the .dfm
    (`OnAfterScroll = tblCompTreeAfterScroll`), and the event type then fixes the
    parameter list exactly as an override does -- ORM3 CompGroup2.pas:600
    `tblCompTreeAfterScroll(DataSet: TDataSet); begin end;` and GAGEFRM2.PAS
    `GagePortErrorEvent(CP: TObject; E: Integer)` carry no Sender, so the Sender
    guard misses them. A method in a labelled section (private, public ...) is
    still checked: the IDE never wires one there. Accepted imprecision: a helper
    a programmer added to the default section is exempt too, and matching is by
    bare name, as for every ContractMethods entry. }
  procedure CollectDefaultSectionNames(const AClassNode: TTSNode);
  var
    I    : Integer;
    MName: string ;
  begin
    for I:= 0 to AClassNode.NamedChildCount - 1 do
      if AClassNode.NamedChild(I).NodeType = 'declProc' then
      begin
        MName:= LowerCase(Trim(NodeStr(AClassNode.NamedChild(I).ChildByField('name'))));
        if MName <> '' then ContractMethods.AddOrSetValue(MName, True);
      end;
  end;

  { PASS 1: Collect all declProc bare method names that carry contract-binding
    directives. In Delphi, virtual/override/message etc. appear ONLY on the
    interface-section declProc, NOT on the implementation defProc body.
    A declProc has procAttribute nodes as named children; each procAttribute
    holds the actual keyword nodes.
    An explicit calling convention other than the default register -- stdcall,
    safecall, cdecl, winapi -- binds the signature just as hard: it marks an
    OS/COM/C ABI boundary (IDropTarget.DragEnter, an EnumWindows callback), and
    an interface implementation needs no virtual/override to carry it. Filed
    2026-09-28 against ConvRules.DropTarget.pas; fixture
    tests\lint\unused-parameter-callconv.pas. }
  procedure CollectContractDecls(const N: TTSNode);
  var
    I, J   : Integer;
    Attr   : TTSNode;
    NameN  : TTSNode;
    K      : string ;
    MName  : string ;
    IsContr: Boolean;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'declClass') and ClassImplementsInterface(N) then
      CollectInterfaceImplNames(N);
    if (N.NodeType = 'declClass') and ClassIsDfmStreamed(N) then
      CollectDefaultSectionNames(N);
    if N.NodeType = 'declProc' then
    begin
      IsContr:= False;
      for I:= 0 to N.NamedChildCount - 1 do
      begin
        Attr:= N.NamedChild(I);
        if Attr.NodeType <> 'procAttribute' then Continue;
        for J:= 0 to Attr.NamedChildCount - 1 do
        begin
          K:= Attr.NamedChild(J).NodeType;
          if MatchStr(K, ['kVirtual', 'kDynamic', 'kOverride', 'kMessage', 'kAbstract',
                          'kStdcall', 'kSafecall', 'kCdecl', 'kWinapi']) then
          begin
            IsContr:= True;
            Break;
          end;
        end;
        if IsContr then Break;
      end;
      if IsContr then
      begin
        NameN:= N.ChildByField('name');
        if not NameN.IsNull then
        begin
          MName:= LowerCase(Trim(NodeStr(NameN)));
          if MName <> '' then ContractMethods.AddOrSetValue(MName, True);
        end;
      end;
      Exit; { no nested declProc inside a declProc }
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectContractDecls(N.NamedChild(I));
  end;

  { The type an expression names itself, lower case: `TFoo.Create(..)`, `X as TFoo`, also in parentheses; '' for any other shape. }
  function NamedTypeOf(const AExpr: TTSNode): string;
  begin
    var E: TTSNode:= AExpr;
    while (not E.IsNull) and (E.NodeType = 'exprParens') do E:= E.NamedChild(0);
    if E.IsNull then Exit('');
    if (E.NodeType = 'exprBinary') and (E.ChildByField('operator').NodeType = 'kAs') then Exit(LowerCase(Trim(NodeStr(E.ChildByField('rhs')))));
    if E.NodeType = 'exprCall' then E:= E.ChildByField('entity');
    if E.IsNull or (E.NodeType <> 'exprDot') or not StartsText('Create', Trim(NodeStr(E.ChildByField('rhs')))) then Exit('');
    Result:= Trim(NodeStr(E.ChildByField('lhs')));
    var Leaf: string:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
    Result:= if (Length(Leaf) > 1) and (Leaf[1] = 'T') and CharInSet(Leaf[2], ['A'..'Z']) then LowerCase(Result) else '';
  end;

  { Notes one declaration of a name. A name declared with two types has the type '' (unknown) when one of them may be a string list,
    else SEVERAL_TYPES: whichever is meant, it is no string list. }
  procedure NoteDeclType(const AName, AType: string);
  var Prior: string;
  begin
    if AName = '' then Exit;
    if not DeclTypes.TryGetValue(AName, Prior) then DeclTypes.Add(AName, AType)
    else if Prior <> AType then
      DeclTypes[AName]:= if (Prior = '') or (AType = '') or Prior.Contains('string') or AType.Contains('string') then '' else SEVERAL_TYPES;
  end;

  { PASS 1d: fill DeclTypes from every declVar / declField / declArg. The names
    are the identifier children that start before the 'type' field -- the same
    test CheckUnusedParams uses for declArg. }
  procedure CollectDeclTypes(const N: TTSNode);
  var
    I       : Integer;
    TypeN   : TTSNode;
    IdN     : TTSNode;
    TypeTxt : string ;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'declVar') or (N.NodeType = 'declField')
      or (N.NodeType = 'declArg') then
    begin
      TypeN:= N.ChildByField('type');
      if not TypeN.IsNull then
      begin
        TypeTxt:= LowerCase(Trim(NodeStr(TypeN)));
        for I:= 0 to N.NamedChildCount - 1 do
        begin
          IdN:= N.NamedChild(I);
          if IdN.NodeType <> 'identifier' then Continue;
          if IdN.StartByte >= TypeN.StartByte then Break;
          NoteDeclType(LowerCase(Trim(NodeStr(IdN))), TypeTxt);
        end;
      end;
    end
    { 2.5 FPFIX25-3, default-encoding-io: a PROPERTY is a receiver too -- `property sgPaintBox:
      TsgDrawingNavigator read FsgPaintBox;` then `sgPaintBox.LoadFromFile(F)` loads a drawing, not text
      (ORM3 DrawingView.pas, ImportCadFile.pas). Same one-name-one-type rule as the fields above. }
    else if N.NodeType = 'declProp' then
    begin
      IdN:= N.ChildByField('name');
      TypeN:= N.ChildByField('type');
      if (not IdN.IsNull) and (IdN.NodeType = 'identifier') and (not TypeN.IsNull) then
      begin
        TypeTxt:= LowerCase(Trim(NodeStr(TypeN)));
        NoteDeclType(LowerCase(Trim(NodeStr(IdN))), TypeTxt);
      end;
    end
    { 2.10: `var S := TMemoryStream.Create` and `var S: TPicture := ..`: name and type follow the keyword }
    else if MatchStr(N.NodeType, ['varDef', 'varAssignDef']) and (N.NamedChildCount > 1) and (N.NamedChild(1).NodeType = 'identifier') then
    begin
      TypeTxt:= if N.NamedChildCount > 2 then LowerCase(Trim(NodeStr(N.NamedChild(2)))) else NamedTypeOf(N.Parent.ChildByField('rhs'));
      NoteDeclType(LowerCase(Trim(NodeStr(N.NamedChild(1)))), TypeTxt);
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectDeclTypes(N.NamedChild(I));
  end;

  { PASS 1e (v151): fill ZeroConsts. A `const Z = 0;` / `const Z: Double = 0.0;`
    (section or inline) records Z as zero; any other value, and any var / field /
    parameter / inline var of the same name, marks it not-zero for the whole file
    (no scopes here, so a name with two meanings is never trusted). }
  procedure CollectZeroConsts(const N: TTSNode);

    procedure Mark(const AName: TTSNode; AIsZero: Boolean);
    var
      Key : string ;
      Prev: Boolean;
    begin
      if AName.IsNull or (AName.NodeType <> 'identifier') then Exit;
      Key:= LowerCase(Trim(NodeStr(AName)));
      if Key = '' then Exit;
      if ZeroConsts.TryGetValue(Key, Prev) then ZeroConsts[Key]:= Prev and AIsZero
      else ZeroConsts.Add(Key, AIsZero);
    end;

  var
    I     : Integer;
    ValN  : TTSNode;
    ValTxt: string ;
    TypeN : TTSNode;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'declConst') or (N.NodeType = 'constInline') then
    begin
      ValN:= if N.NodeType = 'declConst' then N.ChildByField('defaultValue') else N.ChildByField('value');
      ValTxt:= Trim(NodeStr(ValN));
      if ValTxt.StartsWith('=') then ValTxt:= Trim(Copy(ValTxt, 2, MaxInt));
      Mark(N.ChildByField('name'), (ValTxt = '0')
        or (ValTxt.StartsWith('0.') and (ValTxt.Substring(2).Trim(['0']) = '')));
    end
    else if (N.NodeType = 'declVar') or (N.NodeType = 'declField') or (N.NodeType = 'declArg') then
    begin
      TypeN:= N.ChildByField('type');
      for I:= 0 to N.NamedChildCount - 1 do
      begin
        if (not TypeN.IsNull) and (N.NamedChild(I).StartByte >= TypeN.StartByte) then Break;
        Mark(N.NamedChild(I), False);
      end;
    end
    else if N.NodeType = 'varAssignDef' then
      for I:= 0 to N.NamedChildCount - 1 do Mark(N.NamedChild(I), False);
    for I:= 0 to N.NamedChildCount - 1 do CollectZeroConsts(N.NamedChild(I));
  end;

  { repeated-else-if-condition (v151): the operands of a top-level `or` chain
    (AOpType = 'kOr') or `and` chain ('kAnd') of ACond, parentheses peeled, each
    as NormaliseText. A condition with no such operator yields itself. }
  procedure SplitBool(const ACond: TTSNode; const AOpType: string; AOut: TList<TTSNode>);
  var
    Cur: TTSNode;
    Op : TTSNode;
  begin
    Cur:= ACond;
    while (not Cur.IsNull) and (Cur.NodeType = 'exprParens') and (Cur.NamedChildCount = 1) do
      Cur:= Cur.NamedChild(0);
    if Cur.IsNull then Exit;
    if Cur.NodeType = 'exprBinary' then
    begin
      Op:= Cur.ChildByField('operator');
      if (not Op.IsNull) and (Op.NodeType = AOpType) then
      begin
        SplitBool(Cur.ChildByField('lhs'), AOpType, AOut);
        SplitBool(Cur.ChildByField('rhs'), AOpType, AOut);
        Exit;
      end;
    end;
    AOut.Add(Cur);
  end;

  { repeated-else-if-condition (v151): True when ACond can only hold if one of
    the earlier conditions of the chain held -- every operand of its top-level
    `or` is an earlier `or`-operand (AAtoms), or has an `and`-operand that is
    one. Text comparison after NormaliseText, the same equality the rule used. }
  function ImpliedByEarlier(const ACond: TTSNode; AAtoms: TStringList): Boolean;
  var
    Disj, Conj: TList<TTSNode>;
    D, C      : TTSNode;
    Hit       : Boolean;
  begin
    Result:= False;
    if AAtoms.Count = 0 then Exit;
    Disj:= TList<TTSNode>.Create;
    Conj:= TList<TTSNode>.Create;
    try
      SplitBool(ACond, 'kOr', Disj);
      if Disj.Count = 0 then Exit;
      for D in Disj do
      begin
        Hit:= AAtoms.IndexOf(CondKey(NormaliseText(NodeStr(D)))) >= 0;  { INTFP24: the atoms are CondKey keys (FPFIX24-3 D3), so is the probe }
        if not Hit then
        begin
          Conj.Clear;
          SplitBool(D, 'kAnd', Conj);
          for C in Conj do
            if AAtoms.IndexOf(CondKey(NormaliseText(NodeStr(C)))) >= 0 then
            begin
              Hit:= True;
              Break;
            end;
        end;
        if not Hit then Exit;
      end;
      Result:= True;
    finally
      Conj.Free;
      Disj.Free;
    end;
  end;

  { PASS 1c: collect every bare name that is HANDED SOMEWHERE as a value rather
    than called -- the syntactic signature of a callback registration.

    WHY THIS EXISTS. unused-parameter already exempts the ways a signature can be
    fixed from outside that it happened to know about: the contract directives
    above, a leading Sender, and IsVclFormEventName. It knew nothing about the
    most ordinary mechanism of all, passing the routine itself as a callback --
    at which point the parameter list belongs to the procedural TYPE, not to the
    routine, and removing a parameter is a compile error rather than a cleanup.
    Measured on DataCopy 2026-08-16: FOUR of that project's five findings were
    callbacks; only TZEISSTransfer.isValidZeissFileName was genuinely dead, and
    it must keep firing.

    WHY SYNTACTIC AND NOT STORE-BACKED. One of those four registrations sits
    inside an INACTIVE $IFDEF (EExtraExceptionInfo.pas:533). No symbol and no
    ref exists for it -- nothing was compiled -- so a store-backed check would
    still report it, while the raw tree-sitter parse sees it plainly. The rule
    also has to work on the `lint <file>` path, which has no store at all. A
    store-backed pass for CROSS-unit passing is a worthwhile separate follow-up;
    it is an addition to this, not a replacement for it.

    THE THREE SHAPES, and nothing wider:
      Register(Pred1)     bare identifier in an exprCall argument list
      Register(@Handler)  exprUnary whose first named child is the kAt operator
      OnFoo := Handler    bare identifier on the rhs of an assignment
    `@Buf[0]` reaches the kAt arm too and notes nothing, because its operand is
    an exprSubscript rather than an identifier -- harmless, and the reason this
    takes the first identifier among the operands instead of assuming one.
    kAt is a NAMED child, not anonymous; that trap has produced four separate
    bugs in this tree already (kAt, kVar, kType, exprIf).

    ACCEPTED IMPRECISION. Matching is by BARE NAME, so a method sharing a name
    with an addr-taken free routine is suppressed as well. That is exactly the
    trade-off ContractMethods already makes one screen above, and it is pinned
    by case A5 of DLTester DLT.T4ds5.UnusedParamAddrTaken so it is found as documented
    behaviour rather than discovered as a surprise. Note the set is keyed on
    ROUTINE names at the point of USE: an ordinary `Writeln(S)` adds 's' to it,
    which can only ever matter if a routine in the same file is also called S. }
  procedure NoteAddrTaken(const AId: TTSNode);
  var
    Nm    : string ;
    DotPos: Integer;
  begin
    if AId.IsNull then Exit;
    Nm:= LowerCase(Trim(NodeStr(AId)));
    DotPos:= LastDelimiter('.', Nm);
    if DotPos > 0 then Nm:= Copy(Nm, DotPos + 1, MaxInt);
    if Nm <> '' then AddrTaken.AddOrSetValue(Nm, True);
  end;

  { True when the last name segment of an assignment lhs reads like an event
    property or its backing field: On<Upper>... or FOn<Upper>... (case-SENSITIVE
    on purpose, so `Font` / `Online` / `Onion` do not qualify). }
  function LhsIsEventName(const ALhs: TTSNode): Boolean;
  var
    Seg: TTSNode;
    S  : string ;
  begin
    Result:= False;
    Seg:= ALhs;
    if (not Seg.IsNull) and (Seg.NodeType = 'exprDot') then Seg:= Seg.ChildByField('rhs');
    if Seg.IsNull or (Seg.NodeType <> 'identifier') then Exit;
    S:= Trim(NodeStr(Seg));
    if S.StartsWith('FOn') then S:= Copy(S, Length('FOn') + 1, MaxInt)
    else if S.StartsWith('On') then S:= Copy(S, Length('On') + 1, MaxInt)
    else Exit;
    Result:= (S <> '') and CharInSet(S[1], ['A'..'Z']);
  end;

  procedure CollectAddrTaken(const N: TTSNode);
  var
    I   : Integer;
    Node: TTSNode;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Node:= N.ChildByField('args');
      if not Node.IsNull then
        for I:= 0 to Node.NamedChildCount - 1 do
          if Node.NamedChild(I).NodeType = 'identifier' then
            NoteAddrTaken(Node.NamedChild(I));
    end
    else if N.NodeType = 'assignment' then
    begin
      Node:= N.ChildByField('rhs');
      if (not Node.IsNull) and (Node.NodeType = 'identifier') then
        NoteAddrTaken(Node)
      { 2.1 N13 (FPORM-C): `Mem.OnUpdateRecord := Ctx.HandleUpdateRecord;` --
        a QUALIFIED method reference handed to an event. Measured on ORM3
        SERVER uGenericTableRoute.pas:286/582. Only when the lhs ends in an
        event name (On<Upper> / FOn<Upper>): a qualified rhs on any other lhs is
        an ordinary read (`N := List.Count`) and must not widen the bare-name
        imprecision documented above. }
      else if (not Node.IsNull) and (Node.NodeType = 'exprDot')
              and LhsIsEventName(N.ChildByField('lhs')) then
        NoteAddrTaken(Node.ChildByField('rhs'));
    end
    else if (N.NodeType = 'exprUnary') and (N.NamedChildCount > 0)
            and (N.NamedChild(0).NodeType = 'kAt') then
    begin
      { Start at 1: child 0 is the kAt operator itself. }
      for I:= 1 to N.NamedChildCount - 1 do
        if N.NamedChild(I).NodeType = 'identifier' then
        begin
          NoteAddrTaken(N.NamedChild(I));
          AtTaken.AddOrSetValue(LowerCase(Trim(NodeStr(N.NamedChild(I)))), True);
          Break;
        end
        { 2.8 PREC28-B: @TBox<T>.Compare -- the routine is the last part of the path }
        else if N.NamedChild(I).NodeType = 'exprDot' then
        begin
          NoteAddrTaken(N.NamedChild(I).ChildByField('rhs'));
          Break;
        end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectAddrTaken(N.NamedChild(I));
  end;

  { THE TREE CANNOT SEE A REGISTRATION INSIDE A DEAD BRANCH, and one of the four
    real registrations this suppression exists for is exactly that shape
    (EExtraExceptionInfo.pas:533; pinned as case A4 of
    DLTester DLT.T4ds5.UnusedParamAddrTaken).

    That case regressed on 2026-08-30 in f1a7973, which made the lint walk
    preprocess: dead branches are now BLANKED to spaces before parsing, so
    `Register2(@Handler2)` inside an inactive $IFDEF is no longer in the tree
    at all. (No braces around that directive on purpose -- a brace-directive
    inside a brace comment ends the comment at ITS OWN closing brace and turns
    the rest of this block into garbage code. It corrupted this very edit once.)
    Reading RawSrc for node TEXT would not have helped -- the node does
    not exist. The guard's own header had predicted the requirement in detail
    ("the symbol store has no ref for it ... but the raw parse does see it"),
    and it stopped being true when the raw parse stopped being what we parse.

    Recovered from the bytes the preprocessor blanked, which are exactly the
    positions where RawSrc and Src differ -- the preprocessor is offset-
    preserving by construction, so the buffers are the same length and
    comparable index by index. The length check is not defensive noise: if that
    invariant ever breaks, this must decline rather than mis-index.

    ONLY THE `@Name` SHAPE IS RECOVERED, deliberately. In blanked text a BARE
    identifier is indistinguishable from any other word -- including one inside
    a comment or a string literal -- so recovering `Register1(Pred1)` from a
    dead branch would suppress unused-parameter for every parameter sharing a
    name with anything written there. `@` is a specific enough anchor to trust;
    a bare word is not. A bare-name registration inside a dead branch therefore
    still reports, and that is the honest trade rather than an oversight. }
  procedure CollectAddrTakenFromDeadBranches(const ALive, ARaw: TBytes);
  var
    I, J  : Integer;
    Nm    : string ;
    DotPos: Integer;
  begin
    if Length(ALive) <> Length(ARaw) then Exit;
    I:= 0;
    while I < Length(ARaw) do
      if (ARaw[I] = Ord('@')) and (ALive[I] <> ARaw[I]) then
      begin
        J:= I + 1;
        while (J < Length(ARaw))
              and (IsNameByte(ARaw[J]) or (ARaw[J] = Ord('.'))) do Inc(J);
        if J > I + 1 then
        begin
          Nm    := LowerCase(TEncoding.UTF8.GetString(ARaw, I + 1, J - I - 1));
          DotPos:= LastDelimiter('.', Nm);
          if DotPos > 0 then Nm:= Copy(Nm, DotPos + 1, MaxInt);
          if Nm <> '' then AddrTaken.AddOrSetValue(Nm, True);
        end;
        I:= J;
      end
      else
        Inc(I);
  end;

  { Collect the bare (unqualified, lower-cased) names of every routine declared
    in THIS unit that is a FUNCTION -- its declProc header carries a return-type
    'type' field (grammar: 'function Foo(...): T'). Both interface-section
    declProc declarations and implementation defProc headers are declProc nodes,
    so a single whole-tree walk catches every function (incl. nested). Used by
    function-result-ignored. }
  procedure CollectLocalFunctions(const N: TTSNode);
  var
    I     : Integer;
    NameN : TTSNode;
    Nm    : string ;
    DotPos: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declProc' then
    begin
      if not N.ChildByField('type').IsNull then   { has a return type -> function }
      begin
        NameN:= N.ChildByField('name');
        if not NameN.IsNull then
        begin
          Nm:= LowerCase(Trim(NodeStr(NameN)));
          DotPos:= LastDelimiter('.', Nm);         { strip 'TClass.' qualifier }
          if DotPos > 0 then Nm:= Copy(Nm, DotPos + 1, MaxInt);
          if Nm <> '' then
          begin
            { value False = some overload has a var/out parameter: the caller may
              be using the call for that output, so the result is not ignored. }
            var HasOut: Boolean:= False;
            var ArgsN: TTSNode:= N.ChildByField('args');
            if not ArgsN.IsNull then
              for var AI: Integer:= 0 to ArgsN.NamedChildCount - 1 do
                if ArgsN.NamedChild(AI).NodeType = 'declArg' then
                  for var AJ: Integer:= 0 to ArgsN.NamedChild(AI).ChildCount - 1 do
                    if (ArgsN.NamedChild(AI).Child(AJ).NodeType = 'kVar')
                       or (ArgsN.NamedChild(AI).Child(AJ).NodeType = 'kOut') then
                      HasOut:= True;
            var PrevV: Boolean;
            if LocalFunctions.TryGetValue(Nm, PrevV) and (not PrevV) then HasOut:= True;
            LocalFunctions.AddOrSetValue(Nm, not HasOut);
          end;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectLocalFunctions(N.NamedChild(I));
  end;

  { unused-parameter (2.5 FPFIX25-3): True when the unit's own .dfm binds ABareName (lower-cased) to an event
    property -- `AfterOpen = tblAfterOpen`, `OnGroupAfter = rptGroupAfter`. The event type then fixes the
    parameter list exactly as an override does. This is the index FACT the IsVclFormEventName comment asked for:
    ClassIsDfmStreamed guesses from the ancestor's name and misses a form whose ancestor is a project base form
    (TfrmFirstSampleSearch = class(TfrmDefaultForm3)), 11 of 20 sampled ORM3 findings. An event property is
    On<X>, After<X> or Before<X> (the TDataSet events carry no On prefix), the same reading as
    NamingChecks.IsDfmBoundHandler. False without a store or without an indexed sibling .dfm. }
  function IsDfmBoundName(const ABareName: string): Boolean;

    function IsEventPropName(const AProp: string): Boolean;
    const
      CEventPrefixes: array[0..2] of string = ('On', 'After', 'Before');
    begin
      Result:= False;
      for var Pfx: string in CEventPrefixes do
        if StartsStr(Pfx, AProp) and (Length(AProp) > Length(Pfx))
          and CharInSet(AProp[Length(Pfx) + 1], ['A'..'Z']) then
          Exit(True);
    end;

  begin
    if not DfmHandlersRead then
    begin
      DfmHandlersRead:= True;
      if Assigned(AStore) then
      begin
        var Fid: Int64:= AStore.FindFileIdByPath(ChangeFileExt(ExpandFileName(AFile), '.dfm'));
        if Fid > 0 then
          for var Lit: TStringLiteral in AStore.GetLiteralsByKind(Fid, 'dfm-prop') do
          begin
            var Prop: string:= Lit.OwnerName;
            var P: Integer:= LastDelimiter('.', Prop);
            if P > 0 then Prop:= Copy(Prop, P + 1, MaxInt);
            if IsEventPropName(Prop) and (Trim(Lit.Text) <> '') then
              DfmHandlers:= DfmHandlers + [LowerCase(Trim(Lit.Text))];
          end;
      end;
    end;
    Result:= MatchStr(ABareName, DfmHandlers);
  end;

  { case-with-too-few-branches (2.5 FPFIX25-3): True when the single arm AArm of ACase is EMPTY and an else part
    follows it -- `case K of skMethod, skFunction: ; // routine kinds else Continue; end` (DRagLint.Core.Indexer).
    The arm is a filter that names the accepted kind set; the else does the work. An `if not (K in [...])` reads
    no better and loses the enum-exhaustiveness the case keeps. An arm with a statement still fires. }
  function IsKindFilterCase(const ACase, AArm: TTSNode): Boolean;
  const
    KW_ELSE = 'else';

    { ASrc without Pascal comments: // to end of line, braces, paren-star. String literals are not special-cased
      (a label holding a comment opener is not this shape anyway). }
    function WithoutComments(const ASrc: string): string;
    var
      I: Integer;
      Sb: TStringBuilder;
    begin
      Sb:= TStringBuilder.Create;
      try
        I:= 1;
        while I <= Length(ASrc) do
        begin
          if (I < Length(ASrc)) and (ASrc[I] = '/') and (ASrc[I + 1] = '/') then
            while (I <= Length(ASrc)) and not CharInSet(ASrc[I], [#10, #13]) do Inc(I)
          else if ASrc[I] = '{' then
          begin
            while (I <= Length(ASrc)) and (ASrc[I] <> '}') do Inc(I);
            Inc(I);
          end
          else if (I < Length(ASrc)) and (ASrc[I] = '(') and (ASrc[I + 1] = '*') then
          begin
            while (I < Length(ASrc)) and not ((ASrc[I] = '*') and (ASrc[I + 1] = ')')) do Inc(I);
            Inc(I, 2);
          end
          else
          begin
            Sb.Append(ASrc[I]);
            Inc(I);
          end;
        end;
        Result:= Sb.ToString;
      finally
        Sb.Free;
      end;
    end;

  var
    ArmTxt: string;
    Tail  : string;
    P     : Integer;
  begin
    Result:= False;
    if AArm.IsNull then Exit;
    ArmTxt:= WithoutComments(NodeStr(AArm));
    P:= Pos(':', ArmTxt);
    if P = 0 then Exit;
    if Trim(Copy(ArmTxt, P + 1, MaxInt)).Replace(';', '').Trim <> '' then Exit;
    if (Integer(ACase.EndByte) <= Integer(AArm.EndByte)) or (Integer(ACase.EndByte) > Length(Src)) then Exit;
    Tail:= WithoutComments(TEncoding.UTF8.GetString(Src, Integer(AArm.EndByte), Integer(ACase.EndByte) - Integer(AArm.EndByte)));
    Tail:= TrimLeft(Tail);
    while StartsStr(';', Tail) do Tail:= TrimLeft(Copy(Tail, 2, MaxInt));
    Result:= StartsText(KW_ELSE, Tail) and ((Length(Tail) = Length(KW_ELSE)) or not IsIdentContCh(Tail[Length(KW_ELSE) + 1]));
  end;

  { 2.9 W52: the index property that ARx finds may go through the routine AAccessor of the class AClass: it stands in that class,
    or in another one of the file that has no routine of the name itself (it could inherit ours). }
  function IndexPropertyMeans(const ARx: TRegEx; const AClass, AAccessor: string): Boolean;

    function Walk(const N: TTSNode): Boolean;
    begin
      if (N.NodeType = 'declType') and ARx.IsMatch(NodeStr(N)) then
      begin
        var Name: string:= Trim(NodeStr(N.ChildByField('name')));
        if Name.Contains('<') or SameText(Name, AClass) or not TRegEx.IsMatch(NodeStr(N), '\b(?:function|procedure)\s+' + TRegEx.Escape(AAccessor) + '\b', [roIgnoreCase]) then Exit(True);
      end;
      Result:= False;
      for var K: Integer:= 0 to N.NamedChildCount - 1 do
        if MatchStr(N.NodeType, ['root', 'unit', 'program', 'library', 'interface', 'implementation', 'declTypes']) and Walk(N.NamedChild(K)) then Exit(True);
    end;

  begin
    Result:= (AClass = '') or Walk(PF.Tree.RootNode);
  end;

  { 2.8 PREC28-B: ANameId is the number an accessor of an index property is handed. property A: T index 1 read GetIt
    write SetIt; gives GetIt a last parameter and SetIt one before the value: the property dictates it. }
  function IsPropertyIndex(const AArgs, ANameId: TTSNode; const AClass, AAccessor: string): Boolean;
  begin
    var Behind: Integer:= 0;
    for var I: Integer:= 0 to AArgs.NamedChildCount - 1 do
    begin
      var Arg: TTSNode:= AArgs.NamedChild(I);
      var ArgType: TTSNode:= Arg.ChildByField('type');
      for var J: Integer:= 0 to Arg.NamedChildCount - 1 do
      begin
        var Id: TTSNode:= Arg.NamedChild(J);
        if (Id.NodeType = 'identifier') and (Id.StartByte > ANameId.StartByte)
           and (ArgType.IsNull or (Id.StartByte < ArgType.StartByte)) then
          Inc(Behind);
      end;
    end;
    if Behind > 1 then Exit(False);
    var Part: string:= if Behind = 0 then '(?:read|stored)' else 'write';
    var Rx: TRegEx:= TRegEx.Create('\bproperty\s+\w+\s*(?:\[[^\]]*\]\s*)?:\s*[\w.]+\s+index\b[^;]*?\b' + Part + '\s+' + TRegEx.Escape(AAccessor) + '\b', [roIgnoreCase]);
    Result:= Rx.IsMatch(TEncoding.UTF8.GetString(Src)) and IndexPropertyMeans(Rx, AClass, AAccessor);
  end;

  { 2.8 PREC28-B: the routine is handed on as a value somewhere in this file (a table of handlers, a thunk, an event): that
    place dictates the parameters. A routine with a parameter that is named without a bracket is not called there. Comments
    and texts are blanked: a generated "Calls: A, B" names routines too. The raw source also shows the
    branches another build compiles. }
  function IsRoutineValue(const AName: string): Boolean;
  begin
    if CodeOnly = '' then
      CodeOnly:= TRegEx.Replace(TSourcePage.ByteText(PF.RawSrc), '//[^\r\n]*|\{[^}]*\}|\(\*[\s\S]*?\*\)|''[^''\r\n]*''', ' ');
    { 'X := TFoo.Create;' and 'N := List.Count;' call a routine of another class: with an object before the name, an
      assignment counts for an event only }
    Result:= not SameText(AName, 'Create') and TRegEx.IsMatch(CodeOnly,
      '(?:(?:@|[(,]|\bOn\w+\s*:=)\s*(?:\w+\s*\.\s*)*|[:=]\s*(?:Self\s*\.\s*)?)' + TRegEx.Escape(AName) + '\s*[,;)\]]', [roIgnoreCase]);
  end;

  { Check one defProc for unused-parameter findings. }
  { 2.8 PREC28-B: the 1-based line up to which directives, comments and blank text follow ARoutine: a second body of the same
    routine for another build stands there, outside the node. }
  function LastLineWithOtherBodies(const ARoutine: TTSNode): Integer;
  var
    P: Integer;
  begin
    Result:= Integer(ARoutine.EndPoint.Row) + 1;
    P:= Integer(ARoutine.EndByte);
    while P < Length(Src) do
    begin
      if Src[P] = Ord('{') then
        while (P < Length(Src)) and (Src[P] <> Ord('}')) do
        begin
          if Src[P] = Ord(#10) then Inc(Result);
          Inc(P);
        end
      else if Src[P] = Ord(#10) then Inc(Result)
      else if (Src[P] > Ord(' ')) and (Src[P] <> Ord(';')) then Exit;
      Inc(P);
    end;
  end;

  { 2.8 PREC28-B: True when a branch of ARoutine that this build leaves out reads AName; its comments do not count. }
  function ReadInOtherBuild(const ARoutine: TTSNode; const AName: string): Boolean;
  var
    Code: string;
  begin
    Code:= TAstParseCache.InactiveText(AFile, Integer(ARoutine.StartPoint.Row) + 1, LastLineWithOtherBodies(ARoutine));
    Code:= TRegEx.Replace(Code, '//[^\r\n]*|\{[^}]*\}|\(\*[\s\S]*?\*\)', ' ');
    Result:= TRegEx.IsMatch(Code, '\b' + AName + '\b', [roIgnoreCase]);
  end;

  { True when an asm block inside ABody reads AName; such a block yields no identifiers: FLD X uses X. }
  function ReadInAsm(const ABody: TTSNode; const AName: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(NodeStr(ABody), '\basm\b[\s\S]*?\b' + AName + '\b', [roIgnoreCase]);
  end;

  { 2.9 GUARDS28: the project calls the method AName of this unit, and names it nowhere else: it is no event handler, so its
    parameter list is its own. Without a reference, or with one that is no call (OnWork := Work), it may be a handler. }
  function OnlyCalled(const AName: string): Boolean;
  begin
    Result:= False;
    if AStore = nil then Exit;
    for var Sym: TSymbol in AStore.FindSymbolsByNameAnyCase(AName) do
      if (Sym.FileId = AFileId) and (Sym.Kind in [skMethod, skFunction, skProcedure]) then
        for var Ref: TReference in AStore.FindReferencesTo(Sym.Id) do
          if SameText(Ref.Kind, 'call') then Result:= True else Exit(False);
  end;

  { 2.9 GUARDS28: a property of the unit reads or writes through the routine AName }
  function IsAccessor(const AName: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(TSourcePage.ByteText(PF.Src), '\b(read|write)\s+' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]);
  end;

  procedure CheckUnusedParams(const ADefProc: TTSNode);  // dl:ok too-many-exit-points@100f, cyclomatic-complexity@f69c, cognitive-complexity@2e2c -- REVIEWED 2026-12-27 INT29: now cyclomatic-complexity 49, cognitive-complexity 83, more branches of the same kind, the reason stands; REVIEWED 2026-11-21 SLZ-S04: measured 32 (max 30); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds; REVIEWED 2026-12-23 SELFLZ25: one pass over the parameters of one routine; each branch is one documented exemption (contract method, handler, empty body, var / out); PREC28-B: re-read after the change; each new branch is one more documented exemption, the reasoning above still holds
  var
    HdrNode   : TTSNode;
    ArgsNode  : TTSNode;
    ArgNode   : TTSNode;
    BodyNode  : TTSNode;
    TypeNode  : TTSNode;
    NameId    : TTSNode;
    Counts    : TDictionary<string, Integer>;
    I, J      : Integer;
    TypeStart : Integer;
    ParamName : string ;
    ParamLower: string ;
    Cnt       : Integer;
    IsVarOut  : Boolean;
    K         : string ;
    FullName  : string ;
    BareName  : string ;
    ClassPart : string ;
    DotPos    : Integer;
  begin
    HdrNode:= ADefProc.ChildByField('header');
    if HdrNode.IsNull then Exit;
    ClassPart:= '';

    { Resolve the unqualified method name (strip 'TClass.' prefix if present).
      For 'TDer.Go' the bare name is 'go'. For a free routine 'Plain' it stays
      'plain'. We check this bare name against the contract-methods set collected
      in pass 1. }
    var NameNode: TTSNode:= HdrNode.ChildByField('name');
    if not NameNode.IsNull then
    begin
      { TBar.(* IFoo *)Started keeps a comment in its name node }
      FullName:= LowerCase(Trim(TRegEx.Replace(NodeStr(NameNode), '\{[^}]*\}|\(\*[\s\S]*?\*\)', '')));
      DotPos:= LastDelimiter('.', FullName);
      BareName:= if DotPos > 0 then Copy(FullName, DotPos + 1, MaxInt) else FullName;
      if ContractMethods.ContainsKey(BareName) then Exit;
      { The routine is handed somewhere as a value (bare name, @X, or an event
        assignment), so its parameter list is the procedural type's, not its
        own. See CollectAddrTaken for why this is syntactic rather than
        store-backed, and for the bare-name imprecision it accepts. }
      if AddrTaken.ContainsKey(BareName) then Exit;
      { A TForm/TFrame event handler whose signature carries NO Sender.
        The Sender guard below catches the great majority of DFM-wired handlers,
        but a handful of TForm events simply do not have one --
        `FormHelp(Command: Word; Data: NativeInt; var CallHelp: Boolean)` is the
        measured case (TfrmZeissCopy) -- so their unused parameters were reported
        as removable when the .dfm wiring fixes the signature exactly as firmly
        as an override does.

        Only for a QUALIFIED name (DotPos > 0), i.e. an actual method: a free
        routine that happens to be called FormShow is nobody's event handler.
        An exact name list, never a `Form*` prefix -- a prefix test would also
        exempt every `TFoo.Format`, and silently widening a rule's blind spot is
        worse than the seven findings it was meant to remove. }
      ClassPart:= Copy(FullName, 1, DotPos - 1);
      ClassPart:= Copy(ClassPart, LastDelimiter('.', ClassPart) + 1, MaxInt);
      if (DotPos > 0) and IsVclFormEventName(BareName) then Exit;
      { A method the unit's own .dfm wires to an event (index fact; see IsDfmBoundName). }
      if (DotPos > 0) and IsDfmBoundName(BareName) then Exit;
    end;

    { Skip asm bodies -- identifier nodes are not emitted inside asm blocks. }
    BodyNode:= ADefProc.ChildByField('body');
    if (not BodyNode.IsNull) and (BodyNode.NodeType = 'asm') then Exit;
    { N45/Q10: a stub (empty or comment-only body) is not actionable -- skipped unless the option is 0. }
    if ASkipEmptyBodyParams and (not BodyNode.IsNull) and IsEmptyRoutineBody(NodeStr(BodyNode)) then Exit;

    { Collect args from the header (defProc has args under header, not directly). }
    ArgsNode:= HdrNode.ChildByField('args');
    if ArgsNode.IsNull then Exit;

    { EVENT-HANDLER GUARD: if the FIRST declArg's first name identifier is
      'Sender' (case-insensitive), this is a VCL/FMX event handler. All
      parameters are fixed by the event-type signature and cannot be removed --
      skip the entire method. }
    begin
      var FirstArg: TTSNode:= Default(TTSNode);
      var FAIdx: Integer;
      for FAIdx:= 0 to ArgsNode.NamedChildCount - 1 do
      begin
        if ArgsNode.NamedChild(FAIdx).NodeType = 'declArg' then
        begin
          FirstArg:= ArgsNode.NamedChild(FAIdx);
          Break;
        end;
      end;
      if not FirstArg.IsNull then
      begin
        var FATy: TTSNode:= FirstArg.ChildByField('type');
        var FATyStart: Integer:= MaxInt;
        if not FATy.IsNull then FATyStart:= Integer(FATy.StartByte);
        var FANameIdx: Integer;
        for FANameIdx:= 0 to FirstArg.NamedChildCount - 1 do
        begin
          var FANId: TTSNode:= FirstArg.NamedChild(FANameIdx);
          if FANId.NodeType <> 'identifier' then Continue;
          if Integer(FANId.StartByte) >= FATyStart then Continue;
          if SameText(Trim(NodeStr(FANId)), 'Sender') then Exit;
          { 2.8 PREC28-B: WorkBegin(ASender: TObject; ..) in the naming style of Indy }
          if MatchText(Trim(NodeStr(FANId)), ['ASender', 'pSender']) and SameText(Trim(NodeStr(FATy)), 'TObject') and not OnlyCalled(BareName) then Exit;
          Break; { only check the first name identifier }
        end;
      end;
    end;

    { 2.8 PREC28-B: the body only refuses (`RaiseReadOnly;`, `raise ENotSupportedException...`): the parameters belong to
      the signature the property asks for. What an ancestor or an interface asks for is in ContractMethods. }
    if TRegEx.IsMatch(NodeStr(BodyNode), REFUSING_BODY_RX, [roIgnoreCase]) and (IsAccessor(BareName) or not OnlyCalled(BareName)) then Exit;

    { Count all identifiers in the entire defProc subtree (including header).
      A parameter name appearing only in the header decl counts as 1; any use
      in the body raises the count above 1. }
    Counts:= TDictionary<string, Integer>.Create;
    try
      CountIdents(ADefProc, Counts);

      var ForSignatureOnly: TRegEx:= TRegEx.Create('^[Aap]?(Dummy|Unused)');
      { Walk each declArg in the args list. }
      for I:= 0 to ArgsNode.NamedChildCount - 1 do
      begin
        ArgNode:= ArgsNode.NamedChild(I);
        if ArgNode.NodeType <> 'declArg' then Continue;

        { Detect var/out modifier: keyword tokens are non-named children of
          the declArg node. }
        IsVarOut:= False;
        for J:= 0 to ArgNode.ChildCount - 1 do
        begin
          K:= ArgNode.Child(J).NodeType;
          if (K = 'kVar') or (K = 'kOut') then
          begin
            IsVarOut:= True;
            Break;
          end;
        end;
        if IsVarOut then Continue;

        { Collect the parameter name identifier(s): identifiers that come before
          the type field in the declArg. }
        TypeNode:= ArgNode.ChildByField('type');
        TypeStart:= MaxInt;
        if not TypeNode.IsNull then TypeStart:= Integer(TypeNode.StartByte);

        for J:= 0 to ArgNode.NamedChildCount - 1 do
        begin
          NameId:= ArgNode.NamedChild(J);
          if NameId.NodeType <> 'identifier' then Continue;
          if Integer(NameId.StartByte) >= TypeStart then Continue;

          ParamName := NodeStr(NameId);
          ParamLower:= LowerCase(ParamName);

          { Skip the implicit Self parameter. }
          if ParamLower = 'self' then Continue;

          { SECONDARY EVENT-HANDLER GUARD: skip any parameter named 'Sender'
            regardless of position -- defensive guard for non-standard handler
            signatures where Sender appears later. }
          if ParamLower = 'sender' then Continue;
          { 2.8 PREC28-B: the name says that the parameter is there for the signature only (DummyForBCB, AUnused) }
          if ForSignatureOnly.IsMatch(ParamName) or SameText(ParamName, 'dummy') then Continue;

          { Count = 1 means the name appears only in the header declaration (no
            uses in the body); count = 0 would be a grammar anomaly -- both are
            flagged. }
          Cnt:= 0;
          Counts.TryGetValue(ParamLower, Cnt);
          if (Cnt <= 1) and not IsPropertyIndex(ArgsNode, NameId, ClassPart, BareName) and not IsRoutineValue(BareName)
             and not ReadInOtherBuild(ADefProc, ParamName) and not ReadInAsm(BodyNode, ParamName) then
            EmitAt(NameId, 'unused-parameter',
              Format('Parameter "%s" is declared but never used', [ParamName]));
        end;
      end;
    finally
      Counts.Free;
    end;
  end;

  { boolean-flag-parameter (Fowler "Remove Flag Argument", #14): True if the
    identifier ALower (already lower-cased) is referenced anywhere inside the
    CONDITION of an if/ifElse/while/repeat, or as the case selector, within
    the subtree N. The case selector has no grammar field (verified against
    grammar.js: the case-of expression is an unfielded $._expr) -- its NAMED
    children include keyword tokens (kCase/kOf/kElse/kEnd) plus caseCase arms,
    so the selector is the first named child that is neither a keyword
    ('k'-prefixed NodeType) nor a caseCase/statement/statements wrapper.
    2.18 FALSE318B: a mention that only hands the value on does not select: an
    argument of a call, an index, and a comparison with another value than
    True / False (the test for a change in a setter). }
  function SubtreeUsesIdentInCondition(const N: TTSNode; const ALower: string): Boolean;

    { AExpr compares the bare identifier with another value than True / False. }
    function ComparesWithValue(const AExpr: TTSNode): Boolean;
    begin
      Result:= False;
      if (AExpr.NodeType <> 'exprBinary') or not MatchStr(AExpr.ChildByField('operator').NodeType, ['kEq', 'kNeq']) then Exit;
      var Left: string:= Trim(NodeStr(AExpr.ChildByField('lhs')));
      var Right: string:= Trim(NodeStr(AExpr.ChildByField('rhs')));
      if MatchText('True', [Left, Right]) or MatchText('False', [Left, Right]) then Exit;
      Result:= MatchText(ALower, [Left, Right]);
    end;

    function IdentSubtreeMatches(const AExpr: TTSNode): Boolean;
    var K: Integer;
    begin
      Result:= False;
      if AExpr.IsNull then Exit;
      if (AExpr.NodeType = 'identifier') and SameText(Trim(NodeStr(AExpr)), ALower) then Exit(True);
      if MatchStr(AExpr.NodeType, ['exprCall', 'exprSubscript']) then Exit(IdentSubtreeMatches(AExpr.ChildByField('entity')));
      if ComparesWithValue(AExpr) then Exit;
      for K:= 0 to AExpr.ChildCount - 1 do
        if IdentSubtreeMatches(AExpr.Child(K)) then Exit(True);
    end;

  var
    I    : Integer;
    Cond : TTSNode;
    Sel  : TTSNode;
    Kid  : TTSNode;
    KT   : string;
  begin
    Result:= False;
    if N.IsNull then Exit;

    if (N.NodeType = 'if') or (N.NodeType = 'ifElse') or (N.NodeType = 'while') or (N.NodeType = 'repeat') then
    begin
      Cond:= N.ChildByField('condition');
      if IdentSubtreeMatches(Cond) then Exit(True);
    end
    else if N.NodeType = 'case' then
    begin
      Sel:= Default(TTSNode);
      for I:= 0 to N.NamedChildCount - 1 do
      begin
        Kid:= N.NamedChild(I);
        KT := Kid.NodeType;
        if (KT <> '') and (KT[1] = 'k') then Continue;
        if (KT = 'caseCase') or (KT = 'statement') or (KT = 'statements') then Continue;
        Sel:= Kid;
        Break;
      end;
      if IdentSubtreeMatches(Sel) then Exit(True);
    end;

    for I:= 0 to N.NamedChildCount - 1 do
      if SubtreeUsesIdentInCondition(N.NamedChild(I), ALower) then Exit(True);
  end;

  { Number of parameter names declared by the declArg children of AArgs (names before the type). }
  function CountDeclaredParams(const AArgs: TTSNode): Integer;
  var I, J: Integer; Arg, TypeN, Id: TTSNode; TypeStart: Integer;
  begin
    Result:= 0;
    for I:= 0 to AArgs.NamedChildCount - 1 do
    begin
      Arg:= AArgs.NamedChild(I);
      if Arg.NodeType <> 'declArg' then Continue;
      TypeN:= Arg.ChildByField('type');
      TypeStart:= MaxInt;
      if not TypeN.IsNull then TypeStart:= Integer(TypeN.StartByte);
      for J:= 0 to Arg.NamedChildCount - 1 do
      begin
        Id:= Arg.NamedChild(J);
        if (Id.NodeType = 'identifier') and (Integer(Id.StartByte) < TypeStart) then Inc(Result);
      end;
    end;
  end;

  function CallOnlyReads(const ACall: TTSNode; AIndex: Integer): Boolean; forward;

  { True if the body assigns the identifier ALower or hands it on bare to a
    call that may write it: a var parameter of this kind is a result that is
    carried on. }
  function BodySetsIdent(const N: TTSNode; const ALower: string): Boolean;

    function IsIdent(const ANode: TTSNode): Boolean;
    begin
      Result:= (not ANode.IsNull) and (ANode.NodeType = 'identifier') and SameText(Trim(NodeStr(ANode)), ALower);
    end;

  begin
    Result:= False;
    if N.IsNull then Exit;
    if (N.NodeType = 'assignment') and IsIdent(N.ChildByField('lhs')) then Exit(True);
    if N.NodeType = 'exprCall' then
    begin
      var Args: TTSNode:= N.ChildByField('args');
      if not Args.IsNull then
        for var I: Integer:= 0 to Args.NamedChildCount - 1 do
          if IsIdent(Args.NamedChild(I)) and not CallOnlyReads(N, I) then Exit(True);
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if BodySetsIdent(N.NamedChild(I), ALower) then Exit(True);
  end;

  { True if N holds a property whose write accessor is the method AMethod of
    the class AClass (both lower-case): its signature is that of the property. }
  function IsWriteAccessor(const N: TTSNode; const AClass, AMethod: string): Boolean;
  begin
    Result:= False;
    if N.IsNull or (N.NodeType = 'defProc') then Exit;
    if (N.NodeType = 'declProp') and SameText(Trim(NodeStr(N.ChildByField('setter'))), AMethod) then
    begin
      var Up: TTSNode:= N.Parent;
      while (not Up.IsNull) and (Up.NodeType <> 'declType') do Up:= Up.Parent;
      if not Up.IsNull and SameText(Trim(NodeStr(Up.ChildByField('name'))).Split(['<'])[0].Trim, AClass) then Exit(True);
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if IsWriteAccessor(N.NamedChild(I), AClass, AMethod) then Exit(True);
  end;

  { Check one defProc for boolean-flag-parameter findings: a Boolean-typed
    parameter whose identifier drives an if/while/repeat condition or a case
    selector in the body -- it selects behavior rather than carrying data
    (Fowler "Remove Flag Argument"). Skips virtual/override methods (interface/
    inheritance contract -- the signature can't be freely changed; reuses the
    same ContractMethods set CheckUnusedParams relies on, because Delphi does
    NOT repeat virtual/override on the implementation defProc header -- only on
    the interface-section declProc) and event-handler-shaped routines (any
    parameter named 'Sender'). }
  procedure CheckBooleanFlagParam(const ADefProc: TTSNode);  // dl:ok too-many-exit-points@93ec -- REVIEWED 2026-11-21 SLZ-S04: 6 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    HdrNode  : TTSNode;
    ArgsNode : TTSNode;
    ArgNode  : TTSNode;
    BodyNode : TTSNode;
    TypeNode : TTSNode;
    NameId   : TTSNode;
    I, J     : Integer;
    TypeStart: Integer;
    ParamName: string;
    HasSender: Boolean;
    IsOutParam: Boolean;
    IsVarParam: Boolean;
    FullName : string;
    BareName : string;
    OwnerName: string;
    DotPos   : Integer;
  begin
    OwnerName:= '';
    HdrNode:= ADefProc.ChildByField('header');
    if HdrNode.IsNull then Exit;

    { Skip virtual/override methods: contract-bound signature, can't split the
      routine. Mirrors CheckUnusedParams -- the directive is only present on
      the interface-section declProc, not repeated here on the defProc. }
    var NameNode: TTSNode:= HdrNode.ChildByField('name');
    if not NameNode.IsNull then
    begin
      FullName:= LowerCase(Trim(NodeStr(NameNode)));
      DotPos:= LastDelimiter('.', FullName);
      BareName:= if DotPos > 0 then Copy(FullName, DotPos + 1, MaxInt) else FullName;
      if ContractMethods.ContainsKey(BareName) then Exit;
      if DotPos > 0 then OwnerName:= Copy(FullName, 1, DotPos - 1).Split(['<'])[0];
      OwnerName:= Copy(OwnerName, LastDelimiter('.', OwnerName) + 1, MaxInt).Trim;
    end;

    ArgsNode:= HdrNode.ChildByField('args');
    { One-parameter converter (BoolToStr(B)): a function whose only parameter is the Boolean maps it to a
      value; that is a conversion, not a flag selecting between two behaviors. }
    if ArgsNode.IsNull or (StartsText('function', Trim(NodeStr(HdrNode))) and (CountDeclaredParams(ArgsNode) = 1)) then Exit;

    BodyNode:= ADefProc.ChildByField('body');
    if BodyNode.IsNull then Exit;
    if BodyNode.NodeType = 'asm' then Exit;

    { Event-handler guard: any parameter named 'Sender' (any position) marks
      this as a VCL/FMX event handler -- the Boolean param (if any) is fixed
      by the event-type signature, not a design choice. }
    HasSender:= False;
    for I:= 0 to ArgsNode.NamedChildCount - 1 do
    begin
      ArgNode:= ArgsNode.NamedChild(I);
      if ArgNode.NodeType <> 'declArg' then Continue;
      TypeNode:= ArgNode.ChildByField('type');
      TypeStart:= MaxInt;
      if not TypeNode.IsNull then TypeStart:= Integer(TypeNode.StartByte);
      for J:= 0 to ArgNode.NamedChildCount - 1 do
      begin
        NameId:= ArgNode.NamedChild(J);
        if NameId.NodeType <> 'identifier' then Continue;
        if Integer(NameId.StartByte) >= TypeStart then Continue;
        if SameText(Trim(NodeStr(NameId)), 'Sender') then HasSender:= True;
      end;
    end;
    if HasSender then Exit;

    for I:= 0 to ArgsNode.NamedChildCount - 1 do
    begin
      ArgNode:= ArgsNode.NamedChild(I);
      if ArgNode.NodeType <> 'declArg' then Continue;

      TypeNode:= ArgNode.ChildByField('type');
      if TypeNode.IsNull then Continue;
      if not SameText(Trim(NodeStr(TypeNode)), 'Boolean') then Continue;

      { An 'out' parameter is a RESULT, never an input flag: skip it. 'var'
        stays in scope as long as the body only reads it. }
      IsOutParam:= False;
      IsVarParam:= False;
      for J:= 0 to ArgNode.ChildCount - 1 do
      begin
        if ArgNode.Child(J).NodeType = 'kOut' then IsOutParam:= True;
        if ArgNode.Child(J).NodeType = 'kVar' then IsVarParam:= True;
      end;
      if IsOutParam then Continue;

      TypeStart:= Integer(TypeNode.StartByte);
      for J:= 0 to ArgNode.NamedChildCount - 1 do
      begin
        NameId:= ArgNode.NamedChild(J);
        if NameId.NodeType <> 'identifier' then Continue;
        if Integer(NameId.StartByte) >= TypeStart then Continue;

        ParamName:= Trim(NodeStr(NameId));
        if SameText(ParamName, 'Self') then Continue;

        if SubtreeUsesIdentInCondition(BodyNode, LowerCase(ParamName))
          and not (IsVarParam and BodySetsIdent(BodyNode, LowerCase(ParamName)))
          and not ((OwnerName <> '') and IsWriteAccessor(PF.Tree.RootNode, OwnerName, BareName)) then
          EmitAt(NameId, 'boolean-flag-parameter',
            Format('Boolean flag parameter "%s" selects behavior -- consider splitting into two routines', [ParamName]),
            'hint');
      end;
    end;
  end;

  { ---- v0.72 helpers: resource (#5), complexity (#6), exceptions (#7) ---- }

  { True if N's subtree carries a virtual-family directive (virtual/dynamic/
    override/abstract). Backs destructor-without-override. }
  function HasVirtOverrideAttr(const N: TTSNode): Boolean;
  var I: Integer; K: string;
  begin
    Result:= False;
    if N.IsNull then Exit;
    K:= N.NodeType;
    if (K = 'kVirtual') or (K = 'kDynamic') or (K = 'kOverride') or (K = 'kAbstract') then Exit(True);
    for I:= 0 to N.ChildCount - 1 do
      if HasVirtOverrideAttr(N.Child(I)) then Exit(True);
  end;

  { True if N's subtree contains a node of type AKind. A declProc has no nested
    procs, so a full scan is safe for the destructor keyword / class qualifier. }
  function SubtreeHasNodeType(const N: TTSNode; const AKind: string): Boolean;
  var I: Integer;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = AKind then Exit(True);
    for I:= 0 to N.ChildCount - 1 do
      if SubtreeHasNodeType(N.Child(I), AKind) then Exit(True);
  end;

  { 2.7: True for `destructor Destroy; virtual;` (dynamic, abstract) of a CLASS: TObject.Destroy is virtual already, so a
    second virtual one hides it and Free never reaches it. An old `object` type has no inherited Destroy. }
  function HidesInheritedDestroy(const N: TTSNode): Boolean;
  begin
    if SubtreeHasNodeType(N, 'kOverride') then Exit(False);
    var Up: TTSNode:= N.Parent;
    while (not Up.IsNull) and (Up.NodeType <> 'declClass') do Up:= Up.Parent;
    Result:= (not Up.IsNull) and StartsText('class', Trim(NodeStr(Up)));
  end;

  { True if AName looks like an exception class -- 'E'+Uppercase (EFoo) or ends
    with 'Exception'. Backs exception-constructed-but-not-raised. }
  function LooksLikeExceptionClass(const AName: string): Boolean;
  var S: string;
  begin
    S:= Trim(AName);
    Result:= ((Length(S) >= 2) and (S[1] = 'E') and (S[2] >= 'A') and (S[2] <= 'Z'))  // dl:ok boolean-expression-complexity@43d7 -- REVIEWED 2026-11-21 SLZ-S04: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          or ((Length(S) >= 9) and SameText(Copy(S, Length(S) - 8, 9), 'Exception'));
  end;

  { exception-constructed-but-not-raised: the name test, refined by the index. A class the index proves to descend from Exception is one even if its name does not look like it; one it proves does NOT descend from Exception (EDIParser = class(TObject)) is not. tdUnknown, or no reader: the name test alone. }
  function IsExceptionClassName(const AName: string): Boolean;
  begin
    Result:= LooksLikeExceptionClass(AName);
    if Reader = nil then Exit;
    case Reader.Descends(Trim(AName), 'Exception') of
      tdYes: Result:= True;
      tdNo : Result:= False;
    end;
  end;

  { The class-type text (original case) of an 'on <v>: <Type> do' handler, or ''.
    Tries the 'type' field, else the first named child that is not the variable. }
  function HandlerClassText(const H: TTSNode): string;
  var I: Integer; T, V, C: TTSNode;
  begin
    Result:= '';
    T:= H.ChildByField('type');
    if not T.IsNull then Exit(Trim(NodeStr(T)));
    V:= H.ChildByField('variable');
    for I:= 0 to H.NamedChildCount - 1 do
    begin
      C:= H.NamedChild(I);
      if (not V.IsNull) and (Integer(C.StartByte) = Integer(V.StartByte)) then Continue;
      if (C.NodeType = 'typeref') or (C.NodeType = 'identifier') then Exit(Trim(NodeStr(C)));
    end;
  end;

  { Count boolean operator nodes (and/or/xor) in N's subtree. Backs
    boolean-expression-complexity. }
  function CountBoolOps(const N: TTSNode): Integer;
  var I: Integer; K: string;
  begin
    Result:= 0;
    if N.IsNull then Exit;
    K:= N.NodeType;
    if (K = 'kAnd') or (K = 'kOr') or (K = 'kXor') then Inc(Result);
    for I:= 0 to N.ChildCount - 1 do Inc(Result, CountBoolOps(N.Child(I)));
  end;

  { boolean-expression-complexity (2.8): True for and / or / xor on numbers, as in a hash function: no comparison in the whole
    expression and no word of a truth value (Boolean(C1 xor C2) and ..), and it shifts, uses a hexadecimal mask or joins
    with xor three times. }
  function IsBitArithmetic(const N: TTSNode): Boolean;
  begin
    var Top: TTSNode:= N;
    while (not Top.Parent.IsNull) and MatchStr(Top.Parent.NodeType, ['exprBinary', 'exprParens', 'exprUnary']) do Top:= Top.Parent;
    var Txt: string:= NodeStr(Top);
    Result:= not TRegEx.IsMatch(Txt, '[<>=]|\b(?:Boolean|Assigned|Odd|True|False|is|in)\b', [roIgnoreCase]) and TRegEx.IsMatch(Txt, '\b(?:shl|shr)\b|\$[0-9a-f]|(?:\bxor\b.*?){3}', [roIgnoreCase, roSingleLine]);
  end;

  { boolean-expression-complexity (2.8): True for a flat list, one operator (all `and`, or all `or`) over operands of one shape:
    comparisons with one operator (A.X = B.X) and (A.Y = B.Y) ..., or calls of one routine. Such a list reads line by line;
    a name for a part of it says nothing new. }
  function IsFlatBoolList(const N: TTSNode): Boolean;
  var
    OpKind, Shape: string;

    function OperandShape(const AOperand: TTSNode): string;
    var X: TTSNode;
    begin
      X:= AOperand;
      while (not X.IsNull) and (X.NodeType = 'exprParens') and (X.NamedChildCount = 1) do X:= X.NamedChild(0);
      if X.IsNull then Exit('');
      Result:= X.NodeType;
      if Result = 'exprBinary' then Result:= Result + ':' + LowerCase(Trim(NodeStr(X.ChildByField('operator'))))
      else if Result = 'exprCall' then Result:= Result + ':' + LowerCase(Trim(NodeStr(X.ChildByField('entity'))));
    end;

    function Flat(const ANode: TTSNode): Boolean;
    var Op: TTSNode;
    begin
      if ANode.NodeType = 'exprBinary' then
      begin
        Op:= ANode.ChildByField('operator');
        if (not Op.IsNull) and (Op.NodeType = OpKind) then
          Exit(Flat(ANode.ChildByField('lhs')) and Flat(ANode.ChildByField('rhs')));
      end;
      if CountBoolOps(ANode) > 0 then Exit(False);
      if Shape = '' then Shape:= OperandShape(ANode);
      Result:= OperandShape(ANode) = Shape;
    end;

  begin
    Shape := '';
    OpKind:= N.ChildByField('operator').NodeType;
    Result:= (OpKind <> 'kXor') and Flat(N);
  end;

  { duplicate-exception-handler: within one try's except clause, flag a second
    'on <Class>' for a class already handled. Recurses but stops at a nested
    'try' (its handlers are its own). ASeen is a case-insensitive TStringList. }
  procedure FlagDupHandlers(const N: TTSNode; const ASeen: TStringList; const ATop: Boolean);
  var I: Integer; Cls: string;
  begin
    if N.IsNull then Exit;
    if (not ATop) and (N.NodeType = 'try') then Exit;
    if N.NodeType = 'exceptionHandler' then
    begin
      Cls:= HandlerClassText(N);
      if Cls <> '' then
      begin
        if ASeen.IndexOf(Cls) >= 0 then
          EmitAt(N, 'duplicate-exception-handler',
            Format('Duplicate exception handler for "%s" -- an earlier ''on'' already handles it; this branch is unreachable', [Cls]))
        else
          ASeen.Add(Cls);
      end;
    end;
    for I:= 0 to N.ChildCount - 1 do FlagDupHandlers(N.Child(I), ASeen, False);
  end;

  { v0.73: count identifier descendants of a declProp whose text equals the
    property name -- EXCLUDING the name node itself (ANameStart) and the property's
    type subtree (AType). A non-zero count means an accessor (read/write) names the
    property itself -> infinite recursion. Backs property-references-itself.
    2.8 PREC28-B: `read FACL.Start` names a field of FACL that is spelled like the property, so only the first name of a
    dotted accessor counts. }
  function IdentSelfRefCount(const N: TTSNode; const AName: string;
    ANameStart: Integer; const AType: TTSNode): Integer;
  var I: Integer;

    function AfterDot(const AIdent: TTSNode): Boolean;
    begin
      var P: Integer:= Integer(AIdent.StartByte) - 1;
      while (P >= 0) and (Src[P] in [9, 10, 13, 32]) do Dec(P);
      Result:= (P >= 0) and (Src[P] = Ord('.'));
    end;

  begin
    Result:= 0;
    if N.IsNull then Exit;
    if (not AType.IsNull) and (Integer(N.StartByte) = Integer(AType.StartByte))
       and (Integer(N.EndByte) = Integer(AType.EndByte)) then Exit; { skip the type }
    if (N.NodeType = 'identifier') and (Integer(N.StartByte) <> ANameStart)
       and SameText(Trim(NodeStr(N)), AName) and not AfterDot(N) then Inc(Result);
    for I:= 0 to N.ChildCount - 1 do
      Inc(Result, IdentSelfRefCount(N.Child(I), AName, ANameStart, AType));
  end;

  { v0.75 #10: True if AName (a variable/field name) looks security-sensitive --
    a substring match on a focused, low-FP set. Backs weak-random-for-security. }
  function IsSecurityName(const AName: string): Boolean;
  var L: string;
  begin
    L:= LowerCase(AName);
    Result:= (L.Contains('password')) or (L.Contains('passphrase')) or (L.Contains('secret'))
          or (L.Contains('token')) or (L.Contains('apikey')) or (L.Contains('privatekey'))
          or (L.Contains('salt')) or (L.Contains('nonce')) or (L.Contains('sessionid'))
          or (L.Contains('cryptokey')) or (L.Contains('securitykey'));
  end;

  { v0.75 #10: True if N's subtree calls System.Random / RandomRange. }
  function SubtreeCallsRandom(const N: TTSNode): Boolean;
  var I: Integer; Ent: TTSNode;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'identifier')
         and (SameText(Trim(NodeStr(Ent)), 'Random') or SameText(Trim(NodeStr(Ent)), 'RandomRange')) then
        Exit(True);
    end;
    for I:= 0 to N.ChildCount - 1 do
      if SubtreeCallsRandom(N.Child(I)) then Exit(True);
  end;

  { v0.79 #14 loop-control-flag helper: recursively collect every identifier
    name (lower-cased) referenced anywhere inside AExpr into AAcc. Used to
    pull the candidate flag names out of a while/repeat CONDITION subtree
    (handles wrappers like 'exprUnary not X' or 'exprBinary X = True'). }
  procedure LcfCollectIdents(const AExpr: TTSNode; AAcc: TList<string>);
  var K: Integer;
  begin
    if AExpr.IsNull then Exit;
    if AExpr.NodeType = 'identifier' then
    begin
      AAcc.Add(LowerCase(Trim(NodeStr(AExpr))));
      Exit;
    end;
    for K:= 0 to AExpr.ChildCount - 1 do
      LcfCollectIdents(AExpr.Child(K), AAcc);
  end;

  { v0.79 #14 loop-control-flag helper: True if ABody's subtree contains an
    'assignment' whose lhs is the bare identifier AFlagLower and whose rhs is
    a BARE True/False literal token ('kTrue'/'kFalse', not a computed boolean
    expression). This is the sentinel-flag-assignment signal. }
  function LcfBodyAssignsFlag(const ABody: TTSNode; const AFlagLower: string): Boolean;
  var K: Integer; Lhs, Rhs: TTSNode;
  begin
    Result:= False;
    if ABody.IsNull then Exit;
    if ABody.NodeType = 'assignment' then
    begin
      Lhs:= ABody.ChildByField('lhs');
      Rhs:= ABody.ChildByField('rhs');
      if (not Lhs.IsNull) and (not Rhs.IsNull) and (Lhs.NodeType = 'identifier')  // dl:ok boolean-expression-complexity@8e6c -- REVIEWED 2026-11-21 SLZ-S04: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
         and SameText(Trim(NodeStr(Lhs)), AFlagLower)
         and ((Rhs.NodeType = 'kTrue') or (Rhs.NodeType = 'kFalse')) then
        Exit(True);
    end;
    for K:= 0 to ABody.ChildCount - 1 do
      if LcfBodyAssignsFlag(ABody.Child(K), AFlagLower) then Exit(True);
  end;

  { loop-control-flag, 1.67 FP-F1 (MEASURE-ON fixpoint-repeat-flag, 10 FP + 2 at re-measure): True when a TOP-LEVEL
    statement of the loop body ABody -- not inside an if, a case or a nested loop -- assigns a bare True/False to
    AFlagLower: the body resets the flag every round and a later arm sets it again ("go round once more", a
    fixpoint), which a Break cannot express. }
  function LcfResetsAtTop(const ABody: TTSNode; const AFlagLower: string): Boolean;
  var
    K: Integer;
    C: TTSNode;
  begin
    Result:= False;
    if ABody.IsNull then Exit;
    if ABody.NodeType = 'assignment' then Exit(LcfBodyAssignsFlag(ABody, AFlagLower));
    if not MatchStr(ABody.NodeType, ['block', 'statements', 'statementsTr', 'statement']) then Exit;
    for K:= 0 to ABody.NamedChildCount - 1 do
    begin
      C:= ABody.NamedChild(K);
      if (C.NodeType = 'assignment') and LcfBodyAssignsFlag(C, AFlagLower) then Exit(True);
      if MatchStr(C.NodeType, ['statements', 'statementsTr', 'statement']) and LcfResetsAtTop(C, AFlagLower) then
        Exit(True);
    end;
  end;

  { loop-control-flag: True when ABody assigns a bare True/False to AFlagLower in a way a Break could replace.
    1.67 FP-F1 (re-measure flag-exits-outer-loop-and-read-after, 2 NOISE + 1 FP): an assignment inside a nested
    loop (or nested anonymous routine) does not count -- a Break there leaves only the inner loop.
    2.5 FPFIX26-A (retry loop, ORM3 InspFldrThreads / BASICSF / TakeJob): Inside a
    try two assignments do NOT count: one that is a DIRECT statement of the protected part (the "the guarded call
    succeeded this round" marker after the risky calls) and a False one in the handler -- together the retry
    idiom, where the handler decides whether to go round again. An assignment nested in an if / case of the
    protected part, or a True one in the handler, still counts (a search wrapped in a try: HistMemu). }
  function LcfSetOutsideTry(const ABody: TTSNode; const AFlagLower: string): Boolean;  // dl:ok too-many-exit-points@8eda -- REVIEWED 2026-12-23 FPFIX26-A: a recursive tree walk; each Exit is a guard clause of one node kind

    function HandlerSetsTrue(const N: TTSNode): Boolean;
    var
      K  : Integer;
      Rhs: TTSNode;
    begin
      Result:= False;
      if N.IsNull or MatchStr(N.NodeType, ['while', 'repeat', 'for', 'foreach', 'defProc', 'lambda']) then Exit;
      if N.NodeType = 'assignment' then
      begin
        if not LcfBodyAssignsFlag(N, AFlagLower) then Exit;
        Rhs:= N.ChildByField('rhs');
        Exit(Rhs.IsNull or (Rhs.NodeType <> 'kFalse'));
      end;
      for K:= 0 to N.ChildCount - 1 do
        if HandlerSetsTrue(N.Child(K)) then Exit(True);
    end;

    { A protected-part child: a direct assignment is the retry marker (does not count); anything else is
      searched as usual. 'statements' wrappers are walked statement by statement. }
    function ProtectedSets(const N: TTSNode): Boolean;
    var
      K: Integer;
      S: TTSNode;
    begin
      Result:= False;
      if N.IsNull then Exit;
      if MatchStr(N.NodeType, ['statements', 'statementsTr']) then
      begin
        for K:= 0 to N.ChildCount - 1 do
          if ProtectedSets(N.Child(K)) then Exit(True);
        Exit;
      end;
      S:= N;
      while (S.NodeType = 'statement') and (S.NamedChildCount = 1) do S:= S.NamedChild(0);
      if S.NodeType <> 'assignment' then Result:= LcfSetOutsideTry(S, AFlagLower);
    end;

  var
    K        : Integer;
    C        : TTSNode;
    InHandler: Boolean;
  begin
    Result:= False;
    if ABody.IsNull then Exit;
    if ABody.NodeType = 'assignment' then Exit(LcfBodyAssignsFlag(ABody, AFlagLower));
    if MatchStr(ABody.NodeType, ['while', 'repeat', 'for', 'foreach', 'defProc', 'lambda']) then Exit;
    if ABody.NodeType = 'try' then
    begin
      InHandler:= False;
      for K:= 0 to ABody.ChildCount - 1 do
      begin
        C:= ABody.Child(K);
        if MatchStr(C.NodeType, ['kExcept', 'kFinally']) then InHandler:= True
        else if InHandler then
        begin
          if HandlerSetsTrue(C) then Exit(True);
        end
        else if ProtectedSets(C) then Exit(True);
      end;
      Exit;
    end;
    for K:= 0 to ABody.ChildCount - 1 do
      if LcfSetOutsideTry(ABody.Child(K), AFlagLower) then Exit(True);
  end;
  { loop-control-flag, 1.67 FP-F1 (MEASURE-ON search-flag-read-after-loop): True when AFlagLower is named again
    after the loop ALoop inside the routine that holds it -- the flag carries the loop's answer onward, so a
    Break would not remove it. }
  function LcfNamedAfter(const ALoop: TTSNode; const AFlagLower: string): Boolean;

    function Scan(const X: TTSNode): Boolean;
    var
      K: Integer;
    begin
      if X.EndByte <= ALoop.EndByte then Exit(False);
      if (X.NodeType = 'identifier') and (X.StartByte >= ALoop.EndByte) then
        Exit(SameText(Trim(NodeStr(X)), AFlagLower));
      for K:= 0 to X.NamedChildCount - 1 do
        if Scan(X.NamedChild(K)) then Exit(True);
      Result:= False;
    end;

  var
    Up: TTSNode;
  begin
    Up:= ALoop;
    while (not Up.Parent.IsNull) and (Up.NodeType <> 'defProc') do Up:= Up.Parent;
    Result:= Scan(Up);
  end;

  { v0.76 #2: True if a node type is a top-level statement (an item that can be a
    direct sibling in a begin..end / try block). Used to detect two statements on
    one source line. Deliberately excludes expression/keyword nodes. }
  function IsStatementNodeType(const ANt: string): Boolean;
  begin
    Result:=
      (ANt = 'statement') or (ANt = 'assignment') or (ANt = 'exprCall') or
      (ANt = 'if') or (ANt = 'ifElse') or (ANt = 'while') or (ANt = 'repeat') or
      (ANt = 'for') or (ANt = 'forIn') or (ANt = 'case') or (ANt = 'with') or
      (ANt = 'try') or (ANt = 'raise') or (ANt = 'inherited') or (ANt = 'goto');
  end;

  { True if a STATEMENT SEPARATOR stands between two sibling statement nodes --
    i.e. the pair really is 'a := 1; b := 2;' packing and not an artefact.

    WHY multiple-statements-per-line NEEDS THIS. IsStatementNodeType accepts
    'exprCall', and a typecast like PChar(X) is an exprCall too. Inside a call
    whose argument list is split across lines, the parse can hand back arguments
    as DIRECT NAMED CHILDREN of the enclosing block, which then look exactly
    like siblings that share a row. Measured on DataCopy's
    Test.UsageWiring.pas:258 (reported as 257, see the lone-CR note): the
    "second statement" was `PChar(LCmd)`, the second argument of a wrapped
    CreateProcess call, and the rule fired inside an argument list.

    The discriminator is what SEPARATES them in the source: real packing is
    separated by a semicolon, an argument list by a comma. Both node
    conventions are handled -- the separator may sit between the two nodes, or
    the previous statement may already include its own terminator -- because
    which one applies is a grammar detail this rule should not depend on.
    A semicolon in a string or a comment between the two is none: the arguments of
    `D.Add(N, if D.TryGetValue(N, O) then O + ';' + Trim(L) else Trim(L))` are no statements.

    Two hypotheses were tested and refuted before this one (argument commas
    counted as separators; angle brackets confusing the scan), and a synthetic
    fixture built from a paraphrase stayed silent while the verbatim code fired.
    The reproducer that finally isolated it was produced by delta-debugging the
    real routine down, not by writing a fixture from the description. }
  function SeparatedByStatementTerminator(const APrev, ACur: TTSNode): Boolean;
  var
    K, GapFrom, GapTo: Integer;
    PrevText         : string ;
  begin
    Result:= False;
    if APrev.IsNull or ACur.IsNull then Exit;

    GapFrom:= Integer(APrev.EndByte);
    GapTo  := Integer(ACur.StartByte);
    if (GapFrom >= 0) and (GapTo <= Length(Src)) and (GapTo > GapFrom) then
    begin
      { the byte that ends the string or the comment the scan is in; #0 = in the code }
      var Closer: AnsiChar:= #0;
      for K:= GapFrom to GapTo - 1 do
      begin
        var Ch: AnsiChar:= AnsiChar(Src[K]);
        var Behind: AnsiChar:= if K + 1 < GapTo then AnsiChar(Src[K + 1]) else AnsiChar(#0);
        if Closer <> #0 then
        begin
          if (Ch = Closer) and ((Closer <> '*') or (Behind = ')')) then Closer:= #0;
        end
        else if Ch = ';' then Exit(True)
        else if Ch = #39 then Closer:= #39
        else if Ch = '{' then Closer:= '}'
        else if (Ch = '(') and (Behind = '*') then Closer:= '*'
        else if (Ch = '/') and (Behind = '/') then Closer:= #10;
      end;
    end;

    { The other convention: the statement node carries its own terminator, so
      the gap holds nothing but whitespace. }
    PrevText:= TrimRight(NodeStr(APrev));
    Result  := (PrevText <> '') and (PrevText[Length(PrevText)] = ';');
  end;

  { v0.76 #10: True if the callee text of an exprCall is a file read/write API
    (a temp path handed to one of these lands data in a predictable location). }
  function IsFileApiCallee(const AText: string): Boolean;
  var L: string;
  begin
    L:= LowerCase(AText);
    Result:= (L.Contains('savetofile')) or (L.Contains('loadfromfile'))
          or (L.Contains('writealltext')) or (L.Contains('writeallbytes'))
          or (L.Contains('readalltext')) or (L.Contains('readallbytes'))
          or (L.Contains('filecreate')) or (L.Contains('assignfile'))
          or (L.Contains('tfilestream'));
  end;

  { v0.81 #9: True for LoadFromFile / SaveToFile, the methods of TStrings whose overload without a TEncoding reads and writes the
    ANSI code page of the machine. The overload with one is told apart by its arguments (ArgsHaveNoEncoding), another class by its
    receiver (ReceiverIsNonText). 152b DC: the whole last dotted segment is compared.
    2.10: ReadAllText and its siblings are no longer names of this rule. TFile's are UTF-8 without an encoding (1.67 FP-F1), as
    TStreamReader / TStreamWriter are, and on any other receiver they are a method of the project's own. }
  function IsDefaultEncodingApi(const AText: string): Boolean;
  begin
    var Name: string:= LowerCase(AText).Replace(' ', '').Replace(#9, '').Replace(#13, '').Replace(#10, '');
    Result:= MatchStr(Copy(Name, LastDelimiter('.', Name) + 1, MaxInt), ['savetofile', 'loadfromfile']);
  end;

  { 2.9 GUARDS28: AName is a bare LoadFromFile / SaveToFile in a method of a string list that has no method of that name of its
    own, nor has a class between it and TStrings: the call runs the one of TStrings, as Self.LoadFromFile would. }
  function RunsMethodOfStrings(const AName: TTSNode): Boolean;

    function DeclaredBelowStrings(const AIndex: ISymbolStore; const AClass: string): Boolean;
    begin
      Result:= False;
      if AIndex = nil then Exit;
      for var Sym: TSymbol in AIndex.FindSymbolsByNameAnyCase(Trim(NodeStr(AName))) do
      begin
        var Owner: string:= if Sym.ParentId > 0 then AIndex.GetSymbolById(Sym.ParentId).Name else '';
        if (Owner = '') or MatchText(Owner, ['TStrings', 'TStringList']) then Continue;
        if SameText(Owner, AClass) or (Reader.Descends(AClass, Owner) = tdYes) then Exit(True);
      end;
    end;

  begin
    Result:= False;
    if Reader = nil then Exit;
    var Routine: TTSNode:= AName;
    while not Routine.IsNull and (Routine.NodeType <> 'defProc') do Routine:= Routine.Parent;
    if Routine.IsNull then Exit;
    var Full: string:= Trim(NodeStr(Routine.ChildByField('header').ChildByField('name')));
    var Dot: Integer:= LastDelimiter('.', Full);
    if Dot = 0 then Exit;
    var Cls: string:= Copy(Full, 1, Dot - 1);
    Result:= ((Reader.Descends(Cls, 'TStrings') = tdYes) or (Reader.Descends(Cls, 'TStringList') = tdYes))
      and not DeclaredBelowStrings(AStore, Cls) and not DeclaredBelowStrings(ALibStore, Cls);
  end;

  { 2.10: the type of the receiver as THIS text writes it: what the expression names itself, else the declaration of the variable,
    field or parameter in this file; '' when neither is known. The index may be older than the text, the text never is. }
  function WrittenTypeOf(const ARecv: TTSNode): string;
  begin
    Result:= NamedTypeOf(ARecv);
    if Result <> '' then Exit;
    var Name: TTSNode:= ARecv;
    if (Name.NodeType = 'exprDot') and SameText(Trim(NodeStr(Name.ChildByField('lhs'))), 'Self') then Name:= Name.ChildByField('rhs');
    if (Name.NodeType <> 'identifier') or not DeclTypes.TryGetValue(LowerCase(Trim(NodeStr(Name))), Result) then Result:= '';
  end;

  { 2.10: a receiver of unknown type that has the name of a picture property of the VCL: Image1.Picture, Button1.Glyph. }
  function IsNamedAsPicture(const ARecv: TTSNode): Boolean;
  begin
    var Name: TTSNode:= if ARecv.NodeType = 'exprDot' then ARecv.ChildByField('rhs') else ARecv;
    Result:= MatchText(Trim(NodeStr(Name)), ['Picture', 'Glyph', 'Bitmap', 'Icon']);
  end;

  { 2.18: the class whose method the call runs, when that class stands in the library: FViewer.Document.SaveToFile runs the one of
    TdxPDFDocument. The index has that answer beside the call; '' when it has none. }
  function ClassOfLibraryMethod(const AEnt: TTSNode): string;
  begin
    Result:= '';
    var Name: TTSNode:= AEnt.ChildByField('rhs');
    if (AStore = nil) or Name.IsNull then Exit;
    var Line: Integer:= Integer(Name.StartPoint.Row) + 1;
    for var R: TReference in AStore.FindRefsNamingInFiles([AFileId], [LowerCase(Trim(NodeStr(Name)))]) do
    begin
      if (R.StartLine <> Line) or (R.StartCol <> TAstParseCache.CharCol(AFile, Name.StartPoint)) then Continue;
      var Parts: TArray<string>:= R.ExternalTarget.Split(['.']);
      if Length(Parts) > 1 then Exit(Parts[High(Parts) - 1]);
    end;
  end;

  { default-encoding-io: the receiver's STATIC type from the index, when it settles the question. tdYes
    (descends from TStrings) = text, so the call is reported even when the type's name lacks "string"; tdNo = a binary loader (TPicture,
    TMemoryStream), not reported. Any other outcome goes by the name: a written type without "string" in it moves bytes (TdxPDFViewer),
    an unknown one is reported. Known blind spot: a descendant of TStringList that is not in the index and lacks "string". }
  function ReceiverIsNonText(const AEnt: TTSNode): Boolean;
  var Recv: TTSNode; Leaf: string;
  begin
    { 2.8: a bare LoadFromFile / SaveToFile calls the enclosing class's own method; the I/O is inside that method. }
    if (not AEnt.IsNull) and (AEnt.NodeType = 'identifier') and MatchText(Trim(NodeStr(AEnt)), ['LoadFromFile', 'SaveToFile']) then Exit(not RunsMethodOfStrings(AEnt));
    { 2.8: a cast names the type: TPicture(Dest).LoadFromFile(..) }
    if (not AEnt.IsNull) and (AEnt.NodeType = 'exprDot') and (AEnt.ChildByField('lhs').NodeType = 'exprCall')
      and MatchText(Trim(NodeStr(AEnt.ChildByField('lhs').ChildByField('entity'))), ['TPicture', 'TGraphic', 'TBitmap', 'TIcon', 'TMetafile']) then Exit(True);
    Result:= False;
    if AEnt.IsNull or (AEnt.NodeType <> 'exprDot') then Exit;
    Recv:= AEnt.ChildByField('lhs');
    if Recv.IsNull then Exit;
    Leaf:= WrittenTypeOf(Recv);
    Result:= if Leaf <> '' then not Leaf.Contains('string') else IsNamedAsPicture(Recv);
    if Reader = nil then Exit;
    Leaf:= if Leaf = SEVERAL_TYPES then '' else Copy(Leaf, LastDelimiter('.', Leaf) + 1, MaxInt);
    if (Leaf = '') and not Reader.TypeLeafOf(Recv, Leaf) then Leaf:= ClassOfLibraryMethod(AEnt);
    if Leaf = '' then Exit;
    case Reader.Descends(Leaf, 'TStrings') of
      tdYes: Result:= False;
      tdNo : Result:= True;
    else
      { 2.11: the index names the type of Module.Settings, but not all of its ancestors: the name decides, as for a written type }
      if Leaf <> '' then Result:= not ContainsText(Leaf, 'string');
    end;
  end;

  { v0.81 #9: True if none of an exprCall's arguments mentions TEncoding --
    i.e. the call used the default-encoding overload rather than passing an
    explicit TEncoding (TEncoding.UTF8, TEncoding.ANSI, a custom TEncoding
    variable, etc). Text-based rather than arity-based (compare against a
    per-API expected arg count) because the match set spans APIs with
    different signatures (1-arg SaveToFile vs 2-arg WriteAllText) and this
    single check covers all of them uniformly: any argument whose source
    text contains "TEncoding" counts as an explicit encoding, regardless of
    which positional slot it occupies. literalString argument nodes are
    skipped, so a filename literal that merely contains the text "TEncoding"
    is not mistaken for a real encoding argument. }
  function ArgsHaveNoEncoding(const AArgs: TTSNode): Boolean;
  var I: Integer; Arg: TTSNode;
  begin
    Result:= True;
    if AArgs.IsNull then Exit;
    for I:= 0 to AArgs.NamedChildCount - 1 do
    begin
      Arg:= AArgs.NamedChild(I);
      { v0.81 review Minor: a string literal can never itself be a TEncoding
        expression -- skip it so a filename literal that merely contains the
        text "TEncoding" (e.g. 'TEncoding_dump.txt') cannot falsely suppress
        the finding. }
      if Arg.NodeType = 'literalString' then Continue;
      if Pos('tencoding', LowerCase(NodeStr(Arg))) > 0 then  // dl:ok pos-for-contains@bfb9 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        Exit(False);
    end;
  end;

  { default-encoding-io, 1.67 FP-F1 (re-measure, own-helper-named-loadfromfile): True when the receiver of
    LoadFromFile / SaveToFile is a TYPE name -- `TConfigIO.LoadFromFile(P)` is a class method of that type, never
    TStrings' instance method. Read as a type: an identifier spelled T + capital that is not a field, var or
    parameter declared in this file (DeclTypes). }
  function ReceiverIsTypeName(const AEnt: TTSNode): Boolean;
  var
    Recv: TTSNode;
    Nm  : string;
  begin
    Result:= False;
    if AEnt.IsNull or (AEnt.NodeType <> 'exprDot') then Exit;
    Recv:= AEnt.ChildByField('lhs');
    if Recv.IsNull or (Recv.NodeType <> 'identifier') then Exit;
    Nm:= Trim(NodeStr(Recv));
    Result:= (Length(Nm) > 1) and (Nm[1] = 'T') and CharInSet(Nm[2], ['A'..'Z'])
      and not DeclTypes.ContainsKey(LowerCase(Nm));
  end;

  { default-encoding-io, 1.67 FP-F1 (MEASURE-ON explicit-encoding-via-call, 6 FP): True when LoadFromFile /
    SaveToFile has a 2nd argument -- the encoding slot of TStrings' overload, filled by a call or a variable
    (ArgsHaveNoEncoding sees only the text "TEncoding"). }
  function EncodingSlotFilled(const AText: string; const AArgs: TTSNode): Boolean;
  var
    I, Cnt: Integer;
  begin
    Result:= False;
    if AArgs.IsNull or not (EndsText('savetofile', AText) or EndsText('loadfromfile', AText)) then Exit;
    Cnt:= 0;
    for I:= 0 to AArgs.NamedChildCount - 1 do
      if AArgs.NamedChild(I).NodeType <> 'comment' then Inc(Cnt);
    Result:= Cnt >= 2;
  end;
  { v0.76 #10: True if a literalString's raw text is a hardcoded temp path. }
  function IsTempPathText(const AText: string): Boolean;
  var L: string;
  begin
    L:= LowerCase(AText);
    Result:= (L.Contains('\temp\')) or (L.Contains('c:\temp'))  // dl:ok hardcoded-absolute-path@9555 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          or (L.Contains('/tmp/')) or (L.Contains('\windows\temp'))
          or (L.Contains('\winnt\temp'));
  end;

  { v0.76 #10: emit insecure-temp-file at the first hardcoded-temp-path string
    literal in a subtree (one per call site is enough). }
  procedure EmitTempPathLiteral(const N: TTSNode);
  var I: Integer;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'literalString') and IsTempPathText(NodeStr(N)) then
    begin
      EmitAt(N, 'insecure-temp-file',
        'Hardcoded temp path in a file API -- predictable, world-readable location prone to races/symlink attacks. Use TPath.GetTempFileName / a per-user secured directory.');
      Exit;
    end;
    for I:= 0 to N.ChildCount - 1 do EmitTempPathLiteral(N.Child(I));
  end;

  { v0.79 #14 (message-chain, Fowler "Hide Delegate"): True if AParent is a node
    that continues the SAME dotted chain as a child 'exprDot' sitting in its
    lhs/entity spine -- i.e. AChild is not the outermost link. Two shapes chain:
      - AParent is 'exprDot' and AChild is AParent's 'lhs' (a.B.C -- C's lhs is
        the exprDot for a.B);
      - AParent is 'exprCall' and AChild is AParent's 'entity' (a.B() -- the
        exprCall wraps the exprDot as a qualified call, still mid-chain), AND
        that exprCall is itself further dotted (checked by the caller walking
        one level up: an exprCall is only "mid-chain" when ITS parent continues
        the chain too -- handled by IsChainLink being called on the exprCall's
        parent from CountChainHops, not here). }
  function IsChainLink(const AParent, AChild: TTSNode): Boolean;
  begin
    Result:= False;
    if AParent.IsNull or AChild.IsNull then Exit;
    if AParent.NodeType = 'exprDot' then
      Result:= Integer(AParent.ChildByField('lhs').StartByte) = Integer(AChild.StartByte)
    else if AParent.NodeType = 'exprCall' then
      Result:= Integer(AParent.ChildByField('entity').StartByte) = Integer(AChild.StartByte);
  end;

  { v0.79 #14: count the dotted hops of a member-access chain rooted at
    ATop (an 'exprDot'), walking DOWN the lhs spine and drilling through an
    intermediate 'exprCall' via its 'entity' field so 'a.b().c().d' counts the
    same as 'a.b.c.d'. Each 'exprDot' visited contributes one hop (its 'rhs'
    member). 'a.b.c.d.e' = 4 hops (b,c,d,e off a). }
  function CountChainHops(const ATop: TTSNode): Integer;
  var
    Cur, Nxt, Hop: TTSNode;
    HopLeaf, RecvLeaf: string;
  begin
    Result:= 0;
    Cur:= ATop;
    while (not Cur.IsNull) and (Cur.NodeType = 'exprDot') do
    begin
      Nxt:= Cur.ChildByField('lhs');
      { index fact: a hop whose result has the type of its receiver (a fluent call, a string helper) is not a Demeter hop }
      Hop:= Cur;
      if (not Cur.Parent.IsNull) and (Cur.Parent.NodeType = 'exprCall') and IsChainLink(Cur.Parent, Cur) then Hop:= Cur.Parent;
      if (Reader <> nil) and Reader.TypeLeafOf(Hop, HopLeaf) and Reader.TypeLeafOf(Nxt, RecvLeaf)
         and SameText(HopLeaf, RecvLeaf) then
        { same type: not counted }
      { 2.5 FPFIX26-A: a VCL graphics sub-object property (Picture / Bitmap / Graphic / Canvas / Pen / Brush /
        Font) is part of the drawing surface, not a delegate to hide -- `imgPDF.Picture.Bitmap.Canvas.Pen.Color`
        (ORM3 ControlPlan2) has one Demeter hop, not five. Plain property hops only, never a call. }
      else if (Hop.NodeType = 'exprDot')
              and MatchText(Trim(NodeStr(Cur.ChildByField('rhs'))), ['Picture', 'Bitmap', 'Graphic', 'Canvas', 'Pen', 'Brush', 'Font']) then
        { graphics navigation: not counted }
      else
        Inc(Result);
      Cur:= Nxt;
      while (not Cur.IsNull) and (Cur.NodeType = 'exprCall') do
        Cur:= Cur.ChildByField('entity');
    end;
  end;

  { v0.79 #14: True when N (an 'exprDot') is the OUTERMOST link of its chain --
    its parent does not continue the same chain (see IsChainLink). Only the
    outermost link is flagged, so a 6-hop chain emits exactly one finding. }
  function IsTopOfChain(const N: TTSNode): Boolean;
  begin
    Result:= (not N.Parent.IsNull) and (not IsChainLink(N.Parent, N));
  end;

  { v0.75 #5: drill through 'statement'/'statements' wrappers to the innermost
    first named child (the actual assignment/call); N unchanged if not a wrapper. }
  function UnwrapStmt(const N: TTSNode): TTSNode;
  begin
    Result:= N;
    while (not Result.IsNull) and ((Result.NodeType = 'statement') or (Result.NodeType = 'statements'))
          and (Result.NamedChildCount >= 1) do
      Result:= Result.NamedChild(0);
  end;

  { 2.7: the constructors every exception class has; EMSAPI.CreateGroup(..) is an ordinary method. }
  const
    EXCEPTION_CTORS: array[0..7] of string = ('Create', 'CreateFmt', 'CreateRes', 'CreateResFmt', 'CreateHelp', 'CreateFmtHelp', 'CreateResHelp', 'CreateResFmtHelp');

  { 2.7: the text identical-then-else compares for one branch: a begin..end around a single statement and the
    closing ';' say nothing about what the branch does. A comment in the block is a second child and keeps the
    begin..end, so `begin Work; end` with a remark stays different from a bare `Work`. }
  function BranchText(const N: TTSNode): string;
  begin
    var Inner: TTSNode:= N;
    if N.NodeType = 'block' then
    begin
      var Parts: Integer:= 0;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do
        if not N.NamedChild(I).NodeType.StartsWith('k') then
        begin
          Inc(Parts);
          Inner:= N.NamedChild(I);
        end;
      if Parts <> 1 then Inner:= N;
    end;
    Result:= NormaliseText(NodeStr(Inner)).TrimRight([';', ' ']);
  end;

  { v0.75 #5: True if N is an assignment whose rhs is a constructor call --
    'TFoo.Create(...)' (exprCall whose entity is an exprDot '.Create') OR the
    paren-less 'TFoo.Create' (a bare exprDot '.Create'). }
  function IsConstructorAssignment(const N: TTSNode): Boolean;
  var Rhs, Dot, Dr: TTSNode;
  begin
    Result:= False;
    if N.IsNull or (N.NodeType <> 'assignment') then Exit;
    Rhs:= N.ChildByField('rhs');
    if Rhs.IsNull then Exit;
    Dot:= if Rhs.NodeType = 'exprCall' then Rhs.ChildByField('entity') else Rhs;
    if Dot.IsNull or (Dot.NodeType <> 'exprDot') then Exit;
    Dr:= Dot.ChildByField('rhs');
    Result:= (not Dr.IsNull) and (Dr.NodeType = 'identifier') and SameText(Trim(NodeStr(Dr)), 'Create');
  end;

  { True if N is 'ALhsNorm.Free', 'ALhsNorm.Destroy', or
    'FreeAndNil(ALhsNorm)' -- the three shapes create-inside-try accepts as
    "the finally frees the constructed variable". ALhsNorm is a NORMALISED
    SOURCE-TEXT comparison (LowerCase + NormaliseText, the same technique
    identical-then-else already uses above), not an identifier-node-type
    check -- Fix 4 (2026-08-11 final review) widened this from bare
    identifiers only ('X.Free') to ANY lhs shape the constructor assignment
    can have, so an indexed target ('FList[0].Free') or a multi-level one
    ('A.B.C.Free') is now compared too, as long as the finally frees the
    exact same source text. }
  function IsFreeOf(const N: TTSNode; const ALhsNorm: string; AAcceptDestroy: Boolean = True): Boolean;
  var Lhs, Rhs, Ent, Args, A0: TTSNode;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'exprDot' then
    begin
      Lhs:= N.ChildByField('lhs');
      Rhs:= N.ChildByField('rhs');
      Result:= (not Lhs.IsNull) and (not Rhs.IsNull)  // dl:ok boolean-expression-complexity@9e76 -- REVIEWED 2026-11-21 SLZ-S04: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        and (Rhs.NodeType = 'identifier')
        and SameText(LowerCase(NormaliseText(NodeStr(Lhs))), ALhsNorm)
        and (SameText(Trim(NodeStr(Rhs)), 'Free') or (AAcceptDestroy and SameText(Trim(NodeStr(Rhs)), 'Destroy')));
    end
    else if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and SameText(Trim(NodeStr(Ent)), 'FreeAndNil') then
      begin
        Args:= N.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount >= 1) then
        begin
          A0:= Args.NamedChild(0);
          Result:= SameText(LowerCase(NormaliseText(NodeStr(A0))), ALhsNorm);
        end;
      end;
    end;
  end;

  { True if ASubtree (the finally block's body) contains, anywhere, a call
    that frees ALhsNorm ('X.Free' / 'X.Destroy' / 'FreeAndNil(X)', X being any
    lhs shape -- see IsFreeOf). Full subtree scan -- the freeing call is not
    required to be the first or only statement. }
  function SubtreeFreesVar(const ASubtree: TTSNode; const ALhsNorm: string; AAcceptDestroy: Boolean = True): Boolean;
  var I: Integer;
  begin
    Result:= False;
    if ASubtree.IsNull then Exit;
    if IsFreeOf(ASubtree, ALhsNorm, AAcceptDestroy) then Exit(True);
    for I:= 0 to ASubtree.ChildCount - 1 do
      if SubtreeFreesVar(ASubtree.Child(I), ALhsNorm, AAcceptDestroy) then Exit(True);
  end;

  { create-inside-try's own narrowing check (see the rule site below): True
    when ATryNode's OWN 'finally' block references ALhsNorm via Free /
    Destroy / FreeAndNil -- i.e. the exact hazard the rule's message
    describes ("the finally frees an undefined reference") actually exists
    for this variable. A finally that frees a DIFFERENT, already-assigned
    variable does not create that hazard and returns False here. Locates the
    finally body by scanning ATryNode's direct children for the 'kFinally'
    keyword and taking the sibling right after it -- ChildByField('finally')
    is unusable here because the grammar reuses that field name for BOTH the
    'kFinally' keyword token and the body, so ChildByField returns the
    keyword (the first match), never the statements. }
  function TryFinallyFreesVar(const ATryNode: TTSNode; const ALhsNorm: string; AAcceptDestroy: Boolean = True): Boolean;
  var
    I, KFi: Integer;
    Body  : TTSNode;
  begin
    Result:= False;
    KFi:= -1;
    for I:= 0 to ATryNode.ChildCount - 1 do
      if ATryNode.Child(I).NodeType = 'kFinally' then begin KFi:= I;
      Break; end;
    if KFi < 0 then Exit;
    for I:= KFi + 1 to ATryNode.ChildCount - 1 do
    begin
      Body:= ATryNode.Child(I);
      if Body.NodeType = 'kEnd' then Break;
      if SubtreeFreesVar(Body, ALhsNorm, AAcceptDestroy) then Exit(True);
    end;
  end;

  { 2.1 TAILS21A: True when X is nil at the try: the NEAREST earlier statement that assigns it decides, so
    `X:= nil; ... X:= Y; try X:= TFoo.Create` is not exempt. With `X:= nil` first, a constructor that raises leaves
    X nil, and X.Free / FreeAndNil(X) in the finally is a no-op, not a touch of an undefined reference.
    2.9: also `var X: T:= nil`, and a nil set above an enclosing if / try / with / case. A loop ends the search: on
    its second pass X still holds the object the finally freed. }
  function NilAssignedBeforeTry(const ATryNode: TTSNode; const ALhsNorm: string): Boolean;

    { 1: AStmt sets X to nil, 0: it sets X to something else, -1: it does not assign X }
    function NilState(const AStmt: TTSNode): Integer;
    var
      Lhs, Rhs: TTSNode;
    begin
      Result:= -1;
      if AStmt.IsNull or (AStmt.NodeType <> 'assignment') then Exit;
      Lhs:= AStmt.ChildByField('lhs');
      Rhs:= AStmt.ChildByField('rhs');
      if Lhs.IsNull then Exit;
      if (Lhs.NodeType = 'varAssignDef') and (Lhs.NamedChildCount > 1) then Lhs:= Lhs.NamedChild(1);  { kVar, name, type }
      if SameText(LowerCase(NormaliseText(NodeStr(Lhs))), ALhsNorm) then
        Result:= Ord((not Rhs.IsNull) and SameText(Trim(NodeStr(Rhs)), 'nil'));
    end;

  var
    Cur, Up, Prev: TTSNode;
    State        : Integer;
  begin
    Result:= False;
    Cur:= ATryNode;
    Up := Cur.Parent;
    while (not Up.IsNull) and MatchStr(Up.NodeType, ['statement', 'statements', 'block', 'try', 'if', 'ifElse', 'with', 'case', 'caseCase']) do
    begin
      if MatchStr(Up.NodeType, ['statements', 'block', 'try']) then  { the lists: elsewhere a sibling is another branch }
      begin
        Prev:= Cur.PrevNamedSibling;
        while not Prev.IsNull do
        begin
          State:= NilState(UnwrapStmt(Prev));
          if State >= 0 then Exit(State = 1);
          Prev:= Prev.PrevNamedSibling;
        end;
      end;
      Cur:= Up;
      Up := Cur.Parent;
    end;
  end;

  { 2.9: True when the statement right before the try constructs ALhsNorm and ACtor receives that object: a constructor that
    raises inside the try leaves it in the variable, and the finally frees it (a decorator built around the object it replaces). }
  function ConstructedRightBefore(const ATryNode, ACtor: TTSNode; const ALhsNorm: string): Boolean;
  begin
    if not TRegEx.IsMatch(NodeStr(ACtor.ChildByField('rhs')), '\((?:[^;]*[^\w.;])?' + TRegEx.Escape(ALhsNorm) + '\b', [roIgnoreCase]) then Exit(False);
    var LTry: TTSNode:= ATryNode;
    if (not LTry.Parent.IsNull) and (LTry.Parent.NodeType = 'statement') then LTry:= LTry.Parent;
    var LPrev: TTSNode:= LTry.PrevNamedSibling;
    while (not LPrev.IsNull) and (LPrev.NodeType = 'comment') do LPrev:= LPrev.PrevNamedSibling;
    if LPrev.IsNull then Exit(False);
    var LStmt: TTSNode:= UnwrapStmt(LPrev);
    Result:= IsConstructorAssignment(LStmt) and (LowerCase(NormaliseText(NodeStr(LStmt.ChildByField('lhs')))) = ALhsNorm);
  end;

  { True when an anonymous method in the routine around ANode uses the local ALower. The compiler keeps such a local in
    an object of its own, and the fields of an object start as nil. }
  function CapturedByAnonymousMethod(const ANode: TTSNode; const ALower: string): Boolean;

    function UsesIn(const N: TTSNode; AInLambda: Boolean): Boolean;
    var
      I: Integer;
    begin
      Result:= AInLambda and (N.NodeType = 'identifier') and SameText(NodeStr(N), ALower)
        and not ((N.Parent.NodeType = 'exprDot') and (N.Parent.ChildByField('rhs') = N));
      I:= 0;
      while (not Result) and (I < N.NamedChildCount) do
      begin
        Result:= UsesIn(N.NamedChild(I), AInLambda or (N.NodeType = 'lambda'));
        Inc(I);
      end;
    end;

  var
    Cur, Routine: TTSNode;
  begin
    Cur:= ANode;
    Routine:= Default(TTSNode);
    while (not Cur.IsNull) and (Cur.NodeType <> 'lambda') do  { inside a method of its own the local is not captured by that method }
    begin
      if Cur.NodeType = 'defProc' then Routine:= Cur;
      Cur:= Cur.Parent;
    end;
    Result:= Cur.IsNull and (not Routine.IsNull) and UsesIn(Routine, False);
  end;

  { create-inside-try, 2.5 FPFIX26-A: True when ALower (a bare lower-case name) is declared as a local var,
    an inline var or a parameter of a routine (defProc / lambda) that encloses ANode. A bare target that
    is none of these is a field or a global -- zero-initialised, never an undefined reference (ORM3
    frmMathLineCompute, MyDimen) -- so the rule stays silent on it. }
  function DeclaredInEnclosingRoutine(const ANode: TTSNode; const ALower: string): Boolean;

    function Declares(const N: TTSNode): Boolean;
    var
      I    : Integer;
      K    : string ;
      TypeN: TTSNode;
      C    : TTSNode;
    begin
      Result:= False;
      if N.IsNull then Exit;
      K:= N.NodeType;
      if MatchStr(K, ['declVar', 'declArg', 'varDef', 'varAssignDef']) then
      begin
        TypeN:= N.ChildByField('type');
        for I:= 0 to N.NamedChildCount - 1 do
        begin
          C:= N.NamedChild(I);
          if (not TypeN.IsNull) and (C.StartByte >= TypeN.StartByte) then Break;
          if (C.NodeType = 'identifier') and SameText(Trim(NodeStr(C)), ALower) then Exit(True);
        end;
      end;
      for I:= 0 to N.NamedChildCount - 1 do
        if Declares(N.NamedChild(I)) then Exit(True);
    end;

  var
    Cur: TTSNode;
  begin
    Result:= False;
    Cur:= ANode.Parent;
    while not Cur.IsNull do
    begin
      if MatchStr(Cur.NodeType, ['defProc', 'lambda']) and Declares(Cur) then Exit(True);
      Cur:= Cur.Parent;
    end;
  end;

  { PASS 2: Walk looking for defProc (unused-parameter) and ifElse
    (identical-then-else). }
  procedure Visit(const N: TTSNode);  // dl:ok method-too-long@c1e4, deep-nesting@e3c6, cyclomatic-complexity@90b8, cognitive-complexity@0fc8 -- R4: now method-too-long 661, cyclomatic-complexity 269, cognitive-complexity 457, more branches of the same kind, the reason stands v162 FP-WITH2.2 (re-reviewed after the layout / string-argument exemptions were added; SLZ-S04 2026-11-21 original): measured 598 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); PREC28-B: re-read after the change; each new branch is one more documented exemption, the reasoning above still holds
  var
    I       : Integer;
    ThenNode: TTSNode;
    ElseNode: TTSNode;
    ThenTxt : string ;
    ElseTxt : string ;
  begin
    if N.IsNull then Exit;

    if N.NodeType = 'defProc' then
    begin
      if W[dcUnusedParameter] then CheckUnusedParams(N);
      if W[dcBooleanFlagParameter] then CheckBooleanFlagParam(N);
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      Exit;
    end;

    if W[dcIdenticalThenElse] and (N.NodeType = 'ifElse') then
    begin
      ThenNode:= N.ChildByField('then');
      ElseNode:= N.ChildByField('else');
      if (not ThenNode.IsNull) and (not ElseNode.IsNull) then
      begin
        ThenTxt:= BranchText(ThenNode);
        ElseTxt:= BranchText(ElseNode);
        if (ThenTxt <> '') and (ElseTxt <> '') and SamePascalText(ThenTxt, ElseTxt) then
          EmitAt(N, 'identical-then-else',
            'Both branches of this if-statement are identical');
      end;
    end;

    { redundant-parentheses: an exprParens is redundant (cosmetic) when its sole
      wrapped expression either is itself an exprParens -- '((X))' -- or is a
      lone atomic term (identifier / integer literal; NamedChildCount = 0), e.g.
      '(X)' or '(1)'. Parens around a composite expression (exprBinary, exprCall,
      exprDot, ...) are NOT flagged: they may aid readability or precedence.
      Conservative by design -> near-zero false positives. }
    if W[dcRedundantParentheses] and (N.NodeType = 'exprParens') then
    begin
      { Skip constant/variable initializer + array/record constructor contexts:
        there '(x)' is a REQUIRED single-element constructor (e.g. a typed
        const 'array[0..0] of string = (''x'')'), not a redundant expression
        paren -- and the two cannot be told apart without type analysis. }
      var PrntN: TTSNode:= N.Parent;
      var PT   : string := '';
      if not PrntN.IsNull then PT:= PrntN.NodeType;
      if (PT <> 'defaultValue') and (PT <> 'arrInitializer') and  // dl:ok boolean-expression-complexity@0a15 -- REVIEWED 2026-11-21 SLZ-S04: 7 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
         (PT <> 'recInitializer') and (PT <> 'recInitializerField') and
         (PT <> 'declConst') and (PT <> 'constInline') and
         (N.NamedChildCount >= 1) and (not FollowsGenericArgs(N)) and not FollowsDirective(N) then
      begin
        { 2.8 PREC28-B: a comment right after the bracket is a named child too; it is not the single term }
        var First: Integer:= 0;
        while (First < N.NamedChildCount - 1) and (N.NamedChild(First).NodeType = 'comment') do Inc(First);
        var Inner: TTSNode:= N.NamedChild(First);
        if Inner.NodeType = 'exprParens' then
          EmitAt(N, 'redundant-parentheses', 'Redundant nested parentheses', 'hint')
        else if Inner.NamedChildCount = 0 then
          EmitAt(N, 'redundant-parentheses',
            'Redundant parentheses around a single term', 'hint');
      end;
    end;

    { commented-out-code: a comment token whose stripped inner text looks like
      Delphi code -- it contains an assignment operator (prose almost never
      does) or is an anchored call statement. Compiler directives and doc
      comments are skipped. Severity 'hint'; conservative -> near-zero FP.
      1.67 FP-F1: also skipped -- an example indented under the prose of its
      own // block (IsIndentedDocExample) and a comment in a routine the
      DB-RAD generator wrote (InGeneratorRoutine). }
    if W[dcCommentedOutCode] and (N.NodeType = 'comment') then
    begin
      var Raw: string:= Trim(NodeStr(N));
      if not (Raw.StartsWith('///') or Raw.StartsWith('{$') or Raw.StartsWith('(*$')) then
      begin
        var Inner: string:= StripComment(Raw);
        var IsCode: Boolean:= LooksLikeAssignment(Inner) or LooksLikeCallStatement(Inner) or (LooksLikeIfOrFor(Inner) and not IsBehindCode(N));
        if (Inner <> '') and IsCode
           and (not IsIndentedDocExample(Integer(N.StartPoint.Row))) and (not InGeneratorRoutine(N)) then
        begin
          EmitAt(N, 'commented-out-code',
            'Commented-out code -- remove it or restore it', 'hint');
          { 2.8: the whole comment is the finding: a dl:ok fits only behind the closer of a block comment of several lines }
          var Whole: TLintFinding:= Findings.Last;
          Whole.EndLine:= Integer(N.EndPoint.Row) + 1;
          if Whole.EndLine > Whole.StartLine then Whole.EndCol:= TAstParseCache.CharCol(AFile, N.EndPoint);
          Findings[Findings.Count - 1]:= Whole;
        end;
      end;
    end;

    { division-by-zero-literal, named-constant shape (v151): `X / Z` where Z is a
      constant of this file whose value is a literal zero (ZeroConsts). Float
      division only: `div` / `mod` by a zero constant is already a compile error
      (E2098), and the literal-zero shape is the sidecar rule's. }
    if W[dcDivisionByZeroLiteral] and (N.NodeType = 'exprBinary') and (ZeroConsts.Count > 0) then
    begin
      var DzOp : TTSNode:= N.ChildByField('operator');
      var DzRhs: TTSNode:= N.ChildByField('rhs');
      var DzIsZero: Boolean:= False;
      var DzIsFloatDiv: Boolean:= (not DzOp.IsNull) and (DzOp.NodeType = 'kFdiv');
      if DzIsFloatDiv and (not DzRhs.IsNull) and (DzRhs.NodeType = 'identifier')
         and ZeroConsts.TryGetValue(LowerCase(Trim(NodeStr(DzRhs))), DzIsZero) and DzIsZero then
        EmitAt(N, 'division-by-zero-literal',
          Format('Division by the constant %s, which is zero -- the result is INF / NaN, or an EZeroDivide '
            + 'when the FPU exception is unmasked', [Trim(NodeStr(DzRhs))]));
    end;

    { magic-literal (Fowler "Replace Magic Literal", #14): a numeric literal
      ('literalNumber') used in an expression that is not a named constant.
      Numbers only -- string literals are excluded (too noisy). Off by default
      (medium-FP, opt-in). Exempt:
        - the values 0, 1, -1, 2 (common sentinels/increments, rarely "magic"),
          and a float 2.0 as an operand of * or / (halving / doubling, v170 ORM3FP);
          '-1' is a single literalNumber token here (the grammar folds the sign
          into the literal, verified via dumptree -- NOT a unary-minus wrapper);
        - the literal IS the constant: parent 'defaultValue' covers a const/
          resourcestring initializer (declConst), an enum-value assignment
          (declEnumValue), AND a default parameter value (declArg) -- all three
          share the same 'defaultValue: (kEq) <value>' wrapper in this grammar;
        - a case label: parent 'caseLabel';
        - the whole rhs of an assignment to a dotted field (a defaults table);
        - an array/set range bound (e.g. 'array[0..9]'): parent 'range';
        - a typed-const/const-array initializer element: parent 'arrInitializer',
          'recInitializer', or 'recInitializerField' (mirrors the exempt set
          redundant-parentheses already uses for the same constructor contexts);
        - a COMPOUND const initializer expression (e.g. 'const K = 60*1000;'):
          the literal's direct parent is an operator node (e.g. 'exprBinary'),
          not 'defaultValue' itself, since the arithmetic sits BETWEEN the
          literal and the defaultValue wrapper (verified via dumptree: chain is
          literalNumber -> exprBinary -> defaultValue -> declConst ->
          declConsts). Walk up the parent chain, bounded to 6 hops, and exempt
          if any ancestor is 'defaultValue', 'declConst', 'declConsts', or
          'declEnumValue' -- this only widens the EXISTING const/enum/default
          exemption to compound expressions; it does not touch caseLabel/range/
          initializer contexts (those stay direct-parent-only, unchanged). }
    if W[dcMagicLiteral] and (N.NodeType = 'literalNumber') then
    begin
      var LitTxt: string:= Trim(NodeStr(N));
      if (LitTxt <> '0') and (LitTxt <> '1') and (LitTxt <> '-1') and (LitTxt <> '2') then
      begin
        var LitPrnt: TTSNode:= N.Parent;
        var LitPT  : string := '';
        if not LitPrnt.IsNull then LitPT:= LitPrnt.NodeType;
        var IsExempt: Boolean :=
          (LitPT = 'defaultValue') or (LitPT = 'caseLabel') or (LitPT = 'range')
          or (LitPT = 'arrInitializer') or (LitPT = 'recInitializer') or (LitPT = 'recInitializerField')
          { An INLINE `const X = 3;` (10.3+) is its own node, constInline, with the
            value as a direct child -- no defaultValue wrapper and no declConst, so
            both lists missed it and the literal that IS the named constant was
            reported (Gitea drag-lint#2). redundant-parentheses already knew. }
          or (LitPT = 'constInline')
          { grammar v1.4.11+: a string code page (`type AnsiString(1252)`), a
            numeric label declaration (`label 99;`), a statement label (`99:`)
            and a goto target (`goto 99`) name a place or an encoding, not a
            quantity -- naming them as a const would not explain anything. }
          or (LitPT = 'declStringCodePage') or (LitPT = 'declLabel')
          or (LitPT = 'label') or (LitPT = 'goto');
        { a defaults table (N-12): the literal is the WHOLE rhs of an assignment
          to a named field (`Result.MaxLen := 180`) -- the field name states its
          meaning as a const name would. Part of an rhs, or a plain local
          target, is still reported. }
        if (not IsExempt) and (LitPT = 'assignment')
           and (LitPrnt.ChildByField('rhs') = N)
           and (LitPrnt.ChildByField('lhs').NodeType = 'exprDot') then
          IsExempt:= True;
        { v152 NOISE2 (ruling B4, FP-only): an argument of a call that is a DATA ROW
          (six or more numeric-literal arguments, e.g. Set4Map(Cls, 0, 1, 9, 6, ...)) or of
          Reg(<id>, 'NAME') -- the id table large-magic-number already exempts. The nearest
          argument list decides, as in large-magic-number's exclude_if_argument_of. }
        if (not IsExempt) and ((LitPT = 'exprArgs') or
           ((LitPT = 'exprUnary') and (not LitPrnt.Parent.IsNull) and (LitPrnt.Parent.NodeType = 'exprArgs'))) then
        begin
          var ArgList: TTSNode:= if LitPT = 'exprArgs' then LitPrnt else LitPrnt.Parent;
          var CallN  : TTSNode:= ArgList.Parent;
          if (not CallN.IsNull) and (CallN.NodeType = 'exprCall') and (CallN.NamedChildCount > 0)
             and SameText(Trim(NodeStr(CallN.NamedChild(0))), 'Reg') then
            IsExempt:= True
          else
          begin
            var NumArgs: Integer:= 0;
            var HasStrArg: Boolean:= False;
            for var Ai: Integer:= 0 to Integer(ArgList.NamedChildCount) - 1 do
            begin
              var ArgN: TTSNode:= ArgList.NamedChild(Ai);
              if ArgN.NodeType = 'literalString' then HasStrArg:= True;
              if (ArgN.NodeType = 'literalNumber') or
                 ((ArgN.NodeType = 'exprUnary') and (ArgN.NamedChildCount > 0)
                  and (ArgN.NamedChild(ArgN.NamedChildCount - 1).NodeType = 'literalNumber')) then
                Inc(NumArgs);
            end;
            const CDataRowArgs = 6;  { fewer numeric arguments is an ordinary call, not a table row }
            if NumArgs >= CDataRowArgs then IsExempt:= True;
            { v162 FP-WITH2.2: a call that also passes a string literal -- AddBtn(66, 'Set R', ...),
              ReadInteger('CMM', 'Column', 37), SetI('EDTLU5', 15) -- names its numbers by the
              string beside them (an INI default, a table row). Same assumption as large-magic-number's
              row-helper exemption; Pad(Buf, 91) with no string argument stays reported. }
            if HasStrArg then IsExempt:= True;
          end;
        end;
        if not IsExempt then
        begin
          var Anc: TTSNode := LitPrnt;
          var Hop: Integer := 0;
          while (not Anc.IsNull) and (Hop < 6) do
          begin
            var AncT: string := Anc.NodeType;
            if (AncT = 'defaultValue') or (AncT = 'declConst') or (AncT = 'declConsts')
               or (AncT = 'declEnumValue') or (AncT = 'constInline')
               or (AncT = 'procExternal') then  // external Lib index N: the ordinal is the import's identity
            begin
              IsExempt := True;
              Break;
            end;
            { v152 NOISE2: Groups[3] / Params[12] is a position, not a quantity (as large-magic-number) }
            if AncT = 'exprSubscript' then
            begin
              IsExempt := True;
              Break;
            end;
            { v162 FP-WITH2.2: a pixel offset inside the rhs of `Lbl.Top := YIn + 13` / `Width := 900`;
              the nearest enclosing assignment decides. }
            if AncT = 'assignment' then
            begin
              if IsLayoutTarget(Trim(NodeStr(Anc.ChildByField('lhs')))) then IsExempt := True;
              Break;
            end;
            Anc := Anc.Parent;
            Inc(Hop);
          end;
        end;
        { v161 FP-SCOPE: 0 / 1 in a hex, float or zero-padded spelling is as innocent as the plain
          0 / 1; a field default inside Initialize is a schema table row (see IsInitializeFieldDefault). }
        if (not IsExempt) and IsZeroOrOneForm(LitTxt) then IsExempt:= True;
        { v170 ORM3FP: 2.0 as an operand of * or / halves or doubles -- as innocent as the integer 2. }
        if (not IsExempt) and (LitPT = 'exprBinary') and IsFloatTwoForm(LitTxt) then
        begin
          var TwoOp: TTSNode:= LitPrnt.ChildByField('operator');
          if (not TwoOp.IsNull) and ((Trim(NodeStr(TwoOp)) = '*') or (Trim(NodeStr(TwoOp)) = '/')) then
            IsExempt:= True;
        end;
        { v162 FP-WITH2.2 (noise audit): a wide hex literal ($00FFFF80) is a colour / mask; a long-precision
          float is a coefficient from a numerical reference. A short hex ($FF) stays reported (v161 FP-SCOPE). }
        if (not IsExempt) and (IsColourOrMaskHex(LitTxt) or IsLongPrecisionFloat(LitTxt)) then IsExempt:= True;
        { FPFIX24-3 P1: a test unit pins expected numbers; a time-unit constant or BOM byte names itself. }
        if (not IsExempt) and (IsTestUnit or IsKnownConstantLiteral(LitTxt)) then IsExempt:= True;
        { FPFIX26-6: an expected number inside an assertion is what the assertion says }
        if (not IsExempt) and IsInsideAssertion(N) then IsExempt:= True;
        { FPFIX24-3 P1: the width of a shift (`X shl 8`, `X shr 16`) is a bit position, not a quantity. }
        if (not IsExempt) and (LitPT = 'exprBinary') and (LitPrnt.ChildByField('rhs') = N) then
        begin
          var ShiftOp: TTSNode:= LitPrnt.ChildByField('operator');
          if (not ShiftOp.IsNull) and MatchText(Trim(NodeStr(ShiftOp)), ['shl', 'shr']) then IsExempt:= True;
        end;
        if (not IsExempt) and (LitPT = 'assignment') and (LitPrnt.ChildByField('rhs') = N)
           and IsInitializeFieldDefault(LitPrnt) then
          IsExempt:= True;
        if not IsExempt then
          EmitAt(N, 'magic-literal',
            'Unexplained numeric literal -- extract a named constant', 'hint');
      end;
    end;

    { loop-control-flag (Fowler "Replace Control Flag with Break", #14): a
      while/repeat loop whose CONDITION references an identifier that is
      assigned a bare True/False literal somewhere inside the loop BODY --
      the classic "flag variable drives the exit" pattern that a 'Break'
      would express more directly. OFF by default (heuristic, FP-prone --
      any counter/state var that happens to be reassigned a boolean inside
      the loop and also appear in the condition trips it; kept conservative
      by requiring a BARE literal True/False rhs, never a computed boolean).
      Grammar (verified via dumptree): while/repeat both expose 'condition'
      and 'body' fields; 'while X' wraps the guard directly (e.g. exprUnary
      'not Found'), 'repeat' places 'body' BEFORE 'condition' in source order
      but the field names are the same. A True/False literal is a bare
      'kTrue'/'kFalse' token node (verified elsewhere in this codebase, e.g.
      the X.Active := True/False check) -- not a sub-expression, so a computed
      boolean rhs ('Found := (I >= N)') is never mistaken for the sentinel
      pattern. }
    if W[dcLoopControlFlag] and ((N.NodeType = 'while') or (N.NodeType = 'repeat')) then
    begin
      var LcfCond: TTSNode:= N.ChildByField('condition');
      var LcfBody: TTSNode:= N.ChildByField('body');
      if (not LcfCond.IsNull) and (not LcfBody.IsNull) then
      begin
        var LcfFlagName: string:= '';
        var LcfCondNames: TList<string>:= TList<string>.Create;
        try
          LcfCollectIdents(LcfCond, LcfCondNames);
          for var LcfName in LcfCondNames do
          begin
            { 1.67 FP-F1: not a control flag a Break could replace -- Result (escapes the routine), a flag set
              only inside nested loops, a flag the body resets at its top level (fixpoint), or one named again
              after the loop (it carries the answer) }
            if LcfBodyAssignsFlag(LcfBody, LcfName) and (LcfName <> 'result')
               and LcfSetOutsideTry(LcfBody, LcfName)
               and (not LcfResetsAtTop(LcfBody, LcfName)) and (not LcfNamedAfter(N, LcfName)) then
            begin
              LcfFlagName:= LcfName;
              Break;
            end;
          end;
        finally
          LcfCondNames.Free;
        end;

        if LcfFlagName <> '' then
          EmitAt(N, 'loop-control-flag',
            Format('Loop exit driven by a boolean flag "%s" -- consider Break', [LcfFlagName]), 'hint');
      end;
    end;

    { function-result-ignored: a bare-statement call whose return value is
      discarded. Bare-statement = the exprCall's parent is a 'statement' node
      (not an assignment rhs / expression / argument). Only UNqualified
      identifier callees resolved against LocalFunctions (same-unit functions)
      are flagged -- keeps it store-free and near-zero FP on callee identity. }
    if (W[dcFunctionResultIgnored] or W[dcExceptionConstructedButNotRaised]) and (N.NodeType = 'exprCall') then
    begin
      var Prnt: TTSNode:= N.Parent;
      if (not Prnt.IsNull) and (Prnt.NodeType = 'statement') then
      begin
        var Ent: TTSNode:= N.ChildByField('entity');
        if (not Ent.IsNull) and (Ent.NodeType = 'identifier') then
        begin
          var CName: string:= LowerCase(Trim(NodeStr(Ent)));
          var PlainFn: Boolean;
          if (CName <> '') and LocalFunctions.TryGetValue(CName, PlainFn) and PlainFn then
            EmitAt(N, 'function-result-ignored',
              Format('Result of function "%s" is ignored', [Trim(NodeStr(Ent))]), 'hint');
        end
        { exception-constructed-but-not-raised: a bare-statement 'EFoo.Create(...)'
          (entity = exprDot '.Create' on an exception-looking class) with no
          'raise'. A raise wraps the call in its 'exception' field, so its parent
          would be 'raise', not 'statement' -> a statement-parent construction is
          an unraised exception (a common forgotten-raise bug). }
        else if W[dcExceptionConstructedButNotRaised] and (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
        begin
          var Rhs: TTSNode:= Ent.ChildByField('rhs');
          var Lhs: TTSNode:= Ent.ChildByField('lhs');
          if (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') and MatchText(Trim(NodeStr(Rhs)), EXCEPTION_CTORS)  // dl:ok boolean-expression-complexity@c583 -- REVIEWED 2026-12-25 INT27: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
             and (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and IsExceptionClassName(NodeStr(Lhs)) then
            EmitAt(N, 'exception-constructed-but-not-raised',
              Format('%s(...) is constructed as a statement but never raised -- did you mean ''raise %s(...)''?',
                [Trim(NodeStr(Ent)), Trim(NodeStr(Ent))]), 'warning');
        end;
      end;
    end;

    { destructor-without-override (#5): a class-declaration destructor with no
      virtual-family directive hides the inherited (virtual) destructor and leaks.
      declProc only (the declaration -- where 'override' belongs); a 'class
      destructor' is exempt (it has no inherited to override). }
    if W[dcDestructorWithoutOverride] and (N.NodeType = 'declProc') then
    begin
      { The class-declaration destructor has a simple identifier name ('Destroy');
        an IMPLEMENTATION signature (a defProc's header is also a declProc) has a
        qualified 'genericDot' name ('TFoo.Destroy') and never carries 'override'
        -- exclude it so we flag only the declaration where 'override' belongs. }
      var NameN: TTSNode:= N.ChildByField('name');
      { 2.5 FPFIX25-3: only a destructor named Destroy hides TObject's virtual destructor. A custom-named one
        (`destructor FreeFast;`, `Erase`, `Delete` beside `destructor Destroy; override;`, ORM3 INSPRSLT.PAS)
        hides nothing; a virtual custom destructor of an ancestor is the compiler's W1010. }
      var NamedDestroy: Boolean:= (not NameN.IsNull) and (NameN.NodeType = 'identifier')
        and SameText(Trim(NodeStr(NameN)), 'Destroy');
      if NamedDestroy and SubtreeHasNodeType(N, 'kDestructor') and not SubtreeHasNodeType(N, 'kClass')
         and (not HasVirtOverrideAttr(N) or HidesInheritedDestroy(N)) then
        EmitAt(N, 'destructor-without-override',
          'Destructor is not declared ''override'' -- it hides the inherited destructor (objects leak). Add ''override''.');
    end;

    { case-with-too-few-branches (#6): a case with fewer than AMinCaseBranches arms
      reads better as an if. Counts 'caseCase' children only (the 'else' part is
      not a caseCase). }
    if W[dcCaseWithTooFewBranches] and (N.NodeType = 'case') then
    begin
      var Arms: Integer:= 0;
      var LastArm: TTSNode:= Default(TTSNode);
      for I:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(I).NodeType = 'caseCase' then
        begin
          Inc(Arms);
          LastArm:= N.NamedChild(I);
        end;
      { 2.8: one arm that lists several labels (WM_CUT, WM_PASTE:) is a set test, no plain `if X = Y`. }
      var ListsLabels: Boolean:= (Arms = 1) and ContainsStr(NodeStr(LastArm.ChildByField('label')), ',');
      if (Arms >= 1) and (Arms < AMinCaseBranches) and (not ListsLabels) and not IsKindFilterCase(N, LastArm) then
        EmitAt(N, 'case-with-too-few-branches',
          Format('case has only %d branch(es) -- an if statement is clearer', [Arms]), 'hint');
    end;

    { boolean-expression-complexity (#6): a boolean expression (and/or/xor) with
      more than AMaxBoolOps operators is hard to read. Flag once at the TOP of a
      boolean-operator chain (parent is not itself a boolean exprBinary) so a long
      chain is reported a single time. }
    if W[dcBooleanExpressionComplexity] and (N.NodeType = 'exprBinary') then
    begin
      var Op: TTSNode:= N.ChildByField('operator');
      if (not Op.IsNull) and ((Op.NodeType = 'kAnd') or (Op.NodeType = 'kOr') or (Op.NodeType = 'kXor')) then
      begin
        var Par: TTSNode:= N.Parent;
        var ParIsBool: Boolean:= False;
        if (not Par.IsNull) and (Par.NodeType = 'exprBinary') then
        begin
          var POp: TTSNode:= Par.ChildByField('operator');
          ParIsBool:= (not POp.IsNull) and ((POp.NodeType = 'kAnd') or (POp.NodeType = 'kOr') or (POp.NodeType = 'kXor'));
        end;
        if not ParIsBool then
        begin
          var Cnt: Integer:= CountBoolOps(N);
          if (Cnt > AMaxBoolOps) and not IsFlatBoolList(N) and not IsBitArithmetic(N) then
            EmitAt(N, 'boolean-expression-complexity',
              Format('Boolean expression has %d and/or/xor operators (limit %d) -- extract named boolean sub-expressions', [Cnt, AMaxBoolOps]), 'info');
        end;
      end;
    end;

    { duplicate-exception-handler (#7): two 'on <Class>' clauses for the same class
      in one try's except -- the second is unreachable. }
    if (W[dcDuplicateExceptionHandler] or W[dcCreateInsideTry]) and (N.NodeType = 'try') then
    begin
      if W[dcDuplicateExceptionHandler] then
      begin
        var SeenH: TStringList:= TStringList.Create;
        try
          SeenH.CaseSensitive:= False;
          FlagDupHandlers(N, SeenH, True);
        finally
          SeenH.Free;
        end;
      end;
      { create-inside-try (#5, narrowed post-Task-9a): a try..finally whose FIRST
        protected statement is 'X := TFoo.Create(...)', flagged ONLY when the
        try's OWN finally block actually frees X (X.Free / X.Destroy /
        FreeAndNil(X)) -- that is the exact hazard the message describes: "if
        the constructor raises, the finally frees an undefined reference". If
        Create raises here, control jumps straight to finally with X never
        assigned, and the finally's own free call then touches that undefined
        reference.
        Deliberately does NOT flag when the finally frees a different,
        already-assigned variable (YADF.Layout.pas:5481-5484, :3477-3485 --
        the enclosing try's finally frees the OUTER object; the inner
        construction has its own nested try..finally on the very next line,
        which is the idiom this rule exists to teach) -- there the
        just-constructed X has no undefined reference the finally can touch.
        Fix 4 (2026-08-11 final review): the lhs gate used to require a bare
        local identifier ('X := TFoo.Create'), so an indexed target
        ('FList[0] := TFoo.Create') or a multi-level one
        ('A.B.C := TFoo.Create') was silently dropped even when the SAME
        try's finally demonstrably freed that exact target -- the real
        hazard the rule exists for. Widened to compare the lhs's own
        NORMALISED SOURCE TEXT (LowerCase + collapsed whitespace, same
        technique identical-then-else already uses in this unit) against
        what the finally frees, instead of requiring an 'identifier' node --
        see IsFreeOf/TryFinallyFreesVar. docs\INBOX-create-inside-try-
        qualified-lhs-not-flagged.md is now resolved by this change.
        NOT implemented (explicitly out of scope, see task-9 brief): the
        related but DIFFERENT defect where a SECOND construction inside the
        same try (after the first) raises and leaks the first, already-
        constructed object, because that object's own protecting try/finally
        has not started yet. That needs a different rule. }
      var HasFin: Boolean:= False;
      for var Fi:= 0 to N.ChildCount - 1 do
        if N.Child(Fi).NodeType = 'kFinally' then begin HasFin:= True;
        Break; end;
      if W[dcCreateInsideTry] and HasFin then
        for var Pi:= 0 to N.NamedChildCount - 1 do
        begin
          var Pc: TTSNode:= N.NamedChild(Pi);
          var Pt: string := Pc.NodeType;
          if Pt = 'kFinally' then Break;
          if (Pt <> '') and (Pt[1] = 'k') then Continue; { skip kTry etc. }
          { first real protected statement }
          var Stmt: TTSNode:= UnwrapStmt(Pc);
          if IsConstructorAssignment(Stmt) then
          begin
            var CtorLhs: TTSNode:= Stmt.ChildByField('lhs');
            var CtorLhsNorm: string:= '';
            if not CtorLhs.IsNull then CtorLhsNorm:= LowerCase(NormaliseText(NodeStr(CtorLhs)));
            { 2.1 TAILS21A: `X:= nil` before the try makes Free / FreeAndNil safe;
              a finally that calls X.Destroy still faults on nil, so it stays flagged. }
            { 2.5 FPFIX26-A: a BARE target that no enclosing routine declares is a field or a global
              (zero-initialised); qualified targets keep the Fix 4 behaviour. }
            if (CtorLhsNorm <> '') and TryFinallyFreesVar(N, CtorLhsNorm)
              and not ConstructedRightBefore(N, Stmt, CtorLhsNorm)
              and not ((NilAssignedBeforeTry(N, CtorLhsNorm) or CapturedByAnonymousMethod(N, CtorLhsNorm)) and TryFinallyFreesVar(N, CtorLhsNorm, False))
              and ((CtorLhs.NodeType <> 'identifier') or DeclaredInEnclosingRoutine(N, CtorLhsNorm)) then
              EmitAt(Stmt, 'create-inside-try',
                'Object is constructed as the first statement INSIDE its try..finally -- if the constructor raises, the finally frees an undefined reference. Construct it before the try.');
          end;
          Break;
        end;
    end;

    { weak-random-for-security (#10): a security-named variable assigned from
      System.Random/RandomRange -- not cryptographically secure. }
    if W[dcWeakRandomForSecurity] and (N.NodeType = 'assignment') then
    begin
      var Lhs: TTSNode:= N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and IsSecurityName(NodeStr(Lhs)) then
      begin
        var Rhs: TTSNode:= N.ChildByField('rhs');
        if (not Rhs.IsNull) and SubtreeCallsRandom(Rhs) then
          EmitAt(N, 'weak-random-for-security',
            Format('"%s" is generated with System.Random -- not cryptographically secure. Use a CSPRNG (e.g. TRandomGenerator / OS crypto) for security tokens, keys, or salts.', [Trim(NodeStr(Lhs))]));
      end;
    end;

    { repeated-else-if-condition (#8): the same condition text appears twice in one
      if / else-if chain -- the later branch is unreachable. Walk the chain from its
      TOP (an ifElse that is not itself the else-slot of another if/ifElse) via the
      'else' field, collecting NormaliseText(condition). }
    if W[dcRepeatedElseIfCondition] and (N.NodeType = 'ifElse') then
    begin
      var Par: TTSNode:= N.Parent;
      var IsCont: Boolean:= False;
      if (not Par.IsNull) and ((Par.NodeType = 'if') or (Par.NodeType = 'ifElse')) and not IsElseOfCase(Par, Src) then
      begin
        var PElse: TTSNode:= Par.ChildByField('else');
        IsCont:= (not PElse.IsNull) and (Integer(PElse.StartByte) = Integer(N.StartByte));
      end;
      if not IsCont then
      begin
        var SeenC: TStringList:= TStringList.Create;
        { v151: the `or`-operands of every earlier condition. A later condition
          whose every `or`-operand is one of them (or `and`-contains one) is
          implied by an earlier branch: `if A or B .. else if A`,
          `if A .. else if A and C`. }
        var Atoms: TStringList:= TStringList.Create;
        var AtomNodes: TList<TTSNode>:= TList<TTSNode>.Create;
        try
          SeenC.CaseSensitive:= True;  { keys come from CondKey, which folds case itself (D3) }
          Atoms.CaseSensitive:= True;
          var Cur: TTSNode:= N;
          while (not Cur.IsNull) and ((Cur.NodeType = 'if') or (Cur.NodeType = 'ifElse')) do
          begin
            var Cond: TTSNode:= Cur.ChildByField('condition');
            if not Cond.IsNull then
            begin
              var CT: string:= CondKey(NormaliseText(NodeStr(Cond)));
              if CT <> '' then
              begin
                if SeenC.IndexOf(CT) >= 0 then
                  EmitAt(Cond, 'repeated-else-if-condition',
                    'This else-if repeats an earlier condition in the chain -- the branch is unreachable')
                else if ImpliedByEarlier(Cond, Atoms) then
                  EmitAt(Cond, 'repeated-else-if-condition',
                    'This else-if can only hold when an earlier condition of the chain already held -- '
                    + 'the branch is unreachable')
                else
                  SeenC.Add(CT);
                AtomNodes.Clear;
                SplitBool(Cond, 'kOr', AtomNodes);
                for var AN in AtomNodes do
                begin
                  var AT: string:= CondKey(NormaliseText(NodeStr(AN)));
                  if (AT <> '') and (Atoms.IndexOf(AT) < 0) then Atoms.Add(AT);
                end;
              end;
            end;
            var Els: TTSNode:= Cur.ChildByField('else');
            if (not Els.IsNull) and ((Els.NodeType = 'if') or (Els.NodeType = 'ifElse')) and not IsElseOfCase(Cur, Src) then
              Cur:= Els
            else
              Break;
          end;
        finally
          AtomNodes.Free;
          Atoms.Free;
          SeenC.Free;
        end;
      end;
    end;

    { property-references-itself (#8): a property whose read/write accessor is the
      property itself -> infinite recursion. Count identifiers in the declProp that
      match the property name, excluding the name node + the type subtree. }
    if W[dcPropertyReferencesItself] and (N.NodeType = 'declProp') then
    begin
      var PName: TTSNode:= N.ChildByField('name');
      if (not PName.IsNull) and (PName.NodeType = 'identifier') then
      begin
        var PTxt: string:= Trim(NodeStr(PName));
        var PType: TTSNode:= N.ChildByField('type');
        { 2.11: `property Item[Item: string]`, `index Item`: only what stands behind read and write is an accessor }
        if (PTxt <> '') and (IdentSelfRefCount(N.ChildByField('getter'), PTxt, Integer(PName.StartByte), PType)
          + IdentSelfRefCount(N.ChildByField('setter'), PTxt, Integer(PName.StartByte), PType) >= 1) then
          EmitAt(PName, 'property-references-itself',
            Format('Property "%s" is read/written through itself -- this recurses forever. Use the backing field or an accessor method.', [PTxt]));
      end;
    end;

    { insecure-temp-file (#10): a file read/write API called with a hardcoded temp
      path string literal. Conservative -- fires only when the callee is a known
      file API, so a temp path used elsewhere (logging, a message) stays quiet. }
    if W[dcInsecureTempFile] and (N.NodeType = 'exprCall') then
    begin
      var Ent: TTSNode:= N.ChildByField('entity');
      if (not Ent.IsNull) and IsFileApiCallee(Trim(NodeStr(Ent))) then
        EmitTempPathLiteral(N);
    end;

    { default-encoding-io (#9): LoadFromFile / SaveToFile of a string list whose
      arguments carry no explicit TEncoding -- silently uses the ANSI/locale
      default, which corrupts non-ASCII data and is not portable across
      machines/locales.
      1.67 FP-F1: not a class method called on a type name (ReceiverIsTypeName),
      and not a call whose encoding slot holds a call or a variable
      (EncodingSlotFilled). }
    if W[dcDefaultEncodingIo] and (N.NodeType = 'exprCall') then
    begin
      var Ent: TTSNode:= N.ChildByField('entity');
      if (not Ent.IsNull) and IsDefaultEncodingApi(Trim(NodeStr(Ent)))
        and (not ReceiverIsTypeName(Ent)) and not ReceiverIsNonText(Ent) then
      begin
        var ArgsN: TTSNode:= N.ChildByField('args');
        if ArgsHaveNoEncoding(ArgsN) and (not EncodingSlotFilled(Trim(NodeStr(Ent)), ArgsN)) then
          EmitAt(N, 'default-encoding-io',
            'File I/O without an explicit encoding -- defaults to ANSI/locale and corrupts non-ASCII data on Win64. Pass a TEncoding (e.g. TEncoding.UTF8).');
      end;
    end;

    { message-chain (#14, Fowler "Hide Delegate"): a member-access chain
      'a.b.c.d...' in value-expression context longer than AMaxChainHops hops.
      Only 'exprDot' nodes count (a left-nested lhs/rhs chain); qualified type/
      unit names use distinct node types ('typerefDot', 'moduleName') so they
      never reach here -- no separate exemption needed. Flag once, at the
      outermost link of the chain, so a long chain gets exactly one finding. }
    if W[dcMessageChain] and (N.NodeType = 'exprDot') and IsTopOfChain(N) then
    begin
      var Hops: Integer:= CountChainHops(N);
      if Hops > AMaxChainHops then
        EmitAt(N, 'message-chain',
          Format('Message chain of %d members -- consider Hide Delegate', [Hops]), 'hint');
    end;

    { multiple-statements-per-line (#2): two or more sibling statements (direct
      named children of the same block/try) that start on the same source line.
      Off by default (pure style). Comparing SIBLINGS means a single-line
      'if..then X' or 'for..do X' is ONE child and never trips it; only genuine
      'a := 1; b := 2;' packing fires. Container-agnostic: works whether the block
      inlines statements directly or wraps them in a 'statement' node. }
    if W[dcMultipleStatementsPerLine] then
    begin
      var PrevRow: Integer:= -1;
      var PrevStmt: TTSNode;
      var LastFlagged: Integer:= -1;   { one finding per line, not one per extra statement }
      for I:= 0 to N.NamedChildCount - 1 do
      begin
        var Stmt: TTSNode:= N.NamedChild(I);
        if Stmt.IsNull or (not IsStatementNodeType(Stmt.NodeType)) then Continue;
        var Row: Integer:= Integer(Stmt.StartPoint.Row);
        { The semicolon test is what keeps this off a split ARGUMENT LIST, whose
          arguments can reach here looking like same-row siblings. See
          SeparatedByStatementTerminator. }
        if (PrevRow >= 0) and (Row = PrevRow) and (Row <> LastFlagged)
           and SeparatedByStatementTerminator(PrevStmt, Stmt) then
        begin
          EmitAt(Stmt, 'multiple-statements-per-line',
            'More than one statement on this line -- put each statement on its own line for readability and cleaner diffs.');
          LastFlagged:= Row;
        end;
        PrevRow := Row;
        PrevStmt:= Stmt;
      end;
    end;

    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end;

  { ------------------------------------------------------------------ }
  { referenced-never-set: whole-class single-unit field def-use pass.  }
  { ------------------------------------------------------------------ }

  { A field record: name (lowercased), declaration node (for EmitAt). }
  type
    TFieldInfo = record
      NameLower: string  ;
      DeclNode : TTSNode ;
    end;

  { Returns True when ASectionNode (a declSection) is a private or strict-
    private section. We check for a kPrivate named child; a kStrict child
    may or may not accompany it. }
  function SectionIsPrivate(const ASectionNode: TTSNode): Boolean;
  var
    I : Integer;
    Ch: TTSNode;
  begin
    Result:= False;
    for I:= 0 to ASectionNode.NamedChildCount - 1 do
    begin
      Ch:= ASectionNode.NamedChild(I);
      if Ch.NodeType = 'kPrivate' then
      begin
        Result:= True;
        Exit;
      end;
    end;
  end;

  { Returns True when ASectionNode (a declSection) is an EXPLICIT public
    section -- carries a kPublic named child. Mirrors SectionIsPrivate. Note
    this deliberately does NOT match the implicit/default section (members
    listed directly under declClass before any visibility keyword, which the
    symbol-store walker treats as 'public' for UML purposes) -- those are the
    published-DFM-component-dump shape and must NOT be flagged here; only an
    explicit 'public' keyword counts (public-writable-field, #14). }
  function SectionIsPublic(const ASectionNode: TTSNode): Boolean;
  var
    I : Integer;
    Ch: TTSNode;
  begin
    Result:= False;
    for I:= 0 to ASectionNode.NamedChildCount - 1 do
    begin
      Ch:= ASectionNode.NamedChild(I);
      if Ch.NodeType = 'kPublic' then
      begin
        Result:= True;
        Exit;
      end;
    end;
  end;

  { Returns True when the class whose declClass node is AClassNode should be
    excluded from the referenced-never-set check because it descends from a
    form / frame / component base (DFM/RTTI streaming writes fields invisibly).
    Detection: check the first typeref named child of AClassNode (the direct
    ancestor). Excluded when:
      - ancestor name ends with 'form' or 'frame' (case-insensitive)
      - ancestor name equals 'tcomponent' or 'tdatamodule' (case-insensitive)
      - ancestor name equals 'tcustomform' (case-insensitive) }
  function ClassIsFormLike(const AClassNode: TTSNode): Boolean;
  var
    I       : Integer;
    RefNode : TTSNode;
    AncName : string ;
    AncLow  : string ;
    AncLen  : Integer;
  begin
    Result:= False;
    for I:= 0 to AClassNode.NamedChildCount - 1 do
    begin
      RefNode:= AClassNode.NamedChild(I);
      if RefNode.NodeType <> 'typeref' then Continue;
      AncName:= Trim(NodeStr(RefNode));
      AncLow := LowerCase(AncName);
      AncLen := Length(AncLow);
      { Check name endings and exact names. }
      if (AncLen >= 4) and (Copy(AncLow, AncLen - 3, 4) = 'form') then begin Result:= True;
      Exit; end;
      if (AncLen >= 5) and (Copy(AncLow, AncLen - 4, 5) = 'frame') then begin Result:= True;
      Exit; end;
      if AncLow = 'tcomponent'  then begin Result:= True;
      Exit; end;
      if AncLow = 'tdatamodule' then begin Result:= True;
      Exit; end;
      { Only check the first typeref (the direct parent). }
      Break;
    end;
  end;

  { Collect private/strict-private fields from AClassNode (a declClass node).
    Fields must be inside an explicit private declSection (SectionIsPrivate).
    Fields directly under the class with no declSection parent are implicit-
    published (DFM dump) and are skipped. }
  procedure CollectPrivateFields(const AClassNode: TTSNode;
    AFields: TList<TFieldInfo>);
  var
    I     : Integer;
    SecN  : TTSNode;
    J     : Integer;
    FieldN: TTSNode;
    NameN : TTSNode;
    FInfo : TFieldInfo;  // dl:ok local-field-prefix@2bde -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    FName : string    ;  // dl:ok local-field-prefix@07c8 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  begin
    for I:= 0 to AClassNode.NamedChildCount - 1 do
    begin
      SecN:= AClassNode.NamedChild(I);
      if SecN.NodeType <> 'declSection' then Continue;
      if not SectionIsPrivate(SecN) then Continue;
      { Walk children of this private section. }
      for J:= 0 to SecN.NamedChildCount - 1 do
      begin
        FieldN:= SecN.NamedChild(J);
        if FieldN.NodeType <> 'declField' then Continue;
        NameN:= FieldN.ChildByField('name');
        if NameN.IsNull then Continue;
        FName:= Trim(NodeStr(NameN));
        if FName = '' then Continue;
        FInfo.NameLower:= LowerCase(FName);
        FInfo.DeclNode := NameN;
        AFields.Add(FInfo);
      end;
    end;
  end;

  { True when AClassNode (a declClass node) is a record shape (carries a
    kRecord token child) rather than a class (kClass). Local copy of the same
    check in DRagLint.Parser.Delphi13.ClassNodeIsRecord (not exported from
    that unit); used to exclude records from public-writable-field -- records
    legitimately expose fields, only classes get the "wrap it in a property"
    smell. }
  function IsRecordClassNode(const AClassNode: TTSNode): Boolean;
  var
    I: Integer;
    C: TTSNode;
    T: string ;
  begin
    Result:= False;
    for I:= 0 to AClassNode.ChildCount - 1 do
    begin
      C:= AClassNode.Child(I);
      T:= C.NodeType;
      if T = 'kClass'  then Exit(False);
      if T = 'kRecord' then Exit(True );
    end;
  end;

  { public-writable-field (#14, Fowler "Encapsulate Variable"): a field
    declared under an EXPLICIT 'public' visibility section of a class (not a
    record -- records legitimately expose fields; not 'published' -- those are
    auto-generated DFM components; not the implicit/default section -- that is
    the published-DFM-component-dump shape). Walk every declClass reachable
    from AClassNode's declSection children and emit one finding per field. }
  procedure EmitPublicFieldsInClass(const AClassNode: TTSNode);
  var
    I     : Integer;
    SecN  : TTSNode;
    J     : Integer;
    FieldN: TTSNode;
    NameN : TTSNode;
    FName : string    ;  // dl:ok local-field-prefix@07c8 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  begin
    for I:= 0 to AClassNode.NamedChildCount - 1 do
    begin
      SecN:= AClassNode.NamedChild(I);
      if SecN.NodeType <> 'declSection' then Continue;
      if not SectionIsPublic(SecN) then Continue;
      for J:= 0 to SecN.NamedChildCount - 1 do
      begin
        FieldN:= SecN.NamedChild(J);
        if FieldN.NodeType <> 'declField' then Continue;
        NameN:= FieldN.ChildByField('name');
        if NameN.IsNull then Continue;
        FName:= Trim(NodeStr(NameN));
        if FName = '' then Continue;
        EmitAt(NameN, 'public-writable-field',
          Format('Public field "%s" -- expose it through a property instead', [FName]),
          'info');
      end;
    end;
  end;

  { Walk every declType in the unit (including nested types), and for each
    declClass that is NOT a record, flag its explicit-public fields. Mirrors
    the CollectClasses walk shape but drives EmitPublicFieldsInClass directly
    instead of accumulating a list -- this rule has no cross-reference pass. }
  procedure CheckPublicWritableFields(const ARoot: TTSNode);
  var
    I      : Integer;
    J      : Integer;
    NameN  : TTSNode;
    TypeWN : TTSNode;
    ClassN : TTSNode;
  begin
    if ARoot.IsNull then Exit;
    { A type declared in the implementation section (and every type nested in it) is invisible outside the unit: its
      public fields are no part of any public surface, so "expose it through a property" buys no encapsulation. }
    if ARoot.NodeType = 'implementation' then Exit;
    if ARoot.NodeType = 'declType' then
    begin
      NameN := ARoot.ChildByField('name');
      TypeWN:= ARoot.ChildByField('type');
      if (not NameN.IsNull) and (not TypeWN.IsNull) then
      begin
        ClassN:= Default(TTSNode);
        if TypeWN.NodeType = 'declClass' then ClassN:= TypeWN
        else
        begin
          for J:= 0 to TypeWN.NamedChildCount - 1 do
            if TypeWN.NamedChild(J).NodeType = 'declClass' then
            begin
              ClassN:= TypeWN.NamedChild(J);
              Break;
            end;
        end;
        if (not ClassN.IsNull) and (not IsRecordClassNode(ClassN)) then
          EmitPublicFieldsInClass(ClassN);
      end;
      { Recurse into nested type declarations. }
      for I:= 0 to ARoot.NamedChildCount - 1 do
        CheckPublicWritableFields(ARoot.NamedChild(I));
      Exit;
    end;
    for I:= 0 to ARoot.NamedChildCount - 1 do
      CheckPublicWritableFields(ARoot.NamedChild(I));
  end;

  { Find the leftmost base identifier in an LHS expression (handles
    FField, FField.Sub, FField[i], FField.Sub[j] etc.).
    Returns the lowercased name or '' when no identifier found. }
  { The MEMBER side of a one-level dotted lhs: for `Result.FField` returns
    'ffield'. Returns '' for anything that is not exactly <base>.<identifier> --
    in particular it does NOT peel `A.B.C`, because only a direct member of the
    receiver can be this class's own field. Paired with the `result`/`self`
    guard at the single call site; see the comment there for why the pairing is
    what makes this exact rather than merely conservative. }
  function LhsMemberIdent(const ALhsNode: TTSNode): string;
  var
    RhsNode: TTSNode;
  begin
    Result:= '';
    if ALhsNode.IsNull then Exit;
    RhsNode:= ALhsNode.ChildByField('rhs');
    if RhsNode.IsNull then Exit;
    if RhsNode.NodeType <> 'identifier' then Exit;
    Result:= LowerCase(Trim(NodeStr(RhsNode)));
  end;

  function LhsBaseIdent(const ALhsNode: TTSNode): string;
  var
    Cur: TTSNode;
    Nxt: TTSNode;
  begin
    Result:= '';
    Cur:= ALhsNode;
    if Cur.IsNull then Exit;
    { Peel qualified/indexed access to the leftmost identifier.
      Grammar: exprDot has lhs/rhs fields; exprIndex/exprCall may have entity/lhs.
      We walk the leftmost child repeatedly until we hit an identifier. }
    repeat
      if Cur.NodeType = 'identifier' then
      begin
        Result:= LowerCase(Trim(NodeStr(Cur)));
        Exit;
      end;
      { Try standard field names first. }
      Nxt:= Cur.ChildByField('lhs');
      if Nxt.IsNull then Nxt:= Cur.ChildByField('entity');
      if Nxt.IsNull then
      begin
        { Fall back: first named child. }
        if Cur.NamedChildCount > 0 then Nxt:= Cur.NamedChild(0)
        else Exit;
      end;
      Cur:= Nxt;
    until Cur.IsNull;
  end;

  { The RECEIVER of a member call -- `FRec.Method(...)` or `Self.FRec.Method`
    -- resolved to one of this class's own fields, or '' when the receiver is
    anything else. ADotNode is the `exprDot` that names the member.

    WHY THIS IS TYPE-AGNOSTIC. A field mutated only through its own methods is
    never the lhs of an assignment, so `referenced-never-set` reported it as
    "read but never written". The obvious narrowing -- credit the call only for
    a RECORD-typed receiver -- cannot be done here: this pass is single-file
    AST with no store, and the filed case's record type is declared in another
    unit. So a member call on a field counts as a write whatever the field's
    type is. The accepted cost, stated as a decision rather than left as a
    surprise: a class-typed `FList.Add(x)` whose `FList` is never assigned
    stops being reported.

    A member READ in value position (`X := FRec.Count`) is NOT routed here --
    only exprCall and statement-level member calls are -- because that is the
    shape that keeps the rule able to fire at all. }
  function CallReceiverField(const ADotNode: TTSNode;
    AFields: TDictionary<string, Boolean>): string;
  var
    RecvNode: TTSNode;
    Nm      : string ;
  begin
    Result:= '';
    if ADotNode.IsNull or (ADotNode.NodeType <> 'exprDot') then Exit;
    RecvNode:= ADotNode.ChildByField('lhs');
    if RecvNode.IsNull then Exit;
    if RecvNode.NodeType = 'identifier' then
      Nm:= LowerCase(Trim(NodeStr(RecvNode)))
    else if (RecvNode.NodeType = 'exprDot') and (LhsBaseIdent(RecvNode) = 'self') then
      { `Self.FRec.Method` -- same pairing as the assignment branch: only a
        `self` base provably denotes this object, so `Other.FRec.Method` is
        left alone rather than mis-credited to a same-named field here. }
      Nm:= LhsMemberIdent(RecvNode)
    else
      Exit;
    if (Nm <> '') and AFields.ContainsKey(Nm) then Result:= Nm;
  end;

  { Walk a method body subtree and classify each field reference as a read or
    write. Updates AReads and AWrites maps (field-name-lower -> count).
    AInArgPos=True while walking actual call arguments (conservative: any field
    in an arg position is counted as a possible write). A member CALL on a field
    is a write to that field -- see CallReceiverField. }
  procedure ClassifyRefs(const ANode: TTSNode;  // dl:ok cyclomatic-complexity@4830, cognitive-complexity@f010 -- REVIEWED 2026-11-21 SLZ-S04: measured 71 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    AFields: TDictionary<string, Boolean>;
    AReads, AWrites: TDictionary<string, Integer>;
    AInArgPos: Boolean);
  var
    I       : Integer;
    LhsNode : TTSNode;
    K       : string ;
    BaseName: string ;
    Cnt     : Integer;
    ArgsNode: TTSNode;
    ArgNode : TTSNode;
    Ident   : string ;
    EntNode : TTSNode;
    RecvFld : string ;
  begin
    if ANode.IsNull then Exit;
    K:= ANode.NodeType;

    { assignment node: the lhs base identifier is a WRITE. }
    if K = 'assignment' then
    begin
      LhsNode:= ANode.ChildByField('lhs');
      if not LhsNode.IsNull then
      begin
        BaseName:= LhsBaseIdent(LhsNode);
        { `Result.FField := x` and `Self.FField := x` ARE writes to FField.
          LhsBaseIdent peels to the LEFTMOST identifier, which is `result` or
          `self` -- neither is a field, so no write was recorded and the field
          was then reported "read but never written". Measured 2026-08-16: all
          three live findings on our own source were this exact shape, a record
          factory doing `Result.FActive := ...` (Project.OwnRoots.pas:157/182/
          194/209) -- 100% false on the only population there was.

          DELIBERATELY LIMITED TO `result` AND `self`. Crediting the rightmost
          member of any dotted lhs would mis-attribute `SomeOther.FField := x`
          -- another object's field that happens to share a name -- and silently
          suppress a genuine finding. These two receivers are the only ones that
          provably denote the object/record being constructed here, so the
          narrow rule is exact rather than merely safer.
          (2.8 PREC28-B: writes through another object ARE credited now, in CreditForeignWrites: 26 of 34 findings on
          the Studio data sources were such writes, so the genuine finding this kept was bought too dearly.) }
        if (BaseName = 'result') or (BaseName = 'self') then
        begin
          var MemberName: string:= LhsMemberIdent(LhsNode);
          if (MemberName <> '') and AFields.ContainsKey(MemberName) then BaseName:= MemberName;
        end
        { `pChild.FParent := x` -- a parameter or local DECLARED AS THIS CLASS is
          another instance of it, so this is a write to this class's field.
          Same exactness as `self`: the receiver's declared type is checked, so
          `pNode.FParent := x` with pNode of another class still credits
          nothing. Only the direct `<var>.<field>` shape. }
        else if Assigned(SameClassVars) and SameClassVars.ContainsKey(BaseName)
                and (LhsNode.NodeType = 'exprDot')
                and (LhsNode.ChildByField('lhs').NodeType = 'identifier') then
        begin
          var OtherMember: string:= LhsMemberIdent(LhsNode);
          if (OtherMember <> '') and AFields.ContainsKey(OtherMember) then BaseName:= OtherMember;
        end;
        if (BaseName <> '') and AFields.ContainsKey(BaseName) then
        begin
          if AWrites.TryGetValue(BaseName, Cnt) then AWrites[BaseName]:= Cnt + 1
          else AWrites.Add(BaseName, 1);
        end;
        { Still walk the rhs for reads, but also walk non-base parts of lhs
          (e.g. index expressions like FField[FIndex] := x -- FIndex is a read). }
      end;
      { Walk all children (rhs, complex lhs parts) as reads. }
      for I:= 0 to ANode.NamedChildCount - 1 do
        ClassifyRefs(ANode.NamedChild(I), AFields, AReads, AWrites, AInArgPos);
      Exit;
    end;

    { Call expression: arguments are passed potentially as var/out. Treat all
      field identifiers that appear as direct argument expressions as writes
      (conservative -- avoids FP when callee modifies through a var param). }
    if K = 'exprCall' then
    begin
      ArgsNode:= ANode.ChildByField('args');
      if not ArgsNode.IsNull then
      begin
        for I:= 0 to ArgsNode.NamedChildCount - 1 do
        begin
          ArgNode:= ArgsNode.NamedChild(I);
          { Walk the argument itself with AInArgPos=True. }
          ClassifyRefs(ArgNode, AFields, AReads, AWrites, True);
        end;
      end;
      { `FRec.Method(...)` MUTATES FRec. Credit the write before walking the
        callee expression, which would otherwise record only a read. }
      EntNode:= ANode.ChildByField('entity');
      RecvFld:= CallReceiverField(EntNode, AFields);
      if RecvFld <> '' then
      begin
        if AWrites.TryGetValue(RecvFld, Cnt) then AWrites[RecvFld]:= Cnt + 1
        else AWrites.Add(RecvFld, 1);
      end;
      { Walk entity (the callee expression) as normal read context. }
      ClassifyRefs(EntNode, AFields, AReads, AWrites, False);
      Exit;
    end;

    { Statement-level paren-less member call: `FRec.Reset;`. There is no
      exprCall node for it -- the statement's first named child is the exprDot
      itself -- so the branch above never sees it. }
    if K = 'statement' then
    begin
      if ANode.NamedChildCount > 0 then
      begin
        RecvFld:= CallReceiverField(ANode.NamedChild(0), AFields);
        if RecvFld <> '' then
        begin
          if AWrites.TryGetValue(RecvFld, Cnt) then AWrites[RecvFld]:= Cnt + 1
          else AWrites.Add(RecvFld, 1);
        end;
      end;
      for I:= 0 to ANode.NamedChildCount - 1 do
        ClassifyRefs(ANode.NamedChild(I), AFields, AReads, AWrites, AInArgPos);
      Exit;
    end;

    { Plain identifier: read if not already handled as an lhs base. }
    if K = 'identifier' then
    begin
      Ident:= LowerCase(Trim(NodeStr(ANode)));
      if (Ident <> '') and AFields.ContainsKey(Ident) then
      begin
        if AInArgPos then
        begin
          { In argument position -> conservative write. }
          if AWrites.TryGetValue(Ident, Cnt) then AWrites[Ident]:= Cnt + 1
          else AWrites.Add(Ident, 1);
        end
        else
        begin
          { Regular read. }
          if AReads.TryGetValue(Ident, Cnt) then AReads[Ident]:= Cnt + 1
          else AReads.Add(Ident, 1);
        end;
      end;
      Exit;
    end;

    { Default: recurse into all named children. }
    for I:= 0 to ANode.NamedChildCount - 1 do
      ClassifyRefs(ANode.NamedChild(I), AFields, AReads, AWrites, AInArgPos);
  end;

  { Per-class info collected during the class-collection pass. }
  type
    TClassInfo = record
      NameLower: string         ;
      Fields   : TList<TFieldInfo>;
    end;

  { Collect all classes from the unit interface section. Returns a list of
    TClassInfo records (caller owns the lists inside). Skips form-like classes
    and classes with no qualifying private fields. }
  procedure CollectClasses(const ARoot: TTSNode;  // dl:ok deep-nesting@bf13 -- REVIEWED 2026-11-21 SLZ-S04: 6 deep; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    AClasses: TList<TClassInfo>);
  var
    I       : Integer;
    J       : Integer;
    NameN   : TTSNode;
    TypeWN  : TTSNode;
    ClassN  : TTSNode;
    ClassName: string;
    Fields  : TList<TFieldInfo>;
    CI      : TClassInfo;
  begin
    if ARoot.IsNull then Exit;
    { Walk the entire tree to find all declType nodes. }
    if ARoot.NodeType = 'declType' then
    begin
      NameN:= ARoot.ChildByField('name');
      TypeWN:= ARoot.ChildByField('type');
      if (not NameN.IsNull) and (not TypeWN.IsNull) then
      begin
        { The type wrapper may be a declClass directly, or contain one as a
          named child (for parameterised / wrapped forms). }
        ClassN:= Default(TTSNode);
        if TypeWN.NodeType = 'declClass' then ClassN:= TypeWN
        else
        begin
          for J:= 0 to TypeWN.NamedChildCount - 1 do
            if TypeWN.NamedChild(J).NodeType = 'declClass' then
            begin
              ClassN:= TypeWN.NamedChild(J);
              Break;
            end;
        end;
        if not ClassN.IsNull then
        begin
          if not ClassIsFormLike(ClassN) then
          begin
            ClassName:= LowerCase(Trim(NodeStr(NameN)));
            if ClassName <> '' then
            begin
              Fields:= TList<TFieldInfo>.Create;
              try
                CollectPrivateFields(ClassN, Fields);
                if Fields.Count > 0 then
                begin
                  CI.NameLower:= ClassName;
                  CI.Fields   := Fields;
                  AClasses.Add(CI);
                  Fields:= nil; { ownership transferred to AClasses -- do not free }
                end;
              finally
                Fields.Free;
              end;
            end;
          end;
        end;
      end;
      { Recurse into nested type declarations. }
      for I:= 0 to ARoot.NamedChildCount - 1 do
        CollectClasses(ARoot.NamedChild(I), AClasses);
      Exit;
    end;
    for I:= 0 to ARoot.NamedChildCount - 1 do
      CollectClasses(ARoot.NamedChild(I), AClasses);
  end;

  { Walk all defProc nodes and accumulate reads/writes for each known class. }
  procedure ProcessDefProcs(const ARoot: TTSNode;  // dl:ok deep-nesting@796b -- REVIEWED 2026-11-21 SLZ-S04: 7 deep; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    AClassMap: TDictionary<string, Integer>;
    AClassList: TList<TClassInfo>;
    const AReadMaps, AWriteMaps: TArray<TDictionary<string, Integer>>;
    const AFieldMaps: TArray<TDictionary<string, Boolean>>);
  var
    I       : Integer;
    HdrNode : TTSNode;
    NameN   : TTSNode;
    FullName: string ;
    DotPos  : Integer;
    ClsName : string ;
    ClsIdx  : Integer;
  begin
    if ARoot.IsNull then Exit;
    if ARoot.NodeType = 'defProc' then
    begin
      HdrNode:= ARoot.ChildByField('header');
      if not HdrNode.IsNull then
      begin
        NameN:= HdrNode.ChildByField('name');
        if not NameN.IsNull then
        begin
          FullName:= LowerCase(Trim(NodeStr(NameN)));
          DotPos:= LastDelimiter('.', FullName);
          if DotPos > 0 then
          begin
            ClsName:= Copy(FullName, 1, DotPos - 1);
            if AClassMap.TryGetValue(ClsName, ClsIdx) then
            begin
              { Walk the entire defProc body to classify field refs. }
              var BodyN: TTSNode:= ARoot.ChildByField('body');
              var Vars: TRoutineVarTable:= TRoutineVarTable.Build(ARoot, Src, True);
              SameClassVars:= TDictionary<string, Boolean>.Create;
              try
                for var V:= 0 to Vars.Count - 1 do
                  if SameText(Vars.Get(V).TypeText, ClsName) then
                    SameClassVars.AddOrSetValue(Vars.Get(V).Name, True);
                ClassifyRefs(BodyN, AFieldMaps[ClsIdx],
                  AReadMaps[ClsIdx], AWriteMaps[ClsIdx], False);
              finally
                FreeAndNil(SameClassVars);
                Vars.Free;
              end;
            end;
          end;
        end;
      end;
      { Recurse into nested defProcs (local procedures). }
      for I:= 0 to ARoot.NamedChildCount - 1 do
        ProcessDefProcs(ARoot.NamedChild(I), AClassMap, AClassList,
          AReadMaps, AWriteMaps, AFieldMaps);
      Exit;
    end;
    for I:= 0 to ARoot.NamedChildCount - 1 do
      ProcessDefProcs(ARoot.NamedChild(I), AClassMap, AClassList,
        AReadMaps, AWriteMaps, AFieldMaps);
  end;

  { A property whose write specifier IS a field (`write FX`) writes that field every
    time the property is assigned -- from any unit, so it cannot be seen in the
    defProcs. Credit one write to the field. A `write SetX` accessor is left to the
    defProc scan of SetX; a read-only property credits nothing. AClsIdx = -1 until a
    known class is entered. }
  procedure CreditPropertyFieldWrites(const ANode: TTSNode;
    AClassMap: TDictionary<string, Integer>;
    const AWriteMaps: TArray<TDictionary<string, Integer>>;
    const AFieldMaps: TArray<TDictionary<string, Boolean>>; AClsIdx: Integer);
  var
    I     : Integer;
    Idx   : Integer;
    SNode : TTSNode;
    SName : string ;
    Cnt   : Integer;
  begin
    if ANode.IsNull then Exit;
    Idx:= AClsIdx;
    if ANode.NodeType = 'declType' then
    begin
      if not AClassMap.TryGetValue(LowerCase(Trim(NodeStr(ANode.ChildByField('name')))), Idx) then
        Idx:= -1;
    end
    else if (ANode.NodeType = 'declProp') and (Idx >= 0) then
    begin
      SNode:= ANode.ChildByField('setter');
      if not SNode.IsNull then
      begin
        SName:= LowerCase(Trim(NodeStr(SNode)));
        if AFieldMaps[Idx].ContainsKey(SName) then
        begin
          Cnt:= 0;
          AWriteMaps[Idx].TryGetValue(SName, Cnt);
          AWriteMaps[Idx].AddOrSetValue(SName, Cnt + 1);
        end;
      end;
      Exit;
    end;
    for I:= 0 to ANode.NamedChildCount - 1 do
      CreditPropertyFieldWrites(ANode.NamedChild(I), AClassMap, AWriteMaps, AFieldMaps, Idx);
  end;

  { 152b DC: `TGreet(LOld).FReplaced := True` writes TGreet.FReplaced -- a hard
    cast names the receiver's class exactly, and a private field is reachable
    from any routine of this unit, so the write may sit in ANOTHER class's
    method (where ProcessDefProcs never looks). Walks the whole tree; credits
    only the direct `<Class>(<one arg>).<field> :=` shape whose <Class> is a
    collected class owning <field>, so a cast to another class credits that
    class, never a same-named field elsewhere.
    (docs\INBOX-referenced-never-set-cast-write.md; guard DLTester DLT.D2b1.DcFp152b.) }
  procedure CreditCastFieldWrites(const ANode: TTSNode;
    AClassMap: TDictionary<string, Integer>;
    const AWriteMaps: TArray<TDictionary<string, Integer>>;
    const AFieldMaps: TArray<TDictionary<string, Boolean>>);
  var
    I     : Integer;
    Idx   : Integer;
    Cnt   : Integer;
    LhsN  : TTSNode;
    CastN : TTSNode;
    EntN  : TTSNode;
    ArgsN : TTSNode;
    Member: string ;
  begin
    if ANode.IsNull then Exit;
    if ANode.NodeType = 'assignment' then
    begin
      LhsN:= ANode.ChildByField('lhs');
      if (not LhsN.IsNull) and (LhsN.NodeType = 'exprDot') then
      begin
        CastN:= LhsN.ChildByField('lhs');
        if (not CastN.IsNull) and (CastN.NodeType = 'exprCall') then
        begin
          EntN := CastN.ChildByField('entity');
          ArgsN:= CastN.ChildByField('args');
          Member:= LhsMemberIdent(LhsN);
          var IsCastShape: Boolean:= (not EntN.IsNull) and (EntN.NodeType = 'identifier')
            and (not ArgsN.IsNull) and (ArgsN.NamedChildCount = 1);
          if IsCastShape and (Member <> '')
             and AClassMap.TryGetValue(LowerCase(Trim(NodeStr(EntN))), Idx)
             and AFieldMaps[Idx].ContainsKey(Member) then
          begin
            Cnt:= 0;
            AWriteMaps[Idx].TryGetValue(Member, Cnt);
            AWriteMaps[Idx].AddOrSetValue(Member, Cnt + 1);
          end;
        end;
      end;
    end;
    for I:= 0 to ANode.NamedChildCount - 1 do
      CreditCastFieldWrites(ANode.NamedChild(I), AClassMap, AWriteMaps, AFieldMaps);
  end;

  { Credit every direct `Result.<field> :=` below ANode to AWrites when <field>
    is in AFields. Stops at a nested routine or an anonymous method: each has
    its OWN Result (CreditResultFieldWrites visits a nested routine itself). }
  procedure CreditResultMembers(const ANode: TTSNode;
    AFields: TDictionary<string, Boolean>; AWrites: TDictionary<string, Integer>);
  var
    I     : Integer;
    Cnt   : Integer;
    LhsN  : TTSNode;
    Member: string ;
  begin
    if ANode.IsNull or (ANode.NodeType = 'defProc') or (ANode.NodeType = 'lambda') then Exit;
    if ANode.NodeType = 'assignment' then
    begin
      LhsN:= ANode.ChildByField('lhs');
      if (not LhsN.IsNull) and (LhsN.NodeType = 'exprDot')
         and (LhsN.ChildByField('lhs').NodeType = 'identifier')
         and SameText(Trim(NodeStr(LhsN.ChildByField('lhs'))), 'Result') then
      begin
        Member:= LhsMemberIdent(LhsN);
        if (Member <> '') and AFields.ContainsKey(Member) then
        begin
          if AWrites.TryGetValue(Member, Cnt) then AWrites[Member]:= Cnt + 1
          else AWrites.Add(Member, 1);
        end;
      end;
    end;
    for I:= 0 to ANode.NamedChildCount - 1 do
      CreditResultMembers(ANode.NamedChild(I), AFields, AWrites);
  end;

  { A FACTORY write: `Result.<field> := x` in a function whose declared return
    type is a collected class owning <field>, written OUTSIDE that class's own
    methods -- another class's method or a plain routine of this unit (the field
    is private, so unit code may set it). ProcessDefProcs walks only the class's
    own methods, so such a field was reported "read but never written" (v167
    TAILS167B B4: TDataModuleReport.FKind set by TDataModuleModel.Build;
    Charts.MemberAccess's FShowWrite set by CollectMemberAccess). Exact for the
    same reason as the cast credit: Result is the routine's own result and its
    declared type names the class, so a same-named field of another class is
    never credited. Walks the whole tree. }
  procedure CreditResultFieldWrites(const ANode: TTSNode;
    AClassMap: TDictionary<string, Integer>;
    const AWriteMaps: TArray<TDictionary<string, Integer>>;
    const AFieldMaps: TArray<TDictionary<string, Boolean>>);
  var
    I   : Integer;
    Idx : Integer;
    HdrN: TTSNode;
    TyN : TTSNode;
    Ty  : string ;
  begin
    if ANode.IsNull then Exit;
    if ANode.NodeType = 'defProc' then
    begin
      HdrN:= ANode.ChildByField('header');
      TyN:= if HdrN.IsNull then HdrN else HdrN.ChildByField('type');
      Ty:= if TyN.IsNull then '' else LowerCase(Trim(NodeStr(TyN)));
      Ty:= Copy(Ty, LastDelimiter('.', Ty) + 1, MaxInt);
      if (Ty <> '') and AClassMap.TryGetValue(Ty, Idx) then
        CreditResultMembers(ANode.ChildByField('body'), AFieldMaps[Idx], AWriteMaps[Idx]);
    end;
    for I:= 0 to ANode.NamedChildCount - 1 do
      CreditResultFieldWrites(ANode.NamedChild(I), AClassMap, AWriteMaps, AFieldMaps);
  end;

  { ^T, PName or Pointer: asked for each declaration of a called name, so no regex. }
  function IsPointerName(const AType: string): Boolean;
  begin
    Result:= AType.StartsWith('^') or (AType = 'Pointer') or (Length(AType) > 1) and (AType[1] = 'P') and CharInSet(AType[2], ['A'..'Z']);
  end;

  { Every routine of this name in reach takes argument AIndex by value or as const, and there is one. The order of the rows
    does not matter: one that may write decides. }
  function DeclaredOnlyReads(const AName: string; AIndex: Integer): Boolean;
  begin
    Result:= False;
    for var Index: ISymbolStore in [AStore, ALibStore] do
      if Index <> nil then
        for var Sym: TSymbol in BareInReach(Index, if Index = AStore then AFileId else 0, Index.FindSymbolsByNameAnyCase(AName)) do
        begin
          if Sym.Kind not in [skMethod, skFunction, skProcedure] then Exit(False);
          var Params: TArray<TParamPart>:= ParseSignatureParams(Sym.Signature);
          if AIndex > High(Params) then Continue; { an overload with fewer parameters }
          if MatchText(Params[AIndex].Modifier, ['var', 'out']) or (Params[AIndex].TypeText = '')
             or IsPointerName(Params[AIndex].TypeText) then Exit(False);
          Result:= True;
        end;
  end;
  { 2.9 GUARDS28: the routine ACall runs takes argument AIndex by value or as const, in every declaration of its name the file
    can mean, so the call cannot write it. A character array goes by its address into a pointer; FreeAndNil declares const and
    clears what it gets. }
  function CallOnlyReads(const ACall: TTSNode; AIndex: Integer): Boolean;
  begin
    Result:= False;
    var Entity: TTSNode:= ACall.ChildByField('entity');
    if Entity.NodeType <> 'identifier' then Exit;
    var Name: string:= Trim(NodeStr(Entity));
    if MatchText(Name, ['Write', 'WriteLn', 'Length', 'High', 'Low', 'SizeOf', 'Ord', 'Assigned']) then Exit(True);
    if SameText(Name, 'FreeAndNil') then Exit;
    var Asked: string:= LowerCase(Name) + ' ' + IntToStr(AIndex);
    if not OnlyReads.TryGetValue(Asked, Result) then
    begin
      Result:= DeclaredOnlyReads(Name, AIndex);
      OnlyReads.Add(Asked, Result);
    end;
  end;

  { 2.8 PREC28-B: a private field is visible in its whole unit, so any code of the unit may write it: another class
    (`FTree.FLock := True`, `Inc(Conn.FCount)`), a descendant (`FClosed := True` in a class that has no field of that
    name) or a unit routine inside `with`. ProcessDefProcs sees only the methods of the declaring class; this walk
    credits the rest. A bare name in a method of a class that declares the field is that class's own and is left to
    ProcessDefProcs. A qualified target is credited to the declared class of its receiver when that is a class of the
    unit with the field, else to every class of the unit with that field: which one is meant needs types, and a missed report is better than a wrong one. }
  procedure CreditForeignWrites(const ANode: TTSNode; AClassMap: TDictionary<string, Integer>;
    const AWriteMaps: TArray<TDictionary<string, Integer>>; const AFieldMaps: TArray<TDictionary<string, Boolean>>; AOwner, AResult: Integer);

    { `Result.FKind := x` with the field in the class the function returns: CreditResultFieldWrites knows whose it is. }
    function IsOwnResultField(const ADot: TTSNode): Boolean;
    begin
      Result:= (AResult >= 0) and SameText(Trim(NodeStr(ADot.ChildByField('lhs'))), 'result')
        and AFieldMaps[AResult].ContainsKey(LhsMemberIdent(ADot));
    end;

    procedure CreditAll(const AField: string);
    begin
      for var C:= 0 to High(AFieldMaps) do
        if AFieldMaps[C].ContainsKey(AField) then
        begin
          var Cnt: Integer:= 0;
          AWriteMaps[C].TryGetValue(AField, Cnt);
          AWriteMaps[C].AddOrSetValue(AField, Cnt + 1);
        end;
    end;

    { `pNode.FParent`: the class of the unit pNode is declared as in the routine around ADot; `TOther(pObj).FFlag`: the
      class of the cast. -1 when it is no class of the unit with that field. }
    function ClassOfReceiver(const ADot: TTSNode): Integer;
    begin
      Result:= -1;
      var Rec: TTSNode:= ADot.ChildByField('lhs');
      if Rec.IsNull then Exit;
      if (Rec.NodeType = 'exprCall') and not Rec.ChildByField('args').IsNull and (Rec.ChildByField('args').NamedChildCount = 1) then
      begin
        if not AClassMap.TryGetValue(LowerCase(Trim(NodeStr(Rec.ChildByField('entity')))), Result) then Exit(-1);
        if not AFieldMaps[Result].ContainsKey(LhsMemberIdent(ADot)) then Result:= -1;
        Exit;
      end;
      if Rec.NodeType <> 'identifier' then Exit;
      var Routine: TTSNode:= ADot;
      while not Routine.IsNull and (Routine.NodeType <> 'defProc') do Routine:= Routine.Parent;
      if Routine.IsNull then Exit;
      var Hit: TMatch:= TRegEx.Match(NodeStr(Routine), '\b' + TRegEx.Escape(Trim(NodeStr(Rec))) + '\b(?:\s*,\s*\w+)*\s*:\s*(\w+)\s*[;)=]', [roIgnoreCase]);
      if not Hit.Success or not AClassMap.TryGetValue(LowerCase(Hit.Groups[1].Value), Result) then Exit(-1);
      if not AFieldMaps[Result].ContainsKey(LhsMemberIdent(ADot)) then Result:= -1;
    end;

    procedure CreditMember(const ADot: TTSNode);
    begin
      var Field: string:= LhsMemberIdent(ADot);
      var Target: Integer:= ClassOfReceiver(ADot);
      if Target < 0 then
        CreditAll(Field)
      else
      begin
        var Cnt: Integer:= 0;
        AWriteMaps[Target].TryGetValue(Field, Cnt);
        AWriteMaps[Target].AddOrSetValue(Field, Cnt + 1);
      end;
    end;

    { Every member name on the way of the target: `A.FB.FC[I] := V` writes into FB as well as FC. }
    procedure CreditTarget(const ATarget: TTSNode);
    begin
      var Cur: TTSNode:= ATarget;
      while not Cur.IsNull do
      begin
        if Cur.NodeType = 'identifier' then
        begin
          var Bare: string:= LowerCase(Trim(NodeStr(Cur)));
          if (AOwner < 0) or not AFieldMaps[AOwner].ContainsKey(Bare) then CreditAll(Bare);
          Exit;
        end;
        if Cur.NodeType = 'exprDot' then
        begin
          if not IsOwnResultField(Cur) then CreditMember(Cur);
          Cur:= Cur.ChildByField('lhs');
        end
        else if Cur.NamedChildCount > 0 then
          Cur:= if (Cur.NodeType = 'exprUnary') then Cur.NamedChild(Cur.NamedChildCount - 1) else Cur.NamedChild(0)
        else
          Exit;
      end;
    end;

    { `with FSlots[I] do Calls := 0` writes into the storage of the field }
    procedure CreditWithElement(const AWith: TTSNode);
    begin
      var Hit: TMatch:= TRegEx.Match(NodeStr(AWith), '^with\s+(?:Self\.)?(\w+)\s*\[[^\]]*\]\s*do\b[\s\S]*?:=', [roIgnoreCase]);
      if Hit.Success then CreditAll(LowerCase(Hit.Groups[1].Value));
    end;

  begin
    if ANode.IsNull then Exit;
    var Owner: Integer:= AOwner;
    var ResIdx: Integer:= AResult;
    if ANode.NodeType = 'defProc' then  // dl:ok string-if-chain@4ec9 -- REVIEWED 2026-12-25 INT28: each branch reads another shape of node
    begin
      var HdrN: TTSNode:= ANode.ChildByField('header');
      if not HdrN.IsNull then
      begin
        if HdrN.ChildByField('type').IsNull or not AClassMap.TryGetValue(LowerCase(Trim(NodeStr(HdrN.ChildByField('type')))), ResIdx) then ResIdx:= -1;
        var Full: string:= LowerCase(Trim(NodeStr(HdrN.ChildByField('name'))));
        var Dot: Integer:= LastDelimiter('.', Full);
        if (Dot > 0) and not AClassMap.TryGetValue(Copy(Full, 1, Dot - 1), Owner) then Owner:= -1;
      end;
    end
    else if ANode.NodeType = 'assignment' then
      CreditTarget(ANode.ChildByField('lhs'))
    else if ANode.NodeType = 'with' then
      CreditWithElement(ANode)
    else if ANode.NodeType = 'exprCall' then
    begin
      var ArgsN: TTSNode:= ANode.ChildByField('args');
      if not ArgsN.IsNull then
        for var A:= 0 to ArgsN.NamedChildCount - 1 do
          if not CallOnlyReads(ANode, A) then CreditTarget(ArgsN.NamedChild(A));
    end;
    for var I:= 0 to ANode.NamedChildCount - 1 do
      CreditForeignWrites(ANode.NamedChild(I), AClassMap, AWriteMaps, AFieldMaps, Owner, ResIdx);
  end;

  { 2.9: a line of the unit that is no comment sets AField by its bare name (a nested routine, a with block, a method of a
    class the walk did not join), or an attribute stands before the field: a container sets it. A write in a method of another
    class that has a field of the same name is a write of that field; [Weak], [Unsafe] and [Volatile] set nothing. }
  function SetElsewhere(const AField: TFieldInfo; AClass: Integer; const AClassMap: TDictionary<string, Integer>;
    const AFieldMaps: TArray<TDictionary<string, Boolean>>): Boolean;
  const
    NO_CONTAINER = '^\s*\[\s*(?:Weak|Unsafe|Volatile)(?:\s*,\s*(?:Weak|Unsafe|Volatile))*\s*\]';

    { 2.12: FLock.EnterWriteLock, FCount[I].Increment and no test for nil anywhere: a record that its own methods start. An
      object nobody creates would have failed at the first such call; one the code tests for nil is a finding as before. A
      record of this unit is judged before, by the calls that can write it: Result := FGate.Count only reads. }
    function StartedByItsMethod(const AName, ADecl: string): Boolean;
    begin
      var Source: string:= TSourcePage.ByteText(PF.RawSrc);
      var OwnType: TMatch:= TRegEx.Match(ADecl, ':\s*(\w+)\s*;');
      if OwnType.Success and TRegEx.IsMatch(Source, '^\s*' + OwnType.Groups[1].Value + '\s*=\s*(?:packed\s+)?record\b', [roIgnoreCase, roMultiLine]) then Exit(False);
      var Field : string:= '(?<![\w.])' + TRegEx.Escape(AName) + '\b';
      Result:= TRegEx.IsMatch(Source, '^(?:(?!//).)*?' + Field + '(?:\s*\[[^\]\r\n]*\])?\s*\.\s*(?!(?:Free|Destroy|DisposeOf)\b)\w', [roIgnoreCase, roMultiLine])
        and not TRegEx.IsMatch(Source, 'Assigned\s*\(\s*' + Field + '|' + Field + '\s*(?:=|<>)\s*nil\b', [roIgnoreCase]);
    end;

    { from the root down to the write at byte AAt: the method on the way tells the class }
    function WritesOwnField(AAt: Integer): Boolean;
    begin
      Result:= False;
      var Node: TTSNode:= PF.Tree.RootNode;
      while not Node.IsNull do
      begin
        if (Node.NodeType = 'defProc') and not Node.ChildByField('header').IsNull then
        begin
          var Full: string:= LowerCase(Trim(NodeStr(Node.ChildByField('header').ChildByField('name'))));
          var Other: Integer;
          if (LastDelimiter('.', Full) > 0) and AClassMap.TryGetValue(Copy(Full, 1, LastDelimiter('.', Full) - 1), Other) then
            Exit((Other <> AClass) and AFieldMaps[Other].ContainsKey(AField.NameLower));
        end;
        var Next: TTSNode:= Default(TTSNode);
        for var I: Integer:= 0 to Node.NamedChildCount - 1 do
          if (Integer(Node.NamedChild(I).StartByte) <= AAt) and (Integer(Node.NamedChild(I).EndByte) > AAt) then Next:= Node.NamedChild(I);
        Node:= Next;
      end;
    end;

  begin
    var LDecl: TTSNode:= AField.DeclNode.Parent;
    var LAttr: string:= '';
    if StartsStr('[', Trim(NodeStr(LDecl))) then LAttr:= NodeStr(LDecl)
    else if not LDecl.PrevNamedSibling.IsNull and ContainsText(LDecl.PrevNamedSibling.NodeType, 'attr') then
      LAttr:= NodeStr(LDecl.PrevNamedSibling);
    if (LAttr <> '') and not TRegEx.IsMatch(LAttr, NO_CONTAINER, [roIgnoreCase]) then Exit(True);
    Result:= False;
    for var LWrite: TMatch in TRegEx.Matches(TSourcePage.ByteText(PF.RawSrc),
      '^(?:(?!//).)*?(?<![\w.])(' + TRegEx.Escape(AField.NameLower) + ')(?:\s*\[[^\]\r\n]*\])*\s*:=', [roIgnoreCase, roMultiLine]) do
      if not WritesOwnField(LWrite.Groups[1].Index - 1) then Exit(True);
    Result:= StartedByItsMethod(AField.NameLower, NodeStr(LDecl));
  end;

  { Main referenced-never-set check. }
  procedure CheckReferencedNeverSet;
  var
    Classes   : TList<TClassInfo>                      ;
    ClassMap  : TDictionary<string, Integer>           ;
    FieldMaps : TArray<TDictionary<string, Boolean>>   ;
    ReadMaps  : TArray<TDictionary<string, Integer>>   ;
    WriteMaps : TArray<TDictionary<string, Integer>>   ;
    I      : Integer                                ;
    CI        : TClassInfo                             ;
    FI        : TFieldInfo                             ;
    ReadCnt   : Integer                                ;
    WriteCnt  : Integer                                ;
  begin
    Classes:= TList<TClassInfo>.Create;
    try
      CollectClasses(PF.Tree.RootNode, Classes);
      if Classes.Count = 0 then Exit;

      { Build class name -> index map and per-class field/read/write maps. }
      ClassMap:= TDictionary<string, Integer>.Create;
      SetLength(FieldMaps, Classes.Count);
      SetLength(ReadMaps,  Classes.Count);
      SetLength(WriteMaps, Classes.Count);
      try
        for I:= 0 to Classes.Count - 1 do
        begin
          CI:= Classes[I];
          ClassMap.AddOrSetValue(CI.NameLower, I);
          FieldMaps[I]:= TDictionary<string, Boolean>.Create;
          ReadMaps[I] := TDictionary<string, Integer>.Create;
          WriteMaps[I]:= TDictionary<string, Integer>.Create;
          for var Item in CI.Fields do
            FieldMaps[I].AddOrSetValue(Item.NameLower, True);
        end;

        { Walk all defProc nodes, classify refs for each class. }
        ProcessDefProcs(PF.Tree.RootNode, ClassMap, Classes,
          ReadMaps, WriteMaps, FieldMaps);
        CreditPropertyFieldWrites(PF.Tree.RootNode, ClassMap, WriteMaps, FieldMaps, -1);
        CreditCastFieldWrites(PF.Tree.RootNode, ClassMap, WriteMaps, FieldMaps);
        CreditResultFieldWrites(PF.Tree.RootNode, ClassMap, WriteMaps, FieldMaps);
        CreditForeignWrites(PF.Tree.RootNode, ClassMap, WriteMaps, FieldMaps, -1, -1);

        { Emit findings for fields with >= 1 read and 0 writes. }
        for I:= 0 to Classes.Count - 1 do
        begin
          CI:= Classes[I];
          for var LItem in CI.Fields do
          begin
            FI:= LItem;
            ReadCnt := 0;
            ReadMaps[I].TryGetValue(FI.NameLower, ReadCnt);
            WriteCnt:= 0;
            WriteMaps[I].TryGetValue(FI.NameLower, WriteCnt);
            if (ReadCnt > 0) and (WriteCnt = 0) and not AtTaken.ContainsKey(FI.NameLower) and not SetElsewhere(FI, I, ClassMap, FieldMaps) then
              EmitAt(FI.DeclNode, 'referenced-never-set',
                Format('Field "%s" is read but never written -- it always holds its zero value',
                  [Trim(NodeStr(FI.DeclNode))]));
          end;
        end;
      finally
        ClassMap.Free;
        for I:= 0 to Classes.Count - 1 do
        begin
          if Assigned(FieldMaps[I]) then FieldMaps[I].Free;
          if Assigned(ReadMaps[I])  then ReadMaps[I].Free;
          if Assigned(WriteMaps[I]) then WriteMaps[I].Free;
        end;
      end;
    finally
      for I:= 0 to Classes.Count - 1 do
        Classes[I].Fields.Free;
      Classes.Free;
    end;
  end;

var
  Seen   : TDictionary<string, Boolean>;
  Raw    : TArray<TLintFinding>        ;
  Deduped: TList<TLintFinding>         ;
  LF     : TLintFinding                ;
  Key    : string                      ;
begin
  Result:= nil;
  DfmHandlersRead:= False;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  for var R: TDcRule:= Low(TDcRule) to High(TDcRule) do { 2.5 PROFILECERT26: one keep decision per rule per file }
  begin
    W[R]:= (not Assigned(AKeep)) or AKeep(DC_RULE_IDS[R]);
    if W[R] then AtomicIncrement(GDcEntered[R]);
  end;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  ContractMethods:= TDictionary<string, Boolean>.Create;
  LocalFunctions := TDictionary<string, Boolean>.Create;
  AddrTaken      := TDictionary<string, Boolean>.Create;
  AtTaken        := TDictionary<string, Boolean>.Create;
  DeclTypes      := TDictionary<string, string >.Create;
  ZeroConsts     := TDictionary<string, Boolean>.Create;
  OnlyReads:= TDictionary<string, Boolean>.Create;
  SameClassVars  := nil;
  Reader         := nil;
  try
    { the type reader serves exception-constructed-but-not-raised, default-encoding-io and message-chain only }
    if Assigned(AStore) and (AFileId > 0)
       and (W[dcExceptionConstructedButNotRaised] or W[dcDefaultEncodingIo] or W[dcMessageChain]) then
    begin
      Reader:= TExprTypeReader.Create(AStore, ALibStore, AFileId, Src);
      if not Reader.Ready then FreeAndNil(Reader); { the enclosing finally frees a reader that is ready }
    end;
    { v0.74: unit-too-large (#6) -- one info finding when the unit exceeds
      AMaxUnitLines source lines (root node's last row). }
    if W[dcUnitTooLarge] and (AMaxUnitLines > 0) and Assigned(PF.Tree) then
    begin
      var ULines: Integer:= Integer(PF.Tree.RootNode.EndPoint.Row) + 1;
      if ULines > AMaxUnitLines then
      begin
        var UF: TLintFinding:= Default(TLintFinding);
        UF.RuleId  := 'unit-too-large';
        UF.Severity:= 'info';
        UF.Message := Format('Unit is %d lines (limit %d) -- consider splitting it into smaller units', [ULines, AMaxUnitLines]);
        UF.FilePath:= AFile;
        UF.StartLine:= 1;
        UF.StartCol:= 1;
        UF.EndLine:= 1;
        UF.EndCol:= 1;
        Findings.Add(UF);
      end;
    end;
    if W[dcLineTooLong] then AddLongLineFindings(Src, AFile, Findings);
    { v(2026-08-14): doc-orphan-block -- a managed facts block attached to NO
      declaration.

      WHY THIS IS A FILE-LEVEL RULE AND CANNOT BE A DOC RULE. doc-drift walks
      SYMBOLS and asks whether each one's block is current. An orphan block
      belongs to no symbol -- that is what makes it an orphan -- so a
      symbol-driven walk cannot reach it by construction. This is why a wide
      `document --apply` could stack four blocks above one declaration and every
      convergence gate still reported "nothing to document": the documenter
      neither rewrites nor removes what it cannot associate, and truthfully says
      it has no work. Measured 2026-08-14 on YADF at b65b2f9 -- pass B green on
      three projects while YADF.Options.pas carried a stacked pair.

      THE PREDICATE: between two consecutive `drag-lint:auto BEGIN` markers there
      must be at least one line of CODE. One declaration gets one managed block,
      so two blocks with nothing declared between them means the FIRST is
      unreachable -- it is the one reported, because it is the one to delete.

      DELIBERATELY CONSERVATIVE about what counts as code: any non-blank line
      that does not open with a comment token. The interior lines of a braced
      block comment therefore read as code and SUPPRESS the finding. That is a
      false negative, chosen over the false positive, because this rule exists to
      be believed -- a stacked block is a rare, specific corruption and a rule
      that cries wolf about ordinary comments would be turned off. }
    if W[dcDocOrphanBlock] then
    begin
      var Txt  : string          := HideTextBlocks(TEncoding.UTF8.GetString(Src));
      var SLine: TArray<string>  := Txt.Split([#13#10, #10]);
      var PrevB: Integer         := -1;
      for var LI:= 0 to High(SLine) do
      begin
        if Pos('drag-lint:auto BEGIN', SLine[LI]) = 0 then Continue;  // dl:ok pos-for-contains@3671 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        if PrevB >= 0 then
        begin
          var HasCode: Boolean:= False;
          for var J:= PrevB + 1 to LI - 1 do
          begin
            var T: string:= Trim(SLine[J]);
            if T = '' then Continue;
            if T.StartsWith('///') or T.StartsWith('//') or T.StartsWith('{')
               or T.StartsWith('(*') or T.StartsWith('*)') or T.StartsWith('}') then Continue;
            HasCode:= True;
            Break;
          end;
          if not HasCode then
          begin
            var OF_: TLintFinding:= Default(TLintFinding);
            OF_.RuleId  := 'doc-orphan-block';
            OF_.Severity:= 'warning';
            OF_.Message := Format('Managed facts block at line %d is attached to no declaration -- ' +
                                  'the next block starts at line %d with no code between. A previous ' +
                                  '--apply stacked it; delete this one.', [PrevB + 1, LI + 1]);
            OF_.FilePath:= AFile;
            OF_.StartLine:= PrevB + 1;
            OF_.StartCol:= 1;
            OF_.EndLine  := PrevB + 1;
            OF_.EndCol  := 1;
            Findings.Add(OF_);
          end;
        end;
        PrevB:= LI;
      end;
    end;
    { Pass 1: collect all declProc names with contract-binding directives. }
    if W[dcUnusedParameter] or W[dcBooleanFlagParameter] then CollectContractDecls(PF.Tree.RootNode);
    { Pass 1b: collect same-unit function names for function-result-ignored. }
    if W[dcFunctionResultIgnored] then CollectLocalFunctions(PF.Tree.RootNode);
    { Pass 1c: collect routines handed somewhere as values, for unused-parameter; the same walk fills AtTaken
      (fields under an at-sign), which referenced-never-set reads. }
    if W[dcUnusedParameter] or W[dcReferencedNeverSet] then CollectAddrTaken(PF.Tree.RootNode);
    { Pass 1c-bis: and the ones the preprocessor blanked out of the tree. }
    if W[dcUnusedParameter] then CollectAddrTakenFromDeadBranches(PF.Src, PF.RawSrc);
    { Pass 1d: declared types of fields/vars/params, for default-encoding-io. }
    if W[dcDefaultEncodingIo] then CollectDeclTypes(PF.Tree.RootNode);
    { Pass 1e: constants whose value is a literal zero, for division-by-zero-literal. }
    if W[dcDivisionByZeroLiteral] then CollectZeroConsts(PF.Tree.RootNode);
    { Pass 1f (1.67 FP-F1): source rows + generator-region flag, for commented-out-code; test-unit flag, for magic-literal. }
    if W[dcCommentedOutCode] or W[dcMagicLiteral] then
    begin
      var SrcText: string:= TEncoding.UTF8.GetString(Src);
      SrcRows:= SrcText.Split([#13#10, #10]);
      DbRadFile:= ContainsText(SrcText.Replace(' ', ''), DB_RAD_REGION_MARK);
      { FPFIX26-6: a support unit of a test project (unit Test.Helpers.X) holds test data as well }
      IsTestUnit:= TRegEx.IsMatch(SrcText, '(?im)^\s*unit\s+Tests?\.') or ContainsText(SrcText, '[Test]') or ContainsText(SrcText, '[TestFixture') or ContainsText(SrcText, 'TestFramework');
    end;
    { Pass 2: walk defProc bodies, ifElse, exprParens, comments, exprCall. }
    Visit(PF.Tree.RootNode);
    { Pass 3: referenced-never-set field def-use. }
    if W[dcReferencedNeverSet] then CheckReferencedNeverSet;
    { Pass 4: public-writable-field (#14, Fowler "Encapsulate Variable"). }
    if W[dcPublicWritableField] then CheckPublicWritableFields(PF.Tree.RootNode);
    Raw:= Findings.ToArray;
  finally
    Findings.Free;
    ContractMethods.Free;
    LocalFunctions.Free;
    AddrTaken.Free;
    AtTaken.Free;
    DeclTypes.Free;
    ZeroConsts.Free;
    OnlyReads.Free;
    Reader.Free;
  end;
  { De-duplicate by (RuleId, StartLine, StartCol). }
  Seen:= TDictionary<string, Boolean>.Create;
  Deduped:= TList<TLintFinding>.Create;
  try
    for LF in Raw do
    begin
      Key:= LF.RuleId + ':' + IntToStr(LF.StartLine) + ':' + IntToStr(LF.StartCol);
      if not Seen.ContainsKey(Key) then
      begin
        Seen.Add(Key, True);
        Deduped.Add(LF);
      end;
    end;
    Result:= Deduped.ToArray;
  finally
    Deduped.Free;
    Seen.Free;
  end;
end;

end.
