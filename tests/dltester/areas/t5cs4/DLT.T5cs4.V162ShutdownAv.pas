unit DLT.T5cs4.V162ShutdownAv;

/// <summary>Twin of tests\plugin\run_v162_shutdown_av.ps1 (v1.62 SHUTDOWN-AV): the JoinOrPin contract (A) and the ghost-text
/// Stop with an inheriting child alive (C), each in a fresh DLTester1.exe child process, plus the static checks H (no untracked
/// anonymous thread in src\delphi-plugin) and F (seven teardown finalizations bracketed BEGIN / END).</summary>
/// <remarks>10 tests: A, C (the child's exit 0, a RESULT line with fail=0 and the pinned pass count), H, F x 7. The children are
/// DLTester1.exe --t5cs4-threadjoin / --t5cs4-ghoststop (units DLT.T5cs4.V162ThreadJoinChild / V162GhostStopChild); the runner
/// builds both programs Win32 with dcc32, the twin runs them Win64. PARTIAL: B / D / G / E (12 checks: TeardownHost.exe, Win32,
/// built with the rtl runtime package like bds.exe, loading and unloading TeardownProbe.bpl) and the Win32 build check need dcc32
/// and a runtime-package host -- redesign: a prebuilt TeardownHost + probe BPL staged with the battery, driven through
/// TDLProcess. Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v162_shutdown_av.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V162ShutdownAvTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs both children and the static checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V162ShutdownAvCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process;

const
  CHECKS = 10;
  CHILD_TIMEOUT_MS = 120000;
  THREADJOIN_CHECKS = 33;
  GHOSTSTOP_CHECKS = 9;
  F_UNITS: array[0..6] of string = ('JobQueue', 'LiveMetrics', 'StructureCache', 'CliAsync', 'ProcRun', 'OpenSourceServer', 'FanOut');

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  S3Check(pName + (if pDetail <> '' then ' (' + pDetail + ')' else ''), pOk);
end;

/// <summary>Runs DLTester1.exe in a child mode; True when it exits 0 and prints RESULT pass=pPass fail=0.</summary>
function ChildPasses(pFx: TC4Fx; const pSwitch: string; pPass: Integer; out pDetail: string): Boolean;
begin
  var R:= TDLProcess.Run(ParamStr(0), [pSwitch], pFx.Work, CHILD_TIMEOUT_MS);
  var M: TMatch:= TRegEx.Match(R.StdOut, 'RESULT pass=(\d+) fail=(\d+)');
  Result:= (R.ExitCode = 0) and M.Success and (StrToInt(M.Groups[2].Value) = 0) and (StrToInt(M.Groups[1].Value) = pPass);
  pDetail:= Format('exit=%d timedout=%s %s', [R.ExitCode, BoolToStr(R.TimedOut, True), R.Both.Trim]);
end;

procedure RunAll(pFx: TC4Fx);
begin
  var D: string;
  Check('A: ThreadJoinTests all pass', ChildPasses(pFx, '--t5cs4-threadjoin', THREADJOIN_CHECKS, D), D);
  // H. (v1.66 IDE-AV) static: no plugin unit starts an untracked anonymous thread
  var Plain: string:= '';
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src\delphi-plugin'), '*.pas') do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Lines) do
      if C4Rx(Lines[I], 'TThread\.CreateAnonymousThread') then
        Plain:= Plain + Format(' %s:%d', [TPath.GetFileName(F), I + 1]);  // dl:ok concat-in-loop@4054 -- REVIEWED 2026-12-07 DTEST5C: a few short words (bucket names / file:line of a defect); never more than a handful
  end;
  Check('H: every plugin anonymous thread is owned (CreateOwnedAnonymousThread)', Plain = '', Plain);
  Check('C: GhostTextStopTests all pass', ChildPasses(pFx, '--t5cs4-ghoststop', GHOSTSTOP_CHECKS, D), D);
  // F. (v1.63 SHUT2) every plugin finalization that stops a thread, a child or a server is bracketed in the telemetry log
  for var U: string in F_UNITS do
  begin
    var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.' + U + '.pas'));
    var Fin: string:= Src.Substring((if Src.LastIndexOf(#10'finalization') > 0 then Src.LastIndexOf(#10'finalization') else 0));
    Check('F: ' + U + ' finalization is bracketed BEGIN/END',
      C4Rx(Fin, '''' + U + ': finalization BEGIN''') and C4Rx(Fin, '''' + U + ': finalization END'''));
  end;
end;

procedure TDLT5cs4V162ShutdownAvTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs4shutdownav');
  try
    RunAll(Fx);
  finally
    Fx.Free;
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V162ShutdownAvTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V162ShutdownAvTest.T5cs4V162ShutdownAvCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V162ShutdownAvCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V162ShutdownAvTest);

end.
