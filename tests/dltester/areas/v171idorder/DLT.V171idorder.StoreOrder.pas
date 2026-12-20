unit DLT.V171idorder.StoreOrder;

/// <summary>Row ids are not an order of the source: the same files stored in two orders give the same index content
/// and the same answers.</summary>
/// <remarks>Fixture tests\fixtures\v171\idorder: folders a\ and b\ declare the same unit uDup and the same form class
/// TFrmX, c\ uses them. FIRST.sqlite stores a, b, c; SECOND.sqlite stores b, a, c. A tie is decided by the file path, so
/// both databases answer a\. Before lane IDORDER each tie went to the lowest (or last) row id. P1 is the positive
/// control: the two databases do hold the files under different ids. Category v171idorder.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Two databases of one source that differ in the order of storing only.</summary>
  [TestFixture]
  [Category('v171idorder')]
  TDLV171StoreOrderTest = class
  strict private
    FFx: TC4Fx;
    procedure BuildDb(const pDb: string; const pFolders: array of string);
    function Ask(const pDb, pQuery: string): string;
    procedure SameRows(const pQuery, pWant: string);
    procedure SameAnswer(const pFirstFile, pSecondFile: string; const pArgs: array of string);
  public
    /// <summary>Stores the fixture twice, in two folder orders.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 (positive control): the two databases number the files differently.</summary>
    [Test] procedure P1_IdsDiffer;
    /// <summary>unit_uses.target_file_id of a unit name two files declare is the first path.</summary>
    [Test] procedure X1_UsesTarget;
    /// <summary>A call through that uses clause binds into the same file.</summary>
    [Test] procedure X2_CallTarget;
    /// <summary>A form class with no sibling .pas links to the first path.</summary>
    [Test] procedure X3_DfmLink;
    /// <summary>An ambiguous class name passed as a class reference names the first path.</summary>
    [Test] procedure X4_ClassRefArg;
    /// <summary>A name lookup lists the declarations by path.</summary>
    [Test] procedure X5_QueryName;
    /// <summary>A qualified-name lookup lists the declarations by path.</summary>
    [Test] procedure X6_QueryQName;
    /// <summary>The callers of a name are listed by path.</summary>
    [Test] procedure X7_FindCallers;
    /// <summary>query find --no-docs lists by path.</summary>
    [Test] procedure X8_Undocumented;
    /// <summary>query --kind --all lists by path.</summary>
    [Test] procedure X9_KindList;
    /// <summary>query find --decl-contains lists by path.</summary>
    [Test] procedure X10_DeclContains;
    /// <summary>top names the same sample declaration and breaks count ties by name.</summary>
    [Test] procedure X11_Top;
    /// <summary>graph breaks weight ties by path.</summary>
    [Test] procedure X12_Graph;
    /// <summary>find-deadcode lists by path.</summary>
    [Test] procedure X13_DeadCode;
    /// <summary>lint-all scans and reports the files by path.</summary>
    [Test] procedure X14_LintAll;
    /// <summary>uses-report follows a unit name two files declare into the first path.</summary>
    [Test] procedure X15_UsesReport;
    /// <summary>diff of the two databases finds no change.</summary>
    [Test] procedure X16_Diff;
    /// <summary>A call two used units can answer binds to the LAST unit of the uses list, as the compiler does (2.0), in either store order.</summary>
    [Test] procedure X17_AmbiguousCall;
    /// <summary>Resolved callers of one qualified name in two files are listed by path.</summary>
    [Test] procedure X18_ResolvedCallers;
    /// <summary>duplicate-interface-guid reports the later path and names the first.</summary>
    [Test] procedure X19_DuplicateGuid;
    /// <summary>dunitx-attribute-hygiene reports the empty fixtures of a file in source order.</summary>
    [Test] procedure X20_FixtureOrder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit;

