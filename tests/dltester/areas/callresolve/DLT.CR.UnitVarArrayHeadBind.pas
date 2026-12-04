unit DLT.CR.UnitVarArrayHeadBind;

/// <summary>A unit-level array variable's element call binds through the element type.</summary>
/// <remarks>Twin of tests\callresolve\run_unit_var_array_head_bind.ps1 (5 checks -> 5 tests,
/// same expectations): GArr[1].K -> TLeaf.K, GOne.K -> TLeaf.K (control), GArr.K declines,
/// nothing binds to TOther.K, index exit 0. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_unit_var_array_head_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrUnitVarArrayHeadBindTest = class
  strict private
    FWork: string;
    FIndexExit: Integer;
    FRows: TDLSqlResult;
  public
    /// <summary>Indexes the fixture and reads the K call refs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index built (exit 0).</summary>
    [Test] procedure IndexBuilt;
    /// <summary>U1 GArr[1].K -> TLeaf.K.</summary>
    [Test] procedure ArrayElementBinds;
    /// <summary>U2 GOne.K -> TLeaf.K (control).</summary>
    [Test] procedure PlainVarControlBinds;
    /// <summary>U3 GArr.K declines (one row, no target).</summary>
    [Test] procedure WholeArrayDeclines;
    /// <summary>CONTROL: nothing binds to TOther.K.</summary>
    [Test] procedure NothingBindsToOther;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.WorkDir;

procedure TDLCrUnitVarArrayHeadBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('unitvararr', ['unitvararr\uUnitVarArr.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'u.sqlite');
  FIndexExit:= TCR.Index(Src, Db, FWork).ExitCode;
  FRows:= TCR.Sql(Db, FWork,
    'select r.receiver_text as rcv, s.qualified_name as target from refs r ' +
    'left join call_edges e on e.ref_id = r.id left join symbols s on s.id = e.target_symbol_id ' +
    'where r.kind = ''call'' and r.name_text = ''K''');
end;

procedure TDLCrUnitVarArrayHeadBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrUnitVarArrayHeadBindTest.IndexBuilt;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrUnitVarArrayHeadBindTest.ArrayElementBinds;
begin
  var T: TArray<string>:= TCR.Pick(FRows, 'rcv', 'GArr[1]', 'target');
  Assert.IsTrue((Length(T) = 1) and (T[0] = 'uUnitVarArr.TLeaf.K'), 'got=' + TCR.Show(T));
end;

procedure TDLCrUnitVarArrayHeadBindTest.PlainVarControlBinds;
begin
  var T: TArray<string>:= TCR.Pick(FRows, 'rcv', 'GOne', 'target');
  Assert.IsTrue((Length(T) = 1) and (T[0] = 'uUnitVarArr.TLeaf.K'), 'got=' + TCR.Show(T));
end;

procedure TDLCrUnitVarArrayHeadBindTest.WholeArrayDeclines;
begin
  var T: TArray<string>:= TCR.Pick(FRows, 'rcv', 'GArr', 'target');
  Assert.IsTrue((Length(T) = 1) and (T[0] = ''), 'got=' + TCR.Show(T));
end;

procedure TDLCrUnitVarArrayHeadBindTest.NothingBindsToOther;
begin
  Assert.IsTrue(FRows.RowCount > 0, 'positive control: the query returned rows');
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    Assert.IsFalse(FRows.Cell(I, 'target').Contains('TOther'), 'row ' + IntToStr(I) + ' target ' + FRows.Cell(I, 'target'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrUnitVarArrayHeadBindTest);

end.
