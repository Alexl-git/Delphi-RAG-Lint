unit DLT.V210xsupverb.Verb;

/// <summary>The `extract-superclass` verb through the real engine exe: --plan, --preview-json, a refusal with a named
/// code and exit 2 (and its positive control), the outside-roots refusal, a gated --apply that builds, --no-compile-gate,
/// the usage errors, a stale file, and the plan-only MCP tool extract_superclass.</summary>
/// <remarks>The fixture project (fixtures\xv: proj\ plus ext\, a unit OUTSIDE the project's own roots) is copied per
/// scenario into a scratch folder and indexed with `--library-db none`. The gated apply needs rsvars.bat and skips
/// without it. Category v210xsupverb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4f.Common;

type
  /// <summary>extract-superclass verb: plan, preview, refusals, apply, MCP.</summary>
  [TestFixture]
  [Category('v210xsupverb')]
  TDLV210xsupverbTest = class
  strict private
    FDir: string;
    FSess: TT4fRpcResult;
    FCliPreview: string;
    FCliRaw: string;
    function Copy(const pName: string): string;
    function Cli(const pName: string; const pArgs: array of string; out pOut: string): Integer;
    function PlanArgs(const pName, pClass, pBase, pMembers: string; const pMode: array of string): TArray<string>;
  public
    /// <summary>Copies and indexes the main scenario (read only) and runs one MCP session over it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--plan prints the plan, exits 0 and writes nothing.</summary>
    [Test] procedure Plan_PrintsAndWritesNothing;
    /// <summary>--preview-json prints one refactor-preview/1 document with hunks and an --apply command, writes nothing.</summary>
    [Test] procedure PreviewJson_IsADocument;
    /// <summary>RED-first anchor. A pulled method reading a member that stays refuses with exit 2 and the code, in --plan,
    /// --preview-json and --apply (nothing written). Control: pulling the field too is planned.</summary>
    [Test] procedure Refusal_ReadsStayingMember_Exit2;
    /// <summary>A class in a file outside the project's own roots refuses with outside-roots when --project is given
    /// (plan, preview and apply); the same request without --project is planned.</summary>
    [Test] procedure OutsideRoots_IsRefused;
    /// <summary>--apply --project writes through the compile gate: exit 0, TBase in front, the class inherits from it,
    /// a gate backup (.BCK<n>) beside the file.</summary>
    [Test] procedure Apply_ThroughTheGate_Builds;
    /// <summary>--apply --no-compile-gate writes the plan without --project.</summary>
    [Test] procedure Apply_NoCompileGate_Writes;
    /// <summary>No mode, two modes, --apply without --project, and a missing --members exit 2 and write nothing.</summary>
    [Test] procedure UsageErrors_Exit2;
    /// <summary>The class's file changed after the index: refused with stale-file, exit 2; the unedited twin is planned.</summary>
    [Test] procedure StaleFile_IsRefused;
    /// <summary>The MCP tool is listed with a closed schema, takes class, name and members, and answers the same
    /// document as the command line.</summary>
    [Test] procedure McpTool_PlanOnly_SameAsCli;
    /// <summary>The MCP tool refuses apply, project and a missing argument.</summary>
    [Test] procedure McpTool_RefusesWriteAndMissing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  DLT.Compiler,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  SERVE_MS = 180000;
  CLI_MS = 60000;
  APPLY_MS = 600000;
  INVALID_PARAMS = -32602;
  EXIT_REFUSED = 2;
  RSVARS = STUDIO_RSVARS;
  UNIT_GOLD = 'XvUnit.TGold';
  GOLD_MEMBERS = 'FCount,Calc,Count';
  R_INIT = 1;
  R_LIST = 2;
  R_PLAN = 3;
  R_APPLY = 4;
  R_PROJECT = 5;
  R_MISSING = 6;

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
    if V is TJSONObject then TJSONObject(V).RemovePair('apply_cmd').Free; { the command line differs by argument order }
    Result:= if V = nil then '<not json>' else V.ToJSON;
  finally
    V.Free;
  end;
end;

function ToolText(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit('<no result>');
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > 0) then Result:= C.Items[0].GetValue<string>('text', '');
end;

