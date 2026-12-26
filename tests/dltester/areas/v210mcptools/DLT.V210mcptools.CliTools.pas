unit DLT.V210mcptools.CliTools;

/// <summary>2.1: the MCP tools find_unit, search_text, outline, get_unit_usage, find_callees, index_status
/// and reindex, through a real `serve` session (JSON-RPC over stdio).</summary>
/// <remarks>Each read tool must return the document its command-line verb prints with --json; each tool
/// refuses a wrong argument with -32602 and keeps serving. Read tools leave the index file unchanged; reindex
/// is the one that writes, and only the index of its own project. Category v210mcptools.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4f.Common;

type
  /// <summary>One scratch project, one read session and one reindex session.</summary>
  [TestFixture]
  [Category('v210mcptools')]
  TDLV210McpToolsTest = class
  strict private
    FDir       : string;
    FProj      : string;
    FDb        : string;
    FFolderDb  : string;
    FRead      : TT4fRpcResult;
    FWrite     : TT4fRpcResult;
    FHashBefore: string;
    FHashAfter : string;
    FFolderHash: string;
    class function Text(pR: TT4fRpcResult; pId: Integer; pItem: Integer): string; static;
    function Cli(const pArgs: array of string): string;
    procedure SameAsCli(pId: Integer; const pArgs: array of string; const pMustHold: string);
    procedure Refused(pId: Integer; const pSays: string);
    function Serve(const pLines: array of string): TT4fRpcResult;
  public
    /// <summary>Indexes the project, runs both sessions.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>tools/list offers the seven tools, each with a closed object schema and its required arguments.</summary>
    [Test] procedure ToolsList_HasTheTools;
    /// <summary>The instructions name the new tools and no longer send the reader to the command line for them.</summary>
    [Test] procedure Instructions_NameTheTools;
    /// <summary>find_unit returns the edit of `find-unit --json`.</summary>
    [Test] procedure FindUnit_SameAsCli;
    /// <summary>find_unit on a symbol whose unit is already used: an empty array and the reason in the note.</summary>
    [Test] procedure FindUnit_AlreadyUsed;
    /// <summary>find_unit needs "in".</summary>
    [Test] procedure FindUnit_WrongArgument;
    /// <summary>find_unit refuses a value that would smuggle in --apply; the source file stays as it was.</summary>
    [Test] procedure FindUnit_QuoteCannotAddASwitch;
    /// <summary>A name with quotes in pairs stays one value: the switches in it are text and no file is written.</summary>
    [Test] procedure FindUnit_QuotedPairIsOneValue;
    /// <summary>search_text returns the rows of `query --text --json`, accents intact.</summary>
    [Test] procedure SearchText_SameAsCli;
    /// <summary>A phrase with a word in double quotes is searched as it stands (2.9; it was refused).</summary>
    [Test] procedure SearchText_QuotedWord;
    /// <summary>search_text with limit 1 returns one row and says that more exist.</summary>
    [Test] procedure SearchText_Bounded;
    /// <summary>search_text refuses a source it does not know.</summary>
    [Test] procedure SearchText_WrongArgument;
    /// <summary>outline returns the rows of `outline --json --no-locals`.</summary>
    [Test] procedure Outline_SameAsCli;
    /// <summary>outline with limit 2 returns two rows and a note.</summary>
    [Test] procedure Outline_Bounded;
    /// <summary>outline refuses a limit that is not a number.</summary>
    [Test] procedure Outline_WrongArgument;
    /// <summary>get_unit_usage names the using file as `query unit-usage --json` does.</summary>
    [Test] procedure UnitUsage_SameAsCli;
    /// <summary>get_unit_usage refuses an argument it does not know.</summary>
    [Test] procedure UnitUsage_WrongArgument;
    /// <summary>find_callees returns the rows of `find-callees --json`.</summary>
    [Test] procedure FindCallees_SameAsCli;
    /// <summary>find_callees with limit 1 keeps one row and counts the others.</summary>
    [Test] procedure FindCallees_Bounded;
    /// <summary>find_callees needs qname or name.</summary>
    [Test] procedure FindCallees_WrongArgument;
    /// <summary>index_status says current for the index just built.</summary>
    [Test] procedure IndexStatus_Current;
    /// <summary>index_status refuses a db that is not a string.</summary>
    [Test] procedure IndexStatus_WrongArgument;
    /// <summary>The whole read session left the index file byte for byte as it was.</summary>
    [Test] procedure ReadTools_LeaveTheIndexUnchanged;
    /// <summary>An edited file: status files-changed, reindex, status current, and the same session sees the new routine.</summary>
    [Test] procedure Reindex_BringsTheIndexUpToDate;
    /// <summary>reindex needs an existing project file.</summary>
    [Test] procedure Reindex_WrongArgument;
    /// <summary>reindex refuses the index of another project and an index that is no project index.</summary>
    [Test] procedure Reindex_RefusesAForeignIndex;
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
  TOOL_NAMES: array[0..6] of string = ('find_unit', 'search_text', 'outline', 'get_unit_usage', 'find_callees', 'index_status', 'reindex');

  { request ids }
  R_INIT = 1;
  R_LIST = 2;
  R_UNIT = 3;
  R_UNIT_USED = 4;
  R_UNIT_BAD = 5;
  R_UNIT_QUOTE = 6;
  R_TEXT = 7;
  R_TEXT_CAP = 8;
  R_TEXT_BAD = 9;
  R_OUT = 10;
  R_OUT_CAP = 11;
  R_OUT_BAD = 12;
  R_USAGE = 13;
  R_USAGE_BAD = 14;
  R_CALLEES = 15;
  R_CALLEES_CAP = 16;
  R_CALLEES_BAD = 17;
  R_STATUS = 18;
  R_STATUS_BAD = 19;
  R_TEXT_QUOTED = 20;
  R_UNIT_PAIR = 21;
  W_STATUS_OLD = 1;
  W_REINDEX = 2;
  W_STATUS_NEW = 3;
  W_OUT = 4;
  W_BAD = 5;
  W_OTHER = 6;
  W_FOLDER = 7;

  DPR = 'program mtapp;'#13#10'uses'#13#10'  uMtLib in ''uMtLib.pas'','#13#10'  uMtUse in ''uMtUse.pas'','#13#10 +
    '  uMtNew in ''uMtNew.pas'';'#13#10'begin'#13#10'  RunUse;'#13#10'end.'#13#10;
  LIB = 'unit uMtLib;'#13#10'interface'#13#10'type'#13#10'  TMtThing = class'#13#10'    procedure Go(pCount: Integer);'#13#10 +
    '  end;'#13#10'procedure MtOne;'#13#10'procedure MtTwo;'#13#10'const'#13#10'  MT_HINT = ''Press "Save all" before you leave'';'#13#10'implementation'#13#10 +
    'procedure TMtThing.Go(pCount: Integer);'#13#10'var'#13#10'  Local: Integer;'#13#10'begin'#13#10'  Local:= pCount;'#13#10'end;'#13#10 +
    'procedure MtOne;'#13#10'begin'#13#10'  raise Exception.Create(''Cannot open the ledger'');'#13#10'end;'#13#10 +
    'procedure MtTwo;'#13#10'begin'#13#10'  raise Exception.Create(''Cannot open the ledger again'');'#13#10'end;'#13#10'end.'#13#10;
  USE = 'unit uMtUse;'#13#10'interface'#13#10'procedure RunUse;'#13#10'implementation'#13#10'uses'#13#10'  uMtLib;'#13#10 +
    'procedure RunUse;'#13#10'begin'#13#10'  MtOne;'#13#10'  MtTwo;'#13#10'end;'#13#10'end.'#13#10;
  NEW_UNIT = 'unit uMtNew;'#13#10'interface'#13#10'uses'#13#10'  System.SysUtils;'#13#10'procedure RunNew;'#13#10'implementation'#13#10 +
    'procedure RunNew;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;

