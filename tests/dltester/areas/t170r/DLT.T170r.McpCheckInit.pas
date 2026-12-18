unit DLT.T170r.McpCheckInit;

/// <summary>Twin of run_mcp_check_init_guard.ps1 (v152 lane HBMCP): the MCP tool check_init over a stdio `serve --db` session on a tiny fixture (unit HbCfg:
/// two globals GCount / GOther, a Bump routine and an initialization section). Checks: C1 tools/list carries check_init with a target / at / explain /
/// max_routines schema; C2 {target} is byte-identical to `check-init &lt;target&gt; --json` (budget.ms zeroed); C3 {at} equals `check-init --at --json`;
/// C4 the answer parses and the verdict is SET / NEVER-SET / MAY-BE-UNSET; C5 controls: no target and no at is an error, a malformed at is an error, the
/// compare can fail (two different targets differ); C6 max_seconds is in the schema, {max_seconds: 0.000001} times out, the plain answer does not, a
/// negative max_seconds is an error.</summary>
/// <remarks>All 15 checks of the runner, one test case each (the ids are the runner's messages). The request lines go to a file the spawned server reads as
/// stdin; only a scratch folder is written. Category t170r.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_mcp_check_init_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170r')]
  TDLT170rMcpCheckInitTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1McpCheckInitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170r.Common;

const
  CTimeoutMs = 600000;
  CNoUnknownTool = -32601;

function UnitText: string;
begin
  Result:= string.Join(#13#10, ['unit HbCfg;', '', 'interface', '', 'var', '  GCount: Integer;', '  GOther: string;', '', 'procedure Bump;', '',
    'implementation', '', 'procedure Bump;', 'begin', '  GCount:= GCount + 1;', 'end;', '', 'initialization', '  GCount:= 0;', '', 'end.']) + #13#10;
end;

