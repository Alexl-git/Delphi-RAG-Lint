unit DLT.V210crovlverb.Verb;

/// <summary>2.1 F15: the `create-overload` verb through the real engine: --plan, --json, --preview-json, the named
/// refusals with exit 2, --apply through the compile gate on a scratch copy of tests\cyclefix\shop, and the plan-only
/// MCP tool create_overload.</summary>
/// <remarks>The verb fixture is written and indexed once (SetupFixture, `--library-db none`); no plan, preview or
/// refusal run writes a source file (the files are hashed before and after). The RED-first anchor is
/// RefusedAmbiguousCall: Scale(A) beside Scale(A; B = 1) makes the call Scale(5) ambiguous, and the verb must exit 2
/// with the code ambiguous-call instead of printing a plan that would not compile. The apply tests build the Shop
/// project (compile gate, a held build slot) and skip when no compiler is installed. Category v210crovlverb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common,
  DLT.T4f.Common;

type
  /// <summary>The create-overload verb and its tool.</summary>
  [TestFixture]
  [Category('v210crovlverb')]
  TDLV210crovlverbTest = class
  strict private
    FFx: TT4e7Fx;
    FHashBefore: string;
    FSess: TT4fRpcResult;
    function Cli(const pArgs: array of string): TC4Res;
    function CliBoth(const pArgs: array of string): TC4Res;
    function SourceHash: string;
    class function ToolText(pR: TT4fRpcResult; pId: Integer): string; static;
  public
    /// <summary>Writes and indexes the fixture project once and runs one MCP session over it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the session and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--plan prints the plan (the overload keyword, the body call), exits 0, writes nothing.</summary>
    [Test] procedure Plan_PrintsTheEdits;
    /// <summary>--json prints a create-overload/1 document with the edit count and no refusal.</summary>
    [Test] procedure Json_DescribesThePlan;
    /// <summary>--preview-json prints refactor-preview/1: verb, one file with hunks that add the overload, an apply_cmd.</summary>
    [Test] procedure PreviewJson_IsRefactorPreview1;
    /// <summary>RED-first anchor: the ambiguous call refuses with exit 2 and the code ambiguous-call (text, --json and
    /// --preview-json); the control Grow beside it is planned.</summary>
    [Test] procedure RefusedAmbiguousCall_ExitsTwoWithTheCode;
    /// <summary>Another named refusal reaches the user the same way: a published method refuses (published-method).</summary>
    [Test] procedure RefusedPublishedMethod_ExitsTwoWithTheCode;
    /// <summary>Usage errors exit 2 and name the flag: no --signature, --apply without --project (and without
    /// --no-compile-gate), --plan together with --apply.</summary>
    [Test] procedure UsageErrors_ExitTwo;
    /// <summary>A --body-args list splits at top-level commas only: a call with two arguments is one value.</summary>
    [Test] procedure BodyArgs_SplitAtTopLevelCommasOnly;
    /// <summary>Nothing above wrote a source file.</summary>
    [Test] procedure PlanRunsLeaveTheSourcesUnchanged;
    /// <summary>--apply on a scratch copy of tests\cyclefix\shop writes through the compile gate: exit 0, the overload is
    /// in both files, the project builds and the program prints what it printed before.</summary>
    [Test] procedure Apply_ShopCompilesAndOutputIsUnchanged;
    /// <summary>--apply of a refused plan exits 2, names the code and writes nothing.</summary>
    [Test] procedure Apply_RefusedWritesNothing;
    /// <summary>tools/list offers create_overload with a closed schema and no apply, plan or project argument.</summary>
    [Test] procedure Tool_IsListedPlanOnly;
    /// <summary>create_overload returns the document of `create-overload --preview-json`.</summary>
    [Test] procedure Tool_SameAsCli;
    /// <summary>create_overload with the ambiguous request answers a refused refactor-preview/1.</summary>
    [Test] procedure Tool_RefusalIsADocument;
    /// <summary>An apply argument is refused with -32602.</summary>
    [Test] procedure Tool_ApplyArgumentIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e7.CycDcc;

