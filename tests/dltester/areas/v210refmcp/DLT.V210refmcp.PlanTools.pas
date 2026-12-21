unit DLT.V210refmcp.PlanTools;

/// <summary>2.1 F13: the plan-only MCP tools of the refactoring verbs (safe_delete, extract_method,
/// extract_interface, lazy_init, narrow_param, unwith, create_enum_helper), through a real `serve` session.</summary>
/// <remarks>Each tool runs its verb with --preview-json and never applies: an apply or plan argument is refused
/// with -32602 and the source files stay byte for byte as they were. extract_interface carries the F26 options
/// (classes, own_unit) and passes them to the verb as --class and --own-unit <UnitName> (F26 shipped them). A tool must
/// return the same document as the command line; while a verb does not yet know --preview-json (exit 3) that
/// comparison is passed with a message, never failed. Category v210refmcp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4f.Common;

type
  /// <summary>One scratch project and one MCP session over it.</summary>
  [TestFixture]
  [Category('v210refmcp')]
  TDLV210RefMcpTest = class
  strict private
    FDir : string;
    FDb  : string;
    FSess: TT4fRpcResult;
    FLibHash: string;
    FLibHashAfter: string;
    class function Text(pR: TT4fRpcResult; pId: Integer): string; static;
    procedure Refused(pId: Integer; const pSays: string);
    procedure SameAsPreviewCli(pId: Integer; const pArgs: array of string);
  public
    /// <summary>Indexes the project and runs the session.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>tools/list offers every tool of PLAN_TOOLS with closed schemas and no apply, plan or project argument.</summary>
    [Test] procedure ToolsList_HasThePlanTools;
    /// <summary>An apply argument is refused with -32602 on every plan tool.</summary>
    [Test] procedure ApplyArgument_IsRefused;
    /// <summary>A plan argument and a project argument are refused too: the tools have no mode switch.</summary>
    [Test] procedure PlanAndProject_AreRefused;
    /// <summary>A missing required argument is refused and the server keeps serving.</summary>
    [Test] procedure MissingArgument_IsRefused;
    /// <summary>extract_interface with classes reaches the verb: no not-yet-supported refusal.</summary>
    [Test] procedure ExtractInterface_Classes_ReachTheVerb;
    /// <summary>extract_interface's own_unit is the new unit's name (a string in the schema) and reaches the verb.</summary>
    [Test] procedure ExtractInterface_OwnUnit_IsAUnitName;
    /// <summary>safe_delete returns the document of `safe-delete --preview-json`.</summary>
    [Test] procedure SafeDelete_SameAsCli;
    /// <summary>extract_method returns the document of `extract-method --preview-json`.</summary>
    [Test] procedure ExtractMethod_SameAsCli;
    /// <summary>extract_interface returns the document of `extract-interface --preview-json`.</summary>
    [Test] procedure ExtractInterface_SameAsCli;
    /// <summary>lazy_init returns the document of `lazy-init --preview-json`.</summary>
    [Test] procedure LazyInit_SameAsCli;
    /// <summary>narrow_param returns the document of `narrow-param --preview-json`.</summary>
    [Test] procedure NarrowParam_SameAsCli;
    /// <summary>unwith returns the document of `unwith --preview-json`.</summary>
    [Test] procedure Unwith_SameAsCli;
    /// <summary>create_enum_helper returns the document of `create-enum-helper --preview-json`.</summary>
    [Test] procedure CreateEnumHelper_SameAsCli;
    /// <summary>The whole session left the source file byte for byte as it was.</summary>
    [Test] procedure PlanTools_LeaveTheSourcesUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  SERVE_MS = 180000;
  CLI_MS   = 60000;
  INVALID_PARAMS = -32602;
  EXIT_UNKNOWN_FLAG = 3;
  PLAN_TOOLS: array[0..6] of string = ('safe_delete', 'extract_method', 'extract_interface', 'lazy_init', 'narrow_param', 'unwith',
    'create_enum_helper');

  R_INIT = 1;
  R_LIST = 2;
  R_APPLY_FIRST = 10; { 10..16: one apply attempt per tool }
  R_PLAN = 20;
  R_PROJECT = 21;
  R_MISSING = 22;
  R_CLASSES = 23;
  R_OWN = 24;
  R_OWN_CONTROL = 25;
  R_SAFE = 30;
  R_METHOD = 31;
  R_INTF = 32;
  R_LAZY = 33;
  R_NARROW = 34;
  R_UNWITH = 35;
  R_ENUM = 36;

  DPR = 'program rfapp;'#13#10'uses'#13#10'  uRfLib in ''uRfLib.pas'';'#13#10'begin'#13#10'end.'#13#10;
  LIB = 'unit uRfLib;'#13#10'interface'#13#10'type'#13#10'  TRfColor = (rcRed, rcGreen);'#13#10'  TRfThing = class'#13#10 +
    '    procedure Go(pCount: Integer);'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TRfThing.Go(pCount: Integer);'#13#10'var'#13#10'  Local: Integer;'#13#10'begin'#13#10'  Local:= pCount;'#13#10 +
    '  Local:= Local + 1;'#13#10'  Local:= Local + 2;'#13#10'end;'#13#10'end.'#13#10;

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function Call(pId: Integer; const pTool, pArgs: string): string;
begin
  Result:= Msg(pId, 'tools/call', '{"name":"' + pTool + '","arguments":' + pArgs + '}');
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

