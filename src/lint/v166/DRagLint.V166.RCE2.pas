unit DRagLint.V166.RCE2;

{ Wave v166 (1.66.0-alpha) lane RC-E, second unit -- five research rules of PLAN-RULES-166 section 6, plus one 1.70 TableTools rule. Every rule ships OFF.
  The rules read ONE unit's parse tree and the masked text of each routine; the three form rules also read the .dfm that
  sits beside the unit (text format, parsed here -- no index fact is needed, so a lint without an index still runs them).
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  double-checked-locking (RC-E.2, CWE-609): `if F = nil` (or not Assigned(F)) whose then-branch starts with a lock
    acquisition (Enter / Acquire / BeginWrite / Lock, TMonitor.Enter, EnterCriticalSection) followed -- directly or as the
    first statement after `try` -- by a second test of the same F that assigns F := ..Create... F must be a field or a
    unit global. TInterlocked.CompareExchange in the routine, a [volatile] F and a local F end the case.
  stream-position-not-reset (RC-E.7): a local TMemoryStream / TStringStream / TBytesStream S is written (S.Write*,
    S.CopyFrom, X.SaveToStream(S)) and then read (X.LoadFromStream(S), S.Read*, Y.CopyFrom(S, N<>0)) in the same or a
    nested statement list with no S.Position :=, S.Seek, S.Clear or other call that takes S in between. Reported on the read.
  task-captures-modified-local (RC-E.8, CWE-362): an anonymous method handed to TTask.Run / Create / Future,
    TThread.Queue / ForceQueue / CreateAnonymousThread or TParallel.For uses a local (or by-value parameter) of the
    enclosing routine that is assigned, Inc'ed or Dec'ed after the dispatch statement. A Wait / WaitFor / WaitForAll
    before the reassignment, a reassignment in a loop that also holds the dispatch, and a name the anonymous method
    declares itself end the case. A local passed on as a var / out argument is not seen.
  oncalcfields-sets-datafield (RC-E.9): in the OnCalcFields handler of a dataset, an assignment to a persistent DATA field
    (no FieldKind, Calculated or Lookup in the .dfm): <Field>.As* / .Value :=, or <DS>.FieldByName('<literal>').As* :=. Calculated, lookup,
    internal-calc and aggregate fields, non-literal names and datasets without persistent fields are not reported.
  onchange-assigns-own-control (RC-E.10): in the OnChange / Properties.OnChange / Properties.OnEditValueChanged handler of
    a control (OnClick for check boxes and radio buttons), an assignment to that control's Text, Checked, ItemIndex,
    Value, EditValue, EditText or Lines.Text (also through (Sender as T) / T(Sender)). A compare-first `if`, an early Exit on
    a Boolean field, C.OnChange := nil and LockChanges / BeginUpdate before the assignment end the case.
  calc-field-read-before-calculated (1.70 lane TABLETOOLS, INBOX tabletools-dfm R2): in the OnCalcFields handler of a dataset,
    a persistent field with FieldKind = fkCalculated (or the old Calculated = True) in the .dfm is read (<Field>.As* / .Value / .IsNull / .Text /
    .DisplayText, or <DS>.FieldByName('<literal>').<same> not followed by :=) before the handler's FIRST assignment to it.
    The dataset clears every calculated field before the handler runs, so the read sees Null. A field the handler never
    assigns, reads at or after the first assignment (its own right-hand side included) or after a call of a routine of the
    unit that assigns the field (1.71), lookup / internal-calc / data fields and non-literal names are not reported. }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: double-checked locking around a lazily created singleton.</summary>
  RULE_DOUBLE_CHECKED_LOCKING = 'double-checked-locking';
  /// <summary>Rule id: a local memory stream written and then read without resetting Position.</summary>
  RULE_STREAM_POSITION = 'stream-position-not-reset';
  /// <summary>Rule id: an anonymous method captures a local that the routine changes after the dispatch.</summary>
  RULE_TASK_CAPTURES_LOCAL = 'task-captures-modified-local';
  /// <summary>Rule id: OnCalcFields writes a data (non-calculated) field.</summary>
  RULE_ONCALCFIELDS_DATAFIELD = 'oncalcfields-sets-datafield';
  /// <summary>Rule id: a change handler assigns the control that raised it.</summary>
  RULE_ONCHANGE_OWN_CONTROL = 'onchange-assigns-own-control';
  /// <summary>Rule id: OnCalcFields reads a calculated field before it assigns it.</summary>
  RULE_CALC_READ_BEFORE_CALC = 'calc-field-read-before-calculated';

