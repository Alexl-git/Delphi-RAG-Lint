unit DRagLint.Query.BorderCandidates;

/// <summary>Which constants of a group look like a protocol between its programs.</summary>
/// <remarks>The sign: one program passes a constant to a call in a file the other program does not compile, and the other program tests the same
/// constant in a file the first one does not compile. Nothing is declared by this; the answer has the lines for the manifest and the user
/// decides. Read-only.</remarks>

interface

uses
  System.JSON,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.BorderLinks,  // dl:unit DRagLint.Query.BorderLinks accepted -- BORDER_HOW_ARGUMENT is the word its places carry, one declaration
  DRagLint.Query.GroupCallers;

const
  /// <summary>Candidates with their evidence at most; the others are counted.</summary>
  BORDER_CANDIDATES_MAX = 10;

type
  /// <summary>One enumeration, or constants of one unit whose names begin alike.</summary>
  TBorderCandidate = record
    /// <summary>What the manifest takes: Unit.TEnum or Unit.PREFIX*.</summary>
    Values: string;
    /// <summary>The declaration; for constants the first one.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>Constants passed on in one program and tested in another, each outside the files both compile.</summary>
    Crossing: Integer;
    /// <summary>All its constants, with their places.</summary>
    Found: TBorderProtocol;
    /// <summary>One crossing constant.</summary>
    Example: TBorderValue;
    /// <summary>The routine that takes most of the values, how many places pass one to it, and to any routine.</summary>
    Through: string;
    ThroughCount: Integer;
    PassedCount: Integer;
    /// <summary>The name of the protocol in the manifest that has the same constants; ''.</summary>
    DeclaredAs: string;
  end;

  /// <summary>The answer.</summary>
  TBorderCandidates = record
    /// <summary>The indexes that were asked.</summary>
    Report: TBorderReport;
    /// <summary>Most crossing constants first.</summary>
    Rows: TArray<TBorderCandidate>;
    /// <summary>How many more there are.</summary>
    More: Integer;
  end;

/// <summary>Looks for likely protocols.</summary>
/// <param name="pManifest">Its Protocols are marked as declared.</param>
/// <param name="pGroup">A group without Error.</param>
/// <param name="pOpen">Opens an index; nil = a new read-only store for each.</param>
/// <returns>BORDER_CANDIDATES_MAX rows at most.</returns>
function FindBorderCandidates(const pManifest: TIndexManifest; const pGroup: TProjectGroup; const pOpen: TGroupStoreOpener): TBorderCandidates;

/// <summary>The answer as text, with the lines for the manifest.</summary>
/// <param name="pFound">The answer.</param>
/// <returns>Lines ending in CRLF.</returns>
function BorderCandidatesToText(const pFound: TBorderCandidates): string;

/// <summary>The answer as JSON.</summary>
/// <param name="pFound">The answer.</param>
/// <returns>A new object the caller owns: group, complete, candidates [{values, file, line, constants, crossing, noHandler, noSender, through,
/// throughCount, passedCount, declaredAs, example {name, sent, handled}, manifest {name, values}}], more, indexes.</returns>
function BorderCandidatesToJson(const pFound: TBorderCandidates): TJSONObject;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Query.CallerSites;

const
  PREFIX_LETTERS_MIN = 2;
  { a constant and what each of its places does; the file ids are those of the index }
  SQL_USES = 'SELECT v.id, v.name, v.kind, t.qualified_name, d.path, v.start_line, u.file_id, u.use_kind, u.site_line, u.site_col FROM value_uses u ' +
    'JOIN refs r ON r.file_id = u.file_id AND r.start_line = u.line AND r.start_col = u.col JOIN symbols v ON v.id = r.symbol_id ' +
    'JOIN symbols t ON t.id = v.parent_id JOIN files d ON d.id = v.file_id ' +
    'WHERE v.kind = ''enum_value'' OR (v.kind = ''const'' AND t.kind IN (''unit'', ''program''))';
  { calls and tables that hold the address of a routine }
  SQL_REGISTERING = 'SELECT DISTINCT u.file_id, u.site_line, u.site_col FROM call_edges c JOIN refs r ON r.id = c.ref_id JOIN value_uses u ' +
    'ON u.file_id = r.file_id AND u.line = r.start_line AND u.col = r.start_col WHERE c.edge_kind = ''address'' AND u.site_line > 0';

