unit DLT.T170w.McpExceptionFactsGuard;

/// <summary>Twin of run_mcp_exception_facts_guard.ps1 (editor programme P1): the MCP tool get_exception_facts on tests\fixtures\raise-handle-types.
/// M1: tools/list carries it with a target / name schema and the list holds the tools of the feature registry, no more and no less; M2: {target: TypeFacts.Stamp} returns text byte-identical
/// to `exception-facts --target TypeFacts.Stamp --json`; M3: {name: ELocal} likewise; M4: the target compare fails against the name text, neither
/// selector and both selectors are errors, an unknown routine answers count 0.</summary>
/// <remarks>All 11 checks of the runner, one test case each (the ids are the runner's messages, with the expected tool count 21 written out). The
/// fixture is copied to a scratch folder and indexed into a scratch DB; one `serve` session carries seven requests on stdin. Category t170w.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_exception_facts_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170w')]
  TDLT170wMcpExceptionFactsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1McpExceptionFactsGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common;

const
  CIdTools = 2;
  CIdTarget = 3;
  CIdName = 4;
  CIdNone = 5;
  CIdBoth = 6;
  CIdUnknown = 7;
  C_COUNT = 'M1 tool count is that of the feature registry, name by name';

/// <summary>The names that only one of the two holds: the answer of tools/list and the mcp surfaces of the feature registry (features\generated\manifest.json).</summary>
/// <param name="pTools">The tools array of tools/list.</param>
/// <returns>'' when both hold the same names, each once.</returns>
function ToolDrift(const pTools: TArray<TJSONValue>): string;
begin
  var Drift: TArray<string>:= nil;
  var Registered: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Manifest: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('features\generated\manifest.json')), False, True);
  try
    for var Entry: TJSONValue in Manifest.GetValue<TJSONArray>('entries') do
      for var Surface: TJSONValue in Entry.GetValue<TJSONArray>('surfaces') do
        if Surface.GetValue<string>('type', '') = 'mcp' then
          Registered.AddOrSetValue(Surface.GetValue<string>('tool'), True);
    for var Tool: TJSONValue in pTools do
    begin
      var Name: string:= Tool.GetValue<string>('name', '');
      if not Registered.ContainsKey(Name) then
        Drift:= Drift + ['not registered or listed twice: ' + Name];
      Registered.Remove(Name);
    end;
    for var Missing: string in Registered.Keys do
      Drift:= Drift + ['not listed: ' + Missing];
  finally
    Manifest.Free;
    Registered.Free;
  end;
  Result:= string.Join('; ', Drift);
end;

/// <summary>The `count` member of a facts answer (0 when the text is not a JSON object).</summary>
function FactsCount(const pText: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  if V = nil then
    Exit;
  try
    if V is TJSONObject then
      Result:= TJSONObject(V).GetValue<Integer>('count', 0);
  finally
    V.Free;
  end;
end;

/// <summary>True when the reply with this id is a JSON-RPC error or a tool result flagged isError.</summary>
function IsErrorReply(pR: TT4fRpcResult; pId: Integer): Boolean;
begin
  Result:= pR.ErrorOf(pId) <> nil;
  if Result then
    Exit;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V <> nil then
    Result:= V.GetValue<Boolean>('isError', False);
end;

procedure TDLT170wMcpExceptionFactsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170w-excfacts');
  try
    Fx.OutOnly:= True;
    Fx.CopyFixture('tests\fixtures\raise-handle-types', 'fixture');
    var Db: string:= Fx.P('facts.sqlite');
    var Idx: TC4Res:= Fx.Run(['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add('index exits 0', Idx.Code = 0, 'exit=' + IntToStr(Idx.Code));
    var CliT: string:= Fx.Run(['exception-facts', '--target', 'TypeFacts.Stamp', '--db', Db, '--json']).Out.Trim;
    var CliN: string:= Fx.Run(['exception-facts', '--name', 'ELocal', '--db', Db, '--json']).Out.Trim;
    FRec.Add('control: the CLI answers (non-empty, count > 0)', (FactsCount(CliT) > 0) and (FactsCount(CliN) > 0));
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Db, [
      '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
      '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}',
      TT4s7.CallLine(CIdTarget, 'get_exception_facts', '{"target":"TypeFacts.Stamp"}'),
      TT4s7.CallLine(CIdName, 'get_exception_facts', '{"name":"ELocal"}'),
      TT4s7.CallLine(CIdNone, 'get_exception_facts', '{}'),
      TT4s7.CallLine(CIdBoth, 'get_exception_facts', '{"target":"A","name":"B"}'),
      TT4s7.CallLine(CIdUnknown, 'get_exception_facts', '{"target":"NoSuchRoutine"}')], []);
    try
      var Tools: TArray<TJSONValue>:= nil;
      var Found: TJSONValue:= nil;
      var L: TJSONValue:= R.ResultOf(CIdTools);
      if (L <> nil) and (L.FindValue('tools') is TJSONArray) then
        for var T: TJSONValue in TJSONArray(L.FindValue('tools')) do
        begin
          Tools:= Tools + [T];
          if T.GetValue<string>('name', '') = 'get_exception_facts' then
            Found:= T;
        end;
      FRec.Add('M1 tools/list carries get_exception_facts', Found <> nil);
      FRec.Add('M1 schema names target and name', (Found <> nil) and (Found.FindValue('inputSchema.properties.target') <> nil) and
        (Found.FindValue('inputSchema.properties.name') <> nil));
      FRec.Add(C_COUNT, (Length(Tools) > 0) and (ToolDrift(Tools) = ''), 'count=' + IntToStr(Length(Tools)) + ' ' + ToolDrift(Tools));
      var TxtT: string:= TT4s7.ToolText(R, CIdTarget).Trim;
      var TxtN: string:= TT4s7.ToolText(R, CIdName).Trim;
      FRec.Add('M2 {target} == exception-facts --target --json', (TxtT <> '') and (TxtT = CliT), 'mcp=' + TxtT);
      FRec.Add('M3 {name} == exception-facts --name --json', (TxtN <> '') and (TxtN = CliN), 'mcp=' + TxtN);
      FRec.Add('M4 control: the target compare fails against the name text', TxtT <> CliN);
      FRec.Add('M4 no selector is an error', IsErrorReply(R, CIdNone));
      FRec.Add('M4 both selectors is an error', IsErrorReply(R, CIdBoth));
      var Unk: string:= TT4s7.ToolText(R, CIdUnknown);
      var UV: TJSONValue:= TJSONObject.ParseJSONValue(Unk);
      try
        FRec.Add('M4 unknown routine: count 0, not an error', (UV is TJSONObject) and (TJSONObject(UV).GetValue('count') <> nil) and (FactsCount(Unk) = 0));
      finally
        UV.Free;
      end;
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170wMcpExceptionFactsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170wMcpExceptionFactsGuardTest.T1McpExceptionFactsGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1McpExceptionFactsGuardCheck', ['index exits 0',
    'control: the CLI answers (non-empty, count > 0)',
    'M1 tools/list carries get_exception_facts',
    'M1 schema names target and name',
    C_COUNT,
    'M2 {target} == exception-facts --target --json',
    'M3 {name} == exception-facts --name --json',
    'M4 control: the target compare fails against the name text',
    'M4 no selector is an error',
    'M4 both selectors is an error',
    'M4 unknown routine: count 0, not an error']);
  TDUnitX.RegisterTestFixture(TDLT170wMcpExceptionFactsGuardTest);

end.