type
  /// <summary>One read of a calculated field before the OnCalcFields handler assigns it.</summary>
  TRceEarlyCalcRead = record
    /// <summary>The dataset component.</summary>
    Dataset: string;
    /// <summary>The field component.</summary>
    Component: string;
    /// <summary>Its FieldName; the component name when the .dfm states none.</summary>
    FieldName: string;
    /// <summary>1-based unit line of the read.</summary>
    Line: Integer;
  end;

  /// <summary>The RC-E rules of the second unit over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoModel.EarlyCalcReads (DRagLint.CLI.RepoModel.pas), DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile (DRagLint.V166.RCE2.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoModel, DRagLint.V166.RCE2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRce2Checks = class
  public
    /// <summary>Runs the six rules over one unit; a rule that is not wanted is skipped.</summary>
    /// <param name="AFile">Path of the unit (the .dfm is looked up beside it).</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AWanted">The rule ids this run wants.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile (DRagLint.V166.RCE2.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpText, DRagLint.V166.RCE.Support.RceRoutines, DRagLint.V166.RCE2.TRce2Run.Create, DRagLint.V166.RCE2.TRce2Run.Run</para>
    /// <para>Returns: LRun.Run(AWanted)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpText"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.RceRoutines"/>
    /// <seealso cref="DRagLint.V166.RCE2.TRce2Run.Create"/>
    /// <seealso cref="DRagLint.V166.RCE2.TRce2Run.Run"/>
    /// <seealso cref="DRagLint.V166.RCE2.TRce2Checks.EarlyCalcReads"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      const AWanted: TArray<string>): TArray<TLintFinding>; static;
    /// <summary>The reads calc-field-read-before-calculated reports, as data (`repo check` calc-order uses them).</summary>
    /// <param name="AFile">Path of the unit; its text-format .dfm is looked up beside it.</param>
    /// <returns>The reads by dataset, then field; nil when the unit does not parse or has no text .dfm.</returns>
    class function EarlyCalcReads(const AFile: string): TArray<TRceEarlyCalcRead>; static;
  end;

  /// <summary>Checker entry points of v166 lane RC-E, second unit; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV166RCE2Rules = class
  public
    /// <summary>Declares the five rule ids (all OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas, from the parse tree (and the .dfm beside it for the two form rules).</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no rule of the unit is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V166.RCE2.TRce2Checks.Check, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.SameText/2, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRce2Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LWanted.ToArray)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsEnabled"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V166.RCE2.TRce2Checks.Check"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the unit has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the unit has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the unit has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.RCE2.TV166RCE2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , System.Math
  , System.Generics.Defaults
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  , DRagLint.V166.RCE.Support
  ;

const
  SEV_WARNING = 'warning';
  RX_OPTS = [roIgnoreCase];
  RX_NIL_TEST = '(?:not\s+Assigned\s*\(\s*(?:Self\s*\.\s*)?%s\s*\)|(?:Self\s*\.\s*)?%s\s*=\s*nil)';
  RX_LOCK = '^\s*(?:begin\s*)?(?:[\w.]+\s*\.\s*(?:Enter|Acquire|BeginWrite|Lock)\s*(?:\([^;]*\))?\s*;|' +
    'TMonitor\s*\.\s*Enter\s*\([^;]*\)\s*;|EnterCriticalSection\s*\([^;]*\)\s*;)\s*(?:try\b)?\s*';
  RX_DISPATCH = '\b(?:TTask\s*\.\s*(?:Run|Create|Future(?:\s*<[^>]*>)?)|TThread\s*\.\s*(?:Queue|ForceQueue|CreateAnonymousThread)|' +
    'TParallel\s*\.\s*For)\s*\(';
  RX_STREAM_TYPES = '(?:TMemoryStream|TStringStream|TBytesStream)';
  RX_WAIT = '\.\s*Wait(?:For)?\b|\bWaitForAll\b';
  CONTROL_PROPS = 'Text|Checked|ItemIndex|Value|EditValue|EditText|Lines\s*\.\s*Text';
  GUARD_WINDOW = 400;
  THIRD_GROUP = 3;
  MSG_DCL = 'Double-checked locking on %s: the unlocked first test can see a half-built object under the memory model of a weak CPU, and ' +
    'the compiler may reorder the publication -- test inside the lock only, or publish with TInterlocked.CompareExchange';
  MSG_STREAM = '%s is read here right after it was written: Position is still at the end, so the read sees nothing -- set %s.Position := 0 first';
  MSG_CAPTURE = '%s is captured by the anonymous method dispatched here and assigned again at line %d: the task may see either value (a captured variable is shared, not copied) -- copy it to a fresh local per dispatch, or wait for the task first';
  MSG_CALC = '%s is a data field of %s, assigned in its OnCalcFields handler: OnCalcFields may only set calculated fields (a data-field write raises an exception or marks the record modified)';
  MSG_CALC_ORDER = '%s is a calculated field of %s, read here before this OnCalcFields handler assigns it: the dataset clears every calculated field before the handler runs, so the read sees Null -- assign %s first';
  KIND_CALCULATED = 'fkCalculated';
  CALC_ACCESS = '\s*\.\s*(?:As\w+|Value|IsNull|Text|DisplayText)\b(\s*:=)?';
  MSG_CHANGE = '%s is assigned inside its own change handler: the assignment raises the event again -- compare first (if C.Text <> NewValue), or guard with a flag';

