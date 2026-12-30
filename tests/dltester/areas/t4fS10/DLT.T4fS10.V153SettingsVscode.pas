unit DLT.T4fS10.V153SettingsVscode;

/// <summary>Twin of run_v153_SETTINGS_VSCODE.ps1 (1.53 SETTINGS-VSCODE): the VS Code extension's "Project Settings" UI over the CLI `settings` verb. The argv comes from editors\vscode\drag-lint\lib\projectsettings.js (run under node) and is run against the engine on a scratch project; no VS Code is started. Checks E1-E6 (set / --local / unset / bad bool / parseList / read-only row), N1 (every editors\vscode\drag-lint\test\*.test.js passes under node) and C1 (the command is declared in package.json and registered in extension.js).</summary>
/// <remarks>Twin of run_v153_SETTINGS_VSCODE.ps1. 8 checks, 1:1 with the runner, plus its catch arm (label "runner: *": node failed or the harness threw). Spawns node.exe exactly as the runner does: `node -e js` with PS_LIB / PS_ARG in the environment (restored after each call), and `node file` for each node test. The engine is the private engine copy, stdout only (the runner's 2&gt;$null). Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_SETTINGS_VSCODE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V153SettingsVscodeTest = class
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
    procedure T1SettingsVscodeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4fS10.Common;

const
  EnvLib = 'PS_LIB';
  EnvArg = 'PS_ARG';
  IdE1 = 'E1 set lint.profile strict (project scope) -> exit 0, get = strict';
  IdE2 = 'E2 set --local -> exit 0, local file exists, source = local';
  IdE3 = 'E3 unset --local: exit 0, again exit 1 and describeResult ok';
  IdE4 = 'E4 bad bool -> exit 2, describeResult ok=false with a message';
  IdE5 = 'E5 parseList on real list --json: 12 rows in spec order';
  IdE6 = 'E6 popupForms is read-only and offers no editor';
  IdN1 = 'N1 every node test passes';
  IdC1 = 'C1 command declared in package.json and registered in extension.js';
  IdCatch = 'runner: harness error';
  WantRows = 12;
  WantKeys = 'ownRoots,excludeRoots,reportsDir,fieldRepository,backupDir,popupForms,checkInit,lint.config,lint.profile,taint.envSource,fieldrepo.bde,source.codePage,source.codePageFiles,fieldrepo.lookup';

type
  TVs = class
  strict private
    FNode: string;
    FLib: string;
    FProject: string;
    FWork: string;
  public
    constructor Create(const pWork, pLib, pProject: string);
    /// <summary>The runner's NodeEval: node -e js with PS_LIB and PS_ARG set; raises when node exits non-zero.</summary>
    function NodeEval(const pJs: string; const pArg: string = ''): string;
    /// <summary>The runner's ArgvFor: the argv JSON array of one projectsettings.js call.</summary>
    function ArgvFor(const pCall: string): TArray<string>;
    /// <summary>The runner's Run: engine stdout only, plus its exit code.</summary>
    function RunEngine(const pArgv: array of string; out pCode: Integer): string;
    /// <summary>The runner's Describe: describeResult(stdout, code) as a JSON object (caller frees).</summary>
    function Describe(const pStdout: string; pCode: Integer): TJSONObject;
    property Project: string read FProject;
  end;

constructor TVs.Create(const pWork, pLib, pProject: string);
begin
  inherited Create;
  FWork:= pWork;
  FLib:= pLib;
  FProject:= pProject;
  FNode:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
end;

