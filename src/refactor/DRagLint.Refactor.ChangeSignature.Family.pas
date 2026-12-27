unit DRagLint.Refactor.ChangeSignature.Family;

// ---------------------------------------------------------------------------
// change-signature, third slice (2.1 wave, refactoring track R06): the dispatch FAMILY of a routine and the uses
// closure of a file. Read-only; the planner (DRagLint.Refactor.ChangeSignature) turns a family into one plan.
//
// A family is the connected component of the target in dispatch_edges (interface method <-> implementing method,
// virtual base <-> override, both directions, transitively). A family can only change as a whole, so anything that
// would let a member exist where the index cannot see it is a verdict here, never a guess: an ambiguous edge, an
// override whose base is not in the index, an implementor that answers through a method the index does not hold
// (get_implementors' unanswered rows), a delegated (`implements`) answer, a library implementor, members that carry
// different names (a method resolution clause) or different parameter counts.
// ---------------------------------------------------------------------------

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  DRagLint.Core.Interfaces;

type
  /// <summary>One routine of a change-signature family, as the index holds it.</summary>
  /// <remarks>Paths are full paths; ImplPath = Path and ImplLine = 0 when the routine has no implementation (an
  /// interface method, an abstract method).</remarks>
  TCsMember = record
    /// <summary>symbols.id.</summary>
    Id: Int64;
    /// <summary>The qualified name.</summary>
    QName: string;
    /// <summary>The bare name.</summary>
    Name: string;
    /// <summary>The declaring type's symbols.id; 0 for a unit-level routine.</summary>
    ParentId: Int64;
    /// <summary>The declaring type's kind: 'class', 'interface', ...; '' for a unit-level routine.</summary>
    ParentKind: string;
    /// <summary>The declaring type's heritage list as written; '' when none.</summary>
    ParentHeritage: string;
    /// <summary>The routine's directives as indexed (virtual, override, message, external, ...).</summary>
    Directives: string;
    /// <summary>symbols.is_virtual.</summary>
    IsVirtual: Boolean;
    /// <summary>The file of the declaration.</summary>
    Path: string;
    /// <summary>files.id of the declaration.</summary>
    FileId: Int64;
    /// <summary>1-based line of the declaration.</summary>
    Line: Integer;
    /// <summary>The file of the implementation header.</summary>
    ImplPath: string;
    /// <summary>1-based line of the implementation header; 0 = none.</summary>
    ImplLine: Integer;
    /// <summary>1-based last line of the implementation; 0 = none.</summary>
    ImplEnd: Integer;
    /// <summary>The number of parameters the index holds.</summary>
    ParamCount: Integer;
  end;

  /// <summary>Whether a family can change as one plan.</summary>
  /// <remarks>cfvOk: yes. cfvAmbiguous: a dispatch edge is not certain, or get_implementors names an answering method
  /// the edges do not link. cfvOutside: a member may exist where the index cannot see it. cfvMismatch: the members
  /// cannot take one positional change (other names, other parameter counts, a delegated answer, too many).</remarks>
  TCsFamilyVerdict = (cfvOk, cfvAmbiguous, cfvOutside, cfvMismatch);

  /// <summary>The family of one routine.</summary>
  /// <remarks>Members[0] is the target; the rest follow in qualified-name order. Reason is '' when Verdict = cfvOk and
  /// otherwise names the blocker with a file name and line.</remarks>
  TCsFamily = record
    /// <summary>The target first, then every other member.</summary>
    Members: TArray<TCsMember>;
    /// <summary>True when a code outside the index could add a member: an interface member, a virtual, dynamic,
    /// abstract or override member, or more than one member.</summary>
    Dispatched: Boolean;
    /// <summary>cfvOk = the family may be planned.</summary>
    Verdict: TCsFamilyVerdict;
    /// <summary>Why not; '' when cfvOk.</summary>
    Reason: string;
    /// <summary>Is pId a member?</summary>
    /// <param name="pId">A symbols.id.</param>
    /// <returns>True when a member carries that id.</returns>
    function Contains(pId: Int64): Boolean;
  end;

  /// <summary>The uses closure of the files of one index, and which unresolved units a library store declares.</summary>
  /// <remarks>Reads unit_uses once (every section, include files counted at their unit). A unit the index does not
  /// resolve is KNOWN when the library store declares a unit of that name (bare, or under one of the default unit scope
  /// names); a library unit cannot use a project unit, so it ends a closure walk. Without a library store no
  /// unresolved unit is known. Not thread-safe; one planning run owns it.</remarks>
  TCsUnitClosure = class
  strict private
    FConn: TFDConnection;
    FLibConn: TFDConnection;
    FEdges: TObjectDictionary<Int64, TList<Int64>>;
    FUnknown: TDictionary<Int64, string>;
    FLibUnits: TDictionary<string, Boolean>;
    FProjectGap: string;
    FAnyGap: string;
    procedure Load;
  public
    /// <summary>Reads the uses rows of pStore.</summary>
    /// <param name="pStore">The project index (a SQLite store).</param>
    /// <param name="pLibrary">The platform library index; nil = no unresolved unit is known.</param>
    constructor Create(const pStore, pLibrary: ISymbolStore);
    /// <summary>Frees the cached rows.</summary>
    destructor Destroy; override;
    /// <summary>Does the library store declare a unit of this name?</summary>
    /// <param name="pName">A unit name as a uses clause writes it.</param>
    /// <returns>False when no library store was given.</returns>
    function IsLibraryUnit(const pName: string): Boolean;
    /// <summary>Can code in file pFrom see a declaration of one of the files pTargets?</summary>
    /// <param name="pFrom">files.id of the referencing file.</param>
    /// <param name="pTargets">files.id of the declaring files.</param>
    /// <param name="pWhy">When True: why (the reaching path's end, or the unknown unit that stops the proof).</param>
    /// <returns>False only when the transitive uses closure of pFrom is wholly known (every unresolved unit is a
    /// library unit) and holds none of pTargets. Always True without a library store.</returns>
    function MayReach(pFrom: Int64; const pTargets: TArray<Int64>; out pWhy: string): Boolean;
    /// <summary>The first unresolved uses entry a member outside the index could hide behind.</summary>
    /// <returns>'' when none; else 'unit (file:line)'. Counted: an entry with an `in` path (a project member the index
    /// lacks), and with a library store every unresolved entry that is no library unit.</returns>
    function FirstGap: string;
  end;

