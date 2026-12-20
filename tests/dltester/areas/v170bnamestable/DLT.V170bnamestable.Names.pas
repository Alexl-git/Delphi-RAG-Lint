unit DLT.V170bnamestable.Names;

/// <summary>1.71 NAMESTABLE: symbol_names holds every distinct symbols.name exactly (the store settles it
/// in the transaction that changes symbols, Migrate creates and fills it on an older index), and the Symbol Search SQL scans it instead of symbols for
/// the slow tiers -- with the rows of the single-scan reference (DLT.V170blibspeed2.SymbolSql) unchanged.</summary>
/// <remarks>No PowerShell runner: Delphi-only. The row-equality cases of BuildSymbolSql live in
/// DLT.V170blibspeed2.SymbolSql (Q1 / Q2 now run the names path); this unit pins the table itself, the fallback
/// statement for an index without the table, and the plugin's "no such table" test.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>symbol_names against SELECT DISTINCT name FROM symbols, through index, reindex and migration.</summary>
  [TestFixture]
  [Category('v170bnamestable')]
  TDLV170bNamesTableTest = class
  strict private
    FFx  : TC4Fx;
    FRoot: string;
    FLib : string;
    function Rows(const pDb, pSql: string): string;
    procedure IndexInto(const pRoot, pDb: string);
    procedure AssertNamesExact(const pDb, pWhat: string);
  public
    /// <summary>Writes two generated units and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A fresh index: symbol_names is exactly the distinct names of symbols.</summary>
    [Test] procedure N1_FreshIndexHoldsEveryDistinctName;
    /// <summary>A reindex after a rename, a removed routine and a deleted unit: still exact (no name left behind).</summary>
    [Test] procedure N2_ReindexKeepsTheNamesExact;
    /// <summary>An index without symbol_names (an older engine's): the next writer creates and fills it.</summary>
    [Test] procedure N3_WriterOpenAddsTheTableToAnOlderIndex;
    /// <summary>Without symbol_names the names statement fails with "no such table" (the plugin then asks
    /// BuildSymbolSql(.., False)) and the fallback statement still returns the reference rows.</summary>
    [Test] procedure N4_IndexWithoutTheTableTakesTheFallback;
    /// <summary>Symbols written by an engine that does not know symbol_names: the names statement refuses (the marker
    /// no longer matches), the fallback finds them, and the next writer settles the table.</summary>
    [Test] procedure N7_ForeignWriterIsNoticed;
    /// <summary>The shape: the slow tiers read symbol_names, the fallback never names it, starts-with needs neither.</summary>
    [Test] procedure N5_NamesInTheStatement;
    /// <summary>A text whose starts-with rows alone fill the list (the contains tiers are then skipped): both
    /// statements still return the single-scan reference rows.</summary>
    [Test] procedure N6_FullStartsWithSkipsTheContainsTiers;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DragLint.Plugin.SymbolRow,
  DLT.Process,
  DLT.T4ds1.Common,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  DropNames = 'DROP TABLE IF EXISTS symbol_names';
  DistinctNames = 'SELECT DISTINCT name FROM symbols ORDER BY name';
  TableNames    = 'SELECT name FROM symbol_names ORDER BY name';
  ManyRoutines  = 30;
  ManyPrefixed  = 120;
  SomeInside    = 6;

