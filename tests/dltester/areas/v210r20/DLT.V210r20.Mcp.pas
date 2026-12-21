unit DLT.V210r20.Mcp;

/// <summary>The console's MCP client (DRagLint.Console.Rpc) and the schema-to-form adapter (DRagLint.Console.McpForms).</summary>
/// <remarks>The form tests read the made forms field by field; the Rpc tests talk to the REAL engine
/// (TDLPaths.EngineExe) serving a small indexed project: every tool of the server must become a form, one tool of
/// each kind (native, command-line backed) round-trips, rename_symbol is forced to a dry run, run_compile_check is
/// neither listed nor callable, and Stop ends the server process. Category v210r20.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>inputSchema to form, and form values to typed arguments.</summary>
  [TestFixture]
  [Category('v210r20')]
  TDLTV210r20FormTest = class
  public
    /// <summary>required, enum, integer, boolean and array become field kinds, Optional and Choices.</summary>
    [Test] procedure Schema_ToModel_RequiredAndEnum;
    /// <summary>rename_symbol gets no dry_run field; run_compile_check gets no form.</summary>
    [Test] procedure Schema_HiddenAndForcedFields;
    /// <summary>Values become typed JSON: numbers, true, arrays; blanks are left out.</summary>
    [Test] procedure Values_ToTypedArguments;
  end;

  /// <summary>The client against the real engine.</summary>
  [TestFixture]
  [Category('v210r20')]
  TDLTV210r20RpcTest = class
  strict private
    FDb: string;
    FClient: TObject;
    procedure Start;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Stops the server a test left running.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Every tool the server lists, but the hidden one, is a form; find_symbol is among them.</summary>
    [Test] procedure Mcp_ListTools_EveryToolIsAForm;
    /// <summary>A native tool answers through the form's arguments: find_symbol finds THost.</summary>
    [Test] procedure Mcp_CallFindSymbol_RoundTrips;
    /// <summary>A command-line backed tool answers too: index_status returns JSON.</summary>
    [Test] procedure Mcp_CallCliTool_RoundTrips;
    /// <summary>rename_symbol with dry_run false is sent as a dry run; the raw call without the client is refused.</summary>
    [Test] procedure Mcp_RenameSymbolForcedDryRun;
    /// <summary>run_compile_check is not listed and CallTool refuses it before anything is sent.</summary>
    [Test] procedure Mcp_RunCompileCheckHidden;
    /// <summary>Stop ends the server process, and a second Stop is harmless.</summary>
    [Test] procedure Mcp_StopKillsServer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DRagLint.Console.Model,
  DRagLint.Console.Rpc,
  DRagLint.Console.McpForms,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  SCHEMA_TOOLS =
    '[{"name":"demo","description":"First sentence. Second one.","inputSchema":{"type":"object","properties":{'
    + '"name":{"type":"string","description":"The name"},'
    + '"limit":{"type":"integer","description":"How many"},'
    + '"scope":{"type":"string","enum":["symbol","project"],"description":"Where"},'
    + '"flag":{"type":"boolean","description":"A switch"},'
    + '"db":{"type":"string"},'
    + '"names":{"type":"array","items":{"type":"string"}}},"required":["name"]}},'
    + '{"name":"rename_symbol","description":"r","inputSchema":{"type":"object","properties":{'
    + '"qname":{"type":"string"},"dry_run":{"type":"boolean"}}}},'
    + '{"name":"run_compile_check","description":"c","inputSchema":{"type":"object","properties":{}}}]';
  FIND_SYMBOL = 'find_symbol';
  RENAME_TOOL = 'rename_symbol';
  EXPECTED_DEMO_PARAMS = 6;
  EXPECTED_NUMBER = 5;
  FIXTURE_SYMBOL = 'THost';
  INDEX_TIMEOUT_MS = 120000;

function Tools: TJSONArray;
begin
  Result := TJSONObject.ParseJSONValue(SCHEMA_TOOLS) as TJSONArray;
end;

function ResultText(pResult: TJSONObject): string;
begin
  Result := pResult.ToJSON;
end;

procedure TDLTV210r20FormTest.Schema_ToModel_RequiredAndEnum;
var
  Arr: TJSONArray;
  Forms: TArray<TDLCommandForm>;
  F: TDLCommandForm;
