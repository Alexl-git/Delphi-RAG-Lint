unit DLT.T4fs6.InitVerb;

/// <summary>Twin of run_init_verb.ps1: `drag-lint init --project X` registers the project, indexes it, finds its index and wires Claude Code,
/// VS Code and Cursor (XERJ item 8). The real user files are never touched: the engine under test is COPIED into a scratch install (its manifest,
/// its indexes and its register-project target live there), --home-dir and --appdata-dir always point into the scratch folder, CLAUDE_CONFIG_DIR is
/// unset for the run, and the real ~/.claude.json (its mcpServers object), %APPDATA%\Code\User\mcp.json and ~/.cursor/mcp.json are fingerprinted
/// before and after. INIT-USAGE-*: usage, exit 2; INIT-DRY: writes nothing; INIT-RUN: the positive control; INIT-IDEMPOTENT: a second run is byte
/// identical.</summary>
/// <remarks>16 tests, 1:1 with the runner's Check lines (the per-client check is three ids). Spawned copy of the private engine under a scratch
/// third_party\dll-win64 with its own manifest. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_init_verb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6InitVerbTest = class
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
    procedure T1InitVerbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4fs4.Common;

const
  ID_U1 = 'INIT-USAGE-NOPROJECT';
  ID_U2 = 'INIT-USAGE-BOGUS';
  ID_U3 = 'INIT-USAGE-NOVALUE';
  ID_U4 = 'INIT-USAGE-MISSING';
  ID_DS = 'INIT-DRY-STEPS';
  ID_DN = 'INIT-DRY-NOWRITE';
  ID_RE = 'INIT-RUN-EXIT';
  ID_RM = 'INIT-RUN-MANIFEST';
  ID_RI = 'INIT-RUN-INDEX';
  ID_RCU = 'INIT-RUN-CURSOR';
  ID_RCL = 'INIT-RUN-CLAUDE';
  ID_RVS = 'INIT-RUN-VSCODE';
  ID_IDEM = 'INIT-IDEMPOTENT';
  ID_XC = 'INIT-REAL-CLAUDE';
  ID_XV = 'INIT-REAL-VSCODE';
  ID_XU = 'INIT-REAL-CURSOR';
  INIT_MS = 180000;
  EXIT_USAGE = 2;

type
  TInitRun = record
    Code: Integer;
    Out: string;
    Err: string;
  end;

/// <summary>SHA256 of a file, or 'absent'.</summary>
function Print(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then THashSHA2.GetHashStringFromFile(pPath) else 'absent');
end;

/// <summary>The member pKey of the JSON file as text: 'absent' / 'none' / 'unparsable' like the runner's Get-ServersText.</summary>
function ServersText(const pPath: string; const pKey: string): string;
begin
  if not TFile.Exists(pPath) then
    Exit('absent');
  var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.UTF8));
  try
    if V is not TJSONObject then
      Exit('unparsable');
    var S: TJSONValue:= TJSONObject(V).GetValue(pKey);
    Result:= (if S = nil then 'none' else S.ToJSON);
  finally
    V.Free;
  end;
end;

/// <summary>The args array of servers[pKey]['drag-lint'] of a client file, as a list joined with a bar ('' when unreadable).</summary>
function ArgsOf(const pPath, pKey: string): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.UTF8));
  try
    var A: TJSONArray;
    var Srv: TJSONValue:= (if V is TJSONObject then TJSONObject(V).GetValue(pKey) else nil);
    var Dl: TJSONValue:= (if Srv is TJSONObject then TJSONObject(Srv).GetValue('drag-lint') else nil);
    A:= (if Dl is TJSONObject then TJSONObject(Dl).GetValue<TJSONArray>('args', nil) else nil);
    if A = nil then
      Exit;
    for var I: Integer:= 0 to A.Count - 1 do
      Result:= Result + (if I = 0 then '' else '|') + A.Items[I].Value;
  finally
    V.Free;
  end;
end;

function InitRun(const pEng, pCwd: string; const pArgs: array of string): TInitRun;
begin
  var A: TArray<string>:= ['init'];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run(pEng, A, pCwd, INIT_MS);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
end;

function SqliteFiles(const pDir: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pDir, '*.sqlite', TSearchOption.soAllDirectories);
end;

