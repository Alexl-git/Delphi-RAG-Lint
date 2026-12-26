unit DRagLint.V290.ProofCtorOrder;

{ override-reads-field-set-later: a constructor of the base class calls a virtual method; the override in the descendant reads a field that
  the constructor of the descendant sets only behind `inherited Create`. The override sees 0, '' or nil.

    TStore.Create        Load;                              virtual
    TSectorStore.Create  inherited Create; FExtra := AExtra;
    TSectorStore.Load    ReadBlock(FSize + FExtra)          FExtra is still 0

  virtual-method-in-constructor reports every such call in a base class. This rule reports only the pair that goes wrong, at the read.

  PROOF. The calls from the constructor down to the override, the read in the override and the write behind inherited stand outside every
  branch and loop. SILENT when the override tests the field first (Assigned, nil, a Boolean), returns early before the read, or sets it
  itself; when the constructor sets the field also before inherited; and when it sets the value a new object has anyway. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id: an override runs before its own constructor has set the field it reads.</summary>
  RULE_FIELD_SET_LATER = 'override-reads-field-set-later';

/// <summary>Finds overrides that a base constructor calls and that read a field their own constructor sets later.</summary>
/// <param name="APaths">The call graph of the project.</param>
/// <returns>One finding per override and field, at the read.</returns>
function OverridesThatReadTooEarly(APaths: TCallPaths): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V290.ProofTree
  ;

const
  MAX_CLIMB = 32;
  MAX_CALLS = 3;
  SEP = '|';
  SEVERAL = -1;
  N_INHERITED = 'inherited';
  N_ARGS = 'exprArgs';
  START_VALUES: array[0..5] of string = ('nil', '0', 'false', '''''', '0.0', '[]');
  F_OPERATOR = 'operator';
  ARITHMETIC: array[0..7] of string = ('+', '-', '*', '/', 'div', 'mod', 'shl', 'shr');
  { Routines that set the variable they get, or only ask for it. }
  NO_READ: array[0..6] of string = ('SetLength', 'FillChar', 'Initialize', 'Finalize', 'FreeAndNil', 'Assigned', 'ZeroMemory');
  SQL_METHODS = 'SELECT id, COALESCE(parent_id, 0), LOWER(name), kind = ''constructor'', COALESCE(directives, '''') LIKE ''%override%'' FROM symbols ' +
    'WHERE impl_start_line > 0 AND kind IN (''method'', ''constructor'', ''procedure'', ''function'')';
  SQL_BASES = 'SELECT symbol_id, COALESCE(ancestor_symbol_id, 0) FROM type_ancestors WHERE ordinal = 0';
  SQL_FIELDS = 'SELECT parent_id, LOWER(name) FROM symbols WHERE kind = ''field''';
  SQL_HIDDEN = 'SELECT parent_id, LOWER(name) FROM symbols WHERE kind IN (''param'', ''local_var'')';
  MSG = '%0:s reads %1:s here, but %2:s sets %1:s only in line %3:d, behind inherited, and the constructor of the base class has called %0:s before that (%4:s): ' +
    '%1:s still has the value of a new object';

type
  TFieldSets = TDictionary<string, Integer>;  { field, lower case -> line of the assignment behind inherited }

  TCtorOrderRun = class  // dl:ok high-response@c767 -- REVIEWED 2026-12-25 W38: one walk from a constructor to the read; small methods over shared maps
  strict private
    FPaths: TCallPaths;
    FBases: TDictionary<Int64, Int64>;           { class -> its base class }
    FOverrides: TDictionary<string, Int64>;      { class|method -> the override; SEVERAL for overloads }
    FConstructors: TObjectDictionary<Int64, TList<Int64>>;  { class -> its constructors }
    FCtorNames: TDictionary<Int64, string>;
    FFields, FHidden: TDictionary<string, Boolean>;  { class|field; routine|parameter or local variable }
    FFound: TList<TLintFinding>;
    FSeen: TDictionary<string, Boolean>;
    procedure Load;
    function BaseConstructor(ARoutine: TPathRoutine; const AInherited: TTSNode): TPathRoutine;
    function InheritedCall(ARoutine: TPathRoutine): TTSNode;
    function SetsBehindInherited(ARoutine: TPathRoutine; const AInherited: TTSNode): TFieldSets;
    function IsOwnCall(const ANode: TPathNode; const ACall: TPathCall; const ABody: TTSNode): Boolean;
    procedure FollowCalls(ACaller, ACtor: TPathRoutine; ASets: TFieldSets; ADepth: Integer; const AWay: string);
    function IsReadUnguarded(AOverride: TPathRoutine; const AField: string; out APlace: TTSNode): Boolean;
    procedure ReportReads(AOverride, ACtor: TPathRoutine; ASets: TFieldSets; const AWay: string);
    procedure CheckConstructor(ACtor: TPathRoutine);
  public
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function PairKey(AId: Int64; const AName: string): string;
begin
  Result:= IntToStr(AId) + SEP + AName;
end;

constructor TCtorOrderRun.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FBases:= TDictionary<Int64, Int64>.Create;
  FOverrides:= TDictionary<string, Int64>.Create;
  FConstructors:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FCtorNames:= TDictionary<Int64, string>.Create;
  FFields:= TDictionary<string, Boolean>.Create;
  FHidden:= TDictionary<string, Boolean>.Create;
  FFound:= TList<TLintFinding>.Create;
  FSeen:= TDictionary<string, Boolean>.Create;
end;

destructor TCtorOrderRun.Destroy;
begin
  FSeen.Free;
  FFound.Free;
  FHidden.Free;
  FFields.Free;
  FCtorNames.Free;
  FConstructors.Free;
  FOverrides.Free;
  FBases.Free;
  inherited Destroy;
end;

procedure TCtorOrderRun.Load;
begin
  PathQuery(FPaths.Ctx, SQL_BASES, procedure(ARow: TArray<string>) begin FBases.AddOrSetValue(StrToInt64(ARow[0]), StrToInt64(ARow[1])); end);
  PathQuery(FPaths.Ctx, SQL_FIELDS, procedure(ARow: TArray<string>) begin FFields.AddOrSetValue(PairKey(StrToInt64Def(ARow[0], 0), ARow[1]), True); end);
  PathQuery(FPaths.Ctx, SQL_HIDDEN, procedure(ARow: TArray<string>) begin FHidden.AddOrSetValue(PairKey(StrToInt64Def(ARow[0], 0), ARow[1]), True); end);
  PathQuery(FPaths.Ctx, SQL_METHODS,
    procedure(ARow: TArray<string>)
    var
      LList: TList<Int64>;
    begin
      var LId: Int64:= StrToInt64(ARow[0]);
      var LClass: Int64:= StrToInt64(ARow[1]);
      if ARow[3] = '1' then
      begin
        if not FConstructors.TryGetValue(LClass, LList) then
        begin
          LList:= TList<Int64>.Create;
          FConstructors.Add(LClass, LList);
        end;
        LList.Add(LId);
        FCtorNames.Add(LId, ARow[2]);
        Exit;
      end;
      var LKey: string:= PairKey(LClass, ARow[2]);
      if FOverrides.ContainsKey(LKey) or (ARow[4] <> '1') then FOverrides.AddOrSetValue(LKey, SEVERAL)
      else FOverrides.Add(LKey, LId);
    end);
end;

{ The inherited call that always runs; a null node when there is none or more than one inherited stands in the body. }
function TCtorOrderRun.InheritedCall(ARoutine: TPathRoutine): TTSNode;
begin
  Result:= Default(TTSNode);
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  if LBody.IsNull then Exit;
  var LCalls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LBody, N_INHERITED, LCalls);
    for var LCall: TTSNode in LCalls do
    begin
      { `inherited ReadOnly := True` and `inherited Items.Add` are no constructor calls }
      var LStatement: TTSNode:= LCall.Parent;
      if LStatement.NodeType = V210_CALL then LStatement:= LStatement.Parent;
      if LStatement.NodeType <> V210_STATEMENT then Continue;
      if AlwaysRuns(LCall, LBody) then Exit(LCall);
    end;
  finally
    LCalls.Free;
  end;
