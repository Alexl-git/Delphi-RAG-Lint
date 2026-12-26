unit DRagLint.V290.NewbIo;

{ 2.9 -- which call of a project reads or writes a file, a database or the network, and the ways that lead from one call to it.
  Shared by lock-held-over-io and io-in-frequent-ui-event.

  A call counts only when the index bound it to a named routine of the RTL, FireDAC, the BDE, ADO, Indy or Windows. A plain test
  (FileExists, FileAge), the registry, and a dataset that keeps its rows in memory are no input or output here. Open and Refresh of a
  dataset count when the class of the receiver is known. }

interface

uses
  System.Generics.Collections
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

type
  /// <summary>One call on the way to a file, a database or the network.</summary>
  TIoStep = record
    /// <summary>The routine that holds the call; owned by the call graph.</summary>
    Routine: TPathRoutine;
    /// <summary>The call.</summary>
    Node: TPathNode;
    /// <summary>The row of the call.</summary>
    /// <returns>Name, receiver, line and column.</returns>
    function Call: TPathCall;
  end;

  /// <summary>A way from one call to the call that does the input or output.</summary>
  /// <remarks>The first step is the call that was asked for, the last one reads or writes. Both can be the same.</remarks>
  TIoPath = TArray<TIoStep>;

  /// <summary>Finds the calls of a project that read or write files, databases and the network.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them.</remarks>
  TIoReader = class
  strict private
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FNear: TDictionary<Int64, Integer>;
    FWide: TDictionary<Int64, Integer>;  // as FNear, for LooksLikeIo
    function IsMemoryDataset(ARoutine: TPathRoutine; const ANode: TPathNode): Boolean;
  public
    /// <summary>Counts how many calls each routine is away from input or output.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    /// <summary>Whether a call reads or writes a file, a database or the network itself.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ANode">The call.</param>
    /// <returns>False for a dataset in memory and for a receiver whose class is not known.</returns>
    function IsIo(ARoutine: TPathRoutine; const ANode: TPathNode): Boolean;
    /// <summary>Whether a routine may reach input or output at all.</summary>
    /// <param name="ARoutineId">Symbol id of the routine; 0 is allowed.</param>
    /// <returns>True also for a dataset in memory: a False is the certain answer.</returns>
    function MayReach(ARoutineId: Int64): Boolean;
    /// <summary>Whether the call, or a routine below it, may be input or output by its name alone.</summary>
    /// <param name="ACall">Any call.</param>
    /// <returns>False only when no call on any way looks like input or output.</returns>
    function MayTouch(const ACall: TPathCall): Boolean;
    /// <summary>The ways from one call to input or output, the shortest first.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ANode">The call.</param>
    /// <param name="ADepth">How many routines away to look; 0 = the call itself only.</param>
    /// <returns>One way per place. Calls in an anonymous method or in an except block of a called routine are left out.</returns>
    function WaysFrom(ARoutine: TPathRoutine; const ANode: TPathNode; ADepth: Integer): TArray<TIoPath>;
  end;

/// <summary>Whether a call that changes a file, a database or the other end of a connection.</summary>
/// <param name="ACall">A call IsIo accepted.</param>
/// <returns>False for a call that only reads, and for one that can do both (CallNamedPipe).</returns>
function IsIoWrite(const ACall: TPathCall): Boolean;

/// <summary>What a call works on, for a message.</summary>
/// <param name="ACall">A call IsIo accepted.</param>
/// <returns>`a file`, `the database` or `the network`.</returns>
function IoWord(const ACall: TPathCall): string;

/// <summary>The way as text: the calls with their lines.</summary>
/// <param name="APath">A way of TIoReader.WaysFrom.</param>
/// <returns>E.g. `Preload > LoadAll > Query.Open (Cache.pas:120)`.</returns>
function IoWayText(const APath: TIoPath): string;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

type
  TIoTarget = (itFile, itDatabase, itNetwork);
  { Name: lower case, without the unit scope. }
  TIoVerb = record
    Name: string;
    Target: TIoTarget;
    Writes: Boolean;
  end;

