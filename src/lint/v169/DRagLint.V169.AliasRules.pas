unit DRagLint.V169.AliasRules;

{ Wave v169 (1.69) lane READ169-ALIAS -- the first reader of the G-57 alias facts (alias_slots, alias_events,
  alias_summaries; DRagLint.Index.AliasFacts, design C:\TEMP\claude\lanes\archive\v168\EXT169-PREP\ALIAS-DESIGN.md
  section 5). Called only by DRagLint.V151.Dispatch.

  interface-object-mixing-across-routines (bug, OFF until measured): one instance of a reference-counted class (the
    index proves it descends from TInterfacedObject and the class itself declares no _Release) is freed through an
    OBJECT reference while an INTERFACE reference keeps counting it, and at least one of the two happens in ANOTHER
    routine -- `pH.Keep(vObj)` stores it in an interface field, then `Kill(vObj)` frees it; or `Consume(vObj)` takes it
    as an interface parameter (an implicit interface temporary) and `vObj.Free` follows. The later _Release touches freed
    memory (CWE-416). The same-routine slice (`vIntf := vObj; vObj.Free`) stays with interface-object-mixing.
    Reported once per free site (the Free / FreeAndNil call, or the call of the routine that frees). Needs --db and an
    index built by a 1.69 extractor (no alias tables: silent). Precision limits are the fact's: flow-insensitive
    per-routine alias sets, depth-0 callee summaries, certain call edges only. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a reference-counted instance freed through an object reference while an interface reference,
  /// taken or freed in another routine, still counts it.</summary>
  RULE_ALIAS_MIX = 'interface-object-mixing-across-routines';

type
  /// <summary>Checker entry points of v169 lane READ169-ALIAS; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV169AliasRules = class
  public
    /// <summary>Declares interface-object-mixing-across-routines (bug-patterns, warning, OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V169.AliasRules.TV169AliasRules.CheckFile"/>
    /// <seealso cref="DRagLint.V169.AliasRules.TV169AliasRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check from the index: every alias set of every routine of the file whose instance is freed
    /// through an object reference while an interface reference holds it, one side in a callee.</summary>
    /// <param name="ACtx">The file being linted; Store must be a SQLite index with the 1.69 alias tables.</param>
    /// <returns>Findings at the free sites; nil when the rule is off, without --db, without alias tables or when
    /// none.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , FireDAC.Stan.Param // dl:unit FireDAC.Stan.Param accepted -- TFDParam.AsLargeInt is inline: dcc expands it only with the declaring unit in uses (H2443)
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.RefTypeRules
  ;

const
  CATEGORY = 'bug-patterns';
  SEV_WARNING = 'warning';
  REFCOUNTED_ROOT = 'TInterfacedObject';
  EV_FREE = 'free';
  EV_TO_INTF = 'to_intf';
  EV_ARG = 'arg';
  EV_RECV = 'recv';
  EFF_FREES = 'frees';
  EFF_STORES_INTF = 'stores_intf';
  REF_OBJ = 'obj';
  EFF_SEP = ',';
  EFF_TARGET_SEP = ':';
  KEY_SEP = ':';
  PARAM_FILE = 'f';
  { Columns of SQL_SLOTS }
  CS_SYM = 0;
  CS_SET = 1;
  CS_REF = 2;
  CS_NAME = 3;
  CS_TYPE = 4;
  CS_OWN_RELEASE = 5;
  { Columns of SQL_EVENTS }
  CE_SYM = 0;
  CE_SET = 1;
  CE_KIND = 2;
  CE_LINE = 3;
  CE_COL = 4;
  CE_CALLEE = 5;
  CE_TARGET = 7;
  CE_EFFECTS = 8;
  CE_INTF_PARAM = 9;
  CE_ORDINAL = 10;

  { The obj / intf slots of the file, and whether the slot's class (by name, in the project) declares its own
    _Release -- a class that takes over counting is not trusted to count. }
  SQL_SLOTS =
    'SELECT a.symbol_id, a.set_no, a.ref_kind, a.slot_name, COALESCE(a.type_text, ''''), ' +
    '  EXISTS (SELECT 1 FROM symbols c JOIN symbols m ON m.parent_id = c.id ' +
    '          WHERE c.name = a.type_text COLLATE NOCASE AND m.name = ''_Release'' COLLATE NOCASE) ' +
    'FROM alias_slots a WHERE a.file_id = :f AND a.ref_kind IN (''obj'', ''intf'')';

  { The events that go through an OBJECT handle, each with the certain call target at its position, that target's
    summary effects for the slot it binds ('effect:target' joined by ','), and whether the target's parameter at the
    argument position is an interface. }
  SQL_EVENTS_HEAD =
    'SELECT e.symbol_id, e.set_no, e.ev_kind, e.line, e.col, COALESCE(e.callee, ''''), e.arg_index, ' +
    '  COALESCE(ce.target_symbol_id, 0), ' +
    '  COALESCE((SELECT GROUP_CONCAT(m.effect || '':'' || COALESCE(m.target, ''''), '','') FROM alias_summaries m ' +
    '    WHERE m.symbol_id = ce.target_symbol_id ' +
    '      AND m.slot_kind = (CASE WHEN e.ev_kind = ''arg'' THEN ''param'' ELSE ''self'' END) ' +
    '      AND (e.ev_kind <> ''arg'' OR m.slot_index = e.arg_index)), ''''), ' +
    '  EXISTS (SELECT 1 FROM alias_slots p WHERE p.symbol_id = ce.target_symbol_id AND p.slot_kind = ''param'' ' +
    '    AND p.slot_index = e.arg_index AND p.ref_kind = ''intf''), ' +
    '  e.ordinal ' +
    'FROM alias_events e ' +
    'LEFT JOIN refs r ON r.file_id = e.file_id AND r.start_line = e.line AND r.start_col = e.col ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id AND ce.confidence = ''certain'' AND ';
  SQL_EVENTS_TAIL =
    ' WHERE e.file_id = :f AND e.via_kind = ''obj'' AND e.ev_kind IN (''free'', ''to_intf'', ''arg'', ''recv'') ' +
    'ORDER BY e.ordinal, ce.target_symbol_id DESC';

type
  /// One side of a conflict: a place where an interface reference counts the instance, or where it is freed.
  TAliasSide = record
    Line, Col: Integer;
    Desc: string;
    InCallee: Boolean;
  end;

  /// What the file's events and slots say about one alias set (routine symbol id + set number).
  TAliasSet = class
  public
    ObjTypes: TList<string>;
    Holders: TList<TAliasSide>;
    Frees: TList<TAliasSide>;
    OwnRelease: Boolean;
    constructor Create;
    destructor Destroy; override;
  end;

  /// One file's run: loads the rows, groups them by set, decides and reports.
  TAliasRun = class
  strict private
    FCtx: TV151FileCtx;
    FSets: TObjectDictionary<string, TAliasSet>;
    FCounted: TDictionary<string, Boolean>;
    FTypes: TExprTypeReader;
    function SetOf(ASym: Int64; ASetNo: Integer): TAliasSet;
    function NewQuery(const ASql: string): TFDQuery;
    procedure LoadSlots;
    procedure LoadEvents;
    function IsCounted(ASet: TAliasSet): Boolean;
    function Decide(ASet: TAliasSet): TArray<TLintFinding>;
  public
    constructor Create(const ACtx: TV151FileCtx);
    destructor Destroy; override;
    function Execute: TArray<TLintFinding>;
  end;

function Side(ALine, ACol: Integer; const ADesc: string; AInCallee: Boolean): TAliasSide;
begin
  Result.Line:= ALine;
  Result.Col:= ACol;
  Result.Desc:= ADesc;
  Result.InCallee:= AInCallee;
end;

function NewFinding(const APath, AMessage: string; ALine, ACol: Integer): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := RULE_ALIAS_MIX;
  Result.Severity := SEV_WARNING;
  Result.Message  := AMessage;
  Result.FilePath := APath;
  Result.StartLine:= ALine;
  Result.StartCol := ACol;
  Result.EndLine  := ALine;
  Result.EndCol   := ACol + 1;
end;

{ ---------- TAliasSet ---------- }

constructor TAliasSet.Create;
begin
  inherited Create;
  ObjTypes:= TList<string>.Create;
  Holders:= TList<TAliasSide>.Create;
  Frees:= TList<TAliasSide>.Create;
end;

destructor TAliasSet.Destroy;
begin
  Frees.Free;
  Holders.Free;
  ObjTypes.Free;
  inherited Destroy;
end;

{ ---------- TAliasRun ---------- }

constructor TAliasRun.Create(const ACtx: TV151FileCtx);
begin
  inherited Create;
  FCtx:= ACtx;
  FSets:= TObjectDictionary<string, TAliasSet>.Create([doOwnsValues]);
  FCounted:= TDictionary<string, Boolean>.Create;
  FTypes:= TExprTypeReader.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, TAstParseCache.Get(ACtx.Path).Src);
