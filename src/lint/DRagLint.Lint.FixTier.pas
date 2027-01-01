unit DRagLint.Lint.FixTier;

{ 2.4 DLAUTOFIX24 (owner ruling O-FP10): the TIER of every planned fix -- certain (a batch --fix --apply writes
  it), possible (one named safety net could not prove it; never written by a batch) or suggestion (the rule's fix
  is a design change; drag-lint only says what to do). Design: docs\lint\DESIGN-autofix-tiers.md.

  This unit holds the rule tables (suggestion rules and their texts, the overlap precedence) and the safety
  nets that run BEFORE a fixer is asked (TFixNets.PreReason): arm-evaluation, rtti-mapped, name-in-string,
  cross-project-referenced. The nets that run AFTER the fixers (no edit, deferred, declined, dropped) are
  decided by the --fix step in DRagLint.CLI from what the fixers returned; ReasonForUnfixed names them. }

interface

uses
  System.Classes
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.FixPlaceNotes
  ;

const
  /// <summary>Tier: every net passed and the fixer planned edits; a batch writes it.</summary>
  FIX_TIER_CERTAIN = 'certain';
  /// <summary>Tier: a fix is imaginable, but a named net could not prove it safe; never written by a batch.</summary>
  FIX_TIER_POSSIBLE = 'possible';
  /// <summary>Tier: the rule's fix is a design change; only the suggestion text is given.</summary>
  FIX_TIER_SUGGESTION = 'suggestion';
  /// <summary>Tier: the rule has no fix, or the row was superseded by another rule's fix of the same code.</summary>
  FIX_TIER_NONE = 'none';

  /// <summary>possible_reason: an IfThen() arm is not inert -- IfThen evaluates both arms, an if-expression one.</summary>
  REASON_ARM_EVALUATION = 'arm-evaluation';
  /// <summary>possible_reason: the result can differ from the old code's for some input -- a repair changes it on purpose (a bound,
  /// an exception, the time of a release), a rewrite is not proved to keep it at this place.</summary>
  REASON_RESULT_MAY_DIFFER = 'result-may-differ';
  /// <summary>possible_reason: the fix deletes a comment of several lines. The program stays the same; the text may be kept on purpose.</summary>
  REASON_TEXT_MAY_BE_WANTED = 'text-may-be-wanted';
  /// <summary>The rule whose blocks of several lines are possible / text-may-be-wanted; its comments of one line are certain.</summary>
  RULE_COMMENTED_OUT = 'commented-out-code';
  /// <summary>Said by every door that writes or offers, on request, a fix that is not certain.</summary>
  POSSIBLE_FIX_NOTE = ' (possible fix: the result can change for some input)';
  /// <summary>rules --json fix_tier: a batch writes the fix wherever its fixer makes one.</summary>
  RULE_TIER_AUTO = 'auto';
  /// <summary>possible_reason: the field or its class carries an attribute (RTTI / ORM mapping by name).</summary>
  REASON_RTTI_MAPPED = 'rtti-mapped';
  /// <summary>possible_reason: the old name is a whole string literal in the project ('Title').</summary>
  REASON_NAME_IN_STRING = 'name-in-string';
  /// <summary>possible_reason: a counterpart index names the symbol.</summary>
  REASON_CROSS_PROJECT_REFERENCED = 'cross-project-referenced';
  /// <summary>possible_reason: a project that compiles the unit could not be verified.</summary>
  REASON_CROSS_PROJECT_UNVERIFIED = 'cross-project-unverified';
  /// <summary>possible_reason: a project that compiles the unit has a stale index.</summary>
  REASON_CROSS_PROJECT_STALE = 'cross-project-stale';
  /// <summary>possible_reason: a binary form file names the symbol.</summary>
  REASON_DFM_REFERENCED = 'dfm-referenced';
  /// <summary>possible_reason: a text form file names the symbol in a row the index holds no reference for.</summary>
  REASON_DFM_UNINDEXED = 'dfm-unindexed';
  /// <summary>possible_reason: the field is read bare inside a with.</summary>
  REASON_WITH_BLOCK = 'with-block';
  /// <summary>possible_reason: unwith could not prove the with (refused, or the after-proof failed).</summary>
  REASON_RESOLVER_UNCERTAIN = 'resolver-uncertain';
  /// <summary>possible_reason: a statement shape the ifthen fixer declines (dcc could not take it).</summary>
  REASON_DCC_SHAPE = 'dcc-shape';
  /// <summary>possible_reason: the rename proof could not decide every occurrence.</summary>
  REASON_NOT_PROVED = 'not-proved';
  /// <summary>possible_reason: the rename proof needs the platform library and none was given.</summary>
  REASON_NO_LIBRARY = 'no-library';
  /// <summary>possible_reason: an edit no longer matches the file (stale index).</summary>
  REASON_STALE_EDIT = 'stale-edit';
  /// <summary>possible_reason: the fixer planned no edit and gave no narrower reason.</summary>
  REASON_DECLINED = 'declined';

  /// <summary>The rule whose non-inert IfThen arms are possible / arm-evaluation (owner ruling O1).</summary>
  RULE_IFTHEN_BOTH_BRANCHES = 'ifthen-both-branches';

