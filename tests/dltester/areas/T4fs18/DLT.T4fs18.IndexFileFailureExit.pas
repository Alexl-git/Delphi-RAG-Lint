unit DLT.T4fs18.IndexFileFailureExit;

/// <summary>Twin of run_index_file_failure_exit.ps1: a file whose store phase RAISES (driven by the engine test seam DRAGLINT_INDEX_TEST_FAIL_FILE) makes `index` say so and exit non-zero: the clean corpus indexes clean (P1 control), `index &lt;dir&gt;` names the failed file on STDERR only and counts it in the Done. summary (F1), the healthy sibling is indexed and the failed file has no rows (F2), `index --all` (--jobs 1 and --jobs 2) names the failing section in the FAILED sections roll-up and not the healthy one, with committed = attempted - 1 (A1, A2), and without the seam it exits 0 with committed = attempted (A0).</summary>
/// <remarks>Twin of run_index_file_failure_exit.ps1. 21 checks, 1:1 with the runner (P1 x3, F1 x4, F2 x2, the A1 / A2 loop x5 each, A0 x2). stdout and stderr are the two separate pipes of TDLProcess (the runner's one-handle-per-stream cmd redirect). The env seam is set per call and cleared after. Spawned private engine, scratch DBs and scratch all.json config; neutral cwd. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_file_failure_exit.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18IndexFileFailureExitTest = class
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
    procedure T1S18IndexFailExitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  Seam = 'DRAGLINT_INDEX_TEST_FAIL_FILE';
  AttemptedTwo = 2;

