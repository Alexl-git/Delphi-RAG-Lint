unit DLT.T5as5.BareFreeNoParent;

/// <summary>Twin of tests\callresolve\run_bare_free_no_parent.ps1: a bare Free inside a method of a class with no written parent
/// binds to the library's System.TObject.Free; the class(TObject) and typed-receiver controls too; a record method does not.</summary>
/// <remarks>5 checks -> 5 tests. Library DB (S5 redesign 2): the index runs with --library-db on the ONE scratch copy of the
/// platform library per DLTester process (DLT.T3s5b.Common TT3s5bLib.Path); the real library DB is never given to an engine.
/// The runner treats a missing library as FATAL (exit 2), so does the twin (every test fails). `sql --json` on a spawned lane
/// engine; the N1 "et is null" check reads an extra (external_target IS NULL) column because TDLSqlResult renders null as ''.
/// Fixture texts: fx\bf-*.txt. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_bare_free_no_parent.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5BareFreeNoParentTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure BareFreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Json,
  DLT.WorkDir,
  DLT.T3s5b.Common,
  DLT.T5as5.Common;

procedure TDLT5as5BareFreeNoParentTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT3s5bLib.Available then
    Exit;
  var Work: string:= TDLWorkDir.New('t5as5barefree');
  try
    var Cwd: string:= TPath.Combine(Work, 'cwd');
    TDirectory.CreateDirectory(Cwd);
    var Unit_: string:= TPath.Combine(Work, 'uF.pas');
    T5S5.PutFx('bf-uF.pas.txt', Unit_);
    T5S5.PutFx('bf-App.dpr.txt', TPath.Combine(Work, 'App.dpr'));
    var Db: string:= TPath.Combine(Work, 'App.sqlite');
    T5S5.Eng(['index', '--project', TPath.Combine(Work, 'App.dpr'), '--db', Db, '--library-db', TT3s5bLib.Path], Cwd);
    FRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
    var Text: string:= TFile.ReadAllText(Unit_);
    for var C: TArray<string> in [TArray<string>.Create('B1', 'bare, no written parent'), TArray<string>.Create('B2', 'bare, class(TObject) control'),
      TArray<string>.Create('B3', 'typed receiver control'), TArray<string>.Create('N1', '')] do
    begin
      var R: TDLSqlResult:= T5S5.Sql(Db, 'SELECT r.id, r.external_target AS et, r.symbol_id AS sid, (r.external_target IS NULL) AS etnull ' +
        'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''call'' AND r.name_text = ''Free'' AND r.start_line = ' +
        IntToStr(T5S5.MarkerLine(Text, C[0])) + ' AND f.path LIKE ''%\uF.pas''', Cwd);
      var Et: string:= (if R.RowCount > 0 then R.Cell(0, 'et') else '');
      var Detail: string:= Format('rows=%d et=%s', [R.RowCount, Et]);
      if C[0] = 'N1' then
        FRec.Add('N1  Free in a RECORD method has no TObject root -> no external target', (R.RowCount = 1) and (R.Cell(0, 'etnull') = '1'), Detail)
      else
        FRec.Add(C[0] + '  Free -> System.TObject.Free (' + C[1] + ')', (R.RowCount = 1) and SameText(Et, 'System.TObject.Free'), Detail);
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5BareFreeNoParentTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5BareFreeNoParentTest.BareFreeCheck(const pId: string);
begin
  if not TT3s5bLib.Available then
    Assert.Fail('FATAL: library DB not found: ' + TT3s5bLib.Source + ' (the runner exits 2)');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('BareFreeCheck', [
    'V the fixture index was built',
    'B1  Free -> System.TObject.Free (bare, no written parent)',
    'B2  Free -> System.TObject.Free (bare, class(TObject) control)',
    'B3  Free -> System.TObject.Free (typed receiver control)',
    'N1  Free in a RECORD method has no TObject root -> no external target']);
  TDUnitX.RegisterTestFixture(TDLT5as5BareFreeNoParentTest);

end.
