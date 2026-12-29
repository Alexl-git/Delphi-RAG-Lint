unit DRagLint.Diagnostics.FreedUse;

{ use-after-free, 2.7 RULEFIX27.

  WHY THE RULE WAS SILENT ON THE TEXTBOOK CASE: it walked the direct children of ONE statement list and kept its set of
  freed names per list. In `try .. finally L.Free; end; L.Run;` the Free is an entry of the finally list and the use an
  entry of the list around the try, so no list ever held both. The same for a Free in begin..end, in both branches of an if,
  in a repeat body. FreeAndNil, Destroy and DisposeOf were no frees at all. The set is now the state of a walk over the
  statement structure (Analysis.StructWalk), so it leaves a statement that always runs and is dropped by a branch that may
  not. }

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  ;

/// <summary>Uses of an object after it was freed on the way there.</summary>
/// <param name="AFile">The .pas / .inc file; must exist.</param>
/// <param name="AStore">Project index or nil: tells a var / out parameter, which refills the reference, from a value one.</param>
/// <param name="ALibStore">Library index or nil, asked where AStore is silent.</param>
/// <returns>'use-after-free' findings, at most 200; nil when none or when the file does not parse.</returns>
/// <remarks>
/// A free is X.Free, X.Destroy, X.DisposeOf (with or without brackets) and FreeAndNil(X) of a plain name. A use is X.Member
/// or X[..]. The free must lie on the NORMAL way to the use: before it in the same list, in a finally part, in a begin..end,
/// a with or a repeat body, in every branch that goes on, or under `if Assigned(X)`. One branch only is no finding. An
/// assignment, a var / out argument and an unknown method that takes X whole end it; for a field or a unit variable any
/// further call does too, unless the free stands in the same statement list. After FreeAndNil, X.Free and a use beside a
/// test of X are fine. A second Free is left to double-free, except in the same list, where this rule always named it.
/// </remarks>
function CheckFreedUses(const AFile: string; const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Diagnostics.FlowChecks
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Analysis.StructWalk
  , DRagLint.Analysis.UnitNames
  ;

const
  MAX_FINDINGS = 200;
  RULE_UAF = 'use-after-free';
  MSG_FREED = 'Use of an object after it was freed (dangling reference) -- nil it after Free, or use FreeAndNil';
  MSG_NIL = 'Use of "%s" after FreeAndNil: the reference is nil here, so the access fails';
  FREE_METHODS: array[0..2] of string = ('free', 'destroy', 'disposeof');

type
  TFreed = record
    Name    : string;    { lower case }
    IsNil   : Boolean;   { FreeAndNil: nil, not dangling }
    Site    : Cardinal;  { start byte of the free }
    Depth   : Integer;   { nesting of the statement list the free stands in }
    ListByte: Cardinal;  { start of that list }
  end;

  TFreedSet = TArray<TFreed>;

  TFreedWalk = class(TStructWalk<TFreedSet>)  // dl:ok instability@e08d -- REVIEWED 2026-12-24 RULEFIX27: a private walk of this unit; its base does the tree reading
  strict private
    FFile   : string;
    FStore  : ISymbolStore;
    FNames  : TUnitNames;
    FMode   : TParamModeLookup;
    FFound  : TList<TLintFinding>;
    FLocals : TNameTypes;
    FTold   : TDictionary<string, Boolean>;
    FEntry  : TArray<TTSNode>;   { by depth: the list entry being walked }
    function SameList(const AFreed: TFreed): Boolean;
    function FreeOf(const ANode: TTSNode; out AFreed: TFreed): Boolean;
    function TestsName(const ANode: TTSNode; const AName: string): Boolean;
    function IsObject(const AName: string): Boolean;
    procedure ReportUses(const ANode, ALeaf: TTSNode; const AState: TFreedSet; var ATold: Boolean);
    procedure Tell(const AUse: TTSNode; const AFreed: TFreed);
    procedure DropWritten(const ANode: TTSNode; AWhole: Boolean; var AState: TFreedSet);
    procedure DropByCall(const ACall: TTSNode; const ACallee: string; var AState: TFreedSet);
    procedure DropByArgs(const ACall: TTSNode; const ACallee: string; AWhole: Boolean; var AState: TFreedSet);
  strict protected
    procedure Leaf(const ANode: TTSNode; var AState: TFreedSet); override;
    procedure Assume(const ACond: TTSNode; ATruth: Boolean; var AState: TFreedSet); override;
    function Join(const A, B: TFreedSet): TFreedSet; override;
    function JoinNoElse(const ACond: TTSNode; const AThen, ASkipped: TFreedSet): TFreedSet; override;
    procedure ForgetWrites(const ANode: TTSNode; var AState: TFreedSet); override;
    procedure Reset(var AState: TFreedSet); override;
    procedure EnterEntry(const ANode: TTSNode; ADepth: Integer); override;
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const AStore: ISymbolStore; ANames: TUnitNames;
      const AMode: TParamModeLookup; AFound: TList<TLintFinding>; const ARoutine: TTSNode);
    destructor Destroy; override;
  end;

