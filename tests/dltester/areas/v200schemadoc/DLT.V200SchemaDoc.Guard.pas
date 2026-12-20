unit DLT.V200SchemaDoc.Guard;

/// <summary>Guard for the description of the index data structure: every table and every column the engine creates must be described in the page that owns it, and the version the page states must be the live one.</summary>
/// <remarks>Two live databases are made by the engine under test, so the guard follows the code and not a list: a project index (`index` on a small unit, then `schema --format json`) is held against docs\wiki\Index-DB-Schema.md, an empty field repository (`repo init`, then `schema --format json`) against docs\wiki\field-repository-schema.md. A column counts as described only when its name stands in the SECTION of its table (the text under the heading that names the table, up to the next heading), so a name that happens to appear elsewhere on the page does not hide a gap. The FTS5 shadow tables (`*_data`, `*_idx`, `*_docsize`, `*_config` of a virtual table) are internal to SQLite and are described once, as a group. The controls plant a table and a column that no page can describe and a column that sits in another table's section: the checker must name each. Category v200schemadoc.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Tests of the schema description guard.</summary>
  [TestFixture]
  [Category('v200schemadoc')]
  TDLV200SchemaDocGuardTest = class
  strict private
    FWork: string;
    FIndexSchema: string;
    FRepoSchema: string;
  public
    /// <summary>Makes a project index and an empty field repository and dumps both schemas as JSON.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every table and column of a fresh project index is described in Index-DB-Schema.md.</summary>
    [Test] procedure T1IndexDocCoversEveryTableAndColumn;
    /// <summary>Every table and column of a fresh field repository is described in field-repository-schema.md.</summary>
    [Test] procedure T2RepoDocCoversEveryTableAndColumn;
    /// <summary>The schema number in the title of each page is the live schema_version.</summary>
    [Test] procedure T3PagesStateTheLiveVersion;
    /// <summary>The page of the index states the symbol_names table and the field repository page states schema 12 tables, as the 2.0 additions.</summary>
    [Test] procedure T4NewTablesArePresent;
    /// <summary>Control: a table no page describes is reported by name.</summary>
    [Test] procedure T5ControlPlantedTable;
    /// <summary>Control: a column no page describes is reported as table.column.</summary>
    [Test] procedure T6ControlPlantedColumn;
    /// <summary>Control: a column that only stands in another table's section does not count.</summary>
    [Test] procedure T7ControlColumnInWrongSection;
    /// <summary>Control: the version check reports a page with a stale number.</summary>
    [Test] procedure T8ControlStaleVersion;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Paths,
  DLT.Engine,
  DLT.WorkDir;

const
  INDEX_PAGE = 'docs\wiki\Index-DB-Schema.md';
  REPO_PAGE = 'docs\wiki\field-repository-schema.md';
  STALE_SCHEMA = 27;
  UNIT_TEXT = 'unit U1;'#13#10'interface'#13#10'type TA = class procedure P; end;'#13#10'implementation'#13#10'procedure TA.P; begin end;'#13#10'end.';

function IsShadow(const pName: string; pNames: TStrings): Boolean;
begin
  Result:= False;
  var M: TMatch:= TRegEx.Match(pName, '^(.+)_(data|idx|docsize|config|content)$');
  if M.Success then
    Result:= pNames.IndexOf(M.Groups[1].Value) >= 0;
end;

function HasWord(const pText, pWord: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '(?<![A-Za-z0-9_])' + TRegEx.Escape(pWord) + '(?![A-Za-z0-9_])', [roIgnoreCase]);
end;