/// <summary>The trimmed stdout of a CLI answer (the runner's 2>$null).</summary>
function Cli(const pExe: string; const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(pExe, pArgs, '', CTimeoutMs).StdOut.Trim;
end;

/// <summary>A tools/call request line.</summary>
function Call(pId: Integer; const pArgsJson: string): string;
begin
  Result:= '{"jsonrpc":"2.0","id":' + IntToStr(pId) + ',"method":"tools/call","params":{"name":"check_init","arguments":' + pArgsJson + '}}';
end;

/// <summary>The text of the first content item of a tools/call reply, trimmed; empty when there is none.</summary>
function ToolText(pReply: TJSONValue): string;
begin
  Result:= '';
  var Items: TArray<TJSONValue>:= TJ170.Items(pReply, 'result.content');
  if Length(Items) > 0 then
    Result:= TJ170.Str(Items[0], 'text').Trim;
end;

/// <summary>INT11: budget.ms is wall time; compare with it zeroed.</summary>
function NoMs(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '"ms":\d+', '"ms":0');
end;

/// <summary>An error reply that is not unknown-tool: an error object with another code, or result.isError.</summary>
function IsToolError(pReply: TJSONValue): Boolean;
begin
  var Err: TJSONValue:= TJ170.At(pReply, 'error');
  Result:= ((Err <> nil) and (TJ170.Str(pReply, 'error.code') <> IntToStr(CNoUnknownTool))) or (TJ170.Str(pReply, 'result.isError') = 'true');
end;

procedure TDLT170rMcpCheckInitTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1McpCheckInitCheck');
  var Work: string:= TDLWorkDir.New('mcpci');
  var Owned: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var Exe: string:= TT3.Exe;
    var Fx: string:= TPath.Combine(Work, 'fixture');
    var Pas: string:= TPath.Combine(Fx, 'HbCfg.pas');
    TJ170.PutAscii(Pas, UnitText);
    var Db: string:= TPath.Combine(Work, 'ci.sqlite');
    var Ix: TDLProcResult:= TDLProcess.Run(Exe, ['index', Fx, '--db', Db], '', CTimeoutMs);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var At: string:= Pas + ':15:3';
    var CliT: string:= Cli(Exe, ['check-init', 'HbCfg.GCount', '--db', Db, '--json']);
    var CliA: string:= Cli(Exe, ['check-init', '--at', At, '--db', Db, '--json']);
    var CliO: string:= Cli(Exe, ['check-init', 'HbCfg.GOther', '--db', Db, '--json']);
    FRec.Add('control: the CLI answers (non-empty JSON)', (CliT <> '') and (CliA <> '') and (CliO <> ''));

    var Req: TArray<string>:= [
      '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
      '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}',
      Call(3, '{"target":"HbCfg.GCount"}'),
      Call(4, '{"at":"' + At.Replace('\', '\\') + '"}'),  // dl:ok magic-literal@4262 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      Call(5, '{}'),
      Call(6, '{"at":"nonsense"}'),
      Call(7, '{"target":"HbCfg.GOther"}'),
      Call(8, '{"target":"HbCfg.GCount","max_seconds":0.000001}'),
      Call(9, '{"target":"HbCfg.GCount","max_seconds":-1}')];
    var InFile: string:= TPath.Combine(Work, 'mcp.in');
    TFile.WriteAllText(InFile, string.Join(#10, Req) + #10, TEncoding.ASCII);
    var Srv: TDLProcResult:= TDLProcess.RunStdIn(Exe, ['serve', '--db', Db], InFile, '', CTimeoutMs);
    var Rep: TDictionary<Integer, TJSONValue>:= TDictionary<Integer, TJSONValue>.Create;
    try
      for var Ln: string in Srv.StdOut.Replace(#13#10, #10).Split([#10]) do
      begin
        var V: TJSONValue:= TJ170.Parse(Ln.Trim);
        if V = nil then
          Continue;
        Owned.Add(V);
        var Id: Integer:= StrToIntDef(TJ170.Str(V, 'id'), 0);
        if Id <> 0 then
          Rep.AddOrSetValue(Id, V);
      end;
      var Reply: TFunc<Integer, TJSONValue>:=
        function(pId: Integer): TJSONValue
        begin
          if not Rep.TryGetValue(pId, Result) then
            Result:= nil;
        end;
      var Tool: TJSONValue:= nil;
      for var T: TJSONValue in TJ170.Items(Reply(2), 'result.tools') do
        if TJ170.Str(T, 'name') = 'check_init' then
        begin
          Tool:= T;
          Break;
        end;
      FRec.Add('C1 tools/list carries check_init', Tool <> nil);
      var Props: TJSONValue:= TJ170.At(Tool, 'inputSchema.properties');
      var HasProp: TFunc<string, Boolean>:=
        function(pName: string): Boolean
        begin
          Result:= (Props is TJSONObject) and (TJSONObject(Props).GetValue(pName) <> nil);
        end;
      FRec.Add('C1 schema names target, at, explain, max_routines', HasProp('target') and HasProp('at') and HasProp('explain') and HasProp('max_routines'));
      var TxtT: string:= ToolText(Reply(3));  // dl:ok magic-literal@3df3 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      var TxtA: string:= ToolText(Reply(4));  // dl:ok magic-literal@426b -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      var TxtO: string:= ToolText(Reply(7));  // dl:ok magic-literal@44b6 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      FRec.Add('C2 {target} == check-init <target> --json', (TxtT <> '') and (NoMs(TxtT) = NoMs(CliT)), 'mcp=' + TxtT);
      FRec.Add('C3 {at} == check-init --at --json', (TxtA <> '') and (NoMs(TxtA) = NoMs(CliA)), 'mcp=' + TxtA);
      FRec.Add('C2 second target == its CLI text', (TxtO <> '') and (NoMs(TxtO) = NoMs(CliO)));
      var Doc: TJSONValue:= TJ170.Parse(TxtT);
      Owned.Add(Doc);
      var Verdict: string:= TJ170.Str(Doc, 'verdict');
      FRec.Add('C4 answer parses and verdict is one of the three literals', (Doc <> nil) and ((Verdict = 'SET') or (Verdict = 'NEVER-SET') or (Verdict = 'MAY-BE-UNSET')),
        'verdict=' + Verdict);
      FRec.Add('C5 control: GCount text differs from GOther text, so the compare can fail', TxtT <> TxtO);
      FRec.Add('C5 no target and no at is an error (not unknown-tool -32601)', IsToolError(Reply(5)));  // dl:ok magic-literal@8035 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      FRec.Add('C5 malformed at is an error (not unknown-tool -32601)', IsToolError(Reply(6)));  // dl:ok magic-literal@e7d9 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      FRec.Add('C6 schema names max_seconds', HasProp('max_seconds'));
      var DocS: TJSONValue:= TJ170.Parse(ToolText(Reply(8)));  // dl:ok magic-literal@15a7 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      Owned.Add(DocS);
      FRec.Add('C6 {max_seconds: 0.000001} -> budget.timed_out', (DocS <> nil) and (TJ170.Str(DocS, 'budget.timed_out') = 'true'), ToolText(Reply(8)));  // dl:ok magic-literal@8d56 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      FRec.Add('C6 control: plain {target} is not timed out', (Doc <> nil) and (TJ170.Str(Doc, 'budget.timed_out') <> 'true'));
      FRec.Add('C6 negative max_seconds is an error (not unknown-tool -32601)', IsToolError(Reply(9)));  // dl:ok magic-literal@5a11 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
    finally
      Rep.Free;
    end;
  finally
    Owned.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170rMcpCheckInitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170rMcpCheckInitTest.T1McpCheckInitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1McpCheckInitCheck', ['index exits 0', 'control: the CLI answers (non-empty JSON)', 'C1 tools/list carries check_init',
    'C1 schema names target, at, explain, max_routines', 'C2 {target} == check-init <target> --json', 'C3 {at} == check-init --at --json',
    'C2 second target == its CLI text', 'C4 answer parses and verdict is one of the three literals',
    'C5 control: GCount text differs from GOther text, so the compare can fail', 'C5 no target and no at is an error (not unknown-tool -32601)',
    'C5 malformed at is an error (not unknown-tool -32601)', 'C6 schema names max_seconds', 'C6 {max_seconds: 0.000001} -> budget.timed_out',
    'C6 control: plain {target} is not timed out', 'C6 negative max_seconds is an error (not unknown-tool -32601)']);
  TDUnitX.RegisterTestFixture(TDLT170rMcpCheckInitTest);

end.