end;

{ The constructor that inherited runs: the one the index names, else the only one of that name in the nearest class that has it. }
function TCtorOrderRun.BaseConstructor(ARoutine: TPathRoutine; const AInherited: TTSNode): TPathRoutine;
var
  LCtors: TList<Int64>;
  LClass: Int64;
begin
  Result:= nil;
  var LName: TTSNode:= Default(TTSNode);
  for var I: Integer:= 0 to Integer(AInherited.NamedChildCount) - 1 do
    if AInherited.NamedChild(I).NodeType = V210_IDENT then LName:= AInherited.NamedChild(I);
  var LWanted: string:= FCtorNames[ARoutine.Id];
  if not LName.IsNull then
  begin
    LWanted:= LowerCase(CmpText(FPaths.SourceOf(ARoutine), LName));
    for var LCall: TPathNode in FPaths.NodesOf(ARoutine) do
      if V210Same(LCall.Node, LName) and FPaths.Find(ARoutine.Calls[LCall.Call].TargetId, Result) then
        Exit(if FCtorNames.ContainsKey(Result.Id) then Result else nil);
  end;
  LClass:= ARoutine.OwnerId;
  for var LStep: Integer:= 1 to MAX_CLIMB do
  begin
    if not FBases.TryGetValue(LClass, LClass) or (LClass = 0) then Exit(nil);
    if not FConstructors.TryGetValue(LClass, LCtors) then Continue;
    var LFound: Int64:= 0;
    for var LId: Int64 in LCtors do
      if FCtorNames[LId] = LWanted then LFound:= if LFound = 0 then LId else SEVERAL;
    if LFound = 0 then Continue;
    if not FPaths.Find(LFound, Result) then Result:= nil;
    Exit;
  end;
