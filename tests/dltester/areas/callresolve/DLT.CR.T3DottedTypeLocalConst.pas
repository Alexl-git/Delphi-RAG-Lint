unit DLT.CR.T3DottedTypeLocalConst;

/// <summary>T3 G4: a unit-qualified type_use (`V: uT3Types.TT3Runner`) binds the named unit's type, a
/// routine-local typed const receiver (`CLocal.Alpha`) binds its record member, and a dotted name that is
/// no unit (`NoSuchUnit.TT3Rec`, `TT3Rec.TT3Rec`) stays unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_t3_dotted_type_local_const.ps1. The old runner has 1 Check line
/// (inside Expect) executing 10 times; this twin makes 10 tests, one per executed check (10 checks ->
/// 10 tests). Fixture tests\fixtures\t3-g4-150. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_t3_dotted_type_local_const.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrT3DottedTypeLocalConstTest = class
  strict private
    FWork: string;
    FLines: TArray<string>;
    FKind: TArray<string>;
    FName: TArray<string>;
    FLine: TArray<string>;
    FCol: TArray<string>;
    FQName: TArray<string>;
    function At(const pMark, pText, pKind, pName: string): string;
  public
    /// <summary>Indexes the fixture and reads the type_use / member-access refs of uT3Use.pas once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The ref of the given kind and name at the text found on the marked line binds the expected symbol.</summary>
    /// <param name="pMark">Text locating the fixture line.</param>
    /// <param name="pText">Text whose tail is the ref (column derived from it).</param>
    /// <param name="pKind">Ref kind.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pWant">Expected qualified name, 'NULL' for an unbound ref.</param>
    [Test]
    [TestCase('D1', 'V: uT3Types.TT3Runner,uT3Types.TT3Runner,type_use,TT3Runner,uT3Types.TT3Runner')]
    [TestCase('D2', 'Y: uT3Use.TT3Runner,uT3Use.TT3Runner,type_use,TT3Runner,uT3Use.TT3Runner')]
    [TestCase('L1', 'CLocal.Alpha,CLocal.Alpha,member-access,Alpha,uT3Types.TT3Rec.Alpha')]
    [TestCase('L2', 'CLocal.Beta,CLocal.Beta,member-access,Beta,uT3Types.TT3Rec.Beta')]
    [TestCase('L3', 'COuter.Alpha,COuter.Alpha,member-access,Alpha,uT3Types.TT3Rec.Alpha')]
    [TestCase('C1', 'W: TT3Runner,W: TT3Runner,type_use,TT3Runner,uT3Use.TT3Runner')]
    [TestCase('C2', 'R.Alpha,R.Alpha,member-access,Alpha,uT3Types.TT3Rec.Alpha')]
    [TestCase('C3', 'CUnit.Beta,CUnit.Beta,member-access,Beta,uT3Types.TT3Rec.Beta')]
    [TestCase('N1', 'X: NoSuchUnit.TT3Rec,NoSuchUnit.TT3Rec,type_use,TT3Rec,NULL')]
    [TestCase('N2', 'Z: TT3Rec.TT3Rec,TT3Rec.TT3Rec,type_use,TT3Rec,NULL')]
    procedure Expect(const pMark, pText, pKind, pName, pWant: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function TDLCrT3DottedTypeLocalConstTest.At(const pMark, pText, pKind, pName: string): string;
begin
  var Ln: Integer:= 0;
  for var I: Integer:= 0 to High(FLines) do
    if FLines[I].Contains(pMark) then
    begin
      Ln:= I + 1;
      Break;
    end;
  if Ln = 0 then
    Exit('NO-LINE');
  var Col: Integer:= FLines[Ln - 1].IndexOf(pText) + (Length(pText) - Length(pName)) + 1;
  var Hits: Integer:= 0;
  var Hit: Integer:= -1;
  for var I: Integer:= 0 to High(FKind) do
    if (FKind[I] = pKind) and (FName[I] = pName) and (FLine[I] = IntToStr(Ln)) and (FCol[I] = IntToStr(Col)) then
    begin
      Inc(Hits);
      Hit:= I;  // dl:ok index-possibly-out-of-range@fbe6 -- REVIEWED 2026-12-03 DTEST1a-3: index comes from a fixture table of known size; a miss fails the test
    end;
  if Hits <> 1 then
    Exit('ROWS=' + IntToStr(Hits) + '@' + IntToStr(Ln) + ':' + IntToStr(Col));
  Result:= if FQName[Hit] = '' then 'NULL' else FQName[Hit];
end;

procedure TDLCrT3DottedTypeLocalConstTest.SetupFixture;
begin
  var Src: string;
  FWork:= TDLWorkDir.New('t3g4');
  Src:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\t3-g4-150'), '*.pas') do
    TDLWorkDir.CopyInto(F, Src);
  var Db: string:= TPath.Combine(FWork, 't3.sqlite');
  TCR.Index(Src, Db, FWork);
  FLines:= TFile.ReadAllLines(TDLPaths.Repo('tests\fixtures\t3-g4-150\uT3Use.pas'));
  var R: TDLSqlResult:= TCR.Sql(Db, FWork,
    'select r.kind as k, r.name_text as n, r.start_line as l, r.start_col as c, s.qualified_name as q from refs r ' +
    'join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id ' +
    'where f.path like ''%uT3Use.pas'' and r.kind in (''type_use'',''member-access'')');
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    FKind:= FKind + [R.Cell(I, 'k')];
    FName:= FName + [R.Cell(I, 'n')];
    FLine:= FLine + [R.Cell(I, 'l')];
    FCol:= FCol + [R.Cell(I, 'c')];
    FQName:= FQName + [R.Cell(I, 'q')];
  end;
end;

procedure TDLCrT3DottedTypeLocalConstTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrT3DottedTypeLocalConstTest.Expect(const pMark, pText, pKind, pName, pWant: string);
const
  MIN_REFS = 10;
begin
  Assert.IsTrue(Length(FKind) >= MIN_REFS, 'positive control: only ' + IntToStr(Length(FKind)) + ' refs read');
  var Got: string:= At(pMark, pText, pKind, pName);
  Assert.IsTrue(Got = pWant, pText + ' -> ' + Got);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrT3DottedTypeLocalConstTest);

end.
