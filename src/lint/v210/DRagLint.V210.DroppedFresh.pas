unit DRagLint.V210.DroppedFresh;

{ new-object-read-and-dropped (resource-lifetime, warning, CWE-401): a property or function that builds a new object on every call is used as if
  it returned a shared one: Bag.Names.Add(S), GetNames.Count. The object is reached only through that expression, so nobody can
  free it, and what was added to it is lost. The index must prove it: the call resolves to one routine whose ownership fact says the
  result is new, and the result type is a class. Not reported: interfaces, records, descendants of TInterfacedObject, TThread
  (may free itself), a routine that gives the object a second holder (passes it to a call, stores it outside its locals, hands Self
  or a component owner to the constructor), and a use that frees the object or hands it on (the member
  called returns an object or interface: a fluent builder). Needs --db. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;
const
  /// <summary>Rule id: an object created by a getter or function for this one expression and then lost.</summary>
  RULE_DROPPED_FRESH = 'new-object-read-and-dropped';

type
  /// <summary>Checker entry points of the rule; called by TV151Dispatch only.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210DroppedFresh = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Reports every member access on an object created for that one expression.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>The findings; nil when the rule is off or nothing was found.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;
implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the shared node names and helpers of the 2.1 rules
  ;

const
  CATEGORY = 'resource-lifetime';
  OWNER_NEW = 'new';
  ROOT_CLASS = 'TObject';
  SELF_FREEING: array[0..1] of string = ('TInterfacedObject', 'TThread');
  ROOT_COMPONENT = 'TComponent';
  RELEASES: array[0..4] of string = ('free', 'destroy', 'disposeof', 'release', 'start');
  CTOR_PREFIX = 'create';
  NIL_TEXT = 'nil';
  NAME_RESULT = 'result';
  NAME_SELF = 'self';
  NAME_EXIT = 'exit';
  N_INLINE_VAR = 'varAssignDef';
  PLAIN_TYPES: array[0..19] of string = ('', 'integer', 'cardinal', 'int64', 'uint64', 'nativeint', 'nativeuint', 'byte', 'word',
    'smallint', 'shortint', 'boolean', 'char', 'string', 'ansistring', 'double', 'single', 'extended', 'currency', 'tdatetime');

type
  TFreshScan = class
  strict private
    FUnit: TV210Unit;
    FTypes: TExprTypeReader;
    FVerdicts: TDictionary<Int64, Boolean>;
    function KeepsIt(const ARoutine: TSymbol; AIsComponent: Boolean): Boolean;
    function BuildsForCaller(const ARoutine: TSymbol): Boolean;
    function HandsOn(const AMember: TTSNode): Boolean;
  public
    constructor Create(const AUnit: TV210Unit);
    destructor Destroy; override;
    procedure Run(const AOut: TList<TLintFinding>);
  end;

{ True when the routine declares AName in its var section. }
function LocalOf(const AFile: TV210Unit; const ARoutine: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  if AName = '' then Exit;
  var LDecls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ARoutine, 'declVar', LDecls);
    for var LDecl: TTSNode in LDecls do
      for var LPart: TTSNode in V210Children(LDecl) do
        if AFile.Name(LPart) = AName then Exit(True);
  finally
    LDecls.Free;
  end;
end;

constructor TFreshScan.Create(const AUnit: TV210Unit);
begin
  inherited Create;
  FUnit:= AUnit;
  FTypes:= TExprTypeReader.Create(AUnit.Ctx.Store, AUnit.Ctx.LibStore, AUnit.Ctx.FileId, TAstParseCache.Get(AUnit.Ctx.Path).Src);
  FVerdicts:= TDictionary<Int64, Boolean>.Create;
end;

destructor TFreshScan.Destroy;
begin
  FVerdicts.Free;
  FTypes.Free;
  inherited Destroy;
end;

{ True when the routine's body may let something else own the object it returns: the object is an argument of a call or is assigned
  to anything but Result or a local, a constructor takes Self or, for a component, any owner; also when it cannot be read. }
function TFreshScan.KeepsIt(const ARoutine: TSymbol; AIsComponent: Boolean): Boolean;
begin
  var LFile: TV210Unit;
  var LBody: TTSNode:= V210Implementation(FUnit, ARoutine, LFile);
  if LBody.IsNull then Exit(True);
  Result:= False;
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  var LHolders: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    LHolders.Add(NAME_RESULT, True);
    LHolders.AddOrSetValue(LowerCase(ARoutine.Name), True);
    { every plain name that is assigned in the body may hold the object }
    V210Collect(LBody, V210_ASSIGN, LNodes);
    for var LAssign: TTSNode in LNodes do
    begin
      var LLeft: TTSNode:= LAssign.ChildByField(V210_F_LHS);
      var LParts: TArray<TTSNode>:= V210Children(LLeft);
      var LName: string:= if (LLeft.NodeType = N_INLINE_VAR) and (LParts <> nil) then LFile.Name(LParts[0]) else LFile.Name(LLeft);
      if LName <> '' then LHolders.AddOrSetValue(LName, True);
    end;
    for var LAssign: TTSNode in LNodes do
    begin
      var LLeft: TTSNode:= LAssign.ChildByField(V210_F_LHS);
      var LName: string:= LFile.Name(LLeft);
      var LIsLocal: Boolean:= (LLeft.NodeType = N_INLINE_VAR) or (LName = NAME_RESULT) or (LName = LowerCase(ARoutine.Name)) or
        LocalOf(LFile, LBody, LName);
      if (not LIsLocal) and LHolders.ContainsKey(LFile.Name(LAssign.ChildByField(V210_F_RHS))) then Exit(True);
      if (not LIsLocal) and LFile.Low(V210Leaf(LAssign.ChildByField(V210_F_RHS))).StartsWith(CTOR_PREFIX) then Exit(True);
    end;
    LNodes.Clear;
    V210Collect(LBody, V210_CALL, LNodes);
    for var LCall: TTSNode in LNodes do
    begin
      var LIsConstructor: Boolean:= LFile.Low(V210Leaf(LCall)).StartsWith(CTOR_PREFIX);
      for var LArg: TTSNode in V210Args(LCall) do
      begin
        var LName: string:= LFile.Name(LArg);
        if (LName = NAME_SELF) or LHolders.ContainsKey(LName) and (LFile.Low(V210Leaf(LCall)) <> NAME_EXIT) then Exit(True);
        if LIsConstructor and AIsComponent and (LFile.Low(LArg) <> NIL_TEXT) then Exit(True);
      end;
    end;
  finally
    LHolders.Free;
    LNodes.Free;
    LFile.Free;
  end;
end;

function TFreshScan.BuildsForCaller(const ARoutine: TSymbol): Boolean;
begin
  if FVerdicts.TryGetValue(ARoutine.Id, Result) then Exit;
  var LType: string:= V210ReturnType(ARoutine.Signature);
  Result:= (ARoutine.Kind <> skConstructor) and (FUnit.Facts(ARoutine.Id).ReturnsOwner = OWNER_NEW) and
    (FTypes.Descends(LType, ROOT_CLASS) = tdYes) and (FTypes.Descends(LType, SELF_FREEING[0]) = tdNo) and
    (FTypes.Descends(LType, SELF_FREEING[1]) = tdNo);
  Result:= Result and not KeepsIt(ARoutine, FTypes.Descends(LType, ROOT_COMPONENT) <> tdNo);
  FVerdicts.Add(ARoutine.Id, Result);
end;

{ True when the member used on the object frees it or may return it. }
function TFreshScan.HandsOn(const AMember: TTSNode): Boolean;
begin
  if AMember.IsNull or MatchStr(FUnit.Low(AMember), RELEASES) then Exit(True);
  var LSymbol: TSymbol;
  if not FUnit.Target(AMember, LSymbol) then Exit(False);
  Result:= not MatchStr(V210ReturnType(LSymbol.Signature), PLAIN_TYPES);
end;

procedure TFreshScan.Run(const AOut: TList<TLintFinding>);
begin
  var LDots: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FUnit.Root, V210_DOT, LDots);
    for var LDot: TTSNode in LDots do
    begin
      var LSource: TTSNode:= V210Unwrap(LDot.ChildByField(V210_F_LHS));
      var LLeaf: TTSNode:= V210Leaf(LSource);
      var LRoutine: TSymbol;
      if not FUnit.Target(LLeaf, LRoutine) or not BuildsForCaller(LRoutine) then Continue;
      if HandsOn(V210Leaf(LDot.ChildByField(V210_F_RHS))) then Continue;
      AOut.Add(FUnit.Finding(RULE_DROPPED_FRESH, V210_WARNING, Format('%s builds a new %s on every call (%s): this one is reached only here, so ' +
        'it is never freed (CWE-401) and changes made to it are lost. Keep it in a variable and free it, or let %s return one kept object',
        [FUnit.Text(LLeaf), Trim(Copy(LRoutine.Signature, LastDelimiter(':', LRoutine.Signature) + 1, MaxInt)), LRoutine.QualifiedName,
        FUnit.Text(LLeaf)]), LSource));
    end;
  finally
    LDots.Free;
  end;
end;

procedure Scan(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LScan: TFreshScan:= TFreshScan.Create(AUnit);
  try
    LScan.Run(AOut);
  finally
    LScan.Free;
  end;
end;

class procedure TV210DroppedFresh.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DROPPED_FRESH, CATEGORY, V210_WARNING, 'A member of an object that a getter or function has just built for this ' +
    'one expression: Bag.Names.Add(S), where reading Names creates a new list every time. Nobody can free the object (CWE-401) and ' +
    'changes to it are lost. Proven by the ownership facts of the index; needs --db'));
end;

class function TV210DroppedFresh.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or (ACtx.FileId <= 0) then Exit;
  Result:= V210Run(ACtx, RULE_DROPPED_FRESH, [], Scan);
end;

end.
