unit DLT.CR.WithCallHeadBind;

/// <summary>A call head inside a `with` (`with H do Names().FLeaf`, `with H do Names().Make(1)`) is typed
/// through the with target; `H.Names().FLeaf` without a with is the control; a with over an unindexed type
/// leaves the member unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_with_call_head_bind.ps1 (5 checks -> 5 tests, same
/// expectations). The embedded fixture was extracted verbatim to tests\callresolve\fixtures\withcallhead.
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_with_call_head_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrWithCallHeadBindTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FDbBuilt: Boolean;
    function RefAt(const pMarker, pKind, pName: string): TArray<TArray<string>>;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>W1 with H do Names().FLeaf binds uW.TLeaf.FLeaf.</summary>
    [Test] procedure W1WithCallHeadFieldBinds;
    /// <summary>W2 with H do Names().Make(1) binds uW.TLeaf.Make with a call edge.</summary>
    [Test] procedure W2WithCallHeadMethodBinds;
    /// <summary>C1 H.Names().FLeaf (no with) binds uW.TLeaf.FLeaf.</summary>
    [Test] procedure C1WithoutWithControlBinds;
    /// <summary>N1 with U (unindexed) do Names().FLeaf stays unbound.</summary>
    [Test] procedure N1UnindexedWithTargetStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrWithCallHeadBindTest.RefAt(const pMarker, pKind, pName: string): TArray<TArray<string>>;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSrc, 'uW.pas'));
  var Ln: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '$') then
    begin
      Ln:= I + 1;
      Break;
    end;
  Assert.IsTrue(Ln > 0, 'no marker ' + pMarker);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.receiver_text AS rt, r.receiver_type_text AS rtt, s.qualified_name AS sq, ' +
    '(SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id) AS tq ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln) +
    ' AND f.path LIKE ''%\uW.pas''');
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [[R.Cell(I, 'sq'), R.Cell(I, 'tq'), R.Cell(I, 'rt'), R.Cell(I, 'rtt')]];
end;

procedure TDLCrWithCallHeadBindTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('withcallhead');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F: string in TDirectory.GetFiles(TCR.Fixture('withcallhead')) do
    TDLWorkDir.CopyInto(F, FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FSrc, 'App.dpr'), '--db', FDb], FWork);
  FDbBuilt:= TFile.Exists(FDb);
end;

procedure TDLCrWithCallHeadBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrWithCallHeadBindTest.IndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, FDb);
end;

procedure TDLCrWithCallHeadBindTest.W1WithCallHeadFieldBinds;
begin
  var R: TArray<TArray<string>>:= RefAt('W1', 'member-access', 'FLeaf');
  Assert.IsTrue((Length(R) = 1) and (R[0][0] = 'uW.TLeaf.FLeaf'), 'rows=' + IntToStr(Length(R)) + (if Length(R) > 0 then ' sq=' + R[0][0] else ''));
end;

procedure TDLCrWithCallHeadBindTest.W2WithCallHeadMethodBinds;
begin
  var R: TArray<TArray<string>>:= RefAt('W2', 'call', 'Make');
  Assert.IsTrue((Length(R) = 1) and (R[0][1] = 'uW.TLeaf.Make'), 'rows=' + IntToStr(Length(R)) + (if Length(R) > 0 then ' tq=' + R[0][1] else ''));
end;

procedure TDLCrWithCallHeadBindTest.C1WithoutWithControlBinds;
begin
  var R: TArray<TArray<string>>:= RefAt('C1', 'member-access', 'FLeaf');
  Assert.IsTrue((Length(R) = 1) and (R[0][0] = 'uW.TLeaf.FLeaf'), 'rows=' + IntToStr(Length(R)) + (if Length(R) > 0 then ' sq=' + R[0][0] else ''));
end;

procedure TDLCrWithCallHeadBindTest.N1UnindexedWithTargetStaysUnbound;
begin
  var R: TArray<TArray<string>>:= RefAt('N1', 'member-access', 'FLeaf');
  Assert.IsTrue((Length(R) = 1) and (R[0][0] = ''), 'rows=' + IntToStr(Length(R)) + (if Length(R) > 0 then ' sq=' + R[0][0] else ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrWithCallHeadBindTest);

end.
