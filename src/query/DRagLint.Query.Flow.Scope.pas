unit DRagLint.Query.Flow.Scope;

{ 2.7 -- what `drag-lint flow` has to know about an expression: its class, the class a component name belongs to, and the
  one value a local variable gets. Computed from the project index and the parse tree at query time, without the platform
  library: a type the project does not declare has a name and no class id.

  Names are looked up the way the compiler does: `with` from the inside out, locals and parameters (a nested routine sees
  those of the routines around it), the class and its ancestors, then variables of units. Two global variables of one name
  and different types make the name unknown; nothing is guessed. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  ;

type
  /// <summary>The type of an expression.</summary>
  TFlowType = record
    /// <summary>Bare type name; '' = not known.</summary>
    Name: string;
    /// <summary>Symbol id of the class when the project declares it, else 0.</summary>
    ClassId: Int64;
    /// <summary>Whether anything is known.</summary>
    /// <returns>False for an expression whose type could not be read.</returns>
    function Known: Boolean;
  end;

  /// <summary>A member of a project class.</summary>
  TFlowMember = record
    Id: Int64;
    Kind: string;
    Name: string;
    /// <summary>Declared type, or the return type of a function.</summary>
    TypeName: string;
    /// <summary>The class that declares it.</summary>
    ClassId: Int64;
  end;

  /// <summary>A local variable or a parameter.</summary>
  TFlowLocal = record
    TypeName: string;
    IsParam: Boolean;
    /// <summary>The routine that declares it: the one asked for, or one around it.</summary>
    RoutineId: Int64;
  end;

  /// <summary>One place that writes a field or a unit variable.</summary>
  TFlowWrite = record
    /// <summary>The routine that holds the place; nil when it has no body in the project.</summary>
    Routine: TPathRoutine;
    /// <summary>The assigned expression; null when the place is no assignment.</summary>
    Value: TTSNode;
  end;

  /// <summary>Types and names of one project.</summary>
  /// <remarks>Not thread-safe. Reads the index, never writes it.</remarks>
  TFlowScope = class
  strict private type
    TClassRow = record
      Name: string;
      FileId: Int64;
      Outside: string;          // the first ancestor the project does not declare
      Parents: TArray<Int64>;
    end;
    TGlobal = record
      TypeName: string;
      FileId: Int64;
      IsOfProgram: Boolean;     // no unit sees it
    end;
  strict private
    FPaths: TCallPaths;
    FClasses: TDictionary<Int64, TClassRow>;
    FByName: TObjectDictionary<string, TList<Int64>>;
    FMembers: TObjectDictionary<Int64, TDictionary<string, TFlowMember>>;
    FGlobals: TObjectDictionary<string, TList<TGlobal>>;
    FUnits: TDictionary<string, Boolean>;
    FParents: TDictionary<Int64, Int64>;      // routine -> the symbol around it
    FLocals: TObjectDictionary<Int64, TDictionary<string, TFlowLocal>>;
    FFileIds: TDictionary<string, Int64>;
    procedure LoadClasses;
    procedure LoadGlobals;
    function ParentOf(ARoutineId: Int64): Int64;
    function MembersOf(AClassId: Int64): TDictionary<string, TFlowMember>;
    function LocalsOf(ARoutineId: Int64): TDictionary<string, TFlowLocal>;
    function GlobalType(const AName: string; AFileId: Int64): string;
    function TypeOfName(ARoutine: TPathRoutine; const ANode: TTSNode; const AName: string): TFlowType;
    function TypeOfDot(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowType;
    function TypeOfCall(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowType;
  public
    /// <summary>Reads the classes and unit variables of the project.</summary>
    /// <param name="APaths">The project's calls; must outlive this object.</param>
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    /// <summary>Text of a node with every run of blanks as one space.</summary>
    /// <param name="ARoutine">The routine the node stands in.</param>
    /// <param name="ANode">The node.</param>
    /// <returns>'' for a null node.</returns>
    function Text(ARoutine: TPathRoutine; const ANode: TTSNode): string;
    /// <summary>Index id of the file that holds a routine's body.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <returns>0 when the file is not in the index.</returns>
    function FileIdOf(ARoutine: TPathRoutine): Int64;
    /// <summary>The class a routine belongs to; a nested routine belongs to the class of the method around it.</summary>
    /// <param name="ARoutineId">Symbol id of the routine.</param>
    /// <returns>0 for a plain routine.</returns>
    function ClassOf(ARoutineId: Int64): Int64;
    /// <summary>Name of a project class.</summary>
    /// <param name="AClassId">Symbol id.</param>
    /// <returns>'' for an id that is no class.</returns>
    function ClassName(AClassId: Int64): string; reintroduce;
    /// <summary>A class and its ancestors inside the project.</summary>
    /// <param name="AClassId">Symbol id.</param>
    /// <returns>The class first, then the nearest ancestor; empty for 0.</returns>
    function ChainOf(AClassId: Int64): TArray<Int64>;
    /// <summary>The ancestor at which the chain leaves the project.</summary>
    /// <param name="AClassId">Symbol id.</param>
    /// <returns>E.g. TForm; '' when it is not known.</returns>
    function OutsideOf(AClassId: Int64): string;
    /// <summary>Whether two classes are the same or one descends from the other.</summary>
    /// <param name="AClassId">One class.</param>
    /// <param name="AAncestorId">The other.</param>
    /// <returns>True when AClassId is AAncestorId or a descendant.</returns>
    function DescendsFrom(AClassId, AAncestorId: Int64): Boolean;
    /// <summary>True for the name of a unit of the project or of one that the project uses.</summary>
    /// <param name="AName">Full unit name in any case.</param>
    /// <returns>False for anything else.</returns>
    function IsUnit(const AName: string): Boolean;
    /// <summary>The type with a name, as seen from a file.</summary>
    /// <param name="AName">Type name, a unit in front is allowed.</param>
    /// <param name="AFileId">File in which the name is used; a class declared there wins over a homonym. 0: none.</param>
    /// <returns>ClassId is 0 when the project has no such class, or several and none in that file.</returns>
    function TypeNamed(const AName: string; AFileId: Int64): TFlowType;
    /// <summary>Finds a member in a class or its project ancestors.</summary>
    /// <param name="AClassId">Class to start at.</param>
    /// <param name="AName">Bare name, any case.</param>
    /// <param name="AMember">The nearest declaration.</param>
    /// <returns>False when no class of the chain declares it.</returns>
    function FindMember(AClassId: Int64; const AName: string; out AMember: TFlowMember): Boolean;
    /// <summary>Finds a local variable or parameter.</summary>
    /// <param name="ARoutine">The routine that uses the name.</param>
    /// <param name="AName">Bare name, any case.</param>
    /// <param name="ALocal">The declaration.</param>
    /// <returns>False when the name is no local of this routine or of one around it.</returns>
    function FindLocal(ARoutine: TPathRoutine; const AName: string; out ALocal: TFlowLocal): Boolean;
    /// <summary>The type of an expression.</summary>
    /// <param name="ARoutine">The routine the expression stands in.</param>
    /// <param name="ANode">The expression.</param>
    /// <returns>Not Known when it cannot be read from the project.</returns>
    function TypeOf(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowType;
    /// <summary>The objects of the `with` statements around a node.</summary>
    /// <param name="ARoutine">The routine the node stands in.</param>
    /// <param name="ANode">The node.</param>
    /// <returns>The innermost first; the last of `with A, B` before A.</returns>
    function WithsAround(ARoutine: TPathRoutine; const ANode: TTSNode): TArray<TTSNode>;
    /// <summary>The only value a local variable gets.</summary>
    /// <param name="ARoutine">The routine that declares it.</param>
    /// <param name="AName">Its name.</param>
    /// <param name="AValue">The assigned expression.</param>
    /// <returns>False when it is assigned never or several times.</returns>
    function OnlyValue(ARoutine: TPathRoutine; const AName: string; out AValue: TTSNode): Boolean;
    /// <summary>Every place of the project that writes a field or a unit variable.</summary>
    /// <param name="ARoutine">A routine that uses it.</param>
    /// <param name="AName">The identifier node of its name there.</param>
    /// <returns>nil when the index does not know the name, or nothing writes it.</returns>
    function WritesOf(ARoutine: TPathRoutine; const AName: TTSNode): TArray<TFlowWrite>;
    /// <summary>The class of a unit variable.</summary>
    /// <param name="AName">Bare name, any case: dmData.</param>
    /// <returns>0 when it is no variable of a project class, or several units declare different ones.</returns>
    function GlobalClass(const AName: string): Int64;
    /// <summary>Whether a name is a unit variable of the project.</summary>
    /// <param name="AName">Bare name, any case.</param>
    /// <returns>True when at least one unit declares it.</returns>
    function IsGlobal(const AName: string): Boolean;
    property Paths: TCallPaths read FPaths;
  end;

/// <summary>Whether a name is spelled like a type: TTimer.</summary>
/// <param name="AName">Bare name.</param>
/// <returns>True for a T and a capital letter after it.</returns>
function IsTypeName(const AName: string): Boolean;

/// <summary>The name of a routine without its unit and class.</summary>
/// <param name="ARoutine">The routine.</param>
/// <returns>`Paint` for `uGauge.TGauge.Paint`.</returns>
function BareNameOf(ARoutine: TPathRoutine): string;

implementation

uses
  System.SysUtils
  , DRagLint.V151.CMP.Support
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.Ast
  , DRagLint.V270.Support
  ;

const
  WORD_SELF = 'self';
  WORD_RESULT = 'result';
  WORD_CREATE = 'Create';
  N_WITH = 'with';
  OP_AS = 'kAs';
  F_OPERATOR = 'operator';
  KIND_PARAM = 'param';
  MAX_CHAIN = 64;      { a cycle in a broken index ends here }
  SQL_CLASSES = 'SELECT id, name, file_id FROM symbols WHERE kind = ''class'' ORDER BY id';
  SQL_ANCESTORS = 'SELECT symbol_id, ancestor_name, COALESCE(ancestor_symbol_id, 0) FROM type_ancestors ' +
    'WHERE COALESCE(ancestor_kind, '''') <> ''interface'' ORDER BY symbol_id, ordinal';
  SQL_GLOBALS = 'SELECT v.name, COALESCE(v.signature, ''''), v.file_id, u.kind = ''program'' FROM symbols v JOIN symbols u ON u.id = v.parent_id ' +
    'WHERE v.kind = ''var'' AND u.kind IN (''unit'', ''program'')';
  SQL_WRITES = 'SELECT COALESCE(w.enclosing_symbol_id, 0), w.start_line, w.start_col FROM refs w WHERE w.kind = ''write'' AND w.symbol_id = ' +
    '(SELECT r.symbol_id FROM refs r WHERE r.file_id = %d AND r.start_line = %d AND r.start_col = %d AND r.symbol_id IS NOT NULL LIMIT 1) ORDER BY w.id';
  SQL_UNITS = 'SELECT name FROM symbols WHERE kind = ''unit'' UNION SELECT unit_name FROM unit_uses';
  SQL_FILES = 'SELECT path, id FROM files';
  SQL_MEMBERS = 'SELECT id, kind, name, COALESCE(signature, '''') FROM symbols WHERE parent_id = %d ORDER BY id';
  SQL_LOCALS = 'SELECT name, COALESCE(signature, ''''), kind FROM symbols WHERE parent_id = %d AND kind IN (''param'', ''local_var'')';
  SQL_PARENT = 'SELECT COALESCE(parent_id, 0) FROM symbols WHERE id = %d';

{ The type behind a declaration text: 'TTimer', ': TTimer', '(A: Integer): TTimer', 'TTimer read FT'. }
function DeclaredType(const ASignature: string): string;
begin
  var LText: string:= Trim(ASignature);
  if LText = '' then Exit('');
  if CharInSet(LText[1], ['(', '[', ':']) then LText:= V210ReturnType(LText.Replace(']', ')'));
  if LText = '' then Exit('');
  Result:= TypeLeaf(LText.Split([' ', '=', ';'])[0]);
end;

function TFlowType.Known: Boolean;
begin
  Result:= Name <> '';
end;

function IsTypeName(const AName: string): Boolean;
begin
  Result:= (Length(AName) > 1) and (AName[1] = 'T') and CharInSet(AName[2], ['A'..'Z']);
end;

function BareNameOf(ARoutine: TPathRoutine): string;
begin
  Result:= ARoutine.Name.Substring(ARoutine.Name.LastIndexOf('.') + 1);
end;

constructor TFlowScope.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FClasses:= TDictionary<Int64, TClassRow>.Create;
  FByName:= TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
  FMembers:= TObjectDictionary<Int64, TDictionary<string, TFlowMember>>.Create([doOwnsValues]);
  FGlobals:= TObjectDictionary<string, TList<TGlobal>>.Create([doOwnsValues]);
  FUnits:= TDictionary<string, Boolean>.Create;
  FParents:= TDictionary<Int64, Int64>.Create;
  FLocals:= TObjectDictionary<Int64, TDictionary<string, TFlowLocal>>.Create([doOwnsValues]);
  FFileIds:= TDictionary<string, Int64>.Create;
  LoadClasses;
  LoadGlobals;
end;

destructor TFlowScope.Destroy;
begin
  FFileIds.Free;
  FLocals.Free;
  FParents.Free;
  FUnits.Free;
  FGlobals.Free;
  FMembers.Free;
  FByName.Free;
  FClasses.Free;
  inherited Destroy;
end;

procedure TFlowScope.LoadClasses;
begin
  PathQuery(FPaths.Ctx, SQL_CLASSES,
    procedure(ARow: TArray<string>)
    var
      LRow: TClassRow;
      LList: TList<Int64>;
    begin
      LRow:= Default(TClassRow);
      LRow.Name:= ARow[1];
      LRow.FileId:= StrToInt64(ARow[2]);
      FClasses.Add(StrToInt64(ARow[0]), LRow);
      if not FByName.TryGetValue(LowerCase(LRow.Name), LList) then
      begin
        LList:= TList<Int64>.Create;
        FByName.Add(LowerCase(LRow.Name), LList);
      end;
      LList.Add(StrToInt64(ARow[0]));
    end);
  PathQuery(FPaths.Ctx, SQL_ANCESTORS,
    procedure(ARow: TArray<string>)
    var
      LRow: TClassRow;
    begin
      var LId: Int64:= StrToInt64(ARow[0]);
      var LParent: Int64:= StrToInt64(ARow[2]);
      if not FClasses.TryGetValue(LId, LRow) then Exit;
      if FClasses.ContainsKey(LParent) then LRow.Parents:= LRow.Parents + [LParent]
      else if LRow.Outside = '' then LRow.Outside:= ARow[1];
      FClasses.AddOrSetValue(LId, LRow);
    end);
end;

procedure TFlowScope.LoadGlobals;
begin
  PathQuery(FPaths.Ctx, SQL_GLOBALS,
    procedure(ARow: TArray<string>)
    var
      LGlobal: TGlobal;
      LList: TList<TGlobal>;
    begin
      LGlobal.TypeName:= DeclaredType(ARow[1]);
      LGlobal.FileId:= StrToInt64(ARow[2]);
      LGlobal.IsOfProgram:= ARow[3] = '1';
      if not FGlobals.TryGetValue(LowerCase(ARow[0]), LList) then
      begin
        LList:= TList<TGlobal>.Create;
        FGlobals.Add(LowerCase(ARow[0]), LList);
      end;
      LList.Add(LGlobal);
    end);
  PathQuery(FPaths.Ctx, SQL_UNITS,
    procedure(ARow: TArray<string>)
    begin
      FUnits.AddOrSetValue(LowerCase(ARow[0]), True);
    end);
  PathQuery(FPaths.Ctx, SQL_FILES,
    procedure(ARow: TArray<string>)
    begin
      FFileIds.AddOrSetValue(LowerCase(ARow[0]), StrToInt64(ARow[1]));
    end);
end;

function TFlowScope.Text(ARoutine: TPathRoutine; const ANode: TTSNode): string;
begin
  Result:= string.Join(' ', CmpText(FPaths.SourceOf(ARoutine), ANode).Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
end;

function TFlowScope.FileIdOf(ARoutine: TPathRoutine): Int64;
begin
  if not FFileIds.TryGetValue(LowerCase(ARoutine.Path), Result) then Result:= 0;
end;

function TFlowScope.ParentOf(ARoutineId: Int64): Int64;
var
  LParent: Int64;
begin
  if FParents.TryGetValue(ARoutineId, Result) then Exit;
  LParent:= 0;
  PathQuery(FPaths.Ctx, Format(SQL_PARENT, [ARoutineId]),
    procedure(ARow: TArray<string>)
    begin
      LParent:= StrToInt64(ARow[0]);
    end);
  Result:= LParent;
  FParents.Add(ARoutineId, Result);
end;

function TFlowScope.ClassOf(ARoutineId: Int64): Int64;
begin
  Result:= ARoutineId;
  for var LHop: Integer:= 1 to MAX_CHAIN do
  begin
    Result:= ParentOf(Result);
    if (Result = 0) or FClasses.ContainsKey(Result) then Exit;
  end;
  Result:= 0;
end;

function TFlowScope.ClassName(AClassId: Int64): string;
var
  LRow: TClassRow;
begin
  Result:= if FClasses.TryGetValue(AClassId, LRow) then LRow.Name else '';
end;

function TFlowScope.ChainOf(AClassId: Int64): TArray<Int64>;
var
  LRow: TClassRow;
begin
  Result:= nil;
  var LId: Int64:= AClassId;
  while (Length(Result) < MAX_CHAIN) and FClasses.TryGetValue(LId, LRow) do
  begin
    Result:= Result + [LId];
    if LRow.Parents = nil then Exit;
    LId:= LRow.Parents[0];
  end;
end;

function TFlowScope.OutsideOf(AClassId: Int64): string;
begin
  var LChain: TArray<Int64>:= ChainOf(AClassId);
  Result:= if LChain = nil then '' else FClasses[LChain[High(LChain)]].Outside;  // dl:ok dictionary-get-without-check@1fde -- REVIEWED 2026-12-25 FLOW28: the ids come from this dictionary
end;

function TFlowScope.DescendsFrom(AClassId, AAncestorId: Int64): Boolean;
begin
  Result:= False;
  for var LId: Int64 in ChainOf(AClassId) do
    if LId = AAncestorId then Exit(True);
end;

function TFlowScope.IsUnit(const AName: string): Boolean;
begin
  Result:= FUnits.ContainsKey(LowerCase(AName));
end;

function TFlowScope.TypeNamed(const AName: string; AFileId: Int64): TFlowType;
var
  LList: TList<Int64>;
begin
  Result:= Default(TFlowType);
  Result.Name:= TypeLeaf(AName);
  if (Result.Name = '') or not FByName.TryGetValue(LowerCase(Result.Name), LList) then Exit;
  { a forward declaration and the class itself are two rows of one file: the last one has the members }
  for var LId: Int64 in LList do
    if FClasses[LId].FileId = AFileId then Result.ClassId:= LId;  // dl:ok dictionary-get-without-check@1b1e -- REVIEWED 2026-12-25 FLOW28: the ids come from this dictionary
  if Result.ClassId = 0 then
  begin
    for var LId: Int64 in LList do
      if FClasses[LId].FileId <> FClasses[LList[0]].FileId then Exit;
    Result.ClassId:= LList.Last;
  end;
  Result.Name:= FClasses[Result.ClassId].Name;
end;

function TFlowScope.MembersOf(AClassId: Int64): TDictionary<string, TFlowMember>;
var
  LMap: TDictionary<string, TFlowMember>;
begin
  if FMembers.TryGetValue(AClassId, Result) then Exit;
  LMap:= TDictionary<string, TFlowMember>.Create;
  FMembers.Add(AClassId, LMap);
  PathQuery(FPaths.Ctx, Format(SQL_MEMBERS, [AClassId]),
    procedure(ARow: TArray<string>)
    var
      LMember: TFlowMember;
    begin
      LMember.Id:= StrToInt64(ARow[0]);
      LMember.Kind:= ARow[1];
      LMember.Name:= ARow[2];
      LMember.TypeName:= DeclaredType(ARow[3]);
      LMember.ClassId:= AClassId;
      LMap.TryAdd(LowerCase(LMember.Name), LMember);
    end);
  Result:= LMap;
end;

function TFlowScope.FindMember(AClassId: Int64; const AName: string; out AMember: TFlowMember): Boolean;
begin
  AMember:= Default(TFlowMember);
  for var LId: Int64 in ChainOf(AClassId) do
    if MembersOf(LId).TryGetValue(LowerCase(AName), AMember) then Exit(True);
  Result:= False;
end;

function TFlowScope.LocalsOf(ARoutineId: Int64): TDictionary<string, TFlowLocal>;
var
  LMap: TDictionary<string, TFlowLocal>;
begin
  if FLocals.TryGetValue(ARoutineId, Result) then Exit;
  LMap:= TDictionary<string, TFlowLocal>.Create;
  FLocals.Add(ARoutineId, LMap);
  PathQuery(FPaths.Ctx, Format(SQL_LOCALS, [ARoutineId]),
    procedure(ARow: TArray<string>)
    var
      LLocal: TFlowLocal;
    begin
      LLocal.TypeName:= DeclaredType(ARow[1]);
      LLocal.IsParam:= ARow[2] = KIND_PARAM;
      LLocal.RoutineId:= ARoutineId;
      LMap.AddOrSetValue(LowerCase(ARow[0]), LLocal);
    end);
  Result:= LMap;
end;

function TFlowScope.FindLocal(ARoutine: TPathRoutine; const AName: string; out ALocal: TFlowLocal): Boolean;
begin
  ALocal:= Default(TFlowLocal);
  var LId: Int64:= ARoutine.Id;
  for var LHop: Integer:= 1 to MAX_CHAIN do
  begin
    if (LId = 0) or FClasses.ContainsKey(LId) then Break;
    if LocalsOf(LId).TryGetValue(LowerCase(AName), ALocal) then Exit(True);
    LId:= ParentOf(LId);
  end;
  Result:= False;
end;

function TFlowScope.IsGlobal(const AName: string): Boolean;
begin
  Result:= FGlobals.ContainsKey(LowerCase(AName));
end;

{ The type of a unit variable; the one of the same file wins, else all declarations must agree. }
function TFlowScope.GlobalClass(const AName: string): Int64;
begin
  Result:= TypeNamed(GlobalType(AName, 0), 0).ClassId;
end;

function TFlowScope.GlobalType(const AName: string; AFileId: Int64): string;
var
  LList: TList<TGlobal>;
begin
  Result:= '';
  if not FGlobals.TryGetValue(LowerCase(AName), LList) then Exit;
  for var LGlobal: TGlobal in LList do
    if LGlobal.FileId = AFileId then Exit(LGlobal.TypeName);
  for var LGlobal: TGlobal in LList do
    if not LGlobal.IsOfProgram then
    begin
      if (Result <> '') and not SameText(LGlobal.TypeName, Result) then Exit('');
      Result:= LGlobal.TypeName;
    end;
end;

function TFlowScope.WithsAround(ARoutine: TPathRoutine; const ANode: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  var LNode: TTSNode:= ANode;
  while not (LNode.IsNull or V210Same(LNode, LBody)) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.IsNull then Exit;
    if LUp.NodeType = N_WITH then
    begin
      { V210Children also gives the body, which stands last; B of `with A, B do` sees A }
      var LParts: TArray<TTSNode>:= V210Children(LUp);
      for var I: Integer:= High(LParts) downto 0 do
        if LParts[I].EndByte <= LNode.StartByte then Result:= Result + [LParts[I]];
    end;
    LNode:= LUp;
  end;
end;

function TFlowScope.TypeOfName(ARoutine: TPathRoutine; const ANode: TTSNode; const AName: string): TFlowType;
var
  LMember: TFlowMember;
  LLocal: TFlowLocal;
  LValue: TTSNode;
begin
  Result:= Default(TFlowType);
  var LFile: Int64:= FileIdOf(ARoutine);
  var LSelf: Int64:= ClassOf(ARoutine.Id);
  { a plain routine can have a parameter named Self }
  if SameText(AName, WORD_SELF) and not FindLocal(ARoutine, AName, LLocal) then
  begin
    Result.ClassId:= LSelf;
    Result.Name:= ClassName(LSelf);
    Exit;
  end;
  for var LEntity: TTSNode in WithsAround(ARoutine, ANode) do
  begin
    var LType: TFlowType:= TypeOf(ARoutine, LEntity);
    if FindMember(LType.ClassId, AName, LMember) then Exit(TypeNamed(LMember.TypeName, LFile));
  end;
  if FindLocal(ARoutine, AName, LLocal) then
  begin
    if LLocal.TypeName <> '' then Exit(TypeNamed(LLocal.TypeName, LFile));
    { `var X:= ..` without a type }
    if not LLocal.IsParam and OnlyValue(ARoutine, AName, LValue) and (LValue.StartByte < ANode.StartByte) then
      Result:= TypeOf(ARoutine, LValue);
    Exit;
  end;
  if FindMember(LSelf, AName, LMember) then Exit(TypeNamed(LMember.TypeName, LFile));
  Result:= TypeNamed(GlobalType(AName, LFile), LFile);
end;

function TFlowScope.TypeOfDot(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowType;
var
  LMember: TFlowMember;
begin
  Result:= Default(TFlowType);
  var LFile: Int64:= FileIdOf(ARoutine);
  var LLeft: TTSNode:= ANode.ChildByField(V210_F_LHS);
  var LName: string:= Text(ARoutine, ANode.ChildByField(V210_F_RHS));
  var LOwner: TFlowType:= TypeOf(ARoutine, LLeft);
  if LOwner.Known then
  begin
    if FindMember(LOwner.ClassId, LName, LMember) then Result:= TypeNamed(LMember.TypeName, LFile);
    Exit;
  end;
  var LLeftText: string:= Text(ARoutine, LLeft);
  if IsUnit(LLeftText) then Exit(TypeNamed(GlobalType(LName, LFile), LFile));
  { TfrmA.Create(..) }
  if SameText(LName, WORD_CREATE) then Result:= TypeNamed(LLeftText, LFile);
end;

function TFlowScope.TypeOfCall(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowType;
begin
  Result:= Default(TFlowType);
  var LEntity: TTSNode:= ANode.ChildByField(V210_F_ENTITY);
  var LName: string:= Text(ARoutine, LEntity);
  { a cast: TfrmA(Sender); a class of the project, or a name spelled like a type and declared nowhere as anything else }
  if LEntity.NodeType = V210_IDENT then
  begin
    var LCast: TFlowType:= TypeNamed(LName, FileIdOf(ARoutine));
    if (LCast.ClassId <> 0) or (IsTypeName(LName) and
      (Length(V210Args(ANode)) = 1) and not TypeOfName(ARoutine, LEntity, LName).Known) then Exit(LCast);
  end;
  Result:= TypeOf(ARoutine, LEntity);
end;

function TFlowScope.TypeOf(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowType;
begin
  Result:= Default(TFlowType);
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit;
  var LKind: string:= LNode.NodeType;
  if LKind = V210_IDENT then Result:= TypeOfName(ARoutine, LNode, Text(ARoutine, LNode))
  else if LKind = V210_DOT then Result:= TypeOfDot(ARoutine, LNode)
  else if LKind = V210_CALL then Result:= TypeOfCall(ARoutine, LNode)
  else if LKind = V210_BINARY then
  begin
    var LOperator: TTSNode:= LNode.ChildByField(F_OPERATOR);
    if not LOperator.IsNull and (LOperator.NodeType = OP_AS) then
      Result:= TypeNamed(Text(ARoutine, LNode.ChildByField(V210_F_RHS)), FileIdOf(ARoutine));
  end;
end;

function TFlowScope.WritesOf(ARoutine: TPathRoutine; const AName: TTSNode): TArray<TFlowWrite>;
var
  LWrites: TArray<TFlowWrite>;
begin
  LWrites:= nil;
  PathQuery(FPaths.Ctx, Format(SQL_WRITES, [FileIdOf(ARoutine), Integer(AName.StartPoint.Row) + 1,
    TAstParseCache.CharCol(ARoutine.Path, AName.StartPoint)]),
    procedure(ARow: TArray<string>)
    var
      LWrite: TFlowWrite;
    begin
      LWrite:= Default(TFlowWrite);
      if FPaths.Find(StrToInt64(ARow[0]), LWrite.Routine) then
      begin
        var LNode: TTSNode:= FPaths.NodeAt(LWrite.Routine, StrToInt(ARow[1]), StrToInt(ARow[2]));
        var LUp: TTSNode:= LNode;
        if not LNode.IsNull then LUp:= LNode.Parent;
        { FWnd:= .., Self.FWnd:= .. }
        if not LUp.IsNull and (LUp.NodeType = V210_DOT) and V210Same(LUp.ChildByField(V210_F_RHS), LNode) then
        begin
          LNode:= LUp;
          LUp:= LNode.Parent;
        end;
        if not LUp.IsNull and (LUp.NodeType = V210_ASSIGN) and V210Same(LUp.ChildByField(V210_F_LHS), LNode) then
          LWrite.Value:= LUp.ChildByField(V210_F_RHS);
      end;
      LWrites:= LWrites + [LWrite];
    end);
  Result:= LWrites;
end;

function TFlowScope.OnlyValue(ARoutine: TPathRoutine; const AName: string; out AValue: TTSNode): Boolean;
begin
  AValue:= Default(TTSNode);
  Result:= False;
  if SameText(AName, WORD_RESULT) then Exit;
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    { the whole routine: one nested in it can assign the variable as well }
    V210Collect(FPaths.Body(ARoutine).Parent, V210_ASSIGN, LNodes);
    for var LNode: TTSNode in LNodes do
      if SameText(Text(ARoutine, LNode.ChildByField(V210_F_LHS)), AName) then
      begin
        if Result then Exit(False);
        Result:= True;
        AValue:= LNode.ChildByField(V210_F_RHS);
      end;
  finally
    LNodes.Free;
  end;
end;

end.
