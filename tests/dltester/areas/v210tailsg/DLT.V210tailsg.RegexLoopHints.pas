unit DLT.V210tailsg.RegexLoopHints;

/// <summary>2.1 TAILS21G (INT21 lint tail): the regex-created-in-loop hints on lines merged in 2.1 are gone. Each
/// of the six units builds its TRegEx once before the loop; the finding count of the rule over those six files is 0
/// (13 on the base: TaintRules 5, V154.DFM 3, SqlDdl 2, ArgumentName 1, NumFacts 1, SqlQuery 1).</summary>
/// <remarks>The files are linted as copies in the work folder so this repository's lint config (it excludes whole
/// folders) cannot hide a finding. A planted unit proves the rule still fires in the same harness (control).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>No regex-created-in-loop finding in the six units.</summary>
  [TestFixture]
  [Category('v210tailsg')]
  TDLV210RegexLoopHintsTest = class
  strict private
    FFx: TC4Fx;
    FControlDone: Boolean;
    function Hits(const pRepoRel: string): Integer;
    function CountRule(const pJson: string): Integer;
  public
    /// <summary>Creates the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: a TRegEx.IsMatch call inside a loop is reported.</summary>
    [Test] procedure C1_PlantedLoopIsReported;
    /// <summary>TaintRules: no finding.</summary>
    [Test] procedure R1_TaintRules;
    /// <summary>V154.DFM: no finding.</summary>
    [Test] procedure R2_V154Dfm;
    /// <summary>V210.ArgumentName: no finding.</summary>
    [Test] procedure R3_ArgumentName;
    /// <summary>V210.NumFacts: no finding.</summary>
    [Test] procedure R4_NumFacts;
    /// <summary>V210.SqlDdl: no finding.</summary>
    [Test] procedure R5_SqlDdl;
    /// <summary>V210.SqlQuery: no finding.</summary>
    [Test] procedure R6_SqlQuery;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4fS10.Common;

const
  Planted = 'unit Planted;'#13#10'interface'#13#10'implementation'#13#10'uses System.RegularExpressions;'#13#10 +
    'procedure P(const L: TArray<string>);'#13#10'begin'#13#10'  for var S: string in L do'#13#10 +
    '    if TRegEx.IsMatch(S, ''a+b'') then Exit;'#13#10'end;'#13#10'end.'#13#10;

procedure TDLV210RegexLoopHintsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v210-tailsg-rx');
end;

procedure TDLV210RegexLoopHintsTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV210RegexLoopHintsTest.Hits(const pRepoRel: string): Integer;
begin
  var Copy: string:= TPath.Combine(FFx.Work, TPath.GetFileName(pRepoRel));
  TFile.Copy(TDLPaths.Repo(pRepoRel), Copy, True);
  { positive control, once per fixture: the planted loop is counted by the very same lint call and counter, so a 0 below is a clean file }
  if not FControlDone then
  begin
    var Planted_: string:= TPath.Combine(FFx.Work, 'Control.pas');
    TFile.WriteAllText(Planted_, Planted, TEncoding.ASCII);
    Assert.IsTrue(CountRule(TT4S10.Eng(['lint', Planted_, '--rule', 'regex-created-in-loop', '--json'], FFx.Work).StdOut) >= 1,
      'control: the planted loop is counted');
    FControlDone:= True;
  end;
  var R: TDLProcResult:= TT4S10.Eng(['lint', Copy, '--rule', 'regex-created-in-loop', '--json'], FFx.Work);
  Assert.IsTrue(R.StdOut.TrimLeft.StartsWith('['), 'control: the answer is a JSON array, not an empty output: ' + R.Both);
  Result:= CountRule(R.StdOut);
end;

function TDLV210RegexLoopHintsTest.CountRule(const pJson: string): Integer;
begin
  Result:= 0;
  var P: Integer:= Pos('"regex-created-in-loop"', pJson);
  while P > 0 do
  begin
    Inc(Result);
    P:= Pos('"regex-created-in-loop"', pJson, P + 1);
  end;
end;

procedure TDLV210RegexLoopHintsTest.C1_PlantedLoopIsReported;
begin
  var Path: string:= TPath.Combine(FFx.Work, 'Planted.pas');
  TFile.WriteAllText(Path, Planted, TEncoding.ASCII);
  var R: TDLProcResult:= TT4S10.Eng(['lint', Path, '--rule', 'regex-created-in-loop', '--json'], FFx.Work);
  Assert.Contains(R.StdOut, 'regex-created-in-loop', R.Both);
end;

procedure TDLV210RegexLoopHintsTest.R1_TaintRules;
begin
  Assert.AreEqual(0, Hits('src\lint\DRagLint.Lint.TaintRules.pas'));
end;

procedure TDLV210RegexLoopHintsTest.R2_V154Dfm;
begin
  Assert.AreEqual(0, Hits('src\lint\v154\DRagLint.V154.DFM.pas'));
end;

procedure TDLV210RegexLoopHintsTest.R3_ArgumentName;
begin
  Assert.AreEqual(0, Hits('src\lint\v210\DRagLint.V210.ArgumentName.pas'));
end;

procedure TDLV210RegexLoopHintsTest.R4_NumFacts;
begin
  Assert.AreEqual(0, Hits('src\lint\v210\DRagLint.V210.NumFacts.pas'));
end;

procedure TDLV210RegexLoopHintsTest.R5_SqlDdl;
begin
  Assert.AreEqual(0, Hits('src\lint\v210\DRagLint.V210.SqlDdl.pas'));
end;

procedure TDLV210RegexLoopHintsTest.R6_SqlQuery;
begin
  Assert.AreEqual(0, Hits('src\lint\v210\DRagLint.V210.SqlQuery.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RegexLoopHintsTest);

end.