{ The text of every section whose heading names the table. }
function SectionOf(const pDoc, pTable: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= pDoc.Split([#10]);
  var Take: Boolean:= False;
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var L: string in Lines do
      if L.StartsWith('#') then
      begin
        Take:= HasWord(L, pTable);
        if Take then
          Sb.AppendLine(L);
      end
      else if Take then
        Sb.AppendLine(L);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ Every gap of a schema dump against a page: "table T" for a table without a section, "T.C" for a column
  missing from its section. The FTS5 shadow tables are skipped. }
function Gaps(const pSchemaJson, pDoc: string): TArray<string>;
begin
  var Res: TList<string>:= TList<string>.Create;
  var Names: TStringList:= TStringList.Create;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pSchemaJson);
  try
    Assert.IsNotNull(J, 'the schema dump parses as JSON');
    var Tabs: TJSONArray:= J.GetValue<TJSONArray>('tables');
    for var T: TJSONValue in Tabs do
      Names.Add(T.GetValue<string>('name'));
    for var T: TJSONValue in Tabs do
    begin
      var Tn: string:= T.GetValue<string>('name');
      if IsShadow(Tn, Names) then
        Continue;
      var Sec: string:= SectionOf(pDoc, Tn);
      if Sec = '' then
      begin
        Res.Add('table ' + Tn);
        Continue;
      end;
      for var C: TJSONValue in T.GetValue<TJSONArray>('columns') do
      begin
        var Cn: string:= C.GetValue<string>('name');
        if not HasWord(Sec, Cn) then
          Res.Add(Tn + '.' + Cn);
      end;
    end;
    Result:= Res.ToArray;
  finally
    J.Free;
    Names.Free;
    Res.Free;
  end;
end;

function Show(const pItems: TArray<string>): string;
begin
  Result:= IntToStr(Length(pItems)) + ': ' + string.Join(' ', pItems);
end;

function ReadPage(const pRelative: string): string;
begin
  var Path: string:= TDLPaths.Repo(pRelative);
  Assert.IsTrue(TFile.Exists(Path), 'the page exists: ' + pRelative);
  Result:= TFile.ReadAllText(Path, TEncoding.UTF8).Replace(#13#10, #10);
end;

function DumpSchema(const pDb, pWork: string): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['schema', '--db', pDb, '--format', 'json'], pWork);
  Assert.AreEqual(0, R.ExitCode, 'schema exits 0: ' + R.StdErr);
  Result:= R.StdOut;
  var B: Integer:= Result.IndexOf('{');
  Result:= Result.Substring(B);
end;

{ The number after "(schema " in the first line of a page; 0 when the title states none. }
function TitleSchema(const pDoc: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pDoc.Substring(0, pDoc.IndexOf(#10)), '\(schema (\d+)\)');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else 0;
end;

procedure TDLV200SchemaDocGuardTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v200schemadoc');
  var Src: string:= FWork + '\src';
  Assert.IsTrue(ForceDirectories(Src), 'scratch folder made');
  TDLWorkDir.WriteAsciiCrlf(Src + '\U1.pas', UNIT_TEXT);
  var Db: string:= FWork + '\idx.sqlite';
  var R: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', Db], FWork);
  Assert.AreEqual(0, R.ExitCode, 'index exits 0: ' + R.StdErr);
  FIndexSchema:= DumpSchema(Db, FWork);
  var Repo: string:= FWork + '\repo.sqlite';
  R:= TDLEngine.Run(['repo', 'init', '--repo', Repo], FWork);
  Assert.AreEqual(0, R.ExitCode, 'repo init exits 0: ' + R.StdErr);
  FRepoSchema:= DumpSchema(Repo, FWork);
end;

procedure TDLV200SchemaDocGuardTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV200SchemaDocGuardTest.T1IndexDocCoversEveryTableAndColumn;
begin
  var G: TArray<string>:= Gaps(FIndexSchema, ReadPage(INDEX_PAGE));
  Assert.IsTrue(Length(G) = 0, 'not described in ' + INDEX_PAGE + ' -- ' + Show(G));
end;

procedure TDLV200SchemaDocGuardTest.T2RepoDocCoversEveryTableAndColumn;
begin
  var G: TArray<string>:= Gaps(FRepoSchema, ReadPage(REPO_PAGE));
  Assert.IsTrue(Length(G) = 0, 'not described in ' + REPO_PAGE + ' -- ' + Show(G));
end;

procedure TDLV200SchemaDocGuardTest.T3PagesStateTheLiveVersion;
begin
  var Live: Integer:= TJSONObject.ParseJSONValue(FIndexSchema).GetValue<Integer>('schema_version');
  Assert.AreEqual(Live, TitleSchema(ReadPage(INDEX_PAGE)), 'title of ' + INDEX_PAGE);
  var LiveRepo: Integer:= TJSONObject.ParseJSONValue(FRepoSchema).GetValue<Integer>('schema_version', 0);
  if LiveRepo = 0 then
    LiveRepo:= StrToInt(TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo('src\sql\DRagLint.FieldRepo.Schema.pas')), 'REPO_SCHEMA_VERSION = (\d+);').Groups[1].Value);
  Assert.AreEqual(LiveRepo, TitleSchema(ReadPage(REPO_PAGE)), 'title of ' + REPO_PAGE);
end;

procedure TDLV200SchemaDocGuardTest.T4NewTablesArePresent;
begin
  Assert.IsTrue(SectionOf(ReadPage(INDEX_PAGE), 'symbol_names') <> '', 'symbol_names has a section');
  Assert.IsTrue(SectionOf(ReadPage(REPO_PAGE), 'DL_DATASET_ORIGINS') <> '', 'DL_DATASET_ORIGINS has a section');
end;

procedure TDLV200SchemaDocGuardTest.T5ControlPlantedTable;
begin
  var Planted: string:= '{"tables":[{"name":"planted_zz_table","columns":[{"name":"c1"}]}]}';
  var G: TArray<string>:= Gaps(Planted, ReadPage(INDEX_PAGE));
  Assert.AreEqual('table planted_zz_table', string.Join(' ', G));
end;

procedure TDLV200SchemaDocGuardTest.T6ControlPlantedColumn;
begin
  var Planted: string:= '{"tables":[{"name":"files","columns":[{"name":"path"},{"name":"planted_zz_col"}]}]}';
  var G: TArray<string>:= Gaps(Planted, ReadPage(INDEX_PAGE));
  Assert.AreEqual('files.planted_zz_col', string.Join(' ', G));
end;

procedure TDLV200SchemaDocGuardTest.T7ControlColumnInWrongSection;
begin
  const DOC = '# t (schema 1)'#10'### alpha'#10'a1 a2'#10'### beta'#10'b1 a3'#10;
  var G: TArray<string>:= Gaps('{"tables":[{"name":"alpha","columns":[{"name":"a1"},{"name":"a2"},{"name":"b1"}]},{"name":"beta","columns":[{"name":"b1"},{"name":"a3"}]}]}', DOC);
  Assert.AreEqual('alpha.b1', string.Join(' ', G), 'b1 stands in the beta section only');
end;

procedure TDLV200SchemaDocGuardTest.T8ControlStaleVersion;
begin
  Assert.AreEqual(STALE_SCHEMA, TitleSchema('# Index DB Schema (schema 27)'#10'x'), 'the reader finds the number');
  Assert.AreNotEqual(TJSONObject.ParseJSONValue(FIndexSchema).GetValue<Integer>('schema_version'), STALE_SCHEMA, 'a title stating 27 would fail T3');
  Assert.AreEqual(0, TitleSchema('# no number'#10'x'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV200SchemaDocGuardTest);

end.