function TVs.NodeEval(const pJs, pArg: string): string;
begin
  var OldLib: string:= GetEnvironmentVariable(EnvLib);
  var OldArg: string:= GetEnvironmentVariable(EnvArg);
  SetEnvironmentVariable(EnvLib, PChar(FLib));
  SetEnvironmentVariable(EnvArg, PChar(pArg));
  try
    if FNode = '' then raise EInvalidOpException.Create('node failed: node.exe is not on PATH');
    var R: TDLProcResult:= TDLProcess.Run(FNode, ['-e', pJs], FWork);
    if R.ExitCode <> 0 then raise EInvalidOpException.Create('node failed: ' + R.StdOut + R.StdErr);
    Result:= R.StdOut.TrimRight([#13, #10]).Replace(#13#10, #10);
  finally
    SetEnvironmentVariable(EnvLib, (if OldLib = '' then nil else PChar(OldLib)));
    SetEnvironmentVariable(EnvArg, (if OldArg = '' then nil else PChar(OldArg)));
  end;
end;

function TVs.ArgvFor(const pCall: string): TArray<string>;
begin
  Result:= nil;
  var Js: string:= 'const ps=require(process.env.PS_LIB);const project=process.env.PS_ARG;process.stdout.write(JSON.stringify(' + pCall + '));';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(NodeEval(Js, FProject));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do Result:= Result + [V.Value];
  finally
    J.Free;
  end;
end;

function TVs.RunEngine(const pArgv: array of string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TT4S10.Eng(pArgv, FWork);
  pCode:= R.ExitCode;
  Result:= R.StdOut.TrimRight([#13, #10]).Replace(#13#10, #10);
end;

function TVs.Describe(const pStdout: string; pCode: Integer): TJSONObject;
begin
  var Js: string:= 'const ps=require(process.env.PS_LIB);process.stdout.write(JSON.stringify(ps.describeResult(process.env.PS_ARG,' + IntToStr(pCode) + ')));';
  Result:= TJSONObject.ParseJSONValue(NodeEval(Js, pStdout)) as TJSONObject;
end;

/// <summary>The settings rows of a `settings list --json` text (caller frees the root; the rows belong to it).</summary>
function ListRow(pRoot: TJSONValue; const pKey: string): TJSONObject;
begin
  Result:= nil;
  if pRoot is TJSONObject then
  begin
    var Rows: TJSONArray:= TJSONObject(pRoot).GetValue('settings') as TJSONArray;
    if Rows <> nil then
      for var R: TJSONValue in Rows do
        if (R is TJSONObject) and (TJSONObject(R).GetValue<string>('key', '') = pKey) then Exit(TJSONObject(R));
  end;
end;

function IsBool(pO: TJSONObject; const pKey: string; pWant: Boolean): Boolean;
begin
  var V: TJSONValue:= nil;
  if pO <> nil then V:= pO.GetValue(pKey);
  Result:= (V <> nil) and ((V is TJSONTrue) and pWant or (V is TJSONFalse) and not pWant);
end;

function NonEmptyText(pO: TJSONObject; const pKey: string): Boolean;
begin
  var V: TJSONValue:= nil;
  if pO <> nil then V:= pO.GetValue(pKey);
  Result:= (V <> nil) and (V is TJSONString) and (V.Value <> '');
end;

procedure TDLT4fS10V153SettingsVscodeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-vsset');
  try
    try
      var VsDir: string:= TDLPaths.Repo('editors\vscode\drag-lint');
      var Lib: string:= TPath.Combine(VsDir, 'lib\projectsettings.js').Replace('\', '/');
      var Proj: string:= Fx.P('P\App.dproj');
      TDirectory.CreateDirectory(Fx.P('P\_D-RAG'));
      TT4S10.PutAscii(Proj, ['<Project/>']);
      var LocalFile: string:= Fx.P('P\_D-RAG\drag-lint-project.local.json');
      var V: TVs:= TVs.Create(Fx.Work, Lib, Proj);
      try
        var Code, Code2: Integer;
        var Cur: string;

        // E1
        Code:= 0;
        V.RunEngine(V.ArgvFor('ps.buildSetArgs({key:''lint.profile'',value:''strict'',local:false,project})'), Code);
        Cur:= V.RunEngine(['settings', 'get', 'lint.profile', '--project', Proj, '--json'], Code2);
        var Gv: string:= '';
        var GJ: TJSONValue:= TJSONObject.ParseJSONValue(Cur);
        try  // dl:ok nested-try-depth@579d -- REVIEWED 2026-12-09 DTEST4F: each parsed JSON value is freed by its own try/finally inside the one scripted run (outer fixture + harness catch); flattening would separate the free from the parse
          if GJ is TJSONObject then Gv:= TJSONObject(GJ).GetValue<string>('value', '');
        finally
          GJ.Free;
        end;
        FRec.Add(IdE1, (Code = 0) and (Gv = 'strict'), 'code=' + IntToStr(Code) + ' get=' + Cur);

        // E2
        V.RunEngine(V.ArgvFor('ps.buildSetArgs({key:''lint.profile'',value:''fast'',local:true,project})'), Code);
        Cur:= V.RunEngine(['settings', 'list', '--project', Proj, '--json'], Code2);
        var LJ: TJSONValue:= TJSONObject.ParseJSONValue(Cur);
        try  // dl:ok nested-try-depth@a65e -- REVIEWED 2026-12-09 DTEST4F: each parsed JSON value is freed by its own try/finally inside the one scripted run (outer fixture + harness catch); flattening would separate the free from the parse
          var Row: TJSONObject:= ListRow(LJ, 'lint.profile');
          FRec.Add(IdE2, (Code = 0) and TFile.Exists(LocalFile) and (Row <> nil) and (Row.GetValue<string>('source', '') = 'local') and (Row.GetValue<string>('value', '') = 'fast'),
            'code=' + IntToStr(Code) + ' row=' + (if Row <> nil then Row.ToJSON else ''));
        finally
          LJ.Free;
        end;

        // E3
        var Unset: TArray<string>:= V.ArgvFor('ps.buildUnsetArgs({key:''lint.profile'',local:true,project})');
        var Out1, Out2: string;
        var C1, C2: Integer;
        Out1:= V.RunEngine(Unset, C1);
        Out2:= V.RunEngine(Unset, C2);
        var D3: TJSONObject:= V.Describe(Out2, C2);
        try  // dl:ok nested-try-depth@b62d -- REVIEWED 2026-12-09 DTEST4F: each parsed JSON value is freed by its own try/finally inside the one scripted run (outer fixture + harness catch); flattening would separate the free from the parse
          FRec.Add(IdE3, (C1 = 0) and (C2 = 1) and IsBool(D3, 'ok', True) and NonEmptyText(D3, 'message'), 'codes=' + IntToStr(C1) + ',' + IntToStr(C2) + ' out=' + Out2);
        finally
          D3.Free;
        end;

        // E4
        Cur:= V.RunEngine(V.ArgvFor('ps.buildSetArgs({key:''taint.envSource'',value:''maybe'',local:false,project})'), Code);
        var D4: TJSONObject:= V.Describe(Cur, Code);
        try  // dl:ok nested-try-depth@cdb6 -- REVIEWED 2026-12-09 DTEST4F: each parsed JSON value is freed by its own try/finally inside the one scripted run (outer fixture + harness catch); flattening would separate the free from the parse
          FRec.Add(IdE4, (Code = 2) and IsBool(D4, 'ok', False) and NonEmptyText(D4, 'message'), 'code=' + IntToStr(Code) + ' out=' + Cur);
        finally
          D4.Free;
        end;

        // E5
        var ListOut: string:= V.RunEngine(['settings', 'list', '--project', Proj, '--json'], Code);
        var PlText: string:= V.NodeEval('const ps=require(process.env.PS_LIB);process.stdout.write(JSON.stringify(ps.parseList(process.env.PS_ARG)));', ListOut);
        var PlJ: TJSONValue:= TJSONObject.ParseJSONValue(PlText);
        try  // dl:ok nested-try-depth@1a65 -- REVIEWED 2026-12-09 DTEST4F: each parsed JSON value is freed by its own try/finally inside the one scripted run (outer fixture + harness catch); flattening would separate the free from the parse
          var Rows: TJSONArray:= nil;
          var Got: string:= '';
          var PErr: TJSONValue:= nil;
          if PlJ is TJSONObject then
          begin
            Rows:= TJSONObject(PlJ).GetValue('rows') as TJSONArray;
            PErr:= TJSONObject(PlJ).GetValue('error');
          end;
          var RowCount: Integer:= 0;
          if Rows <> nil then
          begin
            RowCount:= Rows.Count;
            for var R: TJSONValue in Rows do Got:= Got + (if Got = '' then '' else ',') + TJSONObject(R).GetValue<string>('key', '');
          end;
          FRec.Add(IdE5, (RowCount = WantRows) and (Got = WantKeys) and (PErr <> nil) and (PErr is TJSONString) and (PErr.Value = ''), 'got=' + Got + ' err=' + (if PErr <> nil then PErr.Value else ''));

          // E6: popupForms row of the parsed list
          var Pf: TJSONObject:= nil;
          if Rows <> nil then
            for var R: TJSONValue in Rows do
              if TJSONObject(R).GetValue<string>('key', '') = 'popupForms' then Pf:= TJSONObject(R);
          var Ch: string:= V.NodeEval('const ps=require(process.env.PS_LIB);process.stdout.write(JSON.stringify(ps.choicesFor(JSON.parse(process.env.PS_ARG))));', (if Pf <> nil then Pf.ToJSON else 'null'));
          FRec.Add(IdE6, IsBool(Pf, 'settable', False) and (Ch = '[]'), 'settable=' + (if Pf <> nil then Pf.GetValue('settable').ToJSON else '') + ' choices=' + Ch);
        finally
          PlJ.Free;
        end;

        // N1: every node test of the extension passes under node
        var Bad: string:= '';
        var Node: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
        var Tests: TArray<string>:= TDirectory.GetFiles(TPath.Combine(VsDir, 'test'), '*.test.js');
        TArray.Sort<string>(Tests);
        for var T: string in Tests do
          if (Node = '') or (TDLProcess.Run(Node, [T], Fx.Work).ExitCode <> 0) then Bad:= Bad + (if Bad = '' then '' else ',') + TPath.GetFileName(T);
        FRec.Add(IdN1, Bad = '', Bad);

        // C1
        var Pkg: string:= TFile.ReadAllText(TPath.Combine(VsDir, 'package.json'));
        var Ext: string:= TFile.ReadAllText(TPath.Combine(VsDir, 'extension.js'));
        FRec.Add(IdC1, TT4S10.Rx(Pkg, '"command":\s*"dragLint\.projectSettings"') and TT4S10.Rx(Ext, 'registerCommand\(''dragLint\.projectSettings'''), '');      finally
        V.Free;
      end;
    except
      on E: Exception do FRec.Add(IdCatch, False, E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10V153SettingsVscodeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V153SettingsVscodeTest.T1SettingsVscodeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SettingsVscodeCheck', [IdE1, IdE2, IdE3, IdE4, IdE5, IdE6, IdN1, IdC1]);
  TDUnitX.RegisterTestFixture(TDLT4fS10V153SettingsVscodeTest);

end.
