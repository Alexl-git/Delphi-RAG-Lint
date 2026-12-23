unit DLT.T4fs4.LspSwitchVscodeGuard;

/// <summary>Twin of run_lsp_switch_vscode_guard.ps1: the VS Code half of `drag-lint-switch --vscode` on a scratch workspace's .vscode\mcp.json. CASE 1 --status reports file and entry presence; CASE 2 --off backs up the WHOLE file (mcp.json.draglint-yyyymmdd-hhmmss.bak) and removes only the delphi-lsp server (other server and inputs JSON-equal); CASE 3 --off again is a no-op (exit 1, no second backup); CASE 4 --on / --off while the host runs is BLOCKED (exit 2, mtime and bytes untouched); CASE 5 --on restores the newest backup JSON-equal (a second --on exits 1); CASE 6 no backup and no template exits 3 naming --template, and --template restores; CASE 7 a workspace with no .vscode exits cleanly and creates nothing; SAFETY nothing was created beside the workspaces.</summary>
/// <remarks>33 checks as the runner (1:1). The staged drag-lint-switch.exe (TS4Switch.Exe) is spawned with --assume-host-stopped / --assume-host-running, so no VS Code process and no APPDATA\Code profile is read or written; the JSON-equality checks parse and re-serialise with System.JSON (key order kept, as the runner's ConvertTo-Json). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_switch_vscode_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspSwitchVscodeGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SwitchVscodeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4fs4.SwitchCommon;

const
  Fixture = '{'#13#10'  "servers": {'#13#10'    "delphi-lsp": { "type": "stdio", "command": "C:\\x\\DelphiLSPMCPServer.exe", "args": ["--a", "b c"], "env": { "K": "v" } },'#13#10 +
    '    "other": { "type": "http", "url": "http://localhost:1/mcp" }'#13#10'  },'#13#10'  "inputs": []'#13#10'}'#13#10;
  Flags = '--assume-host-stopped';
  MsgNoBackup = 'no backup to restore -- pass --template';
  SettleMs = 1200;

function Utf8NoBom: TEncoding;
begin
  Result:= TUTF8Encoding.Create(False);
end;

procedure WriteUtf8(const pPath, pText: string);
begin
  var E: TEncoding:= Utf8NoBom;
  try
    TFile.WriteAllText(pPath, pText, E);
  finally
    E.Free;
  end;
end;

function ReadUtf8(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.UTF8);
end;

{ The member of a parsed document, as its canonical JSON text ('' when absent). }
function Member(pObj: TJSONValue; const pPath: array of string): string;
begin
  Result:= '';
  var Cur: TJSONValue:= pObj;
  for var K: string in pPath do
  begin
    if not (Cur is TJSONObject) then Exit('');
    Cur:= TJSONObject(Cur).GetValue(K);
    if Cur = nil then Exit('');
  end;
  Result:= Cur.ToJSON;
end;

function Backups(const pDir: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pDir, 'mcp.json.draglint-*.bak');
end;