function IndexOfName(const ASet: TFreedSet; const AName: string): Integer;
begin
  for var I: Integer:= 0 to High(ASet) do
    if SameText(ASet[I].Name, AName) then Exit(I);
  Result:= -1;
end;

{ a new array: a state is shared by the branches and must not be written in place }
function Without(const ASet: TFreedSet; AIndex: Integer): TFreedSet;
begin
  Result:= if AIndex < 0 then ASet else Copy(ASet, 0, AIndex) + Copy(ASet, AIndex + 1, MaxInt);
end;

{ the expression inside a statement wrapper }
function Primary(const ANode: TTSNode): TTSNode;
begin
  Result:= if (ANode.NodeType = 'statement') and (ANode.NamedChildCount > 0) then ANode.NamedChild(0) else ANode;
end;

constructor TFreedWalk.Create(const AFile: string; const ASrc: TBytes; const AStore: ISymbolStore; ANames: TUnitNames;
  const AMode: TParamModeLookup; AFound: TList<TLintFinding>; const ARoutine: TTSNode);
begin
  inherited Create;
  FSrc      := ASrc;
  FNormalWay:= True;
  FFile     := AFile;
  FStore    := AStore;
  FNames    := ANames;
  FMode     := AMode;
  FFound    := AFound;
  FLocals   := TNameTypes.Create;
  FTold     := TDictionary<string, Boolean>.Create;
  ANames.AddLocals(ARoutine, FLocals);
end;

destructor TFreedWalk.Destroy;
begin
  FTold.Free;
  FLocals.Free;
  inherited;
end;

procedure TFreedWalk.EnterEntry(const ANode: TTSNode; ADepth: Integer);
begin
  if ADepth > High(FEntry) then SetLength(FEntry, ADepth + 1);
  FEntry[ADepth]:= ANode;  // dl:ok index-possibly-out-of-range@4ce6 -- REVIEWED 2026-12-24 RULEFIX27: the line above grows FEntry to ADepth
end;

{ The walk is still inside the statement list AFreed was freed in. }
function TFreedWalk.SameList(const AFreed: TFreed): Boolean;
begin
  Result:= (Depth >= AFreed.Depth) and (AFreed.Depth > 0) and (FEntry[AFreed.Depth].Parent.StartByte = AFreed.ListByte);
end;

{ X.Free, X.Free(), X.Destroy, X.DisposeOf, FreeAndNil(X) with a plain name X }
function TFreedWalk.FreeOf(const ANode: TTSNode; out AFreed: TFreed): Boolean;
var
  N     : TTSNode;
  Target: TTSNode;
begin
  Result:= False;
  AFreed:= Default(TFreed);
  Target:= Default(TTSNode);
  N:= Primary(ANode);
  if N.NodeType = 'exprCall' then
  begin
    var Entity: TTSNode:= N.ChildByField('entity');
    var Args: TTSNode:= N.ChildByField('args');
    if Entity.IsNull then Exit;
    if Entity.NodeType = 'exprDot' then N:= Entity
    else
    begin
      if (not SameText(TextOf(Entity), 'FreeAndNil')) or Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
      Target:= Args.NamedChild(0);
      AFreed.IsNil:= True;
    end;
  end;
  if N.NodeType = 'exprDot' then
  begin
    if not MatchText(TextOf(N.ChildByField('rhs')), FREE_METHODS) then Exit;
    Target:= N.ChildByField('lhs');
  end;
  if Target.IsNull or (Target.NodeType <> 'identifier') then Exit;
  AFreed.Name := LowerCase(TextOf(Target));
  AFreed.Site := N.StartByte;
  AFreed.Depth:= Depth;
  { a free that is not itself an entry of the list (a branch of an if) belongs to no list }
  if (Depth > 0) and (FEntry[Depth].StartByte <> ANode.StartByte) then AFreed.Depth:= 0;
  if AFreed.Depth > 0 then AFreed.ListByte:= FEntry[Depth].Parent.StartByte;
  Result:= True;