/// <summary>True for the rules whose fix is a design change (raise-bare-exception, concat-in-loop,
/// mutable-global-variable): a batch never writes them.</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <returns>True when the rule is in the suggestion tier.</returns>
function IsSuggestionFixRule(const ARuleId: string): Boolean;

/// <summary>What to do instead, for a suggestion-tier rule.</summary>
/// <param name="ARuleId">The rule id.</param>
/// <returns>One sentence; '' for a rule outside the suggestion tier.</returns>
function SuggestionTextOf(const ARuleId: string): string;

/// <summary>The fix tier of a RULE, for `rules --json`.</summary>
/// <param name="ARuleId">The rule id.</param>
/// <param name="AFixable">True when the rule has a fix (IsFixableRule).</param>
/// <returns>auto (certain whenever the fixer plans edits), auto-guarded (certain only when its nets pass),
/// possible (the fix changes a result on purpose: written only when --fix-rule names the rule), resolver-certain (with-statement:
/// unwith proves each site), suggestion, or none.</returns>
function RuleFixTier(const ARuleId: string; AFixable: Boolean): string;

/// <summary>The rule whose fix wins where both fix the same code (2.1a of the design), for ALoserRule.</summary>
/// <param name="ALoserRule">The rule that yields.</param>
/// <returns>The winning rule ids; nil when the rule yields to none (first-wins, as before).</returns>
function FixPrecedenceWinners(const ALoserRule: string): TArray<string>;