{ The PLUGIN170 single-scan statement with s.id as the last sort key (as DLT.V170blibspeed2.SymbolSql.ReferenceSql). }
function ReferenceSql(const pText: string; pMode: TSymbolMatchMode): string;

  function LikeChar(pCh: Char): string;
  begin
    if CharInSet(pCh, ['%', '_', '!']) then Result:= '!' + pCh
    else if pCh = '''' then Result:= ''''''
    else Result:= pCh;
  end;

var
  LText, LLike, LRaw, LGlob, LAnywhere, LPattern: string;
begin
  LText:= LowerCase(Trim(StringReplace(pText, '"', '', [rfReplaceAll])));
  if Length(LText) = 1 then pMode:= smmStarts;
  LLike:= '';
  LRaw:= StringReplace(LText, '''', '''''', [rfReplaceAll]);
  LAnywhere:= '%';
  LGlob:= '*';
  for var LCh: Char in LText do
  begin
    LLike:= LLike + LikeChar(LCh);
    LAnywhere:= LAnywhere + LikeChar(LCh) + '%';
    LGlob:= LGlob + (if CharInSet(LCh, ['a'..'z']) then UpperCase(LCh) else '[' + (if LCh = '''' then '''''' else LCh) + ']') + '*';
  end;
  case pMode of
    smmStarts  : LPattern:= LLike + '%';
    smmContains: LPattern:= '%' + LLike + '%';
  else
    LPattern:= LAnywhere;
  end;
  Result:= 'SELECT s.kind, s.name, s.qualified_name, f.path, s.start_line FROM symbols s JOIN files f ON f.id = s.file_id'
    + ' WHERE lower(s.name) LIKE ''' + LPattern + ''' ESCAPE ''!'''
    + ' ORDER BY CASE WHEN lower(s.name) = ''' + LRaw + ''' THEN 0'
    + ' WHEN lower(s.name) LIKE ''' + LLike + '%'' ESCAPE ''!'' THEN 1'
    + ' WHEN lower(s.name) LIKE ''%' + LLike + '%'' ESCAPE ''!'' THEN 2'
    + ' WHEN s.name GLOB ''' + LGlob + ''' THEN 3 ELSE 4 END, length(s.name), s.name, s.id'
    + ' LIMIT ' + IntToStr(SYMBOL_RESULT_CAP + 1);
end;

{ One generated unit: a routine per name, declared in the interface. }
procedure WriteUnit(const pPath, pUnit: string; const pNames: TArray<string>);
var
  Text: TStringBuilder;
begin
  Text:= TStringBuilder.Create;
  try
    Text.Append('unit ' + pUnit + ';'#13#10#13#10'interface'#13#10#13#10);
    for var N: string in pNames do Text.Append('procedure ' + N + ';'#13#10);
    Text.Append(#13#10'implementation'#13#10#13#10);
    for var N: string in pNames do Text.Append('procedure ' + N + ';'#13#10'begin'#13#10'end;'#13#10#13#10);
    Text.Append('end.'#13#10);
    TFile.WriteAllText(pPath, Text.ToString, TEncoding.ASCII);
  finally
    Text.Free;
  end;
end;

function UnitANames: TArray<string>;
begin
  Result:= ['OnlyInA', 'Shared', 'SHARED', 'CodeX', 'ObjectDefault'];
  for var I: Integer:= 1 to ManyRoutines do Result:= Result + [Format('Od%d', [I])];
end;

procedure TDLV170bNamesTableTest.SetupFixture;
begin
  FFx  := TC4Fx.Create('v170b-names');
  FRoot:= TPath.Combine(FFx.Work, 'lib');
  TDirectory.CreateDirectory(FRoot);
  WriteUnit(TPath.Combine(FRoot, 'NamesLibA.pas'), 'NamesLibA', UnitANames);
  WriteUnit(TPath.Combine(FRoot, 'NamesLibB.pas'), 'NamesLibB', ['OnlyInB', 'Shared', 'Od1', 'Xa_bY']);
  var Many: TArray<string>:= ['AxBxCxD'];
  for var I: Integer:= 1 to ManyPrefixed do Many:= Many + [Format('Abcd%d', [I])];
  for var I: Integer:= 1 to SomeInside do Many:= Many + [Format('XAbcd%d', [I])];
  WriteUnit(TPath.Combine(FRoot, 'NamesLibC.pas'), 'NamesLibC', Many);
  FLib:= TPath.Combine(FFx.Work, 'names.sqlite');
  IndexInto(FRoot, FLib);
end;

procedure TDLV170bNamesTableTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV170bNamesTableTest.IndexInto(const pRoot, pDb: string);
begin
  var R: TDLProcResult:= TT4S10.Eng(['index', pRoot, '--db', TT4fDb.Guard(pDb), '--platform', 'Win64'], FFx.Work);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

function TDLV170bNamesTableTest.Rows(const pDb, pSql: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Row: TArray<string> in TT4S10.SqlRows(pDb, pSql, FFx.Work) do Lines:= Lines + [string.Join('|', Row)];
  Result:= string.Join(#10, Lines);
end;

procedure TDLV170bNamesTableTest.AssertNamesExact(const pDb, pWhat: string);
begin
  var Want: string:= Rows(pDb, DistinctNames);
  Assert.AreNotEqual('', Want, pWhat + ': the index must hold symbols');
  Assert.AreEqual(Want, Rows(pDb, TableNames), False, pWhat + ': symbol_names = distinct symbols.name');
end;

procedure TDLV170bNamesTableTest.N1_FreshIndexHoldsEveryDistinctName;
begin
  AssertNamesExact(FLib, 'fresh index');
  Assert.AreEqual('1', Rows(FLib, 'SELECT count(*) FROM symbol_names WHERE name = ''Shared'''), 'one row per name');
  Assert.AreEqual('1', Rows(FLib, 'SELECT count(*) FROM symbol_names WHERE name = ''SHARED'''),
    'names differing in case are distinct (the sort key compares them binary)');
