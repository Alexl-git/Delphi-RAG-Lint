unit DLT.T4fs18.IndexAllFailedSectionSummary;

/// <summary>Twin of run_index_all_failed_section_summary.ps1: `index --all` ROLLS UP its failed sections at the end, by name. Capture self-check (a one-handle cmd redirect preserves write order 5/5; the order checker rejects a reversed sample), then sequential (--jobs 1: the healthy middle section still builds, exit non-zero, a "FAILED sections" roll-up naming both failures and counting "2 of 3", printed after the last section trailer, not naming the healthy section), parallel (--jobs 2: healthy still builds, roll-up printed and naming both), and N2 (an all-healthy run prints no roll-up, builds both sections, exits 0).</summary>
/// <remarks>Twin of run_index_all_failed_section_summary.ps1. 15 checks, 1:1 with the runner. The engine run is captured through ONE OS handle exactly as the runner does (a wrapper .bat with `exe ... &gt; log 2&gt;&amp;1` under cmd.exe), so the stdout / stderr write order is the engine's. The runner's capture self-check emitter is a pwsh script; here it is a cmd batch file with the same contract (4096 BULK lines, a stdout flush, one STDERR-MARK on stderr, a final STDOUT-FINAL), checked by the same order function over the same 5 rounds; the old two-pipe capture is only reported in the detail text (TDLProcess keeps two pipes), never asserted, as in the runner. Spawned private engine, scratch configs and DBs, neutral cwd. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_all_failed_section_summary.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18IndexAllFailedSectionSummaryTest = class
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
    procedure T1S18IndexAllSummaryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  CaptureRounds = 5;
  BulkLines = 4095;
  ProcTimeoutMs = 300000;
  SectionCount = 3;

type
  /// <summary>The captured text of one engine run and its exit code.</summary>
  TRunAll = record
    Out: string;
    Code: Integer;
  end;

/// <summary>Splits on \r?\n like the runner's -split.</summary>
function SplitLines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>The runner's CaptureOrderOk: BULK 0 first, then STDERR-MARK, then STDOUT-FINAL.</summary>
function CaptureOrderOk(const pText: string): Boolean;
begin
  var Ls: TArray<string>:= SplitLines(pText);
  var IB: Integer:= -1;
  var IE: Integer:= -1;
  var IF_: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
  begin
    if (IB < 0) and Ls[I].StartsWith('BULK 0 ', True) then IB:= I;
    if (IE < 0) and SameText(Ls[I], 'STDERR-MARK') then IE:= I;
    if (IF_ < 0) and SameText(Ls[I], 'STDOUT-FINAL') then IF_:= I;
  end;
  Result:= (IB >= 0) and (IE > IB) and (IF_ > IE);
end;

/// <summary>The roll-up lines (those naming FAILED sections) of a log.</summary>
function RollLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in SplitLines(pText) do
    if TRegEx.IsMatch(L, 'FAILED sections', [roIgnoreCase]) then
      Result:= Result + [L];
end;

/// <summary>The roll-up lines joined by ' | ' (the runner's detail text).</summary>
function RollText(const pText: string): string;
begin
  Result:= string.Join(' | ', RollLines(pText));
end;

/// <summary>Deletes every *.sqlite of a folder (the runner's Remove-Item).</summary>
procedure ClearSqlite(const pDir: string);
begin
  for var F: string in TDirectory.GetFiles(pDir, '*.sqlite') do
    TFile.Delete(F);
end;

