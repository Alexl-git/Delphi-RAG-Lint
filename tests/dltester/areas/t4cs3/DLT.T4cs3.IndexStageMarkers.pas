unit DLT.T4cs3.IndexStageMarkers;

/// <summary>Twin of run_index_stage_markers.ps1: the post-parse RESOLVE phase announces itself on both indexing entry points (`index <dir>` and `index --all`): each of the four stages (uses-targets, ancestry, helpers, calls) is named and reports a duration, the announcements precede the summary, the section prints BEGIN with a wall-clock start, the pre-existing summary lines survive, a "still running" heartbeat naming the stage is emitted when DRAGLINT_STAGE_HEARTBEAT_MS=1 on a 200-unit corpus, and NO beat appears on a sub-second default-interval run.</summary>
/// <remarks>28 runner checks -> 28 tests, 1:1 (ids = the runner Check names). The runs go through cmd.exe with > log 2>&1 (TT4cs3.EngMerged) because the ORDER of stderr stage lines against the stdout summary is the subject. The index --all arm uses an explicit --config naming only scratch paths (outDir and the one section) and the hermetic engine copy (no drag-lint.json), so no real manifest or database is reachable. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_stage_markers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexStageMarkersTest = class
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
    procedure T1IndexStageMarkersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T4cs3.Common;

const
  STAGES: array[0..3] of string = ('uses-targets', 'ancestry', 'helpers', 'calls');
  ID_A_EXIT = 'A: exit 0';
  ID_A_C1 = 'A: C1 the pre-existing Done summary still appears';
  ID_A_N2 = 'A: N2 stages are announced BEFORE the summary';
  ID_B_EXIT = 'B: exit 0';
  ID_B_C1 = 'B: C1 the pre-existing section summary still appears';
  ID_B_N2 = 'B: N2 stages are announced BEFORE the section summary';
  ID_B_BEGIN = 'B: the section announces BEGIN before its summary';
  ID_B_TIME = 'B: the BEGIN line carries a wall-clock start time';
  ID_H_EXIT = 'H: exit 0';
  ID_H1 = 'H1 a "still running" beat is emitted when the interval is tiny';
  ID_H2 = 'H2 the beat names WHICH stage is running';
  ID_H3 = 'H3 NEGATIVE: no beat at the default interval on a sub-second run';
  HEARTBEAT_UNITS = 200;

