unit DLT.AsyncProc.V161Gate;

/// <summary>Twin of tests\autotest\run_v161_GATE.ps1 (lane GATE, 1.61, PLAN-161 row 19): `lint --fix --apply` writes through the compile gate and now listens on the stand-down channel like extract-method (B21) -- the stand-down verb stops the parked after-build, the write is rolled back, the verb exits 1 and the tree is byte-identical. S1 is the source check (ControlChannelEnabledFor admits 'lint --fix'); P1 is the positive control on the same harness (extract-method), G1 the lint --fix case.</summary>
/// <remarks>7 runner checks -> 7 tests, ids = the runner's labels. The harness is the runner's: an rsvars stub bat that calls the real rsvars.bat and then parks the AFTER-build (a .BCK backup in the project folder = the write happened) behind a flag file and a long ping, started as a SPAWNED engine through TDLAsyncProcess (the in-process tester is a host that opens no control channel); the twin polls the flag, sends the stand-down verb for the project DB, waits for the verb to end (killed on timeout) and hashes the tree before and after. Needs dcc (rsvars.bat) for P1 / G1: without it those six checks are skipped like the runner's SKIP. Category asyncproc.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_GATE.ps1 twin.</summary>
  [TestFixture]
  [Category('asyncproc')]
  TDLAsyncProcV161GateTest = class
  strict private
    FRec: TC4Rec;
    FSkipped: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  System.Hash,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-18 ASYNCPROC: the runner's own -Rsvars default; the checks needing a compiler are skipped when it is absent
  ID_S1 = 'S1 ControlChannelEnabledFor names ''lint --fix''';
  ID_P1A = 'P1a setup: the after-build parked';
  ID_P1B = 'P1b shutdown stops it: exit 1 (rolled back), not killed';
  ID_P1C = 'P1c the tree is byte-identical to before';
  ID_G1A = 'G1a setup: the after-build parked';
  ID_G1B = 'G1b shutdown stops it: exit 1 (rolled back), not killed';
  ID_G1C = 'G1c the tree is byte-identical to before';
  PARK_WAIT_MS = 300000;  { the runner's 300 s }
  STOP_WAIT_MS = 60000;
  POLL_MS = 250;
  BUILD_TIMEOUT = '600';
  STAND_DOWN_WAIT = '60';
  HOST_OCTET_RANGE = 248;
  HOST_OCTET_MIN = 2;

type
  TFx = record
    Dir, Db, Proj, Basic: string;
    Line: Integer;
  end;

  TParked = record
    Parked: Boolean;
    Code: Integer;  { -1 = had to be killed (the runner's $null) }
    Same: Boolean;
  end;

{ SHA1 of every file of the tree except the runner's exclusions, name-ordered, one "name|hash" per line. }
function TreeHash(const pDir: string): string;
const
  SKIP_EXT = '.sqlite .dcu .exe .rsm .map .drc .sqlite-wal .sqlite-shm .res .identcache .local .flag .log .err .out';
var
  Files: TList<string>;
begin
  Files:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    begin
      var Name: string:= TPath.GetFileName(F);
      if SameText(Name, 'nul') or ContainsText(' ' + SKIP_EXT + ' ', ' ' + TPath.GetExtension(F) + ' ') then Continue;
      if TRegEx.IsMatch(F, '\\Win64\\|\\Win32\\|\\__history\\|\\__recovery\\', [roIgnoreCase]) then Continue;  // dl:ok hardcoded-absolute-path@86df -- REVIEWED 2026-12-18 ASYNCPROC: the runner's folder-exclusion regex (build output, history), not a path to open
      Files.Add(F);
    end;
    Files.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    Result:= '';
    for var F: string in Files do
      Result:= Result + (if Result = '' then '' else #10) + TPath.GetFileName(F) + '|' + THashSHA1.GetHashStringFromFile(F).ToUpper;
  finally
    Files.Free;
  end;
end;

{ narrowparam project + Basic.pas (extract-method fixture) with one redundant-parentheses finding. }
function NewFx(const pRoot, pTag: string): TFx;
begin
  Result.Dir:= TPath.Combine(pRoot, pTag);
  TDirectory.CreateDirectory(Result.Dir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\refactor\narrowparam')) do
    TFile.Copy(F, TPath.Combine(Result.Dir, TPath.GetFileName(F)));
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo('tests\refactor\extractmethod\Basic.pas'), TEncoding.ASCII);
  Text:= StringReplace(StringReplace(Text, #13#10, #10, [rfReplaceAll]), #10, #13#10, [rfReplaceAll]);
  Text:= Text.Replace('t := a + 1;', 't := ((a + 1));');
  Result.Basic:= TPath.Combine(Result.Dir, 'Basic.pas');
  TFile.WriteAllText(Result.Basic, Text, TEncoding.ASCII);
  var Dpr: string:= TPath.Combine(Result.Dir, 'NarrowParam.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('NpUse in ''NpUse.pas'';', 'NpUse in ''NpUse.pas'',' + #13#10 + '  Basic in ''Basic.pas'';'), TEncoding.ASCII);
  Result.Proj:= TPath.Combine(Result.Dir, 'NarrowParam.dproj');
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Result.Proj, '--db', Result.Db, '--library-db', 'none'], pRoot);
  if R.ExitCode <> 0 then raise EOSError.CreateFmt('index %s exit %d', [pTag, R.ExitCode]);
  var Lines: TArray<string>:= Text.Split([#13#10]);
  Result.Line:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], 't := \(\(a \+ 1\)\)') then
    begin
      Result.Line:= I + 1;
      Break;
    end;
end;

{ Starts the verb with an rsvars stub that parks the AFTER-build, then sends the stand-down verb for the project DB. }
function InvokeParkedStandDown(const pRoot, pTag: string; const pFx: TFx; const pVerbArgs: TArray<string>; out pErr: string): TParked;
begin
  Result:= Default(TParked);
  pErr:= '';
  var Before: string:= TreeHash(pFx.Dir);
  var Flag: string:= TPath.Combine(pRoot, pTag + '-parked.flag');
  var Bat: string:= TPath.Combine(pRoot, pTag + '-rsvars.bat');
  var PingHost: string:= Format('127.%d.%d.%d', [HOST_OCTET_MIN + Random(HOST_OCTET_RANGE), HOST_OCTET_MIN + Random(HOST_OCTET_RANGE), HOST_OCTET_MIN + Random(HOST_OCTET_RANGE)]);
  TFile.WriteAllText(Bat,
    '@echo off' + #13#10 +
    'call "' + RSVARS + '"' + #13#10 +
    'if not exist "' + pFx.Dir + '\*.BCK*" goto :eof' + #13#10 +
    'echo.> "' + Flag + '"' + #13#10 +
    'ping -n 300 ' + PingHost + ' > nul' + #13#10, TEncoding.ASCII);
  var Args: TArray<string>:= pVerbArgs + ['--rsvars', Bat, '--build-timeout', BUILD_TIMEOUT];
  var Run: TDLAsyncProcess:= TDLAsyncProcess.Start(TDLPaths.EngineExe, Args, pRoot);
  try
    var Waited: Integer:= 0;
    while (not TFile.Exists(Flag)) and Run.Running and (Waited < PARK_WAIT_MS) do
    begin
      Run.WaitFor(POLL_MS);
      Inc(Waited, POLL_MS);
    end;
    Result.Parked:= TFile.Exists(Flag) and Run.Running;
    if Result.Parked then
    begin
      TDLProcess.Run(TDLPaths.EngineExe, ['shut' + 'down', '--db', pFx.Db, '--wait', STAND_DOWN_WAIT], pRoot);
      if Run.WaitFor(STOP_WAIT_MS) then Result.Code:= Run.ExitCode
      else
      begin
        Run.Kill;
        Result.Code:= -1;
      end;
      Result.Same:= TreeHash(pFx.Dir) = Before;
    end
    else Run.Kill;
    pErr:= Run.StdErrSoFar;
  finally
    Run.Free;  { the job kills the parked ping the runner hunted by its host name }
  end;
end;

procedure TDLAsyncProcV161GateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Cc: string:= TFile.ReadAllText(TDLPaths.Repo('src\core\DRagLint.Core.ControlChannel.pas'));
  FRec.Add(ID_S1, TRegEx.IsMatch(Cc, 'function ControlChannelEnabledFor\(.*?MatchText\(ACommand, \[[^\]]*''lint --fix''[^\]]*\]\)', [roSingleLine, roIgnoreCase]),
    'ControlChannelEnabledFor does not name lint --fix');
  FSkipped:= not TFile.Exists(RSVARS);
  if FSkipped then Exit;
  var Root: string:= TDLWorkDir.New('v161gate');
  try
    var Err: string;
    var Fx: TFx:= NewFx(Root, 'p1');
    var R: TParked:= InvokeParkedStandDown(Root, 'p1', Fx, ['extract-method', '--file', Fx.Basic, '--from-line', IntToStr(Fx.Line),
      '--to-line', IntToStr(Fx.Line + 1), '--name', 'Extracted', '--apply', '--db', Fx.Db], Err);
    FRec.Add(ID_P1A, R.Parked, Err);
    FRec.Add(ID_P1B, R.Code = 1, 'exit ' + IntToStr(R.Code));
    FRec.Add(ID_P1C, R.Same);
    Fx:= NewFx(Root, 'g1');
    R:= InvokeParkedStandDown(Root, 'g1', Fx, ['lint', '--file', Fx.Basic, '--db', Fx.Db, '--library-db', 'none', '--fix', '--fix-line',
      IntToStr(Fx.Line), '--fix-rule', 'redundant-parentheses', '--apply'], Err);
    FRec.Add(ID_G1A, R.Parked, Err);
    FRec.Add(ID_G1B, R.Code = 1, 'exit ' + IntToStr(R.Code));
    FRec.Add(ID_G1C, R.Same);
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLAsyncProcV161GateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLAsyncProcV161GateTest.T1GateCheck(const pId: string);
begin
  if FSkipped and (pId <> ID_S1) then
  begin
    Assert.Pass('SKIP ' + pId + ': no rsvars.bat (as the runner)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GateCheck', [ID_S1, ID_P1A, ID_P1B, ID_P1C, ID_G1A, ID_G1B, ID_G1C]);
  TDUnitX.RegisterTestFixture(TDLAsyncProcV161GateTest);

end.