begin
  Arr := Tools;
  try
    Forms := McpToolsToForms(Arr);
  finally
    Arr.Free;
  end;
  F := Forms[0];
  Assert.AreEqual('demo', F.Words);
  Assert.AreEqual('First sentence', F.About);
  Assert.IsTrue(EXPECTED_DEMO_PARAMS = Length(F.Params), 'six properties');
  Assert.AreEqual('--name', F.Params[0].Flag);
  Assert.IsFalse(F.Params[0].Optional, 'name is required');
  Assert.AreEqual('The name', F.Params[0].Help);
  Assert.IsTrue(F.Params[1].Kind = pkInt, 'integer');
  Assert.IsTrue(F.Params[1].Optional, 'limit is optional');
  Assert.IsTrue(F.Params[2].Kind = pkEnum, 'enum');
  Assert.AreEqual('project', F.Params[2].Choices[1]);
  Assert.IsTrue(F.Params[3].Kind = pkSwitch, 'boolean');
  Assert.IsTrue(F.Params[4].Kind = pkDb, 'db');
  Assert.IsTrue(F.Params[EXPECTED_NUMBER].Repeatable, 'array');
end;

procedure TDLTV210r20FormTest.Schema_HiddenAndForcedFields;
var
  Arr: TJSONArray;
  Forms: TArray<TDLCommandForm>;
begin
  Arr := Tools;
  try
    Forms := McpToolsToForms(Arr);
  finally
    Arr.Free;
  end;
  Assert.IsTrue(2 = Length(Forms), 'run_compile_check has no form');
  Assert.AreEqual(RENAME_TOOL, Forms[1].Words);
  Assert.IsTrue(1 = Length(Forms[1].Params), 'dry_run is not a field');
  Assert.AreEqual('--qname', Forms[1].Params[0].Flag);
end;

procedure TDLTV210r20FormTest.Values_ToTypedArguments;
var
  Arr: TJSONArray;
  Forms: TArray<TDLCommandForm>;
  Args: TJSONObject;
begin
  Arr := Tools;
  try
    Forms := McpToolsToForms(Arr);
  finally
    Arr.Free;
  end;
  Args := McpArgsFromValues(Forms[0], ['x', '7', 'project', '1', '', 'a;b']);
  try
    Assert.AreEqual('x', Args.GetValue<string>('name'));
    Assert.AreEqual('7', Args.GetValue('limit').ToJSON, 'a number, not "7"');
    Assert.AreEqual('"project"', Args.GetValue('scope').ToJSON);
    Assert.AreEqual('true', Args.GetValue('flag').ToJSON);
    Assert.IsNull(Args.GetValue('db'), 'a blank is left out');
    Assert.AreEqual('["a","b"]', Args.GetValue('names').ToJSON);
  finally
    Args.Free;
  end;
end;

procedure TDLTV210r20RpcTest.SetupFixture;
var
  Dir: string;
  R: TDLProcResult;
begin
  Dir := TPath.Combine(TDLTemp.NewTestDir('V210r20Rpc', 'fixture'), 'np');
  TDirectory.CreateDirectory(Dir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\refactor\narrowparam')) do
    TFile.Copy(F, TPath.Combine(Dir, TPath.GetFileName(F)));
  FDb := TPath.Combine(Dir, 'p.sqlite');
  R := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Dir, 'NarrowParam.dproj'), '--db', FDb,
    '--library-db', 'none'], Dir, INDEX_TIMEOUT_MS);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.Both);
end;

procedure TDLTV210r20RpcTest.TearDown;
begin
  FreeAndNil(FClient);
end;

procedure TDLTV210r20RpcTest.Start;
begin
  TDLProcess.NoteSpawn;
  FClient := TDLRpcClient.Create;
  TDLRpcClient(FClient).Start(TDLPaths.EngineExe, 'serve --db "' + FDb + '"');
end;

procedure TDLTV210r20RpcTest.Mcp_ListTools_EveryToolIsAForm;
var
  List: TJSONArray;
  Forms: TArray<TDLCommandForm>;
  Found: Boolean;
begin
  Start;
  List := TDLRpcClient(FClient).ListTools;
  try
    Forms := McpToolsToForms(List);
    Assert.IsTrue(Length(Forms) > 0, 'the server lists tools');
    Assert.IsTrue(List.Count = Length(Forms), 'one form per listed tool');
    Found := False;
    for var I: Integer := 0 to List.Count - 1 do
    begin
      Assert.AreEqual(List.Items[I].GetValue<string>('name'), Forms[I].Words);
      Assert.AreNotEqual(RPC_HIDDEN_TOOL, Forms[I].Words);
      Found := Found or (Forms[I].Words = FIND_SYMBOL);
    end;
    Assert.IsTrue(Found, 'find_symbol has a form');
  finally
    List.Free;
  end;
end;

