unit DLT.T4ds6.V152GenpaimplCli;

/// <summary>Twin of run_v152_GENPAIMPL_cli.ps1 (COMPLETE): `repo gen-param-array` print / plan / json / flag / binary-dfm / missing-dfm arms on a copy of the PaDemo fixture project; the golden block comes from tests\fieldrepo\ParamArrayTests.dpr.</summary>
/// <remarks>All 31 of the runner's checks (print, plan, json, flag, binary-dfm, missing-dfm, apply x6, rollback x3). The apply and rollback arms run the engine under one dcc gate slot (TT4eDcc.GatedRun) because the compile gate builds the fixture with dcc64; rollback sets DRAGLINT_GATE_TEST_BREAK for that call only. Spawned engine, stdout and stderr apart. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_GENPAIMPL_cli.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152GenpaimplCliTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152GenpaimplCliCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc,
  DLT.T4ds6.Common;

/// <summary>The GOLDEN array of the engine test runner, one entry per line (the runner's golden block).</summary>
function Golden: TArray<string>;
begin
  Result:= nil;
  var InG: Boolean:= False;
  for var Ln: string in TFile.ReadAllLines(TDLPaths.Repo('tests\fieldrepo\ParamArrayTests.dpr')) do
  begin
    if Ln.Contains('GOLDEN: array') then
    begin
      InG:= True;
      Continue;
    end;
    if InG then
    begin
      var M: TMatch:= TRegEx.Match(Ln, '^\s*''(.*)''(,|\))');
      if M.Success then
        Result:= Result + [M.Groups[1].Value.Replace('''''', '''')];
      if TRegEx.IsMatch(Ln, '\);\s*$') then
        Break;
    end;
  end;
end;

/// <summary>The lines of a text without trailing empty lines.</summary>
function LinesOf(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
  while (Length(Result) > 0) and (Result[High(Result)] = '') do
    SetLength(Result, Length(Result) - 1);
end;

/// <summary>Name:SHA256 of every file of a folder tree except build outputs, backups and .res files (the runner's Hash).</summary>
function TreeHash(const pDir: string): string;
begin
  var Files: TStringList:= TStringList.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
      if not TRegEx.IsMatch(F, '\\(Win64|Win32)\\|\.BCK|\.res$', [roIgnoreCase]) then
        Files.Add(F);
    Files.Sort;
    Result:= '';
    for var F: string in Files do
      Result:= Result + ExtractFileName(F) + ':' + THashSHA2.GetHashStringFromFile(F) + ';';
  finally
    Files.Free;
  end;
end;

/// <summary>Whether the uFolders unit of the project plan carries the fixture's counts (4 matched, 1 mismatch, 1 missing param, 1 missing field) and its query / table.</summary>
function PlannedCounts(pUnit: TJSONObject): Boolean;
const
  CMatched = 4;
begin
  Result:= (pUnit <> nil) and (C4Str(pUnit, 'status') = 'planned') and (C4Int(pUnit, 'matched') = CMatched);
  Result:= Result and (C4Int(pUnit, 'type_mismatch') = 1) and (C4Int(pUnit, 'missing_params') = 1) and (C4Int(pUnit, 'missing_fields') = 1);
  Result:= Result and SameText(C4Str(pUnit, 'query'), 'qIns') and SameText(C4Str(pUnit, 'table'), 'tblFOLDERS');
end;

procedure TDLT4ds6V152GenpaimplCliTest.SetupFixture;
const
  CFixture = 'tests\fieldrepo\paramarray\proj';
  CMinGolden = 30;
  CShow = 200;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6genpa');
  try
    var Gold: TArray<string>:= Golden;
    FRec.Add('golden block read from the engine tests', Length(Gold) > CMinGolden, 'lines ' + IntToStr(Length(Gold)));
    Fx.CopyFixture(CFixture, 'print');
    var W: string:= Fx.P('print');
    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas']);
    FRec.Add('print: exit 0', R.ExitCode = 0, Format('exit %d err [%s]', [R.ExitCode, R.StdErr]));
    FRec.Add('print: stdout is the golden block', string.Join(#10, LinesOf(R.StdOut)) = string.Join(#10, Gold), 'first lines: ' + Copy(R.StdOut, 1, CShow));
    FRec.Add('print: status line on stderr', C4Rx(R.StdErr, 'uFolders: planned \(4 matched, 1 mismatch, 1 missing params, 1 missing fields\)'), R.StdErr);
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--step-size', '500', '--progress-form', 'frmLoader2019_Main']);
    FRec.Add('print: --step-size reaches the block', C4Rx(R.StdOut, 'STEPSIZE = 500;'), R.StdOut);
    FRec.Add('print: --progress-form reaches the block', C4Rx(R.StdOut, 'frmLoader2019_Main'), R.StdOut);
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--step-size', '0']);
    FRec.Add('print: --step-size 0 is a usage error', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode));
    Fx.CopyFixture(CFixture, 'plan');
    W:= Fx.P('plan');
    var Before: string:= TreeHash(W);
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--plan']);
    FRec.Add('plan: exit 0', R.ExitCode = 0, Format('exit %d err [%s]', [R.ExitCode, R.StdErr]));
    FRec.Add('plan: stdout is a unified diff', C4Rx(R.StdOut, '(?m)^@@ -\d+,0 \+\d+,\d+ @@') and C4Rx(R.StdOut, '(?m)^\+const'), R.StdOut);
    FRec.Add('plan: nothing written (hash check)', TreeHash(W) = Before, 'tree changed');
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--project', W + '\PaDemo.dproj', '--all', '--plan', '--json']);
    var J: TJSONValue:= TT46.Parse(R.StdOut);
    var Uf: TJSONObject:= nil;
    var Ut: TJSONObject:= nil;
    for var O: TJSONObject in C4Objs(J, 'units') do
    begin
      if SameText(C4Str(O, 'unit'), 'uFolders') then
        Uf:= O;
      if SameText(C4Str(O, 'unit'), 'uTestHelper') then
        Ut:= O;
    end;
    FRec.Add('json: parses, mode plan', (J <> nil) and (C4Str(J, 'mode') = 'plan'), R.StdOut);
    FRec.Add('json: uFolders planned with counts', PlannedCounts(Uf), R.StdOut);
    FRec.Add('json: uTestHelper excluded', (Ut <> nil) and (C4Str(Ut, 'status') = 'excluded'), R.StdOut);
    FRec.Add('json: project plan wrote nothing', TreeHash(W) = Before, 'tree changed');
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--query', 'qNope']);
    FRec.Add('query: an absent --query is exit 1, no fallback', (R.ExitCode = 1) and (R.StdOut = '') and C4Rx(R.StdErr, 'no-block'), Format('exit %d [%s]', [R.ExitCode, R.StdErr]));
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--table', 'tblNope']);
    FRec.Add('table: an absent --table is exit 1', R.ExitCode = 1, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--query', 'QINS', '--table', 'tblfolders']);
    FRec.Add('query/table: the named pair is accepted (case-insensitive)', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--plan', '--apply', '--project', W + '\PaDemo.dproj']);
    FRec.Add('flags: --plan --apply is exit 2', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas', '--apply']);
    FRec.Add('flags: --apply without --project is exit 2', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['repo', 'gen-param-array']);
    FRec.Add('flags: no --in / --all is exit 2', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode));
    Fx.CopyFixture(CFixture, 'binary');
    W:= Fx.P('binary');
    TFile.WriteAllBytes(W + '\uFolders.dfm', [$54, $50, $46, $30, 0, 1, 2, 3]);  // dl:ok magic-literal@ffb1 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas']);
    FRec.Add('binary dfm: a binary-dfm line, exit 1', (R.ExitCode = 1) and C4Rx(R.StdErr, 'uFolders: binary-dfm'), Format('exit %d [%s]', [R.ExitCode, R.StdErr]));
    TFile.Delete(W + '\uFolders.dfm');
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uFolders.pas']);
    FRec.Add('missing dfm: a missing-dfm line, exit 1', (R.ExitCode = 1) and C4Rx(R.StdErr, 'uFolders: missing-dfm'), Format('exit %d [%s]', [R.ExitCode, R.StdErr]));
    Fx.CopyFixture(CFixture, 'apply');
    W:= Fx.P('apply');
    var Helper: string:= THashSHA2.GetHashStringFromFile(W + '\uTestHelper.pas');
    R:= TT4eDcc.GatedRun(TT3.Exe, ['repo', 'gen-param-array', '--project', W + '\PaDemo.dproj', '--all', '--apply', '--platform', 'win64'], Fx.Work);
    FRec.Add('apply: exit 0', R.ExitCode = 0, Format('exit %d out [%s] err [%s]', [R.ExitCode, R.StdOut, R.StdErr]));
    FRec.Add('apply: status applied', C4Rx(R.StdOut, 'uFolders: applied'), R.StdOut);
    var Txt: string:= TFile.ReadAllText(W + '\uFolders.pas');
    FRec.Add('apply: the commented block is in the unit', TRegEx.IsMatch(Txt, '\{\r\nconst\r\n  STEPSIZE = 20000;.*\r\n\}\r\n// endregion DL-PARAM-ARRAY\r\nend\.', [roSingleLine]));
    FRec.Add('apply: the backup .BCK1 exists', TFile.Exists(W + '\uFolders.pas.BCK1'));
    FRec.Add('apply: the excluded unit is untouched', THashSHA2.GetHashStringFromFile(W + '\uTestHelper.pas') = Helper);
    FRec.Add('apply: the gate built the project (compile gate lines)', C4Rx(R.StdErr, 'compile gate'), R.StdErr);
    Fx.CopyFixture(CFixture, 'break');
    W:= Fx.P('break');
    Before:= TreeHash(W);
    SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', '1');
    try
      R:= TT4eDcc.GatedRun(TT3.Exe, ['repo', 'gen-param-array', '--project', W + '\PaDemo.dproj', '--all', '--apply', '--platform', 'win64'], Fx.Work);
    finally
      SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', nil);
    end;
    FRec.Add('rollback: exit 1', R.ExitCode = 1, Format('exit %d err [%s]', [R.ExitCode, R.StdErr]));
    FRec.Add('rollback: bytes identical (POSITIVE CONTROL for apply)', TreeHash(W) = Before, 'tree changed');
    FRec.Add('rollback: refused-by-gate reported', C4Rx(R.StdOut, 'refused-by-gate') or C4Rx(R.StdErr, 'refused-by-gate|REFUSED'), R.StdOut + R.StdErr);  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152GenpaimplCliTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152GenpaimplCliTest.T1V152GenpaimplCliCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152GenpaimplCliCheck', ['golden block read from the engine tests',
    'print: exit 0',
    'print: stdout is the golden block',
    'print: status line on stderr',
    'print: --step-size reaches the block',
    'print: --progress-form reaches the block',
    'print: --step-size 0 is a usage error',
    'plan: exit 0',
    'plan: stdout is a unified diff',
    'plan: nothing written (hash check)',
    'json: parses, mode plan',
    'json: uFolders planned with counts',
    'json: uTestHelper excluded',
    'json: project plan wrote nothing',
    'query: an absent --query is exit 1, no fallback',
    'table: an absent --table is exit 1',
    'query/table: the named pair is accepted (case-insensitive)',
    'flags: --plan --apply is exit 2',
    'flags: --apply without --project is exit 2',
    'flags: no --in / --all is exit 2',
    'binary dfm: a binary-dfm line, exit 1',
    'missing dfm: a missing-dfm line, exit 1',
    'apply: exit 0', 'apply: status applied', 'apply: the commented block is in the unit', 'apply: the backup .BCK1 exists',
    'apply: the excluded unit is untouched', 'apply: the gate built the project (compile gate lines)',
    'rollback: exit 1', 'rollback: bytes identical (POSITIVE CONTROL for apply)', 'rollback: refused-by-gate reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152GenpaimplCliTest);

end.