const
  MAX_NEAR = 8;
  NOT_FOUND = -1;
  WORD_TRY = 'try';
  WORD_EXCEPT = 'kExcept';
  TARGET_WORDS: array[TIoTarget] of string = ('a file', 'the database', 'the network');
  { The receiver of these can keep its rows in memory: the class decides. }
  DATASET_VERBS: array[0..1] of string = ('db.tdataset.open', 'db.tdataset.refresh');
  DATABASE_CLASSES: array[0..3] of string = ('Query', 'Table', 'StoredProc', 'ADODataSet');
  MEMORY_CLASSES: array[0..4] of string = ('Mem', 'Client', 'Virtual', 'Cache', 'Dummy');
  { a table without rows in memory reads or writes the database here }
  ROW_VERBS: array[0..17] of string = ('First', 'Last', 'Next', 'Prior', 'MoveBy', 'FindKey', 'FindNearest', 'GotoKey', 'GotoNearest', 'SetRange',
    'ApplyRange', 'Locate', 'Lookup', 'Append', 'Insert', 'Edit', 'Post', 'Delete');
  ROW_CLASSES: array[0..2] of string = ('.TDataSet.', '.TTable.', '.TFDTable.');
  UNBOUND_STARTS: array[0..8] of string = ('Load', 'Save', 'Read', 'Write', 'Open', 'Send', 'Exec', 'Fetch', 'Query');

  VERBS: array[0..69] of TIoVerb = (
    (Name: 'classes.tfilestream.create'; Target: itFile; Writes: False),
    (Name: 'sysutils.fileopen'; Target: itFile; Writes: False),
    (Name: 'sysutils.filecreate'; Target: itFile; Writes: True),
    (Name: 'sysutils.deletefile'; Target: itFile; Writes: True),
    (Name: 'sysutils.renamefile'; Target: itFile; Writes: True),
    (Name: 'sysutils.findfirst'; Target: itFile; Writes: False),
    (Name: 'windows.createfile'; Target: itFile; Writes: False),
    (Name: 'windows.copyfile'; Target: itFile; Writes: True),
    (Name: 'windows.copyfileex'; Target: itFile; Writes: True),
    (Name: 'windows.movefile'; Target: itFile; Writes: True),
    (Name: 'windows.movefileex'; Target: itFile; Writes: True),
    (Name: 'windows.deletefile'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.readalltext'; Target: itFile; Writes: False),
    (Name: 'ioutils.tfile.readalllines'; Target: itFile; Writes: False),
    (Name: 'ioutils.tfile.readallbytes'; Target: itFile; Writes: False),
    (Name: 'ioutils.tfile.writealltext'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.writealllines'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.writeallbytes'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.appendalltext'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.appendtext'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.create'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.createtext'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.open'; Target: itFile; Writes: False),
    (Name: 'ioutils.tfile.openread'; Target: itFile; Writes: False),
    (Name: 'ioutils.tfile.opentext'; Target: itFile; Writes: False),
    (Name: 'ioutils.tfile.openwrite'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.copy'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.move'; Target: itFile; Writes: True),
    (Name: 'ioutils.tfile.delete'; Target: itFile; Writes: True),
    (Name: 'ioutils.tdirectory.getfiles'; Target: itFile; Writes: False),
    (Name: 'ioutils.tdirectory.getdirectories'; Target: itFile; Writes: False),
    (Name: 'ioutils.tdirectory.getfilesystementries'; Target: itFile; Writes: False),
    (Name: 'ioutils.tdirectory.copy'; Target: itFile; Writes: True),
    (Name: 'ioutils.tdirectory.move'; Target: itFile; Writes: True),
    (Name: 'ioutils.tdirectory.delete'; Target: itFile; Writes: True),
    (Name: 'classes.tstrings.loadfromfile'; Target: itFile; Writes: False),
    (Name: 'classes.tstrings.savetofile'; Target: itFile; Writes: True),
    (Name: 'classes.tmemorystream.loadfromfile'; Target: itFile; Writes: False),
    (Name: 'classes.tcustommemorystream.savetofile'; Target: itFile; Writes: True),
    (Name: 'graphics.tgraphic.loadfromfile'; Target: itFile; Writes: False),
    (Name: 'graphics.tgraphic.savetofile'; Target: itFile; Writes: True),
    (Name: 'graphics.tpicture.loadfromfile'; Target: itFile; Writes: False),
    (Name: 'graphics.tpicture.savetofile'; Target: itFile; Writes: True),
    (Name: 'dbclient.tcustomclientdataset.loadfromfile'; Target: itFile; Writes: False),
    (Name: 'dbclient.tcustomclientdataset.savetofile'; Target: itFile; Writes: True),
    (Name: 'inifiles.tmeminifile.updatefile'; Target: itFile; Writes: True),
    (Name: 'inifiles.tcustominifile.updatefile'; Target: itFile; Writes: True),
    (Name: 'zip.tzipfile.open'; Target: itFile; Writes: False),
    (Name: 'db.tdataset.open'; Target: itDatabase; Writes: False),
    (Name: 'db.tdataset.refresh'; Target: itDatabase; Writes: False),
    (Name: 'client.tfdrdbmsdataset.open'; Target: itDatabase; Writes: False),
    (Name: 'client.tfdcustomquery.execsql'; Target: itDatabase; Writes: True),
    (Name: 'client.tfdcustomstoredproc.execproc'; Target: itDatabase; Writes: True),
    (Name: 'client.tfdcustomcommand.execute'; Target: itDatabase; Writes: True),
    (Name: 'client.tfdcustomcommand.open'; Target: itDatabase; Writes: False),
    (Name: 'client.tfdcustomconnection.open'; Target: itDatabase; Writes: False),
    (Name: 'client.tfdcustomconnection.execsql'; Target: itDatabase; Writes: True),
    (Name: 'client.tfdcustomconnection.execsqlscalar'; Target: itDatabase; Writes: False),
    (Name: 'client.tfdcustomconnection.commit'; Target: itDatabase; Writes: True),
    (Name: 'dbtables.tquery.execsql'; Target: itDatabase; Writes: True),
    (Name: 'dbtables.tstoredproc.execproc'; Target: itDatabase; Writes: True),
    (Name: 'adodb.tadoquery.execsql'; Target: itDatabase; Writes: True),
    (Name: 'sqlexpr.tsqlquery.execsql'; Target: itDatabase; Writes: True),
    (Name: 'windows.callnamedpipe'; Target: itNetwork; Writes: False),
    (Name: 'windows.transactnamedpipe'; Target: itNetwork; Writes: False),
    (Name: 'idhttp.tidcustomhttp.get'; Target: itNetwork; Writes: False),
    (Name: 'idhttp.tidcustomhttp.post'; Target: itNetwork; Writes: True),
    (Name: 'httpclient.thttpclient.get'; Target: itNetwork; Writes: False),
    (Name: 'httpclient.thttpclient.post'; Target: itNetwork; Writes: True),
    (Name: 'client.tcustomrestrequest.execute'; Target: itNetwork; Writes: False));

function TIoStep.Call: TPathCall;
begin
  Result:= Routine.Calls[Node.Call];
end;

function VerbOf(const ACall: TPathCall): Integer;
begin
  Result:= NOT_FOUND;
  if ACall.TargetName = '' then Exit;
  for var I: Integer:= 0 to High(VERBS) do
    if VERBS[I].Name.EndsWith('.' + LowerCase(ACall.Name)) and PathNameIs(ACall.TargetName, [VERBS[I].Name]) then Exit(I);
end;

function IsListed(const ACall: TPathCall): Boolean;
begin
  Result:= VerbOf(ACall) <> NOT_FOUND;
end;

function IsIoWrite(const ACall: TPathCall): Boolean;
begin
  var LVerb: Integer:= VerbOf(ACall);
  Result:= (LVerb <> NOT_FOUND) and VERBS[LVerb].Writes;
end;

function IoWord(const ACall: TPathCall): string;
begin
  var LVerb: Integer:= VerbOf(ACall);
  Result:= if LVerb = NOT_FOUND then '' else TARGET_WORDS[VERBS[LVerb].Target];
end;

{ By its name alone: a routine of the list, a method of TDataSet or TTable that moves, searches or writes, and a call the index could not bind
  whose name says so or starts like Load, Save, Read, Write, Open, Send or Exec. }
function LooksLikeIo(const ACall: TPathCall): Boolean;
begin
  if IsListed(ACall) then Exit(True);
  Result:= False;
  if MatchText(ACall.Name, ROW_VERBS) then
  begin
    if ACall.TargetName = '' then Exit(True);
    for var LClass: string in ROW_CLASSES do
      if ContainsText(ACall.TargetName, LClass) then Exit(True);
  end;
  if ACall.TargetName <> '' then Exit;
  for var LStart: string in UNBOUND_STARTS do
    if StartsText(LStart, ACall.Name) then Exit(True);
end;

function IoWayText(const APath: TIoPath): string;
begin
  var LNames: TArray<string>:= nil;
  for var LStep: TIoStep in APath do LNames:= LNames + [LStep.Call.Shown];
  var LLast: TIoStep:= APath[High(APath)];
  Result:= Format('%s (%s:%d)', [string.Join(' > ', LNames), ExtractFileName(LLast.Routine.Path), LLast.Call.Line]);
end;

{ ---------- TIoReader ---------- }

constructor TIoReader.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FNear:= FPaths.Distances(IsListed, MAX_NEAR);
  FWide:= FPaths.Distances(LooksLikeIo, MAX_NEAR);
end;

destructor TIoReader.Destroy;
begin
  FWide.Free;
  FNear.Free;
  inherited Destroy;
end;

function TIoReader.MayReach(ARoutineId: Int64): Boolean;
begin
  Result:= FNear.ContainsKey(ARoutineId);
end;

function TIoReader.MayTouch(const ACall: TPathCall): Boolean;
begin
  Result:= LooksLikeIo(ACall) or FWide.ContainsKey(ACall.TargetId);
end;

{ Open or Refresh of a dataset whose rows are not proved to come from a database. }
function TIoReader.IsMemoryDataset(ARoutine: TPathRoutine; const ANode: TPathNode): Boolean;
begin
  if not PathNameIs(ARoutine.Calls[ANode.Call].TargetName, DATASET_VERBS) then Exit(False);
  Result:= True;
  var LUp: TTSNode:= ANode.Node.Parent;
  if LUp.IsNull or (LUp.NodeType <> V210_DOT) then Exit;
  var LType: TFlowType:= FScope.TypeOf(ARoutine, LUp.ChildByField(V210_F_LHS));
  var LClass: string:= LType.Name + ' ' + (if LType.ClassId = 0 then '' else FScope.OutsideOf(LType.ClassId));
  for var LWord: string in MEMORY_CLASSES do
    if ContainsText(LClass, LWord) then Exit;
  for var LWord: string in DATABASE_CLASSES do
    if ContainsText(LClass, LWord) then Exit(False);
end;

function TIoReader.IsIo(ARoutine: TPathRoutine; const ANode: TPathNode): Boolean;
begin
  Result:= IsListed(ARoutine.Calls[ANode.Call]) and not IsMemoryDataset(ARoutine, ANode);
end;

{ The node stands in the except block of a try statement: it runs only after an error. }
function StandsInHandler(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= ANode.Parent;
  while not LNode.IsNull do
  begin
    if LNode.NodeType = WORD_TRY then
      for var I: Integer:= 0 to Integer(LNode.NamedChildCount) - 1 do
        if (LNode.NamedChild(I).NodeType = WORD_EXCEPT) and (LNode.NamedChild(I).StartByte < ANode.StartByte) then Exit(True);
    LNode:= LNode.Parent;
  end;
  Result:= False;
end;

function TIoReader.WaysFrom(ARoutine: TPathRoutine; const ANode: TPathNode; ADepth: Integer): TArray<TIoPath>;
var
  LStep: TIoStep;
  LTarget: TPathRoutine;
  LNear: Integer;
  LFirst: TIoPath;
begin
  Result:= nil;
  if StandsInHandler(ANode.Node) then Exit;
  LStep.Routine:= ARoutine;
  LStep.Node:= ANode;
  LFirst:= [LStep];
  if IsIo(ARoutine, ANode) then Exit(TArray<TIoPath>.Create(LFirst));
  var LFound: TList<TIoPath>:= TList<TIoPath>.Create;
  var LNext: TList<TIoPath>:= TList<TIoPath>.Create;
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    LSeen.Add(ARoutine.Id, True);
    LNext.Add(LFirst);
    for var LDepth: Integer:= 1 to ADepth do
    begin
      var LLevel: TArray<TIoPath>:= LNext.ToArray;
      LNext.Clear;
      for var LPath: TIoPath in LLevel do
      begin
        if not FPaths.Find(LPath[High(LPath)].Call.TargetId, LTarget) or not FNear.TryGetValue(LTarget.Id, LNear) then Continue;
        if (LDepth + LNear > ADepth) or not LSeen.TryAdd(LTarget.Id, True) then Continue;
        for var LNode: TPathNode in FPaths.NodesOf(LTarget) do
        begin
          if LNode.InLambda or StandsInHandler(LNode.Node) then Continue;
          LStep.Routine:= LTarget;
          LStep.Node:= LNode;
          if IsIo(LTarget, LNode) then LFound.Add(LPath + [LStep])
          else if MayReach(LStep.Call.TargetId) then LNext.Add(LPath + [LStep]);
        end;
      end;
    end;
    Result:= LFound.ToArray;
  finally
    LNext.Free;
    LFound.Free;
    LSeen.Free;
  end;
end;

end.
