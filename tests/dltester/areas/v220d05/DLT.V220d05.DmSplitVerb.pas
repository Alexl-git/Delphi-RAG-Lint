unit DLT.V220d05.DmSplitVerb;

/// <summary>`datamodule split --plan` as a spawned engine (exe mode): the D04 fixture project tests\fixtures\v220\DMSPLIT
/// indexed once; the verb's text equals the D04 golden plans, its JSON is read back, its exit codes and usage errors are
/// checked, and the plan-only MCP tool datamodule_split_plan answers the same document as the command line.</summary>
/// <remarks>Exit codes under test: 0 plan written and Ok; 1 plan written but refused (or no such module); 2 usage;
/// 3 unknown flag. Every refusal and error assertion has a positive control (the same command without the cause).
/// Category v220d05.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DLT.Process;

type
  /// <summary>The split --plan verb and the datamodule_split_plan tool.</summary>
  [TestFixture]
  [Category('v220d05')]
  TDLV220d05DmSplitVerbTest = class
  strict private
    FFx: TT4e7Fx;
    function Split(const pArgs: array of string): TDLProcResult;
    class function Golden(const pName: string): string;
  public
    /// <summary>Copies the fixture project and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>DmFat with the default threshold: exit 0, stdout equals the 0.50 golden plan; --threshold 0.5 gives the same
    /// bytes; control: 0.9 gives another plan (3 parts).</summary>
    [Test] procedure TextEqualsTheGoldenPlan;
    /// <summary>A refused plan is still written: DmShared (shared-handler) and DmFat at 0.9 exit 1 and equal their goldens;
    /// DmFat at 0.0 is the single-part refusal.</summary>
    [Test] procedure RefusedPlansExitOneAndAreWritten;
    /// <summary>The module may be given as --name <M> or as the positional word; both give the same bytes.</summary>
    [Test] procedure NameFlagEqualsPositional;
    /// <summary>--json: the raw document is saved beside the fixture; module, threshold, ok, core, parts, refusals have the
    /// documented shape; control: DmFat has no refusals, DmShared has one.</summary>
    [Test] procedure JsonHasTheDocumentedShape;
    /// <summary>JSON refusal fields: code, subject, line, detail (cross-part-code at DmFat 0.9 names qryOrderAfterOpen, line 47).</summary>
    [Test] procedure JsonRefusalNamesTheSubjectAndLine;
    /// <summary>A form is a refusal (not-a-datamodule, exit 1), not an error; control: DmFat is a module.</summary>
    [Test] procedure FormIsRefusedNotFailed;
    /// <summary>No --plan, no module, no index, a bad threshold: exit 2 with the reason on stderr and nothing on stdout.
    /// Control: the same command with the cause removed exits 0.</summary>
    [Test] procedure UsageErrorsExitTwo;
    /// <summary>A module the index does not hold exits 1 with a message naming it; an unknown flag exits 3.</summary>
    [Test] procedure UnknownModuleAndUnknownFlag;
    /// <summary>Two runs give the same bytes (text and JSON).</summary>
    [Test] procedure OutputIsDeterministic;
    /// <summary>datamodule_split_plan is offered by tools/list with a closed schema requiring name, takes no apply argument,
    /// and returns the document of `datamodule split --plan --json` for the same module and threshold; a refused plan is
    /// still an answer; a missing name is -32602; control: find_unit is still offered.</summary>
    [Test] procedure McpPlanToolAnswersLikeTheCli;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T4f.Common;

const
  FIXTURE = 'tests\fixtures\v220\DMSPLIT';
  GOLDEN_DIR = 'tests\fixtures\v220\DMSPLIT-golden';
  RUN_MS = 120000;
  EXIT_OK = 0;
  EXIT_REFUSED = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  { the line of qryOrderAfterOpen in uDmFat.pas }
  HANDLER_LINE = 47;
  PARTS_AT_HIGH = 3;
  INVALID_PARAMS = -32602;
  ID_INIT = 1;
  ID_LIST = 2;
  ID_PLAN = 3;
  ID_PLAN_REFUSED = 4;
  ID_PLAN_NO_NAME = 5;