end;

{ The fields of the class that the constructor sets behind inherited, and only there, to something other than the start value. }
function TCtorOrderRun.SetsBehindInherited(ARoutine: TPathRoutine; const AInherited: TTSNode): TFieldSets;
begin
  Result:= TFieldSets.Create;
  var LSource: TBytes:= FPaths.SourceOf(ARoutine);
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  var LAssigns: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LBody, V210_ASSIGN, LAssigns);
    var LEarly: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var LAssign: TTSNode in LAssigns do
      begin
        var LField: string:= LowerCase(OwnName(LSource, LAssign.ChildByField(V210_F_LHS)));
        if (LField = '') or not FFields.ContainsKey(PairKey(ARoutine.OwnerId, LField)) or FHidden.ContainsKey(PairKey(ARoutine.Id, LField)) then Continue;
        if LAssign.StartByte < AInherited.StartByte then LEarly.AddOrSetValue(LField, True)
        else if not LEarly.ContainsKey(LField) and AlwaysRuns(LAssign, LBody) and
          not MatchText(CmpText(LSource, LAssign.ChildByField(V210_F_RHS)), START_VALUES) then Result.TryAdd(LField, Integer(LAssign.StartPoint.Row) + 1);
      end;
    finally
      LEarly.Free;
    end;
  finally
    LAssigns.Free;
  end;
end;

{ The override looks at the field before it uses it: the author knows that it can be empty. }
function IsTest(const ASource: TBytes; const APlace: TTSNode): Boolean;
begin
  var LUp: TTSNode:= APlace.Parent;
  if LUp.NodeType = V210_UNARY then Exit(True);
  if LUp.NodeType = V210_BINARY then
    Exit(MatchText(CmpText(ASource, LUp.ChildByField(V210_F_LHS)), START_VALUES) or MatchText(CmpText(ASource, LUp.ChildByField(V210_F_RHS)), START_VALUES) or
      not MatchText(CmpText(ASource, LUp.ChildByField(F_OPERATOR)), ARITHMETIC));
  if LUp.NodeType = N_ARGS then Exit(MatchText(CmpText(ASource, V210Leaf(LUp.Parent)), NO_READ));
  Result:= V210Same(LUp.ChildByField(V210_F_CONDITION), APlace);
end;

function TCtorOrderRun.IsReadUnguarded(AOverride: TPathRoutine; const AField: string; out APlace: TTSNode): Boolean;
begin
  APlace:= Default(TTSNode);
  Result:= False;
  var LSource: TBytes:= FPaths.SourceOf(AOverride);
  var LBody: TTSNode:= FPaths.Body(AOverride);
  if LBody.IsNull or FHidden.ContainsKey(PairKey(AOverride.Id, AField)) then Exit;
  var LNames: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LBody, V210_IDENT, LNames);
    for var LName: TTSNode in LNames do
    begin
      var LText: string:= CmpText(LSource, LName);
      if SameText(LText, 'Exit') then Exit;  // an early return: what it asks is not known
      if not SameText(LText, AField) then Continue;
      var LUse: TTSNode:= LName;
      if (LName.Parent.NodeType = V210_DOT) and V210Same(LName.Parent.ChildByField(V210_F_RHS), LName) then
      begin
        LUse:= LName.Parent;
        if OwnName(LSource, LUse) = '' then Continue;  // the member of another object
      end;
      { FItem.Size := 1 writes into a record or needs the object: the type is not asked here }
      var LTop: TTSNode:= LUse;
      while (LTop.Parent.NodeType = V210_DOT) or (LTop.Parent.NodeType = 'exprSubscript') do LTop:= LTop.Parent;
      if (LTop.Parent.NodeType = V210_ASSIGN) and V210Same(LTop.Parent.ChildByField(V210_F_LHS), LTop) then Exit;
      APlace:= LUse;
      Exit(AlwaysRuns(LUse, LBody) and not IsTest(LSource, LUse) and not FPaths.IsDead(AOverride, LUse));
    end;
  finally
    LNames.Free;
  end;
