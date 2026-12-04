unit DLT.T2e2.FileFactsV25Tables;

/// <summary>The schema-25 tables dfm_properties and comment_facts exist with the specified columns, indexes and foreign-key actions, and a re-index of touched files exits 0 with the same file count and no table error.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (8 Checks -> 8 tests). The runner's -ExpectEmpty (stub producer) mode is not twinned: the producers are live. A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_file_facts_v25_tables.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fFileFactsV25TablesTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Vacuity: the fixture was indexed (at least 5 files).</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>T1: dfm_properties and comment_facts exist.</summary>
    [Test] procedure TablesExist;
    /// <summary>T2: dfm_properties columns match the spec.</summary>
    [Test] procedure DfmPropertiesColumns;
    /// <summary>T2: comment_facts columns match the spec.</summary>
    [Test] procedure CommentFactsColumns;
    /// <summary>T3: the five indexes exist.</summary>
    [Test] procedure FiveIndexesExist;
    /// <summary>T5: comment_facts file_id CASCADE, anchor_symbol_id SET NULL.</summary>
    [Test] procedure CommentFactsForeignKeys;
    /// <summary>T5: dfm_properties file_id CASCADE.</summary>
    [Test] procedure DfmPropertiesCascade;
    /// <summary>T4: re-index of touched files exits 0, no table error, same file count.</summary>
    [Test] procedure ReindexOfTouchedFilesClean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2e2.Common,
  System.StrUtils;

function ColumnsOf(const pDb, pTable: string): string;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, 'SELECT * FROM ' + pTable + ' LIMIT 0');  // dl:ok sql-injection-concat@82c8 -- REVIEWED 2026-12-03 DTEST2e-B: SELECT on a scratch test DB; the concatenated part is a fixed identifier or number chosen by this test
  Result:= string.Join(',', Q.Columns);
end;

function FileCount(const pDb: string): Integer;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, 'SELECT COUNT(*) AS n FROM files');
  Result:= -1;
  if Q.RowCount = 1 then
    Result:= StrToIntDef(Q.Cell(0, 'n'), -1);
end;

