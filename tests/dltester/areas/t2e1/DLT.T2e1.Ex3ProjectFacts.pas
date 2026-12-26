unit DLT.T2e1.Ex3ProjectFacts;

/// <summary>EX3 project facts on tests\fixtures\ex3-facts-150: program symbol and parented program-level values, headerless .dpr program, DCC_Namespace project settings, routine-local const reads, dotted `is` type_use, and the call + member-access twin counted once by usages.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (16 Checks -> 16 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_ex3_project_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eEx3ProjectFactsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>E2a: Ex3App.dpr has a program symbol Ex3App (parent NULL).</summary>
    [Test] procedure E2aProgramSymbol;
    /// <summary>E2b: COne parented to the program, qualified Ex3App.COne.</summary>
    [Test] procedure E2bCOneParented;
    /// <summary>E2b: CPlain parented to the program.</summary>
    [Test] procedure E2bCPlainParented;
    /// <summary>E2b: GRun parented to the program.</summary>
    [Test] procedure E2bGRunParented;
    /// <summary>E2b: GCount parented to the program.</summary>
    [Test] procedure E2bGCountParented;
    /// <summary>E4a: a headerless .dpr gets program symbol Ex3Headerless from the file name.</summary>
    [Test] procedure E4aHeaderlessProgram;
    /// <summary>E4b: GBare parented to the headerless program.</summary>
    [Test] procedure E4bGBareParented;
    /// <summary>E3a: project_settings DCC_Namespace = Winapi;System.Win;Vcl;Data;System;Xml, the order the compiler searches (the platform group stands before the base group's names).</summary>
    [Test] procedure E3aNamespaceSetting;
    /// <summary>E3b control: a .dpr without a .dproj stores no setting.</summary>
    [Test] procedure E3bNoDprojNoSetting;
    /// <summary>C1 control: both unit symbols are kind unit, parent NULL.</summary>
    [Test] procedure C1UnitSymbolsUnchanged;
    /// <summary>E1a: CLocal is a const symbol parented to LocalSum.</summary>
    [Test] procedure E1aLocalConst;
    /// <summary>E1b: both CLocal reads are bound to it.</summary>
    [Test] procedure E1bLocalConstReadsBound;
    /// <summary>E7a: `is uEx3Types.TEx3Runner` emits ONE type_use TEx3Runner at col 31, qualifier left of it.</summary>
    [Test] procedure E7aDottedIsTypeUse;
    /// <summary>E7c control: bare `is TEx3Base` keeps its bare name_text.</summary>
    [Test] procedure E7cBareIsKeepsName;
    /// <summary>E5a: the GRun.Go span holds one call + one member-access row.</summary>
    [Test] procedure E5aCallPlusMemberAccessTwin;
    /// <summary>E5b: usages counts the twinned calls once (calls: 2 for 2 call sites).</summary>
    [Test] procedure E5bUsagesCountsOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  QUAL_AT = 20;
  QUAL_LEN = 10;

