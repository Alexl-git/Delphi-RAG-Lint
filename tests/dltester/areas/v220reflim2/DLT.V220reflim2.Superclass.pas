unit DLT.V220reflim2.Superclass;

/// <summary>extract-superclass into an EXISTING unit (--base-unit naming a unit the index knows): TBase goes into its
/// interface, the pulled implementations into its implementation, the uses it lacks are added; the cycle a new
/// edge would close refuses with base-unit-cycle. Also the MCP tool's base_unit parameter (same document as the
/// command line) and a gated apply that builds.</summary>
/// <remarks>The fixture project (fixtures\rx: RxProj with RxAnc, RxHelp, RxTarget, RxUnit, RxUnit2, RxBack, RxCyc) is
/// copied per scenario into a scratch folder and indexed with `--library-db none`. The gated apply needs rsvars.bat
/// and skips without it. Category v220reflim2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.ExtractSuperclass,
  DLT.T4f.Common;

type
  /// <summary>extract-superclass into an existing unit, and the MCP base_unit parameter.</summary>
  [TestFixture]
  [Category('v220reflim2')]
  TDLV220reflim2SuperclassTest = class
  strict private
    FDir: string;
    FStore: ISymbolStore;
    FSess: TT4fRpcResult;
    FCliPreview: string;
    function CopyAndIndex(const pName: string): string;
    function Plan(const pClass, pBase: string; const pMembers: TArray<string>; const pBaseUnit: string): TExtractSuperclassPlan;
    function Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
  public
    /// <summary>Copies and indexes the plan scenario (read only), prints the command line's preview and runs one MCP session.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TMover's members move into RxTarget: type block before implementation, bodies before end., the uses it
    /// lacks in the right sections, the class's unit uses RxTarget; nothing is created.</summary>
    [Test] procedure ExistingUnit_IsPlanned;
    /// <summary>base-unit-cycle: the target already uses the class's unit (interface section), or a uses entry the target
    /// would gain uses the target; plus the controls that plan and the unit-not-in-the-index, own-unit cases.</summary>
    [Test] procedure ExistingUnit_Refusals;
    /// <summary>The MCP tool lists base_unit and answers the same document as --base-unit on the command line.</summary>
    [Test] procedure McpTool_TakesBaseUnit;
    /// <summary>Applied through the compile gate on a copy: exit 0, the target holds TMoverBase, the project builds.</summary>
    [Test] procedure Gate_ExistingUnitBuilds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DRagLint.Refactor.TextEdit,
  DRagLint.Storage.SQLite;

const
  CRLF = #13#10;
  SERVE_MS = 180000;
  CLI_MS = 60000;
  APPLY_MS = 600000;
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path -- REVIEWED 2026-12-21 REFLIM2: the RAD Studio 37.0 rsvars.bat every DLTester gated apply needs; the test skips when it is absent (same constant as v210xsupverb)
  R_INIT = 1;
  R_LIST = 2;
  R_PLAN = 3;
  MOVER_MEMBERS = 'FCount,Calc,Count';

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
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

function TDLV220reflim2SuperclassTest.CopyAndIndex(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, pName);
  TDirectory.Copy(TDLPaths.Repo('tests\dltester\areas\v220reflim2\fixtures\rx'), Result);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Result, 'RxProj.dproj'),
    '--db', TPath.Combine(Result, 'rx.sqlite'), '--library-db', 'none'], Result, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index of ' + pName + ': ' + R.StdOut + R.StdErr);
end;

procedure TDLV220reflim2SuperclassTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220reflim2');
  CopyAndIndex('plan');
  var Db: string:= TPath.Combine(FDir, 'plan\rx.sqlite');
  FStore:= TSQLiteSymbolStore.Create(Db, True);
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['extract-superclass', '--class', 'RxUnit.TMover', '--name', 'TMoverBase',
    '--members', MOVER_MEMBERS, '--base-unit', 'RxTarget', '--db', Db, '--output-encoding', 'utf8', '--preview-json'],
    TPath.Combine(FDir, 'plan'), CLI_MS);
  FCliPreview:= Canon(Run.StdOut);
  var Lines: TArray<string>:= [Msg(R_INIT, 'initialize', '{}'), Msg(R_LIST, 'tools/list', '{}'),
    Msg(R_PLAN, 'tools/call', '{"name":"extract_superclass","arguments":{"class":"RxUnit.TMover","name":"TMoverBase","members":"' +
    MOVER_MEMBERS + '","base_unit":"RxTarget"}}')];
  FSess:= TT4fRpc.McpSession(TDLPaths.EngineExe, TPath.Combine(FDir, 'plan'), Db, Lines, [], SERVE_MS);
