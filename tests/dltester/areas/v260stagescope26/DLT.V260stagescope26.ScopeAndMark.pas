unit DLT.V260stagescope26.ScopeAndMark;

/// <summary>2.6: (1) `stop-now --exe-dir F` and build\stage-engine.ps1 reach only the engines whose exe is in folder F: two engine copies index
/// in two folders, staging into one stops that one and the other finishes. (2) An index run that is stopped or killed leaves its database marked:
/// `info`, `query`, `lint`, `lint-all`, the MCP server and the language server say how far it came; the same command run to its end clears it; a
/// completed database and one without the mark (built before 2.6) are never reported. (3) The installer asks with the NEW engine, from its temporary
/// folder, only the engines of the folder it installs into. (4) A library whose incremental run did not finish is not READY for a project run.</summary>
/// <remarks>Never sends an unscoped stop: every request names a scratch folder of this test, so no engine of another session is reached (an engine
/// older than 2.6 refuses --exe-dir and asks nobody). LOCALAPPDATA is redirected for the stage script, so no real IDE sees its hold. The runs are
/// slowed with the engine's own test hooks in the child's environment only.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Scoped stand-down, with two real engine copies.</summary>
  [TestFixture]
  [Category('v260stagescope26')]
  TDLV260StageScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1StageScopeCheck(const pId: string);
  end;

  /// <summary>The mark of an unfinished index run, through every reader.</summary>
  [TestFixture]
  [Category('v260stagescope26')]
  TDLV260IndexRunMarkTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexRunMarkCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Paths,
  DLT.Process,
  DLT.T4cs2.Common,
  DLT.T4f.Common;

const
  UNIT_COUNT      = 24;
  SCOPE_UNITS     = 60;
  KILL_AFTER      = 18;    { parsed units before the kill, 400 ms each: past the first commit of the file batch (5 s) }
  POLL_MS         = 20;
  WALK_WAIT_MS    = 60000;
  FINISH_WAIT_MS  = 180000;
  STAGE_WAIT_MS   = 300000;
  STOOD_DOWN_CODE = 4;
  REFUSED_CODE    = 2;
  UNKNOWN_ARG_CODE = 3;
  MTIME_AHEAD_S   = 2;
  FILE_DELAY_ENV  = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS=400';
  CALLS_HOLD_ENV  = 'DRAGLINT_TEST_CALLS_START_DELAY_MS=20000';
  ENV_DEFAULTS    = 'DRAGLINT_CONTEXT_DEFAULTS';
  RX_PARSED       = ' -> \d+ symbols';
  RX_CALLS_RUN    = 'stage: calls -- started';
  RX_INCOMPLETE   = 'INCOMPLETE';

  ID_S1  = 'S1 both engine copies index';
  ID_S2  = 'S2 a dry run with --exe-dir lists the engine of that folder';
  ID_S3  = 'S3 ... and not the one of the other folder';
  ID_S4  = 'S4 a missing folder is refused, exit 2';
  ID_S5  = 'S5 an empty folder name is refused';
  ID_S6  = 'S6 --all together with --exe-dir is refused, exit 2';
  ID_S7  = 'S7 both engines still run after the refusals';
  ID_S8  = 'S8 stage-engine.ps1 stages into the folder of the second engine';
  ID_S9  = 'S9 the engine of that folder stood down cleanly, exit 4';
  ID_S10 = 'S10 the index run of the other folder goes on';
  ID_S11 = 'S11 ... finishes, exit 0, with every file';
  ID_S12 = 'S12 ... and its database is not reported as incomplete';
  ID_S13 = 'S13 the database of the stopped run is reported as incomplete, with its counts';
  ID_S14 = 'S14 the installer asks only the engines of its own folder, with the new engine, never all';
  ID_S15 = 'S15 the files the installer extracts are enough to list the engine of one folder';

  ID_M1  = 'M1 control: a completed index is not reported by info, query, lint, lint-all';
  ID_M2  = 'M2 control: an index without the mark (before 2.6) is not reported';
  ID_M3  = 'M3 the run was alive when it was killed in the walk';
  ID_M4  = 'M4 info --json: verdict incomplete, incomplete true, how many files of how many';
  ID_M5  = 'M5 info text says INCOMPLETE and gives the command';
  ID_M6  = 'M6 query says it';
  ID_M7  = 'M7 lint says it';
  ID_M8  = 'M8 lint-all says it';
  ID_M9  = 'M9 the MCP server says it';
  ID_M10 = 'M10 the language server says it (window/showMessage, shown by the plugin)';
  ID_M11 = 'M11 a run over one file does not clear the mark';
  ID_M12 = 'M12 the same command, run to its end, clears it for every reader';
  ID_M13 = 'M13 a run killed while linking is marked too';
  ID_M14 = 'M14 control: the MCP server and the language server are silent on the completed index';
  ID_M15 = 'M15 a project run that is killed names the project command and its exact total';
  ID_M16 = 'M16 a project run to its end clears it';
  ID_M17 = 'M17 control: a completed library is READY for a project run';
  ID_M18 = 'M18 a library whose incremental run was killed is NOT READY, with the reason';
  ID_M19 = 'M19 ... and READY again after the run to its end';