const
  FIXTURE   = 'tests\fixtures\v171\idorder';
  FIRST_DB  = 'FIRST.sqlite';
  SECOND_DB = 'SECOND.sqlite';
  TAIL_LEN  = '10'; { characters of a path that tell a\uDup.pas from b\uDup.pas }
  TWIN_LEN  = '11'; { the same for \uTwin2.pas }
  SQL_FILE_IDS = 'SELECT group_concat(v, '','') AS v FROM (SELECT substr(path, -' + TAIL_LEN + ') AS v FROM files ORDER BY id)';  // dl:ok sql-injection-concat@983c -- TAIL_LEN is a compile-time const, no input reaches it
  SQL_TARGET   = 'SELECT substr(f.path, -' + TAIL_LEN + ') AS v FROM unit_uses u JOIN files f ON f.id = u.target_file_id ' +
    'WHERE u.unit_name = ''uDup''';
  SQL_CALL     = 'SELECT substr(f.path, -' + TAIL_LEN + ') AS v FROM call_edges c JOIN refs r ON r.id = c.ref_id ' +
    'JOIN symbols s ON s.id = c.target_symbol_id JOIN files f ON f.id = s.file_id WHERE r.name_text = ''Plain''';
  SQL_LAST_USED = 'SELECT substr(f.path, -' + TWIN_LEN + ') AS v FROM call_edges c JOIN refs r ON r.id = c.ref_id ' +
    'JOIN symbols s ON s.id = c.target_symbol_id JOIN files f ON f.id = s.file_id JOIN files u ON u.id = r.file_id WHERE c.confidence = ''certain'' ' +
    'AND r.name_text = ''Twin'' AND u.path LIKE ''%uTwinUser.pas''';
  SQL_DFM      = 'SELECT s.qualified_name AS v FROM dfm_objects d JOIN symbols s ON s.id = d.pas_symbol_id WHERE d.depth = 0';
  SQL_CLASSREF = 'SELECT s.qualified_name AS v FROM classref_args c JOIN symbols s ON s.id = c.class_symbol_id';

{ TDLV171StoreOrderTest }

procedure TDLV171StoreOrderTest.BuildDb(const pDb: string; const pFolders: array of string);
begin
  for var LFolder: string in pFolders do
    TTwinKit.Eng(FFx, ['index', FFx.P(LFolder), '--db', FFx.P(pDb), '--library-db', 'none']);
end;

procedure TDLV171StoreOrderTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v171idorder');
  FFx.CopyFixture(FIXTURE);
  BuildDb(FIRST_DB, ['a', 'b', 'c']);
  BuildDb(SECOND_DB, ['b', 'a', 'c']);
end;

procedure TDLV171StoreOrderTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ Column v of the one row pQuery answers in pDb. }
function TDLV171StoreOrderTest.Ask(const pDb, pQuery: string): string;
begin
  var LRows: TTwinRows:= TTwinKit.Sql(FFx, FFx.P(pDb), pQuery);
  Assert.AreEqual(1, LRows.Count, pDb + ': one row wanted for ' + pQuery);
  Result:= LRows.Cell(0, 'v');
end;

procedure TDLV171StoreOrderTest.SameRows(const pQuery, pWant: string);
begin
  Assert.AreEqual(pWant, Ask(FIRST_DB, pQuery), FIRST_DB);
  Assert.AreEqual(pWant, Ask(SECOND_DB, pQuery), SECOND_DB);
end;