procedure TDLV220d05DmSplitVerbTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220d05');
  FFx.CopyFixture(FIXTURE);
  var R: TC4Res:= FFx.IndexProj(FFx.P('App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV220d05DmSplitVerbTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV220d05DmSplitVerbTest.Split(const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['datamodule', 'split'];
  for var S: string in pArgs do A:= A + [S];
  Result:= TDLProcess.Run(TDLPaths.EngineExe, A + ['--db', FFx.Db, '--output-encoding', 'utf8'], FFx.Work, RUN_MS);
end;

class function TDLV220d05DmSplitVerbTest.Golden(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(GOLDEN_DIR), pName + '.txt'), TEncoding.ASCII);
  Result:= Result.Replace(#13#10, #10);
end;

{ stdout with CRLF folded to LF, as the goldens are stored }
function Lf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

procedure TDLV220d05DmSplitVerbTest.TextEqualsTheGoldenPlan;
begin
  var R: TDLProcResult:= Split(['DmFat', '--plan']);
  Assert.AreEqual(EXIT_OK, R.ExitCode, 'exit: ' + R.StdErr);
  Assert.AreEqual<string>(Golden('DmFat-0.50'), Lf(R.StdOut), 'default threshold = the 0.50 golden');
  var R2: TDLProcResult:= Split(['DmFat', '--plan', '--threshold', '0.5']);
  Assert.AreEqual<string>(Lf(R.StdOut), Lf(R2.StdOut), '--threshold 0.5 = the default');
  var R3: TDLProcResult:= Split(['DmFat', '--plan', '--threshold', '0.9']);
  Assert.IsTrue(Lf(R3.StdOut).Contains('part 3 DmFatPart3'), 'control: 0.9 gives a third part: ' + R3.StdOut);
  Assert.IsFalse(Lf(R.StdOut).Contains('part 3'), 'control: 0.5 has no third part');
end;

procedure TDLV220d05DmSplitVerbTest.RefusedPlansExitOneAndAreWritten;
begin
  var R: TDLProcResult:= Split(['DmShared', '--plan']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, 'DmShared exit: ' + R.StdErr);
  Assert.AreEqual<string>(Golden('DmShared-0.50'), Lf(R.StdOut), 'DmShared golden');
  var H: TDLProcResult:= Split(['DmFat', '--plan', '--threshold', '0.9']);
  Assert.AreEqual(EXIT_REFUSED, H.ExitCode, 'DmFat 0.9 exit');
  Assert.AreEqual<string>(Golden('DmFat-0.90'), Lf(H.StdOut), 'DmFat 0.9 golden');
  var Z: TDLProcResult:= Split(['DmFat', '--plan', '--threshold', '0.0']);
  Assert.AreEqual(EXIT_REFUSED, Z.ExitCode, 'DmFat 0.0 exit');
  Assert.AreEqual<string>(Golden('DmFat-0.00'), Lf(Z.StdOut), 'DmFat 0.0 golden (single-part)');
  var C: TDLProcResult:= Split(['DmFat', '--plan']);
  Assert.AreEqual(EXIT_OK, C.ExitCode, 'control: the clean plan exits 0');
end;

procedure TDLV220d05DmSplitVerbTest.NameFlagEqualsPositional;
begin
  var A: TDLProcResult:= Split(['--name', 'DmFat', '--plan']);
  var B: TDLProcResult:= Split(['DmFat', '--plan']);
  Assert.AreEqual(EXIT_OK, A.ExitCode, 'exit: ' + A.StdErr);
  Assert.AreEqual<string>(Lf(B.StdOut), Lf(A.StdOut), '--name <M> = positional');
  Assert.IsTrue(Lf(A.StdOut).StartsWith('datamodule split plan: DmFat'), 'control: it is a plan: ' + A.StdOut);
end;

procedure TDLV220d05DmSplitVerbTest.JsonHasTheDocumentedShape;
begin
  var R: TDLProcResult:= Split(['DmFat', '--plan', '--json']);
  TFile.WriteAllText(FFx.P('DmFat.plan.json'), R.StdOut, TEncoding.UTF8); { the raw bytes, to read once }
  Assert.AreEqual(EXIT_OK, R.ExitCode, 'exit: ' + R.StdErr);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  Assert.IsNotNull(V, 'one JSON document: ' + R.StdOut);
  try
    Assert.AreEqual<string>('DmFat', V.GetValue<string>('module'), 'module');
    Assert.AreEqual<string>('TDmFat', V.GetValue<string>('class'), 'class');
    Assert.IsTrue(V.GetValue<string>('unit').EndsWith('uDmFat.pas'), 'unit: ' + V.GetValue<string>('unit'));
    Assert.AreEqual(0.5, V.GetValue<Double>('threshold'), 1E-9, 'threshold');
    Assert.IsTrue(V.GetValue<Boolean>('ok'), 'ok');
    Assert.AreEqual<string>('["conMain","qryLog","trnMain","updShared"]', V.GetValue<TJSONArray>('core').ToJSON, 'core');
    Assert.AreEqual<string>('["LogIt"]', V.GetValue<TJSONArray>('core_code').ToJSON, 'core_code');
    Assert.AreEqual(0, V.GetValue<TJSONArray>('refusals').Count, 'refusals (control: none)');
    var Parts: TJSONArray:= V.GetValue<TJSONArray>('parts');
    Assert.AreEqual(2, Parts.Count, 'parts');
    var P1: TJSONObject:= Parts.Items[0] as TJSONObject;
    Assert.AreEqual(1, P1.GetValue<Integer>('index'), 'part 1 index');
    Assert.AreEqual<string>('DmFatPart1', P1.GetValue<string>('name'), 'part 1 name');
    Assert.AreEqual<string>('["dsCust","qryCountry","qryCust","qryCustCOUNTRY","qryCustNAME","qryCustOrders"]',
      P1.GetValue<TJSONArray>('components').ToJSON, 'part 1 components');
    Assert.AreEqual<string>('["UFRMCUST","UFRMREPORT"]', P1.GetValue<TJSONArray>('consumers').ToJSON, 'part 1 consumers');
    Assert.AreEqual<string>('["qryCustBeforePost"]', P1.GetValue<TJSONArray>('handlers').ToJSON, 'part 1 handlers');
    Assert.AreEqual<string>('["OpenCustomer"]', P1.GetValue<TJSONArray>('routines').ToJSON, 'part 1 routines');
  finally
    V.Free;
  end;
  var S: TDLProcResult:= Split(['DmShared', '--plan', '--json']);
  var VS: TJSONValue:= TJSONObject.ParseJSONValue(S.StdOut);
  Assert.IsNotNull(VS, 'DmShared document: ' + S.StdOut);
  try
    Assert.IsFalse(VS.GetValue<Boolean>('ok'), 'DmShared is not ok');
    Assert.AreEqual(1, VS.GetValue<TJSONArray>('refusals').Count, 'DmShared refusals');
  finally
    VS.Free;
  end;
end;

procedure TDLV220d05DmSplitVerbTest.JsonRefusalNamesTheSubjectAndLine;
begin
  var R: TDLProcResult:= Split(['DmFat', '--plan', '--threshold', '0.9', '--json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, 'exit');
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  Assert.IsNotNull(V, 'document: ' + R.StdOut);
  try
    Assert.IsFalse(V.GetValue<Boolean>('ok'), 'not ok');
    Assert.AreEqual(PARTS_AT_HIGH, V.GetValue<TJSONArray>('parts').Count, 'the parts are still listed');
    var F: TJSONObject:= V.GetValue<TJSONArray>('refusals').Items[0] as TJSONObject;
    Assert.AreEqual<string>('cross-part-code', F.GetValue<string>('code'), 'code');
    Assert.AreEqual<string>('qryOrderAfterOpen', F.GetValue<string>('subject'), 'subject');
    Assert.AreEqual(HANDLER_LINE, F.GetValue<Integer>('line'), 'line');
    Assert.IsTrue(F.GetValue<string>('detail').Contains('qryOrderItems'), 'detail: ' + F.GetValue<string>('detail'));
  finally
    V.Free;
  end;
end;

procedure TDLV220d05DmSplitVerbTest.FormIsRefusedNotFailed;
begin
  var R: TDLProcResult:= Split(['FrmCust', '--plan', '--json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, 'exit: ' + R.StdErr);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  Assert.IsNotNull(V, 'document: ' + R.StdOut);
  try
    Assert.AreEqual<string>('not-a-datamodule', (V.GetValue<TJSONArray>('refusals').Items[0] as TJSONObject).GetValue<string>('code'));
  finally
    V.Free;
  end;
  Assert.AreEqual(EXIT_OK, Split(['DmFat', '--plan']).ExitCode, 'control: a data module is planned');
end;

procedure TDLV220d05DmSplitVerbTest.UsageErrorsExitTwo;

  procedure Refused(const pArgs: array of string; const pSays: string);
  begin
    var R: TDLProcResult:= Split(pArgs);
    Assert.AreEqual(EXIT_USAGE, R.ExitCode, string.Join(' ', pArgs) + ': ' + R.StdErr);
    Assert.IsTrue(R.StdErr.Contains(pSays), string.Join(' ', pArgs) + ' says "' + pSays + '": ' + R.StdErr);
    Assert.AreEqual<string>('', Trim(R.StdOut), 'nothing on stdout');
  end;

begin
  Refused(['DmFat'], '--plan');
  Refused(['--plan'], 'module');
  Refused(['DmFat', '--plan', '--threshold', 'abc'], 'threshold');
  Refused(['DmFat', '--plan', '--threshold', '1.5'], 'threshold');
  Refused(['DmFat', '--plan', '--threshold', '-0.1'], 'threshold');
  Refused(['DmFat', '--plan', '--threshold'], 'threshold');
  var NoDb: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['datamodule', 'split', 'DmFat', '--plan'], FFx.Work, RUN_MS);
  Assert.AreEqual(EXIT_USAGE, NoDb.ExitCode, 'no --db / --project: ' + NoDb.StdErr);
  Assert.AreNotEqual(EXIT_USAGE, Split(['DmFat', '--plan', '--threshold', '1']).ExitCode, 'control: 1 is a valid threshold (a plan, not a usage error)');
  Assert.AreEqual(EXIT_REFUSED, Split(['DmFat', '--plan', '--threshold', '0.9']).ExitCode,
    'control: 0.9 is valid (its plan is refused, exit 1, not a usage error)');
end;

procedure TDLV220d05DmSplitVerbTest.UnknownModuleAndUnknownFlag;
begin
  var R: TDLProcResult:= Split(['DmNoSuch', '--plan']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, 'exit: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains('DmNoSuch'), 'names the module: ' + R.StdErr);
  var F: TDLProcResult:= Split(['DmFat', '--plan', '--rebuild-everything']);
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, F.ExitCode, 'an unknown flag exits 3 (--apply is a flag since D09): ' + F.StdErr);
  Assert.AreEqual(EXIT_OK, Split(['DmFat', '--plan']).ExitCode, 'control: without it the plan is written');
end;

procedure TDLV220d05DmSplitVerbTest.OutputIsDeterministic;
begin
  Assert.AreEqual<string>(Split(['DmFat', '--plan']).StdOut, Split(['DmFat', '--plan']).StdOut, 'text');
  Assert.IsTrue(Split(['DmFat', '--plan']).StdOut.StartsWith('datamodule split plan: DmFat'), 'control: the output is a plan, not an error text');
  Assert.AreEqual<string>(Split(['DmFat', '--plan', '--json']).StdOut, Split(['DmFat', '--plan', '--json']).StdOut, 'json');
end;

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function Call(pId: Integer; const pTool, pArgs: string): string;
begin
  Result:= Msg(pId, 'tools/call', '{"name":"' + pTool + '","arguments":' + pArgs + '}');
end;

{ The text of the first content item of one reply. }
function TextOf(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '<no result>';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit;
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > 0) then Result:= C.Items[0].GetValue<string>('text', '');
end;

{ A document without its layout. }
function Canon(const pJson: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if V = nil then Exit('<not json>');
  try
    Result:= V.ToJSON;
  finally
    V.Free;
  end;
end;

procedure TDLV220d05DmSplitVerbTest.McpPlanToolAnswersLikeTheCli;
begin
  var Name: string:= TT4fRpc.JStr('DmFat');
  var Shared: string:= TT4fRpc.JStr('DmShared');
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.Db,
    [Msg(ID_INIT, 'initialize', '{}'), Msg(ID_LIST, 'tools/list', '{}'),
    Call(ID_PLAN, 'datamodule_split_plan', '{"name":' + Name + ',"threshold":"0.5"}'),
    Call(ID_PLAN_REFUSED, 'datamodule_split_plan', '{"name":' + Shared + '}'),
    Call(ID_PLAN_NO_NAME, 'datamodule_split_plan', '{"threshold":"0.5"}')], [], RUN_MS);
  try
    var Found: Boolean:= False;
    var Control: Boolean:= False;
    var Tools: TJSONArray:= R.ResultOf(ID_LIST).GetValue<TJSONArray>('tools');
    for var T: TJSONValue in Tools do
    begin
      var N: string:= T.GetValue<string>('name', '');
      Control:= Control or (N = 'find_unit');
      if N <> 'datamodule_split_plan' then Continue;
      Found:= True;
      var Schema: TJSONObject:= T.GetValue<TJSONObject>('inputSchema');
      Assert.IsFalse(Schema.GetValue<Boolean>('additionalProperties', True), 'closed schema');
      Assert.AreEqual<string>('["name"]', Schema.GetValue<TJSONArray>('required').ToJSON, 'required');
      Assert.IsNull(Schema.FindValue('properties.apply'), 'no apply argument: the tool is plan-only');
      Assert.IsNotNull(Schema.FindValue('properties.threshold'), 'takes threshold');
    end;
    Assert.IsTrue(Control, 'control: find_unit is still offered');
    Assert.IsTrue(Found, 'datamodule_split_plan is offered');
    var Want: string:= Canon(Split(['DmFat', '--plan', '--threshold', '0.5', '--json']).StdOut);
    Assert.IsTrue(Want.Contains('"parts"'), 'control: the command line answers with a plan: ' + Want);
    Assert.AreEqual<string>(Want, Canon(TextOf(R, ID_PLAN)), 'the tool returns the document of the command line');
    var WantShared: string:= Canon(Split(['DmShared', '--plan', '--json']).StdOut);
    Assert.AreEqual<string>(WantShared, Canon(TextOf(R, ID_PLAN_REFUSED)), 'a refused plan is an answer, not an error');
    var E: TJSONObject:= R.ErrorOf(ID_PLAN_NO_NAME);
    Assert.IsNotNull(E, 'a call without name is refused');
    Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
  finally
    R.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d05DmSplitVerbTest);

end.