type
  { The files of one constant, by what they do with it. }
  TValueFiles = class
  public
    Group: string;
    Passing: TDictionary<string, Boolean>;
    Testing: TDictionary<string, Boolean>;
    constructor Create;
    destructor Destroy; override;
  end;

  TCandidateFinder = class
  strict private
    FIndexesOf: TObjectDictionary<string, TList<Integer>>;
    FValues: TObjectDictionary<string, TValueFiles>;
    procedure ReadFiles(const pStore: ISymbolStore; pIndex: Integer; pPaths: TDictionary<Int64, string>);
    procedure ReadUses(const pStore: ISymbolStore; pPaths: TDictionary<Int64, string>);
    function IsCrossing(pValue: TValueFiles): Boolean;
    function HasOwnIndex(const pFile, pOther: string): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure ReadIndex(const pStore: ISymbolStore; pIndex: Integer);
    { Unit.TEnum or Unit.PREFIX*, most crossing constants first }
    function Shortlist: TArray<TPair<string, Integer>>;
  end;

constructor TValueFiles.Create;
begin
  inherited Create;
  Passing:= TDictionary<string, Boolean>.Create;
  Testing:= TDictionary<string, Boolean>.Create;
end;

destructor TValueFiles.Destroy;
begin
  Testing.Free;
  Passing.Free;
  inherited;
end;

constructor TCandidateFinder.Create;
begin
  inherited Create;
  FIndexesOf:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FValues:= TObjectDictionary<string, TValueFiles>.Create([doOwnsValues]);
end;

destructor TCandidateFinder.Destroy;
begin
  FValues.Free;
  FIndexesOf.Free;
  inherited;
end;

function OpenQuery(const pStore: ISymbolStore; const pSql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= ConnectionOf(pStore);
    Result.FetchOptions.Unidirectional:= True;
    Result.SQL.Text:= pSql;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

procedure TCandidateFinder.ReadFiles(const pStore: ISymbolStore; pIndex: Integer; pPaths: TDictionary<Int64, string>);
begin
  var Q:= OpenQuery(pStore, 'SELECT id, path FROM files');
  try
    while not Q.Eof do
    begin
      var Path:= ExpandFileName(Q.Fields[1].AsString).ToLower;
      pPaths.Add(Q.Fields[0].AsLargeInt, Path);
      var Indexes: TList<Integer>;
      if not FIndexesOf.TryGetValue(Path, Indexes) then
      begin
        Indexes:= TList<Integer>.Create;
        FIndexesOf.Add(Path, Indexes);
      end;
      if not Indexes.Contains(pIndex) then
        Indexes.Add(pIndex);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ What names of one kind have in common: `MSG_` of MSG_HELLO, `cmd` of cmdLoad; '' when the name has no such part. }
function PrefixOf(const pName: string): string;
begin
  var Underscore:= pName.IndexOf('_');
  if Underscore > 0 then
    Exit(pName.Substring(0, Underscore + 1));
  var Count:= 0;
  while (Count < Length(pName)) and pName.Chars[Count].IsLower do
    Inc(Count);
  Result:= if (Count >= PREFIX_LETTERS_MIN) and (Count < Length(pName)) then pName.Substring(0, Count) else '';
end;

function SiteKey(pFile: Int64; pLine, pCol: Integer): string;
begin
  Result:= Format('%d|%d|%d', [pFile, pLine, pCol]);
end;