function FileLike(const pName: string): string;
begin
  Result:= 'f.path LIKE ''%\' + pName + '''';
end;

function RowsOf(const pDb, pQuery: string): TDLSqlResult;
begin
  Result:= TT2e.Sql(pDb, pQuery);
end;

function Cell(const pR: TDLSqlResult; pRow, pCol: Integer): string;
begin
  Result:= pR.Rows[pRow][pCol];
end;

function Parented(const pDb, pName, pProgId: string): Boolean;
begin
  var R: TDLSqlResult:= RowsOf(pDb, 'SELECT s.parent_id, s.qualified_name FROM symbols s JOIN files f ON f.id=s.file_id WHERE ' + FileLike('Ex3App.dpr') + ' AND s.name=''' + pName + '''');
  Result:= (R.RowCount = 1) and (Cell(R, 0, 0) = pProgId) and (Cell(R, 0, 1) = 'Ex3App.' + pName);
end;

procedure TDLT2eEx3ProjectFactsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('ex3facts');
  var Db: string:= TPath.Combine(FWork, 'ex3.sqlite');
  var Fx: string:= TDLPaths.Repo('tests\fixtures\ex3-facts-150');
  Assert.AreEqual(0, TT2e.Idx(Fx, Db).ExitCode, 'fixture index exit');
  var P: TDLSqlResult:= RowsOf(Db, 'SELECT s.id, s.kind, s.parent_id FROM symbols s JOIN files f ON f.id=s.file_id WHERE ' + FileLike('Ex3App.dpr') + ' AND s.name=''Ex3App''');
  FO.Rec('E2aProgramSymbol', (P.RowCount = 1) and (Cell(P, 0, 1) = 'program') and (Cell(P, 0, 2) = ''), 'rows=' + IntToStr(P.RowCount));
  var ProgId: string:= if P.RowCount = 1 then Cell(P, 0, 0) else '-1';
  FO.Rec('E2bCOneParented', Parented(Db, 'COne', ProgId), 'COne');
  FO.Rec('E2bCPlainParented', Parented(Db, 'CPlain', ProgId), 'CPlain');
  FO.Rec('E2bGRunParented', Parented(Db, 'GRun', ProgId), 'GRun');
  FO.Rec('E2bGCountParented', Parented(Db, 'GCount', ProgId), 'GCount');
  var H: TDLSqlResult:= RowsOf(Db, 'SELECT s.id, s.kind, s.start_line FROM symbols s JOIN files f ON f.id=s.file_id WHERE ' + FileLike('Ex3Headerless.dpr') + ' AND s.name=''Ex3Headerless''');
  FO.Rec('E4aHeaderlessProgram', (H.RowCount = 1) and (Cell(H, 0, 1) = 'program'), 'rows=' + IntToStr(H.RowCount));
  var HId: string:= if H.RowCount = 1 then Cell(H, 0, 0) else '-1';
  var G: TDLSqlResult:= RowsOf(Db, 'SELECT s.parent_id FROM symbols s JOIN files f ON f.id=s.file_id WHERE ' + FileLike('Ex3Headerless.dpr') + ' AND s.name=''GBare''');
  FO.Rec('E4bGBareParented', (G.RowCount = 1) and (Cell(G, 0, 0) = HId), 'rows=' + IntToStr(G.RowCount));
  var Ns: TDLSqlResult:= RowsOf(Db, 'SELECT ps.value FROM project_settings ps JOIN files f ON f.id=ps.file_id WHERE ' + FileLike('Ex3App.dpr') + ' AND ps.setting=''DCC_Namespace'' ORDER BY ps.ordinal');
  var Got: string:= '';
  for var I: Integer:= 0 to Ns.RowCount - 1 do
    Got:= Got + (if I = 0 then '' else ';') + Cell(Ns, I, 0);
  FO.Rec('E3aNamespaceSetting', Got = 'Winapi;System.Win;Vcl;Data;System;Xml', 'got=[' + Got + ']');
  var Hn: TDLSqlResult:= RowsOf(Db, 'SELECT count(*) FROM project_settings ps JOIN files f ON f.id=ps.file_id WHERE ' + FileLike('Ex3Headerless.dpr'));
  FO.Rec('E3bNoDprojNoSetting', (Hn.RowCount = 1) and (Cell(Hn, 0, 0) = '0'), 'rows=' + IntToStr(Hn.RowCount));
  var U: TDLSqlResult:= RowsOf(Db, 'SELECT count(*) FROM symbols WHERE kind=''unit'' AND parent_id IS NULL AND name IN (''uEx3Types'',''uEx3Local'')');
  FO.Rec('C1UnitSymbolsUnchanged', (U.RowCount = 1) and (Cell(U, 0, 0) = '2'), 'rows=' + IntToStr(U.RowCount));
  var C: TDLSqlResult:= RowsOf(Db, 'SELECT s.id, s.kind, p.name FROM symbols s JOIN symbols p ON p.id=s.parent_id WHERE s.name=''CLocal''');
  FO.Rec('E1aLocalConst', (C.RowCount = 1) and (Cell(C, 0, 1) = 'const') and (Cell(C, 0, 2) = 'LocalSum'), 'rows=' + IntToStr(C.RowCount));
  var CId: string:= if C.RowCount = 1 then Cell(C, 0, 0) else '-1';
  var Cr: TDLSqlResult:= RowsOf(Db, 'SELECT count(*) FROM refs WHERE name_text=''CLocal'' AND kind=''read'' AND symbol_id=' + CId);  // dl:ok sql-injection-concat@0847 -- REVIEWED 2026-12-03 DTEST2e: test SQL on a scratch fixture DB; CId is a numeric symbol id read back from that DB
  FO.Rec('E1bLocalConstReadsBound', (Cr.RowCount = 1) and (Cell(Cr, 0, 0) = '2'), 'rows=' + IntToStr(Cr.RowCount));
  var T: TDLSqlResult:= RowsOf(Db, 'SELECT r.name_text, r.symbol_id, r.start_col FROM refs r JOIN files f ON f.id=r.file_id WHERE ' + FileLike('uEx3Local.pas') + ' AND r.kind=''type_use'' AND r.start_line=23');
  var Line23: string:= TFile.ReadAllLines(TPath.Combine(Fx, 'uEx3Local.pas'))[22];
  FO.Rec('E7aDottedIsTypeUse', (T.RowCount = 1) and (Cell(T, 0, 0) = 'TEx3Runner') and (Cell(T, 0, 2) = '31') and (Line23.Substring(QUAL_AT, QUAL_LEN) = 'uEx3Types.'), 'rows=' + IntToStr(T.RowCount));
  var B: TDLSqlResult:= RowsOf(Db, 'SELECT r.name_text FROM refs r JOIN files f ON f.id=r.file_id WHERE ' + FileLike('uEx3Local.pas') + ' AND r.kind=''type_use'' AND r.start_line=24');
  FO.Rec('E7cBareIsKeepsName', (B.RowCount = 1) and (Cell(B, 0, 0) = 'TEx3Base'), 'rows=' + IntToStr(B.RowCount));
  var Tw: TDLSqlResult:= RowsOf(Db, 'SELECT r.kind FROM refs r JOIN files f ON f.id=r.file_id WHERE ' + FileLike('Ex3App.dpr') + ' AND r.start_line=18 AND r.start_col=8 ORDER BY r.kind');
  var Kinds: string:= '';
  for var J: Integer:= 0 to Tw.RowCount - 1 do
    Kinds:= Kinds + (if J = 0 then '' else ',') + Cell(Tw, J, 0);
  FO.Rec('E5aCallPlusMemberAccessTwin', Kinds = 'call,member-access', 'kinds=' + Kinds);
  var Us: string:= TT2e.Eng(['usages', '--name', 'Go', '--db', Db]).Both;
  FO.Rec('E5bUsagesCountsOnce', TRegEx.IsMatch(Us, 'calls:\s*2\b'), Us);