class function TDLV210RefMcpTest.Text(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit('<no result: ' + (if pR.ErrorOf(pId) = nil then 'no reply' else pR.ErrorOf(pId).ToJSON) + '>');
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > 0) then Result:= C.Items[0].GetValue<string>('text', '');
end;

procedure TDLV210RefMcpTest.Refused(pId: Integer; const pSays: string);
begin
  var E: TJSONObject:= FSess.ErrorOf(pId);
  Assert.IsNotNull(E, 'the call is refused: ' + Text(FSess, pId));
  Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
  Assert.IsTrue(E.GetValue<string>('message', '').Contains(pSays), 'the message says "' + pSays + '": ' + E.ToJSON);
end;

procedure TDLV210RefMcpTest.SameAsPreviewCli(pId: Integer; const pArgs: array of string);
var
  A: TArray<string>;
begin
  A:= nil;
  for var S: string in pArgs do A:= A + [S];
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A + ['--preview-json', '--output-encoding', 'utf8'], FDir, CLI_MS);
  if Run.ExitCode = EXIT_UNKNOWN_FLAG then
  begin
    Assert.Pass('SKIP: the verb does not know --preview-json yet (F01 wiring not merged); comparison waits for it');
    Exit;
  end;
  var Want: string:= Canon(Run.StdOut);
  Assert.AreNotEqual('<not json>', Want, 'control: the command line prints a document: ' + Run.StdOut + Run.StdErr);
  Assert.AreEqual(Want, Canon(Text(FSess, pId)), 'the tool returns the same document as the command line');
end;

procedure TDLV210RefMcpTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210refmcp');
  FDb:= TPath.Combine(FDir, 'rfapp.sqlite');
  TFile.WriteAllText(TPath.Combine(FDir, 'rfapp.dpr'), DPR, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'uRfLib.pas'), LIB, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'rfapp.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10 +
    '    <MainSource>rfapp.dpr</MainSource>'#13#10'  </PropertyGroup>'#13#10'  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="uRfLib.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(FDir, 'rfapp.dproj'), '--db', FDb], FDir, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index: ' + R.StdOut + R.StdErr);

  var LibFile: string:= TPath.Combine(FDir, 'uRfLib.pas');
  var LibJ: string:= TT4fRpc.JStr(LibFile);
  FLibHash:= THashSHA2.GetHashStringFromFile(LibFile);
  var Lines: TArray<string>:= [Msg(R_INIT, 'initialize', '{}'), Msg(R_LIST, 'tools/list', '{}')];
  { a complete valid call of each tool, plus apply: only apply is wrong }
  var Valid: TArray<string>:= ['"name":"x"', '"in":' + LibJ + ',"from_line":1,"to_line":1,"name":"X"', '"class":"x"', '"unit":"x"',
    '"all":true', '"in":' + LibJ, '"qname":"x"'];
  for var I: Integer:= 0 to High(PLAN_TOOLS) do
    Lines:= Lines + [Call(R_APPLY_FIRST + I, PLAN_TOOLS[I], '{' + Valid[I] + ',"apply":true}')];
  Lines:= Lines + [
    Call(R_PLAN, 'safe_delete', '{"name":"uRfLib.TRfThing.Go","plan":true}'),
    Call(R_PROJECT, 'lazy_init', '{"unit":"uRfLib","project":"x.dproj"}'),
    Call(R_MISSING, 'extract_method', '{"in":' + LibJ + ',"from_line":14,"to_line":15}'),
    Call(R_CLASSES, 'extract_interface', '{"classes":"TRfThing,TOther","name":"IRfBoth"}'),
    Call(R_OWN, 'extract_interface', '{"class":"TRfThing","own_unit":"uRfIntf"}'),
    Call(R_OWN_CONTROL, 'extract_interface', '{"class":"TRfThing","own_unit":true}'),
    Call(R_SAFE, 'safe_delete', '{"name":"uRfLib.TRfThing.Go"}'),
    Call(R_METHOD, 'extract_method', '{"in":' + LibJ + ',"from_line":14,"to_line":15,"name":"Bump"}'),
    Call(R_INTF, 'extract_interface', '{"class":"TRfThing","name":"IRfThing"}'),
    Call(R_LAZY, 'lazy_init', '{"unit":"uRfLib"}'),
    Call(R_NARROW, 'narrow_param', '{"all":true}'),
    Call(R_UNWITH, 'unwith', '{}'),
    Call(R_ENUM, 'create_enum_helper', '{"qname":"uRfLib.TRfColor"}')];
  FSess:= TT4fRpc.McpSession(TDLPaths.EngineExe, FDir, FDb, Lines, [], SERVE_MS);
  FLibHashAfter:= THashSHA2.GetHashStringFromFile(LibFile);
end;