end;

{ Assigned(X), X = nil or X <> nil somewhere under ANode }
function TFreedWalk.TestsName(const ANode: TTSNode; const AName: string): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if ANode.NodeType = 'exprCall' then
  begin
    var Args: TTSNode:= ANode.ChildByField('args');
    if SameText(TextOf(ANode.ChildByField('entity')), 'Assigned') and (not Args.IsNull) and (Args.NamedChildCount = 1)
      and SameText(TextOf(Args.NamedChild(0)), AName) then Exit(True);
  end
  else if ANode.NodeType = 'exprBinary' then
  begin
    var L: string:= TextOf(ANode.ChildByField('lhs'));
    var R: string:= TextOf(ANode.ChildByField('rhs'));
    if (SameText(L, AName) and SameText(R, 'nil')) or (SameText(R, AName) and SameText(L, 'nil')) then Exit(True);
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if TestsName(ANode.NamedChild(I), AName) then Exit(True);
  Result:= False;
end;

{ False when the declared type of AName is an interface or a record: its Free is a method like any other. }
function TFreedWalk.IsObject(const AName: string): Boolean;
var
  T: string;
begin
  Result:= True;
  if not (FLocals.TryGetValue(AName, T) or FNames.UnitVars.TryGetValue(AName, T)) then Exit;
  if (Length(T) > 1) and (T[1] = 'I') and CharInSet(T[2], ['A'..'Z']) then Exit(False);
  if not Assigned(FStore) or (T = '') then Exit;
  for var Sy: TSymbol in NamedInReach(FStore, FStore.FindFileIdByPath(FFile), T) do
    if Sy.Kind in [skRecord, skInterface] then Exit(False);
end;

procedure TFreedWalk.Tell(const AUse: TTSNode; const AFreed: TFreed);
var
  Key: string;
  F: TLintFinding;