/// <summary>The runner's Unit: a one-class unit named pName.</summary>
function UnitText(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  T' + pName + ' = class'#13#10'  public'#13#10'    procedure Work;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure T' + pName + '.Work;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

/// <summary>Spawns the engine with the seam set to pFailFile ('' = unset) for this call only.</summary>
function RunWithSeam(pFx: TC4Fx; const pArgs: array of string; const pFailFile: string): TDLProcResult;
begin
  if pFailFile = '' then
    SetEnvironmentVariable(PChar(Seam), nil)
  else
    SetEnvironmentVariable(PChar(Seam), PChar(pFailFile));
  try
    Result:= TT3.Go(pFx, pArgs);
  finally
    SetEnvironmentVariable(PChar(Seam), nil);
  end;
end;

/// <summary>The runner's Get-Committed: attempted / committed of the named section summary line; False when the line is absent.</summary>
function GetCommitted(const pText, pName: string; out pAttempted, pCommitted: Integer): Boolean;
begin
  var M: TMatch:= TRegEx.Match(pText, '^=== ' + TRegEx.Escape(pName) + '\b.*?\sattempted=(\d+)\s+up-to-date=(\d+)\s+committed=(\d+)\s+\[', [roMultiLine, roIgnoreCase]);
  Result:= M.Success;
  pAttempted:= 0;
  pCommitted:= 0;
  if Result then
  begin
    pAttempted:= StrToInt(M.Groups[1].Value);
    pCommitted:= StrToInt(M.Groups[3].Value);
  end;
end;

/// <summary>The line of the section summary (the runner's detail text).</summary>
function SectionLine(const pText, pName: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if TRegEx.IsMatch(L, '^=== ' + TRegEx.Escape(pName), [roIgnoreCase]) then
      Result:= Result + L.TrimRight([#13]);  // dl:ok concat-in-loop@f3db -- REVIEWED 2026-12-09 DTEST4F: short strings in a test harness, not a hot path
end;

procedure TDLT4fs18IndexFileFailureExitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-idxfail');
  try
    Fx.Put('srcbad\uHealthyA.pas', UnitText('uHealthyA'));
    Fx.Put('srcbad\uBroken.pas', UnitText('uBroken'));
    Fx.Put('srcgood\uHealthyB.pas', UnitText('uHealthyB'));
    TDirectory.CreateDirectory(Fx.P('cwd'));
    Fx.Cwd:= Fx.P('cwd');
    var SrcBad: string:= Fx.P('srcbad');
    var SrcGood: string:= Fx.P('srcgood');

    // P1: positive control, no seam
    var R: TDLProcResult:= RunWithSeam(Fx, ['index', SrcBad, '--db', Fx.P('p1.sqlite')], '');
    FRec.Add('P1 exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + #10 + R.StdErr);
    FRec.Add('P1 no ERROR indexing line', not TRegEx.IsMatch(R.StdOut + R.StdErr, 'ERROR indexing', [roIgnoreCase]));
    FRec.Add('P1 Done. without a failed note', TRegEx.IsMatch(R.StdOut, '^Done\. ', [roMultiLine, roIgnoreCase]) and not TRegEx.IsMatch(R.StdOut, 'FAILED to index', [roIgnoreCase]), R.StdOut);

    // F1 / F2: one file raises
    var DbF: string:= Fx.P('f1.sqlite');
    R:= RunWithSeam(Fx, ['index', SrcBad, '--db', DbF], 'uBroken.pas');
    FRec.Add('F1 exit 1', R.ExitCode = 1, 'exit ' + IntToStr(R.ExitCode));
    FRec.Add('F1 ERROR line names the file on STDERR', TRegEx.IsMatch(R.StdErr, 'ERROR indexing .*uBroken\.pas', [roIgnoreCase]), 'stderr: ' + R.StdErr);
    FRec.Add('F1 ERROR line NOT on stdout', not TRegEx.IsMatch(R.StdOut, 'ERROR indexing', [roIgnoreCase]));
    FRec.Add('F1 Done. summary counts the failure', TRegEx.IsMatch(R.StdOut, '^Done\. .*1 file\(s\) FAILED to index', [roMultiLine, roIgnoreCase]), 'stdout: ' + R.StdOut);
    var Q: string:= TT3.Go(Fx, ['query', '--name', 'TuHealthyA', '--db', DbF, '--exact']).Both;
    FRec.Add('F2 healthy sibling still indexed', TRegEx.IsMatch(Q, '^class\s+TuHealthyA\b', [roMultiLine, roIgnoreCase]), Q);
    Q:= TT3.Go(Fx, ['query', '--name', 'TuBroken', '--db', DbF, '--exact']).Both;
    FRec.Add('F2 failed file has no rows (rolled back)', not TRegEx.IsMatch(Q, '^class\s+TuBroken\b', [roMultiLine, roIgnoreCase]), Q);

    // A1 / A2: index --all counts the section as failed
    TDirectory.CreateDirectory(Fx.P('out'));
    var OutDir: string:= Fx.P('out').Replace('\', '\\');
    Fx.Put('all.json', '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 4096, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": {'#10'    "outDir": "' + OutDir + '",'#10'    "sections": ['#10 +
      '      { "name": "WithBroken", "db": "withbroken.sqlite", "include": ["' + SrcBad.Replace('\', '\\') + '"] },'#10 +
      '      { "name": "AllGood",    "db": "allgood.sqlite",    "include": ["' + SrcGood.Replace('\', '\\') + '"] }'#10 +
      '    ]'#10'  }'#10'}'#10);
    var Cfg: string:= Fx.P('all.json');
    for var Jobs: Integer:= 1 to 2 do
    begin
      var Id: string:= 'A' + IntToStr(Jobs);
      R:= RunWithSeam(Fx, ['index', '--all', '--config', Cfg, '--jobs', IntToStr(Jobs), '--rebuild'], 'uBroken.pas');
      var Roll: string:= TRegEx.Match(R.StdErr, '^FAILED sections.*$', [roMultiLine]).Value;
      FRec.Add(Id + ' exit 1', R.ExitCode = 1, 'exit ' + IntToStr(R.ExitCode));
      FRec.Add(Id + ' roll-up names WithBroken', TRegEx.IsMatch(Roll, 'WithBroken', [roIgnoreCase]), 'roll-up: [' + Roll + ']'#10'stderr: ' + R.StdErr);
      FRec.Add(Id + ' roll-up does NOT name AllGood', not TRegEx.IsMatch(Roll, 'AllGood', [roIgnoreCase]), 'roll-up: [' + Roll + ']');
      var AW, CW, AG, CG: Integer;
      var HasW: Boolean:= GetCommitted(R.StdOut, 'WithBroken', AW, CW);
      var HasG: Boolean:= GetCommitted(R.StdOut, 'AllGood', AG, CG);
      FRec.Add(Id + ' DEC-15 WithBroken committed = attempted - 1', HasW and (AW = AttemptedTwo) and (CW = 1), 'line: ' + SectionLine(R.StdOut, 'WithBroken'));
      FRec.Add(Id + ' DEC-15 AllGood committed = attempted (control)', HasG and (AG = 1) and (CG = 1), 'line: ' + SectionLine(R.StdOut, 'AllGood'));
    end;

    // A0: positive control for --all, no seam
    R:= RunWithSeam(Fx, ['index', '--all', '--config', Cfg, '--jobs', '1', '--rebuild'], '');
    FRec.Add('A0 exit 0 and no roll-up', (R.ExitCode = 0) and not TRegEx.IsMatch(R.StdErr, 'FAILED sections', [roIgnoreCase]), 'exit ' + IntToStr(R.ExitCode) + ' stderr: ' + R.StdErr);
    var A0, C0: Integer;
    var Has0: Boolean:= GetCommitted(R.StdOut, 'WithBroken', A0, C0);
    FRec.Add('A0 DEC-15 no fault: committed = attempted = 2', Has0 and (A0 = AttemptedTwo) and (C0 = AttemptedTwo), 'line: ' + SectionLine(R.StdOut, 'WithBroken'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18IndexFileFailureExitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18IndexFileFailureExitTest.T1S18IndexFailExitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18IndexFailExitCheck', ['P1 exit 0', 'P1 no ERROR indexing line', 'P1 Done. without a failed note', 'F1 exit 1',
    'F1 ERROR line names the file on STDERR', 'F1 ERROR line NOT on stdout', 'F1 Done. summary counts the failure', 'F2 healthy sibling still indexed',
    'F2 failed file has no rows (rolled back)',
    'A1 exit 1', 'A1 roll-up names WithBroken', 'A1 roll-up does NOT name AllGood', 'A1 DEC-15 WithBroken committed = attempted - 1', 'A1 DEC-15 AllGood committed = attempted (control)',
    'A2 exit 1', 'A2 roll-up names WithBroken', 'A2 roll-up does NOT name AllGood', 'A2 DEC-15 WithBroken committed = attempted - 1', 'A2 DEC-15 AllGood committed = attempted (control)',
    'A0 exit 0 and no roll-up', 'A0 DEC-15 no fault: committed = attempted = 2']);
  TDUnitX.RegisterTestFixture(TDLT4fs18IndexFileFailureExitTest);
end.
