unit DLT.T4e9.BkPerf;

/// <summary>Twin of run_v152_BK-PERF.ps1: lane BK-PERF (1.52) B17, `lint-all --no-stand-down` keeps a measurement run whole: a maintenance stand-down (`shutdown --db`) does not truncate it to PARTIAL / exit 4. Positive control: the same run WITHOUT the flag still stands down with exit 4.</summary>
/// <remarks>Needs a non-blocking engine child: TT4e9Bg starts lint-all in the background (stdout to a file, stderr to file.err) while the test sends `shutdown --db` about 2.5 s into a scan of 40 units slowed to 300 ms a file by DRAGLINT_TEST_LINT_FILE_DELAY_MS (set around the two child starts only). 7 checks -> 7 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-PERF.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9BkPerfTest = class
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
    procedure TT4e9BkPerfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Process,
  DLT.Paths,
  DLT.T4e9.Common;

const
  C_F0 = 'F0 fixture indexed';
  C_B17R = 'B17r reference run (undisturbed, no flag) finished, not stood down';
  C_B17P = 'B17p POSITIVE CONTROL: without the flag the same run stands down with exit 4';
  C_B17A = 'B17a --no-stand-down: lint-all finished with the undisturbed run''s exit code (not the stand-down 4)';
  C_B17B = 'B17b --no-stand-down: no PARTIAL on stderr';
  C_B17D = 'B17d --no-stand-down: stdout identical to the undisturbed run';
  C_B17C = 'B17c --no-stand-down: no control pipe announced (a stand-down cannot reach it)';
  UNIT_COUNT = 40;
  EXIT_STOOD_DOWN = 4;
  FILE_DELAY_MS = '300';
  DELAY_ENV = 'DRAGLINT_TEST_LINT_FILE_DELAY_MS';
  SETTLE_MS = 2500;
  SHUTDOWN_WAIT_S = '5';
  RUN_WAIT_MS = 60000;
  NOT_DONE = -1;

function Ids: TArray<string>;
begin
  Result:= [C_F0, C_B17R, C_B17P, C_B17A, C_B17B, C_B17D, C_B17C];
end;

function Slurp(const pPath: string): string;
begin
  Result:= TT4e9.ReadShared(pPath);
end;

procedure TDLT4e9BkPerfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9bkperf');
  try
    try
      var Src: string:= Fx.P('src');
      TDirectory.CreateDirectory(Src);
      for var I: Integer:= 1 to UNIT_COUNT do
        TFile.WriteAllText(TPath.Combine(Src, 'PerfUnit' + I.ToString + '.pas'),
          Format('unit PerfUnit%0:d;'#13#10#13#10'interface'#13#10#13#10'procedure P%0:d;'#13#10#13#10'implementation'#13#10#13#10 +
          'procedure P%0:d;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10, [I]), TEncoding.ASCII);
      var Db: string:= Fx.P('perf.sqlite');
      var Ix: TC4Res:= Fx.Run(['index', Src, '--db', Db]);
      FRec.Add(C_F0, Ix.Code = 0, 'exit ' + Ix.Code.ToString);

      var Ref: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--db', Db], Fx.Work);
      FRec.Add(C_B17R, Ref.ExitCode <> EXIT_STOOD_DOWN, 'exit ' + Ref.ExitCode.ToString);

      for var Flag: Boolean in [False, True] do
      begin
        var Tag: string:= (if Flag then 'nsd' else 'ctl');
        var Args: TArray<string>:= ['lint-all', '--db', Db];
        if Flag then
          Args:= Args + ['--no-stand-down'];
        var OutFile: string:= Fx.P(Tag + '.out');
        TT4e9.SetEnv(DELAY_ENV, FILE_DELAY_MS);
        var Run: TT4e9Bg;
        try
          Run:= TT4e9Bg.Create(TDLPaths.EngineExe, Args, Fx.Work, OutFile);
        finally
          TT4e9.SetEnv(DELAY_ENV, '');
        end;
        try
          { asked again until the engine is found or has ended: on a full machine the first question came before the engine had announced itself, and with
            --no-stand-down that made the run pass without having been asked at all }
          var Sd: TDLProcResult;
          repeat
            TThread.Sleep(SETTLE_MS);
            Sd:= TDLProcess.Run(TDLPaths.EngineExe, ['shutdown', '--db', Db, '--wait', SHUTDOWN_WAIT_S], Fx.Work);
          until not C4Rx(Sd.Both, 'no running drag-lint engine') or Run.WaitFor(0);
          var Done: Boolean:= Run.WaitFor(RUN_WAIT_MS);
          var Code: Integer:= NOT_DONE;
          if Done then
            Code:= Run.ExitCode
          else
            Run.Kill;
          var ErrT: string:= Slurp(OutFile + '.err');
          var Info: string:= 'code=' + Code.ToString + ' shutdown=[' + Sd.Both + '] err=[' + ErrT + ']';
          if Flag then
          begin
            FRec.Add(C_B17A, Done and (Code = Ref.ExitCode), Info);
            FRec.Add(C_B17B, not C4Rx(ErrT, 'PARTIAL'), ErrT);
            FRec.Add(C_B17D, Slurp(OutFile) = Ref.StdOut, 'stdout differs from the undisturbed run');
            FRec.Add(C_B17C, not C4Rx(ErrT, 'control channel listening'), ErrT);
          end
          else
            FRec.Add(C_B17P, Done and (Code = EXIT_STOOD_DOWN), Info);
        finally
          Run.Free;
        end;
      end;
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9BkPerfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9BkPerfTest.TT4e9BkPerfCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9BkPerfCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9BkPerfTest);

end.