end;

procedure TDLV170bNamesTableTest.N2_ReindexKeepsTheNamesExact;
begin
  var Root: string:= TPath.Combine(FFx.Work, 'lib2');
  var Db  : string:= TPath.Combine(FFx.Work, 'names2.sqlite');
  TDirectory.CreateDirectory(Root);
  WriteUnit(TPath.Combine(Root, 'NamesLibA.pas'), 'NamesLibA', UnitANames);
  WriteUnit(TPath.Combine(Root, 'NamesLibB.pas'), 'NamesLibB', ['OnlyInB', 'Shared', 'Od1', 'Xa_bY']);
  IndexInto(Root, Db);
  AssertNamesExact(Db, 'before the edit');
  { OnlyInA renamed, CodeX removed; unit B (and with it OnlyInB, Xa_bY) deleted }
  var Edited: TArray<string>:= UnitANames;
  Edited[0]:= 'RenamedInA';
  Delete(Edited, 3, 1);
  WriteUnit(TPath.Combine(Root, 'NamesLibA.pas'), 'NamesLibA', Edited);
  TFile.Delete(TPath.Combine(Root, 'NamesLibB.pas'));
  IndexInto(Root, Db);
  AssertNamesExact(Db, 'after the edit');
  Assert.AreEqual('', Rows(Db, 'SELECT name FROM symbol_names WHERE name IN (''OnlyInA'', ''CodeX'', ''OnlyInB'', ''Xa_bY'')'),
    'no name of a removed symbol stays behind');
  Assert.AreEqual('RenamedInA', Rows(Db, 'SELECT name FROM symbol_names WHERE name = ''RenamedInA'''));
  Assert.AreEqual('Shared', Rows(Db, 'SELECT name FROM symbol_names WHERE name = ''Shared'''),
    'a name another symbol still carries stays');
end;

procedure TDLV170bNamesTableTest.N3_WriterOpenAddsTheTableToAnOlderIndex;
begin
  var Old: string:= TPath.Combine(FFx.Work, 'names-old.sqlite');
  TFile.Copy(FLib, Old, True);
  Assert.AreEqual(0, TT4.Exec(Old, DropNames));
  Assert.AreEqual('0', Rows(Old, 'SELECT count(*) FROM sqlite_master WHERE name LIKE ''symbol_names%'''), 'the copy is "older"');
  IndexInto(FRoot, Old);
  Assert.AreEqual('1', Rows(Old, 'SELECT count(*) FROM sqlite_master WHERE name LIKE ''symbol_names%'''),
    'the table, and no trigger');
  AssertNamesExact(Old, 'migrated index');
end;

