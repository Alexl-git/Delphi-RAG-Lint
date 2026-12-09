unit DLT.T4e3.V156Gcpp;

/// <summary>Twin of run_v156_GCPP.ps1 : GridCopyCmdTests.exe (the model of the Copy Grid Columns IDE command, built gated) chained with what the engine prints for the gridcopy fixture form (E1..E7), the written form compiled (gated) and loaded; 10 checks -> 10 tests.</summary>
/// <remarks>Port of run_v156_GCPP.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. A red build stops the runner's second part (its checks are then "not reached"). Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_GCPP.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V156GcppTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3V156GcppCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e3.Common;

const
  CHECKS: array[0..9] of string = (
    'P0 the model runner builds',
    'P1 the model cases all pass',
    'E0 engine present',
    'E1 --list --json of the engine: the model reads the three views',
    'E2 --list --from V --json: the model reads the events, view and column ones',
    'E3 the dry run --json of the engine: the model reads the plan and writes its --select file',
    'E4 the --select run writes exactly the form the model planned: new columns in the DFM, a backup beside it',
    'E5 the written form COMPILES with DevExpress',
    'E6 the written form LOADS: the copied column exists on the banded view',
    'E7 one column event (the model''s --from-column): a plan the model reads (the column already exists in the target)');

var
  GWork: string;
  GRunner: string;

function CopyGrid(const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'copy-grid', '--project', TPath.Combine(GWork, 'none.dproj')];
  for var S: string in pMore do
    A:= A + [S];
  Result:= TT4e3.Eng(A, GWork);
end;