end;

procedure TCtorOrderRun.ReportReads(AOverride, ACtor: TPathRoutine; ASets: TFieldSets; const AWay: string);
var
  LPlace: TTSNode;
begin
  for var LSet: TPair<string, Integer> in ASets do
  begin
    if not IsReadUnguarded(AOverride, LSet.Key, LPlace) or not FSeen.TryAdd(PairKey(AOverride.Id, LSet.Key), True) then Continue;
    var LFinding: TLintFinding:= Default(TLintFinding);
    LFinding.RuleId:= RULE_FIELD_SET_LATER;
    LFinding.Severity:= V210_WARNING;
    LFinding.FilePath:= AOverride.Path;
    LFinding.StartLine:= Integer(LPlace.StartPoint.Row) + 1;
    LFinding.EndLine:= LFinding.StartLine;
    LFinding.StartCol:= Integer(LPlace.StartPoint.Column) + 1;
    LFinding.EndCol:= LFinding.StartCol + Length(LSet.Key);
    LFinding.SymbolName:= AOverride.Name;
    LFinding.Message:= Format(MSG, [AOverride.ShortName, CmpText(FPaths.SourceOf(AOverride), LPlace), ACtor.ShortName, LSet.Value, AWay]);
    FFound.Add(LFinding);
  end;
end;

{ A method of this object that the caller calls each time it runs. A constructor and a property are none. }
function TCtorOrderRun.IsOwnCall(const ANode: TPathNode; const ACall: TPathCall; const ABody: TTSNode): Boolean;
begin
  if ANode.InLambda or ACall.IsProperty or (ACall.TargetId = 0) or FCtorNames.ContainsKey(ACall.TargetId) then Exit(False);
  if (ACall.Receiver <> '') and not SameText(ACall.Receiver, 'Self') then Exit(False);
  Result:= (ANode.Node.Parent.NodeType <> N_INHERITED) and AlwaysRuns(ANode.Node, ABody);
end;

{ The calls ACaller makes on this object each time it runs. ACtor stands for the class of the object that is built. }
procedure TCtorOrderRun.FollowCalls(ACaller, ACtor: TPathRoutine; ASets: TFieldSets; ADepth: Integer; const AWay: string);
var
  LNext: TPathRoutine;
  LOverride: Int64;
begin
  if ADepth > MAX_CALLS then Exit;
  var LBody: TTSNode:= FPaths.Body(ACaller);
  for var LNode: TPathNode in FPaths.NodesOf(ACaller) do
  begin
    var LCall: TPathCall:= ACaller.Calls[LNode.Call];
    if not IsOwnCall(LNode, LCall, LBody) then Continue;
    var LWay: string:= AWay + ' > ' + LCall.Name;
    if FOverrides.TryGetValue(PairKey(ACtor.OwnerId, LowerCase(LCall.Name)), LOverride) then
    begin
      if (LOverride <> SEVERAL) and FPaths.Find(LOverride, LNext) then ReportReads(LNext, ACtor, ASets, LWay);
    end
    else if FPaths.Find(LCall.TargetId, LNext) and (LNext <> ACaller) then FollowCalls(LNext, ACtor, ASets, ADepth + 1, LWay);
  end;
end;

procedure TCtorOrderRun.CheckConstructor(ACtor: TPathRoutine);
begin
  var LInherited: TTSNode:= InheritedCall(ACtor);
  if LInherited.IsNull then Exit;
  var LSets: TFieldSets:= SetsBehindInherited(ACtor, LInherited);
  try
    var LBase: TPathRoutine:= ACtor;
    for var LStep: Integer:= 1 to MAX_CLIMB do
    begin
      if (LSets.Count = 0) or LInherited.IsNull then Break;
      LBase:= BaseConstructor(LBase, LInherited);
      if LBase = nil then Break;
      FollowCalls(LBase, ACtor, LSets, 1, LBase.ShortName);
      LInherited:= InheritedCall(LBase);
    end;
  finally
    LSets.Free;
  end;
end;

function TCtorOrderRun.Run: TArray<TLintFinding>;
begin
  Load;
  for var LRoutine: TPathRoutine in FPaths.Routines do
    if FCtorNames.ContainsKey(LRoutine.Id) then CheckConstructor(LRoutine);
  Result:= FFound.ToArray;
end;

function OverridesThatReadTooEarly(APaths: TCallPaths): TArray<TLintFinding>;
begin
  var LRun: TCtorOrderRun:= TCtorOrderRun.Create(APaths);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
