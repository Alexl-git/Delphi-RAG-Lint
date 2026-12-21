unit DLT.V210chgsigverb.Verb;

/// <summary>The change-signature verb as a user runs it: `drag-lint change-signature ...` against a fixture index.</summary>
/// <remarks>The plan engine itself is area v210chgsig; this area covers what the verb adds: flag parsing and its usage errors,
/// the plan print and --json, exit 2 with the refusal code on stderr, --apply (all files or none) and the MCP tool
/// change_signature, which is plan-only. The shared fixture is only planned against; every test that writes uses its own
/// fixture folder. Category v210chgsigverb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common,
  DLT.T4f.Common;

type
  /// <summary>change-signature verb.</summary>
  [TestFixture]
  [Category('v210chgsigverb')]
  TDLV210chgsigVerbTest = class
  strict private
    FFx: TT4e7Fx;
    FRpc: TT4fRpcResult;
    FUseBefore: string;
    FUseAfter: string;
    function Verb(const pFlags: array of string): TC4Res;
  public
    /// <summary>Writes and indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the fixture.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--add prints the plan (edits at the headers and the call site), exits 0 and writes nothing.</summary>
    [Test] procedure AddPrintsPlanAndWritesNothing;
    /// <summary>--json is one document: schema, refused false, the edits with their files.</summary>
    [Test] procedure PlanJsonHasEdits;
    /// <summary>--remove and --order reach the engine (control for the refusal below).</summary>
    [Test] procedure RemoveAndOrderPlan;
    /// <summary>A refusal exits 2 and names its code on stderr; the control (a parameter nobody reads) is planned.</summary>
    [Test] procedure RefusalExitsTwoWithCode;
    /// <summary>--json of a refusal carries refused true and the code, still exit 2.</summary>
    [Test] procedure RefusalJson;
    /// <summary>No operation, two operations, --add without a value, --plan with --apply, a bad --position: exit 2.</summary>
    [Test] procedure UsageErrorsExitTwo;
    /// <summary>--add "decl=value" with --position and --keep-default is read the way the engine documents it.</summary>
    [Test] procedure AddPositionAndKeepDefault;
    /// <summary>--apply --no-compile-gate writes the declaration, the implementation and the call site (all files).</summary>
    [Test] procedure ApplyWritesEveryFile;
    /// <summary>--apply without --project and without a project the gate can find exits 2 and writes nothing.</summary>
    [Test] procedure ApplyWithoutProjectIsRefused;
    /// <summary>The MCP tool change_signature is listed and returns the plan of --plan --json; the source stays as it was.</summary>
    [Test] procedure McpToolPlansAndWritesNothing;
    /// <summary>The MCP tool refuses two operations (-32602) and a refusal of the planner comes back with its code; it keeps serving.</summary>
    [Test] procedure McpToolRefusals;
    /// <summary>--apply through the compile gate: a project that builds before and after is written and says so; the same call with a
    /// default that breaks a call site is rolled back (exit 1, REFUSED, every file as it was).</summary>
    [Test] procedure GatedApplyBuildsOrRollsBack;
    /// <summary>--help lists the verb with its flags; a usage error prints the verb's own help with the known limits.</summary>
    [Test] procedure HelpListsTheVerb;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  CRLF = #13#10;
  DPR = 'program cs;' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib in ''uCsLib.pas'',' + CRLF +
    '  uCsUse in ''uCsUse.pas'';' + CRLF + CRLF + 'begin' + CRLF + '  UseAll;' + CRLF + 'end.' + CRLF;
  LIB = 'unit uCsLib;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF + '  TCalc = class' + CRLF +
    '  public' + CRLF + '    function Scale(A: Integer): Integer;' + CRLF +
    '    function Mix(A, B: Integer; C: Integer): Integer;' + CRLF +
    '    function Pair(const S: string; N: Integer): string;' + CRLF + '  end;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'function TCalc.Scale(A: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A * 2;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Mix(A, B: Integer; C: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A + B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Pair(const S: string; N: Integer): string;' + CRLF + 'begin' + CRLF + '  Result := S;' + CRLF + 'end;' + CRLF + CRLF +
    'end.' + CRLF;
  USE = 'unit uCsUse;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'procedure UseAll;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib;' + CRLF + CRLF + 'procedure UseAll;' + CRLF + 'var' + CRLF +
    '  C: TCalc;' + CRLF + 'begin' + CRLF + '  C := TCalc.Create;' + CRLF + '  Writeln(C.Scale(3));' + CRLF +
    '  Writeln(C.Mix(1, 2, 3));' + CRLF + '  Writeln(C.Pair(''a'', 1));' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;

procedure Fixture(pFx: TT4e7Fx);
begin
  pFx.Put('cs\cs.dpr', DPR);
  pFx.Put('cs\uCsLib.pas', LIB);
  pFx.Put('cs\uCsUse.pas', USE);
  var Ix:= pFx.IndexProj(pFx.P('cs\cs.dpr'), pFx.P('cs.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
end;

function Rpc(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function ToolCall(pId: Integer; const pArgs: string): string;
begin
  Result:= Rpc(pId, 'tools/call', '{"name":"change_signature","arguments":' + pArgs + '}');
end;

procedure TDLV210chgsigVerbTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210chgsigverb');
  Fixture(FFx);
  FUseBefore:= THashSHA2.GetHashStringFromFile(FFx.P('cs\uCsUse.pas'));
  FRpc:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.P(''), FFx.P('cs.sqlite'),
    [Rpc(1, 'initialize', '{}'), Rpc(2, 'tools/list', '{}'),
     ToolCall(3, '{"name":"uCsLib.TCalc.Scale","add":"pFactor: Integer=1"}'),
     ToolCall(4, '{"name":"uCsLib.TCalc.Scale","add":"pFactor: Integer=1","remove":"A"}'),
     ToolCall(5, '{"name":"uCsLib.TCalc.Mix","remove":"A"}'),
     ToolCall(6, '{"name":"uCsLib.TCalc.Pair","order":"N,S"}')], [], 180000);
  FUseAfter:= THashSHA2.GetHashStringFromFile(FFx.P('cs\uCsUse.pas'));
end;

procedure TDLV210chgsigVerbTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV210chgsigVerbTest.Verb(const pFlags: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['change-signature', '--db', FFx.P('cs.sqlite')];
  for var F in pFlags do Args:= Args + [F];
  Result:= FFx.Run(Args);
end;

procedure TDLV210chgsigVerbTest.AddPrintsPlanAndWritesNothing;
begin
  var Before:= TFile.ReadAllText(FFx.P('cs\uCsUse.pas'));
  var R:= Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, '"Scale(3)" -> "Scale(3, 1)"', R.Out);
  Assert.Contains(R.Out, 'after: (A: Integer; pFactor: Integer)', R.Out);
  Assert.Contains(R.Out, 'Pass --apply to write', R.Out);
  Assert.AreEqual(Before, TFile.ReadAllText(FFx.P('cs\uCsUse.pas')), 'a plan writes nothing');
end;

procedure TDLV210chgsigVerbTest.PlanJsonHasEdits;
begin
  var R:= Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1', '--json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsNotNull(R.J, R.Out);
  Assert.AreEqual('change-signature/1', R.J.GetValue<string>('schema'), R.Out);
  Assert.IsFalse(R.J.GetValue<Boolean>('refused'), R.Out);
  Assert.IsFalse(R.J.GetValue<Boolean>('applied'), R.Out);
  Assert.AreEqual(3, (R.J.GetValue<TJSONArray>('edits')).Count, R.Out);
  Assert.Contains(R.J.GetValue<string>('edits[2].file'), 'uCsUse.pas', R.Out);
end;

procedure TDLV210chgsigVerbTest.RemoveAndOrderPlan;
begin
  var R:= Verb(['--name', 'uCsLib.TCalc.Mix', '--remove', 'C']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, '"Mix(1, 2, 3)" -> "Mix(1, 2)"', R.Out);
  R:= Verb(['--name', 'uCsLib.TCalc.Pair', '--order', 'N,S']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, '"Pair(''a'', 1)" -> "Pair(1, ''a'')"', R.Out);
end;

procedure TDLV210chgsigVerbTest.RefusalExitsTwoWithCode;
begin
  var R:= Verb(['--name', 'uCsLib.TCalc.Mix', '--remove', 'A']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (param-read)', R.Out);
end;

procedure TDLV210chgsigVerbTest.RefusalJson;
begin
  var R:= Verb(['--name', 'uCsLib.TCalc.Mix', '--remove', 'A', '--json']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsNotNull(R.J, R.Out);
  Assert.IsTrue(R.J.GetValue<Boolean>('refused'), R.Out);
  Assert.AreEqual('param-read', R.J.GetValue<string>('refusal'), R.Out);
  Assert.AreEqual(0, (R.J.GetValue<TJSONArray>('edits')).Count, R.Out);
end;

procedure TDLV210chgsigVerbTest.UsageErrorsExitTwo;
begin
  Assert.AreEqual(2, Verb(['--name', 'uCsLib.TCalc.Scale']).Code, 'no operation');
  Assert.AreEqual(2, Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'p: Integer=1', '--remove', 'A']).Code, 'two operations');
  Assert.AreEqual(2, Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'p: Integer']).Code, 'add without a value');
  Assert.AreEqual(2, Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'p: Integer=1', '--position', 'x']).Code, 'bad position');
  Assert.AreEqual(2, Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'p: Integer=1', '--plan', '--apply']).Code, 'plan and apply');
  Assert.AreEqual(2, Verb(['--add', 'p: Integer=1']).Code, 'no name');
