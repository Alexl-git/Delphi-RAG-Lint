unit DLT.Dlbattery.Prepare;

/// <summary>The prepare step of the battery: an engine that cannot start stops it, the window programs are built once and handed to every shard.</summary>
/// <remarks>Scratch trees with batch files that only write a file; the real build\build_dl_console.bat and build_view_host.bat run on scratch copies
/// whose compile step cannot succeed. No compiler output of this checkout is touched. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DLB.Prepare, DLB.Programs and the two batch files.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryPrepareTest = class
  strict private
    FSaved: TArray<string>;
  public
    /// <summary>Remembers the environment variables the tests change.</summary>
    [Setup] procedure Setup;
    /// <summary>Puts them back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>An engine without its DLLs ends the prepare verb with exit 2 and their names, before anything is built. Control: with them the same call builds.</summary>
    [Test] procedure EngineThatCannotStartStopsIt;
    /// <summary>Each window program is built once and its flag is set for the shards; a second prepare builds nothing; a newer source or missing EurekaLog options build it again.</summary>
    [Test] procedure WindowProgramsAreBuiltOnce;
    /// <summary>With the flag the real batch files keep the exe, without it they build. An exe that lacks wanted EurekaLog options is never kept, and a named configuration always builds.</summary>
    [Test] procedure BatchFilesKeepThePrebuiltExe;
    /// <summary>An index whose run was ended half way is finished by the prepare step, which says so. Control: a second prepare calls the whole one ok.</summary>
    [Test] procedure InterruptedIndexIsFinished;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLB.Prepare,
  DLB.Programs,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  LIMIT_MS = 300_000;
  EXIT_REFUSED = 2;
  EL_VAR = 'DL_EUREKALOG';
  VARS: array[0..2] of string = (EL_VAR, 'DL_CONSOLE_PREBUILT', 'DL_VIEW_HOST_PREBUILT');
  KEPT = 'OK: kept the prebuilt';
  ENGINE_FILES: array[0..2] of string = ('drag-lint.exe', 'sqlite3.dll', 'tree-sitter.dll');

procedure Put(const pFile, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pFile));
  TFile.WriteAllText(pFile, pText, TEncoding.ASCII);
end;

procedure SetVar(const pName, pValue: string);
begin
  SetEnvironmentVariable(PChar(pName), if pValue = '' then nil else PChar(pValue));
end;

function Programs: TArray<TDLBProgram>;
begin
  Result:= [TDLBProgram.Console, TDLBProgram.ViewHost];
end;

