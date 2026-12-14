unit DLT.V169ctxlib1.McpLibraryDefault;

/// <summary>1.69 CTXLIB1: MCP get_context_bundle binds the Library calls count against the served
/// library stores BY DEFAULT, the way `context` does (E-CONTEXT-LIBCALLS), and library_db=none opts out.
/// Owner ruling 2026-12-13: default-on only because the measured extra cost is < 300 ms per call
/// (C:\TEMP\claude\lanes\v169\CTXLIB1\MEASURE.md).</summary>
/// <remarks>Fixture tests\callresolve\fixtures\xtyped: xt_lib = library, xt_app = project indexed WITHOUT
/// a library (no stored external_target, so a library_calls key can only come from the oracle).
/// C1 is the positive control (the CLI with --library-db names the same library and counts
/// calls: a fixture that never binds would make D1 and O1 pass vacuously). Category v169ctxlib1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>serve --db app --db lib, get_context_bundle xt_app.Go.</summary>
  [TestFixture]
  [Category('v169ctxlib1')]
  TDLV169Ctxlib1McpLibraryDefaultTest = class
  strict private
    FDir    : string;
    FDefault: string;
    FOptOut : string;
    FNoLib  : string;
    FCli    : string;
  public
    /// <summary>Indexes lib and app once and runs one scripted serve session.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>C1 control: the CLI with the library counts Go's library calls through the oracle.</summary>
    [Test] procedure C1_Control_CliCountsLibraryCalls;
    /// <summary>D1: with a library served, the default answer carries library_calls via oracle.</summary>
    [Test] procedure D1_DefaultBindsServedLibrary;
    /// <summary>O1: library_db=none keeps the stored-only answer (no library_calls key).</summary>
    [Test] procedure O1_NoneOptsOut;
    /// <summary>N1: with no library served the answer has no library_calls key.</summary>
    [Test] procedure N1_NoLibraryServedNoKey;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4f.Common;

const
  FIXTURE = 'tests\callresolve\fixtures\xtyped';
  SERVE_MS = 60000;
  INIT_LINE = '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05",' +
    '"capabilities":{},"clientInfo":{"name":"t","version":"1"}}}';
  ID_DEFAULT = 1;
  ID_OPTOUT = 2;
  ID_NOLIB = 3;

/// <summary>result.content[0].text of reply pId, parsed; nil when absent or not JSON. Caller frees.</summary>
function BundleOf(pR: TT4fRpcResult; pId: Integer): TJSONObject;
begin
  Result:= nil;
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit;
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C = nil) or (C.Count = 0) then Exit;
  Result:= TJSONObject.ParseJSONValue(C.Items[0].GetValue<string>('text', '')) as TJSONObject;
end;

/// <summary>The library_calls object of a bundle, '' when the key is absent; else count|via.</summary>
function LibCalls(pBundle: TJSONObject): string;
begin
  Result:= '<no bundle>';
  if pBundle = nil then Exit;
  var L: TJSONObject:= pBundle.GetValue('library_calls') as TJSONObject;
  Result:= (if L = nil then '' else IntToStr(L.GetValue<Integer>('count', 0)) + '|' + L.GetValue<string>('via', ''));
end;

function CallLine(pId: Integer; const pArgs: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"get_context_bundle","arguments":%s}}', [pId, pArgs]);
end;

procedure TDLV169Ctxlib1McpLibraryDefaultTest.SetupFixture;
var
  LibDir, AppDir, LibDb, AppDb: string;
begin
  FDir:= TDLWorkDir.New('v169ctxlib1');
  LibDir:= TPath.Combine(FDir, 'lib');
  AppDir:= TPath.Combine(FDir, 'app');
  TDirectory.CreateDirectory(LibDir);
  TDirectory.CreateDirectory(AppDir);
  TFile.Copy(TDLPaths.Repo(FIXTURE + '\xt_lib.pas'), TPath.Combine(LibDir, 'xt_lib.pas'));
  TFile.Copy(TDLPaths.Repo(FIXTURE + '\xt_app.pas'), TPath.Combine(AppDir, 'xt_app.pas'));
  TFile.Copy(TDLPaths.Repo(FIXTURE + '\xt_app2.pas'), TPath.Combine(AppDir, 'xt_app2.pas'));
  LibDb:= TPath.Combine(FDir, 'lib.sqlite');
  AppDb:= TPath.Combine(FDir, 'app.sqlite');
  TDLEngine.Run(['index', LibDir, '--db', LibDb], FDir);
  TDLEngine.Run(['index', AppDir, '--db', AppDb], FDir);
  FCli:= TDLEngine.Run(['context', '--task', 'modify Go', '--db', AppDb, '--library-db', LibDb, '--format', 'json'], FDir).StdOut;
  var Q: string:= '"qname":"xt_app.Go"';
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, FDir, AppDb,
    [INIT_LINE, CallLine(ID_DEFAULT, '{' + Q + '}'), CallLine(ID_OPTOUT, '{' + Q + ',"library_db":"none"}')], ['--db', LibDb], SERVE_MS);
  try
    var B: TJSONObject:= BundleOf(R, ID_DEFAULT);
    try FDefault:= LibCalls(B); finally B.Free; end;
    B:= BundleOf(R, ID_OPTOUT);
    try FOptOut:= LibCalls(B); finally B.Free; end;
  finally
    R.Free;
  end;
  R:= TT4fRpc.McpSession(TDLPaths.EngineExe, FDir, AppDb, [INIT_LINE, CallLine(ID_NOLIB, '{' + Q + '}')], [], SERVE_MS);
  try
    var B: TJSONObject:= BundleOf(R, ID_NOLIB);
    try FNoLib:= LibCalls(B); finally B.Free; end;
  finally
    R.Free;
  end;
end;

procedure TDLV169Ctxlib1McpLibraryDefaultTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169Ctxlib1McpLibraryDefaultTest.C1_Control_CliCountsLibraryCalls;
begin
  Assert.IsTrue(FCli.Contains('library_calls') and FCli.Contains('oracle'),
    'CLI control: the fixture binds library calls through the oracle: ' + FCli);
end;

procedure TDLV169Ctxlib1McpLibraryDefaultTest.D1_DefaultBindsServedLibrary;
begin
  Assert.IsTrue(FDefault.EndsWith('|oracle') and not FDefault.StartsWith('0|'), 'default (library served): ' + FDefault);
end;

procedure TDLV169Ctxlib1McpLibraryDefaultTest.O1_NoneOptsOut;
begin
  Assert.AreEqual('', FOptOut, 'library_db=none: no library_calls key');
end;

procedure TDLV169Ctxlib1McpLibraryDefaultTest.N1_NoLibraryServedNoKey;
begin
  Assert.AreEqual('', FNoLib, 'no library served: no library_calls key');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169Ctxlib1McpLibraryDefaultTest);

end.