end;

procedure TDLV220reflim2SuperclassTest.TearDownFixture;
begin
  FreeAndNil(FSess);
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

function TDLV220reflim2SuperclassTest.Plan(const pClass, pBase: string; const pMembers: TArray<string>;
  const pBaseUnit: string): TExtractSuperclassPlan;
begin
  var Req:= Default(TExtractSuperclassRequest);
  Req.ClassName:= pClass;
  Req.BaseName:= pBase;
  Req.Members:= pMembers;
  Req.BaseUnit:= pBaseUnit;
  Result:= PlanExtractSuperclass(FStore, Req);
end;

{ The text of one fixture file after the plan's edits for it, applied in memory. }
function TDLV220reflim2SuperclassTest.Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
begin
  var Path:= TPath.Combine(FDir, 'plan\' + pUnit);
  var Mine: TArray<TTextEdit>:= nil;
  for var E in pPlan.Edits do
    if SameText(E.FilePath, Path) then Mine:= Mine + [E];
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), Mine);
end;

procedure TDLV220reflim2SuperclassTest.ExistingUnit_IsPlanned;
begin
  var P:= Plan('RxUnit.TMover', 'TMoverBase', ['FCount', 'Calc', 'Count'], 'RxTarget');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  Assert.AreEqual('RxTarget', P.BaseUnit);
  Assert.AreEqual(TPath.Combine(FDir, 'plan\RxTarget.pas'), P.BaseUnitPath, 'the existing unit''s file');
  Assert.AreEqual('', P.BaseUnitText, 'nothing is created: the unit exists');
  var Tgt:= Applied(P, 'RxTarget.pas');
  var IfPart: string:= Copy(Tgt, 1, Pos('implementation', Tgt) - 1);
  Assert.DoesNotContain(IfPart, 'System.SysUtils', 'REFLIM3: only the pulled body needs SysUtils, so it is not an interface use');
  Assert.Contains(Copy(Tgt, Pos('implementation', Tgt), MaxInt), 'System.SysUtils', 'it goes to the implementation uses');
  Assert.Contains(IfPart, 'RxAnc,', 'the ancestor''s unit');
  Assert.Contains(IfPart, 'System.Classes', 'the uses it had stay');
  Assert.Contains(Tgt, 'function Value: Integer;' + CRLF + '  end;' + CRLF + CRLF + 'function RunTarget: Integer;' + CRLF + CRLF +
    'type' + CRLF + '  TMoverBase = class(TRxAnc)' + CRLF + '  protected' + CRLF + '    FCount: Integer;' + CRLF +
    '    function Calc: Integer; virtual;' + CRLF + '  public' + CRLF + '    property Count: Integer read FCount;' + CRLF +
    '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'uses' + CRLF + '  RxHelp,' + CRLF + '  System.SysUtils;' + CRLF, 'TBase in the interface, before implementation');
  Assert.Contains(Tgt, 'function TMoverBase.Calc: Integer;' + CRLF + 'begin' + CRLF +
    '  Result:= HelpInc(FCount) + Length(IntToStr(FCount));' + CRLF + 'end;' + CRLF + CRLF + 'end.', 'the body in front of end.');
  var Src:= Applied(P, 'RxUnit.pas');
  Assert.Contains(Src, '  TMover = class(TMoverBase)');
  Assert.Contains(Src, 'RxTarget', 'the class''s unit uses the target');
  Assert.DoesNotContain(Src, 'TMover.Calc', 'the implementation left');
  Assert.Contains(Src, 'procedure TMover.Keep;', 'a member that stays keeps its body');
  for var E in P.Edits do
    Assert.IsTrue(MatchText(ExtractFileName(E.FilePath), ['RxUnit.pas', 'RxTarget.pas']), 'only the two units: ' + E.FilePath);
end;

procedure TDLV220reflim2SuperclassTest.ExistingUnit_Refusals;
begin
  { RxCyc uses RxUnit in its interface: the class's unit would use RxCyc back }
  var P:= Plan('RxUnit.TMover', 'TMoverBase', ['FCount', 'Calc', 'Count'], 'RxCyc');
  Assert.AreEqual('base-unit-cycle', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  Assert.Contains(P.Reason, 'RxCyc');
  Assert.AreEqual(0, Integer(Length(P.Edits)), 'a refused plan carries no edit');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(Plan('RxUnit.TMover', 'TMoverBase', ['FCount', 'Calc', 'Count'], 'RxTarget').Refusal),
    'control: the unit that does not use the class''s unit plans');
  { TMover2's unit uses RxBack, RxBack uses RxTarget. Pulling FBack (a TRxBack) makes RxTarget gain RxBack: a cycle. }
  var P2:= Plan('RxUnit2.TMover2', 'TMover2Base', ['FTotal', 'FBack', 'Sum'], 'RxTarget');
  Assert.AreEqual('base-unit-cycle', ExtractSuperclassRefusalCode(P2.Refusal), P2.Reason);
  Assert.Contains(P2.Reason, 'RxBack');
  { TAILS23A: the same unit with members that never name RxBack copies only the uses the pulled code needs, so no cycle }
  P2:= Plan('RxUnit2.TMover2', 'TMover2Base', ['FTotal', 'Sum'], 'RxTarget');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P2.Refusal), 'control: RxBack is not needed by FTotal and Sum: ' + P2.Reason);
  var Tgt2:= Applied(P2, 'RxTarget.pas');
  Assert.DoesNotContain(Tgt2, 'RxBack', 'a uses entry the pulled members do not reference is not copied');
  Assert.Contains(Tgt2, 'RxAnc', 'the ancestor''s unit is still needed');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(Plan('RxUnit2.TMover2', 'TMover2Base', ['FTotal', 'Sum'], 'RxNewBase').Refusal),
    'control: a new unit has no such edge');
  Assert.AreEqual('bad-request', ExtractSuperclassRefusalCode(Plan('RxUnit.TMover', 'TMoverBase', ['FCount'], 'RxUnit').Refusal),
    'the class''s own unit is not a base unit');
  TFile.WriteAllText(TPath.Combine(FDir, 'plan\RxStray.pas'), 'unit RxStray;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'end.' + CRLF,
    TEncoding.ASCII);
  Assert.AreEqual('base-unit-exists', ExtractSuperclassRefusalCode(Plan('RxUnit.TMover', 'TMoverBase', ['FCount'], 'RxStray').Refusal),
    'a file of that name that the index does not know');