/// <summary>The id of a per-stage check: "P: N3 stage 'x' is named" / "P: N1 stage 'x' reports a duration".</summary>
function StageId(const pPfx: string; pDuration: Boolean; pStage: Integer): string;
begin
  if (pStage < 0) or (pStage > High(STAGES)) then
    Exit('?');
  Result:= pPfx + ': ' + (if pDuration then 'N1' else 'N3') + ' stage ''' + STAGES[pStage] + ''' ' + (if pDuration then 'reports a duration' else 'is named');
end;

/// <summary>A stage name is announced: "stage: NAME".</summary>
function Announced(const pText, pStage: string): Boolean;
begin
  Result:= TT4cs3.Rx(pText, 'stage:\s*' + TRegEx.Escape(pStage) + '\b');
end;

/// <summary>A stage name with its duration: "stage: NAME ... done in 1.2s".</summary>
function WithDuration(const pText, pStage: string): Boolean;
begin
  Result:= TT4cs3.Rx(pText, 'stage:\s*' + TRegEx.Escape(pStage) + '\b[^\r\n]*done in\s+\d+(\.\d+)?s');
end;

/// <summary>Source of the two-unit fixture: uBase / uDerived.</summary>
procedure WriteBaseDerived(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  TFile.WriteAllText(pDir + '\uBase.pas', 'unit uBase;'#13#10'interface'#13#10'type'#13#10'  TBase = class'#13#10'  public'#13#10'    procedure Work;'#13#10'  end;'#13#10'implementation'#13#10'procedure TBase.Work;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(pDir + '\uDerived.pas', 'unit uDerived;'#13#10'interface'#13#10'uses'#13#10'  uBase;'#13#10'type'#13#10'  TDerived = class(TBase)'#13#10'  public'#13#10'    procedure Run;'#13#10'  end;'#13#10'implementation'#13#10'procedure TDerived.Run;'#13#10'begin'#13#10'  Work;'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
end;

/// <summary>The 200-unit chain corpus of the heartbeat arm.</summary>
procedure WriteChain(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var I: Integer:= 1 to HEARTBEAT_UNITS do
  begin
    var UsesPrev: string:= (if I > 1 then 'uses'#13#10'  uH' + IntToStr(I - 1) + ';' else '');
    var CallPrev: string:= (if I > 1 then '  TH' + IntToStr(I - 1) + '.Create.Step;' else '');
    var N: string:= IntToStr(I);
    TFile.WriteAllText(pDir + '\uH' + N + '.pas', 'unit uH' + N + ';'#13#10'interface'#13#10 + UsesPrev + #13#10'type'#13#10'  TH' + N + ' = class'#13#10'  public'#13#10 +
      '    procedure Step;'#13#10'    function Value: Integer;'#13#10'  end;'#13#10'implementation'#13#10'procedure TH' + N + '.Step;'#13#10'begin'#13#10 + CallPrev + #13#10'end;'#13#10 +
      'function TH' + N + '.Value: Integer;'#13#10'begin'#13#10'  Result := ' + N + ';'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  end;
end;

procedure TDLT4cs3IndexStageMarkersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3stagemarkers');
  try
    var Src: string:= Fx.P('src');
    WriteBaseDerived(Src);
    // A: bare index <dir> (DoIndex)
    var CodeA: Integer;
    var OutA: string:= TT4cs3.EngMerged(Fx, ['index', Src, '--db', Fx.P('a.sqlite')], CodeA);
    FRec.Add(ID_A_EXIT, CodeA = 0, 'exit=' + IntToStr(CodeA));
    FRec.Add(ID_A_C1, TT4cs3.Rx(OutA, 'Done\.\s*Files:\s*\d+'), 'the summary other tooling greps for must survive');
    for var S: Integer:= 0 to High(STAGES) do
      FRec.Add(StageId('A', False, S), Announced(OutA, STAGES[S]), 'each pass names itself, so the slow one is identifiable');
    for var S: Integer:= 0 to High(STAGES) do
      FRec.Add(StageId('A', True, S), WithDuration(OutA, STAGES[S]), 'a name without a duration leaves "how long" unanswerable');
    var FirstA: Integer:= OutA.IndexOf('stage:');
    var DoneA: Integer:= OutA.IndexOf('Done. Files:');
    FRec.Add(ID_A_N2, (FirstA >= 0) and (DoneA >= 0) and (FirstA < DoneA), 'firstStage=' + IntToStr(FirstA) + ' done=' + IntToStr(DoneA));
    // B: index --all (BuildPlanItem), explicit scratch-only config
    var OutDir: string:= Fx.P('out');
    TDirectory.CreateDirectory(OutDir);
    var Cfg: string:= Fx.P('cfg.json');
    TFile.WriteAllText(Cfg, '{'#13#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 4096, "enginePath": "auto", "maxJobs": 1 },'#13#10 +
      '  "indexes": {'#13#10'    "outDir": "' + OutDir.Replace('\', '\\') + '",'#13#10'    "sections": ['#13#10 +
      '      { "name": "StageProbe", "db": "stageprobe.sqlite", "include": ["' + Src.Replace('\', '\\') + '"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10, TEncoding.ASCII);
    var CodeB: Integer;
    var OutB: string:= TT4cs3.EngMerged(Fx, ['index', '--all', '--config', Cfg, '--jobs', '1'], CodeB);  // dl:ok duplicate-code@6a06 -- REVIEWED 2026-12-07 TWINLINT: the stage run repeats the previous stage engine call on purpose: each stage asserts its own output lines
    FRec.Add(ID_B_EXIT, CodeB = 0, 'exit=' + IntToStr(CodeB));
    FRec.Add(ID_B_C1, TT4cs3.Rx(OutB, '===\s*StageProbe[^=]*files=\d+\s+symbols=\d+'), 'the === Name -> db : files=N symbols=M === line is what other runners key on');
    for var S: Integer:= 0 to High(STAGES) do
      FRec.Add(StageId('B', False, S), Announced(OutB, STAGES[S]), 'the manifest path is the one a 6-hour library run takes');
    for var S: Integer:= 0 to High(STAGES) do
      FRec.Add(StageId('B', True, S), WithDuration(OutB, STAGES[S]));
    var Summary: TMatch:= TRegEx.Match(OutB, '===\s*StageProbe\b[^\r\n]*files=\d+[^\r\n]*===', [roIgnoreCase]);
    var FirstB: Integer:= OutB.IndexOf('stage:');
    var SummaryAt: Integer:= (if Summary.Success then Summary.Index - 1 else -1);
    FRec.Add(ID_B_N2, (FirstB >= 0) and (SummaryAt >= 0) and (FirstB < SummaryAt), 'firstStage=' + IntToStr(FirstB) + ' summary=' + IntToStr(SummaryAt));
    var Begin1: TMatch:= TRegEx.Match(OutB, '===\s*StageProbe[^=\r\n]*BEGIN[^=\r\n]*===', [roIgnoreCase]);
    FRec.Add(ID_B_BEGIN, Begin1.Success and (SummaryAt >= 0) and (Begin1.Index - 1 < SummaryAt), 'a start with no end is the only in-flight death signal there can be');
    FRec.Add(ID_B_TIME, TT4cs3.Rx(OutB, 'BEGIN[^\r\n]*started\s+\d{2}:\d{2}:\d{2}'), 'one absolute stamp per section is what a log can be aligned on');
    // H: the heartbeat beats
    WriteChain(Fx.P('srcH'));
    var CodeH: Integer;
    var OutH: string;
    SetEnvironmentVariable('DRAGLINT_STAGE_HEARTBEAT_MS', '1');
    try
      OutH:= TT4cs3.EngMerged(Fx, ['index', Fx.P('srcH'), '--db', Fx.P('h.sqlite'), '--rebuild'], CodeH);
    finally
      SetEnvironmentVariable('DRAGLINT_STAGE_HEARTBEAT_MS', nil);
    end;
    FRec.Add(ID_H_EXIT, CodeH = 0, 'exit=' + IntToStr(CodeH));
    FRec.Add(ID_H1, TT4cs3.Rx(OutH, 'stage:\s*\S+\s*--\s*still running,\s*\d+m\d{2}s elapsed'), 'the beat is the whole fix');
    FRec.Add(ID_H2, TT4cs3.Rx(OutH, 'stage:\s*(uses-targets|ancestry|helpers|calls)\s*--\s*still running'), 'an unattributed line does not say which pass is the slow one');
    FRec.Add(ID_H3, not TT4cs3.Rx(OutA, 'still running'), 'a beat that fires on a 0.0s stage is noise, not proof of life');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexStageMarkersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexStageMarkersTest.T1IndexStageMarkersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexStageMarkersCheck', [
    ID_A_EXIT,
    ID_A_C1,
    StageId('A', False, 0),
    StageId('A', False, 1),
    StageId('A', False, 2),
    StageId('A', False, 3),
    StageId('A', True, 0),
    StageId('A', True, 1),
    StageId('A', True, 2),
    StageId('A', True, 3),
    ID_A_N2,
    ID_B_EXIT,
    ID_B_C1,
    StageId('B', False, 0),
    StageId('B', False, 1),
    StageId('B', False, 2),
    StageId('B', False, 3),
    StageId('B', True, 0),
    StageId('B', True, 1),
    StageId('B', True, 2),
    StageId('B', True, 3),
    ID_B_N2,
    ID_B_BEGIN,
    ID_B_TIME,
    ID_H_EXIT,
    ID_H1,
    ID_H2,
    ID_H3]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexStageMarkersTest);

end.