type
  { One stream event of the position check: W write, R read, Z reset or hand-over. }
  TEv = record
    Pos: Integer;
    Kind: Char;
    Last: Integer;
  end;

  { One run of the rules over one unit. }
  TRce2Run = class
  private
    FFile: string;
    FUnitMasked: string;
    FRoutines: TArray<TRceRoutine>;
    FByWord: TObjectDictionary<string, TList<Integer>>;  // lower-case word of a routine header -> indices into FRoutines; built on first use
    FOut: TList<TLintFinding>;
    procedure Report(const ARoutine: TRceRoutine; AOffset: Integer; const ARule, AMsg: string);
    procedure CheckDcl(const ARoutine: TRceRoutine);
    procedure CheckStreams(const ARoutine: TRceRoutine);
    procedure CheckStream(const ARoutine: TRceRoutine; const AName: string);
    class function LoopSpans(const ARoutine: TRceRoutine): TArray<TRceSpan>; static;
    procedure CheckCaptures(const ARoutine: TRceRoutine);
    procedure CheckCapture(const ARoutine: TRceRoutine; ADispatch, AOpen, AClose: Integer; const ALoops: TArray<TRceSpan>);
    function RoutinesOf(const AHandler: string): TArray<TRceRoutine>;
    procedure CheckCalc(const ADfm: TRceDfm);
    procedure CheckCalcRoutine(const ARoutine: TRceRoutine; const ADfm: TRceDfm; ADs: Integer);
    procedure CheckCalcOrder(const ADfm: TRceDfm);
    function CalledWriterAt(const ARoutine: TRceRoutine; const AComponent: string): Integer;
    function EarlyReadsOf(const ARoutine: TRceRoutine; const ADfm: TRceDfm; ADs: Integer): TArray<TRceEarlyCalcRead>;
    procedure CheckChange(const ADfm: TRceDfm);
    procedure CheckChangeRoutine(const ARoutine: TRceRoutine; const AControl: string);
    function GuardedBefore(const ARoutine: TRceRoutine; AAt: Integer; const AControl, AProp: string): Boolean;
  public
    constructor Create(const AFile, AUnitRaw: string; const ARoutines: TArray<TRceRoutine>);
    destructor Destroy; override;
    function Run(const AWanted: TArray<string>): TArray<TLintFinding>;
    function EarlyCalcReads(const ADfm: TRceDfm): TArray<TRceEarlyCalcRead>;
  end;

constructor TRce2Run.Create(const AFile, AUnitRaw: string; const ARoutines: TArray<TRceRoutine>);
begin
  inherited Create;
  FFile := AFile;
  FUnitMasked := MaskCode(AUnitRaw);
  FRoutines := ARoutines;
  FOut := TList<TLintFinding>.Create;
end;

destructor TRce2Run.Destroy;
begin
  FByWord.Free;
  FOut.Free;
  inherited Destroy;
end;

procedure TRce2Run.Report(const ARoutine: TRceRoutine; AOffset: Integer; const ARule, AMsg: string);
begin
  FOut.Add(RceFinding(FFile, ARule, SEV_WARNING, AMsg, RceLine(ARoutine, AOffset)));
end;

procedure TRce2Run.CheckDcl(const ARoutine: TRceRoutine);
begin
  if TRegEx.IsMatch(ARoutine.Masked, '\bCompareExchange\b', RX_OPTS) then Exit;
  var LIf: TRegEx := TRegEx.Create('\bif\s+(?:not\s+Assigned\s*\(\s*(?:Self\s*\.\s*)?(\w+)\s*\)|(?:Self\s*\.\s*)?(\w+)\s*=\s*nil)\s+then\b', RX_OPTS);
  for var M: TMatch in LIf.Matches(ARoutine.Masked) do
  begin
    var LName: string := RceGroup(M, 1) + RceGroup(M, 2);
    if RceDeclType(ARoutine.Decl, LName) <> '' then Continue;
    if TRegEx.IsMatch(FUnitMasked, '\[\s*volatile\s*\]\s*(?:var\s+)?\b' + TRegEx.Escape(LName) + '\b', RX_OPTS) then Continue;
    var LRest: string := Copy(ARoutine.Masked, M.Index + M.Length, MaxInt);
    var ML: TMatch := TRegEx.Match(LRest, RX_LOCK, RX_OPTS);
    if not ML.Success then Continue;
    var LEsc: string := TRegEx.Escape(LName);
    var LSecond: string := '^\s*if\s+' + Format(RX_NIL_TEST, [LEsc, LEsc]) + '\s+then\s*(?:begin\s*)?(?:Self\s*\.\s*)?' + LEsc + '\s*:=\s*[^;]*\bCreate';
    if TRegEx.IsMatch(Copy(LRest, ML.Length + 1, MaxInt), LSecond, RX_OPTS) then
      Report(ARoutine, M.Index, RULE_DOUBLE_CHECKED_LOCKING, Format(MSG_DCL, [LName]));
  end;
end;

procedure TRce2Run.CheckStream(const ARoutine: TRceRoutine; const AName: string);
var
  LEvents: TList<TEv>;

  procedure LAdd(const APattern: string; AKind: Char);
  begin
    for var M: TMatch in TRegEx.Matches(ARoutine.Masked, APattern, RX_OPTS) do
    begin
      var E: TEv;
      E.Pos := M.Index;
      E.Kind := AKind;
      E.Last := M.Index + M.Length - 1;
      LEvents.Add(E);
    end;
  end;