/// <summary>Gives a query parameter its value; a text keeps its letters outside ASCII.</summary>
/// <param name="pParam">The parameter.</param>
/// <param name="pValue">The value.</param>
/// <remarks>TFDParam.Value and AsString pass a text in the ANSI code page of the machine: a name with other letters is never found.</remarks>
procedure BindParam(const pParam: TFDParam; const pValue: Variant);

/// <summary>Opens a read query on an index connection.</summary>
/// <param name="pConn">The connection.</param>
/// <param name="pSql">One SELECT; its parameters are named :a, :b, ... in the order of pArgs.</param>
/// <param name="pArgs">The parameter values.</param>
/// <returns>The open query; the caller frees it.</returns>
/// <exception cref="Exception">Whatever FireDAC raises on prepare / open; the query is freed first.</exception>
function OpenCsQuery(const pConn: TFDConnection; const pSql: string; const pArgs: array of Variant): TFDQuery;

/// <summary>Gathers the dispatch family of a routine and judges whether it can change as one plan.</summary>
/// <param name="pStore">The project index (a SQLite store).</param>
/// <param name="pLibrary">The platform library index, for get_implementors' library count; may be nil.</param>
/// <param name="pTargetId">The target routine's symbols.id.</param>
/// <returns>The family with its verdict.</returns>
/// <remarks>Uses dispatch_edges for the component and BuildImplementorsReport (get_implementors) for every interface
/// member, so an implementor the edges miss is a refusal, not a silent gap. Read-only.</remarks>
function GatherCsFamily(const pStore, pLibrary: ISymbolStore; pTargetId: Int64): TCsFamily;

implementation

uses
  System.SysUtils, System.Variants, System.StrUtils, System.Generics.Defaults,
  DRagLint.Storage.SQLite, DRagLint.Query.Implementors;

const
  CMaxFamily = 256;  // a family wider than this is refused: no reviewer reads such a plan
  CLibScopes: array[0..17] of string = ('System', 'System.Win', 'Winapi', 'Vcl', 'Vcl.Imaging', 'Vcl.Samples',
    'Vcl.Shell', 'Vcl.Touch', 'Data', 'Data.Win', 'Datasnap', 'Web', 'Soap', 'Xml', 'Bde', 'FireDAC', 'FMX', 'REST');
  CVirtualWords: array[0..3] of string = ('virtual', 'dynamic', 'abstract', 'override');

