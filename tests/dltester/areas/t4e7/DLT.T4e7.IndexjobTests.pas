unit DLT.T4e7.IndexjobTests;

/// <summary>Twin of run_indexjob_tests.ps1: tests\IndexJobTests.dpr builds with dcc64 and its run ends "N passed, 0 failed"
/// with N at least 34; QueueReindexJob in DragLint.Plugin.SaveNotifier.pas does not re-lint from its own OnDone, and that
/// static extractor is proven on a known-bad body first.</summary>
/// <remarks>FIXDCC: the dcc64 build runs through TT4e7.GatedBat (gated) with the runner's exact line, exe and dcu in a TT4e7Fx
/// scratch folder. The runner has no SKIP (a missing rsvars.bat fails the build), and neither has the twin.
/// 4 checks (positive control exit, static check, build exit, run verdict) -> 4 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_indexjob_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7IndexjobTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7IndexjobTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

const
  TAIL_LINES = 10;
  C_PC = 'pc the static check can fail (positive control)';
  C_STATIC = 'static QueueReindexJob does not re-lint in its own OnDone';
  C_BUILD = 'IndexJobTests.dpr builds';
  C_RUN = 'run exit 0 and last line "N passed, 0 failed" with N >= MinTests';
  MIN_TESTS = 34;
  BAD_BODY = #10'function QueueReindexJob(a: string): Boolean;'#10'begin'#10'  Job:= BuildProjectIndexJob(a);'#10 +
    '  Job.OnDone:= procedure begin RequestRelint; end;'#10'end;'#10;

function Ids: TArray<string>;
begin
  Result:= [C_PC, C_STATIC, C_BUILD, C_RUN];
end;

function QueueReindexBody(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?s)\nfunction QueueReindexJob\b.*?\r?\nend;', [roIgnoreCase]);
  Result:= (if M.Success then M.Value else '');
end;

function NoRelintInBody(const pBody: string): Boolean;
begin
  Result:= (pBody <> '') and C4Rx(pBody, 'BuildProjectIndexJob') and not C4Rx(pBody, 'RequestRelint');
end;

procedure TDLT4e7IndexjobTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7ijt');
  try
    try
      var PcOk: Boolean:= not NoRelintInBody(QueueReindexBody(BAD_BODY));
      FRec.Add(C_PC, PcOk);
      if not PcOk then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'the runner exits 1 when the static check cannot fail');
        Exit;
      end;
      var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.SaveNotifier.pas'));
      var StaticOk: Boolean:= NoRelintInBody(QueueReindexBody(Src));
      FRec.Add(C_STATIC, StaticOk, 'QueueReindexJob re-lints in its own OnDone, or the body was not found');
      var OutDir: string:= Fx.P('bin');
      var DcuDir: string:= Fx.P('dcu');
      TDirectory.CreateDirectory(OutDir);
      TDirectory.CreateDirectory(DcuDir);
      var B: TDLProcResult:= TT4e7.GatedBat(Fx.Work, 'build_tests.bat', ['cd /d "' + TDLPaths.Repo('tests') + '"',
        'dcc64 -CC -B ' + TT4e7.CliDccArgs + ' -E"' + OutDir + '" -N0"' + DcuDir + '" -NU"' + DcuDir + '" IndexJobTests.dpr']);
      var TestExe: string:= TPath.Combine(OutDir, 'IndexJobTests.exe');
      var BuildOk: Boolean:= TT4e7.BuildOk(B) and TFile.Exists(TestExe);
      FRec.Add(C_BUILD, BuildOk, TT4e7.Tail(B.StdOut, TAIL_LINES));
      if not BuildOk then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'the runner exits 1 when the build fails');
        Exit;
      end;
      var R: TDLProcResult:= TDLProcess.Run(TestExe, [], OutDir);
      var Last: string:= '';
      for var L: string in TT4e7.Lines(R.Both) do
        if TRegEx.IsMatch(L, '^\d+ passed, \d+ failed$') then
          Last:= L;
      var M: TMatch:= TRegEx.Match(Last, '^(\d+) passed, 0 failed$');
      FRec.Add(C_RUN, (R.ExitCode = 0) and M.Success and (StrToInt(M.Groups[1].Value) >= MIN_TESTS),
        Format('exit %d; ''%s''; need >= %d tests', [R.ExitCode, Last, MIN_TESTS]));
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7IndexjobTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7IndexjobTestsTest.TT4e7IndexjobTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7IndexjobTestsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7IndexjobTestsTest);

end.