function Model(const pArgs: array of string): string;
begin
  var A: TArray<string>:= [];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= string.Join(#10, TT4e3.Lines(TT4e3.RunExe(GRunner, A, GWork).StdOut.TrimRight([#13, #10])));
end;

function NewForm(const pDir: string; pWithLoad: Boolean): string;  // dl:ok boolean-flag-parameter@fb00 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  Result:= pDir;
  TDirectory.CreateDirectory(pDir);
  var Names: TArray<string>:= ['uCopy.dfm', 'uCopy.pas'];
  if pWithLoad then
    Names:= Names + ['GridCopyLoad.dpr'];
  for var F: string in Names do
    TFile.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\gridcopy\' + F), TPath.Combine(pDir, F), True);
end;

procedure Part2(pSeq: TT4e3Seq);
begin
  var D: string:= NewForm(TPath.Combine(GWork, 'form'), True);
  var Dfm: string:= TPath.Combine(D, 'uCopy.dfm');
  var F1: string:= TPath.Combine(GWork, 'list.json');
  var F2: string:= TPath.Combine(GWork, 'plan.json');
  var Sel: string:= TPath.Combine(GWork, 'select.txt');
  var R: TDLProcResult:= CopyGrid(['--dfm', Dfm, '--list', '--json']);
  TFile.WriteAllText(F1, R.StdOut, TEncoding.UTF8);
  var T: string:= Model(['--list', F1]);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(T, 'views: 3 ') and TT4e3.Rx(T, 'view tvMain TcxGridDBTableView 3') and TT4e3.Rx(T, 'view cvMain '),
    'exit=' + IntToStr(R.ExitCode) + ' ' + T);
  R:= CopyGrid(['--dfm', Dfm, '--list', '--from', 'tvMain', '--json']);
  TFile.WriteAllText(F1, R.StdOut, TEncoding.UTF8);
  T:= Model(['--list', F1]);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(T, 'event tvMain OnCustomDrawCell tvMainCustomDrawCell False') and TT4e3.Rx(T, 'event \w+ OnGetDisplayText \w+ True'),
    'exit=' + IntToStr(R.ExitCode) + ' ' + T);
  R:= CopyGrid(['--dfm', Dfm, '--from', 'tvMain', '--to', 'bvMain', '--dry-run', '--json']);
  TFile.WriteAllText(F2, R.StdOut, TEncoding.UTF8);
  T:= Model(['--plan', F2, Sel]);
  var SelText: string:= '';
  if TFile.Exists(Sel) then
    SelText:= TFile.ReadAllText(Sel);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(T, 'plan: [0-9A-F]{16} \d+ changes, [1-9]\d* checked') and TT4e3.Rx(SelText, '(?m)^# plan [0-9A-F]{16}\r?$'),
    'exit=' + IntToStr(R.ExitCode) + ' ' + T + ' sel=[' + SelText + ']');
  var Before: string:= TT4e3.HashOf(Dfm);
  R:= CopyGrid(['--dfm', Dfm, '--from', 'tvMain', '--to', 'bvMain', '--select', Sel]);
  var Text: string:= TFile.ReadAllText(Dfm);
  pSeq.Add((R.ExitCode = 0) and (TT4e3.HashOf(Dfm) <> Before) and TT4e3.Rx(Text, 'bvMainCODE: TcxGridDBBandedColumn')
    and (Length(TDirectory.GetFiles(D, '*.before-write-dfm-*')) >= 1), 'exit=' + IntToStr(R.ExitCode) + ' out=[' + R.StdOut + ']');
  var B2: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_gridcopy_form_local.bat'), [D]);
  var Built2: Boolean:= B2.Both.Contains('BUILD_EXITCODE=0');
  pSeq.Add(Built2, Copy(B2.Both, Length(B2.Both) - 600, 600));  // dl:ok magic-literal@9225, large-magic-number@9225 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  if Built2 then
  begin
    var Load: string:= TT4e3.RunExe(TPath.Combine(D, 'GridCopyLoad.exe'), [], GWork).StdOut.Trim;
    pSeq.Add(TT4e3.Rx(Load, 'bvMainCODE\|TcxGridDBBandedColumn') and not TT4e3.Rx(Load, 'Exception|EReadError'), Load);
  end
  else
    pSeq.Add(False, 'not reached: the form did not compile (the runner records no E6 then)');
  var D2: string:= NewForm(TPath.Combine(GWork, 'form2'), False);
  var Dfm2: string:= TPath.Combine(D2, 'uCopy.dfm');
  R:= CopyGrid(['--dfm', Dfm2, '--list', '--from', 'tvMain', '--json']);
  TFile.WriteAllText(F1, R.StdOut, TEncoding.UTF8);
  var ColName: string:= '';
  for var L: string in TT4e3.Lines(Model(['--list', F1])) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^event (\w+) OnGetDisplayText \w+ True', [roIgnoreCase]);
    if M.Success then
    begin
      ColName:= M.Groups[1].Value;
      Break;
    end;
  end;
  CopyGrid(['--dfm', Dfm2, '--from', 'tvMain', '--to', 'bvMain', '--apply']); // the target column must exist first: the engine refuses a column event otherwise
  R:= CopyGrid(['--dfm', Dfm2, '--from', 'tvMain', '--to', 'bvMain', '--event', 'OnGetDisplayText', '--from-column', ColName, '--dry-run', '--json']);
  TFile.WriteAllText(F2, R.StdOut, TEncoding.UTF8);
  T:= Model(['--plan', F2, Sel]);
  pSeq.Add((R.ExitCode = 0) and (ColName <> '') and TT4e3.Rx(T, 'plan: [0-9A-F]{16} \d+ changes'),
    'col=[' + ColName + '] exit=' + IntToStr(R.ExitCode) + ' ' + T + ' out=[' + R.StdOut + ']');
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  var Out1: string:= TPath.Combine(pWork, 'model');
  TDirectory.CreateDirectory(Out1);
  GRunner:= TPath.Combine(Out1, 'GridCopyCmdTests.exe');
  var Built: Boolean:= TT4e3.BuildSoft(pSeq, 'build\_build_plugin_gridcopy_tests_local.bat', [Out1], 'Error');
  if Built then
  begin
    var Lines: string:= TT4e3.RunExe(GRunner, [], pWork).StdOut;
    var M: TMatch:= TRegEx.Match(TT4e3.LastLine(Lines, '^Summary: pass=(\d+) fail=(\d+)'), 'pass=(\d+) fail=(\d+)');
    pSeq.Add(M.Success and (StrToInt(M.Groups[2].Value) = 0) and (StrToInt(M.Groups[1].Value) >= 25), TT4e3.LastLine(Lines, 'FAIL|EXC')); // dl:ok magic-literal@2e0b, large-magic-number@2e0b -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's own floor of 25 model cases; REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    if not pSeq.Add(TDLPaths.EngineExe <> '', 'not found: engine', True) then
      Exit;
    Part2(pSeq);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3v156gcpp');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V156GcppTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V156GcppTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V156GcppTest.T4e3V156GcppCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V156GcppCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V156GcppTest);

end.