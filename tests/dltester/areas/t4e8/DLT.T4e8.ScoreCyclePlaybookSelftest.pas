unit DLT.T4e8.ScoreCyclePlaybookSelftest;

/// <summary>Twin of run_score_cycle_playbook_selftest.ps1: tools\score-cycle-playbook.ps1 still scores. An UNEDITED copy of
/// circular-demo, scored against the plan the engine prints for it, must fail exactly the criteria an untouched tree fails
/// (1-CYCLE FAIL, 2-BUILD PASS, 3-CUT FAIL naming 3 missing units, 4-SCOPE PASS) with overall exit 1.</summary>
/// <remarks>FIXDCC: the scorer compiles the demo, so its pwsh run holds one TT4eDcc.GatedRun slot; the index and the plan run on
/// the process route (scratch DB) with the engine given to the scorer as -Exe. Without rsvars.bat the tests pass with a SKIP
/// text, as the runner exits 0. 7 checks -> 7 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_score_cycle_playbook_selftest.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8ScoreCyclePlaybookSelftestTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8ScoreCyclePlaybookSelftestCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  C_V1 = 'V the engine printed a plan with a checklist';
  C_V2 = 'V the scorer emitted JSON';
  C_T0 = 'T0 overall verdict FAIL, exit 1';
  C_T1 = 'T1 1-CYCLE FAILS on the untouched tree (interface coupling remains)';
  C_T2 = 'T2 2-BUILD PASSES (the demo compiles as shipped)';
  C_T3 = 'T3 3-CUT FAILS and names all three missing units';
  C_T4 = 'T4 4-SCOPE PASSES (nothing changed)';
  MISSING_UNITS = 3;

function Ids: TArray<string>;
begin
  Result:= [C_V1, C_V2, C_T0, C_T1, C_T2, C_T3, C_T4];
end;

function Crit(pJ: TJSONValue; const pName: string): TJSONObject;
begin
  Result:= nil;
  if pJ is TJSONObject then
    Result:= TJSONObject(pJ).GetValue(pName) as TJSONObject;
end;

function Passes(pO: TJSONObject): Boolean;
begin
  Result:= (pO <> nil) and (pO.GetValue('pass') is TJSONTrue);
end;

procedure TDLT4e8ScoreCyclePlaybookSelftestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed (rsvars.bat missing)';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8scorecyc');
  try
    try
      for var N: string in ['orig', 'edit'] do
      begin
        var D: string:= Fx.P(N + '\circular-demo');
        TDirectory.CreateDirectory(D);
        for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
          if not SameText(TPath.GetFileName(F), 'CYCLE-REPORT.md') then
            TFile.Copy(F, TPath.Combine(D, TPath.GetFileName(F)), True);
      end;
      var Report: string:= Fx.P('report.txt');
      var Db: string:= Fx.P('rep.sqlite');
      var Orig: string:= Fx.P('orig');
      TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', 'circular-demo\CircularDemo.dproj', '--db', Db], Orig);
      var Plan: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['cycles', '--db', Db, '--edges', '--causes', '--plan',
        '--format', 'text', '--library-db', 'none'], Orig);
      TFile.WriteAllText(Report, Plan.StdOut, TEncoding.ASCII);
      FRec.Add(C_V1, C4Rx(TFile.ReadAllText(Report), 'It must print exactly:'), Report);

      var S: TDLProcResult:= TT4eDcc.GatedRun('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\score-cycle-playbook.ps1'),
        '-Original', Fx.P('orig\circular-demo'), '-Edited', Fx.P('edit\circular-demo'), '-Report', Report, '-Project',
        'CircularDemo.dproj', '-Exe', TDLPaths.EngineExe, '-Json'], Fx.Work);
      var J: TJSONValue:= TJSONObject.ParseJSONValue(S.StdOut.Trim);
      try
        FRec.Add(C_V2, J <> nil, S.StdOut);
        FRec.Add(C_T0, (S.ExitCode = 1) and (J <> nil) and not Passes(J as TJSONObject), 'exit=' + S.ExitCode.ToString);
        FRec.Add(C_T1, (J <> nil) and not Passes(Crit(J, '1-CYCLE')) and (Crit(J, '1-CYCLE') <> nil));
        FRec.Add(C_T2, (J <> nil) and Passes(Crit(J, '2-BUILD')));
        var Cut: TJSONObject:= Crit(J, '3-CUT');
        var Miss: Integer:= 0;
        if (Cut <> nil) and (Cut.GetValue('missing') is TJSONArray) then
          Miss:= TJSONArray(Cut.GetValue('missing')).Count;
        FRec.Add(C_T3, (J <> nil) and (Cut <> nil) and not Passes(Cut) and (Miss = MISSING_UNITS), 'missing=' + Miss.ToString);
        FRec.Add(C_T4, (J <> nil) and Passes(Crit(J, '4-SCOPE')));
      finally
        J.Free;
      end;
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8ScoreCyclePlaybookSelftestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8ScoreCyclePlaybookSelftestTest.TT4e8ScoreCyclePlaybookSelftestCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8ScoreCyclePlaybookSelftestCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8ScoreCyclePlaybookSelftestTest);

end.