end;

destructor TAliasRun.Destroy;
begin
  FTypes.Free;
  FCounted.Free;
  FSets.Free;
  inherited Destroy;
end;

function TAliasRun.SetOf(ASym: Int64; ASetNo: Integer): TAliasSet;
begin
  var LKey: string:= IntToStr(ASym) + KEY_SEP + IntToStr(ASetNo);
  if not FSets.TryGetValue(LKey, Result) then
  begin
    Result:= TAliasSet.Create;
    FSets.Add(LKey, Result);
  end;
end;

function TAliasRun.NewQuery(const ASql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= TSQLiteSymbolStore(FCtx.Store).GetConnection;
    Result.SQL.Text:= ASql;
    Result.ParamByName(PARAM_FILE).AsLargeInt:= FCtx.FileId;
  except
    Result.Free;
    raise;
  end;
end;

procedure TAliasRun.LoadSlots;
begin
  var Q: TFDQuery:= NewQuery(SQL_SLOTS);
  try
    Q.Open;
    while not Q.Eof do
    begin
      var S: TAliasSet:= SetOf(Q.Fields[CS_SYM].AsLargeInt, Q.Fields[CS_SET].AsInteger);
      if Q.Fields[CS_REF].AsString = REF_OBJ then
      begin
        if Q.Fields[CS_TYPE].AsString <> '' then S.ObjTypes.Add(Q.Fields[CS_TYPE].AsString);
        S.OwnRelease:= S.OwnRelease or (Q.Fields[CS_OWN_RELEASE].AsInteger <> 0);
      end
      else
        S.Holders.Add(Side(0, 0, 'interface reference ' + Q.Fields[CS_NAME].AsString, False));
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The callee effects of one arg / recv event row AQ, added to ASet as free sites and interface holders. }
procedure AddCallEffects(ASet: TAliasSet; AQ: TFDQuery);
begin
  var LLine: Integer:= AQ.Fields[CE_LINE].AsInteger;
  var LCol: Integer:= AQ.Fields[CE_COL].AsInteger;
  var LCallee: string:= AQ.Fields[CE_CALLEE].AsString;
  var LIsArg: Boolean:= AQ.Fields[CE_KIND].AsString = EV_ARG;
  var LStored: Boolean:= False;
  for var LPair: string in SplitString(AQ.Fields[CE_EFFECTS].AsString, EFF_SEP) do
  begin
    var LCut: Integer:= Pos(EFF_TARGET_SEP, LPair);
    if LCut = 0 then Continue;
    var LEffect: string:= Copy(LPair, 1, LCut - 1);
    var LTarget: string:= Copy(LPair, LCut + 1, MaxInt);
    { only 'frees' and 'stores_intf' are mixing signals; every other effect (stores_obj, returns, the
      EXT169-ALIAS2 'escapes' of Self, any later one) is ignored on purpose }
    if LEffect = EFF_FREES then
      ASet.Frees.Add(Side(LLine, LCol, Format('%s (line %d) frees it', [LCallee, LLine]), True))
    else if LEffect = EFF_STORES_INTF then
    begin
      LStored:= True;
      ASet.Holders.Add(Side(LLine, LCol, Format('%s (line %d) stores it in interface %s', [LCallee, LLine, LTarget]), True));
    end;
  end;
  if LIsArg and (not LStored) and (AQ.Fields[CE_INTF_PARAM].AsInteger <> 0) then
    ASet.Holders.Add(Side(LLine, LCol, Format('%s (line %d) takes it as an interface parameter (an implicit ' +
      'interface reference)', [LCallee, LLine]), True));