const
  CRLF = #13#10;
  CLI_MS = 120000;
  SERVE_MS = 180000;
  INVALID_PARAMS = -32602;
  TOOL = 'create_overload';
  LIB = 'uCvLib.pas';
  USE = 'uCvUse.pas';
  DB = 'cv.sqlite';
  SHOP_OUT = 'orders taken: 3' + #10 + 'stock checked' + #10 + 'report: 3 orders' + #10;

  R_INIT = 1;
  R_LIST = 2;
  R_PLAN = 3;
  R_REFUSED = 4;
  R_APPLY = 5;

  SRC_DPR =
    'program cv;' + CRLF + CRLF + 'uses' + CRLF +
    '  uCvLib in ''uCvLib.pas'',' + CRLF +
    '  uCvUse in ''uCvUse.pas'';' + CRLF + CRLF + 'begin' + CRLF + 'end.' + CRLF;

  SRC_DPROJ =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + CRLF + '  <PropertyGroup>' + CRLF +
    '    <MainSource>cv.dpr</MainSource>' + CRLF + '  </PropertyGroup>' + CRLF + '  <ItemGroup>' + CRLF +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>' + CRLF +
    '    <DCCReference Include="uCvLib.pas"/>' + CRLF + '    <DCCReference Include="uCvUse.pas"/>' + CRLF +
    '  </ItemGroup>' + CRLF + '</Project>' + CRLF;

  SRC_LIB =
    'unit uCvLib;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF +
    '  TCalc = class' + CRLF +
    '  public' + CRLF +
    '    function Grow(A: Integer; B: Integer): Integer;' + CRLF +
    '    function Scale(A: Integer; B: Integer = 1): Integer;' + CRLF +
    '    function Pair(A: Integer; B: Integer): Integer;' + CRLF +
    '  published' + CRLF +
    '    procedure Pub(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    'function Twice(A: Integer; B: Integer): Integer;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'function Twice(A: Integer; B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A * 2 + B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Grow(A: Integer; B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A + B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Scale(A: Integer; B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A * B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Pair(A: Integer; B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A - B;' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCalc.Pub(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;

  SRC_USE =
    'unit uCvUse;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  uCvLib;' + CRLF + CRLF +
    'procedure UseAll(C: TCalc);' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'procedure UseAll(C: TCalc);' + CRLF + 'begin' + CRLF +
    '  C.Grow(1, 2);' + CRLF +
    '  C.Scale(5);' + CRLF +
    '  C.Pair(1, 2);' + CRLF +
    '  C.Pub(1);' + CRLF +
    '  Twice(1, 2);' + CRLF +
    'end;' + CRLF + CRLF + 'end.' + CRLF;

{ The request lines the tests share. }
function GrowArgs: TArray<string>;
begin
  Result:= ['create-overload', '--name', 'uCvLib.TCalc.Grow', '--signature', 'A: Integer', '--body-args', 'A,1', '--db', DB,
    '--library-db', 'none'];
end;

function ScaleArgs: TArray<string>;
begin
  Result:= ['create-overload', '--name', 'uCvLib.TCalc.Scale', '--signature', 'A: Integer', '--body-args', 'A,1', '--db', DB,
    '--library-db', 'none'];
end;

function PubArgs: TArray<string>;
begin
  Result:= ['create-overload', '--name', 'uCvLib.TCalc.Pub', '--signature', 'const S: string', '--body-args', '0', '--db', DB,
    '--library-db', 'none'];
end;

function Canon(const pJson: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= if V = nil then '<not json>' else V.ToJSON;
  finally
    V.Free;
  end;
end;

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function Call(pId: Integer; const pArgs: string): string;
begin
  Result:= Msg(pId, 'tools/call', '{"name":"' + TOOL + '","arguments":' + pArgs + '}');
end;

class function TDLV210crovlverbTest.ToolText(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit('<no result: ' + (if pR.ErrorOf(pId) = nil then 'no reply' else pR.ErrorOf(pId).ToJSON) + '>');
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > 0) then Result:= C.Items[0].GetValue<string>('text', '');
end;

function TDLV210crovlverbTest.Cli(const pArgs: array of string): TC4Res;
begin
  Result:= FFx.Run(pArgs);
end;

{ stdout and stderr merged: the usage messages are on stderr. }
function TDLV210crovlverbTest.CliBoth(const pArgs: array of string): TC4Res;
begin
  FFx.OutOnly:= False;
  try
    Result:= FFx.Run(pArgs);
  finally
    FFx.OutOnly:= True;
  end;
end;

function TDLV210crovlverbTest.SourceHash: string;
begin
  Result:= THashSHA2.GetHashStringFromFile(FFx.P(LIB)) + THashSHA2.GetHashStringFromFile(FFx.P(USE));
end;

procedure TDLV210crovlverbTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210crovlverb');
  FFx.OutOnly:= True;
  FFx.Put('cv.dpr', SRC_DPR);
  FFx.Put('cv.dproj', SRC_DPROJ);
  FFx.Put(LIB, SRC_LIB);
  FFx.Put(USE, SRC_USE);
  var Ix:= FFx.IndexProj(FFx.P('cv.dproj'), FFx.P(DB), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'FATAL: index of the fixture project: ' + Ix.Out);
  FHashBefore:= SourceHash;
  FSess:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.P(DB), [
    Msg(R_INIT, 'initialize', '{}'), Msg(R_LIST, 'tools/list', '{}'),
    Call(R_PLAN, '{"name":"uCvLib.TCalc.Grow","signature":"A: Integer","body_args":"A,1"}'),
    Call(R_REFUSED, '{"name":"uCvLib.TCalc.Scale","signature":"A: Integer","body_args":"A,1"}'),
    Call(R_APPLY, '{"name":"uCvLib.TCalc.Grow","signature":"A: Integer","body_args":"A,1","apply":true}')], [], SERVE_MS);
end;

procedure TDLV210crovlverbTest.TearDownFixture;
begin
  FSess.Free;
  FreeAndNil(FFx);
end;

procedure TDLV210crovlverbTest.Plan_PrintsTheEdits;
begin
  var R:= Cli(GrowArgs + ['--plan']);
  Assert.AreEqual(0, R.Code, 'plan exits 0: ' + R.Out);
  Assert.Contains(R.Out, 'overload;', 'the declaration gains overload');
  Assert.Contains(R.Out, 'Grow(A, 1)', 'the new body calls the old routine');
end;

procedure TDLV210crovlverbTest.Json_DescribesThePlan;
begin
  var R:= Cli(GrowArgs + ['--plan', '--json']);
  Assert.AreEqual(0, R.Code, 'json plan exits 0: ' + R.Out);
  Assert.IsNotNull(R.J, 'a JSON document: ' + R.Out);
  Assert.AreEqual('create-overload/1', R.J.GetValue<string>('schema', ''));
  Assert.IsTrue(R.J.GetValue<Integer>('edits', 0) >= 2, 'the plan has edits');
  Assert.IsNull(R.J.FindValue('refused'), 'not refused');
end;

procedure TDLV210crovlverbTest.PreviewJson_IsRefactorPreview1;
begin
  var R:= Cli(GrowArgs + ['--preview-json']);
  Assert.AreEqual(0, R.Code, 'preview exits 0: ' + R.Out);
  Assert.IsNotNull(R.J, 'a JSON document: ' + R.Out);
  Assert.AreEqual('refactor-preview/1', R.J.GetValue<string>('schema', ''));
  Assert.AreEqual('create-overload', R.J.GetValue<string>('verb', ''));
  var Files: TJSONArray:= R.J.GetValue<TJSONArray>('files');
  Assert.AreEqual(1, Files.Count, 'one file: the unit that declares and implements Grow');
  Assert.Contains(Files.Items[0].ToJSON, 'overload', 'a hunk adds the overload');
  Assert.Contains(R.J.GetValue<string>('apply_cmd', ''), '--apply', 'the apply command');
end;

procedure TDLV210crovlverbTest.RefusedAmbiguousCall_ExitsTwoWithTheCode;
begin
  var T:= Cli(ScaleArgs + ['--plan']);
  Assert.AreEqual(2, T.Code, 'the plan of an ambiguous call exits 2: ' + T.Out);
  Assert.Contains(T.Out, 'ambiguous-call');
  var J:= Cli(ScaleArgs + ['--plan', '--json']);
  Assert.AreEqual(2, J.Code, 'json exits 2');
  Assert.IsNotNull(J.J, 'a JSON document: ' + J.Out);
  Assert.AreEqual('ambiguous-call', J.J.GetValue<string>('refused.code', ''));
  var P:= Cli(ScaleArgs + ['--preview-json']);
  Assert.AreEqual(2, P.Code, 'preview exits 2');
  Assert.IsNotNull(P.J, 'a JSON document: ' + P.Out);
  Assert.AreEqual('ambiguous-call', P.J.GetValue<string>('refused.code', ''));
  Assert.AreEqual(0, P.J.GetValue<TJSONArray>('files').Count, 'a refused preview has no files');
  Assert.AreEqual(0, Cli(GrowArgs + ['--plan']).Code, 'control: the same shape without the blocker is planned');
end;

procedure TDLV210crovlverbTest.RefusedPublishedMethod_ExitsTwoWithTheCode;
begin
  var R:= Cli(PubArgs + ['--plan']);
  Assert.AreEqual(2, R.Code, 'a published method exits 2: ' + R.Out);
  Assert.Contains(R.Out, 'published-method');
end;

procedure TDLV210crovlverbTest.UsageErrors_ExitTwo;
begin
  var NoSig:= CliBoth(['create-overload', '--name', 'uCvLib.TCalc.Grow', '--plan', '--db', DB, '--library-db', 'none']);
  Assert.AreEqual(2, NoSig.Code, 'no --signature: ' + NoSig.Out);
  Assert.Contains(NoSig.Out, '--signature');
  var NoProj:= CliBoth(GrowArgs + ['--apply']);
  Assert.AreEqual(2, NoProj.Code, 'a gated --apply needs --project: ' + NoProj.Out);
  Assert.Contains(NoProj.Out, '--project');
  var Both:= CliBoth(GrowArgs + ['--plan', '--apply']);
  Assert.AreEqual(2, Both.Code, '--plan with --apply: ' + Both.Out);
  Assert.AreEqual(SourceHash, FHashBefore, 'the usage errors wrote nothing');
end;

procedure TDLV210crovlverbTest.BodyArgs_SplitAtTopLevelCommasOnly;
begin
  { Twice(A, B) -> Twice(A: Integer): the value Abs(1) is a call the index cannot prove, so the plan is refused as an
    unproven-conversion of parameter B -- which shows the text was split into TWO values (a split at every comma would be a
    bad-request: three values for two parameters). A,1 (the other tests) is planned. }
  var R:= Cli(['create-overload', '--name', 'uCvLib.Twice', '--signature', 'A: Integer', '--body-args', 'A,Abs(1)', '--db', DB,
    '--library-db', 'none', '--plan']);
  Assert.AreEqual(2, R.Code, 'refused: ' + R.Out);
  Assert.Contains(R.Out, 'unproven-conversion', 'two values, the second one unproven');
  Assert.IsFalse(R.Out.Contains('bad-request'), 'the comma inside the call did not split the text');
  var Bad:= Cli(['create-overload', '--name', 'uCvLib.Twice', '--signature', 'A: Integer', '--body-args', 'A', '--db', DB,
    '--library-db', 'none', '--plan']);
  Assert.AreEqual(2, Bad.Code, 'one value for two parameters is a refusal: ' + Bad.Out);
  Assert.Contains(Bad.Out, 'bad-request');
end;

procedure TDLV210crovlverbTest.PlanRunsLeaveTheSourcesUnchanged;
begin
  Assert.AreEqual(FHashBefore, SourceHash, 'plan, json, preview and refusal runs wrote no source file');
end;

procedure TDLV210crovlverbTest.Apply_ShopCompilesAndOutputIsUnchanged;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('v210crovlshop');
  try
    var Dir: string:= Fx.P('shop');
    TCycDcc.CopyTree(TDLPaths.Repo('tests\cyclefix\shop'), Dir);
    TDirectory.CreateDirectory(TPath.Combine(Dir, '_D-RAG'));
    Fx.Cwd:= Dir;
    Fx.OutOnly:= True;
    var Ix:= Fx.Run(['index', '--project', 'Shop.dproj', '--db', '_D-RAG\Shop.sqlite', '--library-db', 'none']);
    Assert.AreEqual(0, Ix.Code, 'FATAL: index of the Shop copy: ' + Ix.Out);
    var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-21 F15: the reference IS the held build slot; dropping it releases the slot
    var Ap: TC4Res:= Fx.Run(['create-overload', '--name', 'AppMain.TAppMain.Note', '--signature', 'const pText: string; pTimes: Integer',
      '--body-args', 'pText', '--apply', '--project', 'Shop.dproj', '--platform', 'win64', '--db', '_D-RAG\Shop.sqlite',
      '--library-db', 'none', '--build-in-project']);
    Held:= nil;
    Assert.AreEqual(0, Ap.Code, 'apply through the compile gate: ' + Ap.Out);
    var Text: string:= TFile.ReadAllText(TPath.Combine(Dir, 'AppMain.pas'));
    Assert.Contains(Text, 'overload;', 'the existing declaration gained overload');
    Assert.Contains(Text, 'procedure Note(const pText: string; pTimes: Integer); overload;', 'the new declaration');
    Assert.Contains(Text, 'procedure TAppMain.Note(const pText: string; pTimes: Integer);', 'the new implementation');
    var Exe: string:= TPath.Combine(Dir, 'Win64\Debug\Shop.exe');
    Assert.IsTrue(TFile.Exists(Exe), 'the gate built the project: ' + Exe);
    var Run: TDLProcResult:= TDLProcess.Run(Exe, [], Dir, CLI_MS);
    Assert.AreEqual(StringReplace(SHOP_OUT, #10, #13#10, [rfReplaceAll]), Run.StdOut, 'the program prints what it printed before');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210crovlverbTest.Apply_RefusedWritesNothing;
begin
  var R:= Cli(ScaleArgs + ['--apply', '--project', 'cv.dproj', '--platform', 'win64']);
  Assert.AreEqual(2, R.Code, 'a refused plan exits 2 before any build: ' + R.Out);
  Assert.Contains(R.Out, 'ambiguous-call');
  Assert.AreEqual(SourceHash, FHashBefore, 'nothing written');
end;

procedure TDLV210crovlverbTest.Tool_IsListedPlanOnly;
begin
  var Res: TJSONValue:= FSess.ResultOf(R_LIST);
  Assert.IsNotNull(Res, 'tools/list answers');
  var Tools: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('tools');
  var Found: TJSONObject:= nil;
  for var T: TJSONValue in Tools do
    if T.GetValue<string>('name', '') = TOOL then Found:= TJSONObject(T);
  Assert.IsNotNull(Found, TOOL + ' is listed');
  var Schema: TJSONObject:= Found.GetValue<TJSONObject>('inputSchema');
  Assert.IsFalse(Schema.GetValue<TJSONBool>('additionalProperties').AsBoolean, 'closed schema');
  var Props: TJSONObject:= Schema.GetValue<TJSONObject>('properties');
  for var N: string in ['name', 'signature', 'body_args'] do
    Assert.IsNotNull(Props.FindValue(N), 'argument ' + N);
  for var N: string in ['apply', 'plan', 'project'] do
    Assert.IsNull(Props.FindValue(N), 'no argument ' + N);
  Assert.Contains(Found.GetValue<string>('description', ''), 'PLAN ONLY');
end;

procedure TDLV210crovlverbTest.Tool_SameAsCli;
begin
  { the arguments the tool passes: the served db by full path, the output encoding; --preview-json right after them }
  var R:= Cli(['create-overload', '--name', 'uCvLib.TCalc.Grow', '--signature', 'A: Integer', '--body-args', 'A,1', '--db', FFx.P(DB),
    '--preview-json', '--output-encoding', 'utf8']);
  Assert.AreNotEqual('<not json>', Canon(R.Out), 'control: the command line prints a document: ' + R.Out);
  Assert.AreEqual(Canon(R.Out), Canon(ToolText(FSess, R_PLAN)), 'the tool returns the document of the command line');
end;

procedure TDLV210crovlverbTest.Tool_RefusalIsADocument;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(ToolText(FSess, R_REFUSED));
  try
    Assert.IsNotNull(Doc, 'a document: ' + ToolText(FSess, R_REFUSED));
    Assert.AreEqual('ambiguous-call', Doc.GetValue<string>('refused.code', ''));
  finally
    Doc.Free;
  end;
end;

procedure TDLV210crovlverbTest.Tool_ApplyArgumentIsRefused;
begin
  var E: TJSONObject:= FSess.ErrorOf(R_APPLY);
  Assert.IsNotNull(E, 'the call is refused: ' + ToolText(FSess, R_APPLY));
  Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210crovlverbTest);

end.