function DprojOf(const pName: string; const pUnits: array of string): string;
begin
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10 +
    '    <MainSource>' + pName + '.dpr</MainSource>'#13#10'  </PropertyGroup>'#13#10'  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10;
  for var U: string in pUnits do Result:= Result + '    <DCCReference Include="' + U + '.pas"/>'#13#10;
  Result:= Result + '  </ItemGroup>'#13#10'</Project>'#13#10;
end;

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function Call(pId: Integer; const pTool, pArgs: string): string;
begin
  Result:= Msg(pId, 'tools/call', '{"name":"' + pTool + '","arguments":' + pArgs + '}');
end;

function J(const pText: string): string;
begin
  Result:= TT4fRpc.JStr(pText);
end;

{ A document without its layout; '<not json>' keeps two failures from comparing equal to a document. }
function Canon(const pJson: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= if V = nil then '<not json>' else V.ToJSON;
  finally
    V.Free;
  end;
end;

function RowCount(const pJson: string): Integer;
begin
  Result:= -1;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if V is TJSONArray then Result:= TJSONArray(V).Count;
  finally
    V.Free;
  end;
end;

function VerdictOf(const pJson: string): string;
begin
  Result:= '<not json>';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if V <> nil then Result:= V.GetValue<string>('indexes[0].verdict', '<none>');
  finally
    V.Free;
  end;
end;

class function TDLV210McpToolsTest.Text(pR: TT4fRpcResult; pId: Integer; pItem: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit('<no result: ' + (if pR.ErrorOf(pId) = nil then 'no reply' else pR.ErrorOf(pId).ToJSON) + '>');
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > pItem) then Result:= C.Items[pItem].GetValue<string>('text', '');
end;

function TDLV210McpToolsTest.Cli(const pArgs: array of string): string;
var
  A: TArray<string>;
begin
  A:= nil;
  for var S: string in pArgs do A:= A + [S];
  Result:= TDLProcess.Run(TDLPaths.EngineExe, A + ['--db', FDb, '--json', '--output-encoding', 'utf8'], FDir, CLI_MS).StdOut;
end;

procedure TDLV210McpToolsTest.SameAsCli(pId: Integer; const pArgs: array of string; const pMustHold: string);
begin
  var Want: string:= Canon(Cli(pArgs));
  Assert.IsTrue(Want.Contains(pMustHold), 'control: the command line answers with ' + pMustHold + ': ' + Want);
  Assert.AreEqual(Want, Canon(Text(FRead, pId, 0)), 'the tool returns the same document as the command line');
end;

procedure TDLV210McpToolsTest.Refused(pId: Integer; const pSays: string);
begin
  var E: TJSONObject:= FRead.ErrorOf(pId);
  Assert.IsNotNull(E, 'the call is refused: ' + Text(FRead, pId, 0));
  Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
  Assert.IsTrue(E.GetValue<string>('message', '').Contains(pSays), 'the message says "' + pSays + '": ' + E.ToJSON);
end;

function TDLV210McpToolsTest.Serve(const pLines: array of string): TT4fRpcResult;
begin
  Result:= TT4fRpc.McpSession(TDLPaths.EngineExe, FDir, FDb, pLines, [], SERVE_MS);
end;

procedure TDLV210McpToolsTest.SetupFixture;

  procedure Put(const pName, pText: string);
  begin
    TFile.WriteAllText(TPath.Combine(FDir, pName), pText, TEncoding.ASCII);
  end;

  procedure Index(const pArgs: array of string);
  var
    A: TArray<string>;
  begin
    A:= ['index'];
    for var S: string in pArgs do A:= A + [S];
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A, FDir, SERVE_MS);
    Assert.AreEqual(0, R.ExitCode, 'FATAL: index: ' + R.StdOut + R.StdErr);
  end;