procedure BindParam(const pParam: TFDParam; const pValue: Variant);
begin
  if VarIsStr(pValue) then pParam.AsWideString:= VarToStr(pValue)
  else pParam.Value:= pValue;
end;

function OpenCsQuery(const pConn: TFDConnection; const pSql: string; const pArgs: array of Variant): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= pConn;
    Result.SQL.Text:= pSql;
    for var I:= 0 to High(pArgs) do
      BindParam(Result.ParamByName(Chr(Ord('a') + I)), pArgs[I]);
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function HasWordIn(const pText, pWord: string): Boolean;
begin
  for var W in pText.Split([' ', ',', ';', #9]) do
    if SameText(W, pWord) then Exit(True);
  Result:= False;
end;

function TCsFamily.Contains(pId: Int64): Boolean;
begin
  for var M in Members do
    if M.Id = pId then Exit(True);
  Result:= False;
end;

{ Reads one routine symbol; Id = 0 when there is no such symbol. }
function LoadCsMember(const pConn: TFDConnection; pId: Int64): TCsMember;
begin
  Result:= Default(TCsMember);
  var Q:= OpenCsQuery(pConn, 'SELECT s.id, s.qualified_name, s.name, COALESCE(s.parent_id, 0), COALESCE(p.kind, ''''), ' +
    'COALESCE(p.heritage, ''''), COALESCE(s.directives, ''''), COALESCE(s.is_virtual, 0), f.path, f.id, s.start_line, ' +
    'COALESCE(fi.path, f.path), COALESCE(s.impl_start_line, 0), COALESCE(s.impl_end_line, 0), ' +
    '(SELECT COUNT(*) FROM symbols c WHERE c.parent_id = s.id AND c.kind = ''param'') ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN files fi ON fi.id = s.impl_file_id ' +
    'LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.id = :a', [pId]);
  try
    if Q.Eof then Exit;
    Result.Id:= Q.Fields[0].AsLargeInt;
    Result.QName:= Q.Fields[1].AsString;
    Result.Name:= Q.Fields[2].AsString;
    Result.ParentId:= Q.Fields[3].AsLargeInt;
    Result.ParentKind:= Q.Fields[4].AsString;
    Result.ParentHeritage:= Q.Fields[5].AsString;
    Result.Directives:= Q.Fields[6].AsString;
    Result.IsVirtual:= Q.Fields[7].AsInteger <> 0;
    Result.Path:= Q.Fields[8].AsString;
    Result.FileId:= Q.Fields[9].AsLargeInt;
    Result.Line:= Q.Fields[10].AsInteger;
    Result.ImplPath:= Q.Fields[11].AsString;
    Result.ImplLine:= Q.Fields[12].AsInteger;
    Result.ImplEnd:= Q.Fields[13].AsInteger;
    Result.ParamCount:= Q.Fields[14].AsInteger;
  finally
    Q.Free;
  end;
end;

function Where(const pM: TCsMember): string;
begin
  Result:= Format('%s (%s:%d)', [pM.QName, ExtractFileName(pM.Path), pM.Line]);
end;

{ The component of pTargetId in dispatch_edges; '' or the reason it cannot be planned. }
function Component(const pConn: TFDConnection; pTargetId: Int64; out pIds: TArray<Int64>): string;
begin
  Result:= '';
  pIds:= nil;
  var Seen:= TDictionary<Int64, Boolean>.Create;
  var Todo:= TList<Int64>.Create;
  try
    Seen.Add(pTargetId, True);
    Todo.Add(pTargetId);
    var I:= 0;
    while I < Todo.Count do
    begin
      var Cur:= Todo[I];
      Inc(I);
      var Q:= OpenCsQuery(pConn, 'SELECT d.base_symbol_id, d.impl_symbol_id, d.kind, d.confidence, b.qualified_name, ' +
        'm.qualified_name FROM dispatch_edges d JOIN symbols b ON b.id = d.base_symbol_id ' +
        'JOIN symbols m ON m.id = d.impl_symbol_id WHERE d.base_symbol_id = :a OR d.impl_symbol_id = :a ' +
        'ORDER BY d.base_symbol_id, d.impl_symbol_id', [Cur]);
      try
        while not Q.Eof do
        begin
          if Q.Fields[3].AsString <> 'certain' then
            Exit(Format('the %s edge %s -> %s is %s, not certain', [Q.Fields[2].AsString, Q.Fields[4].AsString,
              Q.Fields[5].AsString, Q.Fields[3].AsString]));
          var Other:= if Q.Fields[0].AsLargeInt = Cur then Q.Fields[1].AsLargeInt else Q.Fields[0].AsLargeInt;
          if not Seen.ContainsKey(Other) then
          begin
            Seen.Add(Other, True);
            Todo.Add(Other);
          end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
      if Todo.Count > CMaxFamily then Exit(Format('the family has more than %d members', [CMaxFamily]));
    end;
    pIds:= Todo.ToArray;
  finally
    Todo.Free;
    Seen.Free;
  end;
end;

{ Does an override edge lead up from pId to a base? }
function HasBase(const pConn: TFDConnection; pId: Int64): Boolean;
begin
  var Q:= OpenCsQuery(pConn, 'SELECT COUNT(*) FROM dispatch_edges WHERE impl_symbol_id = :a AND kind = ''override''', [pId]);
  try
    Result:= Q.Fields[0].AsInteger > 0;
  finally
    Q.Free;
  end;
end;

{ A method resolution clause of pM's class that names pM (`procedure IPaint.Paint = DoPaint` for DoPaint): its text and
  line, or ''. The indexer links such a clause by a dispatch edge already (2.0, checked 2026-12-20); this check keeps
  the refusal when an edge is missing. }
function ClauseNaming(const pConn: TFDConnection; const pM: TCsMember): string;
begin
  Result:= '';
  if (pM.ParentId = 0) or (pM.ParentKind <> 'class') then Exit;
  var Q:= OpenCsQuery(pConn, 'SELECT s.name, s.start_line FROM symbols s WHERE s.parent_id = :a AND s.kind = ''method'' ' +
    'AND REPLACE(COALESCE(s.signature, ''''), '' '', '''') = :b COLLATE NOCASE ORDER BY s.start_line LIMIT 1',
    [pM.ParentId, '=' + pM.Name]);
  try
    if not Q.Eof then
      Result:= Format('%s = %s (%s:%d)', [Q.Fields[0].AsString, pM.Name, ExtractFileName(pM.Path), Q.Fields[1].AsInteger]);
  finally
    Q.Free;
  end;
end;

{ get_implementors for one interface member: '' or the reason the family cannot be planned. }
function CheckImplementors(const pStore, pLibrary: ISymbolStore; const pMember: TCsMember;
  const pFamily: TCsFamily; out pVerdict: TCsFamilyVerdict): string;
begin
  Result:= '';
  pVerdict:= cfvOk;
  var Opts:= TImplementorsOptions.Defaults;
  Opts.LibraryStore:= pLibrary;
  var Report: TImplementorsReport;
  try
    Report:= BuildImplementorsReport(pStore, pMember.QName, Opts);
  except
    on E: EImplementorsTarget do
    begin
      pVerdict:= cfvAmbiguous;
      Exit(Format('get_implementors cannot name %s alone (%s)', [pMember.QName, E.Message]));
    end;
  end;
  if Length(Report.Unanswered) > 0 then
  begin
    pVerdict:= cfvOutside;
    Exit(Format('%s implements %s through a method the index does not hold (%s:%d)', [Report.Unanswered[0].ClassQName,
      pMember.QName, ExtractFileName(Report.Unanswered[0].FilePath), Report.Unanswered[0].Line]));
  end;
  if Report.LibraryImplementors > 0 then
  begin
    pVerdict:= cfvOutside;
    Exit(Format('%d library class(es) implement the interface of %s', [Report.LibraryImplementors, pMember.QName]));
  end;
  for var R in Report.Implementors do
  begin
    if R.How = 'delegated' then
    begin
      pVerdict:= cfvMismatch;
      Exit(Format('%s answers %s by delegation (%s)', [R.ClassQName, pMember.QName, R.Via]));
    end;
    var Known:= False;
    for var M in pFamily.Members do
      if SameText(M.QName, R.Method) then Known:= True;
    if not Known then
    begin
      pVerdict:= cfvAmbiguous;
      Exit(Format('get_implementors answers %s for %s with %s, which the dispatch edges do not link', [pMember.QName,
        R.ClassQName, if R.Method = '' then '(nothing)' else R.Method]));
    end;
  end;
end;

{ Fills pFamily.Verdict / Reason from the members. }
procedure Judge(const pStore, pLibrary: ISymbolStore; const pConn: TFDConnection; var pFamily: TCsFamily);
begin
  var T:= pFamily.Members[0];
  for var M in pFamily.Members do
  begin
    if MatchText(M.ParentKind, ['interface', 'dispinterface']) then pFamily.Dispatched:= True;
    for var W in CVirtualWords do
      if HasWordIn(M.Directives, W) then pFamily.Dispatched:= True;
    if M.IsVirtual then pFamily.Dispatched:= True;
  end;
  if Length(pFamily.Members) > 1 then pFamily.Dispatched:= True;
  for var M in pFamily.Members do
  begin
    if not SameText(M.Name, T.Name) then
    begin
      pFamily.Verdict:= cfvMismatch;
      pFamily.Reason:= Format('%s and %s are one family under two names (a method resolution clause)', [Where(T), Where(M)]);
      Exit;
    end;
    if M.ParamCount <> T.ParamCount then
    begin
      pFamily.Verdict:= cfvMismatch;
      pFamily.Reason:= Format('%s has %d parameters, %s %d', [Where(M), M.ParamCount, Where(T), T.ParamCount]);
      Exit;
    end;
    var Clause:= ClauseNaming(pConn, M);
    if Clause <> '' then
    begin
      pFamily.Verdict:= cfvMismatch;
      pFamily.Reason:= Format('%s answers an interface member through the resolution clause %s', [Where(M), Clause]);
      Exit;
    end;
    if HasWordIn(M.Directives, 'override') and not HasBase(pConn, M.Id) then
    begin
      pFamily.Verdict:= cfvOutside;
      pFamily.Reason:= Format('%s overrides a method that is not in the index', [Where(M)]);
      Exit;
    end;
  end;
  for var M in pFamily.Members do
    if MatchText(M.ParentKind, ['interface', 'dispinterface']) then
    begin
      var V: TCsFamilyVerdict;
      var Why:= CheckImplementors(pStore, pLibrary, M, pFamily, V);
      if V <> cfvOk then
      begin
        pFamily.Verdict:= V;
        pFamily.Reason:= Why;
        Exit;
      end;
    end;
end;

function GatherCsFamily(const pStore, pLibrary: ISymbolStore; pTargetId: Int64): TCsFamily;
begin
  Result:= Default(TCsFamily);
  var Conn:= (pStore as TSQLiteSymbolStore).GetConnection;
  var Ids: TArray<Int64>;
  var Why:= Component(Conn, pTargetId, Ids);
  Result.Members:= [LoadCsMember(Conn, pTargetId)];
  if Why <> '' then
  begin
    Result.Dispatched:= True;
    Result.Verdict:= if Why.StartsWith('the family has') then cfvMismatch else cfvAmbiguous;
    Result.Reason:= Why;
    Exit;
  end;
  var Others: TArray<TCsMember>:= nil;
  for var I:= 1 to High(Ids) do
    Others:= Others + [LoadCsMember(Conn, Ids[I])];
  TArray.Sort<TCsMember>(Others, TComparer<TCsMember>.Construct(
    function(const pA, pB: TCsMember): Integer
    begin
      Result:= CompareText(pA.QName, pB.QName);
      if Result = 0 then Result:= pA.Line - pB.Line;
    end));
  Result.Members:= Result.Members + Others;
  Judge(pStore, pLibrary, Conn, Result);
end;

{ ---- TCsUnitClosure ----------------------------------------------------------------------------------------------- }

constructor TCsUnitClosure.Create(const pStore, pLibrary: ISymbolStore);
begin
  inherited Create;
  FConn:= (pStore as TSQLiteSymbolStore).GetConnection;
  if pLibrary is TSQLiteSymbolStore then FLibConn:= (pLibrary as TSQLiteSymbolStore).GetConnection;
  FEdges:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FUnknown:= TDictionary<Int64, string>.Create;
  FLibUnits:= TDictionary<string, Boolean>.Create;
  Load;
end;

destructor TCsUnitClosure.Destroy;
begin
  FLibUnits.Free;
  FUnknown.Free;
  FEdges.Free;
  inherited Destroy;
end;

function TCsUnitClosure.IsLibraryUnit(const pName: string): Boolean;
begin
  if FLibConn = nil then Exit(False);
  var Key:= LowerCase(pName);
  if FLibUnits.TryGetValue(Key, Result) then Exit;
  var Args: TArray<Variant>:= [pName];
  var Marks:= ':a';
  for var S in CLibScopes do
  begin
    Marks:= Marks + ', :' + Chr(Ord('a') + Length(Args));
    Args:= Args + [S + '.' + pName];
  end;
  { only placeholders (:a, :b, ...) are concatenated; every value is a parameter }
  var Q:= OpenCsQuery(FLibConn, 'SELECT COUNT(*) FROM symbols WHERE kind = ''unit'' AND name COLLATE NOCASE IN (' + Marks +  // dl:ok sql-injection-concat@1543 -- REVIEWED 2026-12-20 R06: Marks holds generated placeholder names only; the unit names travel as parameters
    ')', Args);
  try
    Result:= Q.Fields[0].AsInteger > 0;
  finally
    Q.Free;
  end;
  FLibUnits.Add(Key, Result);
end;

procedure TCsUnitClosure.Load;
begin
  var Q:= OpenCsQuery(FConn, 'SELECT u.file_id, COALESCE(u.target_file_id, 0), u.unit_name, COALESCE(u.in_path, ''''), ' +
    'f.path, u.start_line FROM unit_uses u JOIN files f ON f.id = u.file_id ORDER BY f.path, u.start_line', []);
  try
    while not Q.Eof do
    begin
      var From:= Q.Fields[0].AsLargeInt;
      var Target:= Q.Fields[1].AsLargeInt;
      var Name:= Q.Fields[2].AsString;
      var Loc:= Format('%s (%s:%d)', [Name, ExtractFileName(Q.Fields[4].AsString), Q.Fields[5].AsInteger]);
      var Edges: TList<Int64>;
      if not FEdges.TryGetValue(From, Edges) then
      begin
        Edges:= TList<Int64>.Create;
        FEdges.Add(From, Edges);
      end;
      if Target > 0 then
        Edges.Add(Target)
      else
      begin
        var Lib:= IsLibraryUnit(Name);
        if not Lib and not FUnknown.ContainsKey(From) then FUnknown.Add(From, Loc);
        if (FProjectGap = '') and (Q.Fields[3].AsString <> '') then FProjectGap:= Loc;
        if (FAnyGap = '') and not Lib and (FLibConn <> nil) then FAnyGap:= Loc;
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TCsUnitClosure.MayReach(pFrom: Int64; const pTargets: TArray<Int64>; out pWhy: string): Boolean;
begin
  pWhy:= '';
  if FLibConn = nil then
  begin
    pWhy:= 'no library store to prove its uses closure';
    Exit(True);
  end;
  var Seen:= TDictionary<Int64, Boolean>.Create;
  var Todo:= TList<Int64>.Create;
  try
    Seen.Add(pFrom, True);
    Todo.Add(pFrom);
    var I:= 0;
    while I < Todo.Count do
    begin
      var Cur:= Todo[I];
      Inc(I);
      for var T in pTargets do
        if T = Cur then
        begin
          pWhy:= 'its uses closure reaches the routine''s unit';
          Exit(True);
        end;
      var Loc: string;
      if FUnknown.TryGetValue(Cur, Loc) then
      begin
        pWhy:= 'its uses closure holds ' + Loc + ', which neither the index nor the library resolves';
        Exit(True);
      end;
      var Edges: TList<Int64>;
      if FEdges.TryGetValue(Cur, Edges) then
        for var E in Edges do
          if not Seen.ContainsKey(E) then
          begin
            Seen.Add(E, True);
            Todo.Add(E);
          end;
    end;
    Result:= False;
  finally
    Todo.Free;
    Seen.Free;
  end;
end;

function TCsUnitClosure.FirstGap: string;
begin
  Result:= if FProjectGap <> '' then FProjectGap else FAnyGap;
end;

end.