procedure TDLT4fs4LspSwitchVscodeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4-swvscode');
  try
    if TS4Switch.Missing <> '' then Exit;  // reported once by RequireStaged in the checks
    var Work: string:= Fx.Work;
    var Ws: string:= Fx.P('ws');
    var Vsc: string:= TPath.Combine(Ws, '.vscode');
    TDirectory.CreateDirectory(Vsc);
    var Mcp: string:= TPath.Combine(Vsc, 'mcp.json');
    WriteUtf8(Mcp, Fixture);
    var Orig: TJSONValue:= TJSONObject.ParseJSONValue(Fixture);
    try
      var Sw: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
        begin
          Result:= TS4Switch.Run(pArgs, Work);
        end;
      var Cur: TFunc<string, TJSONValue>:= function(pPath: string): TJSONValue
        begin
          Result:= TJSONObject.ParseJSONValue(ReadUtf8(pPath));
        end;

      // CASE 1: --status reports file + entry presence
      var R: TDLProcResult:= Sw(['--vscode', '--status', '--workspace', Ws, Flags]);
      FRec.Add('--status exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('delphi-lsp: present', TRegEx.IsMatch(R.Both, 'delphi-lsp: present'), R.Both.Trim);
      FRec.Add('reports Code.exe count', TRegEx.IsMatch(R.Both, 'Code\.exe'));

      // CASE 2: --off backs up the whole file, removes only delphi-lsp
      R:= Sw(['--vscode', '--off', '--workspace', Ws, Flags]);
      FRec.Add('--off exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
      var Now1: TJSONValue:= Cur(Mcp);
      try
        FRec.Add('delphi-lsp gone', (Now1 is TJSONObject) and (Member(Now1, ['servers', 'delphi-lsp']) = ''));
        FRec.Add('other server JSON-equal', Member(Now1, ['servers', 'other']) = Member(Orig, ['servers', 'other']));
        FRec.Add('inputs survived', Member(Now1, ['inputs']) = Member(Orig, ['inputs']));
      finally
        Now1.Free;
      end;
      var Bk: TArray<string>:= Backups(Vsc);
      FRec.Add('one .bak written', Length(Bk) = 1, 'found ' + IntToStr(Length(Bk)));
      if Length(Bk) = 1 then
      begin
        FRec.Add('backup name is mcp.json.draglint-yyyymmdd-hhmmss.bak', TRegEx.IsMatch(TPath.GetFileName(Bk[0]), '^mcp\.json\.draglint-\d{8}-\d{6}\.bak$'), TPath.GetFileName(Bk[0]));
        FRec.Add('backup is the whole original file', ReadUtf8(Bk[0]) = Fixture);
      end;

      // CASE 3: POSITIVE CONTROL -- --off again is a no-op
      R:= Sw(['--vscode', '--off', '--workspace', Ws, Flags]);
      FRec.Add('--off again exit 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('no second backup', Length(Backups(Vsc)) = 1);
      R:= Sw(['--vscode', '--status', '--workspace', Ws, Flags]);
      FRec.Add('status says absent', TRegEx.IsMatch(R.Both, 'delphi-lsp: absent'), R.Both.Trim);

      // CASE 4: --on while the host runs is BLOCKED and touches nothing
      var M1: TDateTime:= TFile.GetLastWriteTimeUtc(Mcp);
      var B1: TBytes:= TFile.ReadAllBytes(Mcp);
      Sleep(SettleMs);
      R:= Sw(['--vscode', '--on', '--workspace', Ws, '--assume-host-running']);
      FRec.Add('--on exit 2', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('mtime unchanged', CompareDateTime(TFile.GetLastWriteTimeUtc(Mcp), M1) = 0);
      var B2: TBytes:= TFile.ReadAllBytes(Mcp);
      FRec.Add('bytes unchanged', (Length(B1) = Length(B2)) and CompareMem(@B1[0], @B2[0], Length(B1)));
      R:= Sw(['--vscode', '--off', '--workspace', Ws, '--assume-host-running']);
      FRec.Add('--off exit 2 as well', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));

      // CASE 5: --on restores from the newest backup, JSON-equal
      R:= Sw(['--vscode', '--on', '--workspace', Ws, Flags]);
      FRec.Add('--on exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
      var Now2: TJSONValue:= Cur(Mcp);
      try
        FRec.Add('delphi-lsp restored JSON-equal', Member(Now2, ['servers', 'delphi-lsp']) = Member(Orig, ['servers', 'delphi-lsp']));
        FRec.Add('other still JSON-equal', Member(Now2, ['servers', 'other']) = Member(Orig, ['servers', 'other']));
      finally
        Now2.Free;
      end;
      R:= Sw(['--vscode', '--on', '--workspace', Ws, Flags]);
      FRec.Add('--on again exit 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));

      // CASE 6: no backup and no template -> exit 3; --template restores
      var Ws2: string:= Fx.P('ws2');
      TDirectory.CreateDirectory(TPath.Combine(Ws2, '.vscode'));
      var Mcp2: string:= TPath.Combine(Ws2, '.vscode\mcp.json');
      WriteUtf8(Mcp2, '{"servers":{"other":{"type":"http","url":"http://x"}}}');
      R:= Sw(['--vscode', '--on', '--workspace', Ws2, Flags]);
      FRec.Add('--on exit 3', R.ExitCode = 3, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('message names --template', TRegEx.IsMatch(R.Both, MsgNoBackup), R.Both.Trim);
      var Tpl: string:= Fx.P('tpl.json');
      WriteUtf8(Tpl, '{"type":"stdio","command":"C:\\y\\srv.exe","args":["q"]}');
      R:= Sw(['--vscode', '--on', '--workspace', Ws2, '--template', Tpl, Flags]);
      FRec.Add('--on --template exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
      var N2: TJSONValue:= Cur(Mcp2);
      try
        var Cmd: TJSONValue:= nil;
        if N2 is TJSONObject then
        begin
          var Srv: TJSONValue:= TJSONObject(N2).GetValue('servers');
          if Srv is TJSONObject then
          begin
            var Ll: TJSONValue:= TJSONObject(Srv).GetValue('delphi-lsp');
            if Ll is TJSONObject then Cmd:= TJSONObject(Ll).GetValue('command');
          end;
        end;
        FRec.Add('entry from template', (Cmd <> nil) and (Cmd.Value = 'C:\y\srv.exe'));
        var Url: TJSONValue:= nil;
        if (N2 is TJSONObject) and (TJSONObject(N2).GetValue('servers') is TJSONObject) and (TJSONObject(TJSONObject(N2).GetValue('servers')).GetValue('other') is TJSONObject) then
          Url:= TJSONObject(TJSONObject(TJSONObject(N2).GetValue('servers')).GetValue('other')).GetValue('url');
        FRec.Add('other kept', (Url <> nil) and (Url.Value = 'http://x'));
      finally
        N2.Free;
      end;

      // CASE 7: no .vscode directory at all (clean exit, nothing created)
      var Ws3: string:= Fx.P('ws3');
      TDirectory.CreateDirectory(Ws3);
      R:= Sw(['--vscode', '--on', '--workspace', Ws3, Flags]);
      FRec.Add('--on without .vscode exit 3', R.ExitCode = 3, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
      FRec.Add('clean message, no exception', TRegEx.IsMatch(R.Both, MsgNoBackup) and not TRegEx.IsMatch(R.Both, 'EDirectoryNotFound|Exception'));
      FRec.Add('no .vscode created', not TDirectory.Exists(TPath.Combine(Ws3, '.vscode')));
      R:= Sw(['--vscode', '--off', '--workspace', Ws3, Flags]);
      FRec.Add('--off without mcp.json exit 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
      R:= Sw(['--vscode', '--status', '--workspace', Ws3, Flags]);
      FRec.Add('--status without mcp.json exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('--status says mcp.json absent and delphi-lsp absent', TRegEx.IsMatch(R.Both, 'mcp\.json: absent') and TRegEx.IsMatch(R.Both, 'delphi-lsp: absent'), R.Both.Trim);

      // SAFETY: nothing outside the scratch workspaces was created
      var Stray: Integer:= 0;
      for var E: string in TDirectory.GetFileSystemEntries(Work) do
      begin
        var Nm: string:= TPath.GetFileName(E);
        if not ((Nm = 'ws') or (Nm = 'ws2') or (Nm = 'ws3') or (Nm = 'tpl.json')) then Inc(Stray);
      end;
      FRec.Add('no stray files beside ws', Stray = 0, IntToStr(Stray) + ' stray entries');
    finally
      Orig.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspSwitchVscodeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs4LspSwitchVscodeGuardTest.T1SwitchVscodeCheck(const pId: string);
begin
  TS4Switch.RequireStaged;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SwitchVscodeCheck', ['--status exit 0', 'delphi-lsp: present', 'reports Code.exe count', '--off exit 0', 'delphi-lsp gone', 'other server JSON-equal', 'inputs survived',
    'one .bak written', 'backup name is mcp.json.draglint-yyyymmdd-hhmmss.bak', 'backup is the whole original file', '--off again exit 1', 'no second backup', 'status says absent',
    '--on exit 2', 'mtime unchanged', 'bytes unchanged', '--off exit 2 as well', '--on exit 0', 'delphi-lsp restored JSON-equal', 'other still JSON-equal', '--on again exit 1', '--on exit 3',
    'message names --template', '--on --template exit 0', 'entry from template', 'other kept', '--on without .vscode exit 3', 'clean message, no exception', 'no .vscode created',
    '--off without mcp.json exit 1', '--status without mcp.json exit 0', '--status says mcp.json absent and delphi-lsp absent', 'no stray files beside ws']);
  TDUnitX.RegisterTestFixture(TDLT4fs4LspSwitchVscodeGuardTest);

end.
