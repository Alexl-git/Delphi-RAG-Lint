unit DLT.T2a3.CallsPassNoSavepoint;

/// <summary>The calls pass must be the OUTERMOST transaction (1.41 IDX-HALFREAD nested it as a SAVEPOINT, which made
/// the pass quadratic): the nesting level the pass prints under DRAGLINT_PROFILE is 1 for an incremental index, for
/// `index --resolve-only`, and for the first index of a new DB; resolve-only ends 0 with the same rows.</summary>
/// <remarks>Twin of tests\autotest\run_calls_pass_no_savepoint_guard.ps1 (4 checks -> 4 tests, same expectations).
/// DRAGLINT_PROFILE=1 is set for the fixture's lifetime. Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_calls_pass_no_savepoint_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CallsPassNoSavepointTest = class
  strict private
    FWork: string;
    FOldProfile: string;
    FN1: Integer;
    FN2: Integer;
    FN4: Integer;
    FResolveCode: Integer;
    FRefs0: Integer;
    FRefs1: Integer;
    FEdges0: Integer;
    FEdges1: Integer;
    function Nesting(const pText: string): Integer;
    function Scalar(const pDb, pSql: string): Integer;
  public
    /// <summary>Indexes a 4-unit call ring, edits one unit, re-indexes, then runs --resolve-only.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and restores DRAGLINT_PROFILE.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>N1 positive control: an incremental index prints the nesting line at level 1.</summary>
    [Test] procedure N1IncrementalNestingOne;
    /// <summary>N2: --resolve-only runs the calls pass as the outermost transaction (RED before the fix: 2).</summary>
    [Test] procedure N2ResolveOnlyNestingOne;
    /// <summary>N3: --resolve-only ends 0 with the same resolved-ref and call-edge counts.</summary>
    [Test] procedure N3ResolveOnlySameRows;
    /// <summary>N4: the first index of a new DB runs the calls pass as the outermost transaction.</summary>
    [Test] procedure N4FirstIndexNestingOne;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine,
  DLT.Json,
  DLT.T2a3.Util,
  DLT.WorkDir;

const
  PROFILE_VAR = 'DRAGLINT_PROFILE';
  UNIT_COUNT = 4;

function TDLT2a3CallsPassNoSavepointTest.Nesting(const pText: string): Integer;
begin
  Result:= -1;
  var M: TMatch:= TRegEx.Match(pText, 'calls\s+transaction nesting (\d+)');
  if M.Success then
    Result:= M.Groups[1].Value.ToInteger;
end;

function TDLT2a3CallsPassNoSavepointTest.Scalar(const pDb, pSql: string): Integer;
begin
  var Raw: string:= TDLEngine.Run(['sql', '--db', pDb, '--json', '--limit', '5000', '--query', pSql], FWork).StdOut;
  var R: TDLSqlResult:= TDLJson.Sql(Raw.Substring(Raw.IndexOf('{')));
  Result:= R.Cell(0, 'n').ToInteger;
end;

procedure TDLT2a3CallsPassNoSavepointTest.SetupFixture;
begin
  FOldProfile:= GetEnvironmentVariable(PROFILE_VAR);
  SetEnvironmentVariable(PROFILE_VAR, '1');
  FWork:= TDLWorkDir.New('t2a3-nosavepoint');
  var Src: string:= TPath.Combine(FWork, 'src');
  for var I: Integer:= 1 to UNIT_COUNT do
  begin
    var J: Integer:= (if I < UNIT_COUNT then I + 1 else 1);
    TT2a3.Put(TPath.Combine(Src, Format('NestUnit%d.pas', [I])), [Format('unit NestUnit%d;', [I]), '', 'interface', '',
      Format('procedure Work%d(A: Integer);', [I]), '', 'implementation', '', Format('uses NestUnit%d;', [J]), '',
      Format('procedure Work%d(A: Integer);', [I]), 'begin',
      Format('  if A > 0 then begin Work%d(A - 1); Work%d(A - 1); end;', [I, J]), 'end;', '', 'end.']);
  end;
  var Db: string:= TPath.Combine(FWork, 'nest.sqlite');
  var C: Integer;
  FN4:= Nesting(TT2a3.Both(['index', Src, '--db', Db], FWork, C));
  var U1: string:= TPath.Combine(Src, 'NestUnit1.pas');
  TFile.AppendAllText(U1, #13#10 + '{ edited }' + #13#10, TEncoding.ASCII);
  FN1:= Nesting(TT2a3.Both(['index', Src, '--db', Db], FWork, C));
  FRefs0:= Scalar(Db, 'SELECT count(*) AS n FROM refs WHERE symbol_id IS NOT NULL');
  FEdges0:= Scalar(Db, 'SELECT count(*) AS n FROM call_edges');
  var Txt: string:= TT2a3.Both(['index', Src, '--db', Db, '--resolve-only'], FWork, FResolveCode);
  FN2:= Nesting(Txt);
  FRefs1:= Scalar(Db, 'SELECT count(*) AS n FROM refs WHERE symbol_id IS NOT NULL');
  FEdges1:= Scalar(Db, 'SELECT count(*) AS n FROM call_edges');
end;

procedure TDLT2a3CallsPassNoSavepointTest.TearDownFixture;
begin
  if FOldProfile = '' then
    SetEnvironmentVariable(PROFILE_VAR, nil)
  else
    SetEnvironmentVariable(PROFILE_VAR, PChar(FOldProfile));
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CallsPassNoSavepointTest.N1IncrementalNestingOne;
begin
  Assert.AreEqual(1, FN1, 'nesting');
end;

procedure TDLT2a3CallsPassNoSavepointTest.N2ResolveOnlyNestingOne;
begin
  Assert.AreEqual(1, FN2, 'nesting');
end;

procedure TDLT2a3CallsPassNoSavepointTest.N3ResolveOnlySameRows;
begin
  Assert.IsTrue((FRefs0 > 0) and (FEdges0 > 0), Format('setup resolved nothing (refs=%d edges=%d)', [FRefs0, FEdges0]));
  Assert.IsTrue((FResolveCode = 0) and (FRefs1 = FRefs0) and (FEdges1 = FEdges0),
    Format('exit=%d refs %d->%d edges %d->%d', [FResolveCode, FRefs0, FRefs1, FEdges0, FEdges1]));
end;

procedure TDLT2a3CallsPassNoSavepointTest.N4FirstIndexNestingOne;
begin
  Assert.AreEqual(1, FN4, 'nesting');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CallsPassNoSavepointTest);

end.
