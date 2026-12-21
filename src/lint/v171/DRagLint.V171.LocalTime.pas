unit DRagLint.V171.LocalTime;

{ Wave v171 lane RULERES -- local-time-as-instant (bug-patterns, hint, OFF): the local wall clock (`Now`) used as a point in time.
  When daylight saving ends one local hour happens twice and when it starts one is skipped, so a local value alone does not say
  WHEN something happened. The rule reads only the uses where that matters:
    - elapsed : the difference between `Now` and a field the same unit fills from `Now`, or `Now` compared with a deadline field
                made from `Now` plus hours, minutes or seconds. Start and end in ONE routine are gettickcount-wraparound's;
    - labelled: DateToISO8601 / DateTimeToUnix given `Now` without AInputIsUTC = False: the text or number claims to be UTC;
    - stored  : a dataset field, a query parameter, an ini / registry value or a dataset element set to `Now`;
    - sent    : a TJSONObject.AddPair value made from `Now`.
  `Now` may stand in a local variable that is assigned once. A text for a person (a log line, a file name), a calendar day, a
  value converted with ToUniversalTime and a difference in whole days are silent.

  The project option `accepted_time_source` (a string or an array of strings in drag-lint-lint.json) names the time functions the
  project uses on purpose. With "Now" in it stored and sent values are silent (local time is the project's convention); elapsed
  and labelled still report. Any other name is what the message recommends. }

interface

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: the local wall clock used as a point in time.</summary>
  RULE_LOCAL_INSTANT = 'local-time-as-instant';
  /// <summary>Catalog category of the rule.</summary>
  LOCAL_INSTANT_CATEGORY = 'bug-patterns';
  /// <summary>Default severity of the rule.</summary>
  LOCAL_INSTANT_SEVERITY = 'hint';
  /// <summary>Catalog title of the rule.</summary>
  LOCAL_INSTANT_TITLE = 'The local clock (Now) used as a point in time: stored in a dataset, parameter or ini file, sent in JSON, ' +
    'written as UTC by DateToISO8601 / DateTimeToUnix, or used for an elapsed time or a deadline across methods -- one local hour ' +
    'repeats when daylight saving ends. Needs --db. Use a UTC clock, or TStopwatch for a duration; the config key ' +
    'accepted_time_source names the time functions the project accepts';

type
  /// <summary>The local-time-as-instant check.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V171.RuleRes.TV171RuleResRules.CheckFile (DRagLint.V171.RuleRes.pas)</para>
  /// <para>Used in units: DRagLint.V171.RuleRes</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLocalTimeCheck = class
  public
    /// <summary>Checks one unit.</summary>
    /// <param name="ACtx">The file being linted; Store must be set.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per clock read that reaches a reported use; nil when none.</returns>
    class function Check(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils
  , System.Generics.Collections
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Lint.Config  // dl:ok uses-global-census@8a02 -- REVIEWED 2026-12-20 v171 RULERES: shared constants of the rule units, no state
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.CMP.Support
  , DRagLint.V169.RcH2
  , DRagLint.V171.HeldFlow
  ;

const
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_PARENS = 'exprParens';
  N_BINARY = 'exprBinary';
  N_SUBSCRIPT = 'exprSubscript';
  N_ROUTINE = 'defProc';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_OP = 'operator';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  OP_SUB = 'kSub';
  OP_ADD = 'kAdd';
  ORDER_OPS: array[0..3] of string = ('kLt', 'kGt', 'kLte', 'kGte');
  SELF_DOT = 'self.';
  NAME_NOW = 'now';
  CLOCK_SYMBOLS: array[0..1] of string = ('System.SysUtils.Now', 'System.DateUtils.TDateTimeHelper.Now');
  NOW_FORMS: array[0..3] of string = ('now', 'sysutils.now', 'system.sysutils.now', 'tdatetime.now');
  { unit prefixes a DateUtils routine may be written with }
  DATEUTILS_PREFIXES: array[0..1] of string = ('system.dateutils.', 'dateutils.');
  { differences DST changes; DaysBetween, WeeksBetween .. are whole days }
  DIFF_CALLS: array[0..7] of string = ('millisecondsbetween', 'secondsbetween', 'minutesbetween', 'hoursbetween',
    'millisecondspan', 'secondspan', 'minutespan', 'hourspan');
  { what makes a deadline; IncDay, IncMonth .. are calendar arithmetic }
  INC_CALLS: array[0..3] of string = ('incmillisecond', 'incsecond', 'incminute', 'inchour');
  UTC_LABEL_CALLS: array[0..1] of string = ('datetoiso8601', 'datetimetounix');
  { texts of a date and time that keep the value local }
  TEXT_CALLS: array[0..3] of string = ('datetimetostr', 'formatdatetime', 'datetimetosqltimestamp', 'sysutils.datetimetostr');
  VALUE_MEMBERS: array[0..4] of string = ('asdatetime', 'assqltimestamp', 'asstring', 'value', 'newvalue');
  INI_WRITES: array[0..1] of string = ('writedatetime', 'writestring');
  NAME_ADD_PAIR = 'addpair';
  ROOTS_VALUE: array[0..2] of string = ('tfield', 'tparam', 'tfdparam');
  ROOTS_INI: array[0..1] of string = ('tcustominifile', 'tregistry');
  ROOTS_LOOKUP: array[0..3] of string = ('tdataset', 'tparams', 'tfdparams', 'tfdcustomcommand');
  LOOKUP_CALLS: array[0..2] of string = ('fieldbyname', 'findfield', 'parambyname');
  ROOT_DATASET = 'tdataset';
  ROOT_JSON = 'tjsonobject';
  DST_NOTE = '; one local hour repeats when daylight saving ends';
  ADVICE_INSTANT = 'a UTC clock such as TDateTime.NowUTC';
  ADVICE_ELAPSED = 'TStopwatch or GetTickCount64';

type
  { How a field is filled from the clock. }
  TClockField = (cfOther, cfNow, cfDeadline);

  TLocalTimeScan = class  // dl:ok high-response@57b1 -- REVIEWED 2026-12-20 v171 RULERES: one scan and its caches; the checks share the routine and field tables
  strict private
    FCtx: TV151FileCtx;
    FSrc: TBytes;
    FReader: TExprTypeReader;
    FLocals: TRcH2Locals;
    FBareNow: Boolean;
    FLocalAccepted: Boolean;
    FRecommended: string;
    FFields: TDictionary<string, TClockField>;
    FDateFields: TDictionary<string, Boolean>;
    FOut: TList<TLintFinding>;
    FSeen: TDictionary<UInt32, Boolean>;
    function Text(const ANode: TTSNode): string;
    function CalleeOf(const ANode: TTSNode): string;
    class function ArgsOf(const ACall: TTSNode): TArray<TTSNode>; static;
    function IsNowRead(const ANode: TTSNode): Boolean;
    function ClockRead(const ANode: TTSNode): TTSNode;
    function ShownClock(const ANode: TTSNode): TTSNode;
    function FieldName(const ANode: TTSNode): string;
    function KindOfValue(const ARhs: TTSNode): TClockField;
    function FieldOf(const ANode: TTSNode): TClockField;
    function FilledHere(const ANode: TTSNode): Boolean;
    function HasTypeRoot(const ANode: TTSNode; const ARoots: array of string): Boolean;
    function IsValueHolder(const ANode: TTSNode): Boolean;
    function IsWholeDays(const ADiff: TTSNode): Boolean;
    function BareNowIsClock: Boolean;
    procedure ReadOption;
    procedure CollectFields(const ASymbols: TArray<TSymbol>; const ARoot: TTSNode);
    procedure CheckBinary(const ANode: TTSNode);
    procedure CheckCall(const ANode: TTSNode);
    procedure CheckStore(const ANode: TTSNode);
    procedure Emit(const ANode: TTSNode; const AWhat, AAdvice: string);
    procedure Walk(const ANode: TTSNode);
  public
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

function Unwrap(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do Result:= Result.NamedChild(0);
end;

function RoutineOf(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (Result.NodeType <> N_ROUTINE) do Result:= Result.Parent;
end;

{ ---------- TLocalTimeScan ---------- }

constructor TLocalTimeScan.Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FCtx:= ACtx;
  FSrc:= ASrc;
  FOut:= TList<TLintFinding>.Create;
  FSeen:= TDictionary<UInt32, Boolean>.Create;
  FFields:= TDictionary<string, TClockField>.Create;
  FDateFields:= TDictionary<string, Boolean>.Create;
  FReader:= TExprTypeReader.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, ASrc);
  var LSymbols: TArray<TSymbol>:= ACtx.Store.FindSymbolsByFile(ACtx.Path);
  FLocals:= TRcH2Locals.Create(LSymbols);
  FBareNow:= BareNowIsClock;
  ReadOption;
  CollectFields(LSymbols, ARoot);
end;

destructor TLocalTimeScan.Destroy;
begin
  FLocals.Free;
  FReader.Free;
  FDateFields.Free;
  FFields.Free;
  FSeen.Free;
  FOut.Free;
  inherited Destroy;
end;

{ False when this unit, or a unit its source names, declares another routine Now: the bare name may mean that one. }
function TLocalTimeScan.BareNowIsClock: Boolean;
begin
  Result:= True;
  var LSource: string:= TEncoding.UTF8.GetString(FSrc);
  for var S: TSymbol in FCtx.Store.FindSymbolsByNameAnyCase(NAME_NOW) do
    if (S.Kind in [skFunction, skMethod, skProperty, skField, skVarDecl]) and not MatchText(S.QualifiedName, CLOCK_SYMBOLS) and
      ((S.FileId = FCtx.FileId) or ContainsText(LSource, S.QualifiedName.Substring(0, S.QualifiedName.Length - Length('.Now')))) then
      Exit(False);
end;

procedure TLocalTimeScan.ReadOption;
begin
  for var LName: string in FCtx.Cfg.StringOption(STROPT_TIME_SOURCE, '').Split([#13, #10, ',', ';'], TStringSplitOptions.ExcludeEmpty) do
    if MatchStr(LowerCase(Trim(LName)), NOW_FORMS) then FLocalAccepted:= True
    else if (FRecommended = '') and (Trim(LName) <> '') then FRecommended:= Trim(LName);
end;

function TLocalTimeScan.Text(const ANode: TTSNode): string;
begin
  Result:= HeldText(FSrc, ANode);
end;

{ The called name, lower case, a DateUtils prefix dropped; '' when ANode is no call with arguments. }
function TLocalTimeScan.CalleeOf(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull or (ANode.NodeType <> N_CALL) then Exit;
  Result:= Text(ANode.ChildByField(F_ENTITY));
  for var LPrefix: string in DATEUTILS_PREFIXES do
    if Result.StartsWith(LPrefix) then Exit(Copy(Result, Length(LPrefix) + 1, MaxInt));
end;

class function TLocalTimeScan.ArgsOf(const ACall: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LArgs: TTSNode:= ACall.ChildByField(F_ARGS);
  if LArgs.IsNull then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do Result:= Result + [LArgs.NamedChild(I)];
end;

{ `Now`, `Now()`, `System.SysUtils.Now`, `TDateTime.Now`. }
function TLocalTimeScan.IsNowRead(const ANode: TTSNode): Boolean;
begin
  var LText: string:= Text(ANode);
  if LText.EndsWith('()') then LText:= Copy(LText, 1, Length(LText) - Length('()'));
  Result:= MatchStr(LText, NOW_FORMS) and (FBareNow or (LText <> NAME_NOW)) and
    ((LText <> NAME_NOW) or (FLocals.LocalTypeAt(NAME_NOW, Integer(ANode.StartPoint.Row) + 1) = ''));
end;

{ The clock read ANode is: a direct read, or a local variable whose only assignment in the routine is one. Null otherwise. }
function TLocalTimeScan.ClockRead(const ANode: TTSNode): TTSNode;
var
  LName: string;
  LCount: Integer;
  LFrom: TTSNode;

  procedure Seek(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if (N.NodeType = N_ASSIGN) and MatchStr(Text(N.ChildByField(F_LHS)).Replace('var', '').Split([':'])[0], [LName]) then
    begin
      Inc(LCount);
      LFrom:= Unwrap(N.ChildByField(F_RHS));
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Seek(N.NamedChild(I));
  end;

begin
  Result:= Default(TTSNode);
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull then Exit;
  if IsNowRead(LNode) then Exit(LNode);
  if LNode.NodeType <> N_IDENT then Exit;
  LName:= Text(LNode);
  if FLocals.LocalTypeAt(LName, Integer(LNode.StartPoint.Row) + 1) <> 'tdatetime' then Exit;
  LCount:= 0;
  LFrom:= Default(TTSNode);
  Seek(RoutineOf(LNode));
  if (LCount = 1) and IsNowRead(LFrom) then Result:= LNode;
end;

{ The clock read inside a value that only formats it: `DateTimeToStr(Now)`, `FormatDateTime('.. hh:nn', Now)`, `Now`. }
function TLocalTimeScan.ShownClock(const ANode: TTSNode): TTSNode;
begin
  var LNode: TTSNode:= Unwrap(ArgValueNode(ANode));
  Result:= ClockRead(LNode);
  if not Result.IsNull then Exit;
  var LCallee: string:= CalleeOf(LNode);
  if (LCallee = '') or not MatchStr(LCallee, TEXT_CALLS) then Exit;
  var LArgs: TArray<TTSNode>:= ArgsOf(LNode);
  for var LArg: TTSNode in LArgs do
  begin
    { a format without an hour is a calendar day }
    if (LCallee = 'formatdatetime') and Text(LArg).StartsWith('''') and not Text(LArg).Contains('h') then Exit(Default(TTSNode));
    var LRead: TTSNode:= ClockRead(LArg);
    if not LRead.IsNull then Exit(LRead);
  end;
end;

{ The field name of `F` or `Self.F`; '' for anything else and for a name a local or parameter takes. }
function TLocalTimeScan.FieldName(const ANode: TTSNode): string;
begin
  Result:= '';
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull or not ((LNode.NodeType = N_IDENT) or (LNode.NodeType = N_DOT)) then Exit;
  var LText: string:= Text(LNode);
  if LText.StartsWith(SELF_DOT) then Delete(LText, 1, Length(SELF_DOT));
  if FDateFields.ContainsKey(LText) then Result:= LText;
end;

{ Now -> cfNow; Now plus a time span -> cfDeadline; anything else -> cfOther. }
function TLocalTimeScan.KindOfValue(const ARhs: TTSNode): TClockField;
begin
  Result:= cfOther;
  var LNode: TTSNode:= Unwrap(ARhs);
  if LNode.IsNull then Exit;
  if not ClockRead(LNode).IsNull then Exit(cfNow);
  if LNode.NodeType = N_BINARY then
  begin
    var LOp: TTSNode:= LNode.ChildByField(F_OP);
    { Now + 1 is tomorrow: calendar arithmetic }
    if (not LOp.IsNull) and ((LOp.NodeType = OP_ADD) or (LOp.NodeType = OP_SUB)) and
      not ClockRead(LNode.ChildByField(F_LHS)).IsNull and (StrToIntDef(Text(LNode.ChildByField(F_RHS)), -1) < 0) then Result:= cfDeadline;
    Exit;
  end;
  if not MatchStr(CalleeOf(LNode), INC_CALLS) then Exit;
  var LArgs: TArray<TTSNode>:= ArgsOf(LNode);
  if (Length(LArgs) > 0) and not ClockRead(LArgs[0]).IsNull then Result:= cfDeadline;
end;

{ The TDateTime fields of the unit's classes, and how each is filled: every assignment but `F := 0` must come from the clock. }
procedure TLocalTimeScan.CollectFields(const ASymbols: TArray<TSymbol>; const ARoot: TTSNode);
var
  LSeen: TDictionary<string, Boolean>;

  procedure Seek(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if N.NodeType = N_ASSIGN then
    begin
      var LName: string:= FieldName(N.ChildByField(F_LHS));
      var LRight: TTSNode:= N.ChildByField(F_RHS);
      if (LName <> '') and (Text(LRight) <> '0') then
      begin
        var LKind: TClockField:= KindOfValue(LRight);
        var LOld: TClockField;
        if FFields.TryGetValue(LName, LOld) and (LOld <> LKind) then LKind:= cfOther;
        FFields.AddOrSetValue(LName, LKind);
      end;
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Seek(N.NamedChild(I));
  end;

begin
  LSeen:= TDictionary<string, Boolean>.Create;
  try
    for var S: TSymbol in ASymbols do
      if S.Kind = skField then
      begin
        var LName: string:= LowerCase(S.Name);
        { two classes of the unit with a field of this name: the name alone does not tell them apart }
        if LSeen.ContainsKey(LName) then FDateFields.Remove(LName)
        else if SameText(Trim(S.Signature.Replace(':', '').Replace(';', '')), 'TDateTime') then FDateFields.Add(LName, True);
        LSeen.AddOrSetValue(LName, True);
      end;
  finally
    LSeen.Free;
  end;
  if FDateFields.Count > 0 then Seek(ARoot);
end;

function TLocalTimeScan.FieldOf(const ANode: TTSNode): TClockField;
begin
  if not FFields.TryGetValue(FieldName(ANode), Result) then Result:= cfOther;
end;

{ The routine around ANode fills the field itself: gettickcount-wraparound reports that shape. }
function TLocalTimeScan.FilledHere(const ANode: TTSNode): Boolean;
var
  LName: string;

  function Seek(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.IsNull or (N.StartByte > ANode.StartByte) then Exit;
    if (N.NodeType = N_ASSIGN) and (FieldName(N.ChildByField(F_LHS)) = LName) then Exit(True);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if Seek(N.NamedChild(I)) then Exit(True);
  end;

begin
  LName:= FieldName(ANode);
  Result:= Seek(RoutineOf(ANode));
end;

function TLocalTimeScan.HasTypeRoot(const ANode: TTSNode; const ARoots: array of string): Boolean;
begin
  Result:= False;
  var LLeaf: string;
  if not FReader.TypeLeafOf(ANode, LLeaf) then Exit;
  LLeaf:= LowerCase(LLeaf);
  for var LRoot: string in ARoots do
    if (LLeaf = LRoot) or (FReader.Descends(LLeaf, LRoot) = tdYes) then Exit(True);
end;

{ A dataset field or a query parameter: by its type, or as `Q.FieldByName(..)` / `Q.ParamByName(..)` of a dataset or parameter
  list (the result type of a library method is not always in the index). }
function TLocalTimeScan.IsValueHolder(const ANode: TTSNode): Boolean;
begin
  if HasTypeRoot(ANode, ROOTS_VALUE) then Exit(True);
  Result:= False;
  if ANode.NodeType <> N_CALL then Exit;
  var LEntity: TTSNode:= ANode.ChildByField(F_ENTITY);
  Result:= (LEntity.NodeType = N_DOT) and MatchStr(Text(LEntity.ChildByField(F_RHS)), LOOKUP_CALLS) and
    HasTypeRoot(LEntity.ChildByField(F_LHS), ROOTS_LOOKUP);
end;

{ `Now - F > 7`, `Trunc(Now - F)`: whole days, where an hour does not matter. }
function TLocalTimeScan.IsWholeDays(const ADiff: TTSNode): Boolean;
const
  DAY_CALLS: array[0..2] of string = ('trunc', 'round', 'int');
begin
  Result:= False;
  var LUp: TTSNode:= ADiff.Parent;
  while (not LUp.IsNull) and (LUp.NodeType = N_PARENS) do LUp:= LUp.Parent;
  if LUp.IsNull then Exit;
  if LUp.NodeType = N_BINARY then
  begin
    var LOp: TTSNode:= LUp.ChildByField(F_OP);
    Exit((not LOp.IsNull) and MatchStr(LOp.NodeType, ORDER_OPS) and
      ((StrToIntDef(Text(LUp.ChildByField(F_RHS)), 0) > 0) or (StrToIntDef(Text(LUp.ChildByField(F_LHS)), 0) > 0)));
  end;
  Result:= (not LUp.Parent.IsNull) and MatchStr(CalleeOf(LUp.Parent), DAY_CALLS);
end;

procedure TLocalTimeScan.Emit(const ANode: TTSNode; const AWhat, AAdvice: string);
begin
  if FSeen.ContainsKey(ANode.StartByte) then Exit;
  FSeen.Add(ANode.StartByte, True);
  FOut.Add(CmpFinding(FCtx.Path, RULE_LOCAL_INSTANT, LOCAL_INSTANT_SEVERITY, Format('%s. Use %s', [AWhat, AAdvice]), ANode, ANode));
end;

procedure TLocalTimeScan.CheckBinary(const ANode: TTSNode);

  { the field in a deadline expression: `FDeadline`, `FLast + FTimeout`, `IncSecond(FLast, 5)` }
  function DeadlineField(const N: TTSNode): TTSNode;
  begin
    Result:= Default(TTSNode);
    var LNode: TTSNode:= Unwrap(N);
    if FieldOf(LNode) = cfDeadline then Exit(LNode);
    var LBase: TTSNode:= Default(TTSNode);
    if (LNode.NodeType = N_BINARY) and (LNode.ChildByField(F_OP).NodeType = OP_ADD) and
      (StrToIntDef(Text(LNode.ChildByField(F_RHS)), -1) < 0) then LBase:= LNode.ChildByField(F_LHS)
    else if MatchStr(CalleeOf(LNode), INC_CALLS) and (Length(ArgsOf(LNode)) > 0) then LBase:= ArgsOf(LNode)[0];
    if (not LBase.IsNull) and (FieldOf(LBase) = cfNow) then Result:= Unwrap(LBase);
  end;

begin
  var LOp: TTSNode:= ANode.ChildByField(F_OP);
  if LOp.IsNull then Exit;
  var LLeft: TTSNode:= ANode.ChildByField(F_LHS);
  var LRight: TTSNode:= ANode.ChildByField(F_RHS);
  if LOp.NodeType = OP_SUB then
  begin
    { `FDeadline - Now` is the time left, `Now - FStart` the time gone }
    var LRead: TTSNode:= ClockRead(LLeft);
    var LField: TTSNode:= if LRead.IsNull then LLeft else LRight;
    if LRead.IsNull then LRead:= ClockRead(LRight);
    if LRead.IsNull or (FieldOf(LField) = cfOther) or FilledHere(Unwrap(LField)) or IsWholeDays(ANode) then Exit;
    Emit(ANode, Format('The time between %s and Now is measured on the local clock' + DST_NOTE, [CmpText(FSrc, LField)]), ADVICE_ELAPSED);
  end
  else if MatchStr(LOp.NodeType, ORDER_OPS) then
  begin
    var LOnLeft: Boolean:= not ClockRead(LLeft).IsNull;
    if not LOnLeft and ClockRead(LRight).IsNull then Exit;
    var LField: TTSNode:= DeadlineField(if LOnLeft then LRight else LLeft);
    if LField.IsNull then Exit;
    Emit(ANode, Format('The deadline made from %s is compared with the local clock' + DST_NOTE, [CmpText(FSrc, LField)]), ADVICE_ELAPSED);
  end;
end;

procedure TLocalTimeScan.CheckCall(const ANode: TTSNode);  // dl:ok too-many-exit-points@3a06 -- REVIEWED 2026-12-20 v171 RULERES: one guard clause per node shape the routine decides
const
  UTC_FLAG = 1;
  DIFF_ARGS = 2;
begin
  var LArgs: TArray<TTSNode>:= ArgsOf(ANode);
  if LArgs = nil then Exit;
  var LCallee: string:= CalleeOf(ANode);
  if MatchStr(LCallee, DIFF_CALLS) and (Length(LArgs) = DIFF_ARGS) then
  begin
    var LField: TTSNode:= if ClockRead(LArgs[0]).IsNull then LArgs[0] else LArgs[1];
    if (ClockRead(LArgs[0]).IsNull and ClockRead(LArgs[1]).IsNull) or (FieldOf(LField) = cfOther) or FilledHere(LField) then Exit;
    Emit(ANode, Format('The time between %s and Now is measured on the local clock' + DST_NOTE, [CmpText(FSrc, LField)]), ADVICE_ELAPSED);
    Exit;
  end;
  if MatchStr(LCallee, UTC_LABEL_CALLS) then
  begin
    { the RTL default of AInputIsUTC is True }
    if (Length(LArgs) > UTC_FLAG) and (Text(ArgValueNode(LArgs[UTC_FLAG])) <> 'true') then Exit;
    var LRead: TTSNode:= ClockRead(LArgs[0]);
    if not LRead.IsNull then
      Emit(ANode, Format('%s treats the local time %s as UTC because AInputIsUTC is True here: the result is wrong by the zone offset',
        [CmpText(FSrc, ANode.ChildByField(F_ENTITY)), CmpText(FSrc, LRead)]), 'AInputIsUTC = False, or ' + ADVICE_INSTANT);
    Exit;
  end;
  if FLocalAccepted then Exit;
  var LEntity: TTSNode:= ANode.ChildByField(F_ENTITY);
  if LEntity.IsNull or (LEntity.NodeType <> N_DOT) then Exit;
  var LMember: string:= Text(LEntity.ChildByField(F_RHS));
  var LValue: TTSNode:= ShownClock(LArgs[High(LArgs)]);
  if LValue.IsNull then Exit;
  var LAdvice: string:= if FRecommended <> '' then FRecommended else ADVICE_INSTANT;
  if (LMember = NAME_ADD_PAIR) and HasTypeRoot(LEntity.ChildByField(F_LHS), [ROOT_JSON]) then
    Emit(ANode, 'The local time is sent in JSON without its zone' + DST_NOTE, LAdvice)
  else if MatchStr(LMember, INI_WRITES) and HasTypeRoot(LEntity.ChildByField(F_LHS), ROOTS_INI) then
    Emit(ANode, 'The local time is stored without its zone' + DST_NOTE, LAdvice);
end;

procedure TLocalTimeScan.CheckStore(const ANode: TTSNode);
begin
  if FLocalAccepted then Exit;
  var LLeft: TTSNode:= ANode.ChildByField(F_LHS);
  if LLeft.IsNull or not ((LLeft.NodeType = N_DOT) or (LLeft.NodeType = N_SUBSCRIPT)) then Exit;
  if ShownClock(ANode.ChildByField(F_RHS)).IsNull then Exit;
  var LStored: Boolean:= False;
  if LLeft.NodeType = N_DOT then
    LStored:= MatchStr(Text(LLeft.ChildByField(F_RHS)), VALUE_MEMBERS) and IsValueHolder(LLeft.ChildByField(F_LHS))
  else if LLeft.NamedChildCount > 0 then
  begin
    { DataSet['X'], DataSet.FieldValues['X'] }
    var LBase: TTSNode:= LLeft.NamedChild(0);
    if (LBase.NodeType = N_DOT) and (Text(LBase.ChildByField(F_RHS)) = 'fieldvalues') then LBase:= LBase.ChildByField(F_LHS);
    LStored:= HasTypeRoot(LBase, [ROOT_DATASET]);
  end;
  if LStored then
    Emit(ANode, Format('The local time is stored in %s without its zone' + DST_NOTE, [CmpText(FSrc, LLeft)]),
      if FRecommended <> '' then FRecommended else ADVICE_INSTANT);
end;

procedure TLocalTimeScan.Walk(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  var LType: string:= ANode.NodeType;
  if LType = N_BINARY then CheckBinary(ANode)
  else if LType = N_CALL then CheckCall(ANode)
  else if LType = N_ASSIGN then CheckStore(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I));
end;

function TLocalTimeScan.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  Walk(ARoot);
  Result:= FOut.ToArray;
end;

{ ---------- TLocalTimeCheck ---------- }

class function TLocalTimeCheck.Check(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or not ContainsText(TEncoding.UTF8.GetString(ASrc), NAME_NOW) then Exit;
  var LScan: TLocalTimeScan:= TLocalTimeScan.Create(ACtx, ASrc, ARoot);
  try
    Result:= LScan.Run(ARoot);
  finally
    LScan.Free;
  end;
end;

end.