{ A real exe with the resource that ecc32 writes. }
procedure PutExeWithOptions(const pFile: string);
begin
  TFile.Copy(TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe'), pFile, True);
  var Data: AnsiString:= 'x';
  var H: THandle:= BeginUpdateResource(PChar(pFile), False);
  Win32Check(H <> 0);
  Win32Check(UpdateResource(H, RT_RCDATA, 'ELDATA', 0, PAnsiChar(Data), Length(Data)));
  Win32Check(EndUpdateResource(H, False));
end;

procedure TDLTDlbatteryPrepareTest.Setup;
begin
  FSaved:= nil;
  for var V: string in VARS do FSaved:= FSaved + [GetEnvironmentVariable(V)];
  for var V: string in VARS do SetVar(V, '');
end;

procedure TDLTDlbatteryPrepareTest.TearDown;
begin
  for var I: Integer:= 0 to High(VARS) do SetVar(VARS[I], FSaved[I]);
end;

{ A tree whose batch files write the exe and add a line, with the flag they were given, to <exe>.runs. }
function Tree(const pName: string): string;
begin
  Result:= TDLTemp.NewTestDir('Dlbattery', pName);
  for var P: TDLBProgram in Programs do
  begin
    var Exe: string:= P.Path(Result);
    Put(TPath.Combine(Result, P.Sources[0] + '\main.pas'), 'unit main;');
    Put(TPath.Combine(Result, P.Bat), Format('@echo off'#13#10'if not exist "%0:s" mkdir "%0:s"'#13#10'echo x>"%1:s"'#13#10'echo run[%%%2:s%%]>>"%1:s.runs"'#13#10'echo %3:s'#13#10,
      [ExtractFileDir(Exe), Exe, P.Flag, P.Done]));
  end;
end;

procedure TDLTDlbatteryPrepareTest.EngineThatCannotStartStopsIt;
begin
  SetVar(EL_VAR, '0');
  var Repo: string:= Tree('prepengine');
  for var Have: Integer:= 1 to Length(ENGINE_FILES) do
  begin
    var Dir: string:= TPath.Combine(ExtractFileDir(Repo), 'prepengine-exe' + Have.ToString);
    for var I: Integer:= 0 to Have - 1 do Put(TPath.Combine(Dir, ENGINE_FILES[I]), 'x');
    var R: TDLProcResult:= RunDLBattery(['prepare', '--repo', Repo, '--exe', TPath.Combine(Dir, ENGINE_FILES[0]), '--only', 'console'], Repo, LIMIT_MS);
    if Have = Length(ENGINE_FILES) then
    begin
      Assert.AreEqual(0, R.ExitCode, 'control: the whole engine folder; ' + R.Both);
      Assert.Contains(R.Both, 'building ' + TDLBProgram.Console.Exe, 'control');
      Continue;
    end;
    Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
    Assert.Contains(R.Both, 'cannot start: missing beside it: tree-sitter*.dll');
    Assert.AreEqual(Have = 1, R.Both.Contains('sqlite3.dll'), 'only what is missing is named; ' + R.Both);
    Assert.DoesNotContain(R.Both, 'building ');
  end;
end;

{ Runs the two window steps of prepare in this process, so that the flags it leaves for its children can be read. }
function PrepareWindows(const pRepo: string): Integer;
begin
  var O: TDLBPrepareOptions:= Default(TDLBPrepareOptions);
  O.Repo:= pRepo;
  O.Only:= ['console', 'viewhost'];
  var P: TDLBPrepare:= TDLBPrepare.Create(O);
  try
    Result:= P.Run;
  finally
    P.Free;
  end;
end;

procedure TDLTDlbatteryPrepareTest.WindowProgramsAreBuiltOnce;

  procedure Check(const pRepo, pFlag, pRuns, pWhat: string);
  begin
    for var P: TDLBProgram in Programs do
    begin
      Assert.AreEqual(pRuns, TFile.ReadAllText(P.Path(pRepo) + '.runs').Replace(#13#10, ''), pWhat + ': builds of ' + P.Name + ', each without the flag');
      Assert.AreEqual(pFlag, GetEnvironmentVariable(P.Flag), pWhat + ': ' + P.Flag);
      Assert.AreEqual(pFlag = '1', P.Prebuilt(pRepo), pWhat + ': Prebuilt of ' + P.Name);
    end;
  end;

begin
  SetVar(EL_VAR, '0');
  var Repo: string:= Tree('prepwindow');
  Assert.AreEqual(0, PrepareWindows(Repo));
  Check(Repo, '1', 'run[]', 'nothing there');
  PrepareWindows(Repo);
  Check(Repo, '1', 'run[]', 'current');
  for var P: TDLBProgram in Programs do TFile.SetLastWriteTimeUtc(P.Path(Repo), EncodeDate(2026, 1, 1));
  PrepareWindows(Repo);
  Check(Repo, '1', 'run[]run[]', 'older than its sources');
  SetVar(EL_VAR, '1');
  PrepareWindows(Repo);
  Check(Repo, '', 'run[]run[]run[]', 'EurekaLog wanted, and the exe has no options');
end;

{ The last line a real batch file printed on a scratch copy. }
function RunBat(const pTree: string; const pProgram: TDLBProgram; const pFlag, pEurekaLog: string; const pArgs: array of string): string;
begin
  SetVar(pProgram.Flag, pFlag);
  SetVar(EL_VAR, pEurekaLog);
  var A: TArray<string>:= ['/c', TPath.Combine(pTree, pProgram.Bat)];
  for var S: string in pArgs do A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', A, pTree, LIMIT_MS);
  Result:= Format('exit %d: %s', [R.ExitCode, R.Both]);
end;

procedure TDLTDlbatteryPrepareTest.BatchFilesKeepThePrebuiltExe;
begin
  var Repo: string:= TDLTemp.NewTestDir('Dlbattery', 'keepexe');
  { the compile step cannot succeed here: the resource script fails, and there is no project file }
  Put(TPath.Combine(Repo, 'build\make_console_res.ps1'), 'exit 1');
  TFile.Copy(TDLPaths.Repo('build\check_eurekalog_exe.ps1'), TPath.Combine(Repo, 'build\check_eurekalog_exe.ps1'));
  for var P: TDLBProgram in Programs do
  begin
    TFile.Copy(TDLPaths.Repo(P.Bat), TPath.Combine(Repo, P.Bat));
    var S: string:= RunBat(Repo, P, '1', '0', []);
    Assert.IsFalse(S.Contains(KEPT) or S.StartsWith('exit 0:'), 'no exe to keep; ' + S);
    Put(P.Path(Repo), 'x');
    S:= RunBat(Repo, P, '1', '0', []);
    Assert.IsTrue(S.StartsWith('exit 0:') and S.Contains(KEPT), P.Name + ': ' + S);
    S:= RunBat(Repo, P, '', '0', []);
    Assert.IsFalse(S.Contains(KEPT) or S.StartsWith('exit 0:'), 'control: without the flag it builds; ' + S);
    S:= RunBat(Repo, P, '1', '1', []);
    Assert.IsFalse(S.Contains(KEPT) or S.StartsWith('exit 0:'), 'EurekaLog wanted, exe without options; ' + S);
    SetVar(EL_VAR, '');
    if not TDLBProgram.WantsEurekaLog then Continue; { no EurekaLog here: the batch file refuses DL_EUREKALOG=1 }
    PutExeWithOptions(P.Path(Repo));
    S:= RunBat(Repo, P, '1', '1', []);
    Assert.IsTrue(S.StartsWith('exit 0:') and S.Contains(KEPT), 'EurekaLog wanted, exe with options; ' + S);
  end;
  var Named: string:= RunBat(Repo, TDLBProgram.Console, '1', '0', ['Debug']);
  Assert.IsFalse(Named.Contains(KEPT), 'a named configuration builds; ' + Named);
end;

{ What the engine says about an index. }
function EngineSays(const pArgs: array of string; const pDir: string): string;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pDir, LIMIT_MS).Both;
end;

procedure TDLTDlbatteryPrepareTest.InterruptedIndexIsFinished;
const
  ENV_DELAY = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS';
  DELAY_MS = '120000';
  POLL_MS = 200;
  DB = 'src\cli\_D-RAG\drag-lint.sqlite';
  CUT = '"incomplete":true';
  SAID = 'did not finish';
begin
  var Repo: string:= TDLTemp.NewTestDir('Dlbattery', 'prepindex');
  for var P: string in ['src\cli\drag-lint', 'src\delphi-plugin\dclDragLintWizard'] do
  begin
    Put(TPath.Combine(Repo, P + '.dpr'), 'program P;'#13#10'uses uPrepA in ''uPrepA.pas'';'#13#10'begin'#13#10'  Work;'#13#10'end.'#13#10);
    Put(TPath.Combine(Repo, P + '.dproj'), Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>%s.dpr</MainSource></PropertyGroup>' +
      '<ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="uPrepA.pas"/></ItemGroup></Project>', [ExtractFileName(P)]));
    Put(TPath.Combine(Repo, ExtractFileDir(P) + '\uPrepA.pas'), 'unit uPrepA;'#13#10'interface'#13#10'procedure Work;'#13#10'implementation'#13#10'procedure Work;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  end;
  var DbFile: string:= TPath.Combine(Repo, DB);
  TDirectory.CreateDirectory(ExtractFileDir(DbFile));
  var Sql: string:= TPath.Combine(Repo, 'mark.sql');
  Put(Sql, 'select value from schema_meta where key = ''index_run_state''');
  SetVar(ENV_DELAY, DELAY_MS);
  var Run: TDLAsyncProcess:= nil;
  try
    Run:= TDLAsyncProcess.Start(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Repo, 'src\cli\drag-lint.dproj'), '--db', DbFile], Repo);
    SetVar(ENV_DELAY, '');
    while Run.Running and (Run.ElapsedMs < LIMIT_MS) and not (TFile.Exists(DbFile) and EngineSays(['sql', '--file', Sql, '--db', DbFile, '--json'], Repo).Contains('drag-lint.dproj')) do Sleep(POLL_MS);
    Assert.IsTrue(Run.Running, 'the index run ended by itself: ' + Run.StdErrSoFar);
    Run.KillRoot;
    Run.WaitOrKill(LIMIT_MS);
  finally
    SetVar(ENV_DELAY, '');
    Run.Free;
  end;
  Assert.Contains(EngineSays(['info', '--db', DbFile, '--json'], Repo), CUT, 'control: the index is cut off');
  for var Again: Boolean in [False, True] do
  begin
    var R: TDLProcResult:= RunDLBattery(['prepare', '--repo', Repo, '--exe', TDLPaths.EngineExe, '--only', STEP_SELF_INDEX], Repo, LIMIT_MS);
    Assert.AreEqual(not Again, R.Both.Contains(SAID), 'prepare says that it was cut off, once; ' + R.Both);
    Assert.DoesNotContain(EngineSays(['info', '--db', DbFile, '--json'], Repo), CUT, 'the index is whole');
    Assert.AreEqual(0, R.ExitCode, R.Both);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryPrepareTest);

end.