end;

procedure TDLT2eEx3ProjectFactsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eEx3ProjectFactsTest.E2aProgramSymbol;
begin
  FO.Expect('E2aProgramSymbol');
end;

procedure TDLT2eEx3ProjectFactsTest.E2bCOneParented;
begin
  FO.Expect('E2bCOneParented');
end;

procedure TDLT2eEx3ProjectFactsTest.E2bCPlainParented;
begin
  FO.Expect('E2bCPlainParented');
end;

procedure TDLT2eEx3ProjectFactsTest.E2bGRunParented;
begin
  FO.Expect('E2bGRunParented');
end;

procedure TDLT2eEx3ProjectFactsTest.E2bGCountParented;
begin
  FO.Expect('E2bGCountParented');
end;

procedure TDLT2eEx3ProjectFactsTest.E4aHeaderlessProgram;
begin
  FO.Expect('E4aHeaderlessProgram');
end;

procedure TDLT2eEx3ProjectFactsTest.E4bGBareParented;
begin
  FO.Expect('E4bGBareParented');
end;

procedure TDLT2eEx3ProjectFactsTest.E3aNamespaceSetting;
begin
  FO.Expect('E3aNamespaceSetting');
end;

procedure TDLT2eEx3ProjectFactsTest.E3bNoDprojNoSetting;
begin
  FO.Expect('E3bNoDprojNoSetting');
end;

procedure TDLT2eEx3ProjectFactsTest.C1UnitSymbolsUnchanged;
begin
  FO.Expect('C1UnitSymbolsUnchanged');
end;

procedure TDLT2eEx3ProjectFactsTest.E1aLocalConst;
begin
  FO.Expect('E1aLocalConst');
end;

procedure TDLT2eEx3ProjectFactsTest.E1bLocalConstReadsBound;
begin
  FO.Expect('E1bLocalConstReadsBound');
end;

procedure TDLT2eEx3ProjectFactsTest.E7aDottedIsTypeUse;
begin
  FO.Expect('E7aDottedIsTypeUse');
end;

procedure TDLT2eEx3ProjectFactsTest.E7cBareIsKeepsName;
begin
  FO.Expect('E7cBareIsKeepsName');
end;

procedure TDLT2eEx3ProjectFactsTest.E5aCallPlusMemberAccessTwin;
begin
  FO.Expect('E5aCallPlusMemberAccessTwin');
end;

procedure TDLT2eEx3ProjectFactsTest.E5bUsagesCountsOnce;
begin
  FO.Expect('E5bUsagesCountsOnce');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eEx3ProjectFactsTest);

end.
