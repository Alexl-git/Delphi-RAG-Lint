unit DLT.T4e8.StaleCompileErrorGuard;

/// <summary>Twin of run_stale_compile_error_guard.ps1: a compile ERROR that no longer exists must disappear from the
/// Diagnostics list after a zero-error build, while another unit's warning and the live-lint findings survive. The runner
/// builds tests\autotest\fixtures\stalecompile\StaleCompileHarness.dpr (dcc64, -U src\delphi-plugin) and reads its key=value
/// output.</summary>
/// <remarks>FIXDCC: built through TT4e8.BuildRun (gated, scratch, no tree output). Without rsvars.bat the tests pass with a
/// SKIP text. The runner's 8 checks (build, ran to completion, 3 DEFECT, 3 CONTROL) -> 8 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stale_compile_error_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8StaleCompileErrorGuardTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8StaleCompileErrorGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 6;
  HEAD_LINES = 3;
  C_BUILD = 'StaleCompileHarness.dpr builds (Win64 Debug)';
  C_RAN = 'harness ran to completion';
  C_SEEDED = 'the error was really seeded';
  C_OLD = 'OLD: the stale F2613 SURVIVED (the guard discriminates)';
  C_NEW = 'NEW: the stale F2613 is GONE after a zero-error build';
  C_WARN = 'CONTROL: another file WARNING survives the drop';
  C_OLDWARN = 'CONTROL: OLD kept that warning too (so the case is comparable)';
  C_LINT = 'CONTROL: live-lint findings are untouched';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_RAN, C_SEEDED, C_OLD, C_NEW, C_WARN, C_OLDWARN, C_LINT];
end;

function Got(pKv: TDictionary<string, string>; const pKey: string): string;
begin
  if not pKv.TryGetValue(pKey, Result) then
    Result:= '';
end;

procedure TDLT4e8StaleCompileErrorGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8stale');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests\autotest\fixtures\stalecompile'), 'StaleCompileHarness.dpr',
        '-U"' + TDLPaths.Repo('src\delphi-plugin') + '"', False, [], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then
      begin
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'harness exe not built');
        Exit;
      end;
      FRec.Add(C_RAN, C4Rx(R.Both, 'DONE'), string.Join(' | ', TT4e8.Lines(R.Both), 0, HEAD_LINES));
      var Kv: TDictionary<string, string>:= TT4e8.KeyValues(R.Both, True);
      try
        FRec.Add(C_SEEDED, Got(Kv, 'OLD.seeded.err') = '1', 'got ''' + Got(Kv, 'OLD.seeded.err') + '''');
        FRec.Add(C_OLD, Got(Kv, 'OLD.afterCleanBuild.err') = '1', 'got ''' + Got(Kv, 'OLD.afterCleanBuild.err') + '''');
        FRec.Add(C_NEW, Got(Kv, 'NEW.afterCleanBuild.err') = '0', 'got ''' + Got(Kv, 'NEW.afterCleanBuild.err') + '''');
        FRec.Add(C_WARN, Got(Kv, 'NEW.afterCleanBuild.warn') = '1', 'got ''' + Got(Kv, 'NEW.afterCleanBuild.warn') + '''');
        FRec.Add(C_OLDWARN, Got(Kv, 'OLD.afterCleanBuild.warn') = '1', 'got ''' + Got(Kv, 'OLD.afterCleanBuild.warn') + '''');
        FRec.Add(C_LINT, Got(Kv, 'NEW.lintUntouched') = '0', 'got ''' + Got(Kv, 'NEW.lintUntouched') + '''');
      finally
        Kv.Free;
      end;
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8StaleCompileErrorGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8StaleCompileErrorGuardTest.TT4e8StaleCompileErrorGuardCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8StaleCompileErrorGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8StaleCompileErrorGuardTest);

end.