begin
  var S: string := TRegEx.Escape(AName);
  LEvents := TList<TEv>.Create;
  try
    LAdd('\b' + S + '\s*\.\s*(?:Write|WriteBuffer|WriteData|WriteString|CopyFrom)\b', 'W');
    LAdd('\b[\w.]+\s*\.\s*SaveToStream\s*\(\s*' + S + '\s*\)', 'W');
    LAdd('\b[\w.]+\s*\.\s*LoadFromStream\s*\(\s*' + S + '\s*\)', 'R');
    LAdd('\b' + S + '\s*\.\s*(?:Read|ReadBuffer|ReadData|ReadString)\b', 'R');
    LAdd('\b[\w.]+\s*\.\s*CopyFrom\s*\(\s*' + S + '\s*,(?!\s*0\s*\))', 'R');
    LAdd('\b' + S + '\s*\.\s*Position\s*:=', 'Z');
    LAdd('\b' + S + '\s*\.\s*Seek\s*\(', 'Z');
    LAdd('\b' + S + '\s*\.\s*Clear\b', 'Z');
    var LPlain: TList<TEv> := TList<TEv>.Create;
    try
      for var M: TMatch in TRegEx.Matches(ARoutine.Masked, '[(,]\s*' + S + '\s*[,)]', RX_OPTS) do
      begin
        var LInside: Boolean := False;
        for var E: TEv in LEvents do
          if InRange(M.Index, E.Pos, E.Last) then LInside := True;
        if not LInside then
        begin
          var P: TEv;
          P.Pos := M.Index;
          P.Kind := 'Z';
          P.Last := M.Index + M.Length - 1;
          LPlain.Add(P);
        end;
      end;
      LEvents.AddRange(LPlain);
    finally
      LPlain.Free;
    end;
    LEvents.Sort(TComparer<TEv>.Construct(function(const A, B: TEv): Integer
      begin
        Result := A.Pos - B.Pos;
      end));
    var LDirty: Boolean := False;
    var LPath: string := '';
    for var E: TEv in LEvents do
      case E.Kind of
        'W':
          begin
            LDirty := True;
            LPath := RcePath(ARoutine.Masked, E.Pos);
          end;
        'Z': LDirty := False;
        'R':
          begin
            if LDirty and RcePath(ARoutine.Masked, E.Pos).StartsWith(LPath) then
              Report(ARoutine, E.Pos, RULE_STREAM_POSITION, Format(MSG_STREAM, [AName, AName]));
            LDirty := False;
          end;
      end;
  finally
    LEvents.Free;
  end;
end;

procedure TRce2Run.CheckStreams(const ARoutine: TRceRoutine);
begin
  var LNames: TList<string> := TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(ARoutine.Decl, '\b(\w+)\s*:\s*' + RX_STREAM_TYPES + '\b', RX_OPTS) do
      if not TRegEx.IsMatch(ARoutine.Header, '\b' + TRegEx.Escape(M.Groups[1].Value) + '\s*:\s*' + RX_STREAM_TYPES + '\b', RX_OPTS) then
        LNames.Add(M.Groups[1].Value);
    for var M: TMatch in TRegEx.Matches(ARoutine.Masked, '\bvar\s+(\w+)\s*(?::\s*' + RX_STREAM_TYPES + '\b|:=\s*' + RX_STREAM_TYPES + '\s*\.\s*Create)', RX_OPTS) do
      LNames.Add(M.Groups[1].Value);
    for var N: string in LNames do CheckStream(ARoutine, N);
  finally
    LNames.Free;
  end;
end;

{ The source extents of every for / while / repeat statement of a routine body. }
class function TRce2Run.LoopSpans(const ARoutine: TRceRoutine): TArray<TRceSpan>;
begin
  var LOut: TList<TRceSpan> := TList<TRceSpan>.Create;
  try
    for var M: TMatch in TRegEx.Matches(ARoutine.Masked, '\b(for|while)\b[^;]*?\bdo\b|\brepeat\b', RX_OPTS) do
    begin
      var S: TRceSpan;
      S.First := M.Index;
      S.Last := RceStmtEnd(ARoutine.Masked, M.Index + M.Length);
      if SameText(M.Value, 'repeat') then S.Last := RceStmtEnd(ARoutine.Masked, M.Index);
      LOut.Add(S);
    end;
    Result := LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

procedure TRce2Run.CheckCapture(const ARoutine: TRceRoutine; ADispatch, AOpen, AClose: Integer; const ALoops: TArray<TRceSpan>);
begin
  var LArg: string := Copy(ARoutine.Masked, AOpen, AClose - AOpen + 1);
  var MB: TMatch := TRegEx.Match(LArg, '\bbegin\b', RX_OPTS);
  if (not MB.Success) or not TRegEx.IsMatch(LArg, '\b(?:procedure|function)\b', RX_OPTS) then Exit;
  var LPrefix: string := Copy(LArg, 1, MB.Index - 1);
  { an anonymous thread is created suspended: what is assigned before Start is there when it runs }
  var LStart: TMatch := TRegEx.Match(Copy(ARoutine.Masked, AClose + 1, MaxInt), '\.\s*Start\b', RX_OPTS);
  if not ContainsText(Copy(ARoutine.Masked, ADispatch, AOpen - ADispatch), 'CreateAnonymousThread') then LStart := Default(TMatch);
  var LWords: THashSet<string> := THashSet<string>.Create;
  try
    for var W: TMatch in TRegEx.Matches(Copy(LArg, MB.Index, MaxInt), '\b[A-Za-z_]\w*\b') do
      LWords.Add(LowerCase(W.Value));
    for var LWord: string in LWords do
    begin
      if RceDeclType(ARoutine.Decl, LWord) = '' then Continue;
      if RceDeclType(LPrefix, LWord) <> '' then Continue;
      { a local of a method inside the method }
      if TRegEx.IsMatch(LArg, '\bvar\b(?:(?!\bbegin\b)[\s\S])*?\b' + TRegEx.Escape(LWord) + '\s*(?:,[\w\s,]*)?:(?!=)', RX_OPTS) then Continue;
      if TRegEx.IsMatch(ARoutine.Header, '\b(?:var|out)\s+(?:\w+\s*,\s*)*' + TRegEx.Escape(LWord) + '\b', RX_OPTS) then Continue;
      var LTail: string := Copy(ARoutine.Masked, AClose + 1, MaxInt);
      var LCounts: Boolean := False;  { the variable of a for loop: the loop itself gives it the next value }
      for var L: TRceSpan in ALoops do
        if (L.First <= ADispatch) and (L.Last >= ADispatch) and TRegEx.IsMatch(Copy(ARoutine.Masked, L.First, ADispatch - L.First), '^for\s+' + TRegEx.Escape(LWord) + '\b', RX_OPTS)
          and not TRegEx.IsMatch(Copy(ARoutine.Masked, AClose + 1, L.Last - AClose), RX_WAIT, RX_OPTS) then  // dl:ok regex-created-in-loop@6d1e -- a few names of one routine or form; TRegEx keeps the pattern beside its use
        begin
          LCounts := True;
          Report(ARoutine, ADispatch, RULE_TASK_CAPTURES_LOCAL, Format(MSG_CAPTURE, [LWord, RceLine(ARoutine, L.First)]));
        end;
      if LCounts then Continue;
      var MR: TMatch := TRegEx.Match(LTail, '(?<![\w.])' + TRegEx.Escape(LWord) + '\s*:=|\b(?:Inc|Dec)\s*\(\s*' + TRegEx.Escape(LWord) + '\b', RX_OPTS);
      if not MR.Success then Continue;
      if LStart.Success and (MR.Index < LStart.Index) then Continue;
      var LAt: Integer := AClose + MR.Index;
      if TRegEx.IsMatch(Copy(ARoutine.Masked, AClose + 1, MR.Index - 1), RX_WAIT, RX_OPTS) then Continue;
      var LInLoop: Boolean := False;
      for var L: TRceSpan in ALoops do
        if (L.First <= ADispatch) and (L.Last >= ADispatch) and (L.First <= LAt) and (L.Last >= LAt) then LInLoop := True;
      if LInLoop then Continue;
      Report(ARoutine, ADispatch, RULE_TASK_CAPTURES_LOCAL, Format(MSG_CAPTURE, [LWord, RceLine(ARoutine, LAt)]));
    end;
  finally
    LWords.Free;
  end;