/// <summary>AFindings with every finding of a precedence winner moved ahead of the rest, order kept otherwise,
/// so the fix pass meets the winner first.</summary>
/// <param name="AFindings">The findings handed to the fixers.</param>
/// <returns>The reordered copy.</returns>
function OrderByFixPrecedence(const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;

/// <summary>The possible_reason of a fixable finding whose fixer planned no edit and that no net marked.</summary>
/// <param name="AFinding">The finding (NoFixReason, when the rule set it, wins).</param>
/// <param name="ANamingRule">True when the rule is a naming rename (IsNamingFixRule).</param>
/// <returns>A reason code; never ''.</returns>
function ReasonForUnfixed(const AFinding: TLintFinding; ANamingRule: Boolean): string;

/// <summary>The possible_reason code of a naming refusal note ("refused [no-library]: ...").</summary>
/// <param name="ANote">One refusal note of BuildNamingFixEdits.</param>
/// <returns>no-library or not-proved.</returns>
function ReasonOfRefusal(const ANote: string): string;

/// <summary>The possible_reason code of a dropped multi-project rename.</summary>
/// <param name="ADropReason">TTargetPlan.Reason of a dropped plan.</param>
/// <returns>cross-project-stale or cross-project-unverified.</returns>
function ReasonOfDroppedRename(const ADropReason: string): string;

/// <summary>The sentence ifthen-both-branches appends to its message where an IfThen arm dereferences what the
/// condition guards (owner ruling O1: a possible access violation, not only a style point).</summary>
/// <param name="AFinding">An ifthen-both-branches finding (its span is one IfThen(...) call on one line).</param>
/// <returns>' Here ...' (with a leading space), or '' when the arms do not dereference the guarded name, the
/// finding has a sidecar fix (identical arms) or the file cannot be read.</returns>
function IfThenGuardNote(const AFinding: TLintFinding): string;


type
  /// <summary>The tier of one --fix row.</summary>
  TFixTierRow = record
    /// <summary>FIX_TIER_*.</summary>
    Tier: string;
    /// <summary>The REASON_* code of a possible row; '' otherwise.</summary>
    Reason: string;
    /// <summary>The rule whose fix of the same code wins over this row's (2.1a); '' otherwise.</summary>
    SupersededBy: string;
  end;

  /// <summary>The tier of every row of one --fix run, keyed by FixTierKey.</summary>
  /// <remarks>Reference-counted: the --fix step of DRagLint.CLI holds it across its many exits.</remarks>
  IFixTierBook = interface
    ['{5E0B7E1C-8C4A-4F1D-9C1B-2D6A0F4B7A31}']
    /// <summary>Sets the row of AKey (a later Mark replaces an earlier one).</summary>
    /// <param name="AKey">FixTierKey of the finding.</param>
    /// <param name="ATier">FIX_TIER_*.</param>
    /// <param name="AReason">REASON_* for a possible row, else ''.</param>
    procedure Mark(const AKey, ATier, AReason: string);
    /// <summary>Marks AKey superseded by AWinner (tier none, no edit).</summary>
    /// <param name="AKey">FixTierKey of the loser.</param>
    /// <param name="AWinner">The winning rule id.</param>
    procedure Supersede(const AKey, AWinner: string);
    /// <summary>The row of AKey.</summary>
    /// <param name="AKey">FixTierKey.</param>
    /// <param name="ARow">Out: the row; Default when absent.</param>
    /// <returns>True when AKey was marked.</returns>
    function TryGet(const AKey: string; out ARow: TFixTierRow): Boolean;
  end;

/// <summary>The key of a finding in the tier book: FixOwnerKey and the column, so two findings of one rule on one line have
/// a row each.</summary>
/// <param name="AFinding">The finding.</param>
/// <returns>Lower-cased file, line, rule and column.</returns>
function FixTierKey(const AFinding: TLintFinding): string;

/// <summary>A new, empty tier book.</summary>
/// <returns>The book; freed with its last reference.</returns>
function NewFixTierBook: IFixTierBook;

type
  /// <summary>The safety nets that decide, before any fixer runs, that a finding's fix is only possible.</summary>
  /// <remarks>
  /// Reads files lazily and caches them for one --fix run; a counterpart store is only read (the caller owns it).
  /// Not thread-safe. Nets: arm-evaluation (ifthen-both-branches without a sidecar fix), and for the naming
  /// rules that rename a non-local symbol (field-name-prefix, const-casing, method-pascalcase, type-name-prefix):
  /// rtti-mapped (field-name-prefix only), name-in-string, cross-project-referenced -- the first that fails.
  /// </remarks>
  TFixNets = class
  strict private
    FStore: ISymbolStore;
    FFiles: TArray<string>;
    FCounterparts: TArray<ISymbolStore>;
    FLines: TObjectDictionary<string, TStringList>;
    FLiterals: TDictionary<string, Boolean>;
    FLinking: TStringList;  { the files with a directive that links an object file; nil = not looked for yet }
    FNotWritten: TNotWritten;
    FCppNames: TDictionary<string, Boolean>; { path|name of each EXTERNALSYM directive; the path alone: the file was read }
    function LinesOf(const APath: string): TStringList;
    function NameAt(const AFinding: TLintFinding): string;
    function IsAttributed(const AFinding: TLintFinding): Boolean;
    function SourcePaths: TArray<string>;
    function InStringLiteral(const AName: string): Boolean;
    function MayBeLinked(const APath: string): Boolean;
    function IsNamedForCpp(const AFinding: TLintFinding): Boolean;
    function NamedByCounterpart(const AName: string): Boolean;
  public
    /// <summary>Prepares the nets for one run.</summary>
    /// <param name="AStore">The run's index: the name-in-string net reads the string literals of every Pascal
    /// file it holds (nil: AFiles only).</param>
    /// <param name="AFiles">Files read beside the index's (the findings' own units).</param>
    /// <param name="ACounterparts">The counterpart indexes (--counterpart-db); may be empty.</param>
    constructor Create(const AStore: ISymbolStore; const AFiles: TArray<string>; const ACounterparts: TArray<ISymbolStore>);
    /// <summary>Frees the cached files.</summary>
    destructor Destroy; override;
    /// <summary>The reason a net refuses AFinding's fix before any fixer runs.</summary>
    /// <param name="AFinding">One finding of the --fix run.</param>
    /// <returns>A REASON_* code, or '' when every pre-fix net passes.</returns>
    function PreReason(const AFinding: TLintFinding): string;
    /// <summary>What to tell about the fixes PreReason held back because the result may differ.</summary>
    /// <param name="ARequested">The rule of --fix-rule, whose fixes are written all the same; '' for none.</param>
    /// <returns>One line per place, or one per rule when its fix is certain at no place; in the order asked.</returns>
    function NotWrittenLines(const ARequested: string): TArray<string>;
    /// <summary>How many fixes PreReason held back because the result may differ.</summary>
    /// <param name="ARequested">The rule of --fix-rule, which is not counted; '' for none.</param>
    /// <returns>The number of findings.</returns>
    function NotWrittenCount(const ARequested: string): Integer;
  end;

/// <summary>One line for each rule whose fixer left a place alone without saying why.</summary>
/// <param name="ABook">The tiers of the run, after the fixers.</param>
/// <param name="AFindings">The findings the run was asked to fix.</param>
/// <returns>nil when every possible row has a reason: its own, or one of AutofixRefusals.</returns>
/// <remarks>Read right after BuildAutofixEdits. The line names the first place and how many more there are.</remarks>
function UnexplainedLines(const ABook: IFixTierBook; const AFindings: TArray<TLintFinding>): TArray<string>;

/// <summary>Does a unit link an object file ({$L x.obj}, {$LINK x.obj})?</summary>
/// <param name="AText">The text of the unit.</param>
/// <returns>True when it has such a directive, in any branch and any case; not for the switch {$L+}.</returns>
/// <remarks>The linker looks the names of the object file up in the unit and in the units of its uses clauses, where no reference in
/// the source shows it.</remarks>
function LinksObjectFile(const AText: string): Boolean;

implementation

uses
  DRagLint.V280.CompilerNeeds,
  System.SysUtils
  , System.StrUtils
  , System.Math
  , System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.Lint.Autofix
  , DRagLint.Lint.CommentBlock
  , DRagLint.Lint.FixProof
  , DRagLint.Lint.FixPlace
  ;

const
  SUGGESTION_RULES: array[0..2] of string = ('raise-bare-exception', 'concat-in-loop', 'mutable-global-variable');
  SUGGESTION_TEXTS: array[0..2] of string = (
    'raise a class of its own (exceptions-sync generates it); --fix-line --fix-rule raise-bare-exception rewrites this one site',
    'build the text with a TStringBuilder (or collect the parts and string.Join them) instead of concatenating in the loop',
    'move the variable behind a function or a class var with an accessor, so its writers are named');
  { every fix here gives another result for some input; table with the input per rule: docs\lint\DESIGN-autofix-tiers.md }
  RESULT_CHANGING_RULES: array[0..56] of string = ('approx-constant', 'bare-except', 'begin-end-pair-not-in-finally', 'classname-string-compare',
    'collection-modified-in-loop', 'compare-result-equals-literal', 'constructor-call-on-instance', 'copy-paste-assignment',
    'create-inside-try', 'criticalsection-not-released', 'dataset-open-without-close', 'destructor-not-nil-safe',
    'destructor-without-override', 'dfm-password-edit-unmasked', 'exception-constructed-but-not-raised', 'field-by-name-in-loop',
    'field-created-not-freed', 'field-free-without-nil', 'fillchar-args-swapped', 'firedac-open-execsql-mismatch',
    'float-equality-comparison', 'free-then-nil-to-freeandnil', 'freeandnil-on-interface', 'gettickcount-wraparound', 'index-loop-to-for-in',
    'index-possibly-out-of-range', 'locale-sensitive-conversion', 'loop-off-by-one', 'loop-var-too-narrow', 'method-could-be-static',
    'mismatched-alloc-free', 'missing-begin-update', 'missing-const-param', 'missing-inherited-call', 'missing-inherited-ctor',
    'missing-inherited-dtor', 'not-comparison-precedence', 'not-in-precedence', 'off-by-one-count', 'outputdebugstring',
    'overflow-before-widening', 'parameter-type-too-wide', 'pos-arguments-swapped', 'public-field', 'redundant-field-init',
    'reraise-loses-stack', 'setfocus-in-formcreate', 'stream-position-not-reset', 'stream-read-result-ignored', 'suboptimal-math',
    'swap-without-temp', 'trivial-accessor', 'unprotected-object-free', 'unsafe-typecast-without-is', 'uppercase-compare-always-false',
    'uses-movable-to-implementation', 'uses-not-alphabetical');
  RESULT_CHANGING_MORE: array[0..4] of string = ('discarded-effect-free-result', 'virtual-never-overridden', 'win64-pointer-cast',
    'wrong-size-memory-op', 'xml-external-entities-enabled');
  { no program was compiled and run before and after the fix: the code did not compile, a new GUID, a cast proved by the types only }
  UNPROVEN_RULES: array[0..5] of string = ('enum-bare-read-scoped', 'inherited-bare', 'interface-without-guid', 'param-name-mismatch', 'redundant-cast',
    'unit-missing-from-uses');
  { the nets of the rename-backed rules that rename a symbol other units can see }
  { the names an object file can refer to }
  LINKED_NAME_RULES: array[0..1] of string = ('const-casing', 'method-pascalcase');
  LINKS_OBJECT_RE = '(\{|\(\*)\$L(INK)?\s';
  CPP_NAMED_RULES: array[0..2] of string = ('const-casing', 'method-pascalcase', 'type-name-prefix');
  CPP_NAME_RE = '(?:\{|\(\*)\$(?:EXTERNALSYM|NODEFINE)\s+(\w+)';
  WHY_CPP_NAME = 'a {$EXTERNALSYM} or {$NODEFINE} names it: the name belongs to a C header';
  WHY_LINKED = 'the unit, or one that uses it, links an object file, which can use the old name';
  GLOBAL_NAMING_RULES: array[0..3] of string = ('field-name-prefix', 'const-casing', 'method-pascalcase', 'type-name-prefix');
  GUARDED_TIER_RULES: array[0..8] of string = ('field-name-prefix', 'const-casing', 'method-pascalcase', 'type-name-prefix',
    'local-var-casing', 'manual-min-max', 'ifthen-to-if-expression', 'is-not-operator', 'identifier-case-mismatch');
  RULE_WITH = 'with-statement';
  RULE_FIELD_PREFIX = 'field-name-prefix';
  RULE_IFTHEN_BOTH = RULE_IFTHEN_BOTH_BRANCHES;
  RULE_IFTHEN_EXPR = 'ifthen-to-if-expression';
  { 2.1a precedence: loser -> winner (more specific first) }
  PRECEDENCE_LOSERS: array[0..1] of string = ('ifthen-to-if-expression', 'nonminimal-bool');
  PRECEDENCE_WINNERS: array[0..1] of string = ('manual-min-max', 'is-not-operator');
  TIER_AUTO_GUARDED = 'auto-guarded';
  TIER_RESOLVER_CERTAIN = 'resolver-certain';
  PASCAL_EXTS: array[0..3] of string = ('.pas', '.dpr', '.inc', '.dpk');
  LITERAL_NAME_RE ='''([A-Za-z_][A-Za-z0-9_]*)''';
  { the guard of an IfThen condition: Assigned(X), X <> nil, nil <> X -- group 1 is X }
  GUARD_RES: array[0..2] of string = ('^\s*Assigned\s*\(\s*([\w.]+)\s*\)\s*$', '^\s*([\w.]+)\s*<>\s*nil\s*$',
    '^\s*nil\s*<>\s*([\w.]+)\s*$');
  REFUSAL_NO_LIBRARY = '[no-library]';
  DROP_STALE = 'stale';

function LinksObjectFile(const AText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AText, LINKS_OBJECT_RE, [roIgnoreCase]);
end;

function IsSuggestionFixRule(const ARuleId: string): Boolean;
begin
  Result:= MatchText(ARuleId, SUGGESTION_RULES);
end;

function SuggestionTextOf(const ARuleId: string): string;
begin
  var I: Integer:= IndexText(ARuleId, SUGGESTION_RULES);
  Result:= if I < 0 then '' else TCompilerNeeds.MessageFor(ARuleId, SUGGESTION_TEXTS[I]);
end;

{ Does the fix of the rule change a result for some input at every place, or has nobody shown that it does not? A batch lists these rows, --fix-rule writes them. }
function IsResultChangingFix(const ARuleId: string): Boolean;
begin
  Result:= MatchText(ARuleId, RESULT_CHANGING_RULES) or MatchText(ARuleId, RESULT_CHANGING_MORE) or MatchText(ARuleId, UNPROVEN_RULES);
end;

function RuleFixTier(const ARuleId: string; AFixable: Boolean): string;
begin
  if IsSuggestionFixRule(ARuleId) then Exit(FIX_TIER_SUGGESTION);
  if not AFixable then Exit(FIX_TIER_NONE);
  if SameText(ARuleId, RULE_WITH) then Exit(TIER_RESOLVER_CERTAIN);
  if IsResultChangingFix(ARuleId) then Exit(if IsProvedAtPlace(ARuleId) then TIER_AUTO_GUARDED else FIX_TIER_POSSIBLE);
  Result:= if MatchText(ARuleId, GUARDED_TIER_RULES) or SameText(ARuleId, RULE_IFTHEN_BOTH) or IsProvedPerSite(ARuleId) then TIER_AUTO_GUARDED else RULE_TIER_AUTO;
end;

function FixPrecedenceWinners(const ALoserRule: string): TArray<string>;
begin
  Result:= nil;
  for var I:= 0 to High(PRECEDENCE_LOSERS) do
    if SameText(PRECEDENCE_LOSERS[I], ALoserRule) then Result:= Result + [PRECEDENCE_WINNERS[I]];
end;

function OrderByFixPrecedence(const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
var
  Rest: TArray<TLintFinding>;
begin
  Result:= nil;
  Rest:= nil;
  for var F: TLintFinding in AFindings do
    if MatchText(F.RuleId, PRECEDENCE_WINNERS) then Result:= Result + [F] else Rest:= Rest + [F];
  Result:= Result + Rest;
end;

function ReasonForUnfixed(const AFinding: TLintFinding; ANamingRule: Boolean): string;
begin
  if AFinding.NoFixReason <> '' then Exit(AFinding.NoFixReason);
  if SameText(AFinding.RuleId, RULE_WITH) then Exit(REASON_RESOLVER_UNCERTAIN);
  if SameText(AFinding.RuleId, RULE_IFTHEN_EXPR) then Exit(REASON_DCC_SHAPE);
  Result:= if ANamingRule then REASON_NOT_PROVED else REASON_DECLINED;
end;

function ReasonOfRefusal(const ANote: string): string;
begin
  Result:= if ContainsText(ANote, REFUSAL_NO_LIBRARY) then REASON_NO_LIBRARY else REASON_NOT_PROVED;
end;

function ReasonOfDroppedRename(const ADropReason: string): string;
begin
  Result:= if ContainsText(ADropReason, DROP_STALE) then REASON_CROSS_PROJECT_STALE else REASON_CROSS_PROJECT_UNVERIFIED;
end;

{ True when an IfThen arm (ASpan: one IfThen(...) call) reads AGuarded -- the X of an X <> nil / Assigned(X) condition --
  through '.', '^' or '['. }
function IfThenArmDereferencesGuard(const ASpan: string; out AGuarded: string): Boolean;
var
  Open : Integer;
  Depth: Integer;
  InStr: Boolean;
  Parts: TArray<string>;
  From : Integer;
begin
  AGuarded:= '';
  Result:= False;
  Open:= Pos('(', ASpan);
  if (Open = 0) or not ASpan.EndsWith(')') then Exit;
  Parts:= nil;
  Depth:= 0;
  InStr:= False;
  From:= Open + 1;
  for var I:= Open + 1 to Length(ASpan) - 1 do
  begin
    if ASpan[I] = '''' then InStr:= not InStr;
    if InStr then Continue;
    case ASpan[I] of
      '(', '[': Inc(Depth);
      ')', ']': Dec(Depth);
      ',':
        if Depth = 0 then
        begin
          Parts:= Parts + [Copy(ASpan, From, I - From)];
          From:= I + 1;
        end;
    else { any other character belongs to the current argument }
    end;
  end;
  Parts:= Parts + [Copy(ASpan, From, Length(ASpan) - From)];
  if Length(Parts) < 2 then Exit;
  for var Re: string in GUARD_RES do
  begin
    var M: TMatch:= TRegEx.Match(Parts[0], Re, [roIgnoreCase]);
    if M.Success then
    begin
      AGuarded:= M.Groups[1].Value;
      Break;
    end;
  end;
  if AGuarded = '' then Exit;
  var Deref: TRegEx:= TRegEx.Create('(?<![\w.])' + TRegEx.Escape(AGuarded) + '\s*[.\^\[]', [roIgnoreCase]);
  for var I:= 1 to High(Parts) do
    if Deref.IsMatch(Parts[I]) then Exit(True);
end;

type
  TFixTierBook = class(TInterfacedObject, IFixTierBook)
  strict private
    FRows: TDictionary<string, TFixTierRow>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Mark(const AKey, ATier, AReason: string);
    procedure Supersede(const AKey, AWinner: string);
    function TryGet(const AKey: string; out ARow: TFixTierRow): Boolean;
  end;

constructor TFixTierBook.Create;
begin
  inherited Create;
  FRows:= TDictionary<string, TFixTierRow>.Create;
end;

destructor TFixTierBook.Destroy;
begin
  FRows.Free;
  inherited;
end;

procedure TFixTierBook.Mark(const AKey, ATier, AReason: string);
begin
  var Row: TFixTierRow:= Default(TFixTierRow);
  Row.Tier:= ATier;
  Row.Reason:= AReason;
  FRows.AddOrSetValue(LowerCase(AKey), Row);
end;

procedure TFixTierBook.Supersede(const AKey, AWinner: string);
begin
  var Row: TFixTierRow:= Default(TFixTierRow);
  Row.Tier:= FIX_TIER_NONE;
  Row.SupersededBy:= AWinner;
  FRows.AddOrSetValue(LowerCase(AKey), Row);
end;

function TFixTierBook.TryGet(const AKey: string; out ARow: TFixTierRow): Boolean;
begin
  Result:= FRows.TryGetValue(LowerCase(AKey), ARow);
  if not Result then ARow:= Default(TFixTierRow);
end;

function FixTierKey(const AFinding: TLintFinding): string;
begin
  Result:= FixOwnerKey(AFinding) + '|' + IntToStr(AFinding.StartCol);
end;

function NewFixTierBook: IFixTierBook;
begin
  Result:= TFixTierBook.Create;
end;

function IfThenGuardNote(const AFinding: TLintFinding): string;
var
  Guarded: string;
  Text   : string;
begin
  Result:= '';
  if (AFinding.FixKind <> lfkNone) or (AFinding.StartLine <> AFinding.EndLine) or (AFinding.EndCol <= AFinding.StartCol)
     or not TFile.Exists(AFinding.FilePath) then Exit;
  try
    Text:= ReadSourceFileText(AFinding.FilePath);
  except  // an unreadable file only drops the extra warning sentence; the finding stays
    on E: EInOutError do Exit;
    on E: EFOpenError do Exit;
    on E: EArgumentException do Exit;
  end;
  var Lines: TArray<string>:= Text.Replace(#13#10, #10).Split([#10]);
  if AFinding.StartLine > Length(Lines) then Exit;
  var Span: string:= Copy(Lines[AFinding.StartLine - 1], AFinding.StartCol, AFinding.EndCol - AFinding.StartCol);
  if IfThenArmDereferencesGuard(Span, Guarded) then
    Result:= Format(' Here an arm dereferences %s, which the condition guards: IfThen evaluates it even when %0:s is nil ' +
      '-- a possible access violation. Fix this one site on request (--fix-line --fix-rule %s): if %0:s ... then ... else ...',
      [Guarded, RULE_IFTHEN_BOTH_BRANCHES]);
end;

{ TFixNets }

constructor TFixNets.Create(const AStore: ISymbolStore; const AFiles: TArray<string>; const ACounterparts: TArray<ISymbolStore>);
begin
  inherited Create;
  FStore:= AStore;
  FFiles:= AFiles;
  FCounterparts:= ACounterparts;
  FLines:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  FCppNames:= TDictionary<string, Boolean>.Create;
end;

destructor TFixNets.Destroy;
begin
  FLines.Free;
  FLinking.Free;
  FCppNames.Free;
  FLiterals.Free;
  inherited;
end;

function TFixNets.LinesOf(const APath: string): TStringList;
begin
  var Key: string:= LowerCase(APath);
  if FLines.TryGetValue(Key, Result) then Exit;
  Result:= TStringList.Create;
  FLines.Add(Key, Result);
  { an unreadable file reads as empty: the nets then prove nothing from it (a missing name, never a false net) }
  try
    if TFile.Exists(APath) then Result.Text:= ReadSourceFileText(APath);
  except  // an unreadable file reads as empty, so no net can claim anything from it
    on E: EInOutError do Result.Clear;
    on E: EFOpenError do Result.Clear;
    on E: EArgumentException do Result.Clear;
  end;
end;

{ The identifier the finding renames: SymbolName when the rule set it, else the identifier at the finding's
  column -- past an attribute group `[Mapped] Tag` when a finding starts at the bracket. }
function TFixNets.NameAt(const AFinding: TLintFinding): string;
begin
  if AFinding.SymbolName <> '' then Exit(AFinding.SymbolName);
  Result:= '';
  var SL: TStringList:= LinesOf(AFinding.FilePath);
  if (AFinding.StartLine < 1) or (AFinding.StartLine > SL.Count) then Exit;
  var Rest: string:= Copy(SL[AFinding.StartLine - 1], Max(1, AFinding.StartCol), MaxInt);
  var M: TMatch:= TRegEx.Match(Rest, '^\s*(?:\[[^\]]*\]\s*)*(?<n>[A-Za-z_]\w*)');
  if M.Success then Result:= M.Groups['n'].Value;
end;

{ An attribute on the field's own line or the line above it, or on the line above its class header.
  2.6 ATTRCOL26: on its own line also behind a comment or another field on the line (`A: T; [Mapped] Tag`). The index
  used to place such a field at the bracket, which stopped its rename by accident; now this net has to. }
function TFixNets.IsAttributed(const AFinding: TLintFinding): Boolean;
const
  ATTR_LINE_RE = '^\s*\[[^\]]+\]\s*$';
  ATTR_LEAD_RE = '^\s*\[[^\]]+\]';
  ATTR_BEFORE_NAME_RE = '\](\s|,|\w|\{[^}]*\}|\(\*.*?\*\))*$'; // the text before the name: a bracket, then only comments and names of the same list
  CLASS_HEAD_RE = '=\s*(packed\s+)?(class|record)\b';
begin
  Result:= False;
  var SL: TStringList:= LinesOf(AFinding.FilePath);
  if (AFinding.StartLine < 1) or (AFinding.StartLine > SL.Count) then Exit;
  if TRegEx.IsMatch(SL[AFinding.StartLine - 1], ATTR_LEAD_RE) then Exit(True);
  if TRegEx.IsMatch(Copy(SL[AFinding.StartLine - 1], 1, AFinding.StartCol - 1), ATTR_BEFORE_NAME_RE) then Exit(True);
  if (AFinding.StartLine >= 2) and TRegEx.IsMatch(SL[AFinding.StartLine - 2], ATTR_LINE_RE) then Exit(True);
  var ClassHead: TRegEx:= TRegEx.Create(CLASS_HEAD_RE, [roIgnoreCase]);
  var AttrLine: TRegEx:= TRegEx.Create(ATTR_LINE_RE);
  for var I:= AFinding.StartLine - 2 downto 0 do
    if ClassHead.IsMatch(SL[I]) then
      Exit((I >= 1) and AttrLine.IsMatch(SL[I - 1]));
end;

{ The Pascal files of the run and of the index. }
function TFixNets.SourcePaths: TArray<string>;
begin
  Result:= FFiles;
  if FStore <> nil then
    for var Id: Int64 in FStore.GetAllFileIds do
    begin
      var P: string:= FStore.GetFilePath(Id);
      if MatchText(ExtractFileExt(P), PASCAL_EXTS) and (IndexText(P, Result) < 0) then Result:= Result + [P];
    end;
end;

{ True when a directive of the file tells C++ about the name; the rename would leave the directive behind (E2003). }
function TFixNets.IsNamedForCpp(const AFinding: TLintFinding): Boolean;
begin
  var Path: string:= LowerCase(AFinding.FilePath);
  if not FCppNames.ContainsKey(Path) then
  begin
    FCppNames.Add(Path, True);
    for var M: TMatch in TRegEx.Matches(LinesOf(AFinding.FilePath).Text, CPP_NAME_RE, [roIgnoreCase]) do
      FCppNames.AddOrSetValue(Path + '|' + LowerCase(M.Groups[1].Value), True);
  end;
  Result:= FCppNames.ContainsKey(Path + '|' + LowerCase(NameAt(AFinding)));
end;

{ True when an object file can refer to a name of the unit in APath: this unit or one that names it links an object file. The
  linker looks the names of an object file up in the unit that links it and in the units that one uses. }
function TFixNets.MayBeLinked(const APath: string): Boolean;
begin
  if FLinking = nil then
  begin
    FLinking:= TStringList.Create;
    for var Path: string in SourcePaths do
      if LinksObjectFile(LinesOf(Path).Text) then FLinking.Add(Path);
  end;
  Result:= False;
  var UnitName: TRegEx:= TRegEx.Create('\b' + TRegEx.Escape(ChangeFileExt(ExtractFileName(APath), '')) + '\b', [roIgnoreCase]);
  for var Path: string in FLinking do
    if SameText(Path, APath) or UnitName.IsMatch(LinesOf(Path).Text) then Exit(True);
end;

function TFixNets.InStringLiteral(const AName: string): Boolean;
begin
  if FLiterals = nil then
  begin
    FLiterals:= TDictionary<string, Boolean>.Create;
    var LiteralName: TRegEx:= TRegEx.Create(LITERAL_NAME_RE);
    for var Path: string in SourcePaths do
      for var M: TMatch in LiteralName.Matches(LinesOf(Path).Text) do
        FLiterals.AddOrSetValue(LowerCase(M.Groups[1].Value), True);
  end;
  Result:= FLiterals.ContainsKey(LowerCase(AName));
end;

function TFixNets.NamedByCounterpart(const AName: string): Boolean;
begin
  Result:= False;
  for var S: ISymbolStore in FCounterparts do
  begin
    if S = nil then Continue;
    if Length(S.FindSymbolsByNameAnyCase(AName)) > 0 then Exit(True);
    if Length(S.FindRefsNamingInFiles(S.GetAllFileIds, [LowerCase(AName)])) > 0 then Exit(True);
  end;
end;

function UnexplainedLines(const ABook: IFixTierBook; const AFindings: TArray<TLintFinding>): TArray<string>;
var
  Row  : TFixTierRow;
  Count: TDictionary<string, Integer>;
  First: TArray<TLintFinding>;
  Same : Integer;
begin
  Result:= nil;
  First := nil;
  Count := TDictionary<string, Integer>.Create;
  try
    for var F: TLintFinding in AFindings do
      if ABook.TryGet(FixTierKey(F), Row) and (Row.Tier = FIX_TIER_POSSIBLE) and (Row.Reason = REASON_DECLINED) and not HasFixRefusal(F) then
      begin
        if not Count.TryGetValue(F.RuleId, Same) then First:= First + [F];
        Count.AddOrSetValue(F.RuleId, Same + 1);
      end;
    for var F: TLintFinding in First do
      Result:= Result + [Format('drag-lint: %s:%d %s not fixed: the fix does not know this way of writing the code%s', [F.FilePath, F.StartLine,
        F.RuleId, if Count[F.RuleId] = 1 then '' else Format(' (and %d more of the rule)', [Count[F.RuleId] - 1])])];
  finally
    Count.Free;
  end;
end;
function TFixNets.NotWrittenLines(const ARequested: string): TArray<string>;
begin
  Result:= FNotWritten.Lines(ARequested);
end;

function TFixNets.NotWrittenCount(const ARequested: string): Integer;
begin
  Result:= FNotWritten.Count(ARequested);
end;

function TFixNets.PreReason(const AFinding: TLintFinding): string;
begin
  Result:= '';
  if SameText(AFinding.RuleId, RULE_IFTHEN_BOTH) then
    Result:= if AFinding.FixKind = lfkNone then REASON_ARM_EVALUATION else if ResultMayDiffer(AFinding) then REASON_RESULT_MAY_DIFFER else ''
  else if MatchText(AFinding.RuleId, CPP_NAMED_RULES) and IsNamedForCpp(AFinding) then
  begin
    Result:= REASON_NOT_PROVED;
    FNotWritten.Add(AFinding, WHY_CPP_NAME);
  end
  else if MatchText(AFinding.RuleId, LINKED_NAME_RULES) and MayBeLinked(AFinding.FilePath) then
  begin
    Result:= REASON_NOT_PROVED;
    FNotWritten.Add(AFinding, WHY_LINKED);
  end
  else if MatchText(AFinding.RuleId, GLOBAL_NAMING_RULES) then
  begin
    var Name: string:= NameAt(AFinding);
    if SameText(AFinding.RuleId, RULE_FIELD_PREFIX) and IsAttributed(AFinding) then Result:= REASON_RTTI_MAPPED
    else if Name = '' then Result:= ''
    else if InStringLiteral(Name) then Result:= REASON_NAME_IN_STRING
    else if NamedByCounterpart(Name) then Result:= REASON_CROSS_PROJECT_REFERENCED;
  end
  else if SameText(AFinding.RuleId, RULE_COMMENTED_OUT) then
  begin
    var Kept: string:= WhyBlockIsKept(AFinding, LinesOf(AFinding.FilePath));
    if Kept = '' then Exit;
    Result:= REASON_TEXT_MAY_BE_WANTED;
    FNotWritten.Add(AFinding, Kept);
  end
  else
  begin
    var Why: string:= if IsResultChangingFix(AFinding.RuleId) then WhyPossible(AFinding) else WhyResultMayDiffer(AFinding);
    if Why = '' then Exit;
    Result:= REASON_RESULT_MAY_DIFFER;
    FNotWritten.Add(AFinding, Why);
  end;
end;

end.