procedure TDLTV210r20RpcTest.Mcp_CallFindSymbol_RoundTrips;
var
  List: TJSONArray;
  Forms: TArray<TDLCommandForm>;
  Values: TArray<string>;
  Res: TJSONObject;
begin
  Start;
  List := TDLRpcClient(FClient).ListTools;
  try
    Forms := McpToolsToForms(List);
  finally
    List.Free;
  end;
  for var F: TDLCommandForm in Forms do
    if F.Words = FIND_SYMBOL then
    begin
      SetLength(Values, Length(F.Params));
      Values[F.IndexOf('--name')] := FIXTURE_SYMBOL;
      Res := TDLRpcClient(FClient).CallTool(F.Words, McpArgsFromValues(F, Values));
      try
        Assert.Contains(ResultText(Res), FIXTURE_SYMBOL);
        Assert.Contains(TDLRpcClient(FClient).LastRequest, '"tools/call"');
        Assert.Contains(TDLRpcClient(FClient).LastResponse, '"result"');
      finally
        Res.Free;
      end;
      Exit;
    end;
  Assert.Fail('no find_symbol form');
end;

procedure TDLTV210r20RpcTest.Mcp_CallCliTool_RoundTrips;
var
  Res: TJSONObject;
begin
  Start;
  Res := TDLRpcClient(FClient).CallTool('index_status', nil);
  try
    Assert.Contains(ResultText(Res), 'content');
    Assert.IsFalse(ResultText(Res).Contains('"isError":true'), 'index_status answered: ' + ResultText(Res));
  finally
    Res.Free;
  end;
end;

procedure TDLTV210r20RpcTest.Mcp_RenameSymbolForcedDryRun;
var
  Res, Raw: TJSONObject;
  Args: TJSONObject;
begin
  Start;
  { positive control: sent raw with dry_run false, the server refuses (no project to write through) }
  Args := TJSONObject.Create;
  Args.AddPair('qname', 'NpUse.THost.ViaBase').AddPair('to', 'ViaBaseX').AddPair('dry_run', TJSONBool.Create(False));
  Raw := TDLRpcClient(FClient).Request('tools/call', TJSONObject.Create.AddPair('name', RENAME_TOOL).AddPair('arguments', Args));
  try
    Assert.Contains(ResultText(Raw), 'refused', True);
  finally
    Raw.Free;
  end;
  Args := TJSONObject.Create;
  Args.AddPair('qname', 'NpUse.THost.ViaBase').AddPair('to', 'ViaBaseX').AddPair('dry_run', TJSONBool.Create(False));
  Res := TDLRpcClient(FClient).CallTool(RENAME_TOOL, Args);
  try
    Assert.Contains(TDLRpcClient(FClient).LastRequest, '"dry_run":true');
    Assert.IsFalse(ResultText(Res).Contains('refused'), 'a dry run is not refused: ' + ResultText(Res));
  finally
    Res.Free;
  end;
end;

procedure TDLTV210r20RpcTest.Mcp_RunCompileCheckHidden;
var
  List: TJSONArray;
  Sent: string;
  Refused: Boolean;
begin
  Start;
  List := TDLRpcClient(FClient).ListTools;
  try
    for var Tool: TJSONValue in List do
      Assert.AreNotEqual(RPC_HIDDEN_TOOL, Tool.GetValue<string>('name'));
  finally
    List.Free;
  end;
  Sent := TDLRpcClient(FClient).LastRequest;
  Refused := False;
  try
    TDLRpcClient(FClient).CallTool(RPC_HIDDEN_TOOL, nil).Free;
  except
    on EDLRpcError do
      Refused := True;
  end;
  Assert.IsTrue(Refused, 'CallTool refuses the hidden tool');
  Assert.AreEqual(Sent, TDLRpcClient(FClient).LastRequest, 'nothing was sent');
end;

procedure TDLTV210r20RpcTest.Mcp_StopKillsServer;
var
  Pid: DWORD;
  H: THandle;
begin
  Start;
  Pid := TDLRpcClient(FClient).ProcessId;
  H := OpenProcess(SYNCHRONIZE, False, Pid);
  Assert.IsTrue(H <> 0, 'positive control: the server process exists');
  try
    Assert.IsTrue(TDLRpcClient(FClient).Running);
    TDLRpcClient(FClient).Stop;
    Assert.IsFalse(TDLRpcClient(FClient).Running);
    Assert.AreEqual(Cardinal(WAIT_OBJECT_0), WaitForSingleObject(H, 0), 'the process ended');
    TDLRpcClient(FClient).Stop;
  finally
    CloseHandle(H);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210r20FormTest);
  TDUnitX.RegisterTestFixture(TDLTV210r20RpcTest);

end.