end;

procedure TRce2Run.CheckCaptures(const ARoutine: TRceRoutine);
begin
  var LLoops: TArray<TRceSpan> := LoopSpans(ARoutine);
  for var M: TMatch in TRegEx.Matches(ARoutine.Masked, RX_DISPATCH, RX_OPTS) do
  begin
    var LOpen: Integer := M.Index + M.Length - 1;
    var LClose: Integer := RceClose(ARoutine.Masked, LOpen);
    if LClose > 0 then CheckCapture(ARoutine, M.Index, LOpen, LClose, LLoops);
  end;
end;

{ The routines whose header names AHandler as a whole word, in source order. The words of every header are indexed once per
  unit: a form with thousands of handler-carrying objects used to compile and run one regex over every header per object
  (1.69 BUDGET2). AHandler is a plain identifier (TRceDfm.Handler), so a whole-word hit is a \w+ token of the header. }
function TRce2Run.RoutinesOf(const AHandler: string): TArray<TRceRoutine>;
begin
  if FByWord = nil then
  begin
    FByWord := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
    for var I: Integer := 0 to High(FRoutines) do
      for var W: TMatch in TRegEx.Matches(FRoutines[I].Header, '\w+') do
      begin
        var LKey: string := LowerCase(W.Value);
        var LList: TList<Integer>;
        if not FByWord.TryGetValue(LKey, LList) then
        begin
          LList := TList<Integer>.Create;
          FByWord.Add(LKey, LList);
        end;
        if (LList.Count = 0) or (LList.Last <> I) then LList.Add(I);
      end;
  end;
  var LHits: TList<Integer>;
  if not FByWord.TryGetValue(LowerCase(AHandler), LHits) then Exit(nil);
  SetLength(Result, LHits.Count);
  for var K: Integer := 0 to LHits.Count - 1 do Result[K] := FRoutines[LHits[K]];
end;

{ The FieldKind of a persistent field, '' for a data field. Forms of before Delphi 3 write Calculated = True / Lookup = True. }
function FieldKindOf(const AObj: TRceDfmObj): string;
begin
  var LValue: string;
  if AObj.Props.TryGetValue('fieldkind', LValue) then Exit(Trim(LValue));
  if AObj.Props.TryGetValue('calculated', LValue) and SameText(Trim(LValue), 'True') then Exit(KIND_CALCULATED);
  if AObj.Props.TryGetValue('lookup', LValue) and SameText(Trim(LValue), 'True') then Exit('fkLookup');
  Result := '';
end;