{ The verb prints the same text for both databases, pFirstFile before pSecondFile. }
procedure TDLV171StoreOrderTest.SameAnswer(const pFirstFile, pSecondFile: string; const pArgs: array of string);
begin
  var LArgs: TArray<string>:= [];
  for var LArg: string in pArgs do LArgs:= LArgs + [LArg];
  var LFirst: string:= TTwinKit.Eng(FFx, LArgs + ['--db', FFx.P(FIRST_DB)]).StdOut;
  var LSecond: string:= TTwinKit.Eng(FFx, LArgs + ['--db', FFx.P(SECOND_DB)]).StdOut;
  LFirst := LFirst.Replace('\FIRST\', '\DB\').Replace(FIRST_DB, 'DB');
  LSecond:= LSecond.Replace('\SECOND\', '\DB\').Replace(SECOND_DB, 'DB');
  var LPos: Integer:= LFirst.IndexOf(pFirstFile);
  Assert.IsTrue(LPos >= 0, pFirstFile + ' is not in the answer: ' + LFirst);
  Assert.IsTrue(LFirst.IndexOf(pSecondFile) > LPos, pSecondFile + ' does not follow ' + pFirstFile + ': ' + LFirst);
  Assert.AreEqual(LFirst, LSecond);
end;

procedure TDLV171StoreOrderTest.P1_IdsDiffer;
begin
  Assert.AreNotEqual(Ask(FIRST_DB, SQL_FILE_IDS), Ask(SECOND_DB, SQL_FILE_IDS));
end;

procedure TDLV171StoreOrderTest.X1_UsesTarget;
begin
  SameRows(SQL_TARGET, 'a\uDup.pas');
end;

procedure TDLV171StoreOrderTest.X2_CallTarget;
begin
  SameRows(SQL_CALL, 'a\uDup.pas');
end;

procedure TDLV171StoreOrderTest.X3_DfmLink;
begin
  SameRows(SQL_DFM, 'uForma.TFrmX');
end;

procedure TDLV171StoreOrderTest.X4_ClassRefArg;
begin
  SameRows(SQL_CLASSREF, 'uForma.TPick');
end;

procedure TDLV171StoreOrderTest.X5_QueryName;
begin
  SameAnswer('a\uDup.pas', 'b\uDup.pas', ['query', '--name', 'TDup']);
end;

procedure TDLV171StoreOrderTest.X6_QueryQName;
begin
  SameAnswer('a\uDup.pas', 'b\uDup.pas', ['query', '--qname', 'uDup.TDup']);
end;

procedure TDLV171StoreOrderTest.X7_FindCallers;
begin
  SameAnswer('a\uCalla.pas', 'b\uCallb.pas', ['query', 'find-callers', '--name', 'Shared']);
end;

procedure TDLV171StoreOrderTest.X8_Undocumented;
begin
  SameAnswer('a\uDup.pas', 'b\uDup.pas', ['query', 'find', '--no-docs', '--kind', 'class']);
end;

procedure TDLV171StoreOrderTest.X9_KindList;
begin
  SameAnswer('a\uDup.pas', 'b\uDup.pas', ['query', '--kind', 'class', '--all']);
end;

procedure TDLV171StoreOrderTest.X10_DeclContains;
begin
  SameAnswer('a\uDup.pas', 'b\uDup.pas', ['query', 'find', '--decl-contains', 'class', '--kind', 'class']);
end;

procedure TDLV171StoreOrderTest.X11_Top;
begin
  SameAnswer('Shared', 'Take', ['top']);
end;

procedure TDLV171StoreOrderTest.X12_Graph;
begin
  SameAnswer('a', 'b', ['graph']);
end;

procedure TDLV171StoreOrderTest.X13_DeadCode;
begin
  SameAnswer('a\uCalla.pas', 'b\uCallb.pas', ['find-deadcode']);
end;

procedure TDLV171StoreOrderTest.X14_LintAll;
begin
  SameAnswer('a\\uDup.pas', 'b\\uDup.pas', ['lint-all', '--library-db', 'none', '--quiet', '--json']);
end;

procedure TDLV171StoreOrderTest.X15_UsesReport;
begin
  var LText: TArray<string>:= [];
  for var LDb: string in [FIRST_DB, SECOND_DB] do
  begin
    var LCsv: string:= FFx.P(LDb + '.csv');
    TTwinKit.Eng(FFx, ['uses-report', '--output', LCsv, '--db', FFx.P(LDb)]);
    LText:= LText + [TFile.ReadAllText(LCsv)];
  end;
  Assert.IsTrue(LText[0].Contains('uDup'), 'the report names uDup: ' + LText[0]);
  Assert.AreEqual(LText[0], LText[1]);
end;

procedure TDLV171StoreOrderTest.X16_Diff;
begin
  var LOut: string:= TTwinKit.Eng(FFx, ['diff', '--db', FFx.P(FIRST_DB), '--db', FFx.P(SECOND_DB), '--json']).StdOut;
  Assert.IsFalse(LOut.Contains('"change"'), 'one source, so no change: ' + LOut);
end;

procedure TDLV171StoreOrderTest.X17_AmbiguousCall;
begin
  SameRows(SQL_LAST_USED, '\uTwin2.pas');
end;

procedure TDLV171StoreOrderTest.X18_ResolvedCallers;
begin
  SameAnswer('a\uSame.pas', 'b\uSame.pas', ['query', 'find-callers', '--resolved', '--name', 'uTwin.Twin']);
end;

procedure TDLV171StoreOrderTest.X19_DuplicateGuid;
begin
  SameAnswer('b\\uGuid2.pas', 'IGuidOne in uGuid.pas', ['lint-all', '--library-db', 'none', '--quiet', '--json', '--rule', 'duplicate-interface-guid']);
end;

procedure TDLV171StoreOrderTest.X20_FixtureOrder;
begin
  SameAnswer('TEmptyOne', 'TEmptyFive', ['lint-all', '--library-db', 'none', '--quiet', '--json', '--rule', 'dunitx-attribute-hygiene']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171StoreOrderTest);

end.