/// <summary>The runner's RunAll: `index --all --config ... --jobs n` captured through ONE handle (`&gt; log 2&gt;&amp;1`).</summary>
function RunAll(pFx: TC4Fx; const pCfg: string; pJobs: Integer; const pTag: string): TRunAll;
begin
  var Log: string:= pFx.P('runall-' + pTag + '.log');
  var Bat: string:= pFx.P('runall-' + pTag + '.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'"' + TT3.Exe + '" index --all --config "' + pCfg + '" --jobs ' + IntToStr(pJobs) + ' > "' + Log + '" 2>&1'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], pFx.Cwd, ProcTimeoutMs);
  Result.Code:= R.ExitCode;
  Result.Out:= if TFile.Exists(Log) then TFile.ReadAllText(Log) else '';
end;

/// <summary>The runner's SectionJson.</summary>
function SectionJson(const pName, pDb, pInclude: string): string;
begin
  Result:= '      { "name": "' + pName + '", "db": "' + pDb + '", "include": ["' + pInclude.Replace('\', '\\') + '"] }';
end;

/// <summary>The runner's WriteCfg.</summary>
procedure WriteCfg(pFx: TC4Fx; const pName, pOutDir: string; const pSections: array of string);
begin
  pFx.Put(pName, '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 4096, "enginePath": "auto", "maxJobs": 1 },'#10 +
    '  "indexes": {'#10'    "outDir": "' + pOutDir.Replace('\', '\\') + '",'#10'    "sections": ['#10 +
    string.Join(','#10, pSections) + #10'    ]'#10'  }'#10'}'#10);
end;

/// <summary>The runner's per-section source: a one-class unit uGood(n).</summary>
function GoodUnit(pN: Integer): string;
begin
  var N: string:= IntToStr(pN);
  Result:= 'unit uGood' + N + ';'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TGood' + N + ' = class'#13#10'  public'#13#10'    procedure Work' + N + ';'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TGood' + N + '.Work' + N + ';'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

/// <summary>The capture self-check: how many of the 5 rounds kept write order through the single-handle capture (and, reported only, through two pipes).</summary>
procedure CaptureSelfCheck(pFx: TC4Fx; out pNew, pOld: Integer);
begin
  pNew:= 0;
  pOld:= 0;
  var Bulk: string:= StringOfChar('x', 127);  // dl:ok large-magic-number@8b57 -- REVIEWED 2026-12-09 DTEST4F: the runner's own 127-character BULK line
  var Emitter: string:= pFx.P('capture_selfcheck_emitter.bat');
  TFile.WriteAllText(Emitter, '@echo off'#13#10'for /l %%i in (0,1,' + IntToStr(BulkLines) + ') do echo BULK %%i ' + Bulk + #13#10 +
    '>&2 echo STDERR-MARK'#13#10'echo STDOUT-FINAL'#13#10, TEncoding.ASCII);
  for var Round: Integer:= 1 to CaptureRounds do
  begin
    var Old: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Emitter], pFx.Cwd, ProcTimeoutMs);
    if CaptureOrderOk(Old.StdOut + Old.StdErr) then Inc(pOld);
    var CapLog: string:= pFx.P('capture-' + IntToStr(Round) + '.log');
    var Wrap: string:= pFx.P('capture-' + IntToStr(Round) + '.bat');
    TFile.WriteAllText(Wrap, '@echo off'#13#10'call "' + Emitter + '" > "' + CapLog + '" 2>&1'#13#10, TEncoding.ASCII);
    TDLProcess.Run('cmd.exe', ['/c', Wrap], pFx.Cwd, ProcTimeoutMs);
    if TFile.Exists(CapLog) and CaptureOrderOk(TFile.ReadAllText(CapLog)) then Inc(pNew);
  end;
end;

procedure TDLT4fs18IndexAllFailedSectionSummaryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-failsum');
  try
    for var N: Integer:= 1 to 2 do
      Fx.Put('src' + IntToStr(N) + '\uGood' + IntToStr(N) + '.pas', GoodUnit(N));
    TDirectory.CreateDirectory(Fx.P('out'));
    TDirectory.CreateDirectory(Fx.P('cwd'));
    Fx.Cwd:= Fx.P('cwd');
    var OutDir: string:= Fx.P('out');
    var Missing1: string:= Fx.P('NoSuchOne.dproj');
    var Missing2: string:= Fx.P('NoSuchTwo.dproj');
    var Src1: string:= Fx.P('src1');
    var Src2: string:= Fx.P('src2');
    WriteCfg(Fx, 'mixed.json', OutDir, [SectionJson('Broken1', 'broken1.sqlite', Missing1), SectionJson('Healthy', 'healthy.sqlite', Src1),
      SectionJson('Broken2', 'broken2.sqlite', Missing2)]);
    WriteCfg(Fx, 'clean.json', OutDir, [SectionJson('CleanA', 'cleana.sqlite', Src1), SectionJson('CleanB', 'cleanb.sqlite', Src2)]);

    var CapNew, CapOld: Integer;
    CaptureSelfCheck(Fx, CapNew, CapOld);
    FRec.Add('CAPTURE: the one-handle capture preserves write order 5/5', CapNew = CaptureRounds,
      'new=' + IntToStr(CapNew) + '/5  (old two-pipe capture, reported not asserted: ' + IntToStr(CapOld) + '/5)');
    FRec.Add('CAPTURE control: the order checker rejects a known-bad order', not CaptureOrderOk('BULK 0 x'#13#10'STDOUT-FINAL'#13#10'STDERR-MARK'),
      'a reversed sample must not read as ordered');

    // sequential
    ClearSqlite(OutDir);
    var Seq: TRunAll:= RunAll(Fx, Fx.P('mixed.json'), 1, 'seq');
    FRec.Add('C1 sequential: the healthy section between two failures STILL BUILDS', TFile.Exists(TPath.Combine(OutDir, 'healthy.sqlite')), Seq.Out);
    FRec.Add('C2 sequential: the run still exits non-zero', Seq.Code <> 0, 'exit=' + IntToStr(Seq.Code));
    FRec.Add('sequential: a FAILED sections roll-up is printed', TRegEx.IsMatch(Seq.Out, 'FAILED sections', [roIgnoreCase]), Seq.Out);
    FRec.Add('sequential: the roll-up NAMES both failed sections',
      TRegEx.IsMatch(Seq.Out, 'FAILED sections.*Broken1', [roIgnoreCase]) and TRegEx.IsMatch(Seq.Out, 'FAILED sections.*Broken2', [roIgnoreCase]), RollText(Seq.Out));
    FRec.Add('sequential: it counts them (2 of 3)', TRegEx.IsMatch(Seq.Out, 'FAILED sections \(2 of 3\)', [roIgnoreCase]), RollText(Seq.Out));
    var Lines: TArray<string>:= SplitLines(Seq.Out);
    var IRollup: Integer:= -1;
    var ILastTr: Integer:= -1;
    for var I: Integer:= 0 to High(Lines) do
    begin
      if (IRollup < 0) and TRegEx.IsMatch(Lines[I], 'FAILED sections', [roIgnoreCase]) then IRollup:= I;
      if TRegEx.IsMatch(Lines[I], '^=== .* ===$', [roIgnoreCase]) then ILastTr:= I;
    end;
    FRec.Add('sequential: the roll-up comes AFTER the last section trailer (single-handle capture)', (IRollup >= 0) and (ILastTr >= 0) and (IRollup > ILastTr),
      'rollupIdx=' + IntToStr(IRollup) + ' lastTrailerIdx=' + IntToStr(ILastTr));
    var NamesHealthy: Boolean:= False;
    for var L: string in RollLines(Seq.Out) do
      if TRegEx.IsMatch(L, 'Healthy', [roIgnoreCase]) then NamesHealthy:= True;
    FRec.Add('N1 sequential: the roll-up does NOT name the healthy section', not NamesHealthy, RollText(Seq.Out));

    // parallel
    ClearSqlite(OutDir);
    var Par: TRunAll:= RunAll(Fx, Fx.P('mixed.json'), 2, 'par');
    FRec.Add('C3 parallel: the healthy section STILL BUILDS', TFile.Exists(TPath.Combine(OutDir, 'healthy.sqlite')), Par.Out);
    FRec.Add('parallel: a FAILED sections roll-up is printed', TRegEx.IsMatch(Par.Out, 'FAILED sections', [roIgnoreCase]), Par.Out);
    FRec.Add('parallel: the roll-up NAMES both failed sections',
      TRegEx.IsMatch(Par.Out, 'FAILED sections.*Broken1', [roIgnoreCase]) and TRegEx.IsMatch(Par.Out, 'FAILED sections.*Broken2', [roIgnoreCase]), RollText(Par.Out));

    // N2: silence when all is well
    ClearSqlite(OutDir);
    var Ok: TRunAll:= RunAll(Fx, Fx.P('clean.json'), 1, 'ok');
    FRec.Add('N2 an all-healthy run prints NO roll-up', not TRegEx.IsMatch(Ok.Out, 'FAILED sections', [roIgnoreCase]), Ok.Out);
    FRec.Add('N2 control: and that run really did build both sections',
      TFile.Exists(TPath.Combine(OutDir, 'cleana.sqlite')) and TFile.Exists(TPath.Combine(OutDir, 'cleanb.sqlite')), Ok.Out);
    FRec.Add('N2 control: and exits zero', Ok.Code = 0, 'exit=' + IntToStr(Ok.Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18IndexAllFailedSectionSummaryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18IndexAllFailedSectionSummaryTest.T1S18IndexAllSummaryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18IndexAllSummaryCheck', ['CAPTURE: the one-handle capture preserves write order 5/5', 'CAPTURE control: the order checker rejects a known-bad order',
    'C1 sequential: the healthy section between two failures STILL BUILDS', 'C2 sequential: the run still exits non-zero', 'sequential: a FAILED sections roll-up is printed',
    'sequential: the roll-up NAMES both failed sections', 'sequential: it counts them (2 of 3)', 'sequential: the roll-up comes AFTER the last section trailer (single-handle capture)',
    'N1 sequential: the roll-up does NOT name the healthy section', 'C3 parallel: the healthy section STILL BUILDS', 'parallel: a FAILED sections roll-up is printed',
    'parallel: the roll-up NAMES both failed sections', 'N2 an all-healthy run prints NO roll-up', 'N2 control: and that run really did build both sections', 'N2 control: and exits zero']);
  TDUnitX.RegisterTestFixture(TDLT4fs18IndexAllFailedSectionSummaryTest);
end.