procedure TDLT2fFileFactsV25TablesTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('ffv25');
  var Fx: string:= TPath.Combine(FWork, 'facts');
  TDirectory.CreateDirectory(Fx);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\file-facts-149\facts'), '*', TSearchOption.soAllDirectories) do
    begin
      var Dest: string:= TPath.Combine(Fx, ExtractRelativePath(TDLPaths.Repo('tests\fixtures\file-facts-149\facts\'), F));
      TDirectory.CreateDirectory(ExtractFilePath(Dest));
      TFile.Copy(F, Dest, True);
    end;
  var Db: string:= TPath.Combine(FWork, 'facts.sqlite');
  var Rc1: Integer:= TT2e.Eng(['index', Fx, '--db', Db]).ExitCode;
  var Files1: Integer:= FileCount(Db);
  FO.Rec('FixtureIndexed', (Rc1 = 0) and (Files1 >= 5), 'rc=' + IntToStr(Rc1) + ' files=' + IntToStr(Files1));  // dl:ok magic-literal@ffb4 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var Tabs: TDLSqlResult:= TT2e.Sql(Db, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name IN (''dfm_properties'', ''comment_facts'') ORDER BY name');
  FO.Rec('TablesExist', (Tabs.RowCount = 2) and (Tabs.Cell(0, 'name') = 'comment_facts') and (Tabs.Cell(1, 'name') = 'dfm_properties'), 'rows=' + IntToStr(Tabs.RowCount));
  FO.Rec('DfmPropertiesColumns', ColumnsOf(Db, 'dfm_properties') = 'file_id,ordinal,object_ordinal,parent,depth,name,value_text,value_kind,start_line,start_col,end_line,end_col', ColumnsOf(Db, 'dfm_properties'));
  FO.Rec('CommentFactsColumns', ColumnsOf(Db, 'comment_facts') = 'file_id,ordinal,start_offset,end_offset,line,col,end_line,kind,text,anchor_kind,anchor_symbol_id', ColumnsOf(Db, 'comment_facts'));
  var Idx: TDLSqlResult:= TT2e.Sql(Db, 'SELECT name FROM sqlite_master WHERE type = ''index'' AND tbl_name IN (''dfm_properties'', ''comment_facts'') ORDER BY name');
  var IdxText: string:= '';
  for var I: Integer:= 0 to Idx.RowCount - 1 do
    IdxText:= IdxText + IfThen(IdxText = '', '', ',') + Idx.Cell(I, 'name');
  FO.Rec('FiveIndexesExist', IdxText = 'idx_comment_facts_anchor,idx_comment_facts_file,idx_dfm_properties_file,idx_dfm_properties_name,idx_dfm_properties_object', IdxText);
  var Ddl: TDLSqlResult:= TT2e.Sql(Db, 'SELECT name, sql FROM sqlite_master WHERE type = ''table'' AND name IN (''dfm_properties'', ''comment_facts'') ORDER BY name');
  var DdlText: string:= '';
  for var I: Integer:= 0 to Ddl.RowCount - 1 do
    DdlText:= DdlText + IfThen(DdlText = '', '', ' | ') + Ddl.Cell(I, 'name') + '=' + TRegEx.Replace(Ddl.Cell(I, 'sql'), '\s+', ' ');
  FO.Rec('CommentFactsForeignKeys', TRegEx.IsMatch(DdlText, 'comment_facts=.*file_id INTEGER NOT NULL REFERENCES files\(id\) ON DELETE CASCADE') and
    TRegEx.IsMatch(DdlText, 'comment_facts=.*anchor_symbol_id INTEGER REFERENCES symbols\(id\) ON DELETE SET NULL'), DdlText);
  FO.Rec('DfmPropertiesCascade', TRegEx.IsMatch(DdlText, 'dfm_properties=.*file_id INTEGER NOT NULL REFERENCES files\(id\) ON DELETE CASCADE'), DdlText);
  var Touched: Integer:= 0;
  for var F: string in TDirectory.GetFiles(Fx, '*', TSearchOption.soAllDirectories) do
    if (Touched < 3) and (F.EndsWith('.pas') or F.EndsWith('.dfm')) then  // dl:ok magic-literal@1053 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
      begin
        TFile.AppendAllText(F, #13#10);
        Inc(Touched);
      end;
  var Run2: TDLRunResult:= TT2e.Eng(['index', Fx, '--db', Db]);
  var Files2: Integer:= FileCount(Db);
  FO.Rec('ReindexOfTouchedFilesClean', (Run2.ExitCode = 0) and (Files2 = Files1) and not TRegEx.IsMatch(Run2.Both, '(?im)no such table|access violation|^\s*ERROR\b'),
    'rc=' + IntToStr(Run2.ExitCode) + ' files=' + IntToStr(Files2) + ' before=' + IntToStr(Files1));
end;

procedure TDLT2fFileFactsV25TablesTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fFileFactsV25TablesTest.FixtureIndexed;
begin
  FO.Expect('FixtureIndexed');
end;

procedure TDLT2fFileFactsV25TablesTest.TablesExist;
begin
  FO.Expect('TablesExist');
end;

procedure TDLT2fFileFactsV25TablesTest.DfmPropertiesColumns;
begin
  FO.Expect('DfmPropertiesColumns');
end;

procedure TDLT2fFileFactsV25TablesTest.CommentFactsColumns;
begin
  FO.Expect('CommentFactsColumns');
end;

procedure TDLT2fFileFactsV25TablesTest.FiveIndexesExist;
begin
  FO.Expect('FiveIndexesExist');
end;

procedure TDLT2fFileFactsV25TablesTest.CommentFactsForeignKeys;
begin
  FO.Expect('CommentFactsForeignKeys');
end;

procedure TDLT2fFileFactsV25TablesTest.DfmPropertiesCascade;
begin
  FO.Expect('DfmPropertiesCascade');
end;

procedure TDLT2fFileFactsV25TablesTest.ReindexOfTouchedFilesClean;
begin
  FO.Expect('ReindexOfTouchedFilesClean');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fFileFactsV25TablesTest);

end.
