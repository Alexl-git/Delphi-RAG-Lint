unit DLT.T4fs12.IndexSectionSummaryReconciles;

/// <summary>Twin of run_index_section_summary_reconciles.ps1: the per-section summary line of `index --all` must report FLOWS that reconcile against the walk, under labels that do not lie. INV: attempted + up-to-date + oversize == walked, asserted only after proving no exception SKIP lines (R1 fresh --rebuild of three units, R2 unchanged rerun with rate n/a, R3 one touched unit, R4 the size guard at 1 KB as the failure injector with a negative control without the oversize term, R5 rerun re-skips the oversize file), plus C1: the stage-markers anchors and the DoIndex "Done." line keep their shapes.</summary>
/// <remarks>Twin of run_index_section_summary_reconciles.ps1, check for check: 50 labels (the runner's Check-Inv helper prints two labels per call, 5 calls: precondition and INV per run). Engine runs are spawned processes with stdout and stderr on separate captures; the summary is parsed from stdout only, as the runner does. Scratch folders only; the 1.1 s mtime pause before R3 is kept. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_section_summary_reconciles.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12IndexSectionSummaryReconcilesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SectionSummaryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.Process,
  DLT.T4fs12.H2Common;

type
  /// <summary>The fields of one parsed summary line; Ok is False when the anchored regex did not match.</summary>
  TSummary = record
    Ok: Boolean;
    Files, Walked, Attempted, Utd, Committed: Integer;
    Rate: string;
  end;

const
  SummaryRx = '===\s*(?<name>\S+)[^\r\n]*?\sfiles=(?<files>\d+)\s+symbols=(?<symbols>\d+)\s+refs=(?<refs>\d+)\s+walked=(?<walked>\d+)\s+attempted=(?<attempted>\d+)\s+up-to-date=(?<utd>\d+)\s+committed=(?<committed>\d+)\s+\[(?<secs>\d+(?:\.\d+)?)s,\s*(?<rate>[^\]]+)\]\s*parse-errors=(?<perr>\d+)(?:\s+skipped-non-unit=\d+)?\s*===';
  OversizeRx = '^\s*SKIP\s+.+?:\s+\d+\s+KB exceeds parse limit';
  AllSkipRx = '^\s*SKIP\s+';
  RateRx = '^\d+ attempted/min$';
  AllUnits = 3;
  TwoUnits = 2;
  MtimePauseMs = 1100;
  OversizePad = 1600;
  Tail = 400;
  LabR1Match = 'R1 summary matches the anchored regex (walked=/attempted=/up-to-date= all present, in order)';
  LabR1Committed = 'R1 DEC-15 committed == attempted == 3 (all-good positive control)';
  LabR1Stock = 'R1 files == attempted (no skips, so stock and flow agree)';
  LabR1Rate = 'R1 rate is reported as attempted/min';
  LabR2Rate = 'R2 rate is n/a when nothing was attempted (NOT a corpus-over-elapsed number)';
  LabR3Files = 'R3 files=3 (stock unchanged by an incremental re-parse)';
  LabR4Inj = 'R4 the injector fired: exactly ONE oversize SKIP';
  LabR4Walked = 'R4 walked=3 (the oversize file IS admitted to the walk)';
  LabR4Att = 'R4 attempted=2 (the oversize file is NOT attempted)';
  LabR4Files = 'R4 files=2 (no row for a file that was never parsed)';
  LabR4N1 = 'R4 N1 NEGATIVE CONTROL: attempted + up-to-date != walked without the oversize term';
  LabR5Skip = 'R5 the oversize file is skipped again';
  LabR5Utd = 'R5 up-to-date=2 (the oversize file never becomes up-to-date -- it has no row)';
  LabC1A = 'C1 files= is still immediately followed by symbols= (stage-markers B anchor)';
  LabC1B = 'C1 the loose summary anchor still matches (stage-markers B summary index)';
  LabC1C = 'C1 the DoIndex Done. line is untouched (skipped N up-to-date still parses)';

function ParseSummary(const pText: string): TSummary;
begin
  Result:= Default(TSummary);
  var M: TMatch:= TRegEx.Match(pText, SummaryRx);
  if not M.Success then
    Exit;
  Result.Ok:= True;
  Result.Files:= StrToInt(M.Groups['files'].Value);
  Result.Walked:= StrToInt(M.Groups['walked'].Value);
  Result.Attempted:= StrToInt(M.Groups['attempted'].Value);
  Result.Utd:= StrToInt(M.Groups['utd'].Value);
  Result.Committed:= StrToInt(M.Groups['committed'].Value);
  Result.Rate:= M.Groups['rate'].Value.Trim;
end;

function CountOversize(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, OversizeRx, [roMultiLine]).Count;
end;