end;

procedure TDLV210chgsigVerbTest.AddPositionAndKeepDefault;
begin
  var R:= Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1', '--position', '1']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'after: (pFactor: Integer; A: Integer)', R.Out);
  Assert.Contains(R.Out, '"Scale(3)" -> "Scale(1, 3)"', R.Out);
  R:= Verb(['--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1', '--keep-default']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'after: (A: Integer; pFactor: Integer = 1)', R.Out);
end;

procedure TDLV210chgsigVerbTest.ApplyWritesEveryFile;
begin
  var Fx:= TT4e7Fx.Create('v210chgsigverb-apply');
  try
    Fixture(Fx);
    var R:= Fx.Run(['change-signature', '--db', Fx.P('cs.sqlite'), '--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1',
      '--apply', '--no-compile-gate', '--no-backup', '--project', Fx.P('cs\cs.dpr')]);
    Assert.AreEqual(0, R.Code, R.Out);
    Assert.Contains(R.Out, 'Applied:', R.Out);
    var Lib:= TFile.ReadAllText(Fx.P('cs\uCsLib.pas'));
    Assert.Contains(Lib, 'function Scale(A: Integer; pFactor: Integer): Integer;', 'declaration');
    Assert.Contains(Lib, 'function TCalc.Scale(A: Integer; pFactor: Integer): Integer;', 'implementation');
    Assert.Contains(TFile.ReadAllText(Fx.P('cs\uCsUse.pas')), 'C.Scale(3, 1)', 'call site');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210chgsigVerbTest.ApplyWithoutProjectIsRefused;