procedure TCandidateFinder.ReadUses(const pStore: ISymbolStore; pPaths: TDictionary<Int64, string>);
begin
  var Registering:= TDictionary<string, Boolean>.Create;
  var Known:= TDictionary<Int64, TValueFiles>.Create;
  try
    var Q:= OpenQuery(pStore, SQL_REGISTERING);
    try
      while not Q.Eof do
      begin
        Registering.Add(SiteKey(Q.Fields[0].AsLargeInt, Q.Fields[1].AsInteger, Q.Fields[2].AsInteger), True);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Q:= OpenQuery(pStore, SQL_USES);
    try
      while not Q.Eof do
      begin
        var Value: TValueFiles;
        if not Known.TryGetValue(Q.Fields[0].AsLargeInt, Value) then
        begin
          var Name:= Q.Fields[1].AsString;
          var Prefix:= PrefixOf(Name);
          var Group:= if Q.Fields[2].AsString = skEnumValue.ToText then Q.Fields[3].AsString
            else if Prefix = '' then '' else Q.Fields[3].AsString + '.' + Prefix + '*';
          var Key:= (ExpandFileName(Q.Fields[4].AsString) + '|' + Group + '|' + Name).ToLower;
          if not FValues.TryGetValue(Key, Value) then
          begin
            Value:= TValueFiles.Create;
            Value.Group:= Group;
            FValues.Add(Key, Value);
          end;
          Known.Add(Q.Fields[0].AsLargeInt, Value);
        end;
        var Use:= TValueUse(Q.Fields[7].AsInteger);
        var Path: string;
        if not pPaths.TryGetValue(Q.Fields[6].AsLargeInt, Path) then
        begin
          Q.Next;
          Continue;
        end;
        if (Use in [vuHandlerArgument, vuCaseLabel, vuRangeFirst, vuRangeLast, vuCompared, vuAttribute])
          or ((Use in [vuArgument, vuAssigned, vuTable, vuIndex]) and Registering.ContainsKey(SiteKey(Q.Fields[6].AsLargeInt, Q.Fields[8].AsInteger, Q.Fields[9].AsInteger))) then
          Value.Testing.AddOrSetValue(Path, True)
        else if Use = vuArgument then
          Value.Passing.AddOrSetValue(Path, True);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Known.Free;
    Registering.Free;
  end;
end;

procedure TCandidateFinder.ReadIndex(const pStore: ISymbolStore; pIndex: Integer);
begin
  var Paths:= TDictionary<Int64, string>.Create;
  try
    ReadFiles(pStore, pIndex, Paths);
    ReadUses(pStore, Paths);
  finally
    Paths.Free;
  end;
end;

{ True when a program compiles the file and not the other one. }
function TCandidateFinder.HasOwnIndex(const pFile, pOther: string): Boolean;
begin
  for var Index in FIndexesOf[pFile] do
    if not FIndexesOf[pOther].Contains(Index) then
      Exit(True);
  Result:= False;
end;

function TCandidateFinder.IsCrossing(pValue: TValueFiles): Boolean;
begin
  for var Passing in pValue.Passing.Keys do
    for var Testing in pValue.Testing.Keys do
      if HasOwnIndex(Passing, Testing) and HasOwnIndex(Testing, Passing) then
        Exit(True);
  Result:= False;
end;

function TCandidateFinder.Shortlist: TArray<TPair<string, Integer>>;
begin
  var Counts:= TDictionary<string, Integer>.Create;
  try
    for var Value in FValues.Values do
      if (Value.Group <> '') and IsCrossing(Value) then
      begin
        var Count:= 0;
        Counts.TryGetValue(Value.Group, Count);
        Counts.AddOrSetValue(Value.Group, Count + 1);
      end;
    Result:= Counts.ToArray;
  finally
    Counts.Free;
  end;
  TArray.Sort<TPair<string, Integer>>(Result, TComparer<TPair<string, Integer>>.Construct(
    function(const pLeft, pRight: TPair<string, Integer>): Integer
    begin
      Result:= pRight.Value - pLeft.Value;
      if Result = 0 then
        Result:= CompareText(pLeft.Key, pRight.Key);
    end));
end;