end;

procedure TAliasRun.LoadEvents;
begin
  var Q: TFDQuery:= NewQuery(SQL_EVENTS_HEAD + CallsOnlyEdgeSql('ce', TSQLiteSymbolStore(FCtx.Store).HasCallEdgeKind) +
    SQL_EVENTS_TAIL);
  try
    Q.Open;
    var LLast: Int64:= -1;
    while not Q.Eof do
    begin
      { one row per event: a position with several refs repeats it, the row with a target sorts first }
      var LOrdinal: Int64:= Q.Fields[CE_ORDINAL].AsLargeInt;
      if LOrdinal <> LLast then
      begin
        LLast:= LOrdinal;
        var S: TAliasSet:= SetOf(Q.Fields[CE_SYM].AsLargeInt, Q.Fields[CE_SET].AsInteger);
        var LKind: string:= Q.Fields[CE_KIND].AsString;
        var LLine: Integer:= Q.Fields[CE_LINE].AsInteger;
        var LCol: Integer:= Q.Fields[CE_COL].AsInteger;
        if LKind = EV_FREE then
          S.Frees.Add(Side(LLine, LCol, Q.Fields[CE_CALLEE].AsString + ' here', False))
        else if LKind = EV_TO_INTF then
          S.Holders.Add(Side(LLine, LCol, Format('the interface assignment at line %d', [LLine]), False))
        else if ((LKind = EV_ARG) or (LKind = EV_RECV)) and (Q.Fields[CE_TARGET].AsLargeInt <> 0) then
          AddCallEffects(S, Q);
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TAliasRun.IsCounted(ASet: TAliasSet): Boolean;
begin
  Result:= False;
  if ASet.OwnRelease then Exit;
  for var LType: string in ASet.ObjTypes do
  begin
    var LKey: string:= LowerCase(LType);
    var LYes: Boolean;
    if not FCounted.TryGetValue(LKey, LYes) then
    begin
      LYes:= FTypes.Descends(LType, REFCOUNTED_ROOT) = tdYes;
      FCounted.Add(LKey, LYes);
    end;
    if LYes then Exit(True);
  end;