procedure TDLT4fs6InitVerbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var RealClaude: string:= TPath.Combine(GetEnvironmentVariable('USERPROFILE'), '.claude.json');
  var RealVs: string:= TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Code\User\mcp.json');
  var RealCursor: string:= TPath.Combine(GetEnvironmentVariable('USERPROFILE'), '.cursor\mcp.json');
  var BClaude: string:= ServersText(RealClaude, 'mcpServers');
  var BVs: string:= Print(RealVs);
  var BCursor: string:= Print(RealCursor);
  var PrevCcd: string:= GetEnvironmentVariable('CLAUDE_CONFIG_DIR');
  TS4.SetEnv('CLAUDE_CONFIG_DIR', '');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6in');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    var E64: string:= Fx.P('third_party\dll-win64');
    Fx.Put('proj\uThing.pas', 'unit uThing;'#10'interface'#10'const'#10'  Answer = 42;'#10'implementation'#10'end.'#10);
    Fx.Put('proj\Thing.dpr', 'program Thing;'#10'uses'#10'  uThing in ''uThing.pas'';'#10'begin'#10'end.'#10);
    var ProjFile: string:= Fx.P('proj\Thing.dpr');
    var Manifest: string:= E64 + '\drag-lint.json';
    var Eng: string:= TS4.Engine(E64, '{'#13#10'  "settings": { "defaultPlatform": "Win64" },'#13#10'  "indexes": { "outDir": "' + TS4.JPath(Fx.Work) +
      '", "sections": [] }'#13#10'}'#13#10);
    var HomeD: string:= Fx.P('home');
    var App: string:= Fx.P('appdata');
    TDirectory.CreateDirectory(HomeD + '\.claude');
    TDirectory.CreateDirectory(HomeD + '\.cursor');
    TDirectory.CreateDirectory(App + '\Code\User');
    var R: TInitRun:= InitRun(Eng, E64, []);
    FRec.Add(ID_U1, (R.Code = EXIT_USAGE) and R.Err.Contains('usage:') and R.Err.Contains('--project'), 'exit=' + IntToStr(R.Code));
    R:= InitRun(Eng, E64, ['--project', ProjFile, '--bogus']);
    FRec.Add(ID_U2, (R.Code = EXIT_USAGE) and R.Err.Contains('unknown option'), 'exit=' + IntToStr(R.Code));
    R:= InitRun(Eng, E64, ['--project']);
    FRec.Add(ID_U3, (R.Code = EXIT_USAGE) and R.Err.Contains('needs a value'), 'exit=' + IntToStr(R.Code));
    R:= InitRun(Eng, E64, ['--project', Fx.P('proj\Nope.dpr')]);
    FRec.Add(ID_U4, (R.Code = EXIT_USAGE) and R.Err.Contains('not found'), 'exit=' + IntToStr(R.Code));
    // INIT-DRY: writes nothing
    var MBefore: string:= Print(Manifest);
    R:= InitRun(Eng, E64, ['--project', ProjFile, '--dry-run', '--home-dir', HomeD, '--appdata-dir', App]);
    var Steps: string:= '';
    for var M: TMatch in TRegEx.Matches(R.Out, '(?m)^\s+([1-4])/4\s') do
      Steps:= Steps + (if Steps = '' then '' else ',') + M.Groups[1].Value;
    FRec.Add(ID_DS, (R.Code = 0) and (Steps = '1,2,3,4') and R.Out.Contains('register-project') and R.Out.Contains('index --project') and  // dl:ok boolean-expression-complexity@7103 -- REVIEWED 2026-12-08 DTEST4F: one transcribed token predicate of the runner
      R.Out.Contains('resolve-dbs --project') and R.Out.Contains('mcp-config --all'), 'exit=' + IntToStr(R.Code) + ' steps=' + Steps);
    var Written: Integer:= 0;
    for var F: string in [HomeD + '\.cursor\mcp.json', HomeD + '\.claude.json', App + '\Code\User\mcp.json'] do
      if TFile.Exists(F) then
        Inc(Written);
    FRec.Add(ID_DN, (Print(Manifest) = MBefore) and (Length(SqliteFiles(Fx.Work)) = 0) and (Written = 0), 'client files=' + IntToStr(Written));
    // INIT-RUN: the positive control
    R:= InitRun(Eng, E64, ['--project', ProjFile, '--home-dir', HomeD, '--appdata-dir', App]);
    FRec.Add(ID_RE, R.Code = 0, 'exit=' + IntToStr(R.Code) + ' err=' + R.Err);
    FRec.Add(ID_RM, Print(Manifest) <> MBefore, 'the manifest gained the project section');
    var Sq: TArray<string>:= SqliteFiles(Fx.Work);
    FRec.Add(ID_RI, Length(Sq) = 1, IntToStr(Length(Sq)) + ' index file(s)');
    var Db: string:= (if Length(Sq) = 1 then Sq[0] else '<none>');
    var CuP: string:= HomeD + '\.cursor\mcp.json';
    var ClP: string:= HomeD + '\.claude.json';
    var VsP: string:= App + '\Code\User\mcp.json';
    var Want: string:= 'serve|--db|' + Db;
    FRec.Add(ID_RCU, ArgsOf(CuP, 'mcpServers') = Want, 'args=' + ArgsOf(CuP, 'mcpServers'));
    FRec.Add(ID_RCL, ArgsOf(ClP, 'mcpServers') = Want, 'args=' + ArgsOf(ClP, 'mcpServers'));
    FRec.Add(ID_RVS, ArgsOf(VsP, 'servers') = Want, 'args=' + ArgsOf(VsP, 'servers'));
    // INIT-IDEMPOTENT
    var SM: string:= Print(Manifest);
    var SC: string:= Print(CuP);
    var SL: string:= Print(ClP);
    var SV: string:= Print(VsP);
    R:= InitRun(Eng, E64, ['--project', ProjFile, '--home-dir', HomeD, '--appdata-dir', App]);
    var Same: Boolean:= (Print(Manifest) = SM) and (Print(CuP) = SC) and (Print(ClP) = SL) and (Print(VsP) = SV);
    FRec.Add(ID_IDEM, (R.Code = 0) and Same and R.Out.Contains('unchanged'), 'exit=' + IntToStr(R.Code));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    TS4.SetEnv('CLAUDE_CONFIG_DIR', PrevCcd);
    FRec.Add(ID_XC, ServersText(RealClaude, 'mcpServers') = BClaude, RealClaude + ' mcpServers identical');
    FRec.Add(ID_XV, Print(RealVs) = BVs, RealVs + ' byte-identical');
    FRec.Add(ID_XU, Print(RealCursor) = BCursor, RealCursor + ' byte-identical');
    Fx.Free;
  end;
end;

procedure TDLT4fs6InitVerbTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6InitVerbTest.T1InitVerbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1InitVerbCheck', [ID_U1, ID_U2, ID_U3, ID_U4, ID_DS, ID_DN, ID_RE, ID_RM, ID_RI, ID_RCU, ID_RCL, ID_RVS, ID_IDEM, ID_XC, ID_XV, ID_XU]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6InitVerbTest);

end.
