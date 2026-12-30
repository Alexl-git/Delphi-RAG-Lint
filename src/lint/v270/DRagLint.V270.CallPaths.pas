unit DRagLint.V270.CallPaths;

{ 2.7 -- the resolved calls of a project's own units, for rules that follow a path from one routine to another
  (user-input-inside-transaction, ui-handler-reaches-blocking-wait).

  Only what the index PROVED is an edge: a call bound to one project routine with certainty, or to a named library
  routine (refs.external_target). A call the index could not bind has no target here, whatever its name is.
  A target without a body (an interface method, an abstract method) is followed into its one implementation; with two or
  more implementations nobody knows which one runs, so the call leads nowhere.

  The syntax of a routine (which call stands where, and whether it stands in an anonymous method) is read from the
  parse tree on demand. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V151.Api
  , DRagLint.V270.LiveCode
  ;

type
  /// <summary>One call site of a project routine.</summary>
  TPathCall = record
    /// <summary>Position of the called name, 1-based, column in characters.</summary>
    Line: Integer;
    Col: Integer;
    /// <summary>The called name as written, without its receiver.</summary>
    Name: string;
    /// <summary>The receiver as written; empty when there is none.</summary>
    Receiver: string;
    /// <summary>The project routine that runs; 0 = none, a library routine, or not decidable.</summary>
    TargetId: Int64;
    /// <summary>Qualified name of the routine the index bound the call to; empty when it bound none.</summary>
    TargetName: string;
    /// <summary>True for a property: TargetId is the method that reads or writes it.</summary>
    IsProperty: Boolean;
    /// <summary>The call as the reader wrote it: receiver, dot, name.</summary>
    /// <returns>`Conn.Commit`, or the bare name.</returns>
    function Shown: string;
  end;

  /// <summary>A call together with its place in the parse tree.</summary>
  TPathNode = record
    /// <summary>Index into TPathRoutine.Calls.</summary>
    Call: Integer;
    /// <summary>The identifier node of the called name.</summary>
    Node: TTSNode;
    /// <summary>True inside an anonymous method: it may run later, and on another thread.</summary>
    InLambda: Boolean;
  end;

  /// <summary>One routine of the project with a body.</summary>
  /// <remarks>Owned by TCallPaths.</remarks>
  TPathRoutine = class
  strict private
    FId: Int64;
    FName: string;
    FPath: string;
    FLine: Integer;
    FOwnerId: Int64;
    FIsMainBlock: Boolean;
  public
    /// <summary>The calls written in the routine, in source order.</summary>
    Calls: TArray<TPathCall>;  // dl:ok public-field@f2ed -- REVIEWED 2026-12-24 a row that TCallPaths fills
    /// <summary>Creates the row.</summary>
    /// <param name="AId">Symbol id.</param>
    /// <param name="AName">Qualified name.</param>
    /// <param name="APath">File that holds the body.</param>
    /// <param name="ALine">First line of the implementation.</param>
    /// <param name="AOwnerId">Symbol id of the class or unit that declares it.</param>
    constructor Create(AId: Int64; const AName, APath: string; ALine: Integer; AOwnerId: Int64);
    /// <summary>`TForm1.Load`, or the bare name of a plain routine: the qualified name without its unit.</summary>
    /// <returns>The short name for messages.</returns>
    function ShortName: string;
    property Id: Int64 read FId;
    property Name: string read FName;
    property Path: string read FPath;
    property Line: Integer read FLine;
    property OwnerId: Int64 read FOwnerId;
    /// <summary>True for the main block of a program or library; Id is then the symbol of the program.</summary>
    property IsMainBlock: Boolean read FIsMainBlock write FIsMainBlock;
  end;

  /// <summary>Answers whether a call is one a rule looks for.</summary>
  TPathCallTest = reference to function(const ACall: TPathCall): Boolean;

  /// <summary>A question that is answered once.</summary>
  TPathAnswer = (paOpen, paNo, paYes);

  /// <summary>The call graph of the project's own units.</summary>
  /// <remarks>Not thread-safe. Reads the index once, in Create.</remarks>
  TCallPaths = class
  strict private
    FCtx: TV151ProjectCtx;
    FLive: TLiveCode;
    FRoutines: TObjectDictionary<Int64, TPathRoutine>;
    FImplementations: TDictionary<Int64, Int64>;   // a routine without a body -> its one implementation; 0 = several
    FBodies: TObjectDictionary<string, TDictionary<Integer, TTSNode>>;  // file -> first line -> routine node
    FNodes: TDictionary<Int64, TArray<TPathNode>>;
    FCallers: TObjectDictionary<Int64, TList<Int64>>;
    FLight: TDictionary<string, Boolean>;
    FHasLightFiles: TPathAnswer;
    procedure LoadRoutines;
    procedure LoadImplementations;
    procedure LoadCalls(const AFrom, AWhere: string);
    procedure AddLightLocks;
    function HasUnknownName(ARoutine: TPathRoutine): Boolean;
    procedure CollectBodies(const ANode: TTSNode; AMap: TDictionary<Integer, TTSNode>);
  public
    /// <summary>Reads the routines and calls of the files the run lints.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    constructor Create(const ACtx: TV151ProjectCtx);
    destructor Destroy; override;
    /// <summary>Takes the main blocks of programs and libraries in as routines without a name of their own.</summary>
    /// <remarks>Not done by itself: a rule about routines must not see them. A second call changes nothing.</remarks>
    procedure AddMainBlocks;
    /// <summary>The routine with that symbol id.</summary>
    /// <param name="AId">Symbol id; 0 is allowed.</param>
    /// <param name="ARoutine">The routine; owned by this object.</param>
    /// <returns>False for a routine outside the linted files or without a body.</returns>
    function Find(AId: Int64; out ARoutine: TPathRoutine): Boolean;
    /// <summary>The body block of a routine.</summary>
    /// <param name="ARoutine">A routine of this graph.</param>
    /// <returns>A null node when the file changed since it was indexed, or cannot be read.</returns>
    function Body(ARoutine: TPathRoutine): TTSNode;
    /// <summary>The text the body was parsed from.</summary>
    /// <param name="ARoutine">A routine of this graph.</param>
    /// <returns>The bytes the node offsets count in.</returns>
    function SourceOf(ARoutine: TPathRoutine): TBytes;
    /// <summary>The calls of a routine that stand in its body, in source order, without those in code that never runs.</summary>
    /// <param name="ARoutine">A routine of this graph.</param>
    /// <returns>nil when the body cannot be read.</returns>
    function NodesOf(ARoutine: TPathRoutine): TArray<TPathNode>;
    /// <summary>The identifier at a place of a routine's body.</summary>
    /// <param name="ARoutine">A routine of this graph.</param>
    /// <param name="ALine">1-based line in the file.</param>
    /// <param name="ACol">1-based column in characters.</param>
    /// <returns>A null node when no identifier starts there.</returns>
    function NodeAt(ARoutine: TPathRoutine; ALine, ACol: Integer): TTSNode;
    /// <summary>Whether a node stands in code that never runs.</summary>
    /// <param name="ARoutine">A routine of this graph.</param>
    /// <param name="ANode">A node inside its body.</param>
    /// <returns>True when a constant condition or a jump before it excludes it.</returns>
    function IsDead(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
    /// <summary>How many calls away from a wanted call each routine is.</summary>
    /// <param name="AWanted">The calls to look for.</param>
    /// <param name="AMaxDepth">Farthest distance to follow; MaxInt = no limit.</param>
    /// <returns>Routine id to distance: 0 = the routine makes a wanted call itself. The caller frees it.</returns>
    function Distances(const AWanted: TPathCallTest; AMaxDepth: Integer): TDictionary<Int64, Integer>;
    /// <summary>Whether the index knows a file only lightly: a platform library, or indexed with --shallow. It then has the
    /// calls, but not where variables and fields are used, and no call written without brackets inside an expression.</summary>
    /// <param name="APath">The file.</param>
    /// <returns>True also for a file without any use of a name, and for one that is not indexed.</returns>
    function IsLight(const APath: string): Boolean;
    /// <summary>Whether a file is known only lightly for certain: its code has a name of which the index knows no use. A unit
    /// whose only statement is a call looks light as well, but nothing is missing there.</summary>
    /// <returns>False when the index is complete.</returns>
    /// <remarks>Reads the source of light files up to the first such name.</remarks>
    function HasLightFiles: Boolean;
    /// <summary>All routines.</summary>
    /// <returns>The rows sorted by file and line; owned by this object.</returns>
    function Routines: TArray<TPathRoutine>;
    property Ctx: TV151ProjectCtx read FCtx;
    property Live: TLiveCode read FLive;
  end;

/// <summary>Tests a qualified name against `unit.class.method` / `unit.routine` keys without the unit scope.</summary>
/// <param name="AName">Qualified name from the index, e.g. Vcl.Forms.TApplication.ProcessMessages.</param>
/// <param name="AKeys">Lower-case keys, e.g. 'forms.tapplication.processmessages'.</param>
/// <returns>True when the name is a key or ends with a dot and a key.</returns>
function PathNameIs(const AName: string; const AKeys: array of string): Boolean;

/// <summary>The argument nodes of the call whose name node is given.</summary>
/// <param name="AIdent">The identifier node of a TPathNode.</param>
/// <returns>nil for a call without an argument list.</returns>
function PathArgsOf(const AIdent: TTSNode): TArray<TTSNode>;

/// <summary>The condition for the references that stand in a routine itself, for a query with the table refs as r.</summary>
/// <param name="AId">Symbol id of the routine; of the program for its main block.</param>
/// <param name="AIsMainBlock">True for a main block: the index names no routine around its references.</param>
/// <returns>SQL without WHERE. For a main block also those between the routines of the file.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function PathRefsSql(AId: Int64; AIsMainBlock: Boolean): string;

/// <summary>Opens a read-only query over the index.</summary>
/// <param name="ACtx">The project; Store must be a SQLite index.</param>
/// <param name="ASql">One SELECT.</param>
/// <param name="ARow">Called for every row with the field values as strings; NULL gives ''.</param>
procedure PathQuery(const ACtx: TV151ProjectCtx; const ASql: string; const ARow: TProc<TArray<string>>);

implementation

uses
  System.Math
  , System.StrUtils
  , System.Generics.Defaults
  , Data.DB
  , FireDAC.Comp.Client
  , DRagLint.Core.Model
  , DRagLint.Index.CallSites
  , DRagLint.Storage.SQLite
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  DOT = '.';
  COL_FACTOR = 100000;  { line * factor + column: one key per place }
  SEVERAL = 0;
  SQL_ROUTINES =
    'SELECT s.id, s.qualified_name, f.path, s.impl_start_line, COALESCE(s.parent_id, 0) FROM symbols s ' +
    'JOIN files f ON f.id = COALESCE(s.impl_file_id, s.file_id) ' +
    'WHERE s.impl_start_line > 0 AND s.kind IN (''procedure'', ''function'', ''method'', ''constructor'', ''destructor'')';
  SQL_IMPLEMENTATIONS =
    'SELECT d.base_symbol_id, d.impl_symbol_id, d.confidence FROM dispatch_edges d JOIN symbols b ON b.id = d.base_symbol_id ' +
    'JOIN symbols i ON i.id = d.impl_symbol_id WHERE COALESCE(b.impl_start_line, 0) = 0 AND i.impl_start_line > 0';
  SQL_CALLS =
    'SELECT %2:s, r.start_line, r.start_col, r.name_text, COALESCE(r.receiver_text, ''''), ' +
    'COALESCE(ce.target_symbol_id, 0), COALESCE(s.qualified_name, r.external_target, ''''), ' +
    'r.kind <> ''call'' AND COALESCE(r.symbol_id <> ce.target_symbol_id, 0) FROM refs r ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id AND ce.confidence = ''certain'' AND %0:s ' +
    'LEFT JOIN symbols s ON s.id = ce.target_symbol_id ' +
    'WHERE (%1:s OR r.kind = ''member-access'' AND lower(r.name_text) = ''locklist'' ' +   { L := X.LockList; has no call row; an index without the resolver of 2.8 has no mark either }
    'AND NOT EXISTS (SELECT 1 FROM refs c WHERE c.file_id = r.file_id AND c.start_line = r.start_line AND c.start_col = r.start_col AND c.kind = ''call'')) ' +
    'AND %3:s ' +
    'ORDER BY 1, r.start_line, r.start_col';
  CALLS_FROM_ROUTINE = 'r.enclosing_symbol_id';
  CALLS_IN_ROUTINES = 'r.enclosing_symbol_id IS NOT NULL';
  { code of a file outside its routines has no symbol around it }
  CALLS_FROM_PROGRAM = '(SELECT p.id FROM symbols p WHERE p.file_id = r.file_id AND p.kind = ''program'')';
  CALLS_IN_PROGRAMS = 'r.enclosing_symbol_id IS NULL AND r.file_id IN (SELECT p.file_id FROM symbols p WHERE p.kind = ''program'')';
  SQL_PROGRAMS = 'SELECT s.id, s.qualified_name, f.path, s.start_line, s.end_line FROM symbols s ' +
    'JOIN files f ON f.id = s.file_id WHERE s.kind = ''program''';
  CERTAIN = 'certain';
  PROGRAM_NODES: array[0..1] of string = ('program', 'library');
  N_BLOCK = 'block';

function PathNameIs(const AName: string; const AKeys: array of string): Boolean;
begin
  Result:= False;
  var LName: string:= LowerCase(AName);
  for var LKey: string in AKeys do
    if (LName = LKey) or LName.EndsWith(DOT + LKey) then Exit(True);
end;

function PathArgsOf(const AIdent: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LNode: TTSNode:= AIdent;
  var LUp: TTSNode:= LNode.Parent;
  if (not LUp.IsNull) and (LUp.NodeType = V210_DOT) and V210Same(LUp.ChildByField(V210_F_RHS), LNode) then
  begin
    LNode:= LUp;
    LUp:= LNode.Parent;
  end;
  if (not LUp.IsNull) and (LUp.NodeType = V210_CALL) and V210Same(LUp.ChildByField(V210_F_ENTITY), LNode) then
    Result:= V210Args(LUp);
end;

function PathRefsSql(AId: Int64; AIsMainBlock: Boolean): string;
begin
  Result:= Format(if AIsMainBlock then 'r.enclosing_symbol_id IS NULL AND r.file_id = (SELECT file_id FROM symbols WHERE id = %d)'
    else 'r.enclosing_symbol_id = %d', [AId]);
end;

procedure PathQuery(const ACtx: TV151ProjectCtx; const ASql: string; const ARow: TProc<TArray<string>>);
var
  LRow: TArray<string>;
begin
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= (ACtx.Store as TSQLiteSymbolStore).GetConnection;
    LQuery.FetchOptions.Unidirectional:= True;
    LQuery.SQL.Text:= ASql;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      LRow:= nil;
      SetLength(LRow, LQuery.FieldCount);
      for var I: Integer:= 0 to High(LRow) do LRow[I]:= LQuery.Fields[I].AsString;
      ARow(LRow);
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

{ ---------- TPathCall ---------- }

function TPathCall.Shown: string;
begin
  Result:= if Receiver = '' then Name else Receiver + DOT + Name;
end;

{ ---------- TPathRoutine ---------- }

constructor TPathRoutine.Create(AId: Int64; const AName, APath: string; ALine: Integer; AOwnerId: Int64);
begin
  inherited Create;
  FId:= AId;
  FName:= AName;
  FPath:= APath;
  FLine:= ALine;
  FOwnerId:= AOwnerId;
end;

function TPathRoutine.ShortName: string;
begin
  var LUnit: string:= ChangeFileExt(ExtractFileName(FPath), '');
  Result:= if StartsText(LUnit + DOT, FName) then Copy(FName, Length(LUnit) + 2, MaxInt) else FName;
end;

{ ---------- TCallPaths ---------- }

constructor TCallPaths.Create(const ACtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= ACtx;
  FLive:= TLiveCode.Create(ACtx.Store);
  FRoutines:= TObjectDictionary<Int64, TPathRoutine>.Create([doOwnsValues]);
  FImplementations:= TDictionary<Int64, Int64>.Create;
  FBodies:= TObjectDictionary<string, TDictionary<Integer, TTSNode>>.Create([doOwnsValues]);
  FNodes:= TDictionary<Int64, TArray<TPathNode>>.Create;
  FLight:= TDictionary<string, Boolean>.Create;
  FCallers:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  LoadRoutines;
  LoadImplementations;
  LoadCalls(CALLS_FROM_ROUTINE, CALLS_IN_ROUTINES);
  AddLightLocks;
end;

destructor TCallPaths.Destroy;
begin
  FLight.Free;
  FCallers.Free;
  FNodes.Free;
  FBodies.Free;
  FImplementations.Free;
  FRoutines.Free;
  FLive.Free;
  inherited Destroy;
end;

{ The routines whose body stands in one of the linted files. }
procedure TCallPaths.LoadRoutines;
begin
  var LFiles: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LPath: string in FCtx.FilePaths do LFiles.AddOrSetValue(LowerCase(LPath), True);
    PathQuery(FCtx, SQL_ROUTINES,
      procedure(ARow: TArray<string>)
      begin
        if not LFiles.ContainsKey(LowerCase(ARow[2])) then Exit;
        var LId: Int64:= StrToInt64(ARow[0]);
        FRoutines.AddOrSetValue(LId, TPathRoutine.Create(LId, ARow[1], ARow[2], StrToInt(ARow[3]), StrToInt64(ARow[4])));
      end);
  finally
    LFiles.Free;
  end;
end;

{ The main block: the last block that hangs under the program itself. A null node for a program without one. }
function MainBlockOf(const APath: string): TTSNode;
begin
  Result:= Default(TTSNode);
  var LParsed: TParsedFile:= TAstParseCache.Get(APath);
  if LParsed.Tree = nil then Exit;
  var LProgram: TTSNode:= LParsed.Tree.RootNode;
  for var I: Integer:= 0 to Integer(LProgram.NamedChildCount) - 1 do
    if MatchStr(LProgram.NamedChild(I).NodeType, PROGRAM_NODES) then
    begin
      LProgram:= LProgram.NamedChild(I);
      Break;
    end;
  if not MatchStr(LProgram.NodeType, PROGRAM_NODES) then Exit;
  for var I: Integer:= 0 to Integer(LProgram.NamedChildCount) - 1 do
    if LProgram.NamedChild(I).NodeType = N_BLOCK then Result:= LProgram.NamedChild(I);
end;

procedure TCallPaths.AddMainBlocks;
begin
  PathQuery(FCtx, SQL_PROGRAMS,
    procedure(ARow: TArray<string>)
    begin
      var LId: Int64:= StrToInt64(ARow[0]);
      if FRoutines.ContainsKey(LId) then Exit;
      var LBlock: TTSNode:= MainBlockOf(ARow[2]);
      { a program that ends on another line changed since it was indexed: with its first line Body gives no block }
      var LIsThere: Boolean:= (not LBlock.IsNull) and (Integer(LBlock.Parent.EndPoint.Row) + 1 = StrToInt(ARow[4]));
      var LMain: TPathRoutine:= TPathRoutine.Create(LId, ARow[1], ARow[2],
        if LIsThere then Integer(LBlock.StartPoint.Row) + 1 else StrToInt(ARow[3]), 0);
      LMain.IsMainBlock:= True;
      FRoutines.Add(LId, LMain);
    end);
  LoadCalls(CALLS_FROM_PROGRAM, CALLS_IN_PROGRAMS);
end;

procedure TCallPaths.LoadImplementations;
begin
  PathQuery(FCtx, SQL_IMPLEMENTATIONS,
    procedure(ARow: TArray<string>)
    var
      LKnown: Int64;
    begin
      var LBase: Int64:= StrToInt64(ARow[0]);
      var LImpl: Int64:= if ARow[2] = CERTAIN then StrToInt64(ARow[1]) else SEVERAL;
      if FImplementations.TryGetValue(LBase, LKnown) and (LKnown <> LImpl) then LImpl:= SEVERAL;
      FImplementations.AddOrSetValue(LBase, LImpl);
    end);
end;

{ AFrom: the SQL value of the routine a call stands in; AWhere: which references. }
procedure TCallPaths.LoadCalls(const AFrom, AWhere: string);
var
  LRoutine: TPathRoutine;
  LBatch: TList<TPathCall>;
begin
  LRoutine:= nil;
  LBatch:= TList<TPathCall>.Create;
  try
    PathQuery(FCtx, Format(SQL_CALLS, [CallsOnlyEdgeSql('ce', (FCtx.Store as TSQLiteSymbolStore).HasCallEdgeKind),
      CallSiteSql('r', (FCtx.Store as TSQLiteSymbolStore).HasCallEdgeKind), AFrom, AWhere]),
      procedure(ARow: TArray<string>)
      var
        LCall: TPathCall;
        LImpl: Int64;
        LFrom: TList<Int64>;
      begin
        var LId: Int64:= StrToInt64(ARow[0]);
        if (LRoutine = nil) or (LRoutine.Id <> LId) then
        begin
          if LRoutine <> nil then LRoutine.Calls:= LBatch.ToArray;
          LBatch.Clear;
          if not FRoutines.TryGetValue(LId, LRoutine) then LRoutine:= nil;
        end;
        if LRoutine = nil then Exit;
        LCall.Line:= StrToInt(ARow[1]);
        LCall.Col:= StrToInt(ARow[2]);
        LCall.Name:= ARow[3];
        LCall.Receiver:= ARow[4];
        LCall.TargetId:= StrToInt64(ARow[5]);
        LCall.TargetName:= ARow[6];
        LCall.IsProperty:= ARow[7] = '1';
        if FImplementations.TryGetValue(LCall.TargetId, LImpl) then LCall.TargetId:= LImpl;
        if not FRoutines.ContainsKey(LCall.TargetId) then LCall.TargetId:= 0;
        LBatch.Add(LCall);
        if LCall.TargetId = 0 then Exit;
        if not FCallers.TryGetValue(LCall.TargetId, LFrom) then
        begin
          LFrom:= TList<Int64>.Create;
          FCallers.Add(LCall.TargetId, LFrom);
        end;
        if (LFrom.Count = 0) or (LFrom.Last <> LId) then LFrom.Add(LId);
      end);
    if LRoutine <> nil then LRoutine.Calls:= LBatch.ToArray;
  finally
    LBatch.Free;
  end;
end;

{ In a light file `L:= X.LockList;` has no row at all, only the UnlockList after it has one: the call is read from the source. }
procedure TCallPaths.AddLightLocks;
const
  LOCK_LIST = 'LockList';
  UNLOCK_LIST = 'UnlockList';
begin
  var LDots: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    for var LRoutine: TPathRoutine in FRoutines.Values do
    begin
      var LGives: Boolean:= False;
      for var LCall: TPathCall in LRoutine.Calls do LGives:= LGives or SameText(LCall.Name, UNLOCK_LIST);
      if not LGives or not IsLight(LRoutine.Path) then Continue;
      LDots.Clear;
      V210Collect(Body(LRoutine), V210_DOT, LDots);
      for var LDot: TTSNode in LDots do
      begin
        var LName: TTSNode:= LDot.ChildByField(V210_F_RHS);
        if LName.IsNull or not SameText(CmpText(SourceOf(LRoutine), LName), LOCK_LIST) then Continue;
        var LAdded: TPathCall:= Default(TPathCall);
        LAdded.Line:= Integer(LName.StartPoint.Row) + 1;
        LAdded.Col:= TAstParseCache.CharCol(LRoutine.Path, LName.StartPoint);
        LAdded.Name:= LOCK_LIST;
        LAdded.Receiver:= CmpText(SourceOf(LRoutine), LDot.ChildByField(V210_F_LHS));
        var LHasRow: Boolean:= False;
        for var LCall: TPathCall in LRoutine.Calls do LHasRow:= LHasRow or (LCall.Line = LAdded.Line) and (LCall.Col = LAdded.Col);
        if not LHasRow then LRoutine.Calls:= LRoutine.Calls + [LAdded];
      end;
    end;
  finally
    LDots.Free;
  end;
end;

function TCallPaths.IsLight(const APath: string): Boolean;
const
  SQL_USE = 'SELECT 1 FROM refs WHERE file_id = %d AND kind IN (''read'', ''member-access'') LIMIT 1';
var
  LIsLight: Boolean;
begin
  if FLight.TryGetValue(LowerCase(APath), Result) then Exit;
  LIsLight:= True;
  PathQuery(FCtx, Format(SQL_USE, [FCtx.Store.FindFileIdByPath(APath)]),
    procedure(ARow: TArray<string>)
    begin
      LIsLight:= False;
    end);
  FLight.Add(LowerCase(APath), LIsLight);
  Result:= LIsLight;
end;

{ A name in the body for which the index has no row at its place. }
function TCallPaths.HasUnknownName(ARoutine: TPathRoutine): Boolean;
const
  NO_ROW: array[0..5] of string = ('Self', 'Result', 'nil', 'True', 'False', 'Exit');
begin
  Result:= False;
  var LNames: TList<TTSNode>:= TList<TTSNode>.Create;
  var LKnown: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    V210Collect(Body(ARoutine), V210_IDENT, LNames);
    for var LRef: TReference in FCtx.Store.GetReferencesFromFile(FCtx.Store.FindFileIdByPath(ARoutine.Path)) do
      LKnown.AddOrSetValue(Int64(LRef.StartLine) * COL_FACTOR + LRef.StartCol, True);
    for var LName: TTSNode in LNames do
      if not LKnown.ContainsKey((Int64(LName.StartPoint.Row) + 1) * COL_FACTOR + TAstParseCache.CharCol(ARoutine.Path, LName.StartPoint)) and
        not MatchText(CmpText(SourceOf(ARoutine), LName), NO_ROW) then Exit(True);
  finally
    LKnown.Free;
    LNames.Free;
  end;
end;

function TCallPaths.HasLightFiles: Boolean;
begin
  if FHasLightFiles = paOpen then
  begin
    FHasLightFiles:= paNo;
    for var LRoutine: TPathRoutine in Routines do
      if (LRoutine.Calls <> nil) and IsLight(LRoutine.Path) and HasUnknownName(LRoutine) then
      begin
        FHasLightFiles:= paYes;
        Break;
      end;
  end;
  Result:= FHasLightFiles = paYes;
end;

function TCallPaths.Find(AId: Int64; out ARoutine: TPathRoutine): Boolean;
begin
  Result:= FRoutines.TryGetValue(AId, ARoutine);
end;

procedure TCallPaths.CollectBodies(const ANode: TTSNode; AMap: TDictionary<Integer, TTSNode>);
begin
  if ANode.NodeType = V210_ROUTINE then AMap.AddOrSetValue(Integer(ANode.StartPoint.Row) + 1, ANode);
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    CollectBodies(ANode.NamedChild(I), AMap);
end;

function TCallPaths.Body(ARoutine: TPathRoutine): TTSNode;
var
  LMap: TDictionary<Integer, TTSNode>;
begin
  Result:= Default(TTSNode);
  if ARoutine.IsMainBlock then
  begin
    var LBlock: TTSNode:= MainBlockOf(ARoutine.Path);
    if (not LBlock.IsNull) and (Integer(LBlock.StartPoint.Row) + 1 = ARoutine.Line) then Result:= LBlock;
    Exit;
  end;
  if not FBodies.TryGetValue(LowerCase(ARoutine.Path), LMap) then
  begin
    LMap:= TDictionary<Integer, TTSNode>.Create;
    FBodies.Add(LowerCase(ARoutine.Path), LMap);
    var LParsed: TParsedFile:= TAstParseCache.Get(ARoutine.Path);
    if LParsed.Tree <> nil then CollectBodies(LParsed.Tree.RootNode, LMap);
  end;
  if LMap.TryGetValue(ARoutine.Line, Result) then Result:= Result.ChildByField(V210_F_BODY);
end;

function TCallPaths.SourceOf(ARoutine: TPathRoutine): TBytes;  // dl:ok method-could-be-static@9914 -- REVIEWED 2026-12-24 part of the graph's interface, beside Body
begin
  Result:= TAstParseCache.Get(ARoutine.Path).Src;
end;

function TCallPaths.NodesOf(ARoutine: TPathRoutine): TArray<TPathNode>;
var
  LPlaces: TDictionary<Int64, Integer>;
  LOut: TList<TPathNode>;
  LSource: TBytes;
  LIsAscii: Boolean;

  { The calls are sorted by line; those read from the source stand at the end, so they are looked at one by one. }
  function HasCallIn(const ANode: TTSNode): Boolean;
  begin
    var LFirst: Integer:= Integer(ANode.StartPoint.Row) + 1;
    var LLast: Integer:= Integer(ANode.EndPoint.Row) + 1;
    Result:= False;
    for var LCall: TPathCall in ARoutine.Calls do
      if InRange(LCall.Line, LFirst, LLast) then Exit(True);
  end;

  procedure Walk(const ANode: TTSNode; AInLambda: Boolean);
  var
    LCall: Integer;
  begin
    if ANode.NodeType = V210_IDENT then
    begin
      var LKey: Int64:= (Int64(ANode.StartPoint.Row) + 1) * COL_FACTOR +
        (if LIsAscii then Int64(ANode.StartPoint.Column) + 1 else TAstParseCache.CharCol(ARoutine.Path, ANode.StartPoint));
      if not LPlaces.TryGetValue(LKey, LCall) then Exit;
      var LNode: TPathNode;
      LNode.Call:= LCall;
      LNode.Node:= ANode;
      LNode.InLambda:= AInLambda;
      LOut.Add(LNode);
      Exit;
    end;
    if not HasCallIn(ANode) then Exit;
    for var I: Integer:= 0 to TLiveCode.DeadFrom(LSource, ANode) - 1 do
      if not FLive.IsExcluded(ARoutine.Path, LSource, ANode, ANode.NamedChild(I)) then
        Walk(ANode.NamedChild(I), AInLambda or (ANode.NodeType = V210_LAMBDA));
  end;

begin
  if FNodes.TryGetValue(ARoutine.Id, Result) then Exit;
  Result:= nil;
  var LBody: TTSNode:= Body(ARoutine);
  if not LBody.IsNull then
  begin
    LSource:= SourceOf(ARoutine);
    LIsAscii:= TAstParseCache.Get(ARoutine.Path).LineStarts = nil;
    LPlaces:= TDictionary<Int64, Integer>.Create;
    LOut:= TList<TPathNode>.Create;
    try
      for var I: Integer:= 0 to High(ARoutine.Calls) do
        LPlaces.AddOrSetValue(Int64(ARoutine.Calls[I].Line) * COL_FACTOR + ARoutine.Calls[I].Col, I);
      Walk(LBody, False);
      Result:= LOut.ToArray;
    finally
      LOut.Free;
      LPlaces.Free;
    end;
  end;
  FNodes.Add(ARoutine.Id, Result);
end;

function TCallPaths.NodeAt(ARoutine: TPathRoutine; ALine, ACol: Integer): TTSNode;

  function Look(const ANode: TTSNode; out AFound: TTSNode): Boolean;
  begin
    AFound:= ANode;
    if (Integer(ANode.StartPoint.Row) >= ALine) or (Integer(ANode.EndPoint.Row) < ALine - 1) then Exit(False);
    if ANode.NodeType = V210_IDENT then
      Exit((Integer(ANode.StartPoint.Row) = ALine - 1) and (TAstParseCache.CharCol(ARoutine.Path, ANode.StartPoint) = ACol));
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
      if Look(ANode.NamedChild(I), AFound) then Exit(True);
    Result:= False;
  end;

begin
  var LBody: TTSNode:= Body(ARoutine);
  if LBody.IsNull or not Look(LBody, Result) then Result:= Default(TTSNode);
end;

function TCallPaths.IsDead(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LSource: TBytes:= SourceOf(ARoutine);
  var LBody: TTSNode:= Body(ARoutine);
  var LNode: TTSNode:= ANode;
  while not V210Same(LNode, LBody) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.IsNull then Exit;
    var LDead: Integer:= TLiveCode.DeadFrom(LSource, LUp);
    if (LDead < Integer(LUp.NamedChildCount)) and (LUp.NamedChild(LDead).StartByte <= LNode.StartByte) then Exit(True);
    if FLive.IsExcluded(ARoutine.Path, LSource, LUp, LNode) then Exit(True);
    LNode:= LUp;
  end;
end;

function TCallPaths.Distances(const AWanted: TPathCallTest; AMaxDepth: Integer): TDictionary<Int64, Integer>;
var
  LFrom: TList<Int64>;
begin
  Result:= TDictionary<Int64, Integer>.Create;
  var LLevel: TArray<Int64>:= nil;
  for var LRoutine: TPathRoutine in FRoutines.Values do
    for var LCall: TPathCall in LRoutine.Calls do
      if AWanted(LCall) then
      begin
        Result.Add(LRoutine.Id, 0);
        LLevel:= LLevel + [LRoutine.Id];
        Break;
      end;
  for var LDepth: Integer:= 1 to AMaxDepth do
  begin
    var LNext: TArray<Int64>:= nil;
    for var LId: Int64 in LLevel do
      if FCallers.TryGetValue(LId, LFrom) then
        for var LCaller: Int64 in LFrom do
          if Result.TryAdd(LCaller, LDepth) then LNext:= LNext + [LCaller];
    if LNext = nil then Break;
    LLevel:= LNext;
  end;
end;

function TCallPaths.Routines: TArray<TPathRoutine>;
begin
  Result:= FRoutines.Values.ToArray;
  TArray.Sort<TPathRoutine>(Result, TComparer<TPathRoutine>.Construct(
    function(const ALeft, ARight: TPathRoutine): Integer
    begin
      Result:= CompareText(ALeft.Path, ARight.Path);
      if Result = 0 then Result:= ALeft.Line - ARight.Line;
      if Result = 0 then Result:= CompareText(ALeft.Name, ARight.Name);
    end));
end;

end.