end;

function TAliasRun.Decide(ASet: TAliasSet): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ASet.Frees.Count = 0) or (ASet.Holders.Count = 0) or (ASet.ObjTypes.Count = 0) then Exit;
  var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LFree: TAliasSide in ASet.Frees do
    begin
      var LKey: string:= IntToStr(LFree.Line) + KEY_SEP + IntToStr(LFree.Col);
      if LSeen.ContainsKey(LKey) then Continue;
      { the pair must cross a routine boundary; a callee-side holder is preferred for the message }
      var LHolder: string:= '';
      for var H: TAliasSide in ASet.Holders do
        if (H.InCallee or LFree.InCallee) and ((LHolder = '') or H.InCallee) then
        begin
          LHolder:= H.Desc;
          if H.InCallee then Break;
        end;
      if LHolder = '' then Continue;
      if not IsCounted(ASet) then Exit;
      LSeen.Add(LKey, True);
      Result:= Result + [NewFinding(FCtx.Path, Format('Reference-counted %s instance freed through an object ' +
        'reference (%s) while an interface reference still counts it (%s): the later _Release touches freed memory ' +
        '(CWE-416). Hold it through interfaces only, or do not free it by hand', [ASet.ObjTypes[0], LFree.Desc,
        LHolder]), LFree.Line, LFree.Col)];
    end;
  finally
    LSeen.Free;
  end;
end;

function TAliasRun.Execute: TArray<TLintFinding>;
begin
  Result:= nil;
  LoadSlots;
  if FSets.Count = 0 then Exit;
  LoadEvents;
  for var S: TAliasSet in FSets.Values do
    Result:= Result + Decide(S);
end;

{ ---------- TV169AliasRules ---------- }

class procedure TV169AliasRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ALIAS_MIX, CATEGORY, SEV_WARNING, 'An instance of a reference-counted class (descends ' +
    'from TInterfacedObject) freed through an object reference while an interface reference still counts it, with ' +
    'the free or the interface reference in another routine (a callee stores it in an interface field, takes it as ' +
    'an interface parameter, or frees it): the later _Release touches freed memory (CWE-416). Reads the 1.69 alias ' +
    'facts; needs --db', False));
end;

class function TV169AliasRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or (ACtx.FileId <= 0) then Exit;
  if not ((SameText(ACtx.NarrowRule, RULE_ALIAS_MIX) or ACtx.Cfg.IsEnabled(RULE_ALIAS_MIX)) and
    ACtx.Wants(RULE_ALIAS_MIX)) then Exit;
  if (ACtx.Store is not TSQLiteSymbolStore) or not TSQLiteSymbolStore(ACtx.Store).HasV169AliasTables then Exit;
  var LRun: TAliasRun:= TAliasRun.Create(ACtx);
  try
    Result:= LRun.Execute;
  finally
    LRun.Free;
  end;
end;

class function TV169AliasRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@64fb -- REVIEWED 2026-12-13 v169 READ169-ALIAS: fixed TV151 frame hook signature; the lane has no project check
begin
  Result:= nil;
end;

end.
