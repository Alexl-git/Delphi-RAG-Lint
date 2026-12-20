unit DRagLint.Explorer.Store;

{ drag-lint 2.0 -- Project Explorer: reads the model from a project index. All SQL of the explorer is here.

  FRAME VERSION: own units, uses links and class names. Still to fill: summaries, calls, Facts. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Reads the own units of a project, their classes and the links between them.</summary>
/// <param name="pDbPath">The project index, full path; opened read-only.</param>
/// <returns>A model with Project, Root, Fingerprint, LeftOut, Units, Links and Facts filled; Units[].Area is EXPLORER_NONE and Areas,
/// Maps and Tour are empty.</returns>
/// <exception cref="EExplorerNoUnits">The index holds no unit of the project's own code.</exception>
/// <exception cref="Exception">The file is not a readable index.</exception>
/// <remarks>
/// Own code is what `report` counts as own (DRagLint.Report.HealthStore): the units the project file names, outside library folders.
/// A link needs a uses entry with a resolved target or a call of confidence 'certain'; a shared method name is no link.
/// The result depends on the text in the index only, never on its database ids or on the source files.
/// </remarks>
function LoadExplorerModel(const pDbPath: string): TExplorerModel;

implementation

uses
  System.SysUtils, System.Generics.Collections, System.Generics.Defaults, DRagLint.Charts.Index, DRagLint.Report.HealthStore;

const
  UNIT_KINDS = '''unit'', ''program'', ''library'', ''package''';
  SQL_FINGERPRINT = 'SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint''';
  SQL_UNITS = 'SELECT f.id AS fid, f.path AS path, s.name AS name, s.qualified_name AS qname, s.start_line AS line FROM symbols s ' +
    'JOIN files f ON f.id = s.file_id WHERE s.kind IN (' + UNIT_KINDS + ') ORDER BY f.path, s.start_line';
  SQL_USES = 'SELECT file_id AS src, target_file_id AS dst, COUNT(*) AS n, MIN(start_line) AS line FROM unit_uses ' +
    'WHERE target_file_id IS NOT NULL AND target_file_id <> file_id GROUP BY file_id, target_file_id';
  { a class and its forward declaration have one qualified name: the row with most members comes first }
  SQL_CLASSES = 'SELECT s.file_id AS fid, s.kind AS kind, s.name AS name, s.qualified_name AS qname, s.start_line AS line, ' +
    '(SELECT COUNT(*) FROM symbols c WHERE c.parent_id = s.id) AS members FROM symbols s WHERE s.kind IN (''class'', ''interface'') ' +
    'ORDER BY s.file_id, s.qualified_name, members DESC, s.start_line';

type
  TFileMap = TDictionary<Integer, Integer>;

function MembersOf(const pIndex: TChartsIndex): TDictionary<Integer, Boolean>;
begin
  Result:= TDictionary<Integer, Boolean>.Create;
  var Rows:= pIndex.Query(PROJECT_MEMBERS_SQL);
  try
    for var R in Rows do
      Result.AddOrSetValue(R.I('fid'), True);
  finally
    Rows.Free;
  end;
end;

function RelativePath(const pPath, pRoot: string): string;
begin
  Result:= if (pRoot <> '') and pPath.StartsWith(pRoot, True) then pPath.Substring(Length(pRoot)) else pPath.Replace(':', '');
  Result:= Result.Replace('\', '/').TrimLeft(['/']);
end;

function ComparePaths(const pLeft, pRight: string): Integer;
begin
  Result:= CompareStr(LowerCase(pLeft), LowerCase(pRight));
  if Result = 0 then
    Result:= CompareStr(pLeft, pRight);
end;

{ the own units in their final order; pFiles maps a file id of the index to the position in Units }
procedure ReadUnits(const pIndex: TChartsIndex; var pModel: TExplorerModel; const pFiles: TFileMap);
begin
  var Own:= TList<TPair<Integer, TExplorerUnit>>.Create;
  var Paths:= TList<string>.Create;
  var Members: TDictionary<Integer, Boolean>:= nil;
  var Rows: TObjectList<TIndexRow>:= nil;
  try
    Members:= MembersOf(pIndex);
    Rows:= pIndex.Query(SQL_UNITS);
    for var R in Rows do
    begin
      var Path:= R.S('path');
      if InLibraryFolder(Path) or ((Members.Count > 0) and not Members.ContainsKey(R.I('fid'))) then
        Inc(pModel.LeftOut)
      else
      begin
        var Item:= Default(TExplorerUnit);
        Item.Name:= if R.S('qname') <> '' then R.S('qname') else R.S('name');
        Item.Path:= Path;
        Item.Line:= R.I('line');
        Item.Area:= EXPLORER_NONE;
        Own.Add(TPair<Integer, TExplorerUnit>.Create(R.I('fid'), Item));
        Paths.Add(Path);
      end;
    end;
    if Own.Count = 0 then
      raise EExplorerNoUnits.Create('the index holds no unit of the project''s own code');
    pModel.Root:= CommonFolder(Paths);
    Own.Sort(TComparer<TPair<Integer, TExplorerUnit>>.Construct(
      function(const pLeft, pRight: TPair<Integer, TExplorerUnit>): Integer
      begin
        Result:= ComparePaths(pLeft.Value.Path, pRight.Value.Path);
      end));
    SetLength(pModel.Units, Own.Count);
    for var Pair in Own do
      if not pFiles.ContainsKey(Pair.Key) then
      begin
        var Item:= Pair.Value;
        Item.RelPath:= RelativePath(Item.Path, pModel.Root);
        pModel.Units[pFiles.Count]:= Item;
        pFiles.Add(Pair.Key, pFiles.Count);
      end;
    SetLength(pModel.Units, pFiles.Count);
  finally
    Rows.Free;
    Members.Free;
    Paths.Free;
    Own.Free;
  end;
end;

procedure ReadClasses(const pIndex: TChartsIndex; var pModel: TExplorerModel; const pFiles: TFileMap);
begin
  var Rows:= pIndex.Query(SQL_CLASSES);
  try
    var Last:= '';
    var LastFile:= EXPLORER_NONE;
    for var R in Rows do
    begin
      var U: Integer;
      if not pFiles.TryGetValue(R.I('fid'), U) or ((LastFile = U) and SameText(Last, R.S('qname'))) then
        Continue;
      Last:= R.S('qname');
      LastFile:= U;
      var Item:= Default(TExplorerClass);
      Item.Name:= R.S('name');
      Item.Kind:= R.S('kind');
      Item.Line:= R.I('line');
      Item.Members:= R.I('members');
      pModel.Units[U].Classes:= pModel.Units[U].Classes + [Item];
    end;
  finally
    Rows.Free;
  end;
  for var U:= 0 to High(pModel.Units) do
    TArray.Sort<TExplorerClass>(pModel.Units[U].Classes, TComparer<TExplorerClass>.Construct(
      function(const pLeft, pRight: TExplorerClass): Integer
      begin
        Result:= pLeft.Line - pRight.Line;
        if Result = 0 then
          Result:= CompareStr(pLeft.Name, pRight.Name);
      end));
end;

procedure ReadLinks(const pIndex: TChartsIndex; var pModel: TExplorerModel; const pFiles: TFileMap);
begin
  var Links:= TList<TExplorerLink>.Create;
  var Rows: TObjectList<TIndexRow>:= nil;
  try
    Rows:= pIndex.Query(SQL_USES);
    for var R in Rows do
    begin
      var Link:= Default(TExplorerLink);
      if not (pFiles.TryGetValue(R.I('src'), Link.FromUnit) and pFiles.TryGetValue(R.I('dst'), Link.ToUnit)) then
        Continue;
      Link.UsesCount:= R.I('n');
      Link.FirstLine:= R.I('line');
      Links.Add(Link);
      Inc(pModel.Units[Link.ToUnit].Users);
    end;
    Links.Sort(TComparer<TExplorerLink>.Construct(
      function(const pLeft, pRight: TExplorerLink): Integer
      begin
        Result:= pLeft.FromUnit - pRight.FromUnit;
        if Result = 0 then
          Result:= pLeft.ToUnit - pRight.ToUnit;
      end));
    pModel.Links:= Links.ToArray;
  finally
    Rows.Free;
    Links.Free;
  end;
end;

function LoadExplorerModel(const pDbPath: string): TExplorerModel;
begin
  Result:= Default(TExplorerModel);
  Result.Project:= ChangeFileExt(ExtractFileName(pDbPath), '');
  Result.Facts.ProgramUnit:= EXPLORER_NONE;
  var Index:= TChartsIndex.Create(pDbPath);
  var Files:= TFileMap.Create;
  var Meta: TObjectList<TIndexRow>:= nil;
  try
    Meta:= Index.Query(SQL_FINGERPRINT);
    if Meta.Count > 0 then
      Result.Fingerprint:= Meta[0].S('value');
    ReadUnits(Index, Result, Files);
    ReadClasses(Index, Result, Files);
    ReadLinks(Index, Result, Files);
  finally
    Meta.Free;
    Files.Free;
    Index.Free;
  end;
end;

end.