begin
  var Fx:= TT4e7Fx.Create('v210chgsigverb-noproj');
  try
    Fixture(Fx);
    var Before:= TFile.ReadAllText(Fx.P('cs\uCsUse.pas'));
    var R:= Fx.Run(['change-signature', '--db', Fx.P('cs.sqlite'), '--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1',
      '--apply']);
    Assert.AreEqual(2, R.Code, R.Out);
    Assert.AreEqual(Before, TFile.ReadAllText(Fx.P('cs\uCsUse.pas')), 'a refused gate writes nothing');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210chgsigVerbTest.McpToolPlansAndWritesNothing;
begin
  var Listed:= False;
  var Tools:= FRpc.ResultOf(2).GetValue<TJSONArray>('tools');
  for var T in Tools do Listed:= Listed or (T.GetValue<string>('name') = 'change_signature');
  Assert.IsTrue(Listed, 'tools/list offers change_signature');
  var Doc:= TJSONObject.ParseJSONValue(FRpc.ResultOf(3).GetValue<TJSONArray>('content').Items[0].GetValue<string>('text'));
  try
    Assert.IsNotNull(Doc, 'the tool answers one JSON document');
    Assert.AreEqual('change-signature/1', Doc.GetValue<string>('schema'));
    Assert.IsFalse(Doc.GetValue<Boolean>('refused'));
    Assert.AreEqual(3, Doc.GetValue<TJSONArray>('edits').Count);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(FUseBefore, FUseAfter, 'a tool call never writes a source file');