function CountAllSkips(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, AllSkipRx, [roMultiLine]).Count;
end;

/// <summary>The runner's Check-Inv: the precondition label (no exception SKIP lines) and the INV label of one run.</summary>
procedure AddInv(pRec: TC4Rec; const pTag: string; const pS: TSummary; const pText: string);
begin
  var Over: Integer:= CountOversize(pText);
  var Exc: Integer:= CountAllSkips(pText) - Over;
  pRec.Add(pTag + ' precondition: no exception SKIP lines', Exc = 0, 'exception skips=' + IntToStr(Exc));
  pRec.Add(pTag + ' INV: attempted + up-to-date + oversize == walked',
    pS.Ok and (Exc = 0) and (pS.Attempted + pS.Utd + Over = pS.Walked),
    (if pS.Ok then 'attempted=' + IntToStr(pS.Attempted) + ' up-to-date=' + IntToStr(pS.Utd) + ' oversize=' + IntToStr(Over) + ' walked=' + IntToStr(pS.Walked)
     else 'summary line did not match the anchored regex'));
end;
function UnitText(const pName, pPad: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10 + pPad + #10'type'#10'  T' + pName + ' = class'#10'  public'#10'    procedure Work;'#10'  end;'#10#10 +
    'implementation'#10#10'procedure T' + pName + '.Work;'#10'begin'#10'end;'#10#10'end.';
end;

procedure WriteConfig(const pPath, pOutDir, pSrc, pSection, pDb: string; pMaxKb: Integer);
begin
  var Kb: string:= (if pMaxKb > 0 then ', "maxParseFileKB": ' + IntToStr(pMaxKb) else '');
  TH12.Ascii(pPath,
    '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 4096, "enginePath": "auto", "maxJobs": 1' + Kb + ' },'#10 +
    '  "indexes": {'#10'    "outDir": "' + pOutDir.Replace('\', '\\') + '",'#10'    "sections": ['#10 +
    '      { "name": "' + pSection + '", "db": "' + pDb + '", "include": ["' + pSrc.Replace('\', '\\') + '"] }'#10'    ]'#10'  }'#10'}'#10);
end;

procedure TDLT4fs12IndexSectionSummaryReconcilesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Scratch: string:= TDLWorkDir.New('t4fs12-sectsum');
  try
    var Exe: string:= TT3.Exe;

    // stdout is what the summary is parsed from; stderr is captured apart, as the runner does
    var Go: TFunc<TArray<string>, TDLProcResult>:=
      function(pArgs: TArray<string>): TDLProcResult
      begin
        Result:= TDLProcess.Run(Exe, pArgs, Scratch);
      end;

    // FX-clean: three small units, ONE non-nested root, default size guard
    var SrcClean: string:= TPath.Combine(Scratch, 'src-clean');
    TDirectory.CreateDirectory(SrcClean);
    for var U: string in ['uA', 'uB', 'uC'] do
      TH12.Ascii(TPath.Combine(SrcClean, U + '.pas'), UnitText(U, ''));
    var OutClean: string:= TPath.Combine(Scratch, 'out-clean');
    TDirectory.CreateDirectory(OutClean);
    var CfgClean: string:= TPath.Combine(Scratch, 'cfg-clean.json');
    WriteConfig(CfgClean, OutClean, SrcClean, 'CounterProbe', 'counterprobe.sqlite', 0);

    // R1: fresh --rebuild
    var R1: TDLProcResult:= Go(['index', '--all', '--config', CfgClean, '--jobs', '1', '--rebuild']);
    var S1: TSummary:= ParseSummary(R1.StdOut);
    FRec.Add('R1 exit 0', R1.ExitCode = 0, 'exit=' + IntToStr(R1.ExitCode));
    FRec.Add(LabR1Match, S1.Ok, 'no match');
    FRec.Add('R1 files=3', S1.Ok and (S1.Files = AllUnits), 'files=' + IntToStr(S1.Files));
    FRec.Add('R1 walked=3', S1.Ok and (S1.Walked = AllUnits), 'walked=' + IntToStr(S1.Walked));
    FRec.Add('R1 attempted=3', S1.Ok and (S1.Attempted = AllUnits), 'attempted=' + IntToStr(S1.Attempted));
    FRec.Add('R1 up-to-date=0', S1.Ok and (S1.Utd = 0), 'up-to-date=' + IntToStr(S1.Utd));
    AddInv(FRec, 'R1', S1, R1.StdOut);
    FRec.Add(LabR1Committed, S1.Ok and (S1.Committed = S1.Attempted) and (S1.Committed = AllUnits), 'committed=' + IntToStr(S1.Committed));
    FRec.Add(LabR1Stock, S1.Ok and (S1.Files = S1.Attempted), 'files=' + IntToStr(S1.Files) + ' attempted=' + IntToStr(S1.Attempted));
    FRec.Add(LabR1Rate, S1.Ok and TRegEx.IsMatch(S1.Rate, RateRx), 'rate=''' + S1.Rate + '''');

    // R2: unchanged rerun, the rate control
    var R2: TDLProcResult:= Go(['index', '--all', '--config', CfgClean, '--jobs', '1']);
    var S2: TSummary:= ParseSummary(R2.StdOut);
    FRec.Add('R2 exit 0', R2.ExitCode = 0, 'exit=' + IntToStr(R2.ExitCode));
    FRec.Add('R2 summary matches', S2.Ok, 'no match');
    FRec.Add('R2 files=3', S2.Ok and (S2.Files = AllUnits), 'files=' + IntToStr(S2.Files));
    FRec.Add('R2 walked=3', S2.Ok and (S2.Walked = AllUnits), 'walked=' + IntToStr(S2.Walked));
    FRec.Add('R2 attempted=0', S2.Ok and (S2.Attempted = 0), 'attempted=' + IntToStr(S2.Attempted));
    FRec.Add('R2 up-to-date=3', S2.Ok and (S2.Utd = AllUnits), 'up-to-date=' + IntToStr(S2.Utd));
    AddInv(FRec, 'R2', S2, R2.StdOut);
    FRec.Add(LabR2Rate, S2.Ok and (S2.Rate = 'n/a'), 'rate=''' + S2.Rate + '''');

    // R3: touch one unit
    Sleep(MtimePauseMs);
    TH12.Ascii(TPath.Combine(SrcClean, 'uB.pas'), UnitText('uB', #13#10'{ touched }'));
    var R3: TDLProcResult:= Go(['index', '--all', '--config', CfgClean, '--jobs', '1']);
    var S3: TSummary:= ParseSummary(R3.StdOut);
    FRec.Add('R3 exit 0', R3.ExitCode = 0, 'exit=' + IntToStr(R3.ExitCode));
    FRec.Add('R3 summary matches', S3.Ok, 'no match');
    FRec.Add('R3 walked=3', S3.Ok and (S3.Walked = AllUnits), 'walked=' + IntToStr(S3.Walked));
    FRec.Add('R3 attempted=1', S3.Ok and (S3.Attempted = 1), 'attempted=' + IntToStr(S3.Attempted) + ' -- only the touched unit');
    FRec.Add('R3 up-to-date=2', S3.Ok and (S3.Utd = TwoUnits), 'up-to-date=' + IntToStr(S3.Utd));
    FRec.Add(LabR3Files, S3.Ok and (S3.Files = AllUnits), 'files=' + IntToStr(S3.Files));
    AddInv(FRec, 'R3', S3, R3.StdOut);

    // FX-oversize: one unit past the size guard, the failure injector
    var SrcOver: string:= TPath.Combine(Scratch, 'src-over');
    TDirectory.CreateDirectory(SrcOver);
    TH12.Ascii(TPath.Combine(SrcOver, 'uA.pas'), UnitText('uA', ''));
    TH12.Ascii(TPath.Combine(SrcOver, 'uC.pas'), UnitText('uC', ''));
    TH12.Ascii(TPath.Combine(SrcOver, 'uB.pas'), UnitText('uB', #13#10'{ ' + StringOfChar('x', OversizePad) + ' }'));
    var OutOver: string:= TPath.Combine(Scratch, 'out-over');
    TDirectory.CreateDirectory(OutOver);
    var CfgOver: string:= TPath.Combine(Scratch, 'cfg-over.json');
    WriteConfig(CfgOver, OutOver, SrcOver, 'OversizeProbe', 'oversizeprobe.sqlite', 1);

    // R4: fresh --rebuild with the guard at 1 KB
    var R4: TDLProcResult:= Go(['index', '--all', '--config', CfgOver, '--jobs', '1', '--rebuild']);
    var S4: TSummary:= ParseSummary(R4.StdOut);
    var Over4: Integer:= CountOversize(R4.StdOut);
    FRec.Add('R4 exit 0', R4.ExitCode = 0, 'exit=' + IntToStr(R4.ExitCode));
    FRec.Add('R4 summary matches', S4.Ok, 'no match');
    FRec.Add(LabR4Inj, Over4 = 1, 'oversize skips=' + IntToStr(Over4));
    FRec.Add(LabR4Walked, S4.Ok and (S4.Walked = AllUnits), 'walked=' + IntToStr(S4.Walked));
    FRec.Add(LabR4Att, S4.Ok and (S4.Attempted = TwoUnits), 'attempted=' + IntToStr(S4.Attempted));
    FRec.Add('R4 up-to-date=0', S4.Ok and (S4.Utd = 0), 'up-to-date=' + IntToStr(S4.Utd));
    FRec.Add(LabR4Files, S4.Ok and (S4.Files = TwoUnits), 'files=' + IntToStr(S4.Files));
    AddInv(FRec, 'R4', S4, R4.StdOut);
    FRec.Add(LabR4N1, S4.Ok and (S4.Attempted + S4.Utd <> S4.Walked), 'attempted+up-to-date=' + IntToStr(S4.Attempted + S4.Utd) + ' walked=' + IntToStr(S4.Walked));

    // R5: rerun, the oversize file is re-skipped, never up to date
    var R5: TDLProcResult:= Go(['index', '--all', '--config', CfgOver, '--jobs', '1']);
    var S5: TSummary:= ParseSummary(R5.StdOut);
    var Over5: Integer:= CountOversize(R5.StdOut);
    FRec.Add('R5 exit 0', R5.ExitCode = 0, 'exit=' + IntToStr(R5.ExitCode));
    FRec.Add('R5 summary matches', S5.Ok, 'no match');
    FRec.Add(LabR5Skip, Over5 = 1, 'oversize skips=' + IntToStr(Over5));
    FRec.Add('R5 walked=3', S5.Ok and (S5.Walked = AllUnits), 'walked=' + IntToStr(S5.Walked));
    FRec.Add('R5 attempted=0', S5.Ok and (S5.Attempted = 0), 'attempted=' + IntToStr(S5.Attempted));
    FRec.Add(LabR5Utd, S5.Ok and (S5.Utd = TwoUnits), 'up-to-date=' + IntToStr(S5.Utd));
    AddInv(FRec, 'R5', S5, R5.StdOut);
    FRec.Add('R5 rate is n/a', S5.Ok and (S5.Rate = 'n/a'), 'rate=''' + S5.Rate + '''');

    // C1: the fields other tooling keys on survive the relabelling
    FRec.Add(LabC1A, TRegEx.IsMatch(R1.StdOut, '===\s*CounterProbe[^=]*files=\d+\s+symbols=\d+'));
    FRec.Add(LabC1B, TRegEx.IsMatch(R1.StdOut, '===\s*CounterProbe\b[^\r\n]*files=\d+[^\r\n]*==='));
    var DbDone: string:= TPath.Combine(Scratch, 'done.sqlite');
    Go(['index', SrcClean, '--db', DbDone]);
    var RDone: TDLProcResult:= Go(['index', SrcClean, '--db', DbDone]);
    FRec.Add(LabC1C, TRegEx.IsMatch(RDone.StdOut, 'skipped \d+ up-to-date'), Copy(RDone.StdOut, 1, Tail));
  finally
    TDLWorkDir.Drop(Scratch);
  end;
end;

procedure TDLT4fs12IndexSectionSummaryReconcilesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12IndexSectionSummaryReconcilesTest.T1SectionSummaryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function SummaryIds: TArray<string>;
begin
  Result:= ['R1 exit 0', LabR1Match, 'R1 files=3', 'R1 walked=3', 'R1 attempted=3', 'R1 up-to-date=0', 'R1 precondition: no exception SKIP lines',
    'R1 INV: attempted + up-to-date + oversize == walked', LabR1Committed, LabR1Stock, LabR1Rate,
    'R2 exit 0', 'R2 summary matches', 'R2 files=3', 'R2 walked=3', 'R2 attempted=0', 'R2 up-to-date=3', 'R2 precondition: no exception SKIP lines',
    'R2 INV: attempted + up-to-date + oversize == walked', LabR2Rate,
    'R3 exit 0', 'R3 summary matches', 'R3 walked=3', 'R3 attempted=1', 'R3 up-to-date=2', LabR3Files, 'R3 precondition: no exception SKIP lines',
    'R3 INV: attempted + up-to-date + oversize == walked',
    'R4 exit 0', 'R4 summary matches', LabR4Inj, LabR4Walked, LabR4Att, 'R4 up-to-date=0', LabR4Files, 'R4 precondition: no exception SKIP lines',
    'R4 INV: attempted + up-to-date + oversize == walked', LabR4N1,
    'R5 exit 0', 'R5 summary matches', LabR5Skip, 'R5 walked=3', 'R5 attempted=0', LabR5Utd, 'R5 precondition: no exception SKIP lines',
    'R5 INV: attempted + up-to-date + oversize == walked', 'R5 rate is n/a',
    LabC1A, LabC1B, LabC1C];
end;

initialization
  TC4Registry.Add('T1SectionSummaryCheck', SummaryIds);
  TDUnitX.RegisterTestFixture(TDLT4fs12IndexSectionSummaryReconcilesTest);

end.