procedure TRce2Run.CheckCalcRoutine(const ARoutine: TRceRoutine; const ADfm: TRceDfm; ADs: Integer);
begin
  var LDs: string := ADfm.Objs[ADs].Name;
  var LNames: TList<string> := TList<string>.Create;
  var LFieldNames: TList<string> := TList<string>.Create;
  try
    for var I: Integer := 0 to ADfm.Objs.Count - 1 do
    begin
      var O: TRceDfmObj := ADfm.Objs[I];
      if (O.Parent <> ADs) or not TRegEx.IsMatch(O.Cls, '^T\w*Field$', RX_OPTS) or (FieldKindOf(O) <> '') then Continue;  // dl:ok regex-created-in-loop@8042 -- a few names of one routine or form; TRegEx keeps the pattern beside its use
      LNames.Add(O.Name);
      var LFieldName: string;
      if O.Props.TryGetValue('fieldname', LFieldName) then
        LFieldNames.Add(StringReplace(AnsiDequotedStr(LFieldName, ''''), '''''', '''', [rfReplaceAll]));
    end;
    for var N: string in LNames do
      for var M: TMatch in TRegEx.Matches(ARoutine.Masked, '(?<![\w.])(?:Self\s*\.\s*)?' + TRegEx.Escape(N) + '\s*\.\s*(?:As\w+|Value)\s*:=', RX_OPTS) do
        Report(ARoutine, M.Index, RULE_ONCALCFIELDS_DATAFIELD, Format(MSG_CALC, [N, LDs]));
    var LRx: TRegEx := TRegEx.Create('(?<![\w.])(?:Self\s*\.\s*)?(?:' + TRegEx.Escape(LDs) + '|DataSet)\s*\.\s*FieldByName\s*\(\s*''(\w+)''\s*\)\s*\.\s*(?:As\w+|Value)\s*:=', RX_OPTS);
    for var M: TMatch in LRx.Matches(ARoutine.Body) do
      if (ARoutine.Masked[M.Index] = ARoutine.Body[M.Index]) and MatchText(M.Groups[1].Value, LFieldNames.ToArray) then
        Report(ARoutine, M.Index, RULE_ONCALCFIELDS_DATAFIELD, Format(MSG_CALC, [M.Groups[1].Value, LDs]));
  finally
    LFieldNames.Free;
    LNames.Free;
  end;
end;

procedure TRce2Run.CheckCalc(const ADfm: TRceDfm);
begin
  for var I: Integer := 0 to ADfm.Objs.Count - 1 do
  begin
    var LHandler: string := ADfm.Handler(I, 'oncalcfields');
    if LHandler = '' then Continue;
    for var R: TRceRoutine in RoutinesOf(LHandler) do CheckCalcRoutine(R, ADfm, I);
  end;
end;

{ Offset of the first place where ARoutine names another routine of the unit that assigns field component AComponent itself
  (1.71: a handler that calls its helpers before it reads the field); MaxInt = none. One level of calls. }
function TRce2Run.CalledWriterAt(const ARoutine: TRceRoutine; const AComponent: string): Integer;
begin
  Result := MaxInt;
  for var Q: TRceRoutine in FRoutines do
  begin
    if (Q.BodyLine = ARoutine.BodyLine) or
       not TRegEx.IsMatch(Q.Masked, '(?<!\w)' + TRegEx.Escape(AComponent) + '\s*\.\s*(?:As\w+|Value|Text)\s*:=', RX_OPTS) then Continue;
    var LName: TMatch := TRegEx.Match(Q.Header, '^\s*(?:class\s+)?(?:procedure|function)\s+(?:\w+\s*\.\s*)*(\w+)', RX_OPTS);
    if not LName.Success then Continue;
    var LCall: TMatch := TRegEx.Match(ARoutine.Masked, '\b' + LName.Groups[1].Value + '\b', RX_OPTS);
    if LCall.Success then Result := Min(Result, LCall.Index);
  end;
end;

{ Where the assignment that starts at AAt ends: its `;`, or the word that ends the statement without one. }
function EndOfAssignment(const AMasked: string; AAt: Integer): Integer;
begin
  Result := AMasked.Length;
  var LEnd: TMatch := TRegEx.Create('(?s).+?(?=;|\b(?:end|else|until|except|finally)\b)', RX_OPTS).Match(AMasked, AAt);
  if LEnd.Success then Result := LEnd.Index + LEnd.Length;
end;

{ Every read of a calculated field of dataset ADs that comes before the routine's first assignment to that field, or stands on its right side. }
function TRce2Run.EarlyReadsOf(const ARoutine: TRceRoutine; const ADfm: TRceDfm; ADs: Integer): TArray<TRceEarlyCalcRead>;
begin
  Result := nil;
  var LDs: string := ADfm.Objs[ADs].Name;
  for var I: Integer := 0 to ADfm.Objs.Count - 1 do
  begin
    var O: TRceDfmObj := ADfm.Objs[I];
    if (O.Parent <> ADs) or not TRegEx.IsMatch(O.Cls, '^T\w*Field$', RX_OPTS) or  // dl:ok regex-created-in-loop@b578 -- a few names of one routine or form; TRegEx keeps the pattern beside its use
       not SameText(FieldKindOf(O), KIND_CALCULATED) then Continue;
    var LReads: TList<Integer> := TList<Integer>.Create;
    try
      var LFirstWrite: Integer := MaxInt;
      for var M: TMatch in TRegEx.Matches(ARoutine.Masked, '(?<![\w.])(?:Self\s*\.\s*)?' + TRegEx.Escape(O.Name) + CALC_ACCESS, RX_OPTS) do
        if RceGroup(M, 1) <> '' then LFirstWrite := Min(LFirstWrite, M.Index) else LReads.Add(M.Index);
      var LRead: TRceEarlyCalcRead;
      LRead.Dataset := LDs;
      LRead.Component := O.Name;
      LRead.FieldName := O.Name;
      var LFieldName: string;
      if O.Props.TryGetValue('fieldname', LFieldName) then
      begin
        LFieldName := StringReplace(AnsiDequotedStr(LFieldName, ''''), '''''', '''', [rfReplaceAll]);
        LRead.FieldName := LFieldName;
        var LRx: string := '(?<![\w.])(?:Self\s*\.\s*)?(?:' + TRegEx.Escape(LDs) + '|DataSet)\s*\.\s*FieldByName\s*\(\s*''' +
          TRegEx.Escape(LFieldName) + '''\s*\)' + CALC_ACCESS;
        for var M: TMatch in TRegEx.Matches(ARoutine.Body, LRx, RX_OPTS) do
          if ARoutine.Masked[M.Index] = ARoutine.Body[M.Index] then
            if RceGroup(M, 1) <> '' then LFirstWrite := Min(LFirstWrite, M.Index) else LReads.Add(M.Index);
      end;
      if LFirstWrite = MaxInt then Continue;  // never assigned here: another rule's business, not an order fault
      if LReads.Count > 0 then LFirstWrite := Min(EndOfAssignment(ARoutine.Masked, LFirstWrite), CalledWriterAt(ARoutine, O.Name));
      for var R: Integer in LReads do
        if R < LFirstWrite then
        begin
          LRead.Line := RceLine(ARoutine, R);
          Result := Result + [LRead];
        end;
    finally
      LReads.Free;
    end;
  end;
end;

procedure TRce2Run.CheckCalcOrder(const ADfm: TRceDfm);
begin
  for var R: TRceEarlyCalcRead in EarlyCalcReads(ADfm) do
    FOut.Add(RceFinding(FFile, RULE_CALC_READ_BEFORE_CALC, SEV_WARNING, Format(MSG_CALC_ORDER, [R.Component, R.Dataset, R.Component]), R.Line));
end;

function TRce2Run.EarlyCalcReads(const ADfm: TRceDfm): TArray<TRceEarlyCalcRead>;
begin
  Result := nil;
  for var I: Integer := 0 to ADfm.Objs.Count - 1 do
  begin
    var LHandler: string := ADfm.Handler(I, 'oncalcfields');
    if LHandler = '' then Continue;
    for var R: TRceRoutine in RoutinesOf(LHandler) do Result := Result + EarlyReadsOf(R, ADfm, I);
  end;
end;

{ True when something before AAt makes the assignment a guarded one: a compare-first if, an early Exit on a Boolean
  field, the handler detached, or the control locked. }
function TRce2Run.GuardedBefore(const ARoutine: TRceRoutine; AAt: Integer; const AControl, AProp: string): Boolean;
begin
  var LLeft: string := Copy(ARoutine.Masked, 1, AAt - 1);
  var LTail: string := Copy(LLeft, Max(1, Length(LLeft) - GUARD_WINDOW), MaxInt);
  var MI: TMatch := TRegEx.Match(LTail, '\bif\b((?:(?!\bif\b)[^;])*?)\bthen\s*(?:begin\s*)?$', RX_OPTS);
  if MI.Success and TRegEx.IsMatch(MI.Groups[1].Value, '\b(?:' + TRegEx.Escape(AControl) + '|Sender)\b\s*(?:\.|\))', RX_OPTS) and
     TRegEx.IsMatch(MI.Groups[1].Value, AProp, RX_OPTS) then Exit(True);
  for var ME: TMatch in TRegEx.Matches(LLeft, '\bif\s+(?:not\s+)?(\w+)\s+then\s+(?:begin\s+)?Exit\b', RX_OPTS) do
    if (not SameText(ME.Groups[1].Value, AControl)) and TRegEx.IsMatch(FUnitMasked, '\b' + TRegEx.Escape(ME.Groups[1].Value) + '\s*:\s*Boolean\b', RX_OPTS) then
      Exit(True);
  Result := TRegEx.IsMatch(LLeft, '\b' + TRegEx.Escape(AControl) + '\s*\.\s*(?:Properties\s*\.\s*)?OnChange\s*:=\s*nil\b|\b' +
    TRegEx.Escape(AControl) + '\s*\.\s*(?:LockChanges|BeginUpdate)\b', RX_OPTS);
end;

procedure TRce2Run.CheckChangeRoutine(const ARoutine: TRceRoutine; const AControl: string);
begin
  var LCtl: string := TRegEx.Escape(AControl);
  var LPattern: string := '(?<![\w.])(?:Self\s*\.\s*)?' + LCtl + '\s*\.\s*(' + CONTROL_PROPS + ')\s*:=|' +
    '\(\s*Sender\s+as\s+\w+\s*\)\s*\.\s*(' + CONTROL_PROPS + ')\s*:=|\b\w+\s*\(\s*Sender\s*\)\s*\.\s*(' + CONTROL_PROPS + ')\s*:=';
  for var M: TMatch in TRegEx.Matches(ARoutine.Masked, LPattern, RX_OPTS) do
  begin
    var LProp: string := RceGroup(M, 1) + RceGroup(M, 2) + RceGroup(M, THIRD_GROUP);
    if not GuardedBefore(ARoutine, M.Index, AControl, LProp) then
      Report(ARoutine, M.Index, RULE_ONCHANGE_OWN_CONTROL, Format(MSG_CHANGE, [AControl + '.' + LProp]));
  end;
end;

procedure TRce2Run.CheckChange(const ADfm: TRceDfm);
const
  EVENTS: array[0..2] of string = ('onchange', 'properties.onchange', 'properties.oneditvaluechanged');
begin
  for var I: Integer := 0 to ADfm.Objs.Count - 1 do
  begin
    var LHandlers: TList<string> := TList<string>.Create;
    try
      for var E: string in EVENTS do
        if ADfm.Handler(I, E) <> '' then LHandlers.Add(ADfm.Handler(I, E));
      if TRegEx.IsMatch(ADfm.Objs[I].Cls, 'T\w*(?:CheckBox|RadioButton)', RX_OPTS) and (ADfm.Handler(I, 'onclick') <> '') then
        LHandlers.Add(ADfm.Handler(I, 'onclick'));
      for var H: string in LHandlers do
        for var R: TRceRoutine in RoutinesOf(H) do CheckChangeRoutine(R, ADfm.Objs[I].Name);
    finally
      LHandlers.Free;
    end;
  end;
end;

function TRce2Run.Run(const AWanted: TArray<string>): TArray<TLintFinding>;

  function Wants(const ARule: string): Boolean;
  begin
    Result := MatchStr(ARule, AWanted);
  end;

begin
  for var R: TRceRoutine in FRoutines do
  begin
    if Wants(RULE_DOUBLE_CHECKED_LOCKING) then CheckDcl(R);
    if Wants(RULE_STREAM_POSITION) then CheckStreams(R);
    if Wants(RULE_TASK_CAPTURES_LOCAL) then CheckCaptures(R);
  end;
  if Wants(RULE_ONCALCFIELDS_DATAFIELD) or Wants(RULE_ONCHANGE_OWN_CONTROL) or Wants(RULE_CALC_READ_BEFORE_CALC) then
  begin
    var LDfm: TRceDfm := TRceDfm.LoadBeside(FFile);
    try
      if LDfm <> nil then
      begin
        if Wants(RULE_ONCALCFIELDS_DATAFIELD) then CheckCalc(LDfm);
        if Wants(RULE_ONCHANGE_OWN_CONTROL) then CheckChange(LDfm);
        if Wants(RULE_CALC_READ_BEFORE_CALC) then CheckCalcOrder(LDfm);
      end;
    finally
      LDfm.Free;
    end;
  end;
  Result := FOut.ToArray;
end;

class function TRce2Checks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  const AWanted: TArray<string>): TArray<TLintFinding>;
begin
  var LRun: TRce2Run := TRce2Run.Create(AFile, CmpText(ASrc, ARoot), RceRoutines(ASrc, ARoot));
  try
    Result := LRun.Run(AWanted);
  finally
    LRun.Free;
  end;
end;

class function TRce2Checks.EarlyCalcReads(const AFile: string): TArray<TRceEarlyCalcRead>;
begin
  Result := nil;
  var LParsed: TParsedFile := TAstParseCache.Get(AFile);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LDfm: TRceDfm := TRceDfm.LoadBeside(AFile);
  if LDfm = nil then Exit;
  try
    var LRun: TRce2Run := TRce2Run.Create(AFile, CmpText(LParsed.Src, LParsed.Tree.RootNode), RceRoutines(LParsed.Src, LParsed.Tree.RootNode));
    try
      Result := LRun.EarlyCalcReads(LDfm);
    finally
      LRun.Free;
    end;
  finally
    LDfm.Free;
  end;
end;

class procedure TV166RCE2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DOUBLE_CHECKED_LOCKING, 'bug-patterns', SEV_WARNING, 'Double-checked locking: if F = nil then lock; if F = nil then ' +
    'F := ..Create. A field or unit global F; TInterlocked.CompareExchange and [volatile] end the case', False));
  ADecls.Add(V151Rule(RULE_STREAM_POSITION, 'bug-patterns', SEV_WARNING, 'A local memory stream is written and then read (LoadFromStream, Read*, ' +
    'CopyFrom) with no Position := 0, Seek or Clear between: the read starts at the end', False));
  ADecls.Add(V151Rule(RULE_TASK_CAPTURES_LOCAL, 'bug-patterns', SEV_WARNING, 'An anonymous method dispatched to a task or thread captures a local ' +
    'that the routine assigns again after the dispatch (the capture is shared, not copied)', False));
  ADecls.Add(V151Rule(RULE_ONCALCFIELDS_DATAFIELD, 'firedac', SEV_WARNING, 'The OnCalcFields handler of a dataset assigns a persistent data field ' +
    '(no FieldKind in the .dfm): only calculated fields may be set there', False));
  ADecls.Add(V151Rule(RULE_ONCHANGE_OWN_CONTROL, 'bug-patterns', SEV_WARNING, 'A change handler (OnChange, Properties.OnChange, OnClick of a check box) ' +
    'assigns the control that raised it without a compare-first test or a re-entry guard', False));
  ADecls.Add(V151Rule(RULE_CALC_READ_BEFORE_CALC, 'firedac', SEV_WARNING, 'The OnCalcFields handler of a dataset reads a calculated field ' +
    '(FieldKind = fkCalculated in the .dfm) before it assigns it: the dataset cleared it, so the read sees Null', False));
end;

class function TV166RCE2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
const
  IDS: array[0..5] of string = (RULE_DOUBLE_CHECKED_LOCKING, RULE_STREAM_POSITION, RULE_TASK_CAPTURES_LOCAL,
    RULE_ONCALCFIELDS_DATAFIELD, RULE_ONCHANGE_OWN_CONTROL, RULE_CALC_READ_BEFORE_CALC);
begin
  Result := nil;
  var LWanted: TList<string> := TList<string>.Create;
  try
    for var Id: string in IDS do
      if (SameText(ACtx.NarrowRule, Id) or ACtx.Cfg.IsEnabled(Id)) and ACtx.Wants(Id) then LWanted.Add(Id);
    if LWanted.Count = 0 then Exit;
    var LParsed: TParsedFile := TAstParseCache.Get(ACtx.Path);
    if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
    Result := TRce2Checks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LWanted.ToArray);
  finally
    LWanted.Free;
  end;
end;

class function TV166RCE2Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@ea79 -- REVIEWED 2026-12-03 v166 RC-E: fixed TV151 frame hook signature; the unit has no check here
begin
  Result := nil;
end;

class function TV166RCE2Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@ea58 -- REVIEWED 2026-12-03 v166 RC-E: fixed TV151 frame hook signature; the unit has no check here
begin
  Result := nil;
end;

class function TV166RCE2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@f761 -- REVIEWED 2026-12-03 v166 RC-E: fixed TV151 frame hook signature; the unit has no check here
begin
  Result := nil;
end;

end.