{ The routine that most values are passed to. }
procedure CountRoutines(var pRow: TBorderCandidate);
begin
  var Counts:= TDictionary<string, Integer>.Create;
  try
    for var Value in pRow.Found.Values do
      for var Place in Value.Sent do
        if Place.How = BORDER_HOW_ARGUMENT then
        begin
          Inc(pRow.PassedCount);
          var Count:= 0;
          Counts.TryGetValue(Place.Through, Count);
          Inc(Count);
          Counts.AddOrSetValue(Place.Through, Count);
          if (Count > pRow.ThroughCount) or ((Count = pRow.ThroughCount) and (CompareText(Place.Through, pRow.Through) < 0)) then
          begin
            pRow.Through:= Place.Through;
            pRow.ThroughCount:= Count;
          end;
        end;
  finally
    Counts.Free;
  end;
end;

{ A sender and a handler that show the crossing; False when the value has none. }
function TryExample(const pValue: TBorderValue; out pExample: TBorderValue): Boolean;
begin
  pExample:= pValue;
  for var Sent in pValue.Sent do
    if Sent.How = BORDER_HOW_ARGUMENT then
      for var Handled in pValue.Handled do
        if IsOtherSide(Sent, Handled) and IsOtherSide(Handled, Sent) then
        begin
          pExample.Sent:= [Sent];
          pExample.Handled:= [Handled];
          Exit(True);
        end;
  Result:= False;
end;

function CandidateOf(const pManifest: TIndexManifest; const pFound: TBorderProtocol): TBorderCandidate;
begin
  Result:= Default(TBorderCandidate);
  Result.Values:= pFound.Protocol.Values;
  Result.Found:= pFound;
  for var Value in pFound.Values do
  begin
    var Example: TBorderValue;
    if not TryExample(Value, Example) then
      Continue;
    Inc(Result.Crossing);
    if Result.Crossing = 1 then
      Result.Example:= Example;
  end;
  if pFound.Values <> nil then
  begin
    Result.FilePath:= pFound.Values[0].FilePath;
    Result.Line:= pFound.Values[0].Line;
  end;
  CountRoutines(Result);
  for var Protocol in pManifest.Protocols do
    if (Result.DeclaredAs = '') and SameText(Protocol.Values, Result.Values) then
      Result.DeclaredAs:= Protocol.Name;
end;

function FindBorderCandidates(const pManifest: TIndexManifest; const pGroup: TProjectGroup; const pOpen: TGroupStoreOpener): TBorderCandidates;
begin
  Result:= Default(TBorderCandidates);
  Result.Report:= OpenBorderIndexes(pGroup, pOpen);
  var Finder:= TCandidateFinder.Create;
  try
    for var I:= 0 to High(Result.Report.Indexes) do
    begin
      var Row:= Result.Report.Indexes[I];
      if (Row.Store <> nil) and not MatchText(Row.Member.Name, Result.Report.WithoutUses) then
        Finder.ReadIndex(Row.Store, I);
    end;
    var Protocols: TArray<TIndexProtocol>:= nil;
    for var Pair in Finder.Shortlist do
    begin
      if Length(Protocols) = BORDER_CANDIDATES_MAX then
      begin
        Inc(Result.More);
        Continue;
      end;
      var Protocol:= Default(TIndexProtocol);
      Protocol.Values:= Pair.Key;
      Protocol.Name:= Pair.Key;
      Protocols:= Protocols + [Protocol];
    end;
    ReadBorderProtocols(Result.Report, Protocols, nil);
  finally
    Finder.Free;
  end;
  for var Found in Result.Report.Protocols do
  begin
    var Row:= CandidateOf(pManifest, Found);
    { the shortlist knows files only; a constant that no place proves is no candidate }
    if Row.Crossing > 0 then
      Result.Rows:= Result.Rows + [Row];
  end;
end;

{ What the manifest calls it: the last part of the name, without a trailing `_*`. }
function ProposedName(const pValues: string): string;
begin
  Result:= pValues.Substring(pValues.LastIndexOf('.') + 1).TrimRight(['*', '_']);
end;

function ManifestJson(const pRow: TBorderCandidate): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', ProposedName(pRow.Values));
  Result.AddPair('values', pRow.Values);