begin
  { one finding per free; in the list of the free itself one per statement, as the rule always did }
  Key:= IntToStr(AFreed.Site);
  if SameList(AFreed) then Key:= Key + ':' + IntToStr(FEntry[AFreed.Depth].StartByte);
  if (FFound.Count >= MAX_FINDINGS) or FTold.ContainsKey(Key) or not IsObject(AFreed.Name) then Exit;
  FTold.Add(Key, True);
  F:= Default(TLintFinding);
  F.RuleId   := RULE_UAF;
  F.Severity := 'warning';
  F.Message  := if AFreed.IsNil then Format(MSG_NIL, [TextOf(AUse)]) else MSG_FREED;
  F.FilePath := FFile;
  F.StartLine:= Integer(AUse.StartPoint.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(FFile, AUse.StartPoint);
  F.EndLine  := F.StartLine;
  F.EndCol   := F.StartCol + 1;
  FFound.Add(F);
end;

procedure TFreedWalk.ReportUses(const ANode, ALeaf: TTSNode; const AState: TFreedSet; var ATold: Boolean);  // dl:ok boolean-flag-parameter@97c2 -- REVIEWED 2026-12-24 RULEFIX27: a result of the walk, not a mode
var
  Target: TTSNode;
begin
  if ATold or ANode.IsNull then Exit;
  Target:= Default(TTSNode);
  if ANode.NodeType = 'exprDot' then Target:= ANode.ChildByField('lhs')
  else if ANode.NodeType = 'exprSubscript' then Target:= ANode.ChildByField('entity');
  if (not Target.IsNull) and (Target.NodeType = 'identifier') then
  begin
    var At: Integer:= IndexOfName(AState, LowerCase(TextOf(Target)));
    if At >= 0 then
    begin
      var Member: string:= TextOf(ANode.ChildByField('rhs'));
      var Harmless: Boolean:= if AState[At].IsNil then MatchText(Member, ['Free', 'DisposeOf']) or TestsName(ALeaf, AState[At].Name)
        else (not SameList(AState[At])) and MatchText(Member, FREE_METHODS);
      if not Harmless then
      begin
        Tell(Target, AState[At]);
        ATold:= True;
        Exit;
      end;
    end;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do ReportUses(ANode.NamedChild(I), ALeaf, AState, ATold);
end;

{ What a call of ACallee may change: the names it assigns when it is a routine of this unit; every field and unit variable
  when the free is not in the same list any more (the call may rebuild it out of sight). }
procedure TFreedWalk.DropByCall(const ACall: TTSNode; const ACallee: string; var AState: TFreedSet);
var
  Ignored: TFreed;  // dl:ok local-only-out-arg@82e6 -- REVIEWED 2026-12-24 RULEFIX27: only whether ACall is a free matters here
begin
  if FreeOf(ACall, Ignored) or SameText(ACallee, 'Assigned') then Exit;
  for var I: Integer:= High(AState) downto 0 do
    if FNames.RoutineWrites(ACallee, AState[I].Name) or not (FLocals.ContainsKey(AState[I].Name) or SameList(AState[I])) then
      AState:= Without(AState, I);
end;

{ An argument that is the whole reference: re-pointed by a var / out parameter; for an unknown parameter only outside the
  list of the free. AWhole: ACall belongs to a statement that may run at any time (a loop), every unknown one counts. }
procedure TFreedWalk.DropByArgs(const ACall: TTSNode; const ACallee: string; AWhole: Boolean; var AState: TFreedSet);  // dl:ok boolean-flag-parameter@72fb -- REVIEWED 2026-12-24 RULEFIX27: one fact about the call, used in one test
var
  Args: TTSNode;
begin
  Args:= ACall.ChildByField('args');
  if Args.IsNull or SameText(ACallee, 'Assigned') then Exit;
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do  // dl:ok multiple-loop-jumps@451a -- REVIEWED 2026-12-24 RULEFIX27: two guards at the top
  begin
    var Arg: TTSNode:= Args.NamedChild(I);
    if (Arg.NodeType = 'exprUnary') and StartsStr('@', TextOf(Arg)) then Arg:= Arg.ChildByField('operand');
    if Arg.IsNull or (Arg.NodeType <> 'identifier') then Continue;
    var At: Integer:= IndexOfName(AState, LowerCase(TextOf(Arg)));
    if At < 0 then Continue;
    var Mode: TParamMode:= if ACall.ChildByField('entity').NodeType = 'identifier' then FMode(ACallee, I) else pmUnknown;
    if (Mode in [pmVar, pmOut]) or ((Mode = pmUnknown) and (AWhole or not SameList(AState[At]))) then AState:= Without(AState, At);
  end;
end;

procedure TFreedWalk.DropWritten(const ANode: TTSNode; AWhole: Boolean; var AState: TFreedSet);
var
  Kind: string;

  procedure DropName(const AName: TTSNode);
  begin
    if (not AName.IsNull) and (AName.NodeType = 'identifier') then AState:= Without(AState, IndexOfName(AState, LowerCase(TextOf(AName))));
  end;

begin
  if ANode.IsNull or (Length(AState) = 0) then Exit;
  Kind:= ANode.NodeType;
  if Kind = 'assignment' then DropName(ANode.ChildByField('lhs'))
  else if (Kind = 'varAssignDef') or (Kind = 'varDef') then
  begin
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do DropName(ANode.NamedChild(I));
    Exit;
  end
  else if Kind = 'foreach' then DropName(ANode.ChildByField('iterator'))
  else if Kind = 'exprCall' then
  begin
    var Callee: string:= TextOf(ANode.ChildByField('entity'));
    Callee:= Callee.Substring(Callee.LastIndexOf('.') + 1);
    DropByCall(ANode, Callee, AState);
    DropByArgs(ANode, Callee, AWhole, AState);
  end
  else if (Kind = 'statement') and (ANode.NamedChildCount > 0) and MatchStr(ANode.NamedChild(0).NodeType, ['identifier', 'exprDot', 'inherited']) then
  begin
    var Called: string:= TextOf(ANode.NamedChild(0));
    DropByCall(ANode, Called.Substring(Called.LastIndexOf('.') + 1), AState);
  end
  else if (Kind = 'identifier') and FNames.RunsCode(TextOf(ANode)) then DropByCall(ANode, TextOf(ANode), AState);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do DropWritten(ANode.NamedChild(I), AWhole, AState);
end;

procedure TFreedWalk.Leaf(const ANode: TTSNode; var AState: TFreedSet);
var
  Freed: TFreed;
  Told: Boolean;
begin
  Told:= False;
  if Length(AState) > 0 then ReportUses(ANode, ANode, AState, Told);
  if FreeOf(ANode, Freed) then
    AState:= Without(AState, IndexOfName(AState, Freed.Name)) + [Freed]
  else
    DropWritten(ANode, False, AState);
end;

procedure TFreedWalk.Assume(const ACond: TTSNode; ATruth: Boolean; var AState: TFreedSet);
begin
  { a test of a nil reference tells the branches apart: nothing to say in either }
  for var I: Integer:= High(AState) downto 0 do
    if AState[I].IsNil and TestsName(ACond, AState[I].Name) then AState:= Without(AState, I);
end;

function TFreedWalk.Join(const A, B: TFreedSet): TFreedSet;
begin
  Result:= nil;
  for var Item: TFreed in A do
  begin
    var At: Integer:= IndexOfName(B, Item.Name);
    if At < 0 then Continue;
    var Both: TFreed:= Item;
    Both.IsNil:= Item.IsNil or B[At].IsNil;
    Result:= Result + [Both];
  end;
end;

{ `if Assigned(X) then X.Free;` -- the other way X is nil, so after it X is unusable on both }
function TFreedWalk.JoinNoElse(const ACond: TTSNode; const AThen, ASkipped: TFreedSet): TFreedSet;
var
  Cond: TTSNode;
begin
  Result:= Join(AThen, ASkipped);
  Cond:= InsideParens(ACond);
  if not ((Cond.NodeType = 'exprCall') or ((Cond.NodeType = 'exprBinary') and (Cond.ChildByField('operator').NodeType = 'kNeq'))) then Exit;
  for var Item: TFreed in AThen do
    if (IndexOfName(Result, Item.Name) < 0) and TestsName(Cond, Item.Name) then Result:= Result + [Item];
end;

procedure TFreedWalk.ForgetWrites(const ANode: TTSNode; var AState: TFreedSet);
begin
  DropWritten(ANode, True, AState);
end;

procedure TFreedWalk.Reset(var AState: TFreedSet);
begin
  AState:= nil;
end;

function CheckFreedUses(const AFile: string; const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  Parsed: TParsedFile;
  Names : TUnitNames;
  Mode  : TParamModeLookup;
  Found : TList<TLintFinding>;

  procedure Run(const ABody, ARoutine: TTSNode);
  begin
    if ABody.IsNull then Exit;
    var State: TFreedSet:= nil;
    var Walk: TFreedWalk:= TFreedWalk.Create(AFile, Parsed.Src, AStore, Names, Mode, Found, ARoutine);
    try
      Walk.Exec(ABody, State);
    finally
      Walk.Free;
    end;
  end;

  procedure Visit(const ANode: TTSNode; AInRoutine: Boolean);  // dl:ok boolean-flag-parameter@2796 -- REVIEWED 2026-12-24 RULEFIX27: where the walk is, not a mode
  begin
    if ANode.IsNull or (Found.Count >= MAX_FINDINGS) then Exit;
    var Inside: Boolean:= AInRoutine;
    if MatchStr(ANode.NodeType, ['defProc', 'lambda']) then
    begin
      Run(ANode.ChildByField('body'), ANode);
      Inside:= True;
    end
    else if (not AInRoutine) and MatchStr(ANode.NodeType, ['block', 'initialization', 'finalization']) then
    begin
      Run(ANode, Default(TTSNode));
      Inside:= True;
    end;
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), Inside);
  end;

begin
  Result:= nil;
  Parsed:= TAstParseCache.Get(AFile);
  if not Assigned(Parsed.Tree) then Exit;
  var Text: string:= TSourcePage.ByteText(Parsed.Src);
  if not (ContainsText(Text, 'Free') or ContainsText(Text, 'Destroy') or ContainsText(Text, 'DisposeOf')) then Exit;
  Mode := MakeParamModeLookup(AStore, ALibStore, if Assigned(AStore) then AStore.FindFileIdByPath(AFile) else 0, Parsed.Src);
  Names:= TUnitNames.Create(Parsed.Tree.RootNode, Parsed.Src);
  Found:= TList<TLintFinding>.Create;
  try
    Visit(Parsed.Tree.RootNode, False);
    Result:= Found.ToArray;
  finally
    Found.Free;
    Names.Free;
    Mode:= nil;   { the lookup's closures hold AStore }
  end;
end;

end.