{ Copies the fixture to <FDir>\<pName> and indexes it. }
function TDLV210xsupverbTest.Copy(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, pName);
  TDirectory.Copy(TDLPaths.Repo('tests\dltester\areas\v210xsupverb\fixtures\xv'), Result);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Result, 'proj\XvProj.dproj'),
    '--db', TPath.Combine(Result, 'xv.sqlite'), '--library-db', 'none'], Result, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index of ' + pName + ': ' + R.StdOut + R.StdErr);
end;

function TDLV210xsupverbTest.PlanArgs(const pName, pClass, pBase, pMembers: string; const pMode: array of string): TArray<string>;
begin
  Result:= ['extract-superclass', '--class', pClass, '--name', pBase, '--db', TPath.Combine(TPath.Combine(FDir, pName), 'xv.sqlite'), '--output-encoding', 'utf8'];
  if pMembers <> '' then Result:= Result + ['--members', pMembers];
  for var M: string in pMode do Result:= Result + [M];
end;

function TDLV210xsupverbTest.Cli(const pName: string; const pArgs: array of string; out pOut: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, TPath.Combine(FDir, pName), APPLY_MS);
  pOut:= R.StdOut + R.StdErr;
  Result:= R.ExitCode;
end;

procedure TDLV210xsupverbTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210xsupverb');
  Copy('main');
  var Db: string:= TPath.Combine(FDir, 'main\xv.sqlite');
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, PlanArgs('main', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--preview-json']),
    TPath.Combine(FDir, 'main'), CLI_MS);
  FCliRaw:= Run.StdOut;
  FCliPreview:= Canon(Run.StdOut);
  var Lines: TArray<string>:= [Msg(R_INIT, 'initialize', '{}'), Msg(R_LIST, 'tools/list', '{}'),
    Call(R_PLAN, 'extract_superclass', '{"class":"' + UNIT_GOLD + '","name":"TGoldBase","members":"' + GOLD_MEMBERS + '"}'),
    Call(R_APPLY, 'extract_superclass', '{"class":"x","name":"TB","members":"a","apply":true}'),
    Call(R_PROJECT, 'extract_superclass', '{"class":"x","name":"TB","members":"a","project":"x.dproj"}'),
    Call(R_MISSING, 'extract_superclass', '{"class":"x","name":"TB"}')];
  FSess:= TT4fRpc.McpSession(TDLPaths.EngineExe, TPath.Combine(FDir, 'main'), Db, Lines, [], SERVE_MS);
end;

procedure TDLV210xsupverbTest.TearDownFixture;
begin
  FreeAndNil(FSess);
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210xsupverbTest.Plan_PrintsAndWritesNothing;
begin
  var Src: string:= TPath.Combine(FDir, 'main\proj\XvUnit.pas');
  var Before: string:= THashSHA2.GetHashStringFromFile(Src);
  var Output: string;
  Assert.AreEqual(0, Cli('main', PlanArgs('main', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--plan']), Output), Output);
  Assert.Contains(Output, 'extract-superclass XvUnit.TGold -> TGoldBase', 'the plan names the class and the base');
  Assert.Contains(Output, 'pulled: FCount, Calc, Count');
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(Src), 'nothing written');
end;

procedure TDLV210xsupverbTest.PreviewJson_IsADocument;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(FCliRaw);
  try
    Assert.IsNotNull(Doc, 'a document: ' + FCliRaw);
    Assert.AreEqual('refactor-preview/1', Doc.GetValue<string>('schema', ''));
    Assert.AreEqual('extract-superclass', Doc.GetValue<string>('verb', ''));
    Assert.AreEqual(1, Doc.GetValue<TJSONArray>('files').Count, 'one file');
    Assert.IsTrue(Doc.GetValue<TJSONArray>('files').Items[0].GetValue<TJSONArray>('hunks').Count > 0, 'with hunks');
    Assert.IsTrue(Doc.GetValue<string>('apply_cmd', '').Contains('--apply'), 'and the apply command');
    Assert.IsTrue(Doc.GetValue<string>('apply_cmd', '').Contains('extract-superclass'), 'of this verb');
  finally
    Doc.Free;
  end;
end;

procedure TDLV210xsupverbTest.Refusal_ReadsStayingMember_Exit2;
begin
  var Src: string:= TPath.Combine(FDir, 'main\proj\XvUnit.pas');
  var Before: string:= THashSHA2.GetHashStringFromFile(Src);
  var Output: string;
  Assert.AreEqual(EXIT_REFUSED, Cli('main', PlanArgs('main', 'XvUnit.TReader', 'TRdBase', 'Peek', ['--plan']), Output), Output);
  Assert.Contains(Output, 'reads-staying-member', 'plan names the code');
  Assert.AreEqual(EXIT_REFUSED, Cli('main', PlanArgs('main', 'XvUnit.TReader', 'TRdBase', 'Peek', ['--preview-json']), Output), Output);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Output);
  try
    Assert.IsNotNull(Doc, Output);
    Assert.AreEqual('reads-staying-member', Doc.GetValue<string>('refused.code', ''), 'preview names the code');
  finally
    Doc.Free;
  end;
  Assert.AreEqual(EXIT_REFUSED, Cli('main', PlanArgs('main', 'XvUnit.TReader', 'TRdBase', 'Peek',
    ['--apply', '--project', TPath.Combine(FDir, 'main\proj\XvProj.dproj')]), Output), Output);
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(Src), 'a refused apply writes nothing');
  { control: with the field it reads the plan is made }
  Assert.AreEqual(0, Cli('main', PlanArgs('main', 'XvUnit.TReader', 'TRdBase', 'Peek,FStay', ['--plan']), Output), 'control: ' + Output);
