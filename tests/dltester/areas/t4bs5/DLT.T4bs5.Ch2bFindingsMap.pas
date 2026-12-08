unit DLT.T4bs5.Ch2bFindingsMap;

/// <summary>Twin of run_v166_CH2b_findings_map.ps1 (v166 CH2b findings-map chart: density / severity / delta modes, the dot output, the project mode against a direct lint-all, and the positive controls PC-1..PC-6).</summary>
/// <remarks>Wrapper twin: the subject is a PowerShell tool / graph pipeline, so the twin runs the runner script in a pwsh child (TDLProcess, -Exe = the lane engine) and records each PASS / FAIL line as one check (17 checks, one test each; ids are the check names of the runner). A SKIP line records nothing. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_CH2b_findings_map.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5Ch2bFindingsMapTest = class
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
    procedure T1Ch2bFindingsMapCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs5.Common;

procedure TDLT4bs5Ch2bFindingsMapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5ch2bfind');
  try
    var DotExe: string:= 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl:ok hardcoded-absolute-path@7498 -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
    try
      var R: TDLProcResult:= TT5.Pwsh(Fx, 'tests\autotest\run_v166_CH2b_findings_map.ps1', ['-Exe', TT3.Exe]);
      TT5.RecordChecks(FRec, R.Both, '^.*?(?=\s{2,}|$)');
    finally
    SetEnvironmentVariable('DRAGLINT_DOT', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5Ch2bFindingsMapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5Ch2bFindingsMapTest.T1Ch2bFindingsMapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Ch2bFindingsMapCheck', [
    'findings-map (density) exits 0', 'density table pinned (count/errors/warnings/infos/hints/band)',
    'density meta: Units=3 WithFindings=2 Findings=7 OutsideIndex=1 Mode=density Hidden=0',
    'dot: FMBusy tile red (#F4B6BC), FMBig orange (#FBD9B5), FMClean green (#E2F1EF)', 'dot: tooltip names the top rule of FMBusy (empty-except x2)',
    'dot: the note names the finding outside the index', 'every tile is clickable', 'PC-1 the table comparer rejects FMBig changed',
    'severity mode: FMBusy error red, FMBig info yellow, FMClean green', 'delta mode: FMBusy +2 red, FMClean fixed 1 green, FMBig unchanged grey',
    'delta meta: Mode=delta NewFindings=2 FixedFindings=1 UnitsWithNew=1', 'PC-6 the delta comparer rejects FMClean fixed=0',
    'PC-2 --cap 1 draws FMBusy only, Hidden=2, csv keeps 3', 'PC-3 a missing findings file is refused (cannot read)', 'PC-4 --mode bogus is refused',
    'PC-5 a document that is not a findings array is refused',
    'project mode: per-unit counts equal a direct lint-all --json run (and FMBusy has findings)']);
  TDUnitX.RegisterTestFixture(TDLT4bs5Ch2bFindingsMapTest);

end.