begin
  FDir:= TDLWorkDir.New('v210mcptools');
  FProj:= TPath.Combine(FDir, 'mtapp.dproj');
  FDb:= TPath.Combine(FDir, 'mtapp.sqlite');
  FFolderDb:= TPath.Combine(FDir, 'folder.sqlite');
  Put('mtapp.dpr', DPR);
  Put('mtapp.dproj', DprojOf('mtapp', ['uMtLib', 'uMtUse', 'uMtNew']));
  Put('uMtLib.pas', LIB);
  Put('uMtUse.pas', USE);
  Put('uMtNew.pas', NEW_UNIT);
  Put('other.dpr', 'program other;'#13#10'begin'#13#10'end.'#13#10);
  Put('other.dproj', DprojOf('other', []));
  Index(['--project', FProj, '--db', FDb]);
  var Sub: string:= TPath.Combine(FDir, 'loose');
  TDirectory.CreateDirectory(Sub);
  TFile.WriteAllText(TPath.Combine(Sub, 'uLoose.pas'), 'unit uLoose;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  Index([Sub, '--db', FFolderDb]);

  var NewPas: string:= J(TPath.Combine(FDir, 'uMtNew.pas'));
  var LibPas: string:= J(TPath.Combine(FDir, 'uMtLib.pas'));
  FHashBefore:= THashSHA2.GetHashStringFromFile(FDb);
  FRead:= Serve([Msg(R_INIT, 'initialize', '{}'), Msg(R_LIST, 'tools/list', '{}'),
    Call(R_UNIT, 'find_unit', '{"name":"TMtThing","in":' + NewPas + '}'),
    Call(R_UNIT_USED, 'find_unit', '{"name":"MtOne","in":' + J(TPath.Combine(FDir, 'uMtUse.pas')) + '}'),
    Call(R_UNIT_BAD, 'find_unit', '{"name":"TMtThing"}'),
    Call(R_UNIT_QUOTE, 'find_unit', '{"in":' + NewPas + ',"name":' + J('TMtThing" --apply --no-compile-gate "') + '}'),
    Call(R_UNIT_PAIR, 'find_unit', '{"in":' + NewPas + ',"name":' + J('TMtThing "x" --apply --no-compile-gate "y"') + '}'),
    Call(R_TEXT_QUOTED, 'search_text', '{"text":' + J('Press "Save all" before') + '}'),
    Call(R_TEXT, 'search_text', '{"text":"open the ledger"}'),
    Call(R_TEXT_CAP, 'search_text', '{"text":"open the ledger","limit":1}'),
    Call(R_TEXT_BAD, 'search_text', '{"text":"ledger","source":"doc"}'),
    Call(R_OUT, 'outline', '{"in":' + LibPas + ',"no_locals":true}'),
    Call(R_OUT_CAP, 'outline', '{"in":' + LibPas + ',"limit":2}'),
    Call(R_OUT_BAD, 'outline', '{"in":' + LibPas + ',"limit":"many"}'),
    Call(R_USAGE, 'get_unit_usage', '{"unit":"uMtLib"}'),
    Call(R_USAGE_BAD, 'get_unit_usage', '{"unit":"uMtLib","file":"x.pas"}'),
    Call(R_CALLEES, 'find_callees', '{"qname":"uMtUse.RunUse"}'),
    Call(R_CALLEES_CAP, 'find_callees', '{"qname":"uMtUse.RunUse","limit":1}'),
    Call(R_CALLEES_BAD, 'find_callees', '{"calls_only":true}'),
    Call(R_STATUS, 'index_status', '{}'),
    Call(R_STATUS_BAD, 'index_status', '{"db":5}')]);
  FHashAfter:= THashSHA2.GetHashStringFromFile(FDb);

  { The edit the second session has to pick up. }
  Put('uMtNew.pas', StringReplace(NEW_UNIT, 'procedure RunNew;'#13#10'begin', 'procedure AddedLater;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure RunNew;'#13#10'begin', []));
  TFile.SetLastWriteTime(TPath.Combine(FDir, 'uMtNew.pas'), Now + 1 / HoursPerDay);
  FFolderHash:= THashSHA2.GetHashStringFromFile(FFolderDb);
  FWrite:= Serve([Call(W_STATUS_OLD, 'index_status', '{}'),
    Call(W_BAD, 'reindex', '{"project":"C:\\no\\such.dproj"}'),
    Call(W_OTHER, 'reindex', '{"project":' + J(TPath.Combine(FDir, 'other.dproj')) + '}'),
    Call(W_FOLDER, 'reindex', '{"project":' + J(FProj) + ',"db":' + J(FFolderDb) + '}'),
    Call(W_REINDEX, 'reindex', '{"project":' + J(FProj) + '}'),
    Call(W_STATUS_NEW, 'index_status', '{}'),
    Call(W_OUT, 'find_symbol', '{"name":"AddedLater"}')]);
end;

procedure TDLV210McpToolsTest.TearDownFixture;
begin
  FRead.Free;
  FWrite.Free;
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210McpToolsTest.ToolsList_HasTheTools;
begin
  var Res: TJSONValue:= FRead.ResultOf(R_LIST);
  Assert.IsNotNull(Res, 'tools/list answers');
  for var Name: string in TOOL_NAMES do
  begin
    var Schema: TJSONObject:= nil;
    for var T: TJSONValue in Res.GetValue<TJSONArray>('tools') do
      if T.GetValue<string>('name', '') = Name then Schema:= T.GetValue<TJSONObject>('inputSchema');
    Assert.IsNotNull(Schema, Name + ' is offered');
    Assert.IsFalse(Schema.GetValue<Boolean>('additionalProperties', True), Name + ' has a closed schema');
    Assert.IsNotNull(Schema.FindValue('properties.db'), Name + ' takes db');
    if Name = 'find_unit' then Assert.AreEqual('["name","in"]', Schema.GetValue<TJSONArray>('required').ToJSON);
  end;
end;

procedure TDLV210McpToolsTest.Instructions_NameTheTools;
begin
  var Ins: string:= FRead.ResultOf(R_INIT).GetValue<string>('instructions', '');
  for var Name: string in TOOL_NAMES do Assert.IsTrue(Ins.Contains(Name), Name + ' is named in: ' + Ins);
  Assert.IsFalse(Ins.Contains('no tool here yet'), Ins);
end;

procedure TDLV210McpToolsTest.FindUnit_SameAsCli;
begin
  SameAsCli(R_UNIT, ['find-unit', '--name', 'TMtThing', '--in', TPath.Combine(FDir, 'uMtNew.pas')], '"unit":"uMtLib"');
end;

procedure TDLV210McpToolsTest.FindUnit_AlreadyUsed;
begin
  Assert.AreEqual('[]', Text(FRead, R_UNIT_USED, 0));
  Assert.IsTrue(Text(FRead, R_UNIT_USED, 1).Contains('already in the uses clause'), 'note: ' + Text(FRead, R_UNIT_USED, 1));
end;

procedure TDLV210McpToolsTest.FindUnit_WrongArgument;
begin
  Refused(R_UNIT_BAD, 'requires in');
end;

procedure TDLV210McpToolsTest.FindUnit_QuoteCannotAddASwitch;
begin
  Refused(R_UNIT_QUOTE, 'double quote');
  Assert.IsFalse(TFile.ReadAllText(TPath.Combine(FDir, 'uMtNew.pas')).Contains('uMtLib'), 'the source file was not edited');
end;

procedure TDLV210McpToolsTest.FindUnit_QuotedPairIsOneValue;
begin
  Assert.IsNull(FRead.ErrorOf(R_UNIT_PAIR), 'the value is accepted');
  Assert.IsFalse(Text(FRead, R_UNIT_PAIR, 0).Contains('uMtLib'), 'nothing has this name: ' + Text(FRead, R_UNIT_PAIR, 0));
  Assert.IsFalse(TFile.ReadAllText(TPath.Combine(FDir, 'uMtNew.pas')).Contains('uMtLib'), 'the source file was not edited');
end;

procedure TDLV210McpToolsTest.SearchText_QuotedWord;
begin
  SameAsCli(R_TEXT_QUOTED, ['query', '--text', 'Press "Save all" before'], 'before you leave');
end;

procedure TDLV210McpToolsTest.SearchText_SameAsCli;
begin
  SameAsCli(R_TEXT, ['query', '--text', 'open the ledger'], 'Cannot open the ledger again');
end;

procedure TDLV210McpToolsTest.SearchText_Bounded;
begin
  Assert.AreEqual(1, RowCount(Text(FRead, R_TEXT_CAP, 0)), Text(FRead, R_TEXT_CAP, 0));
  Assert.AreNotEqual('', Text(FRead, R_TEXT_CAP, 1), 'a cut answer says so');
end;

procedure TDLV210McpToolsTest.SearchText_WrongArgument;
begin
  Refused(R_TEXT_BAD, 'source must be one of: pas, dfm, sql, md');
end;

procedure TDLV210McpToolsTest.Outline_SameAsCli;
begin
  SameAsCli(R_OUT, ['outline', '--in', TPath.Combine(FDir, 'uMtLib.pas'), '--no-locals'], '"name":"MtTwo"');
  Assert.IsFalse(Text(FRead, R_OUT, 0).Contains('local_var'), 'no_locals reached the verb');
end;

procedure TDLV210McpToolsTest.Outline_Bounded;
begin
  Assert.AreEqual(2, RowCount(Text(FRead, R_OUT_CAP, 0)), Text(FRead, R_OUT_CAP, 0));
  Assert.IsTrue(Text(FRead, R_OUT_CAP, 1).Contains('first 2 of'), 'note: ' + Text(FRead, R_OUT_CAP, 1));
end;

procedure TDLV210McpToolsTest.Outline_WrongArgument;
begin
  Refused(R_OUT_BAD, 'limit must be a whole number');
end;

procedure TDLV210McpToolsTest.UnitUsage_SameAsCli;
begin
  SameAsCli(R_USAGE, ['query', 'unit-usage', '--unit', 'uMtLib'], 'uMtUse.pas');
end;

procedure TDLV210McpToolsTest.UnitUsage_WrongArgument;
begin
  Refused(R_USAGE_BAD, 'unknown argument "file"');
end;

procedure TDLV210McpToolsTest.FindCallees_SameAsCli;
begin
  SameAsCli(R_CALLEES, ['find-callees', '--qname', 'uMtUse.RunUse'], '"target_qname":"uMtLib.MtTwo"');
end;

procedure TDLV210McpToolsTest.FindCallees_Bounded;
begin
  Assert.AreEqual(1, RowCount(Text(FRead, R_CALLEES_CAP, 0)), Text(FRead, R_CALLEES_CAP, 0));
  Assert.IsTrue(Text(FRead, R_CALLEES_CAP, 1).Contains('1 more row(s) left out'), 'note: ' + Text(FRead, R_CALLEES_CAP, 1));
end;

procedure TDLV210McpToolsTest.FindCallees_WrongArgument;
begin
  Refused(R_CALLEES_BAD, 'requires qname or name');
end;

procedure TDLV210McpToolsTest.IndexStatus_Current;
begin
  Assert.AreEqual('current', VerdictOf(Text(FRead, R_STATUS, 0)), Text(FRead, R_STATUS, 0));
end;

procedure TDLV210McpToolsTest.IndexStatus_WrongArgument;
begin
  Refused(R_STATUS_BAD, 'db must be a string');
end;

procedure TDLV210McpToolsTest.ReadTools_LeaveTheIndexUnchanged;
begin
  Assert.AreEqual('current', VerdictOf(Text(FRead, R_STATUS, 0)), 'control: the session answered');
  Assert.AreEqual(FHashBefore, FHashAfter);
end;

procedure TDLV210McpToolsTest.Reindex_BringsTheIndexUpToDate;
begin
  Assert.AreEqual('files-changed', VerdictOf(Text(FWrite, W_STATUS_OLD, 0)), 'before: ' + Text(FWrite, W_STATUS_OLD, 0));
  Assert.IsTrue(Text(FWrite, W_REINDEX, 0).Contains('Done'), 'the run reports its end: ' + Text(FWrite, W_REINDEX, 0) + Text(FWrite, W_REINDEX, 1));
  Assert.AreEqual('current', VerdictOf(Text(FWrite, W_STATUS_NEW, 0)), 'after: ' + Text(FWrite, W_STATUS_NEW, 0));
  Assert.IsTrue(Text(FWrite, W_OUT, 0).Contains('uMtNew.pas'), 'the open session reads the new index: ' + Text(FWrite, W_OUT, 0));
end;

procedure TDLV210McpToolsTest.Reindex_WrongArgument;
begin
  var E: TJSONObject:= FWrite.ErrorOf(W_BAD);
  Assert.IsNotNull(E, Text(FWrite, W_BAD, 0));
  Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
end;

procedure TDLV210McpToolsTest.Reindex_RefusesAForeignIndex;
begin
  Assert.IsTrue(Text(FWrite, W_OTHER, 0).Contains('ANOTHER project'), Text(FWrite, W_OTHER, 0));
  Assert.IsTrue(FWrite.ResultOf(W_OTHER).GetValue<Boolean>('isError', False), 'isError');
  Assert.IsTrue(Text(FWrite, W_FOLDER, 0).Contains('not a project index'), Text(FWrite, W_FOLDER, 0));
  Assert.AreEqual(FFolderHash, THashSHA2.GetHashStringFromFile(FFolderDb), 'the folder index was not written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210McpToolsTest);

end.