end;

function ManifestLine(const pRow: TBorderCandidate): string;
begin
  var Json:= ManifestJson(pRow);
  try
    Result:= Json.ToJSON;
  finally
    Json.Free;
  end;
end;

function BorderCandidatesToText(const pFound: TBorderCandidates): string;
begin
  var Undeclared:= False;
  var Text:= TStringBuilder.Create;
  try
    Text.AppendLine(Format('Likely protocols in group %s: %d', [pFound.Report.Group, Length(pFound.Rows) + pFound.More]));
    for var Row in pFound.Rows do
    begin
      Text.AppendLine(Format('  %s  (%s:%d)%s', [Row.Values, Row.FilePath, Row.Line, if Row.DeclaredAs = '' then '' else '  declared as ' + Row.DeclaredAs]));
      Text.AppendLine(Format('    %d of %d constants are passed to a call in one program and tested in another', [Row.Crossing, Length(Row.Found.Values)]));
      Text.AppendLine(Format('    %d of %d calls that take one go to %s', [Row.ThroughCount, Row.PassedCount, Row.Through]));
      Text.AppendLine('    for example ' + Row.Example.Name);
      for var Place in Row.Example.Sent do
        Text.AppendLine('      sent by     ' + BorderPlaceText(Place, True));
      for var Place in Row.Example.Handled do
        Text.AppendLine('      handled by  ' + BorderPlaceText(Place, False));
      if Row.DeclaredAs = '' then
      begin
        Undeclared:= True;
        Text.AppendLine('    manifest line  ' + ManifestLine(Row));
      end;
    end;
    if pFound.More > 0 then
      Text.AppendLine(Format('  %d more with fewer constants are not shown', [pFound.More]));
    if Undeclared then
      Text.AppendLine('To declare one, copy its manifest line into the manifest: "indexes": { "protocols": [ <line> ] }. drag-lint does not write it.');
    Text.Append(BorderIndexesToText(pFound.Report));
    Text.AppendLine('A likely protocol is a guess: the source does not say that two programs are connected.' +
      (if pFound.Report.IsComplete then '' else ' INCOMPLETE: repair the indexes marked above and ask again.'));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function CandidateJson(const pRow: TBorderCandidate): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('values', pRow.Values);
  Result.AddPair('file', pRow.FilePath);
  Result.AddPair('line', TJSONNumber.Create(pRow.Line));
  Result.AddPair('constants', TJSONNumber.Create(Length(pRow.Found.Values)));
  Result.AddPair('crossing', TJSONNumber.Create(pRow.Crossing));
  Result.AddPair('noHandler', TJSONNumber.Create(pRow.Found.CountOf(bsNoHandler)));
  Result.AddPair('noSender', TJSONNumber.Create(pRow.Found.CountOf(bsNoSender)));
  Result.AddPair('through', pRow.Through);
  Result.AddPair('throughCount', TJSONNumber.Create(pRow.ThroughCount));
  Result.AddPair('passedCount', TJSONNumber.Create(pRow.PassedCount));
  Result.AddPair('declaredAs', pRow.DeclaredAs);
  var Example:= TJSONObject.Create;
  Result.AddPair('example', Example);
  Example.AddPair('name', pRow.Example.Name);
  Example.AddPair('sent', BorderPlacesJson(pRow.Example.Sent));
  Example.AddPair('handled', BorderPlacesJson(pRow.Example.Handled));
  Result.AddPair('manifest', ManifestJson(pRow));
end;

function BorderCandidatesToJson(const pFound: TBorderCandidates): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('group', pFound.Report.Group);
  Result.AddPair('complete', TJSONBool.Create(pFound.Report.IsComplete));
  var Rows:= TJSONArray.Create;
  Result.AddPair('candidates', Rows);
  for var Row in pFound.Rows do
    Rows.AddElement(CandidateJson(Row));
  Result.AddPair('more', TJSONNumber.Create(pFound.More));
  Result.AddPair('indexes', BorderIndexesJson(pFound.Report));
end;

end.