end;

procedure TDLV210xsupverbTest.OutsideRoots_IsRefused;
begin
  var Ext: string:= TPath.Combine(FDir, 'main\ext\XvOut.pas');
  var Before: string:= THashSHA2.GetHashStringFromFile(Ext);
  var Proj: string:= TPath.Combine(FDir, 'main\proj\XvProj.dproj');
  var Output: string;
  Assert.AreEqual(EXIT_REFUSED, Cli('main', PlanArgs('main', 'XvOut.TOutGold', 'TOutBase2', 'FOutCount', ['--plan', '--project', Proj]), Output), Output);
  Assert.Contains(Output, 'outside-roots');
  Assert.AreEqual(EXIT_REFUSED, Cli('main', PlanArgs('main', 'XvOut.TOutGold', 'TOutBase2', 'FOutCount', ['--preview-json', '--project', Proj]), Output), Output);
  Assert.Contains(Output, 'outside-roots');
  Assert.AreEqual(EXIT_REFUSED, Cli('main', PlanArgs('main', 'XvOut.TOutGold', 'TOutBase2', 'FOutCount', ['--apply', '--project', Proj]), Output), Output);
  Assert.Contains(Output, 'outside-roots');
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(Ext), 'nothing written outside the roots');
  Assert.AreEqual(0, Cli('main', PlanArgs('main', 'XvOut.TOutGold', 'TOutBase2', 'FOutCount', ['--plan']), Output), 'control: no --project, planned: ' + Output);
  Assert.AreEqual(0, Cli('main', PlanArgs('main', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--plan', '--project', Proj]), Output), 'control: a unit of the project: ' + Output);
end;

procedure TDLV210xsupverbTest.Apply_ThroughTheGate_Builds;
begin
  if not TFile.Exists(RSVARS) then
  begin
    Assert.Pass('SKIP the apply half: no rsvars.bat');
    Exit;
  end;
  Copy('gate');
  var Src: string:= TPath.Combine(FDir, 'gate\proj\XvUnit.pas');
  var Output: string;
  Assert.AreEqual(0, Cli('gate', PlanArgs('gate', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS,
    ['--apply', '--project', TPath.Combine(FDir, 'gate\proj\XvProj.dproj')]), Output), Output);
  Assert.Contains(Output, 'applied', 'it says it applied');
  var Text: string:= TFile.ReadAllText(Src, TEncoding.ASCII);
  Assert.Contains(Text, 'TGoldBase = class(TAnc)', 'the base is declared');
  Assert.Contains(Text, 'TGold = class(TGoldBase)', 'the class inherits from it');
  Assert.IsTrue(Length(TDirectory.GetFiles(TPath.GetDirectoryName(Src), '*.BCK*')) > 0, 'the gate left a backup of the file (.BCK<n>)');
end;

procedure TDLV210xsupverbTest.Apply_NoCompileGate_Writes;
begin
  Copy('nogate');
  var Src: string:= TPath.Combine(FDir, 'nogate\proj\XvUnit.pas');
  var Output: string;
  Assert.AreEqual(0, Cli('nogate', PlanArgs('nogate', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--apply', '--no-compile-gate', '--no-backup']), Output), Output);
  Assert.Contains(TFile.ReadAllText(Src, TEncoding.ASCII), 'TGold = class(TGoldBase)');
  Assert.IsFalse(TFile.Exists(Src + '.bak'), '--no-backup writes no .bak');
end;

procedure TDLV210xsupverbTest.UsageErrors_Exit2;
begin
  var Src: string:= TPath.Combine(FDir, 'main\proj\XvUnit.pas');
  var Before: string:= THashSHA2.GetHashStringFromFile(Src);
  var Output: string;
  Assert.AreEqual(2, Cli('main', PlanArgs('main', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, []), Output), 'no mode: ' + Output);
  Assert.AreEqual(2, Cli('main', PlanArgs('main', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--plan', '--apply']), Output), 'two modes: ' + Output);
  Assert.AreEqual(2, Cli('main', PlanArgs('main', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--apply']), Output), '--apply without --project: ' + Output);
  Assert.AreEqual(2, Cli('main', PlanArgs('main', UNIT_GOLD, 'TGoldBase', '', ['--plan']), Output), 'no members: ' + Output);
  { ParamStr drops an empty value, so --db becomes the members and the file a word without a flag: refused since 2.16 }
  Assert.AreEqual(3, Cli('main', ['extract-superclass', '--class', UNIT_GOLD, '--name', 'TGoldBase', '--members', '', '--db', 'xv.sqlite', '--plan'], Output), 'empty members: ' + Output);
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(Src), 'nothing written');
end;

procedure TDLV210xsupverbTest.StaleFile_IsRefused;
begin
  Copy('stale');
  var Src: string:= TPath.Combine(FDir, 'stale\proj\XvUnit.pas');
  var Output: string;
  Assert.AreEqual(0, Cli('stale', PlanArgs('stale', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--plan']), Output), 'control, before the edit: ' + Output);
  TFile.WriteAllText(Src, TFile.ReadAllText(Src, TEncoding.ASCII) + '{ edited after the index }'#13#10, TEncoding.ASCII);
  Assert.AreEqual(EXIT_REFUSED, Cli('stale', PlanArgs('stale', UNIT_GOLD, 'TGoldBase', GOLD_MEMBERS, ['--plan']), Output), Output);
  Assert.Contains(Output, 'stale-file');
end;

procedure TDLV210xsupverbTest.McpTool_PlanOnly_SameAsCli;
begin
  var Res: TJSONValue:= FSess.ResultOf(R_LIST);
  Assert.IsNotNull(Res, 'tools/list answers');
  var Schema: TJSONObject:= nil;
  for var T: TJSONValue in Res.GetValue<TJSONArray>('tools') do
    if T.GetValue<string>('name', '') = 'extract_superclass' then Schema:= T.GetValue<TJSONObject>('inputSchema');
  Assert.IsNotNull(Schema, 'extract_superclass is offered');
  Assert.IsFalse(Schema.GetValue<Boolean>('additionalProperties', True), 'closed schema');
  for var P: string in ['class', 'name', 'members', 'db'] do Assert.IsNotNull(Schema.FindValue('properties.' + P), 'takes ' + P);
  for var Forbidden: string in ['apply', 'plan', 'project', 'no_backup'] do
    Assert.IsNull(Schema.FindValue('properties.' + Forbidden), 'no ' + Forbidden + ' property');
  Assert.AreNotEqual('<not json>', FCliPreview, 'control: the command line prints a document');
  Assert.AreEqual(FCliPreview, Canon(ToolText(FSess, R_PLAN)), 'the tool answers the same document as --preview-json (apply_cmd aside)');
end;

procedure TDLV210xsupverbTest.McpTool_RefusesWriteAndMissing;
begin
  for var Pair: TArray<string> in [[IntToStr(R_APPLY), 'unknown argument "apply"'], [IntToStr(R_PROJECT), 'unknown argument "project"'],
    [IntToStr(R_MISSING), 'requires members']] do
  begin
    var E: TJSONObject:= FSess.ErrorOf(StrToInt(Pair[0]));
    Assert.IsNotNull(E, 'refused: ' + Pair[1]);
    Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
    Assert.Contains(E.GetValue<string>('message', ''), Pair[1]);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210xsupverbTest);

end.