end;

procedure TDLV210chgsigVerbTest.McpToolRefusals;
begin
  var E:= FRpc.ErrorOf(4);
  Assert.IsNotNull(E, 'two operations are refused');
  Assert.AreEqual(-32602, E.GetValue<Integer>('code', 0), E.ToJSON);
  var R:= FRpc.ErrorOf(5);
  Assert.IsNotNull(R, 'a refused plan is an error answer');
  Assert.Contains(R.GetValue<string>('message', ''), 'param-read', R.ToJSON);
  Assert.IsNull(FRpc.ErrorOf(6), 'the next call is served: ' + FRpc.ResultOf(6).ToJSON);
end;

procedure TDLV210chgsigVerbTest.GatedApplyBuildsOrRollsBack;
const
  SHOP: array[0..5] of string = ('Shop.dpr', 'Shop.dproj', 'AppMain.pas', 'Orders.pas', 'Stock.pas', 'Reports.pas');
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: no rsvars');
  var Fx:= TT4e7Fx.Create('v210chgsigverb-gate');
  try
    for var F in SHOP do Fx.Put('shop\' + F, TFile.ReadAllText(TDLPaths.Repo('tests\cyclefix\shop\' + F), TEncoding.ASCII));
    var Ix:= Fx.IndexProj(Fx.P('shop\Shop.dproj'), Fx.P('shop.sqlite'), ['--library-db', 'none']);
    Assert.AreEqual(0, Ix.Code, Ix.Out);
    var Orders:= TFile.ReadAllText(Fx.P('shop\Orders.pas'));
    var Base: TArray<string>:= ['change-signature', '--db', Fx.P('shop.sqlite'), '--name', 'AppMain.TAppMain.Note', '--apply',
      '--project', Fx.P('shop\Shop.dproj'), '--platform', 'win64'];
    var Broken:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Base + ['--add', 'pTag: Integer=''abc'''], Fx.P(''));
    Assert.AreEqual(1, Broken.ExitCode, 'a rewrite that does not build is rolled back: ' + Broken.Both);
    Assert.Contains(Broken.Both, 'REFUSED (compile-error)', Broken.Both);
    Assert.AreEqual(Orders, TFile.ReadAllText(Fx.P('shop\Orders.pas')), 'rolled back: the call site is as it was');
    var Good:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Base + ['--add', 'pLevel: Integer=0'], Fx.P(''));
    Assert.AreEqual(0, Good.ExitCode, Good.Both);
    Assert.Contains(Good.Both, 'no new warnings or hints after the write', Good.Both);
    Assert.Contains(TFile.ReadAllText(Fx.P('shop\Orders.pas')), ', 0);', 'the call site was rewritten');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210chgsigVerbTest.HelpListsTheVerb;
begin
  var R:= FFx.Run(['--help']);
  Assert.Contains(R.Out, 'drag-lint change-signature --name', R.Out);
  var V:= Verb(['--name', 'uCsLib.TCalc.Scale']);
  Assert.Contains(V.Out, '--order a,b,c', V.Out);
  Assert.Contains(V.Out, 'comments inside a rewritten', V.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210chgsigVerbTest);

end.