type
  /// <summary>The scenario could not be set up.</summary>
  EStageScopeSetup = class(Exception);

function LogText(const pPath: string): string;
begin
  Result:= TEncoding.UTF8.GetString(T4ReadShared(pPath));
end;

/// <summary>Waits until pLog holds pPattern pTimes times. False when the process ended first or the time is up.</summary>
function WaitForLog(pProc: TT4Proc; const pLog, pPattern: string; pTimes: Integer): Boolean;
begin
  var Deadline: UInt64:= GetTickCount64 + WALK_WAIT_MS;
  var Rx: TRegEx:= TRegEx.Create(pPattern);
  while (GetTickCount64 < Deadline) and not pProc.HasExited do
  begin
    if Rx.Matches(LogText(pLog)).Count >= pTimes then Exit(not pProc.HasExited);
    Sleep(POLL_MS);
  end;
  Result:= False;
end;

procedure WriteUnits(const pDir: string; pCount: Integer);
begin
  TDirectory.CreateDirectory(pDir);
  for var I: Integer:= 1 to pCount do
    TFile.WriteAllText(TPath.Combine(pDir, Format('Mark%d.pas', [I])),
      Format('unit Mark%0:d;'#13#10#13#10'interface'#13#10#13#10'procedure Work%0:d(A: Integer);'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure Work%0:d(A: Integer);'#13#10'begin'#13#10'  if A > 0 then Work%0:d(A - 1);'#13#10'end;'#13#10#13#10'end.'#13#10, [I]), TEncoding.ASCII);
end;

/// <summary>Edits every unit, so the next run parses all of them again.</summary>
procedure TouchUnits(const pDir: string);
begin
  for var F: string in TDirectory.GetFiles(pDir, '*.pas') do
  begin
    TFile.AppendAllText(F, '{ edited }'#13#10, TEncoding.ASCII);
    TFile.SetLastWriteTimeUtc(F, IncSecond(TTimeZone.Local.ToUniversalTime(Now), MTIME_AHEAD_S));
  end;
end;

function Engine(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork);
end;

{ ---- scoped stand-down ---- }

/// <summary>A runnable copy of the engine under test in a folder of its own.</summary>
function EngineCopy(const pDir: string): string;
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(ExtractFileDir(TDLPaths.EngineExe)) do
    if MatchStr(ExtractFileExt(F).ToLower, ['.dll', '.json', '.castlib']) then TFile.Copy(F, TPath.Combine(pDir, ExtractFileName(F)));
  Result:= TPath.Combine(pDir, 'drag-lint.exe');
  TFile.Copy(TDLPaths.EngineExe, Result);
end;

function PwshPath: string;
begin
  Result:= FileSearch('pwsh.exe', System.SysUtils.GetEnvironmentVariable('PATH'));
  if Result = '' then Result:= 'C:\Program Files\PowerShell\7\pwsh.exe';
end;

/// <summary>The body of the installer's StopRunningEngines.</summary>
function InstallerStopBody: string;
begin
  var Iss: string:= TFile.ReadAllText(TDLPaths.Repo('installer\drag-lint.iss'));
  var From: Integer:= Pos('procedure StopRunningEngines;', Iss);
  var UpTo: Integer:= Pos('function PrepareToInstall', Iss);
  if (From = 0) or (UpTo <= From) then raise EStageScopeSetup.Create('drag-lint.iss: StopRunningEngines not found before PrepareToInstall');
  Result:= Copy(Iss, From, UpTo - From);
end;

/// <summary>Records S14 and S15: what the installer runs, and that the files it extracts are enough to run it.</summary>
procedure CheckInstallerStop(pFx: TC4Fx; pRec: TC4Rec; const pDirB, pDbA, pDbB: string);
begin
  var Body: string:= InstallerStopBody;
  pRec.Add(ID_S14, Body.Contains('stop-now --exe-dir') and Body.Contains('ExpandConstant(''{tmp}\drag-lint.exe'')') and
    not Body.Contains('shutdown --all') and not Body.Contains('stop-now --all'), Body);
  var Tmp: string:= pFx.P('setup-tmp');
  TDirectory.CreateDirectory(Tmp);
  for var M: TMatch in TRegEx.Matches(Body, 'ExtractTemporaryFile\(''([^'']+)''\)') do
  begin
    var Source: string:= TPath.Combine(ExtractFileDir(TDLPaths.EngineExe), M.Groups[1].Value);
    if TFile.Exists(Source) then TFile.Copy(Source, TPath.Combine(Tmp, M.Groups[1].Value)); { vcruntime140.dll is not in a build folder }
  end;
  var Exe: string:= TPath.Combine(Tmp, 'drag-lint.exe');
  if not TFile.Exists(Exe) then
  begin
    pRec.Add(ID_S15, False, 'the installer extracts no engine');
    Exit;
  end;
  var Dry: TDLProcResult:= TDLProcess.Run(Exe, ['stop-now', '--exe-dir', pDirB, '--dry-run'], pFx.Work);
  pRec.Add(ID_S15, (Dry.ExitCode = 0) and Dry.StdOut.Contains(pDbB) and not Dry.StdOut.Contains(pDbA), Dry.Both);
end;

procedure RunScope(pFx: TC4Fx; pRec: TC4Rec);
begin
  WriteUnits(pFx.P('src'), SCOPE_UNITS);
  var DirA: string:= pFx.P('engine-a');
  var DirB: string:= pFx.P('engine-b');
  var DbA: string:= pFx.P('a.sqlite');
  var DbB: string:= pFx.P('b.sqlite');
  var LogA: string:= pFx.P('a.log');
  var LogB: string:= pFx.P('b.log');
  var ExeB: string:= EngineCopy(DirB);
  var RunA: TT4Proc:= TT4Proc.Create(EngineCopy(DirA), ['index', pFx.P('src'), '--db', DbA], pFx.Work, LogA, LogA + '.err', [FILE_DELAY_ENV]);
  try
    var RunB: TT4Proc:= TT4Proc.Create(ExeB, ['index', pFx.P('src'), '--db', DbB], pFx.Work, LogB, LogB + '.err', [FILE_DELAY_ENV]);
    try
      pRec.Add(ID_S1, WaitForLog(RunA, LogA, RX_PARSED, 2) and WaitForLog(RunB, LogB, RX_PARSED, 2), LogText(LogA) + LogText(LogB));

      var Dry: TDLProcResult:= Engine(['stop-now', '--exe-dir', DirB, '--dry-run'], pFx.Work);
      pRec.Add(ID_S2, (Dry.ExitCode = 0) and Dry.StdOut.Contains(DbB), Dry.Both);
      pRec.Add(ID_S3, (Dry.ExitCode = 0) and not Dry.StdOut.Contains(DbA), Dry.Both);
      var Bad: TDLProcResult:= Engine(['stop-now', '--exe-dir', pFx.P('nowhere')], pFx.Work);
      pRec.Add(ID_S4, Bad.ExitCode = REFUSED_CODE, Bad.Both);
      Bad:= Engine(['stop-now', '--exe-dir', ''], pFx.Work);
      pRec.Add(ID_S5, (Bad.ExitCode = REFUSED_CODE) or (Bad.ExitCode = UNKNOWN_ARG_CODE), Bad.Both); { the RTL drops an empty last argument: --exe-dir is then unknown }
      { safe on an engine that does not know --exe-dir: it stops at the unknown argument }
      Bad:= Engine(['stop-now', '--exe-dir', DirB, '--all'], pFx.Work);
      pRec.Add(ID_S6, Bad.ExitCode = REFUSED_CODE, Bad.Both);
      pRec.Add(ID_S7, not RunA.HasExited and not RunB.HasExited);
      CheckInstallerStop(pFx, pRec, DirB, DbA, DbB);

      TDirectory.CreateDirectory(pFx.P('appdata'));
      var StageLog: string:= pFx.P('stage.log');
      var Stage: TT4Proc:= TT4Proc.Create(PwshPath, ['-NoProfile', '-File', TDLPaths.Repo('build\stage-engine.ps1'), '-FreshExe', TDLPaths.EngineExe,
        '-Target', ExeB, '-TimeoutSec', '60', '-HoldSeconds', '1', '-StandDownWaitSec', '60'], pFx.Work, StageLog, StageLog + '.err',
        ['LOCALAPPDATA=' + pFx.P('appdata')]);
      try
        var Ended: Boolean:= Stage.WaitMs(STAGE_WAIT_MS);
        pRec.Add(ID_S8, Ended and (Stage.ExitCode = 0) and LogText(StageLog).Contains('nothing was killed'), LogText(StageLog) + LogText(StageLog + '.err'));
      finally
        Stage.Free;
      end;
      pRec.Add(ID_S9, RunB.WaitMs(WALK_WAIT_MS) and (RunB.ExitCode = STOOD_DOWN_CODE), LogText(LogB) + LogText(LogB + '.err'));
    finally
      RunB.Free;
    end;
    pRec.Add(ID_S10, not RunA.HasExited, LogText(LogA) + LogText(LogA + '.err'));
    pRec.Add(ID_S11, RunA.WaitMs(FINISH_WAIT_MS) and (RunA.ExitCode = 0) and (TRegEx.Matches(LogText(LogA), RX_PARSED).Count = SCOPE_UNITS),
      LogText(LogA) + LogText(LogA + '.err'));
  finally
    RunA.Free;
  end;
  var InfoA: TDLProcResult:= Engine(['info', '--db', DbA], pFx.Work);
  pRec.Add(ID_S12, (InfoA.ExitCode = 0) and not InfoA.Both.Contains(RX_INCOMPLETE), InfoA.Both);
  var InfoB: TDLProcResult:= Engine(['info', '--db', DbB], pFx.Work);
  pRec.Add(ID_S13, TRegEx.IsMatch(InfoB.Both, Format('INCOMPLETE.*at least \d+ of %d file', [SCOPE_UNITS])), InfoB.Both);
end;

{ ---- the mark ---- }

/// <summary>Removes the mark's row, as in a database an engine before 2.6 built.</summary>
procedure DropMarkRow(const pDb: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('DELETE FROM schema_meta WHERE key=''index_run_state''');
  finally
    C.Free;
  end;
end;

/// <summary>Starts an index run and kills its process when the log shows pPattern pTimes times.</summary>
/// <returns>True when it was alive then.</returns>
function KillRun(pFx: TC4Fx; const pArgs: array of string; const pPattern: string; pTimes: Integer; const pEnv: string): Boolean;
begin
  var Log: string:= pFx.P('kill-' + TGUID.NewGuid.ToString.Substring(1, 8) + '.log');
  var P: TT4Proc:= TT4Proc.Create(TDLPaths.EngineExe, pArgs, pFx.Work, Log, Log + '.err', [pEnv]);
  try
    Result:= WaitForLog(P, Log, pPattern, pTimes);
    if not P.HasExited then P.Kill;
  finally
    P.Free;
  end;
end;

function McpText(pFx: TC4Fx; const pDb: string): string;
begin
  var S: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, pFx.Work, TT4fDb.Guard(pDb), [
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"find_symbol","arguments":{"name":"Work1"}}}'], []);
  try
    var R: TJSONValue:= S.ResultOf(2);
    if not Assigned(R) or not R.ToString.Contains('Work1') then raise EStageScopeSetup.Create('MCP gave no answer: ' + S.Proc.Both);
    Result:= R.ToString;
  finally
    S.Free;
  end;
end;

/// <summary>The window/showMessage texts of a session that opens one unit of the project A.dproj; the server gets a copy of the index named A.sqlite.</summary>
function LspMessages(pFx: TC4Fx; const pDb: string): string;
begin
  var Dir: string:= pFx.P('lsp-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(Dir);
  var DbCopy: string:= TPath.Combine(Dir, 'A.sqlite');
  TFile.Copy(pDb, DbCopy);
  var Path: string:= pFx.P('A\Mark1.pas');
  var Frames: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Path))
      + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TFile.ReadAllText(Path)) + '}}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(2, 'textDocument/hover', TT4fRpc.PosParams(TT4fRpc.FileUri(Path), 4, 12)))
    + TT4fRpc.Frame(TT4fRpc.Msg(3, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
  var S: TT4fRpcResult:= TT4fRpc.Script(TDLPaths.EngineExe, ['lsp', '--db', TT4fDb.Guard(DbCopy)], Frames, pFx.Work, True);
  try
    if not Assigned(S.ResultOf(1)) then raise EStageScopeSetup.Create('the language server gave no answer: ' + S.Proc.Both);
    var Messages: TArray<string>:= nil;
    for var N: TJSONObject in S.Notifications('window/showMessage') do Messages:= Messages + [N.GetValue<string>('params.message', '')];
    Result:= string.Join(#10, Messages);
  finally
    S.Free;
  end;
end;

/// <summary>What info, query, lint and lint-all print about the database, in that order.</summary>
function CliReaders(pFx: TC4Fx; const pDb: string): TArray<string>;
begin
  Result:= [Engine(['info', '--db', pDb], pFx.Work).Both, Engine(['query', '--name', 'Work1', '--db', pDb], pFx.Work).Both,
    Engine(['lint', pFx.P('A\Mark1.pas'), '--db', pDb], pFx.Work).Both, Engine(['lint-all', '--db', pDb], pFx.Work).Both];
end;

function AnyIncomplete(const pTexts: TArray<string>): Boolean;
begin
  Result:= string.Join(#10, pTexts).Contains(RX_INCOMPLETE);
end;

procedure RunProjectMark(pFx: TC4Fx; pRec: TC4Rec);
begin
  WriteUnits(pFx.P('P'), UNIT_COUNT);
  var Members: TArray<string>:= nil;
  for var I: Integer:= 1 to UNIT_COUNT do Members:= Members + [Format('  Mark%0:d in ''Mark%0:d.pas''', [I])];
  pFx.Put('P\Proj.dpr', 'program Proj;'#13#10#13#10'uses'#13#10 + string.Join(','#13#10, Members) + ';'#13#10#13#10'begin'#13#10'end.'#13#10);
  var Dpr: string:= pFx.P('P\Proj.dpr');
  var Db: string:= pFx.P('proj.sqlite');
  var Args: TArray<string>:= ['index', '--project', Dpr, '--db', Db];
  var First: TDLProcResult:= Engine(Args, pFx.Work);
  if First.ExitCode <> 0 then raise EStageScopeSetup.Create('project index: ' + First.Both);
  TouchUnits(pFx.P('P'));
  var Alive: Boolean:= KillRun(pFx, Args, RX_PARSED, KILL_AFTER, FILE_DELAY_ENV);
  var Info: TDLProcResult:= Engine(['info', '--db', Db], pFx.Work);
  { the program file is a member too }
  pRec.Add(ID_M15, Alive and TRegEx.IsMatch(Info.Both, Format('INCOMPLETE.*at least \d+ of %d file', [UNIT_COUNT + 1])) and
    Info.Both.ToLower.Contains('index --project "' + Dpr.ToLower + '"'), Info.Both);
  var Again: TDLProcResult:= Engine(Args, pFx.Work);
  Info:= Engine(['info', '--db', Db], pFx.Work);
  pRec.Add(ID_M16, (Again.ExitCode = 0) and not Info.Both.Contains(RX_INCOMPLETE), Info.Both);
end;

/// <summary>What a project index run that names pLib as its library prints about it.</summary>
function LibraryRunText(pFx: TC4Fx; const pLib: string): string;
begin
  pFx.Put('L\Client.dpr', 'program Client;'#13#10#13#10'begin'#13#10'end.'#13#10);
  Result:= Engine(['index', '--project', pFx.P('L\Client.dpr'), '--db', pFx.P('client.sqlite'), '--library-db', pLib], pFx.Work).Both;
  if not Result.Contains('library: ') then raise EStageScopeSetup.Create('no library line: ' + Result);
end;

procedure RunMark(pFx: TC4Fx; pRec: TC4Rec);
begin
  WriteUnits(pFx.P('A'), UNIT_COUNT);
  pFx.Put('A\A.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><Platform Condition="''$(Platform)''==''''">Win64</Platform></PropertyGroup></Project>');
  pFx.Put('defaults.json', '{}');
  var Db: string:= pFx.P('A.sqlite');
  var Args: TArray<string>:= ['index', pFx.P('A'), '--db', Db];
  var First: TDLProcResult:= Engine(Args, pFx.Work);
  if First.ExitCode <> 0 then raise EStageScopeSetup.Create('first index: ' + First.Both);

  var Texts: TArray<string>:= CliReaders(pFx, Db);
  pRec.Add(ID_M1, Texts[0].Contains('verdict: current') and not AnyIncomplete(Texts), string.Join(#10, Texts));
  pRec.Add(ID_M14, not (McpText(pFx, Db) + LspMessages(pFx, Db)).Contains(RX_INCOMPLETE));
  var Old: string:= pFx.P('old.sqlite');
  TFile.Copy(Db, Old);
  DropMarkRow(Old);
  Texts:= CliReaders(pFx, Old);
  pRec.Add(ID_M2, Texts[0].Contains('verdict: current') and not AnyIncomplete(Texts), string.Join(#10, Texts));

  var Lib: string:= LibraryRunText(pFx, Db);
  pRec.Add(ID_M17, Lib.Contains(') READY '), Lib);

  { an UPDATE run of a complete index: the case nothing reported before 2.6 }
  TouchUnits(pFx.P('A'));
  pRec.Add(ID_M3, KillRun(pFx, Args, RX_PARSED, KILL_AFTER, FILE_DELAY_ENV));
  var Info: TDLProcResult:= Engine(['info', '--json', '--db', Db], pFx.Work);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Info.StdOut);
  try
    pRec.Add(ID_M4, Assigned(J) and SameText(J.GetValue<string>('indexes[0].verdict', ''), 'incomplete') and J.GetValue<Boolean>('indexes[0].incomplete', False) and
      TRegEx.IsMatch(J.GetValue<string>('indexes[0].incomplete_reason', ''), Format('did not finish \(at least [1-9]\d* of %d file', [UNIT_COUNT])), Info.Both);
  finally
    J.Free;
  end;
  Texts:= CliReaders(pFx, Db);
  pRec.Add(ID_M5, Texts[0].Contains(RX_INCOMPLETE) and Texts[0].ToLower.Contains('index "' + pFx.P('A').ToLower + '"'), Texts[0]);
  pRec.Add(ID_M6, Texts[1].Contains(RX_INCOMPLETE), Texts[1]);
  pRec.Add(ID_M7, Texts[2].Contains(RX_INCOMPLETE), Texts[2]);
  pRec.Add(ID_M8, Texts[3].Contains(RX_INCOMPLETE), Texts[3]);
  Lib:= LibraryRunText(pFx, Db);
  pRec.Add(ID_M18, Lib.Contains('NOT READY') and Lib.Contains('did not finish'), Lib);
  var Mcp: string:= McpText(pFx, Db);
  pRec.Add(ID_M9, Mcp.Contains(RX_INCOMPLETE), Mcp);
  var Lsp: string:= LspMessages(pFx, Db);
  pRec.Add(ID_M10, Lsp.Contains(RX_INCOMPLETE), Lsp);

  var One: TDLProcResult:= Engine(['index', pFx.P('A\Mark1.pas'), '--db', Db], pFx.Work);
  Info:= Engine(['info', '--db', Db], pFx.Work);
  pRec.Add(ID_M11, (One.ExitCode = 0) and Info.Both.Contains(RX_INCOMPLETE), One.Both + Info.Both);

  var Again: TDLProcResult:= Engine(Args, pFx.Work);
  Texts:= CliReaders(pFx, Db);
  pRec.Add(ID_M12, (Again.ExitCode = 0) and Texts[0].Contains('verdict: current') and not AnyIncomplete(Texts + [McpText(pFx, Db), LspMessages(pFx, Db)]),
    Again.Both + string.Join(#10, Texts));

  Lib:= LibraryRunText(pFx, Db);
  pRec.Add(ID_M19, Lib.Contains(') READY '), Lib);

  TouchUnits(pFx.P('A'));
  var Alive: Boolean:= KillRun(pFx, Args, RX_CALLS_RUN, 1, CALLS_HOLD_ENV);
  Info:= Engine(['info', '--db', Db], pFx.Work);
  pRec.Add(ID_M13, Alive and TRegEx.IsMatch(Info.Both, 'INCOMPLETE.*linking'), Info.Both);
end;

procedure TDLV260StageScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260stagescope');
  try
    RunScope(Fx, FRec);
  finally
    Fx.Free;
  end;
end;

procedure TDLV260StageScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV260StageScopeTest.T1StageScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLV260IndexRunMarkTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260indexmark');
  try
    SetEnvironmentVariable(ENV_DEFAULTS, PChar(Fx.P('defaults.json')));
    try
      RunMark(Fx, FRec);
      RunProjectMark(Fx, FRec);
    finally
      SetEnvironmentVariable(ENV_DEFAULTS, nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV260IndexRunMarkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV260IndexRunMarkTest.T1IndexRunMarkCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StageScopeCheck', [ID_S1, ID_S2, ID_S3, ID_S4, ID_S5, ID_S6, ID_S7, ID_S8, ID_S9, ID_S10, ID_S11, ID_S12, ID_S13, ID_S14, ID_S15]);
  TC4Registry.Add('T1IndexRunMarkCheck', [ID_M1, ID_M2, ID_M3, ID_M4, ID_M5, ID_M6, ID_M7, ID_M8, ID_M9, ID_M10, ID_M11, ID_M12, ID_M13, ID_M14, ID_M15, ID_M16, ID_M17, ID_M18, ID_M19]);
  TDUnitX.RegisterTestFixture(TDLV260StageScopeTest);
  TDUnitX.RegisterTestFixture(TDLV260IndexRunMarkTest);

end.
