unit DLT.T4as3.StageBeatSurvivesGuard;

/// <summary>Twin of run_stage_beat_survives_guard.ps1: a heartbeat line that fails to print (engine seam DRAGLINT_TEST_BEAT_RAISE_ONCE) leaves a failure note, the later beats still come, and the run exits 0; without the seam there is no failure note.</summary>
/// <remarks>Same 4 checks as the runner; the engine is SPAWNED with the runner's environment seams (DRAGLINT_STAGE_HEARTBEAT_MS, DRAGLINT_TEST_RESOLVE_DELAY_MS) set for each call only. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stage_beat_survives_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3StageBeatSurvivesGuardTest = class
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
    procedure T1BeatSurvivesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

procedure TDLT4as3StageBeatSurvivesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3beat');
  try
    for var I: Integer:= 1 to 3 do  // dl:ok magic-literal@e71a -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    begin
      var J: Integer:= (if I < 3 then I + 1 else 1);  // dl:ok magic-literal@9147 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
      Fx.Put('src\BeatUnit' + IntToStr(I) + '.pas', TT4.Ln(['unit BeatUnit' + IntToStr(I) + ';', '', 'interface', '', 'procedure Work' + IntToStr(I) + '(A: Integer);', '',
        'implementation', '', 'uses BeatUnit' + IntToStr(J) + ';', '', 'procedure Work' + IntToStr(I) + '(A: Integer);', 'begin',
        '  if A > 0 then begin Work' + IntToStr(I) + '(A - 1); Work' + IntToStr(J) + '(A - 1); end;', 'end;', '', 'end.']));
    end;
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('beat.sqlite');
    TT4.Go(Fx, ['index', Src, '--db', Db]);
    var Fast: TArray<string>:= ['DRAGLINT_STAGE_HEARTBEAT_MS=50', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=1500'];
    var S: TDLProcResult:= TT43.GoEnv(Fx, ['index', Src, '--db', Db, '--resolve-only'], Fast + ['DRAGLINT_TEST_BEAT_RAISE_ONCE=1']);
    var Txt: string:= S.Both;
    FRec.Add('B1 the seam fired: a failure note is printed', TT43.Rx(Txt, 'stage: calls -- heartbeat line failed'), Txt);
    var Beats: Integer:= TT43.Cnt(Txt, 'stage: calls -- still running');
    FRec.Add('B2 beats continue after the failed one', Beats >= 2, 'beats after the failure=' + IntToStr(Beats));
    FRec.Add('B3 the run still exits 0', S.ExitCode = 0, 'exit=' + IntToStr(S.ExitCode));
    var C: TDLProcResult:= TT43.GoEnv(Fx, ['index', Src, '--db', Db, '--resolve-only'], Fast);
    var CBeats: Integer:= TT43.Cnt(C.Both, 'stage: calls -- still running');
    FRec.Add('B4 CONTROL: no seam -> beats, no failure note', (CBeats >= 2) and not TT43.Rx(C.Both, 'heartbeat line failed') and (C.ExitCode = 0),
      'beats=' + IntToStr(CBeats) + ' exit=' + IntToStr(C.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3StageBeatSurvivesGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3StageBeatSurvivesGuardTest.T1BeatSurvivesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BeatSurvivesCheck', ['B1 the seam fired: a failure note is printed', 'B2 beats continue after the failed one', 'B3 the run still exits 0',
    'B4 CONTROL: no seam -> beats, no failure note']);
  TDUnitX.RegisterTestFixture(TDLT4as3StageBeatSurvivesGuardTest);

end.