end;

procedure TDLV220reflim2SuperclassTest.McpTool_TakesBaseUnit;
begin
  var Res: TJSONValue:= FSess.ResultOf(R_LIST);
  Assert.IsNotNull(Res, 'tools/list answers');
  var Schema: TJSONObject:= nil;
  for var T: TJSONValue in Res.GetValue<TJSONArray>('tools') do
    if T.GetValue<string>('name', '') = 'extract_superclass' then Schema:= T.GetValue<TJSONObject>('inputSchema');
  Assert.IsNotNull(Schema, 'extract_superclass is offered');
  Assert.IsNotNull(Schema.FindValue('properties.base_unit'), 'takes base_unit');
  Assert.IsNull(Schema.FindValue('properties.apply'), 'still plan only');
  Assert.IsNull(Schema.FindValue('properties.project'), 'still takes no project');
  var Text: string:= '<no result>';
  var Doc: TJSONValue:= FSess.ResultOf(R_PLAN);
  if Doc is TJSONObject then Text:= TJSONObject(Doc).GetValue<TJSONArray>('content').Items[0].GetValue<string>('text', '');
  Assert.AreNotEqual('<not json>', FCliPreview, 'control: the command line prints a document');
  Assert.Contains(FCliPreview, 'RxTarget', 'control: it names the target unit');
  Assert.AreEqual(FCliPreview, Canon(Text), 'the tool answers the same document as --preview-json --base-unit');
end;

procedure TDLV220reflim2SuperclassTest.Gate_ExistingUnitBuilds;
begin
  if not TFile.Exists(RSVARS) then
  begin
    Assert.Pass('SKIP the gated apply: no rsvars.bat');
    Exit;
  end;
  var Dir:= CopyAndIndex('gate');
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['extract-superclass', '--class', 'RxUnit.TMover', '--name', 'TMoverBase',
    '--members', MOVER_MEMBERS, '--base-unit', 'RxTarget', '--db', TPath.Combine(Dir, 'rx.sqlite'), '--library-db', 'none', '--apply',
    '--project', TPath.Combine(Dir, 'RxProj.dproj'), '--rsvars', RSVARS], Dir, APPLY_MS);
  Assert.AreEqual(0, R.ExitCode, R.StdOut + R.StdErr);
  Assert.Contains(R.StdOut + R.StdErr, 'applied');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, 'RxTarget.pas'), TEncoding.ASCII), 'TMoverBase = class(TRxAnc)', 'written into the target');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, 'RxUnit.pas'), TEncoding.ASCII), 'TMover = class(TMoverBase)', 'the class inherits it');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220reflim2SuperclassTest);

end.