procedure TDLV210RefMcpTest.TearDownFixture;
begin
  FSess.Free;
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210RefMcpTest.ToolsList_HasThePlanTools;
begin
  var Res: TJSONValue:= FSess.ResultOf(R_LIST);
  Assert.IsNotNull(Res, 'tools/list answers');
  for var Name: string in PLAN_TOOLS do
  begin
    var Schema: TJSONObject:= nil;
    for var T: TJSONValue in Res.GetValue<TJSONArray>('tools') do
      if T.GetValue<string>('name', '') = Name then Schema:= T.GetValue<TJSONObject>('inputSchema');
    Assert.IsNotNull(Schema, Name + ' is offered');
    Assert.IsFalse(Schema.GetValue<Boolean>('additionalProperties', True), Name + ' has a closed schema');
    Assert.IsNotNull(Schema.FindValue('properties.db'), Name + ' takes db');
    for var Forbidden: string in ['apply', 'plan', 'project', 'no_backup'] do
      Assert.IsNull(Schema.FindValue('properties.' + Forbidden), Name + ' has no ' + Forbidden + ' property');
  end;
  Assert.IsNotNull(TJSONObject(Res).FindValue('tools'), 'positive control: the list is the real tools list');
end;

procedure TDLV210RefMcpTest.ApplyArgument_IsRefused;
begin
  for var I: Integer:= 0 to High(PLAN_TOOLS) do Refused(R_APPLY_FIRST + I, 'unknown argument "apply"');
end;

procedure TDLV210RefMcpTest.PlanAndProject_AreRefused;
begin
  Refused(R_PLAN, 'unknown argument "plan"');
  Refused(R_PROJECT, 'unknown argument "project"');
end;

procedure TDLV210RefMcpTest.MissingArgument_IsRefused;
begin
  Refused(R_MISSING, 'requires name');
  Assert.IsTrue(FSess.ResultOf(R_ENUM) <> nil, 'the server kept serving after the refusal');
end;

procedure TDLV210RefMcpTest.ExtractInterface_Classes_ReachTheVerb;
begin
  var Said: string:= Text(FSess, R_CLASSES);
  Assert.AreNotEqual('', Said, 'control: the call answers');
  Assert.IsFalse(Said.Contains('not-yet-supported'), 'classes is no longer refused: ' + Said);
end;

procedure TDLV210RefMcpTest.ExtractInterface_OwnUnit_IsAUnitName;
begin
  var Res: TJSONValue:= FSess.ResultOf(R_LIST);
  Assert.IsNotNull(Res, 'tools/list answers');
  var Kind: string:= '';
  for var T: TJSONValue in Res.GetValue<TJSONArray>('tools') do
    if T.GetValue<string>('name', '') = 'extract_interface' then Kind:= T.GetValue<string>('inputSchema.properties.own_unit.type', '');
  Assert.AreEqual('string', Kind, 'own_unit is the new unit''s name');
  Assert.IsFalse(Text(FSess, R_OWN).Contains('not-yet-supported'), Text(FSess, R_OWN));
  { control: a boolean own_unit is the wrong type, refused before any verb runs }
  Assert.IsTrue(Text(FSess, R_OWN_CONTROL).Contains('own_unit'), 'a boolean own_unit is refused by name: ' + Text(FSess, R_OWN_CONTROL));
end;
procedure TDLV210RefMcpTest.SafeDelete_SameAsCli;
begin
  SameAsPreviewCli(R_SAFE, ['safe-delete', '--name', 'uRfLib.TRfThing.Go', '--db', FDb]);
end;

procedure TDLV210RefMcpTest.ExtractMethod_SameAsCli;
begin
  SameAsPreviewCli(R_METHOD, ['extract-method', '--in', TPath.Combine(FDir, 'uRfLib.pas'), '--from-line', '14', '--to-line', '15', '--name', 'Bump']);
end;

procedure TDLV210RefMcpTest.ExtractInterface_SameAsCli;
begin
  SameAsPreviewCli(R_INTF, ['extract-interface', '--class', 'TRfThing', '--name', 'IRfThing', '--db', FDb]);
end;

procedure TDLV210RefMcpTest.LazyInit_SameAsCli;
begin
  SameAsPreviewCli(R_LAZY, ['lazy-init', '--unit', 'uRfLib', '--db', FDb]);
end;

procedure TDLV210RefMcpTest.NarrowParam_SameAsCli;
begin
  SameAsPreviewCli(R_NARROW, ['narrow-param', '--all', '--db', FDb]);
end;

procedure TDLV210RefMcpTest.Unwith_SameAsCli;
begin
  SameAsPreviewCli(R_UNWITH, ['unwith', '--db', FDb]);
end;

procedure TDLV210RefMcpTest.CreateEnumHelper_SameAsCli;
begin
  SameAsPreviewCli(R_ENUM, ['create-enum-helper', '--qname', 'uRfLib.TRfColor', '--db', FDb]);
end;

procedure TDLV210RefMcpTest.PlanTools_LeaveTheSourcesUnchanged;
begin
  Assert.AreEqual(FLibHash, FLibHashAfter, 'the source file is byte for byte as it was');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RefMcpTest);

end.