procedure TDLV170bNamesTableTest.N4_IndexWithoutTheTableTakesTheFallback;
begin
  var Old: string:= TPath.Combine(FFx.Work, 'names-none.sqlite');
  TFile.Copy(FLib, Old, True);
  Assert.AreEqual(0, TT4.Exec(Old, DropNames));
  var R: TDLProcResult:= TT4S10.Eng(['sql', '--query', BuildSymbolSql('odx', smmAnywhere), '--db', Old, '--json'], FFx.Work);
  Assert.AreNotEqual(0, R.ExitCode, 'the names statement cannot run without the table');
  Assert.IsTrue(SymbolSqlNeedsFallback(R.Both), 'the plugin recognises the answer: ' + R.Both);
  Assert.IsFalse(SymbolSqlNeedsFallback('{"format":"sql/1","rows":[]}'), 'an answer is no fallback');
  for var M: TSymbolMatchMode in [smmAnywhere, smmContains, smmStarts] do
    for var T: string in ['od', 'odx', 'shared', 'a_b', 'zzz'] do
      Assert.AreEqual(Rows(FLib, BuildSymbolSql(T, M)), Rows(Old, BuildSymbolSql(T, M, False)), False,
        Format('fallback "%s" mode %d', [T, Ord(M)]));
end;

procedure TDLV170bNamesTableTest.N7_ForeignWriterIsNoticed;
begin
  var Db: string:= TPath.Combine(FFx.Work, 'names-foreign.sqlite');
  TFile.Copy(FLib, Db, True);
  Assert.AreEqual(0, TT4.Exec(Db, 'INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) ' +
    'SELECT file_id, kind, ''Qz_Foreign'', ''NamesLibA.Qz_Foreign'', 1, 1, 1, 1 FROM symbols LIMIT 1'));
  Assert.AreEqual('', Rows(Db, 'SELECT name FROM symbol_names WHERE name = ''Qz_Foreign'''), 'positive control: the table does not hold it');
  for var M: TSymbolMatchMode in [smmAnywhere, smmContains] do
    for var T: string in ['qfgn', 'z_', 'od', 'shared'] do { the bare INSERT wrote no trigrams: no 3-letter piece of the new name }
      Assert.AreEqual(Rows(Db, ReferenceSql(T, M)), Rows(Db, BuildSymbolSql(T, M, False)), False, Format('"%s" mode %d', [T, Ord(M)]));
  var R: TDLProcResult:= TT4S10.Eng(['sql', '--query', BuildSymbolSql('z_', smmContains), '--db', Db, '--json'], FFx.Work);
  Assert.AreNotEqual(0, R.ExitCode, 'the names statement refuses');
  Assert.IsTrue(SymbolSqlNeedsFallback(R.Both), 'the plugin recognises the refusal: ' + R.Both);
  Assert.Contains(Rows(Db, BuildSymbolSql('z_', smmContains, False)), 'Qz_Foreign');
  IndexInto(FRoot, Db);
  AssertNamesExact(Db, 'settled by the next writer');
end;

procedure TDLV170bNamesTableTest.N5_NamesInTheStatement;
begin
  Assert.Contains(BuildSymbolSql('abc', smmAnywhere), 'symbol_names', 'the letters-in-order tier');
  Assert.Contains(BuildSymbolSql('abc', smmContains), 'symbol_names', 'contains when its rarest trigram is common');
  Assert.Contains(BuildSymbolSql('ab', smmContains), 'symbol_names', 'two letters');
  Assert.DoesNotContain(BuildSymbolSql('abc', smmStarts), 'symbol_names', 'starts-with reads the name index');
  for var M: TSymbolMatchMode in [smmAnywhere, smmContains, smmStarts] do
    Assert.DoesNotContain(BuildSymbolSql('abc', M, False), 'symbol_names', 'the fallback');
end;

procedure TDLV170bNamesTableTest.N6_FullStartsWithSkipsTheContainsTiers;
begin
  var Full: Integer:= 0;
  for var M: TSymbolMatchMode in [smmAnywhere, smmContains, smmStarts] do
    for var T: string in ['abcd', 'abc', 'bcd', 'xabcd', 'abcd1', 'acd'] do
    begin
      var Want: string:= Rows(FLib, ReferenceSql(T, M));
      var What: string:= Format('"%s" mode %d', [T, Ord(M)]);
      Assert.AreEqual(Want, Rows(FLib, BuildSymbolSql(T, M)), False, What);
      Assert.AreEqual(Want, Rows(FLib, BuildSymbolSql(T, M, False)), False, What + ' (fallback)');
      if Length(Want.Split([#10])) = SYMBOL_RESULT_CAP + 1 then Inc(Full);
    end;
  Assert.IsTrue(Full > 0, 'some text must fill the list from its starts-with rows');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bNamesTableTest);

end.
