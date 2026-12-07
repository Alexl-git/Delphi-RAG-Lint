unit DLT.T4as3.StageStreamCountStepGuard;

/// <summary>Twin of run_stage_stream_count_step_guard.ps1: while the calls stream COUNTS rows (engine seam DRAGLINT_TEST_STREAM_COUNT_DELAY_MS), the NO PROGRESS line and the beat line name the counting step; the run exits 0, and without the hold there is no NO PROGRESS line.</summary>
/// <remarks>Same 4 checks as the runner; the engine is SPAWNED with the runner's environment seams set for each call only. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stage_stream_count_step_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3StageStreamCountStepGuardTest = class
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
    procedure T1StreamCountCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

procedure TDLT4as3StageStreamCountStepGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3streamcount');
  try
    Fx.Put('src\CountUnit.pas', TT4.Ln(['unit CountUnit;', '', 'interface', '', 'type TColor = (clRed, clBlue);', '', 'procedure Work(A: Integer);', '', 'implementation', '',
      'procedure Work(A: Integer);', 'var C: TColor;', 'begin', '  C:= clRed;', '  if C = clBlue then Work(A - 1);', 'end;', '', 'end.']));
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('count.sqlite');
    TT4.Go(Fx, ['index', Src, '--db', Db]);
    var Fast: TArray<string>:= ['DRAGLINT_STAGE_HEARTBEAT_MS=50', 'DRAGLINT_STAGE_STALL_WARN_MS=150'];
    var S: TDLProcResult:= TT43.GoEnv(Fx, ['index', Src, '--db', Db, '--resolve-only'], Fast + ['DRAGLINT_TEST_STREAM_COUNT_DELAY_MS=600']);
    var Txt: string:= S.Both;
    var Counting: Integer:= 0;
    var Seen: string:= '';
    for var M: TMatch in TRegEx.Matches(Txt, 'stage: calls -- NO PROGRESS for \d+ s at ([^\r\n]*)') do
    begin
      Seen:= Seen + (if Seen = '' then '' else ' | ') + M.Groups[1].Value;
      if M.Groups[1].Value.Contains('(counting rows)') then
        Inc(Counting);
    end;
    FRec.Add('C1 a NO PROGRESS line during a count names the counting step', Counting >= 1, 'at=[' + Seen + ']');
    FRec.Add('C2 the run exits 0', S.ExitCode = 0, 'exit=' + IntToStr(S.ExitCode));
    var BeatCount: Integer:= TT43.Cnt(Txt, 'stage: calls -- still running, [^\r\n]*\(counting rows\)');
    FRec.Add('C4 the beat line names the counting step too', BeatCount >= 1, 'lines=' + IntToStr(BeatCount));
    var C: TDLProcResult:= TT43.GoEnv(Fx, ['index', Src, '--db', Db, '--resolve-only'], Fast);
    FRec.Add('C3 CONTROL: no count hold -> no NO PROGRESS line', not TT43.Rx(C.Both, 'stage: calls -- NO PROGRESS') and (C.ExitCode = 0), 'exit=' + IntToStr(C.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3StageStreamCountStepGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3StageStreamCountStepGuardTest.T1StreamCountCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StreamCountCheck', ['C1 a NO PROGRESS line during a count names the counting step', 'C2 the run exits 0', 'C4 the beat line names the counting step too',
    'C3 CONTROL: no count hold -> no NO PROGRESS line']);
  TDUnitX.RegisterTestFixture(TDLT4as3StageStreamCountStepGuardTest);

end.
